---
name: rust-style
description: Use when writing, changing or reviewing Rust code in a project that follows the Google Rust Style Guide or has a rust-style-kit block in Cargo.toml; when naming Rust types, functions, constructors or files, designing a function signature or public API, or deciding whether a style exception is justified; and when setting up or updating clippy, rustfmt and lint config for a Rust project.
---

# Rust 代码规范

依据 [Google Rust 风格指南](https://google.github.io/styleguide/rustguide.html)(2026-12-03 版,去掉只适用于 Chrome / Android / Fuchsia 的条目)。

**clippy 全绿只说明做完了一半。** 指南约一半的条目 clippy 查不出来,下面这张表就是那一半里最容易漏的。
lint 的阈值不是规范:clippy 放过一个 `bool` 参数,不等于规范允许。

给项目装配置、升级配置、接入老项目 → 读 `references/setup.md`。

## 先看是应用还是库

`Cargo.toml` 里的标记写着:`# >>> rust-style-kit (app)` 或 `(lib)`。没装的看有没有别的项目依赖它。

- **库**:对外 API 的条目必须照做。
- **应用**:对外 API 的条目是强烈建议,简单直接优先,不为「以后可能」做抽象。命名、文件组织、签名这些照样全部适用。

## 交付前逐条过

写完、clippy 过了之后,把**你改过的每个文件**按这张表过一遍,再说完成。

| 看什么 | 要的样子 | 不要 |
|---|---|---|
| 返回 `Result` 的构造函数 | `Mailer::try_new(..)`;有多个时 `try_new_with_proxy(..)` | `Mailer::new(..) -> Result` |
| 从文本得到一个值 | `impl FromStr for Endpoint`,调用处 `text.parse()` | 自己写 `Endpoint::parse(&str)` |
| 值到值的转换 | `from_xxx()` 配同语义的 `From`;会失败的实现 `TryFrom` | 自创的 `convert_xxx` |
| `bool` 参数,**一个也算** | `render(page, Theme::Dark)` | `render(page, true)` |
| 名字 | `AccountManager`、`request`、`message`、`index`、`directory` | `AccountMgr`、`req`、`msg`、`idx`、`dir` |
| 文件名 | 跟主要类型走:`SessionStore` → `session_store.rs` | `store.rs`、`mgr.rs`、`utils.rs` |
| 一个文件放哪些类型 | 一个主要类型,加上**只在它的方法签名或字段里出现**的类型:`session_store.rs` = `SessionStore` + 它的 `Expiry`、`StoreUsage`、`SessionNotFound`;`store_options.rs` = `StoreOptions` + 解析它的错误。被两个以上的文件用到的,才有自己的文件 | `SessionStore` 和 `StoreOptions` 挤在一起;十来行的 `session_not_found.rs`、`store_usage.rs` |
| `lib.rs` / `mod.rs`(有子模块时) | 只有模块声明和 `pub use` | 实现代码 |
| 多个返回值、多字段的中间数据 | 有名字的结构体:`Upload { path, size }` | `(PathBuf, u64)`、`Vec<(String, u64, bool)>` |
| `.parse()` / `.into()` / 长迭代链的结果 | 类型标在变量上:`let port: u16 = text.parse()?;` | `text.parse::<u16>()?` |
| `for` 的头 | 先赋给有名字的变量:`let stale_sessions = …; for session in stale_sessions` | `for session in sessions.iter().filter(..).map(..)` |
| 先判断再取值 | `if let Some(value) = option` / `let … else` | `if option.is_some() { option.expect(..) }` |

名字里可以留的缩写有三类:维基百科上查得到的通用缩写(`Http`、`Id`、`Url`、`Ttl`)、标准库自己的叫法(`len`、`min`、`max`、`fmt` 的 `f`)、
项目外的 Rust 程序员也不会看错的常用短写(`Repo`、`Config`、`Stats`、`Info`)。靠删掉单词中间的字母得来的(`Mgr`、`Svc`、`msg`、`qty`)都不算。
单行闭包的参数(`|row| row.id`、`|e| …`)、下标 `i`、泛型参数 `T` 不受限。

整改已有代码时,表里每一条都要改,包括函数签名和文件名:「行为不变」指程序做的事不变,不是签名不变;调用处跟着一起改。
已经发布给别人用的库例外:破坏下游的改动先列出来问,不直接改。

## 其余要判断的

- **错误用哪种**:原因一眼就明白 → `Option`;调用方要知道为什么失败 → `Result`;只可能是程序写错 → `panic!`(`expect("为什么不会发生")`)。
- **`Rc` / `Arc`**:先想独占和借用。确实要共享(线程、异步任务要 `'static`)才用,并在类型的文档里写一句谁和谁共享。
- **trait**:只为泛型约束、`dyn`、扩展外部类型而定义,不用来分类整理代码。给外部类型加方法的 trait 名字带 `Ext`。
- **newtype**:容易传混的同类型值(两个 `Uuid`、两个 `u64`)包一层;类型别名不防混。
- **库的参数和返回值**:只遍历就收 `impl IntoIterator`;本来就要造 `Vec` 的返回 `Vec` 没问题。应用里切片和 `Vec` 都行。
- **库的 `#[non_exhaustive]`**:clippy 会要求全加。属于例外的不加,用 `#[expect(.., reason)]` 写明:只有两种状态的枚举、描述客观事物不会再变的类型、要让调用方写 `..Default::default()` 的选项结构体。
- **宏**:能用函数、泛型解决就不写宏;要写优先 `macro_rules!`。
- **注释**:说代码没说的(为什么这样、什么情况下会怎样),不复述函数名。

## 例外

项目 `AGENTS.md` 里记下的例外**照着保留**,不顺手「修掉」。

要加新的例外,得落在下面之一,并写在代码旁边(`#[expect(.., reason = "…")]` 或注释)和 `AGENTS.md` 的例外清单里:

1. 指南那一条自己列了这个例外 → 引条目名和原句。先去原文核对:指南会改,例外可能已经删了。
2. 指南的理由在这个项目不成立 → 写清是哪条理由、为什么不成立,并注明「本项目的取舍」,不冒充指南允许。

「改起来麻烦」「现在能跑」「clippy 没报」都不是例外。
