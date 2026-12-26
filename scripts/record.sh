#!/bin/bash
# For checking an animation frame by frame:
#   scripts/record.sh start     then tap or swipe in the simulator
#   scripts/record.sh stop      makes build/frames.png, the frames in which something moved
source "$(dirname "$0")/common.sh"
MOVIE="$OUT/recording.mov"
case "${1:-}" in
  start)
    rm -f "$MOVIE"
    nohup xcrun simctl io "$SIM" recordVideo --codec h264 "$MOVIE" >"$OUT/record.log" 2>&1 &
    echo $! >"$OUT/record.pid"
    until grep -q "Recording started" "$OUT/record.log"; do sleep 0.1; kill -0 "$(cat "$OUT/record.pid")"; done
    ;;
  stop)
    PID=$(cat "$OUT/record.pid")
    kill -INT "$PID"
    while kill -0 "$PID" 2>/dev/null; do sleep 0.1; done
    # From left to right, 60 a second, first 45. Pauses are left out.
    ffmpeg -v error -y -i "$MOVIE" -fps_mode vfr -frames:v 1 \
      -vf "fps=60,select='eq(n,0)+gt(scene,${SCENE:-0.004})',scale=200:-1,tile=9x5" "$OUT/frames.png"
    echo "$OUT/frames.png"
    ;;
  *) echo "Usage: scripts/record.sh start|stop"; exit 1 ;;
esac
