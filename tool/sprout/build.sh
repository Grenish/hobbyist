#!/usr/bin/env bash
# Renders Sprout's three loops and packs them into assets/sprout. Needs Blender
# 4.2 or newer, and Python with Pillow and NumPy. Takes about half an hour on a
# laptop GPU.
#
#   tool/sprout/build.sh [frames folder]
#
# Frames already in the folder are kept, so an interrupted run can go on.
set -euo pipefail
frames=$(realpath "${1:-$(mktemp -d)}")
cd "$(dirname "$0")"
assets=../../assets/sprout
mkdir -p "$frames" "$assets"

for pose in wave peek read; do
  blender -b --python-exit-code 1 -P render.py -- "$pose" "$frames" >"$frames/$pose.log"
  python3 pack.py "$pose" "$frames" "$assets"
done
ls -l "$assets"
