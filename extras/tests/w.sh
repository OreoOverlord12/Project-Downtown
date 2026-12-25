#!/bin/bash
# clean environment for Wine
exec env -i $EXTRA HOME=/root PATH=/usr/bin:/bin USER=root LANG=C.UTF-8 WINEPREFIX=/tmp/wine WINEDEBUG=${WINEDEBUG:--all} DISPLAY=$DISPLAY XAUTHORITY=$XAUTHORITY VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json XDG_RUNTIME_DIR=/tmp/xdg WINEDLLOVERRIDES="mscoree,mshtml=" /usr/lib/wine/wine64 "$@"
