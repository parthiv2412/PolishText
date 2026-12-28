#!/bin/zsh
# Builds build/Polished.app. Needs only Apple's Command Line Tools.
set -e
cd "${0:A:h}/.."
swift build -c release
if [[ ! -f Resources/AppIcon.icns ]]; then
  tmp=$(mktemp -d)
  mkdir "$tmp/AppIcon.iconset"
  swiftc scripts/icon/main.swift Sources/Polished/Brand.swift Sources/Polished/WordDiff.swift -o "$tmp/icon"
  "$tmp/icon" "$tmp/AppIcon.iconset"
  iconutil -c icns "$tmp/AppIcon.iconset" -o Resources/AppIcon.icns
fi
app=build/Polished.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/Polished "$app/Contents/MacOS/Polished"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
codesign --force --options runtime --sign - "$app"
echo "Built $PWD/$app"
