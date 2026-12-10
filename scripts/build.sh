#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/env.sh

version="${VERSION:-0.1.0}"
app="dist/Starling.app"

swift build -c release --arch arm64 --arch x86_64
bin="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Starling"

rm -rf dist && mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/Starling"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
sed "s/__VERSION__/$version/g" Resources/Info.plist > "$app/Contents/Info.plist"
codesign --force --sign - "$app"

staging="$(mktemp -d)"
cp -R "$app" "$staging/"
ln -s /Applications "$staging/Applications"
hdiutil create -quiet -volname Starling -srcfolder "$staging" -ov -format UDZO dist/Starling.dmg
rm -rf "$staging"
echo "Built $app and dist/Starling.dmg ($version)"
