#!/bin/bash
# Makes the folder the map tools work in (/home/claude/art) out of what is in this one. Takes a few minutes, once.
#   bash extras/map/setup.sh
# Needs Linux, Python 3 with numpy, scipy, opencv and shapely, a C compiler, Embree 4 for the light (apt install libembree-dev)
# and bpy, Blender's Python package, for people and guns (pip install bpy). Only the maps: bpy isn't needed.
set -e
here="$(cd "$(dirname "$0")" && pwd)"; art=/home/claude/art; mkdir -p "$art/tex" "$art/out"
for f in "$here"/*; do n="$(basename "$f")"; [ "$n" = __pycache__ ] || [ -d "$f" ] || ln -sfn "$f" "$art/$n"; done
for d in fonts grip; do [ -d "$here/$d" ] && mkdir -p "$art/$d" && cp -n "$here/$d"/* "$art/$d/" 2>/dev/null || true; done
cd "$art"
gcc -O3 -march=native -ffast-math -DTHREADS=$(nproc) bake.c -o bake -lembree4 -lpthread -lm
[ -f tex/meta.json ] || { python3 textures.py; python3 tex_extra.py; }
echo "ready: $art"
