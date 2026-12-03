#!/usr/bin/env python3
"""A folder zipped three times, and what makes the third archive different.

Self-contained: standard library only, no database, no sge binary, no cluster.
It builds one script folder in a temporary directory - with a sub-directory, a
`.git` directory and a symlink in it - zips it the way the cluster worker's
`zip_folder` does, zips it again with nothing changed, and zips it a third time
after one byte of one script is edited. It prints the three tags side by side.

Beside each of those it zips the same folder the ordinary way, with the files'
own modification times kept, so that the one decision under the determinism is
visible rather than asserted.

  python3 foldertag.py

This is a model of `zip_folder` in yt-cluster/ytserv/src/state/sge_worker.rs,
transcribed by hand from that function: the sorted walk, the hidden files left
out, the symlink refused, deflate, and one fixed timestamp on every entry. The
archives it writes are not claimed to be byte-for-byte the archives sge builds
- a different zip writer puts its own fields in a local header. What is being
shown is the property that makes a tag mean the files, not an interoperable
format. The product's own check of the same property is a named unit test,
cited in this directory's README.

It runs for about five seconds: two real waits, each longer than the two-second
granularity a zip timestamp has, which is what an archive built from unchanged
files has to survive.
"""

import hashlib
import os
import posixpath
import shutil
import stat
import sys
import tempfile
import time
import zipfile

# yt-cluster/ytserv/src/state/sge_worker.rs, zip_folder: one fixed time on every
# entry, which is zip::DateTime::default() - the zero of the DOS date field
FIXED_TIME = (1980, 1, 1, 0, 0, 0)
FILE_MODE = 0o100644
WAIT = 2.2

failed = []


def check(what, got, want):
    if got != want:
        failed.append("%s: %r, wanted %r" % (what, got, want))


def head(title):
    print()
    print("=" * 78)
    print(title)
    print("=" * 78)
    print()


class Symlink(Exception):
    """What zip_folder returns instead of an archive when it meets one."""


def folder_files(root, pretend=()):
    """The files of a folder, sorted, paths relative to it. Hidden ones are left
    out; a symlink refuses the whole folder. Modelled on `folder_files`, which
    sorts each directory's entries by name and recurses into a sub-directory
    where it meets one.

    `pretend` names files to treat as symlinks although they are not, for a
    machine that will not make one. Every use of it says so in the output."""
    out = []

    def walk(d):
        for entry in sorted(os.listdir(d)):
            if entry.startswith("."):
                continue
            p = os.path.join(d, entry)
            if entry in pretend or os.path.islink(p):
                raise Symlink(entry)
            if os.path.isdir(p):
                walk(p)
            elif os.path.isfile(p):
                out.append(os.path.relpath(p, root).replace(os.sep, "/"))

    walk(root)
    return out


def zip_folder(root, into, keep_times, pretend=(), label=""):
    """`<folder name>.zip` and its tag. With keep_times the entries carry each
    file's own modification time, which is what an ordinary archiver does and
    what zip_folder deliberately does not.

    `label` keeps one build's archive from overwriting another's, so that a
    size reported later is the size of the build it is reported under. The
    product keeps only the latest, under its md5."""
    files = folder_files(root, pretend)
    if not files:
        raise ValueError("no files in %s" % root)
    name = os.path.basename(os.path.abspath(root)) + ".zip"
    path = os.path.join(into, ("times-" if keep_times else "") + label + name)
    with zipfile.ZipFile(path, "w") as z:
        for rel in files:
            src = os.path.join(root, rel.replace("/", os.sep))
            with open(src, "rb") as h:
                body = h.read()
            if keep_times:
                t = time.localtime(os.path.getmtime(src))[:6]
            else:
                t = FIXED_TIME
            info = zipfile.ZipInfo(rel, date_time=t)
            info.external_attr = FILE_MODE << 16
            info.create_system = 3
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, body)
    return name, path, files


