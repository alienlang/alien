# Pure WebAssembly interpreter benchmark

Run from the repository root after building the native tools. This Linux suite measures Alien `wasm` against the same Wasm32 bytes in Node/V8 and, optionally, wazero's compiler engine. An independent C reference verifies the checksum of every timed sample, including the native Rust arm when `rustc` is installed. No network RPC is involved: `cold-rpc` models validating, instantiating and calling one tiny module in a new process; `reused-rpc` calls the same export 5,000 times on one instance. Native C and Rust do not compile or instantiate Wasm and are included as lower bounds, not equivalent cold compiles.

- **`mix`:** 2 x 1,000,000 rounds of i32 add, rotate and xor
- **`memory`:** 40 x 8,192 word transforms, a Wasm `memory.copy` and a word scan
- **`recursive`:** 3 calls to Fibonacci(27) with both direct and typed indirect recursion
- **`tail-recursive`:** 2 sums of 100,000 integers using `return_call` (wazero 1.10.1 skips this opcode)
- **`float`:** 2 x 250,000 iterations of f32 and f64 recurrence, checksummed as bits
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

Alien has the faster median on all seven workloads against Node V8 and on all six supported workloads against wazero, both in process and by wall time. Native C and Rust still lead several kernels (**Active WIP**).

- **At a Glance** (geometric means, rival median divided by Alien median):
  - Node V8, in process: **3.848x** faster.
  - Node V8, wall time including startup: **35.285x** faster.
  - wazero, in process: **2.985x** faster.
  - wazero, wall time: **3.672x** faster.

The [stdlib summary](../stdlib_summary.json) uses wall time, not `inside_ns`.

### Node V8

- **In process, excluding startup (`7/7`):**
  - `mix`: Alien `2.212 ms` vs Node `7.400 ms` (`3.345x`).
  - `memory`: Alien `0.658 ms` vs Node `1.805 ms` (`2.744x`).
  - `recursive`: Alien `0.777 ms` vs Node `4.950 ms` (`6.371x`).
  - `tail-recursive`: Alien `0.149 ms` vs Node `1.312 ms` (`8.779x`).
  - `float`: Alien `1.602 ms` vs Node `2.898 ms` (`1.809x`).
  - `cold-rpc`: Alien `44.58 us` vs Node `0.234 ms` (`5.239x`).
  - `reused-rpc`: Alien `0.333 ms` vs Node `0.855 ms` (`2.567x`).
- **Wall time, including startup (`7/7`):**
  - `mix`: Alien `2.729 ms` vs Node `45.300 ms` (`16.600x`).
  - `memory`: Alien `1.234 ms` vs Node `40.437 ms` (`32.757x`).
  - `recursive`: Alien `1.304 ms` vs Node `43.053 ms` (`33.009x`).
  - `tail-recursive`: Alien `0.661 ms` vs Node `39.383 ms` (`59.578x`).
  - `float`: Alien `2.171 ms` vs Node `41.407 ms` (`19.069x`).
  - `cold-rpc`: Alien `0.547 ms` vs Node `38.507 ms` (`70.383x`).
  - `reused-rpc`: Alien `0.857 ms` vs Node `40.666 ms` (`47.445x`).

### wazero

wazero's compiler engine does not support `return_call`, so `tail-recursive` is skipped.

- **In process (`6/6`):**
  - `mix`: Alien `2.212 ms` vs wazero `3.115 ms` (`1.408x`).
  - `memory`: Alien `0.658 ms` vs wazero `1.681 ms` (`2.555x`).
  - `recursive`: Alien `0.777 ms` vs wazero `8.027 ms` (`10.331x`).
  - `float`: Alien `1.602 ms` vs wazero `1.898 ms` (`1.185x`).
  - `cold-rpc`: Alien `44.58 us` vs wazero `0.430 ms` (`9.645x`).
  - `reused-rpc`: Alien `0.333 ms` vs wazero `0.554 ms` (`1.664x`).
