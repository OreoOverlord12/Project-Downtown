#!/bin/bash
# Builds the finished game for Windows and Linux, checks it, and puts the downloads in "dist".
# Needs Godot 4.8 with its export templates ($GODOT), zip, python3, and a (virtual) screen.
set -euo pipefail
cd "$(dirname "$0")/../.."; ROOT=$PWD; GODOT=${GODOT:-godot}; OUT=${OUT:-$ROOT/../dist}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot); echo "Version $V"
[[ $V =~ ^[0-9]+(\.[0-9]+){1,3}$ ]]; [ "$(grep -c "\"$V.0\"" export_presets.cfg)" = 2 ] || { echo "export_presets.cfg has another version"; exit 1; }
# The page on GitHub says the same as the "What's new" page in the game.
python3 extras/release/notes.py "$V" > extras/release/notes.md
S=$(mktemp -d); mkdir "$S/w" "$S/l" "$S/w/Class Shooter" "$S/l/Class Shooter"; W="$S/w/Class Shooter/Class Shooter.exe"; L="$S/l/Class Shooter/ClassShooter.x86_64"
"$GODOT" --headless --path . --import > "$S/import.log" 2>&1 || true
if grep -E "SCRIPT ERROR|Parse Error" "$S/import.log"; then exit 1; fi
for p in "Linux|$L" "Windows|$W"; do
  xvfb-run -a timeout 1500 "$GODOT" --path . --audio-driver Dummy --export-release "${p%%|*}" "${p#*|}" > "$S/export.log" 2>&1 || { tail -40 "$S/export.log"; exit 1; }
  if grep -E "SCRIPT ERROR|^ERROR.*(xport|haderbak)" "$S/export.log"; then exit 1; fi
done
for f in "$L" "$W"; do [ "$(stat -c %s "$f")" -gt 110000000 ] || { echo "$f is too small"; exit 1; }; done
chmod +x "$L"
# Does it start, and is it the version it should be?
set +e; HOME=$S timeout 120 "$L" --headless -- "--are-you=$V" > "$S/run.log" 2>&1; R=$?
HOME=$S timeout 45 "$L" --headless --audio-driver Dummy -- --server --port=25999 --bots=1 --no-internet > "$S/server.log" 2>&1; set -e
[ $R = 42 ] || { echo "It doesn't start ($R)"; cat "$S/run.log"; exit 1; }
grep -q "Server ready" "$S/server.log" && ! grep -q "SCRIPT ERROR" "$S/server.log" || { cat "$S/server.log"; exit 1; }
cp "HOW TO PLAY.txt" "$S/l/Class Shooter/"; sed 's/$/\r/' "HOW TO PLAY.txt" > "$S/w/Class Shooter/HOW TO PLAY.txt"
A="ClassShooter-$V-Windows.zip"; B="ClassShooter-$V-Linux.zip"; rm -f "$OUT"/ClassShooter-*.zip "$OUT/update.json"
(cd "$S/w" && zip -qr -9 "$OUT/$A" .); (cd "$S/l" && zip -qr -9 "$OUT/$B" .)
python3 - "$OUT" "$V" "$A" "$B" <<'P'
import sys,json,hashlib,os
out,v,a,b=sys.argv[1:]
def one(f):
    p=os.path.join(out,f); return {"file":f,"size":os.path.getsize(p),"sha256":hashlib.sha256(open(p,'rb').read()).hexdigest()}
json.dump({"version":v,"windows":one(a),"linux":one(b)},open(os.path.join(out,"update.json"),"w"),indent=1)
P
rm -rf "$S"; ls -l "$OUT"; cat "$OUT/update.json"
