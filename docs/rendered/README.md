# Rendered Alien Example Views (`docs/rendered/`)

This directory holds **auto-generated, read-only views** of **17 curated Alien examples** (10 showcase examples in `examples/*.aln` plus 7 step-by-step [Beginner Tutorial](../tutorial.md) lessons in `examples/tutorial/*.aln`), rendered across all 10 human-readable target syntaxes by `build/alien-render` (`1.43 MiB` total across 170 files), with **Alien-H (`.alh`)** listed first.

> **Do not edit files in `docs/rendered/` by hand.** Edit the canonical `.aln` sources under `examples/` and regenerate with `make render-src`.

## Why Only Curated Examples Are Checked In

Rendering the entire compiler, tools, and standard library into 9 languages previously inflated the repository with over 5,000 generated files (~747 MB). Checking in only a focused showcase keeps working trees and shallow Git clones fast and lean (note: full-history clones still fetch historical blobs prior to pruning) while still letting reviewers browse idiomatic rendered Alien code directly on GitHub. You can render **any** `.aln` file in the repository on demand in milliseconds.

## One Alien Snippet, Rendered into All 10 Languages

Below is a single self-contained snippet from [`examples/hello_pure.aln`](../../examples/hello_pure.aln) (a generic `Option` ADT plus `unwrap-or` with a `>= 0` refinement contract and `:when` pattern guard), followed by the verbatim output of `build/alien-render` for every supported target syntax.

### Canonical Alien (`.aln`)

```lisp
;; Optional value ADT representing absence (`None`) or a present payload (`Some`).
(data (Option a) (None) (Some (val a)))

;; Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract.
(def unwrap-or ((opt (Option i64)) (fallback i64 (>= fallback 0))) -> (i64 (>= result 0))
  (match opt
    (None fallback)
    ((Some v) :when (> v 0) v)
    ((Some _) fallback)))
```

### Alien-H ([`alien-h/examples/hello_pure.alh`](alien-h/examples/hello_pure.alh))

```rust
/// Optional value ADT representing absence (`None`) or a present payload (`Some`).
enum option<a> { none(), some(val: a) }

/// Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract.
pub fn unwrap_or(
  opt: option<i64>,
  fallback: i64 where fallback >= 0
) -> (i64 where result >= 0) {
  match opt {
    none => fallback,
    some(v) if v > 0 => v,
    some(_) => fallback,
  }
}
```

### Python 3 ([`py/examples/hello_pure.py`](py/examples/hello_pure.py))

```python
# [Alien pure view (python) | 1 fns, 1 structs | 0 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
A = TypeVar("A")

# Optional value ADT representing absence (`None`) or a present payload (`Some`).
@dataclass(frozen=True)
class None_(Generic[A]):
    pass

@dataclass(frozen=True)
class Some(Generic[A]):
    val: A

Option = None_[A] | Some[A]

# Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract.
def unwrap_or(opt: Option[int], fallback: int) -> int:
    assert (fallback >= 0), "requires"
    match opt:
        case None_():
            result = fallback
        case Some(v) if (v > 0):
            result = v
        case Some(_):
            result = fallback
    assert (result >= 0), "ensures"
    return result
```

### JavaScript ([`js/examples/hello_pure.js`](js/examples/hello_pure.js))

```javascript
// [Alien pure view (js) | 1 fns, 1 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.

/** Optional value ADT representing absence (`None`) or a present payload (`Some`). */
/** @template A @typedef {{ tag: "None" } | { tag: "Some", val: A }} Option */
/** @template A @returns {Option<A>} */
function None() { return { tag: "None" }; }
/** @param {A} val @template A @returns {Option<A>} */
function Some(val) { return { tag: "Some", val }; }

/** Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract. */
/** @param {Option<bigint>} opt @param {bigint} fallback @requires (fallback >= 0n) @ensures (result >= 0n) @returns {bigint} */
function unwrapOr(opt, fallback) {
  const __xar_m = opt;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "None")) {
    return fallback;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
    const v = __xar_m.val;
    if ((v > 0n)) {
      return v;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
    return fallback;
  }
  return null;
}
```

### TypeScript ([`ts/examples/hello_pure.ts`](ts/examples/hello_pure.ts))

