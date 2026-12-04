#!/bin/zsh
# 构建 build/RemoteCurtain.app
#   scripts/build.sh              本机架构（只需 Xcode Command Line Tools）
#   scripts/build.sh --universal  arm64 + x86_64 通用二进制（需要完整 Xcode）
# 版本号：环境变量 VERSION，默认取 git tag（v0.1.0 → 0.1.0），没有 tag 则为 0.0.0-dev
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=${VERSION:-$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || true)}
VERSION=${VERSION:-0.0.0-dev}
APP=build/RemoteCurtain.app
BIN=$APP/Contents/MacOS/RemoteCurtain

rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
if [[ ${1:-} == --universal ]]; then
  xcrun swiftc -O -target arm64-apple-macos11    Sources/main.swift -o build/rc-arm64
  xcrun swiftc -O -target x86_64-apple-macos10.15 Sources/main.swift -o build/rc-x86_64
  lipo -create build/rc-arm64 build/rc-x86_64 -output "$BIN"
  rm -f build/rc-arm64 build/rc-x86_64
else
  if [[ $(uname -m) == arm64 ]]; then target=arm64-apple-macos11; else target=x86_64-apple-macos10.15; fi
  xcrun swiftc -O -target $target Sources/main.swift -o "$BIN"
fi
sed "s/__VERSION__/$VERSION/g" Resources/Info.plist > "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources" && cp Resources/AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign - "$APP"     # ad-hoc 签名（无 Apple 开发者账号）
echo "built $APP  version=$VERSION  archs=$(lipo -archs "$BIN")"
