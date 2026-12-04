#!/bin/zsh
# 打包 build/RemoteCurtain-<version>.dmg（通用二进制）及 .sha256
# 安装窗口：Resources/dmg-background.tiff 背景、固定窗口大小、图标位置（由 Finder AppleScript 写入 .DS_Store）
#   scripts/package-dmg.sh           通用二进制（需要完整 Xcode，CI 上运行）
#   scripts/package-dmg.sh --native  本机架构（本地预览安装窗口用）
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ${1:-} == --native ]]; then scripts/build.sh; else scripts/build.sh --universal; fi
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' build/RemoteCurtain.app/Contents/Info.plist)
VOL="RemoteCurtain $VERSION"
STAGE=build/dmg; RW=build/rw.dmg; DMG=build/RemoteCurtain-$VERSION.dmg
rm -rf "$STAGE" "$RW" "$DMG"; mkdir -p "$STAGE/.background"
cp -R build/RemoteCurtain.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
cp Resources/dmg-background.tiff "$STAGE/.background/background.tiff"
cp Resources/AppIcon.icns "$STAGE/.VolumeIcon.icns"

# 可写镜像 → 挂载 → Finder 设置窗口 → 转压缩只读
[[ -d "/Volumes/$VOL" ]] && hdiutil detach -quiet "/Volumes/$VOL" || true
hdiutil create -volname "$VOL" -srcfolder "$STAGE" -fs HFS+ -format UDRW -ov "$RW" >/dev/null
MNT=$(hdiutil attach -readwrite -noverify -noautoopen "$RW" | awk -F'\t' '/\/Volumes\//{print $NF}')
SetFile -a V "$MNT/.background"            # 设隐藏属性，否则 Finder 会把它当普通文件夹摆进窗口

# 坐标与 scripts/dmg-background/main.swift 一致：窗口内容 660×400，图标中心 (170,160) 与 (490,160)
osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$VOL"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    try
      set pathbar visible of container window to false
    end try
    set the bounds of container window to {200, 120, 860, 548}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 112
    set text size of opts to 13
    set background picture of opts to file ".background:background.tiff"
    set position of item "RemoteCurtain.app" of container window to {170, 160}
    set position of item "Applications" of container window to {490, 160}
    -- 隐藏项挪到可视区域下方：开着「显示隐藏文件」的用户也不会在首屏看到
    try
      set position of item ".background" of container window to {170, 560}
    end try
    try
      set position of item ".VolumeIcon.icns" of container window to {330, 560}
    end try
    try
      set position of item ".fseventsd" of container window to {490, 560}
    end try
    update without registering applications
    delay 1
    close
  end tell
end tell
APPLESCRIPT

# 实测 Finder 那一步可能弄丢 .VolumeIcon.icns 和自定义图标标记：不在就补上，再设标记
[[ -f "$MNT/.VolumeIcon.icns" ]] || cp Resources/AppIcon.icns "$MNT/.VolumeIcon.icns"
SetFile -a V "$MNT/.VolumeIcon.icns"
SetFile -a C "$MNT"                        # SetFile 来自 Xcode Command Line Tools
rm -rf "$MNT/.fseventsd"
[[ -n ${DMG_DEBUG:-} ]] && { ls -la "$MNT"; GetFileInfo -a "$MNT"; }
sync
hdiutil detach -quiet "$MNT" || { sleep 2; hdiutil detach -force -quiet "$MNT"; }
hdiutil convert "$RW" -format UDZO -imagekey zlib-level=9 -o "$DMG" >/dev/null
rm -rf "$STAGE" "$RW"
(cd build && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256")
echo "packaged $DMG"; cat "$DMG.sha256"
