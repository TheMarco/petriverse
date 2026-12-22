#!/bin/sh
# Usage from the repository root after running journey_short and specimen_reel
# with -- --out=<folder>. Keep the two sets of numbered frames separate.
set -eu
audio=prototype/assets/audio
dest=docs/petriverse-review
ffmpeg -loglevel error -y -framerate 24 -i "$1/frame-%04d.jpg" \
  -i "$audio/petriverse-stillwater.ogg" -i "$audio/close.ogg" -i "$audio/absorb.ogg" \
  -filter_complex '[1:a]volume=0.7[bed];[2:a]asplit=2[a][b];[3:a]asplit=2[c][d];[a]adelay=5875:all=1[m];[b]adelay=10417:all=1[p];[c]adelay=6175:all=1[n];[d]adelay=10717:all=1[q];[bed][m][n][p][q]amix=inputs=5:normalize=0,alimiter=limit=0.94,afade=t=in:d=0.35,afade=t=out:st=14.8:d=1[audio]' \
  -map 0:v -map '[audio]' -vf 'fade=in:0:8,fade=out:365:15,format=yuv420p' -c:v libx264 -crf 16 -c:a aac -b:a 192k -movflags +faststart -t 15.833333 "$dest/Petriverse.mp4"
ffmpeg -loglevel error -y -framerate 24 -i "$2/frame-%04d.jpg" -i "$audio/glassgarden.ogg" \
  -vf 'fade=in:0:9,fade=out:369:15,format=yuv420p' -af 'afade=t=in:d=0.5,afade=t=out:st=15:d=1' \
  -c:v libx264 -crf 16 -c:a aac -b:a 192k -movflags +faststart -t 16 "$dest/Specimens-in-motion.mp4"
