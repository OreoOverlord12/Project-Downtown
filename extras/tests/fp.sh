#!/bin/bash
# fp.sh <out sheet> <columns> jobs...
O=$1; C=$2; shift 2; rm -f /tmp/v_*.png
TOOL=fp LINES_MAX=${LINES_MAX:-20} /home/claude/tools/poses.sh "--jobs=$(IFS=,; echo "$*")" --size=${SIZE:-800x450}
python3 - "$O" "$C" <<'P'
import cv2,numpy as np,sys,glob
f=sorted(glob.glob('/tmp/v_*.png'),key=lambda q:int(q.split('_')[-1][:-4])); a=[cv2.imread(q) for q in f]; c=int(sys.argv[2])
while len(a)%c: a.append(np.zeros_like(a[0]))
cv2.imwrite(sys.argv[1],np.vstack([np.hstack(a[i:i+c]) for i in range(0,len(a),c)]))
P