```typescript
// [Alien pure view (ts) | 1 fns, 1 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.

/** Optional value ADT representing absence (`None`) or a present payload (`Some`). */
export type Option<A> = { tag: "None" } | { tag: "Some"; val: A };
export function None<A>(): Option<A> { return { tag: "None" }; }
export function Some<A>(val: A): Option<A> { return { tag: "Some", val }; }

/** Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract. */
/** @requires (fallback >= 0n) @ensures (result >= 0n) */
export function unwrapOr(opt: Option<bigint>, fallback: bigint): bigint {
  const __xar_m = opt;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "None")) {
    return fallback;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
    const v = __xar_m.val;
    if ((v > 0n)) {
      return v;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Some")) {
    return fallback;
  }
  return null;
}
```

### Rust ([`rust/examples/hello_pure.rs`](rust/examples/hello_pure.rs))

```rust
// [Alien pure view (rust) | 1 fns, 1 structs | 0 effectful]

/// Optional value ADT representing absence (`None`) or a present payload (`Some`).
#[derive(Debug, Clone, PartialEq)]
pub enum Option<A> {
    None,
    Some(A),
}

/// Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract.
pub fn unwrap_or(opt: Option<i64>, fallback: i64) -> i64 {
    debug_assert!((fallback >= 0));
    let result = {
        match opt {
            Option::None => {
                fallback
            }
            Option::Some(v) if (v > 0) => {
                v
            }
            Option::Some(_) => {
                fallback
            }
        }
    };
    debug_assert!((result >= 0));
    result
}
```

### Go ([`go/examples/hello_pure.go`](go/examples/hello_pure.go))

```go
// [Alien pure view (go) | 1 fns, 1 structs | 0 effectful]
package alien

// Alien semantics helpers used below
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }

// Optional value ADT representing absence (`None`) or a present payload (`Some`).
type Option[A any] interface {
	isOption()
}

type None[A any] struct{}

func (None[A]) isOption() {}

type Some[A any] struct {
	Val A
}

func (Some[A]) isOption() {}

// Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract.
func unwrapOr(opt Option[int64], fallback int64) int64 {
	alAssert((fallback >= 0), "requires")
	result := func() int64 {
		__xar_m := opt
		if _, ok := __xar_m.(None[int64]); ok {
			return fallback
		}
		if __xar_v, ok := __xar_m.(Some[int64]); ok {
			v := __xar_v.Val
			_ = v
			if (v > 0) {
				return v
			}
		}
		if _, ok := __xar_m.(Some[int64]); ok {
			return fallback
		}
		panic("non-exhaustive")
	}()
	alAssert((result >= 0), "ensures")
	return result
}
```

### Erlang ([`erlang/examples/hello_pure.erl`](erlang/examples/hello_pure.erl))

```erlang
% [Alien pure view (erlang) | 1 fns, 1 structs | 0 effectful]
-module(alien_mod).
-export([unwrap_or/2]).

%% Optional value ADT representing absence (`None`) or a present payload (`Some`).
%% -type option(A) :: {none} | {some, A}.

%% Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract.
% -spec unwrap_or(option(integer()), integer()) -> integer().
unwrap_or(Opt, Fallback) ->
    al_assert((Fallback >= 0), "requires"),
    Result_1 = case Opt of
        {none} -> Fallback;
        {some, V} when (V > 0) -> V;
        {some, _} -> Fallback;
        _ -> nil
    end,
    al_assert((Result_1 >= 0), "ensures"),
    Result_1.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.
```

### C++20 ([`cpp/examples/hello_pure.cpp`](cpp/examples/hello_pure.cpp))

```cpp
// [Alien pure view (cpp) | 1 fns, 1 structs | 0 effectful]
// (... standard headers and AlVal runtime helper omitted; see cpp/examples/hello_pure.cpp)

inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }

/// Optional value ADT representing absence (`None`) or a present payload (`Some`).
template <typename A = AlVal>
struct None {};

template <typename A = AlVal>
struct Some {
  A val;
};

template <typename A = AlVal>
using Option = std::variant<None<A>, Some<A>>;

/// Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract.
[[nodiscard]] int64_t unwrap_or(Option<int64_t> opt, int64_t fallback) {
  al_assert((fallback >= int64_t{0}), "requires");
  const int64_t result = [&]() -> int64_t {
    const auto xar_m = opt;
    if (const auto* xar_v = std::get_if<None<int64_t>>(&xar_m)) {
      (void)xar_v;
      return fallback;
    }
    if (const auto* xar_v = std::get_if<Some<int64_t>>(&xar_m)) {
      const auto v = xar_v->val;
      if (v > int64_t{0}) {
        return v;
      }
    }
    if (const auto* xar_v = std::get_if<Some<int64_t>>(&xar_m)) {
      (void)xar_v;
      return fallback;
    }
    return {};
  }();
  al_assert((result >= int64_t{0}), "ensures");
  return result;
}
```

