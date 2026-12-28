#!/bin/zsh
# Redraws docs/images and the app icon from the app's real views, then rebuilds the app.
set -e
cd "${0:A:h}/.."
tmp=$(mktemp -d)
sources=(Sources/Polished/*.swift)
swiftc -swift-version 5 scripts/images/main.swift ${sources:#*/main.swift} -o "$tmp/images"
"$tmp/images" docs/images
# build.sh draws the app icon whenever it is missing.
rm -f Resources/AppIcon.icns
./scripts/build.sh
