---
name: write-rust
description: Use when writing, testing, or reviewing Rust code. Covers ownership, error handling, concurrency, Cargo checks, and benchmarking.
---

# Rust conventions

Start with the crate’s public contracts, existing dependencies, and CI configuration. They give context for the choices below.

## Types and APIs

- Enums express which states are valid, `Option<T>` represents absence, and a newtype such as `struct UserId(u64)` distinguishes values that share a representation. `From` and `TryFrom` make conversions discoverable. For an integer conversion that can fail, `.try_into()?` lets the caller handle an out-of-range value.
- Borrow when the caller retains ownership. Inputs such as `&str` and `&[T]` accept both owned and borrowed data. For path helpers, `impl AsRef<Path>` can be convenient. A borrowed return value works when its lifetime fits the caller’s needs.
- If several arguments travel together or are easy to transpose, a config struct can give them names. A builder can help when construction has several optional steps.
- Private fields and narrow visibility leave room to change a representation. Derives such as `Debug`, `Clone`, `Eq`, `Hash`, and `Default` are useful when their semantics fit the type. Consider `#[must_use]` for a result that is easy to discard by mistake and `#[non_exhaustive]` for a public enum expected to grow.

## Errors and sensitive data

- A fallible operation that callers can recover from is a good fit for `Result<T, E>` and `?`. If a panic would indicate a broken internal invariant, an `expect` message explaining the invariant makes diagnosis easier.
- Concrete library errors let callers match the cases they can handle. `thiserror` can derive these types and retain causes with `#[source]` or `#[from]`. At an application boundary, `anyhow::Context` can identify the operation that failed.
- Logging at the point that handles a failure avoids duplicate reports as the error propagates. For a best-effort operation, matching an expected benign error makes unexpected failures visible. `tracing::error!` or `log::error!` can record the relevant context and safe parts of the source chain.
- Error chains and derived `Debug` output can expose credentials, tokens, or personal data. Redacted fields and sanitized user-facing messages limit disclosure. For credentials, the project’s secret store or runtime environment keeps values out of source. Local development options include a gitignored `.env` with `dotenvy` and a `secrecy` wrapper for sensitive values.

## Implementation and performance

- Explicit match arms let the compiler point out variants that need attention as an enum evolves. For a single relevant pattern, `if let`, `matches!`, or `let ... else` can read more clearly. Early returns help keep the main path visible.
- Safe Rust is the usual starting point. Where an operation needs `unsafe`, a narrow safe API limits the code a reviewer needs to inspect. A `// SAFETY:` comment can identify the invariant and explain how the surrounding code upholds it.
- Borrowing can eliminate a `.clone()` or a temporary `Vec`. Iterating directly, using `enumerate()`, or reserving a known capacity with `Vec::with_capacity` can reduce allocation. `Cow<'_, str>` fits a result that can usually borrow but sometimes needs to own a string. `format!` is convenient when an owned, formatted string is the desired result.
- For shared ownership, `Rc` suits single-threaded code and `Arc` can share suitable values across threads. Choose `Send` and `Sync` bounds according to how the API moves or shares values.
- In async code, async I/O and timers let other tasks progress. In a Tokio application, `spawn_blocking` can isolate blocking calls. Dropping a synchronous lock guard before `.await` prevents it from being held while the task is suspended. An async lock can fit operations that span an await. Channels such as `mpsc` or `crossbeam` are useful when one task can own the data.
- For CPU-bound work, a representative benchmark can show whether Rayon, SIMD, or a different allocation strategy pays for its complexity. Serial benchmark runs with comparable inputs, compiler flags, and cache state make differences easier to attribute. Machine-specific flags such as `target-cpu=native` make sense when that machine represents the target.

## Dependencies, style, and documentation

- Prefer the standard library or a dependency already in `Cargo.toml` when it fits. For a new crate, maintenance, compatibility, overhead, and the implementation it replaces are useful criteria. A starting point for comparing options is [blessed.rs](https://blessed.rs).
- Common choices include `serde` and `serde_json` for JSON, `clap` for CLI arguments, and `indicatif` for progress on long-running commands. `Cargo.toml` records constraints, while `Cargo.lock` helps explain which versions were resolved.
- Follow nearby naming and module conventions. Simple accessors usually omit `get_`. Explicit imports make origins visible, while `use super::*` can keep small test modules readable. For a new module with children, `foo.rs` alongside `foo/` is a familiar layout.
- Module docs (`//!`) explain purpose. Item docs (`///`) can explain inputs, return values, and failure modes that a signature leaves open. A runnable example can clarify a complex API and double as a doc test. `cargo doc` renders the result.

## Tests and checks

- Prefer exercising observable behavior. Same-file `#[cfg(test)] mod tests` modules suit focused cases, and `tests/` suits callers using the crate’s public API. A regression case that fails on the old behavior helps demonstrate a fix. Tables work well for related examples, while `proptest` can explore a broad input space.
- Choose fixtures around the behavior under test. A fake service can make a network failure reproducible. A temporary filesystem or a real SQLite, Postgres, or MySQL instance can catch behavior a mock would miss.
- Choose Cargo checks that exercise the change and match the feature combinations the crate supports.

| Purpose | Typical command |
| --- | --- |
| Check types across targets | `cargo check --all-targets` |
| Build | `cargo build` |
| Run tests, including doc tests, when all features can be enabled together | `cargo test --all-features` |
| Match CI that treats Clippy warnings as errors | `cargo clippy --all-targets --all-features -- -D warnings` |
| Format or check formatting | `cargo fmt --all` or `cargo fmt --all -- --check` |

A targeted `#[allow(...)]` with a short reason can explain a Clippy false positive. For crates with language bindings, the project’s packaging check also exercises the consumer-facing build. Examples include `maturin develop --release --features python` in an activated virtual environment and `wasm-pack build --target web --out-dir web/pkg` for a web target. If a check is blocked, report which behavior remains unverified and why.
