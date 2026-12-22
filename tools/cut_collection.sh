#!/bin/sh
# Run from the repository root. Pass the output folder from collection_reel.gd.
set -eu
dest=docs/petriverse-review
test -f "$1/frame-0863.jpg"
ffmpeg -loglevel error -y -framerate 24 -i "$1/frame-%04d.jpg" \
  -i prototype/assets/audio/petriverse-glassgarden.ogg -map 0:v -map 1:a \
  -af 'afade=t=in:d=0.5,afade=t=out:st=34:d=2,volume=.75' \
  -c:v libx264 -preset fast -threads 4 -crf 16 -pix_fmt yuv420p \
  -c:a aac -b:a 192k -movflags +faststart -t 36 "$dest/Collection.mp4"
cp "$1"/plate-??.jpg "$dest/"
