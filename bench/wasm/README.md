# Pure WebAssembly interpreter benchmark

Run from the repository root after building the native tools. This Linux suite measures Alien `wasm` against the same Wasm32 bytes in Node/V8 and, optionally, wazero's compiler engine. An independent C reference verifies the checksum of every timed sample, including the native Rust arm when `rustc` is installed. No network RPC is involved: `cold-rpc` models validating, instantiating and calling one tiny module in a new process; `reused-rpc` calls the same export 5,000 times on one instance. Native C and Rust do not compile or instantiate Wasm and are included as lower bounds, not equivalent cold compiles.

- **`mix`:** 2 × 1,000,000 rounds of i32 add, rotate and xor
- **`memory`:** 40 × 8,192 word transforms, a Wasm `memory.copy` and a word scan
- **`recursive`:** 3 calls to Fibonacci(27) with both direct and typed indirect recursion
- **`tail-recursive`:** 2 sums of 100,000 integers using `return_call` (wazero 1.10.1 skips this opcode)
- **`float`:** 2 × 250,000 iterations of f32 and f64 recurrence, checksummed as bits
- **`cold-rpc`:** Compile + instantiate + one `triple(42)`
- **`reused-rpc`:** Compile + instantiate + 5,000 `triple(42)` calls

```sh
export PATH="$PWD/build:$PATH"
scratch=$(mktemp -d)
mkdir "$scratch/samples"
# Pick a quiet logical CPU from `taskset -cp $$` and record it.
CPU=0
./bench/wasm/run.aln "$scratch/samples" "$CPU" - - 11
```

The runner accepts `EMPTY_DIR CPU BEFORE_OR_- WAZERO_OR_- REPS_3_TO_101`. It builds the current Alien arm with `-O2 --strict-types`; only the driver needs `io,fs-ro`. It uses `/usr/bin/node` directly. All arms are pinned to the chosen CPU and run sequentially with a rotating starting position. TSV contains medians of fork/exec-to-exit wall time (`wall_ns`), `wait4` user + system CPU (`cpu_us`), maximum RSS (`rss_kib`), and in-worker compile/instantiate/call time (`inside_ns`, excluding Wasm file input), plus the wall-time range. Linux can return zero RSS for short/small processes; it is not a zero-memory measurement. Compare CPU and wall together on a busy machine; large wall ranges are a reason to repeat the run, not to discard inconvenient samples.

To compare with another Alien revision, build that checkout, then compile this same `bench/wasm/driver.aln` with its compiler and library directory:

```sh
"$BASE_TREE/build/alien" -O2 --strict-types --caps io,fs-ro \
  --lib-dir "$BASE_TREE/lib" --file bench/wasm/driver.aln --bin "$scratch/alien-before"
# Optional: builds with a pinned Go module; may need network access on the first run.
(cd bench/wasm/wazero && go build -mod=readonly -o "$scratch/wazero" .)
mkdir "$scratch/ab"
./bench/wasm/run.aln "$scratch/ab" "$CPU" "$scratch/alien-before" "$scratch/wazero" 9
```

The pure suite runs on x86-64 at `-O1`, `-O2` and GC64K, and AArch64 at `-O2` if QEMU is available. To replay the optimizer's execution fixtures against V8:

```sh
build/alien -O2 --strict-types --caps none --lib-dir lib \
  --file tests/stdlib/codec/wasm_test.aln --bin "$scratch/wasm-test"
"$scratch/wasm-test" --call perf-fixtures > "$scratch/fixtures.txt"
/usr/bin/node bench/wasm/verify.mjs "$scratch/fixtures.txt"
```

Fuel has no V8 equivalent. The pure tests separately sweep every budget through the fused loop's exact-fuel boundary and assert whether insufficient fuel or a memory trap takes precedence. The benchmark runner itself does not require Go, QEMU, or external Wasm tooling.

## Recorded results against Node V8 and wazero

Alien leads on all seven wall-time medians and all seven in-process medians against Node V8, and on all six supported workloads against wazero. The [results](results.json) include 11 rotated rounds on logical CPU 104 under symmetric transparent hugepage settings (`THP_enabled=1`). One-minute load went from `20.58` to `20.13`. All 34 measured arms matched their reference checksums. The run used the library and fixed-point compiler at `88ea3d251e7` (incorporating Pass-8 Wasm32 VM optimizations from `72235f0d6bf`; earlier commit `49a0852002` removed DP memoization, the closed-form tail loop, and period skipping).