### Swift ([`swift/examples/hello_pure.swift`](swift/examples/hello_pure.swift))

```swift
// Generated by alien-render --lang swift
// [Alien pure view (swift) | 1 fns, 1 structs | 0 effectful]

/// Optional value ADT representing absence (`None`) or a present payload (`Some`).
enum Option<A> {
    case none
    case some(A)
}

/// Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract.
func unwrapOr(_ opt: Option<Int64>, _ fallback: Int64) -> Int64 {
    precondition(fallback >= 0, "requires contract failed")
    let result: Int64 = {
        switch opt {
        case .none:
            return fallback
        case .some(let v) where v > 0:
            return v
        case .some(_):
            return fallback
        }
    }()
    precondition(result >= 0, "ensures contract failed")
    return result
}
```

### Kotlin ([`kotlin/examples/hello_pure.kt`](kotlin/examples/hello_pure.kt))

```kotlin
// Generated by alien-render --lang kotlin
// [Alien pure view (kotlin) | 1 fns, 1 structs | 0 effectful]

// Optional value ADT representing absence (`None`) or a present payload (`Some`).
sealed interface Option<out A> {
    data object None : Option<Nothing>
    data class Some<out A>(val `val`: A) : Option<A>
}

// Extracts a positive Some payload or falls back to preserve the >= 0 refinement contract.
fun unwrapOr(opt: Option<Long>, fallback: Long): Long {
    require(fallback >= 0L) { "requires contract failed" }
    val result: Long = run {
        when {
            opt is Option.None -> {
                fallback
            }
            opt is Option.Some && opt.`val` > 0L -> {
                val v = opt.`val`
                v
            }
            opt is Option.Some -> {
                fallback
            }
            else -> {
                error("non-exhaustive")
            }
        }
    }
    check(result >= 0L) { "ensures contract failed" }
    return result
}
```

## Curated Showcase & Tutorial Examples (17 Files)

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

### Beginner Tutorial Lessons (`examples/tutorial/`, 7 Files)

- [`examples/tutorial/01_hello_ledger.aln`](../../examples/tutorial/01_hello_ledger.aln): Lesson 1 (first program, pure functions, `alien-run`, and `--render`)
- [`examples/tutorial/02_data_and_match.aln`](../../examples/tutorial/02_data_and_match.aln): Lesson 2 (immutable `struct`, algebraic `data`, and exhaustive `match`)
- [`examples/tutorial/03_types_and_result.aln`](../../examples/tutorial/03_types_and_result.aln): Lesson 3 (`--strict-types` and pure `lib/result.aln` error handling)
- [`examples/tutorial/04_effects_and_caps.aln`](../../examples/tutorial/04_effects_and_caps.aln): Lesson 4 (explicit effects and `--caps none` capability isolation)
- [`examples/tutorial/05_parallel_and_unique.aln`](../../examples/tutorial/05_parallel_and_unique.aln): Lesson 5 (pure `par-let` borrows and affine `!i64-vec` in-place updates)
- [`examples/tutorial/06_prove_it.aln`](../../examples/tutorial/06_prove_it.aln): Lesson 6 (zero-install `--verify-native` formal verification)
- [`examples/tutorial/07_actors.aln`](../../examples/tutorial/07_actors.aln): Lesson 7 (stateful typed actors, selective `recv-match`, and `--acr` green actors)

## Supported Target Syntax Directories

- **`alien-h/`:** Alien-H (`.alh`, Rust/Swift-inspired human surface syntax, exact AST round-trip via `lib/surface/`, directly compilable with `build/alien --file <file.alh>`).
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
./build/alien-render --lang alien-h --file examples/hello_pure.aln
./build/alien-render --lang py --file src/air/xa_air.aln
./build/alien-render --lang rust --file lib/db/aql.aln
./build/alien-render --lang ts --file examples/alienpic/alienpic.aln
```

Regenerate the curated `docs/rendered/` example views (or optionally render the full modular source tree locally into an untracked directory):

```bash
make render-src                                            # update curated examples/*.aln and examples/tutorial/*.aln (10 langs, default)
RENDER_LANGS="alien-h py rust go" make render-src          # update selected languages only
PATH="$PWD/build:$PATH" ./build/alien-run --lib-dir lib tools/scripts/render-src.aln --all --out-dir /tmp/views  # render legacy modular src/tools/lib/examples selection locally (must target an --out-dir outside docs/rendered)
```

See [CLI & Tooling: Human Code-Review Rendering](../cli-and-tooling.md#7-human-code-review-rendering--git-diffs-alien-render) for full `alien-render` options and `git diff` integration.
