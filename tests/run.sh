#!/usr/bin/env bash
# 测试 apply.sh 和模板。要 cargo、clippy;不联网,只在临时目录里建项目。
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APPLY="$ROOT/skills/rust-style/scripts/apply.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export CARGO_TARGET_DIR="$work/target"

fails=0
check() { # $1=说明 $2=期望 $3=实际
  if [ "$2" = "$3" ]; then echo "  ok   $1"; else echo "  FAIL $1:期望 [$2],实际 [$3]"; fails=$((fails + 1)); fi
}
code() { local rc=0; "$@" >"$work/out" 2>&1 || rc=$?; echo "$rc"; }
crate() { # $1=目录 $2=lib.rs 的内容来自哪个夹具
  mkdir -p "$1/src"
  printf '[package]\nname = "%s"\nversion = "0.1.0"\nedition = "2024"\n' "$(basename "$1")" >"$1/Cargo.toml"
  cp "$ROOT/tests/fixtures/$2.rs" "$1/src/lib.rs"
}
lints_fired() { (cd "$1" && cargo clippy --offline --all-targets --message-format=json 2>/dev/null || true) | grep -oE '"code":\{"code":"[^"]*"' | sed -E 's/.*"code":"([^"]*)"$/\1/' | sort -u; }

echo "▶ 模板里的每条 lint 都真的会报"
for kind in app lib; do
  crate "$work/bad_$kind" violations
  bash "$APPLY" "--$kind" "$work/bad_$kind" >/dev/null
  lints_fired "$work/bad_$kind" >"$work/fired"
  wanted="$(awk -v b="[lints.rust]" '/^\[/ { prefix = ($0 == b) ? "" : "clippy::" } /^[a-z_]+ = / { print prefix $1 }' "$work/bad_$kind/Cargo.toml" | grep -vE '^(clippy::)?(name|version|edition)$')"
  for lint in $wanted clippy::disallowed_methods; do
    check "$kind $lint" yes "$(grep -qxF "$lint" "$work/fired" && echo yes || echo no)"
  done
done

echo "▶ 照规范写的代码不报"
for kind in app lib; do
  crate "$work/good_$kind" clean
  bash "$APPLY" "--$kind" "$work/good_$kind" >/dev/null
  # 应用模板不开 exhaustive_enums,夹具里那条 expect 会「没兑现」:只在库模板下编译它
  [ "$kind" = lib ] || sed -i.bak '/^#\[expect(/,/^)\]/d' "$work/good_$kind/src/lib.rs"
  check "$kind" 0 "$(cd "$work/good_$kind" && code cargo clippy --offline --all-targets -- -D warnings)"
  check "$kind 格式" 0 "$(cd "$work/good_$kind" && code cargo fmt -- --check)"
done

echo "▶ 更新、检查"
p="$work/good_app"
check "刚装完 --check 通过" 0 "$(code bash "$APPLY" --check "$p")"
printf 'print_stdout = "warn"\n' >>"$p/Cargo.toml"
check "自己加的 lint 写在结束标记下面" 0 "$(code bash "$APPLY" --check "$p")"
check "  而且生效" 0 "$(cd "$p" && code cargo clippy --offline)"
sed -i.bak 's/^unwrap_used = .*/unwrap_used = "allow"/' "$p/Cargo.toml"
check "手改了标记里的内容,--check 报错" 1 "$(code bash "$APPLY" --check "$p")"
bash "$APPLY" "$p" >/dev/null
check "不带种类就能更新" 0 "$(code bash "$APPLY" --check "$p")"
check "  自己加的还在" 1 "$(grep -c '^print_stdout' "$p/Cargo.toml")"
sed -i.bak 's/$/\r/' "$p/clippy.toml"
check "CRLF 检出的文件不算改动" 0 "$(code bash "$APPLY" --check "$p")"
bash "$APPLY" --lib "$p" >/dev/null
check "应用改成库" 1 "$(grep -c '^missing_docs' "$p/Cargo.toml")"

