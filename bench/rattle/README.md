# Alien vs. Rattle Benchmark Suite (`bench/rattle/`)

Cross-language benchmark suite comparing **Alien** (`-O2`, commit `343d56f465`, native static zero-libc ELF64, Stage-2 == Stage-3 byte-identical fixed point `3360c5b3...`) against **[Rattle](https://github.com/anthropics/rattle)** (`3237c1496b`, `-O3 --whole-program --no-fallback`, Stage-4 == Stage-5 byte-identical fixed point `f33002fb...`), with C (`gcc 11.5.0 -O3 -march=native`, `clang 23.1.3 -O3 -march=native`, `-ffp-contract=off` on AWFY) and Rust (`rustc 1.99.0-nightly -C opt-level=3 -C target-cpu=native`) sanity baselines.

All structured Phase 1 baseline measurements, hardware counters, binary sizes, startup timings, and self-compile metrics live in [`results.json`](results.json). Following Alien's **sweep-or-ceiling (`soc`)** policy, **every single benchmark row where Alien currently trails Rattle is explicitly marked `Active WIP (optimization in progress)`** with a disassembly- and hardware-counter-verified root cause rather than hidden or labeled as a permanent tradeoff.

## Strict Fairness & Measurement Discipline

- **Peak Rattle release configuration:** Every Rattle binary is built with `-O3 --whole-program --no-fallback` against its prebuilt `-O3` stdlib. On AWFY, both **plain Rattle (`rattle_plain`)** and **`#![dialect(Rust)]` (`rattle_rustdialect`)** are measured, and Alien is always scored against the faster Rattle arm.
- **Real proved SIMD / `asm fn` kernels included:** On Rattle's flagship `zlib` and `ray_tracer` workloads, Rattle is tested with its verified proved `verdict` builds, including AVX2 (`ymm`) and `--processor x86-64-v4+vbmi2+vnni+vpopcntdq` AVX-512 (`zmm`) `asm fn` kernels (`zlib_rattle_asm`, `rattle_demo_avx2`, `rattle_demo_avx512`).
- **Bit-exact output & checksum parity:** Every workload validates exact numerical, pixel, compressed/decompressed stream, or FNV-1a/SHA-256 checksum parity across all runtimes before recording timings.
- **Serialized pinned hardware & full telemetry:** Measured on an idle **AMD EPYC 9654 (Genoa, 192-core x86-64, AVX-512), Linux 6.16.1** host, serialized on pinned idle physical cores (`CPU 10` for 1-thread; `CPUs 10,27,31,43,53,63,70,74` for 8-thread). Every row records median, IQR, min, Q1, Q3, max, `perf stat` (`instructions`, `cycles`, `IPC`, `branches`, `branch_misses`, `l1d_misses`, `cache_misses`), peak RSS, and raw/stripped/`.text` binary sizes via [`measure.aln`](measure.aln).
- **Methodology disclosure (`exprc` `perf` counters):** In Phase 1, `exprc` `perf stat` invocations omitted a positional argument and therefore measured combined eval+compile runs (wall times were unaffected). Isolated per-mode counters were confirmed in Phase 2 profiling: `exprc-eval` `1,602M` vs `905M` instructions (`1.77x`), `exprc-compile` `3,183M` vs `1,575M` instructions (`2.02x`).

## Phase 1 Baseline Scoreboard Summary

Across all **5 benchmark categories** (**63 canonical rows**, plus `PermuteNoFold` anti-constant-folding control = 64 total rows):

- **Overall canonical tally:** **23 `#1 vs Rattle`**, **2 `Tie (hardware ceiling)`**, **38 `Active WIP`** (including `PermuteNoFold` control: 24 win / 2 tie / 38 WIP).
- **Runtime workloads (Categories 1 to 4, 53 canonical rows):** **16 `#1 vs Rattle`**, **1 `Tie`**, **36 `Active WIP`**.
- **Category 1 (AWFY 14/14):** **9 `#1 vs Rattle`**, **0 Tie**, **5 `Active WIP`** (**1.231x faster overall 14-benchmark geometric mean vs Rattle best**, `1.259x` vs `gcc`, `1.395x` vs `clang`, `1.579x` vs `rustc`).
- **Category 2 (Alien Mesh Ray Tracer 3/3):** **3 `#1 vs Rattle` (100% sweep vs Rattle and C)**, **0 Tie**, **0 `Active WIP`**.
- **Category 3 (10 Core Systems & Stdlib Micros, 11 timed rows):** **4 `#1 vs Rattle`**, **1 `Tie`** (`int_loop`), **6 `Active WIP`**.
- **Category 4 (Rattle Flagship Examples: `exprc`, `rounding`, `zlib`, `ray_tracer`, 25 timed rows):** **0 `#1 vs Rattle`**, **0 Tie**, **25 `Active WIP`**.
- **Category 5 (Compiler, Binary Size, Startup & Self-Compile, 10 rows):** **7 `#1 vs Rattle`**, **1 `Tie`** (`startup_empty`), **2 `Active WIP`** (`compile_json_xlang`, `compile_awfy_all14`).

## Category 1: AWFY 14/14 (`9 #1`, `5 Active WIP`, `1.231x` Geomean Faster vs Rattle Best)

Lower median time (ms) is better. Ratio is `Alien / Rattle best` (`< 1.000x` means Alien is faster):

- **`Storage`** (`#1 vs Rattle`, `0.224x`): Alien **`15.384 ms`** vs Rattle best `68.660 ms` (`rattle_plain`; `rustd` `71.723 ms`, `gcc` `93.582 ms`, `rust` `173.236 ms`; **4.46x faster**).
- **`Mandelbrot`** (`#1 vs Rattle`, `0.295x`): Alien **`12.879 ms`** vs Rattle best `43.587 ms` (`rustd`; `plain` `43.710 ms`, `gcc` `41.855 ms`, `rust` `42.108 ms`; **3.38x faster**).
- **`Permute`** (`#1 vs Rattle`, `0.484x`): Alien **`8.365 ms`** vs Rattle best `17.275 ms` (`plain`; `rustd` `18.181 ms`, `gcc` `13.202 ms`, `rust` `20.761 ms`; **2.07x faster**; `PermuteNoFold` anti-constant-folding control matches at `8.365 ms` vs Rattle `17.281 ms` and `gcc` `21.550 ms`).
- **`NBody`** (`#1 vs Rattle`, `0.697x`): Alien **`10.611 ms`** vs Rattle best `15.226 ms` (`plain`; `rustd` `15.300 ms`, `gcc` `30.158 ms`, `rust` `10.838 ms`; **1.43x faster**).
- **`Towers`** (`#1 vs Rattle`, `0.699x`): Alien **`7.198 ms`** vs Rattle best `10.299 ms` (`plain`; `rustd` `10.698 ms`, `gcc` `8.104 ms`, `rust` `11.331 ms`; **1.43x faster**).
- **`Sieve`** (`#1 vs Rattle`, `0.702x`): Alien **`13.709 ms`** vs Rattle best `19.520 ms` (`plain`; `rustd` `20.065 ms`, `gcc` `16.693 ms`, `rust` `16.402 ms`; **1.42x faster**).
- **`Richards`** (`#1 vs Rattle`, `0.845x`): Alien **`3.340 ms`** vs Rattle best `3.954 ms` (`plain`; `rustd` `4.527 ms`, `gcc` `2.641 ms`, `rust` `4.323 ms`; **1.18x faster**).
- **`Queens`** (`#1 vs Rattle`, `0.951x`): Alien **`4.830 ms`** vs Rattle best `5.077 ms` (`plain`; `rustd` `5.327 ms`, `gcc` `6.192 ms`, `rust` `5.237 ms`; **1.05x faster**).
- **`DeltaBlue`** (`#1 vs Rattle`, `0.954x`): Alien **`4.855 ms`** vs Rattle best `5.091 ms` (`plain`; `rustd` `5.788 ms`, `gcc` `4.987 ms`, `rust` `7.223 ms`; **1.05x faster**).
- **`List`** (`Active WIP`, `1.120x`): Alien `15.889 ms` vs Rattle best `14.188 ms` (`plain`; `rustd` `20.744 ms`, `gcc` `11.012 ms`, `rust` `22.370 ms`).
  - **Root cause:** Full GC-sentinel frame prologue on zero-root `tail-tak`, split `shorter-than` loops with redundant nil-checks (`+181k` branch misses), missing 1-level recursive self-inlining, and un-arena'd cons cells (`5.5x` higher L1d misses).
- **`Bounce`** (`Active WIP`, `1.245x`): Alien `12.948 ms` vs Rattle best `10.402 ms` (`plain`; `rustd` `10.656 ms`, `gcc` `7.752 ms`, `rust` `24.647 ms`).
  - **Root cause:** Redundant `i32` overflow checks on wall bounces, repeated LCG seed untag/retag in `init-balls`, missing AVX2 vectorization, and per-iteration heap `i32-vec` nursery churn (`14x` higher L1d misses).
- **`CD`** (`Active WIP`, `1.253x`): Alien `16.713 ms` vs Rattle best `13.338 ms` (`plain`; `rustd` `13.828 ms`, `gcc` `15.994 ms`, `rust` `16.802 ms`).
  - **Root cause:** Unhoisted `f64` `.rodata` constants in `pop-iiv-pp`/`pn`, legacy 2-address SSE2 `movdqa` churn without VEX/SLP `vdivpd`, uninlined cyclic helpers with full frames, missing backwards-induction BCE, and unsunk RBT fixnum tagging (`+55%` instructions).
- **`Havlak`** (`Active WIP`, `1.678x`): Alien `7.973 ms` vs Rattle best `4.752 ms` (`plain`; `rustd` `6.752 ms`, `gcc` `5.550 ms`, `rust` `6.644 ms`).
  - **Root cause:** `2.59x` instruction count (`1,113M` vs `429M`) from LICM failing to hoist `len(f)` across `i32-vec-set`, uninlined cyclic helpers (`step-d-walk`/`step-e-drain`), redundant `i32` range checks and tag/untag chains in `dfs-loop`, and missing backwards-induction/stride-8 BCE.
- **`Json`** (`Active WIP`, `2.202x`): Alien `7.001 ms` vs Rattle best `3.179 ms` (`rustd`; `plain` `3.224 ms`, `gcc` `5.029 ms`, `rust` `5.082 ms`).
  - **Root cause:** AIR-H inliner rejects cyclic token helpers leaving 15+ parsers out-of-line with heavy GC-sentinel frames, 30-instruction `seto` BCE pre-checks on short loops, redundant byte sign/zero extensions, and un-arena'd zero-filled parse buffers (`2.6x` higher L1d misses).

## Category 2: Alien Mesh Ray Tracer (`3/3 = 100% #1 vs Rattle and C`)

50,000-triangle torus SAH BVH build + 640x480 multi-bounce path tracing (`2 spp`, bit-exact RGBA SHA-256 parity):

- **`bvh_torus_1t`** (`#1 vs Rattle`, `0.994x`): Alien **`45.571 ms`** vs Rattle `45.831 ms` and C `52.104 ms`.
- **`mesh_render_640x480_1t`** (`#1 vs Rattle`, `0.878x`): Alien **`811.655 ms`** vs Rattle `924.844 ms` (**1.14x faster**) and C `1,109.969 ms` (**1.37x faster**).
- **`mesh_render_640x480_8t`** (`#1 vs Rattle`, `0.815x`): Alien **`106.744 ms`** vs Rattle `131.015 ms` (**1.23x faster**, `7.60x` 8-core scaling) and C `155.157 ms` (**1.45x faster**).

## Category 3: 10 Core Systems & Stdlib Micro-Benchmarks (`4 #1`, `1 Tie`, `6 Active WIP`)

11 timed rows across 10 core workloads (`vec_f64` measured in both scalar and SIMD variants):

- **`sha256_2m`** (`#1 vs Rattle`, `0.217x`): Alien **`1.448 ms`** vs Rattle `6.674 ms` (**4.61x faster**) and C `8.432 ms` (**5.82x faster**).
- **`vec_i32`** (`#1 vs Rattle`, `0.323x`): Alien **`3.601 ms`** vs Rattle `11.140 ms` (**3.09x faster**) and C `10.284 ms` (**2.86x faster**).
- **`json_xlang`** (`#1 vs Rattle`, `0.855x`): Alien **`66.914 ms`** vs Rattle `78.288 ms` (**1.17x faster**) and C `158.795 ms` (**2.37x faster**).
- **`sexp_audit`** (`#1 vs Rattle`, `0.913x`): Alien **`293.700 ms`** vs Rattle `321.647 ms` (**1.10x faster**) and C `325.129 ms` (**1.11x faster**).
- **`int_loop`** (`Tie (hardware ceiling)`, `1.004x`): Alien `85.004 ms` vs Rattle `84.702 ms` and C `84.780 ms` (within 0.4% at the serial integer-ALU clock ceiling).
- **`vec_f64_scalar`** (`Active WIP`, `1.199x`): Alien `26.589 ms` vs Rattle `22.168 ms` and C `23.431 ms`.
  - **Root cause:** 16-byte vector header misaligns AVX-512 payloads causing 100% 64-byte cache-line splits (`+21.5%` L2 requests), nursery overflow/mmap page-fault churn (`~2.2 ms/run`), and unvectorized scalar init/sum loops.
- **`text_i64`** (`Active WIP`, `1.205x`): Alien `11.723 ms` vs Rattle `9.727 ms` and C `17.906 ms`.
  - **Root cause:** Linker unconditionally aliases `rt_w1n_fmt_u64_long` to the slow diet formatter (`41.4%` of runtime) even at `-O2`, plus missing `u64` loop-variable unboxing (`21%` BigInt boxing) and multi-hop decimal parsing without a 4-digit SWAR tail.
- **`vec_f64_simd`** (`Active WIP`, `1.292x`): Alien `26.744 ms` vs Rattle `20.693 ms` and C `24.206 ms`.
  - **Root cause:** Same 16-byte header 64-byte cache-line split penalty on AVX-512 `vmovupd` loads/stores (`+21.5%` L2 requests), nursery overflow page faults (`~1,953` minor faults/run), and scalar init/sum passes (`9.2%` of runtime).
- **`fib42`** (`Active WIP`, `1.734x`): Alien `1,343.397 ms` vs Rattle `774.921 ms` and C `381.324 ms`.
  - **Root cause:** Missing tail-recursion-modulo-addition (TRMC) loop conversion doubling recursive calls (`1.73B` vs `867M`), redundant fixnum tag check on self-calls, full frame prologue on zero-root leaf, and no 1-level recursive peeling.
- **`hashmap_u64`** (`Active WIP`, `2.589x` flat / `10.146x` idiomatic `(!map)`): Alien flat `12.252 ms` (idiomatic `(!map i64 i64)` `48.023 ms`) vs Rattle `4.733 ms` and C `10.220 ms`.
  - **Root cause:** Scalar linear-probing flat map hits `12x` more branch misses than Rattle's 16-byte AVX2 SIMD tag-window SwissTable plus `44.4%` cycles stalled on `imul $8` tagging and LOS writability checks; idiomatic `(!map)` hits an old-space FBIP COW fallback bug plus 4-level HAMT pointer chasing.
- **`sort_i64`** (`Active WIP`, `5.888x` vs `rattle_unstable`): Alien `48.389 ms` vs Rattle `sort_unstable` `8.218 ms` (`rattle_stable` `16.816 ms`, C `38.909 ms`).
  - **Root cause:** Comparison Hoare quicksort hits a `7.45M` branch-misprediction wall (IPC `1.49` vs `3.88`, `23.3x` more misses than Rattle's branchless Lomuto + sorting network), compounded by per-element `imul $8` fixnum tagging and no native radix/vector sort builtin.

## Category 4: Rattle Flagship Examples (`0/25 #1`, `25 Active WIP`)

All four upstream Rattle flagship example workloads currently trail peak Rattle and are marked `Active WIP`:

- **`exprc` (expression parser, evaluator, and x86-64 ELF compiler; 2 rows `Active WIP`):**
  - **`exprc-eval`** (`Active WIP`, `1.520x`): Alien `210.767 ms` (`139.8 MiB` RSS) vs Rattle `138.706 ms` (`4.6 MiB` RSS) and C `159.548 ms`.
  - **`exprc-compile`** (`Active WIP`, `1.646x`): Alien `347.047 ms` (`139.8 MiB` RSS) vs Rattle `210.891 ms` (`4.6 MiB` RSS) and C `302.036 ms`.
  - **Root cause:** `rt_arena_exit_mv` never rewinds the nursery bump pointer `hp`, causing `139.8 MiB` RSS (`30.4x`), `54 ms` / `36.5 ms` kernel page-fault time, and `8.4x` L1d misses; compounded by 35 to 40 instruction typed ADT `match` checks, boxed 0-field enums, 61-bit BigInt boxing on 64-bit literals (`14.6%`), and ~15 heap objects per AST node with 4x buffer copies across 5 `strbuf`s.
- **`rounding` (4M correctly-rounded `f32` transcendental evals across 20 functions; 1 row `Active WIP`):**
  - **`rounding`** (`Active WIP`, `6.897x`): Alien `108.581 ms` vs Rattle `15.744 ms` and C `cr-f32` `37.575 ms`.
  - **Root cause:** Software `f32 <-> f64` bit-packing plus accidental `u64` heap boxing (`~28%` instructions), full 53-bit `f64` kernels instead of compact 24-bit `f32` minimax polynomials with a 3-instruction Ziv midpoint filter (`~55%` cycles), legacy 2-address SSE2 with per-FMA CPUID checks, and 32 non-inlined calls per sweep iteration.
- **`zlib` (`lib/deflate.aln` vs pure Rattle `rattle_faster`, AVX-512 `rattle_asm`, and system `c_libz`; 18 rows `Active WIP`):**
  - **`text_4m` (4 MiB):** L1 compress `45.45 ms` (`88.0 MiB/s`) vs Rattle best `7.36 ms` (`543.2 MiB/s`, `6.173x`); L1 decompress `11.98 ms` (`333.9 MiB/s`) vs `2.38 ms` (`1,682.6 MiB/s`, `5.039x`); L6 compress-zlib `127.34 ms` vs `21.34 ms` (`5.968x`); L6 decompress-zlib `9.71 ms` vs `2.00 ms` (`4.850x`); L6 compress-raw `128.23 ms` vs `21.19 ms` (`6.052x`); L6 decompress-raw `9.47 ms` vs `1.95 ms` (`4.863x`).
  - **`json_4m` (4 MiB):** L1 compress `4.28 ms` (`944.7 MiB/s`) vs `1.36 ms` (`2,963.5 MiB/s`, `3.137x`); L1 decompress `2.66 ms` vs `0.43 ms` (`6.146x`); L6 compress-zlib `14.83 ms` vs `10.88 ms` (`1.363x`); L6 decompress-zlib `2.47 ms` vs `0.42 ms` (`5.879x`); L6 compress-raw `14.91 ms` vs `10.94 ms` (`1.363x`); L6 decompress-raw `2.37 ms` vs `0.36 ms` (`6.532x`).
  - **`mixed_2m` (2 MiB):** L1 compress `42.64 ms` vs `2.86 ms` (`14.890x`); L1 decompress `9.81 ms` vs `4.17 ms` (`2.355x`); L6 compress-zlib `15.77 ms` vs `14.26 ms` (`1.106x`, beating pure `rattle_faster` `17.54 ms` and `c_libz` `115.67 ms`); L6 decompress-zlib `9.64 ms` vs `4.18 ms` (`2.307x`); L6 compress-raw `16.14 ms` vs `13.79 ms` (`1.171x`, beating pure `rattle_faster` `17.56 ms` and `c_libz` `115.36 ms`); L6 decompress-raw `9.63 ms` vs `4.10 ms` (`2.349x`).
  - **Root causes (93% to 100% pure algorithm/codegen gap, not just AVX-512):** Cold nursery 4 KiB page faults inside the timed region (`~1.15 ms` per 4 MiB decompress), non-NOGC-leaf `deflate/inf-codes` emitting 9 stack root-clears per back-edge, out-of-line `strbuf-push-backref` consuming `28%` to `33%` of inflate cycles, 1-symbol branching Huffman decode (`8.3x` branch misses), an `enc-scan-greedy` skip-path bug hashing every byte during `miss >= 128` skips (`mixed_2m` L1), and 12-param spilled `enc-multi-run` L6 search with 3 hash tables vs Rattle's 4 KiB chunked DP planner + 6 AVX-512 `asm fn` kernels. (Alien beats system `c_libz` on 12 of 18 rows and uses `3.1x` to `6.1x` lower peak RSS: `10.5` to `21.0 MiB` vs `63.0` to `69.0 MiB`.)
- **`ray_tracer` (`stairs` & `town`, 320x180, 256 SPP; 4 rows `Active WIP`):**
  - **`stairs_320x180_1t`** (`Active WIP`, `10.977x`): Alien `7,850.80 ms` vs Rattle AVX2 `715.17 ms` (AVX-512 `756.64 ms`).
  - **`stairs_320x180_8t`** (`Active WIP`, `8.361x`): Alien `1,136.53 ms` (`6.91x` scaling) vs Rattle AVX2 `135.93 ms` (`5.26x` scaling; AVX-512 `145.84 ms`).
  - **`town_320x180_1t`** (`Active WIP`, `7.418x`): Alien `15,138.20 ms` vs Rattle AVX2 `2,040.78 ms` (AVX-512 `2,234.61 ms`).
  - **`town_320x180_8t`** (`Active WIP`, `6.772x`): Alien `2,085.40 ms` (`7.26x` scaling) vs Rattle AVX2 `307.96 ms` (`6.63x` scaling; AVX-512 `338.36 ms`).
  - **Root cause:** Scalar `f64` BVH2 vs Rattle's 8-wide AVX2 `f32` ray packets + 8-child SoA BVH8 (`~3x` to `4x` hardware SIMD width on Zen 4), compounded by `9.65 GB` / `2,302` minor GCs from `>9`-FP-arg heap boxing, 18 stack reloads per node, double-`ucomisd` `f64>=` (`13.1%`), and unhoisted `SceneData` tag/bounds checks.

## Category 5: Compiler, Binary Size, Startup & Self-Compile (`7 #1`, `1 Tie`, `2 Active WIP`)

- **Cold startup latency:**
  - **`startup_hello`** (`#1 vs Rattle`, `0.920x`): Alien **`1.395 ms`** vs Rattle `1.516 ms`, C `1.654 ms`, Rust `1.888 ms`.
  - **`startup_empty`** (`Tie (hardware ceiling)`, `1.012x`): Alien `1.425 ms` (IQR `0.263 ms`) vs Rattle `1.408 ms` (IQR `0.227 ms`), C `1.700 ms`, Rust `1.761 ms` (within `0.017 ms` Linux `execve` floor).
- **Minimal stripped static binary size:**
  - **`binary_size_empty`** (`#1 vs Rattle`, `0.181x`): Alien **`9,824 B`** vs Rattle `54,264 B` (**5.52x smaller**), C `14,888 B`, Rust `332,480 B`.
  - **`binary_size_hello`** (`#1 vs Rattle`, `0.146x`): Alien **`9,888 B`** vs Rattle `67,848 B` (**6.86x smaller**), C `15,032 B`, Rust `337,296 B`.
- **Release cold compile time (`alien -O2` vs `rattle -O3 --whole-program --no-fallback`):**
  - **`compile_hello`** (`#1 vs Rattle`, `0.285x` vs 8T / `0.260x` vs 1T): Alien **`21.68 ms`** vs Rattle `-O3 --whole-program` `83.24 ms` (1T) / `76.03 ms` (8T), C `gcc -O3` `30.34 ms`, Rust `60.73 ms` (unoptimized `rattle_dev` is `9.15 ms`).
  - **`compile_fib42`** (`#1 vs Rattle`, `0.228x`): Alien **`67.35 ms`** vs Rattle `-O3 --whole-program` `296.00 ms`, C `gcc -O3` `79.33 ms` (unoptimized `rattle_dev` is `14.77 ms`).
  - **`compile_json_xlang`** (`Active WIP`, `2.241x`): Alien `979.83 ms` vs Rattle `-O3 --whole-program` `437.19 ms`, C `gcc -O3` `258.81 ms` (`rattle_dev` `23.06 ms`).
    - **Root cause:** Single-threaded `alien -O2` recompiles stdlib and runs full AIR optimization from scratch per invocation, whereas Rattle links precompiled `.rti`/`.rts` stdlib artifacts.
  - **`compile_awfy_all14`** (`Active WIP`, `18.904x` vs 1T / `56.126x` vs 8T): Alien `13,247.77 ms` (14 separate standalone binaries compiled sequentially on 1 thread) vs Rattle `700.79 ms` (1T) / `236.04 ms` (8T) for 1 combined binary, C `gcc` `1,207.06 ms`, Rust `1,194.32 ms`.
    - **Root cause:** 14 separate single-threaded compiler invocations repeat startup and stdlib lowering 14 times instead of compiling a combined binary or caching precompiled stdlib artifacts in parallel.
- **Self-compile fixed point & compiler binary size:**
  - **`bootstrap_self_compile_time`** (`#1 vs Rattle`, `0.335x`): Alien Stage-3 (1 thread, Stage-2 == Stage-3 `sha256 3360c5b3...`) **`16.1 s`** vs Rattle Stage-5 (24 threads, Stage-4 == Stage-5 `sha256 f33002fb...`) `48.0 s` (**2.98x faster wall time** on 1 thread vs 24 threads; Rattle full cold bootstrap `7,939 s`).
  - **`bootstrap_compiler_binary_size`** (`#1 vs Rattle`, `0.311x`): Alien compiler **`34,755,392 B`** (`33.1 MiB`, plus `1.21 MiB` CLI) vs Rattle compiler `111,869,920 B` (`106.7 MiB`; **3.22x smaller**).

## Reproducibility Guide

1. **Build Alien (`-O2` self-hosted fixed point):**
   ```sh
   make compiler tools
   ```
2. **Build upstream Rattle (`https://github.com/anthropics/rattle` at `3237c1496b`):**
   - Bootstrap Rattle through Stage-4 == Stage-5 fixed point per its upstream build instructions, prebuild the `-O3` stdlib crates (`core,os,access,heap,global,alloc,std`), and compile release workloads with `-O3 --whole-program --no-fallback` (adding `--processor x86-64-v4+vbmi2+vnni+vpopcntdq` for the proved AVX-512 `zlib` and `ray_tracer` builds).
3. **Compile and run the telemetry harness [`measure.aln`](measure.aln):**
   ```sh
   ./build/alien -O2 --lib-dir lib --file bench/rattle/measure.aln --out-elf /tmp/rattle_measure
   /tmp/rattle_measure --pin 10 --warmup 2 --reps 9 -- ./your_binary [args...]
   ```
   Pass `--parse-us KEY` to extract in-process `KEY=<microseconds>` timers (for example on AWFY or `exprc`) and `--bin PATH` when the executable being sized differs from `argv[0]`. Always pin measurements to quiet idle physical cores (`taskset -c`), verify bit-exact checksum parity across all runtimes before timing, and validate `results.json` with `python3 -m json.tool bench/rattle/results.json > /dev/null`.
