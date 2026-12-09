---
name: write-go
description: Use when writing, testing, or reviewing Go code. Covers error handling, structured logging, interface design, and Go test conventions.
---

# Go conventions

Use the module’s Go version and nearby code to decide which conventions fit.

## Code and APIs

- When a function takes a context, `ctx context.Context` is the conventional first parameter. For its other inputs, a small interface defined by the caller lets the implementation return a concrete type. Exported signatures are easier to use when their parameter types are accessible to other packages.
- Constructors usually establish the invariants their methods rely on. A nil check adds value when callers can omit a dependency or use the zero value. Short doc comments help explain exported behavior, particularly a non-obvious zero value or constructor default.
- Explicit return values and early `if err != nil` returns keep the successful path easy to follow. An expressionless `switch` can make several related conditions easier to scan.
- Prefer `any` for an unconstrained value and `math/rand/v2` for non-cryptographic randomness when the module supports them. In Go 1.26 and later, `new(42)` is a concise way to get a pointer to a literal value.
- A reusable `http.Client` with timeouts suited to the operation makes the waiting policy explicit. For stored wall-clock timestamps, `time.Now().UTC()` gives a consistent representation. For elapsed time, `start := time.Now()` and `time.Since(start)` preserve the monotonic reading.

## Errors and logging

- Wrap an error where the caller would benefit from knowing which operation failed. For example, `fmt.Errorf("load settings: %w", err)` preserves the cause for callers. If a best-effort operation fails and processing continues, a structured log at that decision point can explain what happened.
- With the default logger, package-level calls such as `slog.Error("Failed to capture pageview", "error", err)` keep the message stable and the error searchable. A component with an injected logger can use the same message and fields.

## Tests

- A common layout is `Test<Function>` or `Test<Type>_<Method>`, with named subtests for successful and failing cases. Testing through an exported API keeps tests useful across refactors. A constructor with observable validation or defaults can be worth testing directly.
- In suites using Testify, `require` fits assertions whose failure makes the rest of the case meaningless. When the error text is part of the contract, `require.EqualError` checks it precisely. In a failure case such as `_, err := Parse(input)`, discarding the value makes sense when the error is what the test exercises.
- Prefer `t.Parallel()` at the start of top-level tests. Give each test its own mutable fixtures so tests can run together. Keep a top-level test sequential when it needs to change process-wide state, such as with `t.Setenv`. Subtests run sequentially by default within their parent.
- Prefer `-race` for focused test runs to catch data races early. For example, `go test -race -run '^TestParse$' .` runs `TestParse` and its subtests in the current package with the race detector enabled.
- On supported Go versions, `t.Context()` ties cancellation to the test lifecycle.
- Channels or an `errgroup.Group` let a test wait for work to finish. For timer-driven code, `testing/synctest` can advance virtual time, so assertions don’t depend on how quickly the machine runs.
- For an exported test helper, a package-local `TestingT` interface can name just the methods it calls. That keeps the helper usable across test types without coupling its callers to a shared test utility package.
