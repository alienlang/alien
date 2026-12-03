<p><img src="assets/alien-logo.svg" alt="Alien logo" width="44"></p>

# Alien Documentation

Start with the [README](../README.md) for highlights, runnable examples, quickstart commands, and headline benchmarks. Use the pages below for guides, API lookups, security/verification contracts, and compiler internals.

## User Guides & References

- **[Language Guide](language-guide.md)**: Syntax and reader rules (`f64` literals, `|...|` symbols, `#(...)` vectors), special forms, generic ADTs/structs and exhaustive `match`, gradual types, affine uniqueness (`!T`) and scoped `(with-arena ...)`, modules, staged hygienic macros (`defmacro`), pure concurrency & actors, and exact runtime parity semantics (tail calls, `eq` vs `equal`, `f64` Ryu/Eisel-Lemire round-tripping, canonical `map-keys` order).
- **[API & Builtins Reference](api-reference.md)**: Scannable reference tables for canonical builtins, 1-token polymorphic operations, persistent collections (HAMT, `pvec`, `slice`), packed SIMD vectors (`i64`/`f64`/`f32`/`i32`/`u8-vec`), byte scanners, SHA-256/HMAC, fixnums, concurrency/actors, JIT/sandbox primitives, Linux syscalls/`AF_UNIX`, the standard macro library ([`lib/macros.aln`](../lib/macros.aln)), and experimental packages ([`lib/exp/`](../lib/exp/README.md)).
- **[CLI & Tooling](cli-and-tooling.md)**: Complete `alien` CLI flags, compiled-binary runtime flags and telemetry, warm `AF_UNIX` compile daemon (`--fast`/`--eval-fast`), incremental `.xao` builds (`alien-link`), human code-review rendering (`--render`, `--setup-git-diff`), formatting and macro discovery (`alien-fmt`), executable Alien scripts (`alien-run`), test runner (`alien-runner`), all 14 standalone native tools, build targets, and dependency policy.
- **[Experimental Scripting & `alien-run`](../lib/exp/SCRIPTING.md)**: Writing executable `#!/usr/bin/env alien-run` scripts with zero-fork warm SHA-256 caching, `--caps`/`--check-contracts`/`--fast`/`--shake` flags, and the opt-in `lib/exp/` scripting modules (`exp.{str,sjson,cli,sh,bench,testkit}`).

## Verification, Security & Internals

- **[Verification & Security](verification-and-security.md)**: Contracts and inline refinements, mechanized Lean 4 extraction (`--lean`/`--verify`) and its model-fidelity policy, the zero-dependency native certifying verifier (`--verify-native`), the proof-carrying E-graph optimizer (`--opt`), static capability/effect soundness (`!caps`/`!dyn`), Tier-1 W^X and Tier-2 `seccomp-bpf` sandboxes, and authenticated TCP actor transport (`ALIEN_NODE_COOKIE`).
- **[Compiler Internals & Known Issues](internals.md)**: 22-module compiler layout, Stage-0 -> Stage-2 == Stage-3 self-hosting, `-O1`/`-O2` optimization passes, adaptive 2-generation GC & SWAR symtab, future green-actor runtime notes, extended performance measurements, the **Alien-S** unsafe systems dialect, and current known issues / AIR retirement roadmap.
- **[Typed Alien-S](ALIEN-S.md)**: No-GC typed subset (`i64`, borrowed `(slice u8)` / `(slice u8 mut)`, bitwise/shift ops, checked `at`/`put!`) for authoring portable runtime leaves lowered through AIR-L.
- **[AIR (Alien Intermediate Representation)](AIR.md)**: Design specification for Alien's target-neutral IR (`x86-64-linux`, `aarch64-linux`, and future backends).

## Benchmarks & Examples

- **[Benchmarks & Charts](benchmarks.md)**: Auto-updated 6-language SVG charts and tables for pure compile time, steady-state execution, Lean 4 formal verifiability, agent token efficiency, code/binary footprint, and additional x86-64 performance measurements.
- **[Benchmark Methodology](../bench/BENCHMARK.md)**: 6-language Mini-Alien benchmark methodology, optimization history, and full records ([`bench/SPEC.md`](../bench/SPEC.md)).
- **[Rendered Source Views](../src_rendered/)**: Auto-generated human-readable views of the Alien compiler, tools, stdlib, and examples in Python, JavaScript, TypeScript, Rust, Go, and Erlang (`make render-src`).
- **[Examples](../examples/)**: Runnable `.aln` demos (`hello_pure.aln`, `macros_demo.aln`, `multicore_actors.aln`, `tcp_actors.aln`, `remote_jit_tcp.aln`).
- **[Brand & Logo Assets](assets/alien-logo.svg)**: Scalable SVG marks ([color](assets/alien-logo.svg), [monochrome](assets/alien-logo-mono.svg)), light/dark horizontal lockups ([light](assets/alien-lockup-light.svg), [dark](assets/alien-lockup-dark.svg)), and the 4-size pure-ASCII ladder ([`alien-logo-ascii.txt`](assets/alien-logo-ascii.txt)).
- **[Bootstrap Guide](../bootstrap/README.md)**: One-time cold Stage-0 C11 bootstrap instructions.
