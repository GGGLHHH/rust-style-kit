---
name: rust-hexagonal
description: Use when writing or changing a Rust service or library that talks to a database, message queue, HTTP API or other outside system - adding a feature, endpoint, repository or storage backend, making code testable without PostgreSQL, or when ports and adapters, hexagonal architecture or layering come up.
---

# Rust 六边形架构(端口与适配器)

核心 = 领域类型、端口 trait、用例,只用纯 Rust。框架、数据库、HTTP 客户端只出现在适配器里。组合根把两边接起来。依赖只向内指。

没有外部系统的代码(解析器、算法、命令行小工具)不套这个架构。

## 布局

单 crate(默认):

```
src/
  main.rs                    组合根:读配置、选实现、接线、起服务(库没有这一层)
  billing/                   一个业务模块
    mod.rs                   只有模块声明和 pub use
    invoice.rs               领域类型和它的规则
    invoice_repository.rs    端口 trait + 它的错误类型
    billing_service.rs       用例
    in_memory_invoice_repository.rs
    adapters/
      http.rs                路由、请求体 / 响应体、错误 → 状态码
      pg_invoice_repository.rs   PG 实现、数据库行结构
```

模块多了、有多个可执行文件,就把核心拆成独立 crate(`crates/core`),它的 `Cargo.toml` 里没有 axum / sqlx,编译器直接挡住。

库:没有组合根和 `http.rs`。PG 实现放 `adapters/` 或平铺的 `pg_<端口>.rs`,用例按泛型收端口。

## 交付前逐条过

| 看什么 | 要的样子 | 不要 |
|---|---|---|
| 领域类型 | 数据加规则方法,不 derive `Serialize` / `Deserialize` / `sqlx::FromRow` | `#[derive(Serialize, FromRow)] struct Invoice` 同时当响应体和数据库行 |
| 请求体、响应体、数据库行 | 适配器里各有各的结构体,和领域类型互相转换 | handler 直接 `Json(invoice)` |
| 业务规则 | 在领域类型的方法或用例里;handler 只解析请求、调用例、把错误映射成状态码 | handler 里 `if invoice.status != Status::Open` |
| 往老代码里加功能 | 你碰到的实体,它已有的规则一起挪进核心:加「退款」时,「作废」的状态检查也挪过去,对应的 handler 改成调用例 | 新规则在用例,老规则留在 handler 里写 SQL,同一个实体两套写法 |
| 端口的错误类型 | 自己的枚举;适配器把 `sqlx::Error` 转成它,原错误装进 `Box<dyn Error + Send + Sync>` 当 source | `Database(#[from] sqlx::Error)`:端口和公开 API 认识了 sqlx,换库或升 sqlx 就是破坏性变更 |
| 端口放哪 | 用它的模块里(用例旁边) | 放在 PG 实现旁边,或单独的 `traits.rs` |
| 内存实现 | 正式实现,放核心:没配数据库时用它起服务,测试也用它 | 只在 `#[cfg(test)]` 里写一个假实现 |
| 契约测试 | 一组 `async fn xxx_contract(repository: &impl Port)`,内存实现和 PG 实现各调一遍;PG 那组标 `#[ignore = "要 TEST_DATABASE_URL"]` | 没配环境变量就 `return`,看起来是通过;两个实现各写各的测试 |
| 应用里怎么持有端口 | `Arc<dyn Port>`,启动时按配置选实现;trait 用 `#[async_trait]`(原生 `async fn` 的 trait 不能 `dyn`) | 用例自己 `PgPool::connect`、读环境变量 |
| 库里怎么持有端口 | 用例收泛型 `BillingService<R: InvoiceRepository>`;端口保持 dyn 兼容,并给 `Arc<T>`、`Box<T>` 写转发实现,每个方法都转发 | 库内部写死 `Arc<dyn …>` |
| 守住分层 | 每个这类项目都装,布局平铺的也装:把本 skill 目录下的 `template/architecture.rs` 复制到 `tests/architecture.rs`,按布局改 `RULES`(PG 实现是平铺的 `pg_*.rs` 时 `except` 写 `["pg_"]`),跑 `cargo test --test architecture` | 「结构简单 / 只有一层」就不装:下一次改动在用例里 `use sqlx` 没人拦 |

## 例外

只有和上表「要的样子」不一样的做法才是例外:写进 AGENTS.md 的例外清单,说明理由。照表做的不用记。
