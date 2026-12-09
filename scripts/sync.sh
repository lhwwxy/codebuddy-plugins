#!/usr/bin/env bash
# 同步插件仓库最新代码到本 marketplace（发布前执行）
# 用法：scripts/sync.sh [插件仓库路径]
set -e
SRC="${1:-$(dirname "$0")/../../CodeBuddy-agentic-router}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DST="$ROOT/plugins/agentic-router"

if [ ! -f "$SRC/.codebuddy-plugin/plugin.json" ]; then
  echo "✗ 源目录不是插件仓库：$SRC（未找到 .codebuddy-plugin/plugin.json）"
  exit 1
fi

VER=$(python3 - "$SRC/.codebuddy-plugin/plugin.json" <<'PY'
import json, sys

with open(sys.argv[1], encoding='utf-8') as f:
    print(json.load(f)['version'])
PY
)
echo "同步 agentic-router v$VER → $DST"
mkdir -p "$DST"
rsync -a --delete \
  --exclude '.git' --exclude '.DS_Store' --exclude '*.tmp' --exclude 'node_modules' \
  "$SRC/" "$DST/"

# marketplace.json 和 README 里的版本号与插件保持一致
python3 - "$VER" "$ROOT/.codebuddy-plugin/marketplace.json" "$ROOT/README.md" <<'PY'
import json, re, sys

ver, marketplace_path, readme_path = sys.argv[1:]
with open(readme_path, encoding='utf-8') as f:
    readme = f.read()

pattern = re.compile(
    r'^(?P<prefix>\| \[agentic-router\]\([^)]+\) \| )'
    r'(?P<version>[^ \t|]+)(?P<suffix>[ \t]*\|.*)$',
    re.MULTILINE,
)
readme, readme_matches = pattern.subn(
    lambda match: f"{match.group('prefix')}{ver}{match.group('suffix')}",
    readme,
)
if readme_matches != 1:
    raise SystemExit(
        f'Expected exactly one agentic-router row in README, found {readme_matches}'
    )

with open(marketplace_path, encoding='utf-8') as f:
    d = json.load(f)
plugins = [pl for pl in d['plugins'] if pl['name'] == 'agentic-router']
if len(plugins) != 1:
    raise SystemExit(
        f'Expected exactly one agentic-router entry in marketplace.json, found {len(plugins)}'
    )
plugins[0]['version'] = ver

with open(marketplace_path, 'w', encoding='utf-8') as f:
    json.dump(d, f, ensure_ascii=False, indent=2)
with open(readme_path, 'w', encoding='utf-8') as f:
    f.write(readme)
print('marketplace.json 版本已同步为', ver)
print('README 版本已同步为', ver)
PY

echo ""
echo "后续步骤："
echo "  1) 确认改动: git -C \"$ROOT\" status"
echo "  2) 提交推送: git -C \"$ROOT\" add -A && git -C \"$ROOT\" commit -m \"agentic-router v$VER\" && git -C \"$ROOT\" push"
echo "  3) 插件仓库打 tag: git -C \"$SRC\" tag agentic-router--v$VER && git -C \"$SRC\" push --tags"