- **Wall time (`6/6`):**
  - `mix`: Alien `2.729 ms` vs wazero `5.574 ms` (`2.043x`).
  - `memory`: Alien `1.234 ms` vs wazero `4.396 ms` (`3.561x`).
  - `recursive`: Alien `1.304 ms` vs wazero `10.640 ms` (`8.157x`).
  - `float`: Alien `2.171 ms` vs wazero `4.426 ms` (`2.038x`).
  - `cold-rpc`: Alien `0.547 ms` vs wazero `3.011 ms` (`5.504x`).
  - `reused-rpc`: Alien `0.857 ms` vs wazero `3.156 ms` (`3.682x`).

### Native C and Rust kernels

These are lower bounds. They run equivalent [C](baseline.c) and [Rust](baseline.rs) kernels and never parse, validate, compile or instantiate Wasm. They are not part of the engine comparison above. A ratio below `1x` means the native kernel is faster.

- **C, in process:** Alien leads only `recursive` (**Active WIP** on the other six).
  - `mix`: Alien `2.212 ms` vs C `2.092 ms` (`0.946x`).
  - `memory`: Alien `0.658 ms` vs C `0.123 ms` (`0.187x`).
  - `recursive`: Alien `0.777 ms` vs C `2.022 ms` (`2.602x`).
  - `tail-recursive`: Alien `0.149 ms` vs C `17.19 us` (`0.115x`).
  - `float`: Alien `1.602 ms` vs C `1.044 ms` (`0.652x`).
  - `cold-rpc`: Alien `44.58 us` vs C `140 ns` (`0.003x`).
  - `reused-rpc`: Alien `0.333 ms` vs C `8.65 us` (`0.026x`).
- **C, wall time:** Alien leads four of seven. `memory`, `float` and `reused-rpc` trail (**Active WIP**).
  - `mix`: Alien `2.729 ms` vs C `2.803 ms` (`1.027x`).
  - `memory`: Alien `1.234 ms` vs C `0.795 ms` (`0.644x`).
  - `recursive`: Alien `1.304 ms` vs C `2.719 ms` (`2.085x`).
  - `tail-recursive`: Alien `0.661 ms` vs C `0.694 ms` (`1.050x`).
  - `float`: Alien `2.171 ms` vs C `1.739 ms` (`0.801x`).
  - `cold-rpc`: Alien `0.547 ms` vs C `0.677 ms` (`1.237x`).
  - `reused-rpc`: Alien `0.857 ms` vs C `0.675 ms` (`0.787x`).
  - The `mix` and `tail-recursive` leads are narrow and their sample ranges overlap (**Active WIP**).
- **Rust, in process:** Alien leads `mix` and `recursive` (**Active WIP** on the other five).
  - `mix`: Alien `2.212 ms` vs Rust `3.388 ms` (`1.532x`).
  - `memory`: Alien `0.658 ms` vs Rust `92.84 us` (`0.141x`).
  - `recursive`: Alien `0.777 ms` vs Rust `3.057 ms` (`3.935x`).
  - `tail-recursive`: Alien `0.149 ms` vs Rust `441 ns` (`0.003x`).
  - `float`: Alien `1.602 ms` vs Rust `1.046 ms` (`0.653x`).
  - `cold-rpc`: Alien `44.58 us` vs Rust `430 ns` (`0.010x`).
  - `reused-rpc`: Alien `0.333 ms` vs Rust `9.02 us` (`0.027x`).
  - Rust's `tail-recursive` time is too short to execute every iteration, so it does not measure the same loop work.
- **Rust, wall time:** Alien leads five of seven. `memory` and `float` trail (**Active WIP**).
  - `mix`: Alien `2.729 ms` vs Rust `4.227 ms` (`1.549x`).
  - `memory`: Alien `1.234 ms` vs Rust `0.959 ms` (`0.777x`).
  - `recursive`: Alien `1.304 ms` vs Rust `3.919 ms` (`3.004x`).
  - `tail-recursive`: Alien `0.661 ms` vs Rust `0.836 ms` (`1.264x`).
  - `float`: Alien `2.171 ms` vs Rust `1.903 ms` (`0.876x`).
  - `cold-rpc`: Alien `0.547 ms` vs Rust `0.863 ms` (`1.577x`).
  - `reused-rpc`: Alien `0.857 ms` vs Rust `0.871 ms` (`1.017x`).
  - The `reused-rpc` lead is narrow. Its ranges overlap, as do those for `float` (**Active WIP**).

