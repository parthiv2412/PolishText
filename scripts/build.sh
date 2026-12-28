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
# macOS ties the Accessibility permission to the signature. With a certificate of this name in the keychain, updates
# keep the permission. Without one, the app is signed ad hoc and needs the permission again after every build.
identity=$(security find-identity -p codesigning | awk '/"Polished Local Signing"/ { print $2; exit }')
codesign --force --options runtime --sign "${identity:--}" "$app"
echo "Built $PWD/$app"
