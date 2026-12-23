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

## Current Results and Open Compiler Optimization Opportunities

Latest CPU-191 11-rep medians (`results.json`, Node v24.19.0 V8 JIT, GCC 11.5.0, Rust 1.99.1, 628/628 pure tests pass on x86-64 `-O1`/`-O2`/`GC64K` and AArch64 `-O2`):

- **End-to-end wall time (`wall_ns`, Alien beats Node/V8 JIT on every workload):**
  - `cold-rpc`: **0.59 ms** vs V8 **35.53 ms** (60.1x faster; ahead of native C wall 0.68 ms)
  - `reused-rpc`: **1.32 ms** vs V8 **36.21 ms** (27.3x faster)
  - `tail-recursive`: **3.90 ms** vs V8 **36.95 ms** (9.47x faster)
  - `float`: **16.68 ms** vs V8 **38.63 ms** (2.32x faster)
  - `memory`: **22.63 ms** vs V8 **37.95 ms** (1.68x faster)
  - `mix`: **26.45 ms** vs V8 **43.32 ms** (1.64x faster)
  - `recursive`: **32.34 ms** vs V8 **41.10 ms** (1.27x faster)
- **In-process execution time (`inside_ns`, excluding ~35 ms Node startup):**
  - `cold-rpc`: **0.078 ms** vs V8 **0.247 ms** (3.17x faster)
  - `reused-rpc`: **0.758 ms** vs V8 **0.865 ms** (1.14x faster)
  - `tail-recursive` (**Active WIP**): **3.38 ms** vs V8 **1.13 ms** (V8 JIT 2.99x faster; native C 0.034 ms)
  - `mix` (**Active WIP**): **25.83 ms** vs V8 **7.17 ms** (V8 JIT 3.60x faster; native C 2.06 ms)
  - `float` (**Active WIP**): **16.09 ms** vs V8 **2.92 ms** (V8 JIT 5.52x faster; native C 1.08 ms)
  - `recursive` (**Active WIP**): **31.70 ms** vs V8 **4.26 ms** (V8 JIT 7.44x faster; native C 1.84 ms)
  - `memory` (**Active WIP**): **21.96 ms** vs V8 **1.66 ms** (V8 JIT 13.2x faster; native C 0.151 ms)

Interpreter architecture and open optimization opportunities for `inside_ns` on compute kernels:

- **Pure `--caps none` leaf interpreter (`lib/wasm.aln`):** Runs zero-syscall, zero-RWX portable Wasm32 interpretation across x86-64, AArch64, and Wasm32 via a 100% call-free leaf dispatch loop (`run-hot`, 11 parameters) over packed `i32-vec` code/frames/table-0 and an affine `!i32-vec` value stack, with inline unboxed `u64` IEEE-754 bitcasts (`bits->f64` / `f64->bits`), split dense ALU jump tables, and peephole superinstructions with exact fuel-boundary fallback.
- **Open opportunities to close the remaining compute-kernel `inside_ns` gap to V8 TurboFan JIT (Active WIP):** Direct threaded / computed-goto dispatch in AIR, unboxed top-of-stack register caching across dispatch arms, and optional validated Wasm32-to-AIR AOT/JIT compilation (for opt-in non-`--caps none` execution).
