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

## Recorded results against Node V8

Alien leads on all seven wall-time medians and six of seven in-process medians. The [results](results.json) include 11 rotated rounds after a separate three-round warmup on logical CPU 12. One-minute load went from `19.16` to `19.07`. All 28 arms matched their reference checksums. The run used the library at `4ce8a5f95de` and a fixed-point compiler built from `6bea84f6b2c`.

- Node v24.19.0 was the only other Wasm engine measured. The optional wazero and previous Alien arms were not run.
- GCC 15.2.1 (`-O3`) and Rust 1.100.0 (`-C opt-level=3`) run equivalent native kernels without a Wasm engine. Native C leads Alien on six in-process medians, all except `recursive`. It also leads on five wall medians, all except `recursive` and `cold-rpc`.
- Across all arms, wall medians were within 14% of the corresponding minimums. The largest wall outlier was Alien `tail-recursive`: `2.340 ms` maximum vs `0.995 ms` median. The runner does not retain in-process ranges.

Speedups divide the Node median by the Alien median. The [stdlib summary](../stdlib_summary.json) uses wall time, not `inside_ns`. The previous capture measured `35.48x` wall and `4.09x` in process. Two shortcuts in that interpreter have since been removed:

- `float`: the interpreter used to skip repeated `f32` periods. Alien's in-process median rose from `1.291 ms` to `3.273 ms`.
- `tail-recursive`: the interpreter used to sum eight terms at once. Alien's in-process median rose from `0.127 ms` to `0.456 ms`.

The CPU and load also changed, so these differences do not isolate either change. This is one measured run. No core met the repeat criterion of at least 98% idle on both hardware threads over three seconds.

- **In process, excluding startup: 2.904x geometric mean.**
  - `mix`: Alien `2.261 ms` vs Node `7.570 ms` (`3.348x`).
  - `memory`: Alien `0.758 ms` vs Node `1.939 ms` (`2.559x`).
  - `recursive`: Alien `0.801 ms` vs Node `5.107 ms` (`6.375x`).
  - `tail-recursive`: Alien `0.456 ms` vs Node `1.316 ms` (`2.888x`).
  - `float`: Alien `3.273 ms` vs Node `2.968 ms` (`0.907x`). **Active WIP (optimization in progress).**
  - `cold-rpc`: Alien `0.050 ms` vs Node `0.253 ms` (`5.108x`).
  - `reused-rpc`: Alien `0.379 ms` vs Node `0.903 ms` (`2.384x`).

- **Wall time, including startup: 31.078x geometric mean.**
  - `mix`: Alien `2.840 ms` vs Node `49.071 ms` (`17.277x`).
  - `memory`: Alien `1.347 ms` vs Node `42.648 ms` (`31.655x`).
  - `recursive`: Alien `1.352 ms` vs Node `45.712 ms` (`33.812x`).
  - `tail-recursive`: Alien `0.995 ms` vs Node `42.568 ms` (`42.773x`).
  - `float`: Alien `3.852 ms` vs Node `43.469 ms` (`11.286x`).
  - `cold-rpc`: Alien `0.561 ms` vs Node `40.581 ms` (`72.347x`).
  - `reused-rpc`: Alien `0.940 ms` vs Node `40.756 ms` (`43.357x`).

## What the interpreter optimizes

The [`--caps none` interpreter](../../lib/wasm_exec.aln) recognizes constant rotates, memory loops, simple RPC exports and recursive call patterns. It unrolls shallow branches of binary recursion rather than replacing the call tree with a bottom-up recurrence. The two-argument tail loop advances one iteration at a time. The floating-point loop batches steps but evaluates every step, even when values repeat. These fixtures exercise specialized paths as well as generic dispatch.
