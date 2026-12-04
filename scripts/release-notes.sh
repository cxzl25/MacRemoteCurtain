#!/bin/zsh
# 用法: scripts/release-notes.sh 0.1.1 [dmg路径]  → 输出该版本的 Release 说明（CHANGELOG 对应章节 + 安装提示 + SHA-256）
set -euo pipefail
cd "$(dirname "$0")/.."
ver=$1; dmg=${2:-}
section=$(awk -v v="$ver" '
  $0 ~ "^## \\[" v "\\]" {f=1; next}
  f && (/^## \[/ || /^\[[^]]+\]: /) {exit}
  f {buf[++n]=$0}
  END {s=1; while (s<=n && buf[s]=="") s++; e=n; while (e>=s && buf[e]=="") e--; for (i=s;i<=e;i++) print buf[i]}' CHANGELOG.md)
[[ -n $section ]] || { echo "CHANGELOG.md 里没有 [$ver] 章节" >&2; exit 1; }
print -r -- "$section"
print -r -- ""
print -r -- "---"
print "Universal (Apple Silicon + Intel), macOS 11+. Ad-hoc signed and not notarized, so the first launch needs right-click → Open, or \`xattr -dr com.apple.quarantine /Applications/RemoteCurtain.app\`. See the [README](https://github.com/cxzl25/MacRemoteCurtain#install)."
if [[ -n $dmg && -f $dmg.sha256 ]]; then print ""; print "SHA-256: \`$(cut -d' ' -f1 "$dmg.sha256")\`"; fi
