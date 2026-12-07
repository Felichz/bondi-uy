#!/usr/bin/env bash
# The film's footage, from the takes video/record_test.dart writes (run from the repo root):
#   video/assets/take/<take>-<mode>.mp4       the screen, 824 x 1784 at 60 fps
#   video/assets/take/<take>-<mode>-amb.mp4   the same, blurred and enlarged, for the background
#   video/assets/take/map-<mode>.jpg          the map alone, out of focus
set -euo pipefail
cd "$(dirname "$0")/assets/take"
for d in plan-light plan-dark styles-light styles-dark access-light access-dark; do
  [ -d "$d" ] || { echo "missing $d (flutter test video/record_test.dart)"; exit 1; }
  ffmpeg -loglevel error -y -framerate 60 -i "$d/%04d.png" -c:v libx264 -preset slow -crf 14 -pix_fmt yuv420p -movflags +faststart "$d.mp4"
  # A middle band of the screen, blurred and enlarged: the colour of the screen around the phone.
  ffmpeg -loglevel error -y -framerate 60 -i "$d/%04d.png" \
    -vf "scale=320:-2,crop=320:200:0:(ih-200)/2,eq=saturation=1.8:contrast=1.1,gblur=sigma=16,scale=640:400" \
    -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p -movflags +faststart "$d-amb.mp4"
  echo "encoded $d"
done
# Each style as a still (a settled frame of the styles take, every 78 frames), with its
# background: video/assets/take/styles/<mode>-<k>.jpg and <mode>-<k>-amb.jpg.
mkdir -p styles
for m in light dark; do
  for k in 0 1 2 3 4 5 6; do
    f=$(printf "styles-$m/%04d.png" $((78 * k + 72)))
    ffmpeg -loglevel error -y -i "$f" -q:v 2 "styles/$m-$k.jpg"
    ffmpeg -loglevel error -y -i "$f"       -vf "scale=320:-2,crop=320:200:0:(ih-200)/2,eq=saturation=1.8:contrast=1.1,gblur=sigma=16,scale=640:400" -q:v 3 "styles/$m-$k-amb.jpg"
  done
done
for m in light dark; do
  ffmpeg -loglevel error -y -i "map-$m.png" -vf "scale=1280:-2,gblur=sigma=14" -q:v 3 "map-$m.jpg"
done
