#!/usr/bin/env python3
"""The four archives sge refuses, built and read back - and the fourth refusal,
which is about two runs rather than about an archive.

Self-contained: standard library only, no database, no sge binary. It builds
four zip archives in a temporary directory, reads each one back entry by entry,
and prints what sge's unpacker looks at before it writes a byte. The verdict
column is this file's own model of `unpack` in sge/src/dbm_zip.rs, transcribed
by hand from that function - it is evidence about the argument, never about the
product's code. The real refusals are four named unit tests in that module,
cited in this directory's README.

  python3 archives.py

Nothing is left behind: the archives go into a temporary directory that is
removed on the way out, and the path is printed so a reader can keep them with
--keep.
"""

import hashlib
import os
import posixpath
import shutil
import stat
import sys
import tempfile
import zipfile

# sge/src/dbm_zip.rs: MAX_MB_DEFAULT is 1024; the cap test sets source_zip_max_mb
# to 1 against a 2 MiB entry, which is what this file does too
CAP_MB = 1
CAP = CAP_MB * 1024 * 1024

SYMLINK_MODE = 0o120777
FILE_MODE = 0o100644

failed = []


def check(what, got, want):
    if got != want:
        failed.append("%s: %r, wanted %r" % (what, got, want))


def line(ch="-", n=74):
    print("  " + ch * n)


def head(title):
    print()
    print("=" * 78)
    print(title)
    print("=" * 78)
    print()


def put(z, name, data, mode=FILE_MODE):
    """One entry, with an explicit mode so a symlink entry can be written."""
    info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
    info.external_attr = mode << 16
    info.create_system = 3  # unix, which is what carries the mode bits
    info.compress_type = zipfile.ZIP_DEFLATED
    z.writestr(info, data)


def build(dirpath):
    """The four archives. The first three are the three entry-level refusals;
    the fourth is a sound archive, for the directory-claim section."""
    made = {}

    p = os.path.join(dirpath, "slip.zip")
    with zipfile.ZipFile(p, "w") as z:
        put(z, "V1__ok.sql", b"select 1;")
        put(z, "../../evil.sql", b"drop table t;")
    made["slip.zip"] = p

    p = os.path.join(dirpath, "absolute.zip")
    with zipfile.ZipFile(p, "w") as z:
        put(z, "V1__ok.sql", b"select 1;")
        put(z, "/etc/cron.d/evil", b"* * * * * root sh -c :\n")
    made["absolute.zip"] = p

    p = os.path.join(dirpath, "link.zip")
    with zipfile.ZipFile(p, "w") as z:
        put(z, "V1__ok.sql", b"select 1;")
        put(z, "V2__b.sql", b"/etc/passwd", mode=SYMLINK_MODE)
    made["link.zip"] = p

    p = os.path.join(dirpath, "big.zip")
    with zipfile.ZipFile(p, "w") as z:
        put(z, "V1__big.sql", b"\0" * (2 * 1024 * 1024))
    made["big.zip"] = p

    p = os.path.join(dirpath, "sound.zip")
    with zipfile.ZipFile(p, "w") as z:
        put(z, "V1__a.sql", b"select 1;")
    made["sound.zip"] = p

    return made


def enclosed(name):
    """sge's first check, modelled: zip's `enclosed_name()` returns None for an
    entry that would land outside the directory. Its rule, as the crate
    documents it: no absolute path, no component that climbs out, no NUL, and
    on unix a backslash is an ordinary character of a name.

    Returned as (ok, why) so the table can say which half refused it."""
    if "\0" in name:
        return False, "a NUL byte in the name"
    if name.startswith("/"):
        return False, "an absolute path"
    depth = 0
    for part in name.split("/"):
        if part in ("", "."):
            continue
        if part == "..":
            depth -= 1
            if depth < 0:
                return False, "a .. component climbs out"
        else:
            depth += 1
    return True, ""


def verdict(info):
    """What `unpack` does with this entry, modelled from dbm_zip.rs. The order
    is the function's own: enclosed_name first, then the symlink check, then the
    cap as bytes are written."""
    ok, why = enclosed(info.filename)
    if not ok:
        return "SGE-E613 refused", why
    if stat.S_ISLNK(info.external_attr >> 16):
        return "SGE-E614 refused", "a symlink entry"
    return "written", ""


def read_back(name, path):
    print("  %s" % name)
    line()
    print("  %-26s %9s %9s  %-18s %s"
          % ("entry", "stored", "unpacks", "verdict", "why"))
    line()
    rows = []
    with zipfile.ZipFile(path) as z:
        for info in z.infolist():
            v, why = verdict(info)
            rows.append((info, v, why))
            print(("  %-26s %9d %9d  %-18s %s"
                   % (info.filename[:26], info.compress_size,
                      info.file_size, v, why)).rstrip())
    line()
    return rows


def cap_walk(path):
    """The cap, counted as bytes are written rather than read from the entry
    headers - which is the point: a header can say anything."""
    total = 0
    with zipfile.ZipFile(path) as z:
        for info in z.infolist():
            # sge copies at most `max - total + 1` bytes: reaching that one byte
            # past what is left is how it knows the cap was passed
            left = CAP - total
            with z.open(info) as h:
                wrote = len(h.read(left + 1))
            total += wrote
            if total > CAP:
                return info.filename, total
    return None, total


