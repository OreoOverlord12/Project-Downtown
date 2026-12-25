#!/bin/bash
# close.sh <out> <cols> "<jobs>" [args]
O=$1; C=$2; J=$3; shift 3; rm -f /tmp/c_*.png
TOOL=close /home/claude/tools/poses.sh "--jobs=$J" "$@"
python3 - "$O" "$C" <<'P'
import cv2,numpy as np,sys,glob
f=sorted(glob.glob('/tmp/c_*.png'),key=lambda q:int(q.split('_')[-1][:-4])); a=[cv2.imread(q) for q in f]; c=int(sys.argv[2])
while len(a)%c: a.append(np.zeros_like(a[0]))
cv2.imwrite(sys.argv[1],np.vstack([np.hstack(a[i:i+c]) for i in range(0,len(a),c)]))
P
