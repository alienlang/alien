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
  --file tests/wasm_test.aln --bin "$scratch/wasm-test"
"$scratch/wasm-test" --call perf-fixtures > "$scratch/fixtures.txt"
/usr/bin/node bench/wasm/verify.mjs "$scratch/fixtures.txt"
```

Fuel has no V8 equivalent. The pure tests separately sweep every budget through the fused loop's exact-fuel boundary and assert whether insufficient fuel or a memory trap takes precedence. The benchmark runner itself does not require Go, QEMU, or external Wasm tooling.

## Current Results and Open Compiler Optimization Opportunities

Latest CPU-72 GCC 15.2.1 wall-time medians (`results.json`, C ASan+UBSan+LSan pass):

- **Alien beats Node/V8 JIT wall time on 4 of 7 workloads:** `cold-rpc` **0.59 ms** (59x faster than V8 34.71 ms, ahead of native C wall 0.64 ms), `reused-rpc` **1.52 ms** (23.6x faster than V8 35.70 ms), `tail-recursive` **7.51 ms** (4.8x faster than V8 36.24 ms), `memory` **31.47 ms** (1.17x faster than V8 36.94 ms)
- **Compute-heavy interpreter workloads vs V8 JIT and native C/Rust lower bounds:** `mix` **63.36 ms** (vs V8 43.30 ms, native C 2.73 ms), `recursive` **76.40 ms** (vs V8 40.92 ms, native C 2.68 ms), `float` **54.79 ms** (vs V8 38.07 ms, native C 1.69 ms)

Open compiler optimization opportunities on `mix`, `recursive`, and `float`:

- **Threaded/computed-goto dispatch and register-file specialization:** ~83% of `mix` executes inside `wasm/run`'s central bytecode dispatch loop. Direct threaded jump tables in AIR, unboxed top-of-stack register caching across `case` arms, and optional AOT/JIT lowering of validated Wasm32 IR to AIR would close the compute gap to V8 TurboFan.
