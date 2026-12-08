# Rendered Alien Source Views (`docs/rendered/`)

This directory contains **auto-generated, human-readable views** of Alien's own modular `.aln` source files, rendered directly by `build/alien-render` with `;;` docblocks preserved. Developers can browse or review the compiler, tools, standard macro library, and examples in their preferred language while the repository stays 100% pure S-expression Alien.

> **Do not edit files in `docs/rendered/` by hand.** Edit the canonical `.aln` sources (`src/`, `tools/`, `lib/`, `examples/`) and regenerate incrementally.

## Directory Layout

Each language subdirectory mirrors the modular source layout (`src/` excluding assembled `src/xa_compiler_all.aln`, plus `tools/`, `lib/`, and `examples/`):

| Directory | Language | Extension | Notes |
|---|---|---|---|
| `py/` | Python 3 (PEP 484) | `.py` | `#` docblocks, `dataclass` structs/ADTs, `match`, `ast.parse`-validated |
| `js/` | JavaScript (JSDoc) | `.js` | `/** ... */` docblocks, `node --check`-validated |
| `ts/` | TypeScript | `.ts` | `/** ... */` docblocks, typed interfaces & namespaces |
| `rust/` | Rust-style | `.rs` | `///` rustdoc comments, `pub enum` / `pub struct` / `match` |
| `go/` | Go | `.go` | `//` godoc comments, generic structs & sealed interfaces, `gofmt`-validated |
| `erlang/` | Erlang | `.erl` | `%%` doc comments, `-module`/`-export`/`-record`, tagged-tuple ADTs, native `spawn`/`!`/`receive` |
| `cpp/` | C++20 | `.cpp` | `///` docblocks, `namespace`, `struct`/`std::variant` ADTs, `std::optional`, `g++ -std=c++20`-validated |
| `swift/` | Swift | `.swift` | `///` docblocks, structs/enums/switch |
| `kotlin/` | Kotlin | `.kt` | `/** ... */` KDoc, data classes/sealed interfaces/when |

## Incremental Regeneration

`make all` automatically re-renders any changed `.aln` source files via `./tools/scripts/render-src.aln` (pass `NO_RENDER=1` to skip). You can also invoke it directly:

```bash
make render-src                                    # incremental update (changed files only, -j 4)
RENDER_LANGS="py go" make render-src               # render selected languages via $RENDER_LANGS
./tools/scripts/render-src.aln --force -j 8        # force full regeneration
./tools/scripts/render-src.aln --langs "py go"     # render selected languages directly
```

See [CLI & Tooling: Human Code-Review Rendering](../cli-and-tooling.md#7-human-code-review-rendering--git-diffs-alien-render) for details.