### Changes since the previous capture

The [previous capture](https://github.com/alienlang/alien/blob/720c00b60e5bd6d45d2c413e1eca1edc2c0560b7/bench/wasm/results.json) ran on CPU 104, with one-minute load near 20. This one used CPU 112 with load near 9. It is not an interleaved A/B, so these differences do not isolate code changes.

- **Regressions (Active WIP):**
  - Node V8 in-process geometric mean: `4.093x` to `3.848x`.
  - `cold-rpc` in process: `37.01 us` to `44.58 us` (`+20.5%`). The Node ratio fell from `6.843x` to `5.239x`.
  - `tail-recursive` in process: `0.138 ms` to `0.149 ms` (`+8.3%`). The Node ratio fell from `9.931x` to `8.779x`.
  - `recursive` in process: `0.772 ms` to `0.777 ms` (`+0.6%`). The Node ratio fell from `6.576x` to `6.371x`.
  - `memory` against Node in process: `2.842x` to `2.744x`. Alien ran `4.0%` faster, but Node improved by `7.4%`.
  - `memory` against wazero in process: `2.840x` to `2.555x`.
- **Improvements:**
  - Node V8 wall-time geometric mean: `34.100x` to `35.285x`.
  - wazero geometric means: `2.900x` to `2.985x` in process and `3.535x` to `3.672x` by wall time.
  - All seven Alien wall medians fell by `4.5%` to `12.1%`. Every rival wall median also fell, so part of this reflects the quieter host.

### Measurement conditions

- **Source:** the compiler, library, benchmark and wazero wrapper come from [`b64d66d1927`](https://github.com/alienlang/alien/commit/b64d66d19270f259223b36dd0ad72f732b60d1e6). [`results.json`](results.json) does not record a source SHA.
- **Sampling:** 11 rotated rounds per workload. All 34 measured arms matched the native C reference checksum on every sample.
- **CPU selection:** CPU 112 was 98.7% idle and its sibling CPU 113 was 99.3% idle over a three-second sample before the run. This does not measure contention during timing. An earlier window was rejected before timing because no CPU pair qualified.
- **Load:** the one-minute average moved from 9.43 to 9.32 during timing on a shared 166-CPU host.
- **Noise:**
  - Six Alien wall medians are within `6.5%` of their minimums. `tail-recursive` is `15.1%` above its minimum.
  - The largest Alien outlier is `memory`: `1.732 ms` maximum against a `1.234 ms` median (`40.3%` above).
  - No Alien wall range overlaps a Node or wazero range.
  - The runner does not retain individual samples or in-process ranges, so in-process noise is unknown.
- **Tools:**
  - Node v24.19.0.
  - wazero v1.10.1, built with Go 1.27.4.
  - GCC 15.2.1 (`-O3`).
  - Rust 1.100.0 (`-C opt-level=3`).

## What the interpreter optimizes

The [`--caps none` interpreter](../../lib/binary_mods/wasm_exec.aln) recognizes constant rotates, memory loops, simple RPC exports and recursive call patterns. It unrolls shallow branches of binary recursion rather than replacing the call tree with a bottom-up recurrence. Loops may be unrolled or vectorized (`tail2-pos-go` adds 16 terms per pass and wraps once per 16; `run-mem-store-loop!` writes large spans in SIMD tiles of 256 or 512 words), but no path uses a closed form, memoization, or period skipping. The floating-point loop batches steps with `f32-fma` but evaluates every step, even when values repeat. These fixtures exercise specialized paths as well as generic dispatch.