echo "▶ 工作区"
w="$work/ws"
mkdir -p "$w"
printf '[workspace]\nresolver = "3"\nmembers = ["one", "two"]\n' >"$w/Cargo.toml"
crate "$w/one" clean; crate "$w/two" clean
sed -i.bak '/^#\[expect(/,/^)\]/d' "$w/one/src/lib.rs" "$w/two/src/lib.rs"
printf '\n[lints]\nworkspace = true\n' >>"$w/two/Cargo.toml"
bash "$APPLY" --app "$w" >/dev/null
check "写成 [workspace.lints.*]" 2 "$(grep -c '^\[workspace\.lints\.' "$w/Cargo.toml")"
check "没继承的成员补上" 1 "$(grep -c '^\[lints\]' "$w/one/Cargo.toml")"
check "已经继承的不重复写" 1 "$(grep -c '^\[lints\]' "$w/two/Cargo.toml")"
check "能编过、没有警告" 0 "$(cd "$w" && code cargo clippy --offline --workspace --all-targets -- -D warnings)"
check "--check 通过" 0 "$(code bash "$APPLY" --check "$w")"
sed -i.bak '/^\[lints\]/,$d' "$w/one/Cargo.toml"
check "成员不再继承,--check 报错" 1 "$(code bash "$APPLY" --check "$w")"

echo "▶ 冲突和误用:什么都不写"
c="$work/conflict"
crate "$c" clean
printf '\n[lints.clippy]\nall = "warn"\n' >>"$c/Cargo.toml"
echo 'max_width = 120' >"$c/rustfmt.toml"
cp "$c/Cargo.toml" "$work/before"
check "已有同名的表 / 键" 1 "$(code bash "$APPLY" --app "$c")"
check "  两处都列出来" 2 "$(grep -cE 'lints.clippy|max_width' "$work/out")"
check "  没动 Cargo.toml" 0 "$(code cmp "$c/Cargo.toml" "$work/before")"
check "  没建 clippy.toml" no "$([ -e "$c/clippy.toml" ] && echo yes || echo no)"
crate "$work/fresh" clean
check "第一次装不说种类" 1 "$(code bash "$APPLY" "$work/fresh")"
check "没装过就 --check" 1 "$(code bash "$APPLY" --check "$work/fresh")"
mkdir "$work/empty"
check "不是 Rust 项目" 1 "$(code bash "$APPLY" --app "$work/empty")"

echo "▶ 架构测试模板(rust-hexagonal)"
a="$work/arch"
mkdir -p "$a/tests" "$a/src/billing/adapters"
printf '[package]\nname = "arch"\nversion = "0.1.0"\nedition = "2024"\n' >"$a/Cargo.toml"
printf '//! 组合根\nfn main() {}\n' >"$a/src/main.rs"
printf 'use sqlx::PgPool;\n' >"$a/src/billing/adapters/pg_invoice_repository.rs"
printf '//! 用例\n' >"$a/src/billing/billing_service.rs"
cp "$ROOT/skills/rust-hexagonal/template/architecture.rs" "$a/tests/"
bash "$APPLY" --app "$a" >/dev/null
check "照布局写的通过" 0 "$(cd "$a" && code cargo test --offline --test architecture)"
check "  模板本身没有警告" 0 "$(cd "$a" && code cargo clippy --offline --all-targets -- -D warnings)"
check "  模板本身的格式" 0 "$(cd "$a" && code cargo fmt -- --check)"
printf 'use sqlx::PgPool;\n' >"$a/src/billing/billing_service.rs"
check "核心里用了 sqlx 就红" 101 "$(cd "$a" && code cargo test --offline --test architecture)"
check "  指出是哪个文件哪一行" 1 "$(grep -c 'billing/billing_service.rs:1' "$work/out")"

echo
[ "$fails" -eq 0 ] || { echo "❌ $fails 项失败"; exit 1; }
echo "✅ 全部通过"
