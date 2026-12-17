# Rendered Alien Example Views (`docs/rendered/`)

This directory holds **auto-generated, read-only views** of a small curated set of **10 representative Alien examples** (`examples/*.aln`), rendered across all 9 human-readable target syntaxes by `build/alien-render` (`1.13 MiB` total across 90 files).

> **Do not edit files in `docs/rendered/` by hand.** Edit the canonical `.aln` sources under `examples/` and regenerate with `make render-src`.

## Why Only Curated Examples Are Checked In

Rendering the entire compiler, tools, and standard library into 9 languages previously inflated the repository with over 5,000 generated files (~747 MB). Checking in only a focused showcase keeps working trees and shallow Git clones fast and lean (note: full-history clones still fetch historical blobs prior to pruning) while still letting reviewers browse idiomatic rendered Alien code directly on GitHub. You can render **any** `.aln` file in the repository on demand in milliseconds.

## Curated Showcase Examples (10 Files)

- **`examples/hello_pure.aln`:** Pure typed functions and zero-capability entrypoints.
- **`examples/crypto_ct_verified.aln`:** Constant-time verified cryptography (`--ct-leaf` and Lean contracts).
- **`examples/linear_vecn_par_demo.aln`:** Affine `!vec` ownership, SIMD vectors, and fork-join parallelism.
- **`examples/macros_demo.aln`:** Hygienic `defmacro` syntax extensions.
- **`examples/multicore_actors.aln`:** Erlang-style multicore actors and message passing.
- **`examples/newtypes_demo.aln`:** Zero-cost nominal `newtype` wrappers and type safety.
- **`examples/remote_jit_tcp.aln`:** Live JIT code evaluation over TCP.
- **`examples/tcp_actors.aln`:** Concurrent TCP server using actors.
- **`examples/traits_demo.aln`:** Static monomorphized traits and trait bounds.
- **`examples/traits_fs_demo.aln`:** Traits paired with explicit `!fs` capability annotations.

## Supported Target Syntax Directories

- **`py/`:** Python 3 (PEP 484, `.py`, `dataclass` structs/ADTs, `match`, `ast.parse`-validated).
- **`js/`:** JavaScript (JSDoc, `.js`, `node --check`-validated).
- **`ts/`:** TypeScript (JSDoc, `.ts`, typed interfaces and namespaces).
- **`rust/`:** Rust-style (`.rs`, `///` rustdoc comments, `pub enum` / `pub struct` / `match`).
- **`go/`:** Go (`.go`, `//` godoc comments, generics and sealed interfaces, `gofmt`-validated).
- **`erlang/`:** Erlang (`.erl`, `%%` comments, `-module`/`-export`/`-record`, native `spawn`/`!`/`receive`).
- **`cpp/`:** C++20 (`.cpp`, `namespace`, `struct`/`std::variant`, `std::optional`, `g++ -std=c++20`-validated).
- **`swift/`:** Swift (`.swift`, `///` docblocks, structs/enums/switch).
- **`kotlin/`:** Kotlin (`.kt`, `/** ... */` KDoc, data classes/sealed interfaces/when).

## Rendering Any `.aln` File On Demand

Render a single file to stdout (or a file) in any supported language without touching the repository:

```bash
./build/alien-render --lang py --file src/xa_air.aln
./build/alien-render --lang rust --file lib/db/aql.aln
./build/alien-render --lang ts --file examples/alienpic/alienpic.aln
```

Regenerate the curated `docs/rendered/` example views (or optionally render the full modular source tree locally into an untracked directory):

```bash
make render-src                                            # update curated examples/*.aln (9 langs, default)
RENDER_LANGS="py rust go" make render-src                  # update selected languages only
PATH="$PWD/build:$PATH" ./build/alien-run --lib-dir lib tools/scripts/render-src.aln --all --out-dir /tmp/views  # render legacy modular src/tools/lib/examples selection locally (must target an --out-dir outside docs/rendered)
```

See [CLI & Tooling: Human Code-Review Rendering](../cli-and-tooling.md#7-human-code-review-rendering--git-diffs-alien-render) for full `alien-render` options and `git diff` integration.
