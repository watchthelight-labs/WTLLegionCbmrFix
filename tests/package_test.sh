#!/bin/bash
# Host test for the release zip. A zip made by tools/package.sh holds LegionCbmrFix.efi and LICENSE, the checker
# rejects a zip without LICENSE (the 1.0.0 release), and the CI workflow builds the zip through the script.
# Needs bash and python3. Writes only to a temporary folder.
set -u
cd "$(dirname "$0")/.."
PY=$(command -v python3 || command -v python)
tmp=$(mktemp -d)
bad=0
check() { if [ "$2" = 0 ]; then echo "ok   $1"; else echo "FAIL $1"; bad=1; fi; }

printf 'MZ stand-in for the driver' > "$tmp/LegionCbmrFix.efi"
tools/package.sh "$tmp/LegionCbmrFix.efi" "$tmp/good.zip" > /dev/null 2>&1
check "package.sh writes a zip" $?
tools/check-release-zip.sh "$tmp/good.zip" LegionCbmrFix.efi LICENSE 2> /dev/null
check "the zip holds the driver and LICENSE" $?
"$PY" -I -c 'import sys,zipfile; z=zipfile.ZipFile(sys.argv[1]); sys.exit(0 if z.read("LICENSE")==open("LICENSE","rb").read() else 1)' "$tmp/good.zip"
check "the LICENSE in the zip is the repo's LICENSE" $?

# the 1.0.0 zip: the driver only
"$PY" -I -c 'import sys,zipfile; zipfile.ZipFile(sys.argv[1],"w").write(sys.argv[2],"LegionCbmrFix.efi")' "$tmp/old.zip" "$tmp/LegionCbmrFix.efi"
! tools/check-release-zip.sh "$tmp/old.zip" LegionCbmrFix.efi LICENSE 2> /dev/null
check "a zip without LICENSE is rejected" $?
tools/check-release-zip.sh "$tmp/old.zip" LegionCbmrFix.efi 2> /dev/null
check "the checker accepts a name that is there" $?

! tools/package.sh "$tmp/missing.efi" "$tmp/none.zip" > /dev/null 2>&1
check "package.sh fails without a driver file" $?

grep -q 'tools/package.sh' .github/workflows/build.yml
check "the workflow builds the zip with tools/package.sh" $?
! grep -qE '^[^#]*\bzip \.\./' .github/workflows/build.yml
check "the workflow has no bare zip command" $?
exit $bad