- Node v24.19.0 (all seven workloads) and wazero v1.10.1 (six workloads; `tail-recursive` skipped because wazero lacks `return_call`) were measured alongside Alien.
- GCC 15.2.1 (`-O3`) and Rust 1.100.0 (`-C opt-level=3`) run equivalent native kernels without a Wasm engine. Native C leads Alien on six in-process medians (all except `recursive`) and on three wall medians (`memory`, `float`, `reused-rpc`); Alien leads native C on wall time for `mix`, `recursive`, `tail-recursive`, and `cold-rpc`.
- Across all Alien arms, wall medians stayed within 8.2% of the corresponding minimums (`med/min <= 1.082`). The largest Alien wall range was `reused-rpc`: `1.482 ms` maximum vs `0.970 ms` median. The runner does not retain in-process ranges.

Speedups divide the rival median by the Alien median. The [stdlib summary](../stdlib_summary.json) uses wall time, not `inside_ns`. Compared with the previous `d52dde88f4` capture on the same host (CPU `12 -> 104`, `2.904x` in-process, `31.078x` wall, `float` `0.907x`), Node V8 in-process medians stayed within 1.5% on five of seven workloads (`mix` `-1.52%`, `tail-recursive` `+4.1%`) while all seven Alien in-process medians improved. Wall time on `cold-rpc` moved from `0.561 ms` to `0.623 ms` (`+11.0%`, ratio `72.35x -> 64.43x`), and `mix`/`recursive`/`reused-rpc` wall medians moved `+0.7%..+3.2%`, reflecting the CPU-pin and load shift (a same-host interleaved A/B between `72235f0d6b^` and `88ea3d251e` on CPU 46 improved `cold-rpc` wall `0.684 -> 0.648 ms` and confirmed clear in-process gains on `float` `3.272 -> 1.704 ms` `1.921x`, `tail-recursive` `0.429 -> 0.143 ms` `2.996x`, `memory` `0.847 -> 0.703 ms` `1.205x`, and `reused-rpc` `0.392 -> 0.361 ms` `1.086x`, with ~`3%` on `cold-rpc` and `0.4-0.5%` noise-level deltas on `mix`/`recursive`).

- **In process vs Node V8, excluding startup: 4.093x geometric mean (`7/7 #1`).**
  - `mix`: Alien `2.224 ms` vs Node `7.455 ms` (`3.351x`).
  - `memory`: Alien `0.686 ms` vs Node `1.949 ms` (`2.842x`).
  - `recursive`: Alien `0.772 ms` vs Node `5.078 ms` (`6.576x`).
  - `tail-recursive`: Alien `0.138 ms` vs Node `1.370 ms` (`9.931x`; 8x-unrolled `tail2-pos-go`).
  - `float`: Alien `1.668 ms` vs Node `3.006 ms` (`1.803x`; 8x-unrolled IEEE-754 RNE `f32-fma`).
  - `cold-rpc`: Alien `0.037 ms` vs Node `0.253 ms` (`6.843x`).
  - `reused-rpc`: Alien `0.357 ms` vs Node `0.897 ms` (`2.509x`).

- **Wall time vs Node V8, including startup: 34.100x geometric mean (`7/7 #1`).**
  - `mix`: Alien `2.859 ms` vs Node `47.752 ms` (`16.703x`).
  - `memory`: Alien `1.331 ms` vs Node `43.742 ms` (`32.872x`).
  - `recursive`: Alien `1.385 ms` vs Node `46.549 ms` (`33.603x`).
  - `tail-recursive`: Alien `0.746 ms` vs Node `42.267 ms` (`56.649x`).
  - `float`: Alien `2.404 ms` vs Node `44.710 ms` (`18.597x`).
  - `cold-rpc`: Alien `0.623 ms` vs Node `40.123 ms` (`64.431x`).
  - `reused-rpc`: Alien `0.970 ms` vs Node `41.537 ms` (`42.807x`).

- **Against wazero v1.10.1 (`6/6 #1`, `tail-recursive` unsupported by wazero):** **2.900x** in-process geometric mean (`mix` `1.390x`, `memory` `2.840x`, `recursive` `10.359x`, `float` `1.140x`, `cold-rpc` `9.529x`, `reused-rpc` `1.340x`) and **3.535x** wall-time geometric mean (`1.940x` to `8.026x`).

## What the interpreter optimizes

The [`--caps none` interpreter](../../lib/wasm_exec.aln) recognizes constant rotates, memory loops, simple RPC exports and recursive call patterns. It unrolls shallow branches of binary recursion rather than replacing the call tree with a bottom-up recurrence. Loops may be unrolled or vectorized (`tail2-pos-go` adds eight terms per pass and wraps once per eight; `run-mem-store-loop!` fills memory via SIMD doubling), but no path uses a closed form, memoization, or period skipping. The floating-point loop batches steps with `f32-fma` but evaluates every step, even when values repeat. These fixtures exercise specialized paths as well as generic dispatch.
