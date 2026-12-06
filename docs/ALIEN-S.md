# Typed Alien-S: a no-GC subset for native code

Alien-S is intended to feel like Alien at the source level and like C at the memory boundary: typed, unboxed values; no garbage collector or implicit allocations; no need to know registers or instruction encodings. This prototype is a **trusted runtime authoring interface**, not a new CLI or a sandbox for untrusted code.

```lisp
(def count-zero ((bytes (slice u8))) -> i64
  (let* ((i i64 0)
         (count i64 0))
    (while (< i (len bytes))
      (if (= (at bytes i) 0)
        (set! count (+ count 1)))
      (set! i (+ i 1)))
    (return count)))
```

- Parameters are `i64`, read-only `(slice u8)`, or opt-in writable `(slice u8 mut)`; locals and the single return are `i64`. Both slice forms are borrowed views with the same two-word internal ABI: an address word followed by a signed byte count. Passing a slice does not copy bytes or allocate, and it is not an Alien `slice` object.
- `let` binds scalar locals in parallel (evaluating all initializers in the enclosing scope and rejecting duplicate names in one binding list); `let*` binds sequentially; `set!` updates a scalar binding local to the routine. `if`, `while`, `break` (inside `while`), `progn`, and `return` control execution. An expression `if` has two `i64` branches.
- `+`, `-`, `*` use 64-bit wrapping arithmetic, with no BigInt promotion; `bit-and`, `bit-or`, and `bit-xor` are binary 64-bit bitwise operations; `shl`, `shr` (logical), and `sar` (arithmetic) are 64-bit shifts with the count masked modulo 64 (`0..63`); `(ctz x)` counts trailing zero bits (`64` for `0`); signed comparisons (`=`, `!=`, `<`, `<=`, `>`, `>=`), unsigned comparisons (`u<`, `u<=`, `u>`, `u>=`), and short-circuit boolean connectives (`and`, `or`, `not`) produce `bool`. An `i64` literal must fit in 64 signed bits. Conditions are boolean expressions, not integer truthiness. Identifiers are nonempty symbols other than `nil` and `t`; the `xa-s-` prefix is reserved for generated names.
- `(len bytes)` reads the supplied length. `(at bytes i)` checks `0 <= i < len` and zero-extends the byte to `i64`. `(load-u64 bytes i)` reads an unaligned little-endian word as a raw `i64` bit pattern. Its range check is equivalent to `len >= 8` and `0 <= i <= len - 8`, so a large index cannot pass by wrapping `i + 8`. `(at-unchecked bytes i)` omits the check and is only for code that already establishes the bound. `(put! dst i val)` requires a `(slice u8 mut)` parameter and checks `0 <= i < len` and `0 <= val <= 255` before storing the byte; read-only `(slice u8)` parameters reject `put!` at expansion time.
- Failed access checks trap with `bounds`, including attempts to access a slice with a negative length. For `at`, `load-u64`, and `put!`, the expander tracks difference-constraint bounds facts across `if`, `and`/`or`, `let`/`let*`, `set!`, and `while` invariants and automatically elides proven lower and/or upper index checks. It retains the `put!` value check. The caller must provide a valid buffer of at least the claimed length and keep it alive for the entire call. Bounds checks cannot validate an arbitrary address or prevent a dangling borrow.
- No calls, allocation, tagged values, raw pointer casts, or inline assembly in this typed slice. Every typed runtime routine is a `noguard` leaf with no GC safepoint on the normal path. The runtime's lower-level Alien-S v2 `routine` forms handle allocation, tag operations, and target-specific intrinsics.

## How Alien builds with it

```text
Alien source → AIR-H ─── legalize ──┐
                                    ├─ AIR-L → register allocation / ASM → ELF
Typed Alien-S → runtime `routine` ──┘
```

[`xa-air-rt-s-expand`](../src/xa_air_rt_expand.aln#L827) converts the quoted typed body to the existing portable runtime DSL, enforcing the surface subset and splitting slice parameters into ABI words. The normal runtime lowerer produces AIR-L; the existing x86-64 and AArch64 backends then select instructions and allocate registers. There is no second backend, and no requirement to produce or reparse Alien-S text while compiling ordinary Alien. Keeping the paths separate also keeps Alien's GC, boxing, and effect semantics out of typed leaf routines.

Typed Alien-S runtime leaves:

- [`src/xa_air_rt_w1_data.aln`](../src/xa_air_rt_w1_data.aln): [`rt_w1d_cmp_bytes`](../src/xa_air_rt_w1_data_hamt_a.aln#L25) (unsigned lexicographic byte comparator for `map-keys` strings, symbols via [`rt_w1d_cmp_str`](../src/xa_air_rt_w1_data_hamt_b.aln#L1457), and slices), [`rt_w1d_eq_bytes_raw`](../src/xa_air_rt_w1_data_hamt_a.aln#L74) (shared across [`rt_w1d_slice_eq_range`](../src/xa_air_rt_w1_data_hamt_b.aln#L2153), [`rt_b_slice_eq`](../src/xa_air_rt_w1_data_str.aln#L138), [`rt_str_range_eq`](../src/xa_air_rt_w1_data_str.aln#L249), and [`rt_b_string_eq_at`](../src/xa_air_rt_w1_data_str.aln#L384)), and [`rt_w1d_find_byte_raw`](../src/xa_air_rt_w1_data_pvec.aln#L24) (called by [`rt_b_u8_vec_find`](../src/xa_air_rt_w1_data_pvec.aln#L2130)).
- [`src/xa_air_rt_w1_num.aln`](../src/xa_air_rt_w1_num.aln): [`rt_w1n_scan_dec_exp`](../src/xa_air_rt_w1_num.aln#L204) (shared by [`rt_el_scan`](../src/xa_air_rt_w1_num.aln#L1132) and [`rt_f64_parse_exact`](../src/xa_air_rt_w1_num.aln#L1283)).

[`rt_w1n_parse_fixnum_fast`](../src/xa_air_rt_w1_num.aln#L174) (shared by [`rt_cstr_to_num`](../src/xa_air_rt_w1_num_big.aln#L1450) and [`rt_b_string_to_number`](../src/xa_air_rt_w1_num_big.aln#L1471)) is a hand-tuned Alien-S v2 `routine` that scans a bounded `(buf, n)` byte span with raw loads, so it is outside the typed subset. [`tests/run_alien_s_num_selftest.aln`](../tests/run_alien_s_num_selftest.aln) checks both numeric leaves for AIR validity, `noguard`, no GC/caps/`val`, and native x86-64/AArch64 results.

On x86-64, all runtime routines (including these Typed Alien-S leaves) are preassembled into the generated template shards read by [`src/xa_air_rt_x64_tmpl.aln`](../src/xa_air_rt_x64_tmpl.aln) (regenerate them with `make templates` after changing them, and check them with `make templates-check`); on AArch64 (`--target aarch64-linux`), runtime lowering runs as part of compilation.

Next: add `clz`/`umulh`, plain-data struct layouts, and typed leaf calls with explicit no-allocation boundaries so more of the numeric and data runtime can migrate without sacrificing hot-path codegen.
