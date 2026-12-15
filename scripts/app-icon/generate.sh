#!/usr/bin/env bash
# Renders AppIcon.svg into the app's asset catalog: every size macOS asks for, each drawn from the
# vector rather than downscaled. The PNGs are committed, so a build never needs this.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
set_dir="$here/../../Sources/PowerUps/Resources/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$set_dir"

for points in 16 32 128 256 512; do
    swift "$here/render.swift" "$here/AppIcon.svg" "$set_dir/icon_${points}x${points}.png" "$points"
    swift "$here/render.swift" "$here/AppIcon.svg" "$set_dir/icon_${points}x${points}@2x.png" "$((points * 2))"
done