def md5_of(path):
    h = hashlib.md5()
    with open(path, "rb") as fh:
        for block in iter(lambda: fh.read(64 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def tag_of(name, path):
    """zip:<name>@<first 12 of its md5>, the tag sge gives its own rows."""
    return "zip:%s@%s" % (name, md5_of(path)[:12])


def build_folder(d):
    src = os.path.join(d, "sql")
    os.makedirs(os.path.join(src, "sub"))
    os.makedirs(os.path.join(src, ".git"))
    with open(os.path.join(src, "V1_0__a.sql"), "w") as h:
        h.write("select 1;")
    with open(os.path.join(src, "sub", "V2_0__b.sql"), "w") as h:
        h.write("select 2;")
    with open(os.path.join(src, ".git", "config"), "w") as h:
        h.write("[remote \"origin\"]\n\turl = https://token@git.example/r.git\n")
    return src


def try_symlink(src, name):
    """A symlink in the folder, if this machine will make one. Returns True, or
    False and the reason it could not - the reason without any path in it, so
    the output carries nothing of the machine it was run on."""
    try:
        os.symlink("/etc/passwd", os.path.join(src, name))
        return True, ""
    except (OSError, NotImplementedError, AttributeError) as e:
        return False, getattr(e, "strerror", None) or e.__class__.__name__


def main():
    d = tempfile.mkdtemp(prefix="sge-folder-tag-")
    try:
        src = build_folder(d)
        out = os.path.join(d, "store")
        os.makedirs(out)

        head("PART 1 - what travels out of the folder")
        files = folder_files(src)
        print("  the folder on disk")
        for root, dirs, names in os.walk(src):
            for n in sorted(names):
                rel = os.path.relpath(os.path.join(root, n), src)
                print("      %s" % rel.replace(os.sep, "/"))
        print()
        print("  what the archive holds, in this order")
        for f in files:
            print("      %s" % f)
        print()
        print("  The `.git` directory is not in the second list. That is the")
        print("  one rule with a reason an operator can feel: a checkout's")
        print("  `.git/config` is in the first list, and it holds the remote")
        print("  URL this fixture deliberately wrote a token into.")
        check("two files travel", files, ["V1_0__a.sql", "sub/V2_0__b.sql"])

        head("PART 2 - the same files, zipped three times")
        rows = []
        name, path, _ = zip_folder(src, out, keep_times=False, label="one-")
        _, tpath, _ = zip_folder(src, out, keep_times=True, label="one-")
        rows.append(("first build", tag_of(name, path), md5_of(tpath)[:12]))
        first_md5 = md5_of(path)
        first_size = os.path.getsize(path)

        print("  waiting %.1f s, longer than a zip timestamp's two-second" % WAIT)
        print("  granularity, then zipping the unchanged folder again")
        time.sleep(WAIT)
        for f in files:
            os.utime(os.path.join(src, f.replace("/", os.sep)))
        name, path, _ = zip_folder(src, out, keep_times=False, label="two-")
        _, tpath, _ = zip_folder(src, out, keep_times=True, label="two-")
        rows.append(("again, nothing changed", tag_of(name, path), md5_of(tpath)[:12]))

        print("  waiting %.1f s again, then editing one byte of one script" % WAIT)
        time.sleep(WAIT)
        with open(os.path.join(src, "V1_0__a.sql"), "w") as h:
            h.write("select 2;")
        name, path, _ = zip_folder(src, out, keep_times=False, label="three-")
        _, tpath, _ = zip_folder(src, out, keep_times=True, label="three-")
        rows.append(("one byte edited", tag_of(name, path), md5_of(tpath)[:12]))
        third_md5 = md5_of(path)
        print()
        print("  %-24s %-28s %s" % ("build", "sge's tag: sorted, no times",
                                    "times kept"))
        print("  " + "-" * 74)
        for what, tag, other in rows:
            print("  %-24s %-28s %s" % (what, tag, other))
        print("  " + "-" * 74)
        print()
        print("  Read the two right-hand columns down. The middle column is")
        print("  the same for the first two builds and different for the")
        print("  third: the tag moved when and only when a script's bytes")
        print("  moved. The right-hand column moves on every build, from the")
        print("  same files - which is what a tag would be worth if the")
        print("  archive carried the files' own times.")
        print()
        print("  Two rolls of an unchanged folder are therefore visibly two")
        print("  rolls of the same scripts. That is the whole claim, and the")
        print("  one byte is what makes it a claim rather than a coincidence.")
        check("the same files, the same archive", rows[0][1], rows[1][1])
        check("one byte, another archive", rows[0][1] != rows[2][1], True)
        check("times kept: another archive from the same files",
              rows[0][2] != rows[1][2], True)
        check("the name is the folder's", name, "sql.zip")

        head("PART 3 - a symlink in the folder, and what it costs")
        link_name = "V3_0__c.sql"
        real, why = try_symlink(src, link_name)
        pretend = ()
        if real:
            print("  %s is a symlink to /etc/passwd, made on" % link_name)
            print("  this machine, and the folder is zipped again.")
        else:
            pretend = (link_name,)
            print("  This machine will not make a symlink: %s." % why)
            print("  So %s is an ordinary file here and the walk is" % link_name)
            print("  told to treat it as a symlink - a pretence, said out loud,")
            print("  which exercises the refusal branch and proves nothing")
            print("  about this machine. On a machine with symlinks the same")
            print("  run makes a real one and needs no pretence.")
            with open(os.path.join(src, link_name), "w") as h:
                h.write("select 3;")
        print()
        try:
            zip_folder(src, out, keep_times=False, pretend=pretend, label="link-")
            print("      the folder was zipped: NOT the refusal")
            check("a symlink refuses the folder", True, False)
        except Symlink as e:
            print("      refused, at %s" % e)
            print()
            print("  Not skipped - refused, and the whole folder with it. A")
            print("  symlink is the one entry whose contents depend on the")
            print("  node that reads it, so an archive carrying one would be")
            print("  the same bytes on six nodes meaning six different")
            print("  things. That is the agreement this chapter is about,")
            print("  failing quietly. A folder that cannot be zipped is said")
            print("  on the operator's row before any node is asked to do")
            print("  anything, so there is no half-rolled cluster to recover.")
            check("a symlink refuses the folder", True, True)
        os.remove(os.path.join(src, link_name))

        head("PART 4 - the tag, and the three columns it is one of")
        print("    the archive            %s" % "sql.zip")
        print("    the first build's md5  %s" % first_md5)
        print("    the third build's md5  %s" % third_md5)
        print()
        print("    script_tag             zip:sql.zip@%s" % first_md5[:12])
        print("    checksum               %s" % first_md5)
        print("    size                   %d bytes" % first_size)
        print()
        print("  The row carries all three. The tag is twelve hex digits, for")
        print("  a person to read; the checksum is the whole thirty-two, for a")
        print("  query to compare; the size is what was transferred. An")
        print("  operator reads the tag and compares the checksum.")
        check("the tag's digits", len(first_md5[:12]), 12)
        check("the checksum's digits", len(first_md5), 32)

        print()
        if failed:
            for f in failed:
                print("  FAILED  %s" % f)
            return 1
        print("all assertions passed")
        return 0
    finally:
        shutil.rmtree(d, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
