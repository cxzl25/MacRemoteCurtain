#!/bin/zsh
# 打包 build/RemoteCurtain-<version>.dmg（通用二进制）及 .sha256
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh --universal
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' build/RemoteCurtain.app/Contents/Info.plist)
STAGE=build/dmg; DMG=build/RemoteCurtain-$VERSION.dmg
rm -rf "$STAGE" "$DMG"; mkdir -p "$STAGE"
cp -R build/RemoteCurtain.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "RemoteCurtain $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG"
rm -rf "$STAGE"
(cd build && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256")
echo "packaged $DMG"; cat "$DMG.sha256"