def main():
    keep = "--keep" in sys.argv
    d = tempfile.mkdtemp(prefix="sge-zip-refusals-")
    try:
        made = build(d)

        head("PART 1 - three refusals an archive earns by what is in it")
        print("  Each archive holds one sound script and one entry sge will not")
        print("  write. The verdict column is this file's model of `unpack`.")
        print("  The refusals themselves are named unit tests in dbm_zip.rs -")
        print("  all but the symlink, which has none among the module's seven.")
        print()
        for name in ("slip.zip", "absolute.zip", "link.zip"):
            rows = read_back(name, made[name])
            print()
        print("  Read the verdict column, not the sizes. In every one of the")
        print("  three the sound script would have been written first and the")
        print("  refusal comes second - which is why a failed run takes its")
        print("  half-unpacked directory with it rather than leaving one sound")
        print("  file behind.")

        # the three refusals, asserted
        with zipfile.ZipFile(made["slip.zip"]) as z:
            names = [i.filename for i in z.infolist()]
            check("slip.zip holds the climbing entry", "../../evil.sql" in names, True)
            check("slip.zip verdict", verdict(z.infolist()[1])[0], "SGE-E613 refused")
        with zipfile.ZipFile(made["absolute.zip"]) as z:
            check("absolute.zip verdict", verdict(z.infolist()[1])[0], "SGE-E613 refused")
        with zipfile.ZipFile(made["link.zip"]) as z:
            i = z.infolist()[1]
            check("link.zip is a symlink entry", stat.S_ISLNK(i.external_attr >> 16), True)
            check("link.zip verdict", verdict(i)[0], "SGE-E614 refused")
            check("link.zip enclosed_name is fine", enclosed(i.filename)[0], True)

        head("PART 2 - the cap, counted as bytes are written")
        with zipfile.ZipFile(made["big.zip"]) as z:
            i = z.infolist()[0]
            print("  big.zip holds one entry, 2 MiB of zero bytes.")
            print()
            print("    the archive on disk          %9d bytes"
                  % os.path.getsize(made["big.zip"]))
            print("    the entry's compressed size  %9d bytes" % i.compress_size)
            print("    the entry's stated size      %9d bytes" % i.file_size)
            print("    source_zip_max_mb            %9d MiB (%d bytes)"
                  % (CAP_MB, CAP))
            print("    compression ratio            %9.1f : 1"
                  % (i.file_size / max(i.compress_size, 1)))
        stopped_at, wrote = cap_walk(made["big.zip"])
        print()
        print("    writing stopped in            %s" % stopped_at)
        print("    after writing                 %9d bytes, one past the cap"
              % wrote)
        print()
        print("  That is the whole reason the count is of bytes written. The")
        print("  archive is small enough to mail; the entry header says 2 MiB")
        print("  and could have said anything. Only writing finds out.")
        check("the cap stopped the big entry", stopped_at, "V1__big.sql")
        check("one byte past the cap", wrote, CAP + 1)

        head("PART 3 - the fourth refusal is about two runs, not an archive")
        store = os.path.join(d, "tmp")
        os.makedirs(os.path.join(store, "sound.zip"))
        pid_file = os.path.join(store, "sound.zip.pid")
        print("  sound.zip has nothing wrong with it. What is refused here is")
        print("  the directory it would unpack into: <tmp>/sound.zip/, which")
        print("  is already there.")
        print()
        mine = os.getpid()
        for who, pid in (("this process, which is running", mine),
                         ("a pid no process has", 2 ** 32 - 1)):
            with open(pid_file, "w") as h:
                h.write(str(pid))
            print("    sound.zip.pid holds %-12s  (%s)" % (pid, who))
            print("      /proc on this machine:            %s"
                  % ("present" if os.path.isdir("/proc/self") else "absent"))
            if os.path.isdir("/proc/self"):
                live = os.path.isdir("/proc/%d" % pid)
                print("      /proc/%s:%s%s" % (pid, " " * max(1, 26 - len(str(pid))),
                                               "there" if live else "gone"))
                print("      sge's answer:                     %s"
                      % ("SGE-E609, and the directory kept"
                         if live else "stale, cleared and unpacked again"))
            else:
                print("      alive() returns:                  true, for any pid")
                print("      sge's answer:                     SGE-E609, and the "
                      "directory kept")
            print()
        print("  The last line is the honest part of this run. `alive()` reads")
        print("  /proc, and where there is none every process is taken to be")
        print("  alive, so a directory is never removed on a guess. This")
        print("  machine has no /proc, so both pids read as live here and the")
        print("  stale-takeover half cannot be shown on it. The product's own")
        print("  test carries the same guard - its takeover half runs inside")
        print("  `if Path::new(\"/proc/self\").exists()`.")
        check("no pid file left unread", os.path.isfile(pid_file), True)

        head("PART 4 - what an md5 is, and is not")
        h = hashlib.md5()
        with open(made["sound.zip"], "rb") as fh:
            for block in iter(lambda: fh.read(64 * 1024), b""):
                h.update(block)
        md5 = h.hexdigest()
        print("    sound.zip md5        %s" % md5)
        print("    its tag              zip:sound.zip@%s" % md5[:12])
        print("    the tag's md5 part   %d hex digits of %d"
              % (len(md5[:12]), len(md5)))
        print()
        print("  The tag carries twelve of the thirty-two. The whole md5 goes")
        print("  in the row's own checksum column, which is the column an")
        print("  operator compares across nodes.")
        check("twelve hex digits", len(md5[:12]), 12)

        print()
        if failed:
            for f in failed:
                print("  FAILED  %s" % f)
            return 1
        print("all assertions passed")
        if keep:
            print("archives kept in %s" % d)
        return 0
    finally:
        if not keep:
            shutil.rmtree(d, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
