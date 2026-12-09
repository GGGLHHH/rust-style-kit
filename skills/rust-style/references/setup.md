# 给项目装上这套配置

要 Rust 1.81 以上(`#[expect]` 从这一版起稳定)。脚本在本 skill 目录的 `scripts/apply.sh`,要 bash(Windows 上用 Git Bash)和 cargo。

## 新项目

```bash
bash <skill 目录>/scripts/apply.sh --app .    # 只在一个程序里用的代码
bash <skill 目录>/scripts/apply.sh --lib .    # 给别的项目用的库
```

它往 `Cargo.toml`、`clippy.toml`、`rustfmt.toml` 各写一段带标记的内容,工作区的成员自动补上 `[lints] workspace = true`。标记外面是项目自己的,
不会动。项目要多开的 clippy lint 写在 `Cargo.toml` 结束标记的**下一行**。一个工作区只能选一种:有任何一个成员是给外面用的库,就选 `--lib`。

然后把这几样接上:

1. **命令**(有 justfile 就放进去):

   ```just
   # 指南要求、但只有 nightly rustfmt 支持的三项
   google_fmt := "imports_granularity=Module,hex_literal_case=Lower,format_macro_matchers=true"

   lint:
       cargo fmt --all -- --check
       cargo +nightly fmt --all -- --check --config {{google_fmt}}
       cargo clippy --workspace --all-targets --all-features -- -D warnings

   fmt:
       cargo fmt --all
       cargo +nightly fmt --all -- --config {{google_fmt}}
   ```

   nightly 只用它的格式化:`rustup toolchain install nightly --profile minimal --component rustfmt`。不想装就去掉那两行,别的不受影响。

2. **CI**:跑同样三条命令。`--config` 那一串要和 justfile 里的一样。

3. **`AGENTS.md`**(没有就建;也叫 `CLAUDE.md` 的两份保持一致)加一节:

   ```markdown
   ## 代码风格

   遵循 Google Rust 风格指南,写法和判断标准见 rust-style skill。本项目是应用(或:库)。
   每个改动过 `just lint`;lint 配置由 rust-style-kit 生成,标记里的内容不手改。

   ### 例外

   - (哪里、什么例外、依据)
   ```

## 已有的项目

先看会报多少,再决定怎么接:

1. 跑 `apply.sh`。和现有配置冲突时它什么都不写,只列出冲突;照提示删掉重复的项再跑。
2. 让工具先改掉能自动改的(`must_use_candidate` 常占一大半):
   `cargo clippy --fix --allow-dirty --workspace --all-targets --all-features`,然后 `cargo fmt --all`。
3. 按类统计剩下的:
   `cargo clippy --workspace --all-targets --all-features 2>&1 | grep '^warning' | sort | uniq -c | sort -rn`。
4. 一次清不完的某一条:在 crate 根写 `#![expect(clippy::xxx, reason = "存量 N 处,分批改")]`,别去改标记里的内容。清完后 `expect` 会自己报出来,删掉它。
5. clippy 干净之后,再按 `SKILL.md` 的表过命名、文件组织、签名。这部分改动大,和 lint 分开提交。

有 FFI / 系统调用的模块:在模块顶上写 `#![expect(unsafe_code, reason = "…")]`,每个 unsafe 块上写 `// SAFETY:`。

## 升级

更新 skill 之后重跑 `apply.sh .`(不用再说是应用还是库),看 `git diff`,再过一遍 `just lint`。
`apply.sh --check .` 只检查不改,手改过或落后了退出码是 1。

## 标记里的内容不合适怎么办

- 某一处代码确实是例外 → 那一处 `#[expect(.., reason = "…")]`。
- 整个项目都不要某一条 → crate 根 `#![expect(..)]` 或 `#![allow(.., reason = "…")]`(后者会触发 `allow_attributes`,要一起写上)。
- 要比这里更严 → 结束标记下面加;要彻底禁止 unsafe,crate 根写 `#![forbid(unsafe_code)]`。
- 要加自己的 `disallowed-methods`:TOML 一个键只能写一次,`clippy.toml` 里放不下第二份。把方法提给 rust-style-kit,或者用 `disallowed-types` / `disallowed-macros`。
