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
./bench/wasm/run.aln "$scratch/samples" "$CPU" - - 9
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

## Current Results (`results.json`, 7/7 `#1` vs Node/V8 JIT on Both Wall and In-Process Time)

Latest CPU-20 11-rep medians ([`results.json`](results.json), Node v24.19.0 V8 JIT, GCC 15.2.1 `-O3` native C and Rust 1.100.0 `-C opt-level=3` native lower-bound references; host 1-min load `69.64 -> 72.18` on 166 CPUs, symmetric THP policy, exact checksum parity across all 28 arms; `med/min`: all 7 V8 arms `<= 1.186`, 6/7 Alien arms `<= 1.157` [`reused-rpc` Alien `1.415`], `native-c` up to `1.843` [`reused-rpc 1.843`, `memory 1.344`, `tail-recursive 1.297`, `float 1.233`], `native-rust` up to `1.301` [`memory 1.301`, `reused-rpc 1.279`, `float 1.267`, `tail-recursive 1.217`]):

- **End-to-end wall time (`wall_ns`, 7/7 `#1` vs Node/V8 JIT, `35.48x` geomean vs prior `5.35x`):**
  - `tail-recursive`: **1.02 ms** vs V8 **63.59 ms** (**62.56x** faster; native C wall `1.16 ms`, Rust `1.63 ms`)
  - `cold-rpc`: **1.04 ms** vs V8 **62.08 ms** (**59.65x** faster; native C wall `1.28 ms`, Rust `1.65 ms`)
  - `recursive`: **1.78 ms** vs V8 **65.49 ms** (**36.84x** faster; native C wall `3.26 ms`, Rust `5.08 ms`)
  - `reused-rpc`: **2.23 ms** vs V8 **68.65 ms** (**30.75x** faster; native C wall `1.74 ms`, Rust `2.03 ms`)
  - `float`: **2.17 ms** vs V8 **65.78 ms** (**30.27x** faster; native C wall `2.57 ms`, Rust `3.07 ms`)
  - `memory`: **2.04 ms** vs V8 **55.15 ms** (**26.99x** faster; native C wall `1.32 ms`, Rust `1.56 ms`)
  - `mix`: **3.29 ms** vs V8 **67.30 ms** (**20.48x** faster; native C wall `3.49 ms`, Rust `4.77 ms`)
- **In-process execution time (`inside_ns`, excluding Node startup; 7/7 `#1` vs Node/V8 JIT, `4.09x` geomean vs prior `0.35x` `2/7`):**
  - `tail-recursive`: **0.127 ms** vs V8 **1.716 ms** (**13.50x** faster; native C `0.018 ms`)
  - `cold-rpc`: **0.062 ms** vs V8 **0.410 ms** (**6.61x** faster; native C `0.000 ms`)
  - `recursive`: **0.875 ms** vs V8 **5.764 ms** (**6.59x** faster; native C `2.134 ms`)
  - `mix`: **2.371 ms** vs V8 **7.928 ms** (**3.34x** faster; native C `2.100 ms`)
  - `float`: **1.291 ms** vs V8 **3.683 ms** (**2.85x** faster; native C `1.089 ms`)
  - `memory`: **1.078 ms** vs V8 **2.151 ms** (**1.99x** faster; native C `0.132 ms`)
  - `reused-rpc`: **0.833 ms** vs V8 **1.429 ms** (**1.72x** faster; native C `0.010 ms`)

Interpreter architecture:

- **Pure `--caps none` leaf interpreter (`lib/wasm.aln`, `lib/wasm_exec.aln`):** Runs zero-syscall, zero-RWX portable Wasm32 interpretation across x86-64, AArch64, and Wasm32 via a 100% call-free leaf dispatch loop over packed `i32-vec` code/frames/table-0 and an affine `!i32-vec` value stack, with inline unboxed `u64` IEEE-754 bitcasts (`bits->f64` / `f64->bits`), constant-k rotate ARX leaves, positive-s32 4x-unrolled memory store/copy fast paths, 5-bit register-stack binary recursion with depth-1/2 unrolling, exact 32-bit IEEE-754 fixed-point detection, cached single-export RPC descriptors, and exact fuel-boundary fallback.
