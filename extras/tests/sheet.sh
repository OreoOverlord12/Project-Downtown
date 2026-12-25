#!/bin/bash
# sheet.sh <out.png> <cols> "<cams>" [args]: pictures of the city side by side
O=$1; N=$2; C=$3; shift 3; rm -f /tmp/shq_*.png; ./shot.sh ${MAP:-city} /tmp/shq "$C" --doors=1 "$@" | grep -v "ALSA\|snd_\|status < 0"
python3 - "$O" "$N" <<'P'
import cv2,numpy as np,sys,glob
f=sorted(glob.glob('/tmp/shq_*.png'),key=lambda p:int(p.split('_')[-1][:-4])); a=[cv2.imread(q) for q in f]; n=int(sys.argv[2])
while len(a)%n: a.append(np.zeros_like(a[0]))
cv2.imwrite(sys.argv[1],np.vstack([np.hstack(a[i:i+n]) for i in range(0,len(a),n)]))
P
