#!/bin/sh
# 09-three-sources - the same script offered three ways, then two ways at once.
#
# Run on: one machine with a PostgreSQL it may create a database on. No
# cluster, no container runtime. It writes only into ./out/ and removes
# nothing of yours.
#
# Needs: sge (2.6.0 or later), psql, git, python3, and the four connection
# lines filled in at the top of dir.cfg, git.cfg, zip.cfg and both.cfg - none
# of them guesses a host.
#
#   sh run.sh
#
# It was NOT run for the book. No output of it is shown anywhere, and the
# README says so on its Requires line.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
cd "$here"
out=$here/out
rm -rf "$out"
mkdir -p "$out"

say() { printf '\n== %s\n' "$1"; }
hist() {
	# every row of this version, with the three columns the chapter is about
	psql -X -At -F' | ' -c "select source, version, script_tag,
		coalesce(checksum, '(none)'), size, ok
		from sge_history where version = '9.0' order by id"
}

say "0. the one script, and its own md5 - the thing that must not vary"
python3 - <<'PY'
import base64, hashlib
body = open("sql/V9_0__three.sql", "rb").read()
d = hashlib.md5(body).digest()
print("  sql/V9_0__three.sql   %d bytes" % len(body))
print("  base64 of its md5     %s   <- what a script row's checksum holds" %
      base64.b64encode(d).decode())
PY

say "1. the folder, read in place"
sge -c dir.cfg migrate
hist

say "2. a repository on local disk, over file://"
# the same files, committed on main. file:// needs an absolute path, so the
# URL is written into the config now rather than guessed earlier.
repo=$out/repo
mkdir -p "$repo"
git -C "$repo" init -q -b main
git -C "$repo" config user.email sge@example.invalid
git -C "$repo" config user.name sge
mkdir -p "$repo/sql"
cp sql/V9_0__three.sql "$repo/sql/"
git -C "$repo" add -A
git -C "$repo" -c commit.gpgsign=false commit -qm "one script"
commit=$(git -C "$repo" rev-parse HEAD)
sed "s|^source_git=.*|source_git=file://$repo|" git.cfg > "$out/git.cfg"
printf '  the commit on main: %s\n' "$commit"
printf '  twelve digits of it: %s   <- what script_tag should hold\n' \
	"$(printf '%s' "$commit" | cut -c1-12)"
sge -c "$out/git.cfg" migrate
hist

say "3. an archive of the same files"
# sorted entries and one fixed time, which is how the cluster worker zips a
# folder - so the md5 below is the folder's md5 and not this minute's.
python3 - "$out/release-9.zip" <<'PY'
import hashlib, os, sys, zipfile
dest = sys.argv[1]
with zipfile.ZipFile(dest, "w") as z:
    for rel in sorted(os.listdir("sql")):
        info = zipfile.ZipInfo("sql/" + rel, date_time=(1980, 1, 1, 0, 0, 0))
        info.external_attr = 0o100644 << 16
        info.create_system = 3
        info.compress_type = zipfile.ZIP_DEFLATED
        z.writestr(info, open(os.path.join("sql", rel), "rb").read())
h = hashlib.md5(open(dest, "rb").read()).hexdigest()
print("  %s   %d bytes" % (os.path.basename(dest), os.path.getsize(dest)))
print("  its md5               %s" % h)
print("  its tag               zip:release-9.zip@%s   <- script_tag" % h[:12])
PY
sge -c zip.cfg migrate
hist

say "4. the archive beside a repository URL that answers nothing"
# On one node this is refused: SGE-E601, before any network call. Watch how
# long it takes - a run that reached example.invalid would hang, and this one
# ends at once.
set +e
start=$(date +%s)
sge -c both.cfg migrate
rc=$?
printf '  exit %d after %d s\n' "$rc" "$(( $(date +%s) - start ))"
set -e

say "5. what is left in out/"
find "$out" -maxdepth 2 -name 'zip-tmp*' -o -maxdepth 2 -name 'release-9.zip' \
	| sort
printf '  zip-tmp should be empty: the unpacked directory goes with the run.\n'
