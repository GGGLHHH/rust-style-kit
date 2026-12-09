# rust-style-kit

Rust 项目共用的代码规范,依据 [Google Rust 风格指南](https://google.github.io/styleguide/rustguide.html)。给人用,也给编码代理用。

指南约一半的条目工具能守,另一半要靠判断,所以分成两部分:

| 部分 | 管什么 | 在哪 |
|---|---|---|
| 配置 | 工具能守的:clippy、rustfmt,每条写了守的是什么 | `skills/rust-style/template/`,用 `apply.sh` 装进项目 |
| skill | 工具守不了的:命名、构造函数、文件组织、签名、什么算合理的例外 | `skills/rust-style/SKILL.md` |

## 用在一个项目里

要 Rust 1.81 以上、bash(Windows 上用 Git Bash)。

**1. 装配置**

```bash
git clone https://github.com/GGGLHHH/rust-style-kit
bash rust-style-kit/skills/rust-style/scripts/apply.sh --app <项目目录>   # 应用
bash rust-style-kit/skills/rust-style/scripts/apply.sh --lib <项目目录>   # 给别的项目用的库,多守对外 API 那几条
```

只写 `Cargo.toml`、`clippy.toml`、`rustfmt.toml` 里带标记的一段,其余不动;和现有配置冲突时什么都不写,只列出冲突。
justfile、CI、`AGENTS.md` 怎么接,老项目怎么分步接入,见 [references/setup.md](skills/rust-style/references/setup.md)。

**2. 装 skill**

Claude Code:

```bash
claude plugin marketplace add GGGLHHH/rust-style-kit
claude plugin install rust-style-kit@rust-style-kit
```

别的代理(Codex、Cursor、Gemini CLI …):`npx skills add GGGLHHH/rust-style-kit`。
想让项目里的人都用同一版:把 `skills/rust-style/` 整个复制进项目的 `.claude/skills/`(或 `.agents/skills/`)。

装好后可以直接跟代理说「按 rust-style 给这个项目装上配置」「按 rust-style 整改这个文件」。

**3. 升级**

更新本仓库(或插件),在项目里重跑 `apply.sh .`,看 `git diff`。`apply.sh --check .` 只检查不改,可以放进 CI。

## 效果

同样的任务交给同一个模型,项目里都装了这套 lint、都写了「遵循 Google Rust 风格指南」,只差有没有 skill:

| 三个小任务合计(写模块、写库、整改旧代码) | 没有 skill | 有 skill |
|---|---|---|
| 返回 `Result` 的构造函数叫 `new` | 1 | 0 |
| 自己写 `parse` 函数,不实现 `FromStr` | 2 | 0 |
| 调用处看不懂的 `bool` 参数 | 2 | 0 |
| `parse::<T>()` | 4 | 0 |
| 元组返回值、元组当数据行 | 3 | 0 |
| 文件名不跟类型走,或几个主要类型挤一个文件 | 3 个任务 | 0 |
| 用了缩写的任务 | 2 个 | 1 个(`secs`) |

两边 clippy 都是全绿的。skill 里的例子和这几个任务没有重名。

样本很小,只说明它对准了真实的失误,不是通用的评分。

## 维护

- **改规则**:能用 lint 守的放模板,不写进 skill。加一条 lint,要在 `tests/fixtures/violations.rs` 里违反一次。
- **改 skill**:先找到代理真的会犯的错再写,写完拿同样的任务重跑;不为「可能会」加内容。
- **测试**:`bash tests/run.sh`(查每条 lint 都真的会报、干净代码不误报、`apply.sh` 的各种情况)。
- **指南更新**:`bash tests/check-upstream.sh` 打印差异,每月自动跑一次。改完把新版本写进 `GUIDE_VERSION` 和 `SKILL.md` 开头。

## 许可

[MIT](LICENSE)。规则出自 Google 的指南(CC BY 3.0),见 [NOTICE](NOTICE)。和 Google 没有关系。
