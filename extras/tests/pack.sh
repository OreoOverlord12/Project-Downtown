#!/bin/bash
# Builds the three zips in /home/claude/out from the project and the exported builds. The version is part of every file and folder name.
set -e
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' /home/claude/class-shooter/project.godot); test -n "$V"
O=/home/claude/out; mkdir -p $O; S=$(mktemp -d /tmp/stage.XXXXXX); cd $S
P=class-shooter-$V; mkdir $P; cd /home/claude/class-shooter
tar cf - --exclude=.godot --exclude=.git --exclude=.gitignore --exclude='*.tmp' --exclude='maps/testroom*' --exclude='maps/showroom*' . | tar xf - -C $S/$P
cd $S; zip -qr -9 $O/ClassShooter-$V-project.zip $P
W="Class Shooter $V (Windows)"; L="Class Shooter $V (Linux)"; mkdir "$W" "$L"
cp "/home/claude/builds/windows/Class Shooter.exe" "$W/"; cp /home/claude/builds/linux/ClassShooter.x86_64 "$L/"; chmod +x "$L/ClassShooter.x86_64"
for d in "$W" "$L"; do cp /home/claude/out_howto.txt "$d/HOW TO PLAY.txt"; done
sed -i 's/$/\r/' "$W/HOW TO PLAY.txt"
zip -qr -9 $O/ClassShooter-$V-Windows.zip "$W"; zip -qr -9 $O/ClassShooter-$V-Linux.zip "$L"
cd $O; ls -la ClassShooter-$V-*.zip; for z in ClassShooter-$V-*.zip; do unzip -tq $z; done; unzip -l ClassShooter-$V-Windows.zip | tail -5; unzip -Z ClassShooter-$V-Linux.zip | head -6
