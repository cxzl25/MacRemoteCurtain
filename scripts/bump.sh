#!/bin/zsh
# 用法: scripts/bump.sh 0.1.2
# 把 CHANGELOG 的 [Unreleased] 定为新版本（带日期）、更新底部对比链接，提交并打 tag v<版本>。
# 推送由你确认后手动执行：git push origin main v<版本>
set -euo pipefail
cd "$(dirname "$0")/.."
ver=${1:?用法: scripts/bump.sh <版本号，如 0.1.2>}
[[ $ver =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || { echo "版本号格式应为 x.y.z" >&2; exit 1; }
git diff --quiet && git diff --cached --quiet || { echo "工作区有未提交的改动，先提交或暂存" >&2; exit 1; }
git rev-parse -q --verify "refs/tags/v$ver" >/dev/null && { echo "tag v$ver 已存在" >&2; exit 1; }
prev=$(git describe --tags --abbrev=0)
today=$(date +%F)
python3 -I - "$ver" "$prev" "$today" <<'PY'
import sys, re
ver, prev, today = sys.argv[1:4]
p = 'CHANGELOG.md'; s = open(p).read()
m = re.search(r'## \[Unreleased\]\n(.*?)(?=\n## \[)', s, re.S)
if not m or not m.group(1).strip():
    sys.exit('CHANGELOG 的 [Unreleased] 是空的，没有可发布的内容')
s = s.replace('## [Unreleased]\n', f'## [Unreleased]\n\n## [{ver}] - {today}\n', 1)
repo = 'https://github.com/cxzl25/MacRemoteCurtain'
s = re.sub(r'^\[Unreleased\]: .*$', f'[Unreleased]: {repo}/compare/v{ver}...HEAD\n[{ver}]: {repo}/compare/{prev}...v{ver}', s, count=1, flags=re.M)
open(p, 'w').write(s)
PY
scripts/release-notes.sh "$ver" >/dev/null   # 确认能提取出这一版的说明
git commit -qam "Release v$ver" && git tag "v$ver"
echo "已提交并打 tag v$ver（上一版 $prev）。确认无误后推送：git push origin main v$ver"
