#!/bin/bash
# estop-reset — verified in AppPlayer. Prerequisites: tools/appplayer.py header.
set -euo pipefail
cd "$(dirname "$0")"
echo "   [build] mixer (C stand-in for the mixer controller, motor and emergency-stop button)"
( cd mixer && cc -O2 -o mixer mixer.c )
echo "   [1/2] mixer_server (dart analyze)"
( cd mixer_server && dart pub get >/dev/null && dart analyze | tail -1 )
echo "   [2/2] open in AppPlayer, drive it, capture"
rm -f captures/*.png
python3 verify.py
COUNT=$(ls captures/*.png | wc -l | tr -d ' ')
[ "$COUNT" -eq 2 ] || { echo "   expected 2 captures, got $COUNT"; exit 1; }
