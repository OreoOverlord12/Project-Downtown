#!/bin/bash
# Builds the finished game for Windows and Linux, checks it, and puts the downloads in "dist".
# Needs Godot 4.8 with its export templates ($GODOT), zip, python3, and a (virtual) screen.
#
# There are two zips for each system:
#   ProjectDowntown-0.5.7-Windows.zip   for people. Named after the game (config/name in project.godot).
#   update-windows-0.5.7.zip            for the game's own updater. KEEP THE OLD FILE NAMES INSIDE, forever:
#                                       0.5.5 and 0.5.6 only accept a zip with "Class Shooter.exe" or
#                                       "ClassShooter.x86_64" in it, and people can skip versions.
#                                       (Newer versions take any name.) update.json points at these.
set -euo pipefail
cd "$(dirname "$0")/../.."; ROOT=$PWD; GODOT=${GODOT:-godot}; OUT=${OUT:-$ROOT/../dist}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot); N=$(sed -n 's/^config\/name="\(.*\)"/\1/p' project.godot); F=${N// /}; echo "$N, version $V"
[[ $V =~ ^[0-9]+(\.[0-9]+){1,3}$ ]]; [[ $N =~ ^[A-Za-z0-9\ ]+$ ]]
W4=$V; while [[ $W4 != *.*.*.* ]]; do W4=$W4.0; done # Windows wants four numbers
[ "$(grep -c "\"$W4\"" export_presets.cfg)" = 2 ] || { echo "export_presets.cfg has another version"; exit 1; }
# These can't look the name up by themselves.
for t in "export_presets.cfg|product_name=\"$N\"" "export_presets.cfg|file_description=\"$N\"" "README.md|# $N" "README.md|$F-…-Windows.zip" "README.md|$N.exe" "README.md|$F.x86_64" "HOW TO PLAY.txt|${N^^}" "READ ME FIRST.txt|${N^^}"; do
  grep -qF -- "${t#*|}" "${t%%|*}" || { echo "${t%%|*} still has another name: it should say ${t#*|}"; exit 1; }
done
# Things without a model are invisible in the game, and nothing else complains. Fists and knuckles are made in weapon_model.gd.
for m in $(sed -n 's/^\(model\|body\) = "\(.*\)"/\2/p' weapons/*.tres classes/*.tres | grep -vx "fists\|knuckles" | sort -u); do
  [ -f "models/$m.res" ] || { echo "models/$m.res is missing"; exit 1; }
done
# The page on GitHub says the same as the "What's new" page in the game.
python3 extras/release/notes.py "$V" > extras/release/notes.md
S=$(mktemp -d); mkdir -p "$S/w/$N" "$S/l/$N"; W="$S/w/$N/$N.exe"; L="$S/l/$N/$F.x86_64"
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
cp "HOW TO PLAY.txt" "$S/l/$N/"; sed 's/$/\r/' "HOW TO PLAY.txt" > "$S/w/$N/HOW TO PLAY.txt"
# The same files again, under the names the old updaters look for.
mkdir -p "$S/uw/Class Shooter" "$S/ul/Class Shooter"
ln "$W" "$S/uw/Class Shooter/Class Shooter.exe"; ln "$S/w/$N/HOW TO PLAY.txt" "$S/uw/Class Shooter/"
ln "$L" "$S/ul/Class Shooter/ClassShooter.x86_64"; ln "$S/l/$N/HOW TO PLAY.txt" "$S/ul/Class Shooter/"
for z in "w|$F-$V-Windows.zip" "l|$F-$V-Linux.zip" "uw|update-windows-$V.zip" "ul|update-linux-$V.zip"; do
  [ ! -e "$OUT/${z#*|}" ] || rm "$OUT/${z#*|}"
  (cd "$S/${z%%|*}" && zip -qr -9 "$OUT/${z#*|}" .)
done
python3 - "$OUT" "$V" <<'P'
import sys,json,hashlib,os,zipfile
out,v=sys.argv[1:]
def one(f,inside):
    p=os.path.join(out,f); assert any(n.split('/')[-1]==inside for n in zipfile.ZipFile(p).namelist()),f
    return {"file":f,"size":os.path.getsize(p),"sha256":hashlib.sha256(open(p,'rb').read()).hexdigest()}
json.dump({"version":v,"windows":one("update-windows-%s.zip"%v,"Class Shooter.exe"),"linux":one("update-linux-%s.zip"%v,"ClassShooter.x86_64")},open(os.path.join(out,"update.json"),"w"),indent=1)
P
rm -rf "${S:?}"; ls -l "$OUT"; cat "$OUT/update.json"
