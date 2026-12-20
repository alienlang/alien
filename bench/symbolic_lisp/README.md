# Untyped Symbolic Lisp Benchmark

`bench/symbolic_lisp/symbolic_lisp.aln` is a pure-Alien untyped symbolic computing benchmark suite (`140+` pure `def`/`def-` helpers with zero static type annotations on internal helpers) exercising untyped Lisp codegen, `-O2` compilation at `>= 64` functions, persistent HAMT maps, cons-list recursion, string/symbol processing, and 64 KiB nursery GC parity.

## Kernels

- **`unify-lgg` (`--kernel unify`):** First-order Robinson unification with occurs check and substitution composition, Plotkin least general generalization (anti-unification) with subsumption checks, and bottom-up CYK chart parsing over symbolic context-free grammars.
- **`horn-fixpoint` (`--kernel horn`):** Stratified Datalog and Horn-clause bottom-up fixpoint evaluation using persistent HAMT relations, relational joins, stratified negation, and transitive closure.
- **`ast-eval-synth` (`--kernel eval`):** Step-budgeted AST interpreter (arithmetic, `let1`, conditionals, lexical and recursive closures), bottom-up expression enumerator deduplicating candidate ASTs by input-output vectors, and algebraic term rewriter with semantic equivalence verification.
- **`sexp-roundtrip` (`--kernel roundtrip`):** Explicit-stack S-expression `strbuf` printer, lexer, and explicit-stack parser asserting exact structural `equal` round-trip parity across nested ASTs, dotted pairs, and escaped strings.

## Running

`symbolic_lisp.aln` follows the standard `RESULT ... median_us=... verify=OK` benchmark output contract and supports `--gc-size 65536` for bounded nursery GC testing.

Compile at `-O1` and `-O2`, run `-O1`, `-O2`, and `-O2 --gc-size 65536`, and verify identical deterministic checksums across all three arms:

```sh
./build/alien-run bench/symbolic_lisp/run.aln
```

Optional runner arguments (`--iters <N>`, `--kernel <all|unify|horn|eval|roundtrip>`) are forwarded to the compiled binaries:

```sh
./build/alien-run bench/symbolic_lisp/run.aln --iters 5 --kernel all
```
