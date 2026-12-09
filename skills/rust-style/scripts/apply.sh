#!/usr/bin/env bash
# 把规范的 lint / clippy / rustfmt 配置装进一个 Rust 项目,或更新已经装过的。
#
#   bash apply.sh --app [项目目录]     应用:只在一个程序里用的代码
#   bash apply.sh --lib [项目目录]     库:给别的项目用的代码,多守对外 API 那几条
#   bash apply.sh [项目目录]           更新(是 app 还是 lib 记在标记里)
#   bash apply.sh --check [项目目录]   只检查:装过、没被手改、不落后于本仓库。有出入退出码 1,给 CI 用
#
# 项目目录缺省是当前目录,要有 Cargo.toml。只动三个文件里「>>> rust-style-kit」到「<<< rust-style-kit」之间的内容,其余是项目自己的:
#   Cargo.toml      [workspace.lints](工作区)或 [lints](单个 crate);工作区的成员缺 [lints] workspace = true 的补上
#   clippy.toml     阈值和禁用的方法
#   rustfmt.toml    行宽
# 和项目已有的配置冲突时一个字都不写,列出冲突退出。
set -euo pipefail

TEMPLATE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../template" && pwd)"
BEGIN='# >>> rust-style-kit'
END='# <<< rust-style-kit'
die() { echo "❌ $*" >&2; exit 1; }

KIND=; CHECK=; DIR=.
while [ $# -gt 0 ]; do
  case "$1" in
    --app|--lib) KIND="${1#--}" ;;
    --check) CHECK=1 ;;
    -h|--help) awk 'NR > 1 && !/^#/ { exit } NR > 1 { sub(/^# ?/, ""); print }' "$0"; exit 0 ;;
    -*) die "不认识的参数 $1(用 --help 看用法)" ;;
    *) DIR="$1" ;;
  esac
  shift
done
cd "$DIR"
[ -f Cargo.toml ] || die "$PWD 没有 Cargo.toml"

# 装过的话,种类记在开始标记里
installed="$(tr -d '\r' <Cargo.toml | sed -n "s/^$BEGIN (\(app\|lib\)).*/\1/p" | head -n 1)"
[ -n "$CHECK" ] && [ -z "$installed" ] && die "$PWD 还没装过"
KIND="${KIND:-$installed}"
[ -n "$KIND" ] || die "第一次装要说明是 --app(应用)还是 --lib(库)"

if grep -q '^\[workspace[].]' Cargo.toml; then TABLE=workspace.lints; else TABLE=lints; fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# 文件里标记以外的内容
outside() { [ ! -f "$1" ] || tr -d '\r' <"$1" | awk -v b="$BEGIN" -v e="$END" 'index($0, b) == 1 { skip = 1 } !skip { print } index($0, e) == 1 { skip = 0 }'; }

# 生成 $work/<文件>:有标记就原地换掉,没有就接在末尾
render() { # $1=文件 $2=内容
  {
    echo "$BEGIN ($KIND):由 rust-style-kit 的 apply.sh 生成,别手改,改了会被覆盖"
    cat "$2"
    echo "$END"
  } >"$work/block"
  if [ -f "$1" ] && grep -q "^$BEGIN" "$1"; then
    grep -q "^$END" "$1" || die "$1 里有开始标记、没有结束标记"
    tr -d '\r' <"$1" | awk -v b="$BEGIN" -v e="$END" -v f="$work/block" '
      index($0, b) == 1 { while ((getline line < f) > 0) print line; skip = 1 }
      !skip { print }
      index($0, e) == 1 { skip = 0 }' >"$work/$1"
  else
    { outside "$1"; [ ! -s "$1" ] || echo; cat "$work/block"; } >"$work/$1"
  fi
}

# ── 冲突:同一张表 / 同一个键在标记外面又写了一遍,TOML 会解析失败 ──
conflicts=()
while read -r header; do
  [ -z "$header" ] || conflicts+=("Cargo.toml 已有 $header:把里面的 lint 删掉,要保留的等装好后写到结束标记下面")
done < <(outside Cargo.toml | grep -oE "^\[$TABLE(\.(rust|clippy))?\]" | { [ "$TABLE" = lints ] && cat || grep -v '^\[lints\]'; } || true)
for f in clippy.toml rustfmt.toml; do
  while read -r key; do
    if grep -qE "^$key *=" <<<"$(outside "$f")"; then conflicts+=("$f 已有 $key:删掉你的那一行(规范里有同一项)"); fi
  done < <(sed -n 's/^\([a-z_-]*\) *=.*/\1/p' "$TEMPLATE/$f")
done
for f in .clippy.toml .rustfmt.toml; do [ ! -f "$f" ] || conflicts+=("有 $f:改名成 ${f#.},两个同时存在时只有一个生效"); done
if [ "${#conflicts[@]}" -gt 0 ]; then printf '❌ %s\n' "${conflicts[@]}" >&2; die "有冲突,什么都没改"; fi

# ── 生成 ──
awk -v kind="$KIND" '$0 == "#[lib]" { skip = (kind != "lib"); next } $0 == "#[/lib]" { skip = 0; next } !skip { print }' "$TEMPLATE/lints.toml" \
  | sed "s/^\[lints\./[$TABLE./" >"$work/lints"
render Cargo.toml "$work/lints"
render clippy.toml "$TEMPLATE/clippy.toml"
render rustfmt.toml "$TEMPLATE/rustfmt.toml"

# 工作区里没继承 lints 的成员:不写这一行,上面的配置对它不起作用。
# 要在根上的 [workspace.lints] 写好之后调:根上没有、成员却写了继承的话,cargo 连项目都读不出来。
find_members() {
  [ "$TABLE" = workspace.lints ] || return 0
  cargo metadata --no-deps --format-version 1 --offline >"$work/metadata" 2>"$work/err" || { cat "$work/err" >&2; die "cargo 读不出这个工作区"; }
  grep -oE '"manifest_path":"[^"]*"' "$work/metadata" | sed -e 's/.*:"//' -e 's/"$//' -e 's#\\\\#/#g' | while read -r manifest; do
    grep -qE '^\[lints\]|^lints\.workspace' "$manifest" || echo "$manifest"
  done
}

# ── 检查或写入 ──
changed=()
for f in Cargo.toml clippy.toml rustfmt.toml; do
  if [ ! -f "$f" ] || ! tr -d '\r' <"$f" | cmp -s - "$work/$f"; then changed+=("$f"); fi
done
if [ -n "$CHECK" ]; then
  for f in ${changed[@]+"${changed[@]}"}; do echo "❌ $f 和规范不一致(手改过,或者规范更新了)" >&2; done
  [ "${#changed[@]}" -eq 0 ] || die "运行 apply.sh 更新"
  members="$(find_members)"
  [ -z "$members" ] || die "这些成员没有继承工作区的 lints,运行 apply.sh 补上:$members"
  echo "✅ 和规范一致($KIND)"
  exit 0
fi
for f in ${changed[@]+"${changed[@]}"}; do cat "$work/$f" >"$f"; echo "  写入 $f"; done
members="$(find_members)"
while read -r m; do
  [ -n "$m" ] || continue
  printf '\n[lints]\nworkspace = true\n' >>"$m"; echo "  $m 继承工作区的 lints"
done <<<"$members"
[ "${#changed[@]}" -gt 0 ] || [ -n "$members" ] || echo "  没有要改的"
echo "✅ 完成($KIND)。接着跑:cargo clippy --workspace --all-targets --all-features -- -D warnings"
