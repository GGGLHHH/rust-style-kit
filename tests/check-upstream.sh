#!/usr/bin/env bash
# Google 的指南有没有更新。有就打印差异、退出码 1:对着差异改 SKILL.md 和模板,再把新版本写进 GUIDE_VERSION。
# 值得盯:2026-12-03 那一版删掉了 catch_unwind 的例外,之前引用它的项目一夜之间就没了依据。
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
read -r known date <GUIDE_VERSION
api=https://api.github.com/repos/google/styleguide
auth=()
[ -z "${GITHUB_TOKEN:-}" ] || auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
response="$(curl -fsSL ${auth[@]+"${auth[@]}"} "$api/commits?path=rustguide.md&per_page=1")"
latest="$(grep -m 1 -oE '"sha": *"[0-9a-f]{40}"' <<<"$response" | grep -oE '[0-9a-f]{40}')"
if [ "$latest" = "$known" ]; then echo "✅ 指南没有更新($date)"; exit 0; fi
raw=https://raw.githubusercontent.com/google/styleguide
echo "指南更新了:$known → $latest"
diff -u <(curl -fsSL "$raw/$known/rustguide.md") <(curl -fsSL "$raw/$latest/rustguide.md") || true
exit 1
