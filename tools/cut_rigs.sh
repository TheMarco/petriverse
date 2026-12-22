#!/bin/sh
# From the repository root, pass the absolute output folder from rig_reel.gd.
set -eu
dest=docs/petriverse-review
test -f "$1/frame-0767.jpg"
ffmpeg -loglevel error -y -framerate 24 -i "$1/frame-%04d.jpg" \
  -i prototype/assets/audio/petriverse-blue-deep.ogg -map 0:v -map 1:a \
  -af 'afade=t=in:d=0.6,afade=t=out:st=30:d=2,volume=.74' \
  -c:v libx264 -preset fast -threads 4 -crf 16 -pix_fmt yuv420p \
  -c:a aac -b:a 192k -movflags +faststart -t 32 "$dest/Motion-studies.mp4"
cp "$1/frame-0046.jpg" "$dest/Joint-study.jpg"
