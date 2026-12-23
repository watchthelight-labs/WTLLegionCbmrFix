#!/bin/bash
# Makes the release zip: the driver and the LICENSE, side by side, then checks that both are in it.
# Usage: tools/package.sh <LegionCbmrFix.efi> <zip to write>
set -euo pipefail
[ $# -eq 2 ] || { echo "usage: $0 <LegionCbmrFix.efi> <zip to write>" >&2; exit 2; }
here=$(cd "$(dirname "$0")/.." && pwd)
efi=$1
zip=$2
[ -f "$efi" ] || { echo "no $efi (run ./build.sh first)" >&2; exit 1; }
PY=$(command -v python3 || command -v python)
rm -f "$zip"
"$PY" -I - "$zip" "$efi" "$here/LICENSE" <<'PYEOF'
import sys, zipfile
zip_path, efi, lic = sys.argv[1:4]
with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
    z.write(efi, "LegionCbmrFix.efi")
    z.write(lic, "LICENSE")
PYEOF
"$here/tools/check-release-zip.sh" "$zip" LegionCbmrFix.efi LICENSE
echo "$zip"
