# Typed Alien-S Bare-Metal Benchmark Suite

Reproducible freestanding `.text` footprint and live execution latency benchmarks comparing **Typed Alien-S** (`--target x86-64-none -O2 --verify-ir` and `--target aarch64-none -O2 --verify-ir`) against matched **GCC `-O3`**, **Clang `-O3`**, and **Rust `#![no_std]` `-O3`** baselines across five canonical checked byte-slice leaves.

See [Typed Alien-S Reference](../../docs/ALIEN-S.md) for the surface dialect, bounds-check elimination, and freestanding target contracts.

## Suite Layout

- [`leaves.aln`](leaves.aln): Five canonical checked Typed Alien-S leaves (`cmp_bytes`, `eq_bytes`, `find_byte`, `scan_dec_exp`, `crc32c_sw`) using pure checked slice reads (`load-u64`, `load-u32`, `load-u16`, `at`, `len`) with zero GC, zero libc, and zero heap allocation.
- [`c_ref.c`](c_ref.c): Exact matched C11 freestanding implementations compiled with `-O3 -fno-builtin -ffreestanding` under both GCC and Clang.
- [`rs_ref.rs`](rs_ref.rs) and [`rs_panic_stub.c`](rs_panic_stub.c): Exact matched Rust 2021 `#![no_std]` checked-slice implementations compiled with `-C opt-level=3 -C panic=abort --crate-type=lib --emit=obj`, plus a minimal abort stub for any unelided Rust bounds-check panic symbols.
- [`harness.c`](harness.c): Interleaved `CLOCK_MONOTONIC_RAW` timing harness that verifies **5/5 bit-exact result parity** across all arms before timing and reports the median of the best 3 interleaved rounds.
- [`run_bench.aln`](run_bench.aln): Pure-Alien reproducible runner discovering optional host compilers from `PATH`, printing `[SKIP]` cleanly when any optional baseline is absent, auditing [`freestanding_footprint.aln`](../../examples/alien_os/embedded/freestanding_footprint.aln), and writing [`results.json`](results.json).

## Reproduction

```bash
# Run the full suite (writes bench/alien_s/results.json)
./build/alien-run --lib-dir lib bench/alien_s/run_bench.aln --out-json bench/alien_s/results.json

# Customize interleaved round count (default 9, max 64)
./build/alien-run --lib-dir lib bench/alien_s/run_bench.aln --rounds 9 --out-json bench/alien_s/results.json
```

## Scorecard (`AMD EPYC-Genoa`, x86-64)

Measured with `15` interleaved rounds pinned to one CPU (`taskset -c 0`), `5/5` bit-exact parity verified across Alien-S (`--verify-ir`), GCC 11.5 `-O3`, Clang 23.1 `-O3`, and Rust 1.99 `#![no_std]` `-O3`. Raw structured output is checked into [`results.json`](results.json).

### Compiled `.text` Footprint (All 5 Canonical Leaves)

- **Alien-S `x86-64-none -O2 --verify-ir` (`--leaf-align 16`):**
  - **Total `.text`:** **1,295 B** (`1,258 B` leaves sum, `0` undefined symbols; smaller than Rust `no_std -O3` while 2x-unrolling the 8-byte word scans and unrolling `crc32c_sw` over GF(2))
  - **Per leaf:** `cmp_bytes` 309 B, `eq_bytes` 274 B, `find_byte` 250 B, `scan_dec_exp` 186 B, `crc32c_sw` 239 B
  - **Note on `-O1` / 1x size vs `-O2` speed:** At `-O2`, 2x stride-16 unrolling and GF(2) CRC-32C expansion trade ~300 B of `.text` for 1.04x to 2.24x faster execution against Clang/GCC/Rust `-O3`.
- **Alien-S `aarch64-none -O2 --verify-ir` (`--leaf-align 16`):**
  - **Total `.text`:** **1,340 B** (`1,292 B` leaves sum, `0` undefined symbols)
  - **Per leaf:** `cmp_bytes` 324 B, `eq_bytes` 324 B, `find_byte` 228 B, `scan_dec_exp` 212 B, `crc32c_sw` 204 B
- **Clang `-O3 -fno-builtin -ffreestanding` (x86-64):**
  - **Total `.text`:** **995 B** (`957 B` leaves sum, `0` undefined symbols; 1x word loops without bounds checks)
  - **Per leaf:** `cmp_bytes` 260 B, `eq_bytes` 135 B, `find_byte` 184 B, `scan_dec_exp` 151 B, `crc32c_sw` 227 B
- **GCC `-O3 -fno-builtin -ffreestanding` (x86-64):**
  - **Total `.text`:** **1,243 B** (`1,206 B` leaves sum, `0` undefined symbols)
  - **Per leaf:** `cmp_bytes` 424 B, `eq_bytes` 169 B, `find_byte` 231 B, `scan_dec_exp` 163 B, `crc32c_sw` 219 B
- **Rust `#![no_std]` `-C opt-level=3 -C panic=abort` (x86-64):**
  - **Total `.text`:** **1,355 B** (`1,355 B` leaves sum, `2` external bounds-check panic relocations)
  - **Per leaf:** `cmp_bytes` 385 B, `eq_bytes` 314 B, `find_byte` 224 B, `scan_dec_exp` 203 B, `crc32c_sw` 229 B

### Live Execution Latency and Throughput (x86-64)

- **`cmp_bytes` (256 B SWAR unsigned lexicographic compare, differing at tail byte):**
  - **Alien-S `-O2`:** **14.02 ns/call** (`18.26 GB/s`, `71.32 Mcalls/s`; fastest of all 4 arms)
  - **GCC `-O3`:** `15.84 ns/call` (`16.16 GB/s`; Alien-S **1.13x** faster paired)
  - **Clang `-O3`:** `16.75 ns/call` (`15.29 GB/s`; Alien-S **1.02x** faster paired)
  - **Rust `no_std -O3`:** `20.22 ns/call` (`12.66 GB/s`; Alien-S **1.44x** faster)
- **`eq_bytes` (256 B 8-byte word equality scan):**
  - **Alien-S `-O2`:** **11.43 ns/call** (`22.40 GB/s`, `87.51 Mcalls/s`; fastest of all 4 arms)
  - **Clang `-O3`:** `15.37 ns/call` (`16.65 GB/s`; Alien-S **1.35x** faster paired)
  - **GCC `-O3`:** `16.30 ns/call` (`15.71 GB/s`; Alien-S **1.42x** faster paired)
  - **Rust `no_std -O3`:** `20.62 ns/call` (`12.42 GB/s`; Alien-S **1.80x** faster)
- **`find_byte` (256 B SWAR byte scan + `ctz` hit at offset 253):**
  - **Alien-S `-O2`:** **23.01 ns/call** (`11.13 GB/s`, `43.47 Mcalls/s`; fastest of all 4 arms)
  - **GCC `-O3`:** `28.91 ns/call` (`8.86 GB/s`; Alien-S **1.26x** faster paired)
  - **Clang `-O3`:** `29.75 ns/call` (`8.61 GB/s`; Alien-S **1.26x** faster paired)
  - **Rust `no_std -O3`:** `31.36 ns/call` (`8.16 GB/s`; Alien-S **1.36x** faster)
- **`scan_dec_exp` (8-case decimal exponent scanner batch, ~10 B/call):**
  - **Alien-S `-O2`:** **5.48 ns/call** (`182.42 Mcalls/s`; fastest of all 4 arms)
  - **GCC `-O3`:** `6.04 ns/call` (`165.62 Mcalls/s`; Alien-S **1.10x** faster paired)
  - **Clang `-O3`:** `6.80 ns/call` (`147.08 Mcalls/s`; Alien-S **1.21x** faster paired)
  - **Rust `no_std -O3`:** `7.32 ns/call` (`136.61 Mcalls/s`; Alien-S **1.34x** faster)
- **`crc32c_sw` (256 B branchless software Castagnoli CRC-32C, zero lookup table):**
  - **Alien-S `-O2`:** **1,313.38 ns/call** (`194.92 MB/s`; fastest of all 4 arms via GF(2) parallel 8-bit unroll)
  - **Rust `no_std -O3`:** `1,497.19 ns/call` (`170.99 MB/s`; Alien-S **1.14x** faster)
  - **Clang `-O3`:** `1,616.85 ns/call` (`158.33 MB/s`; Alien-S **1.21x** faster paired)
  - **GCC `-O3`:** `2,986.60 ns/call` (`85.72 MB/s`; Alien-S **2.27x** faster paired)

### Audited Bare-Metal Fixtures and Layer-1 T0 Footprint

Recorded via [`freestanding_footprint.aln`](../../examples/alien_os/embedded/freestanding_footprint.aln) (`--audit-fixtures` and `--audit-t0`, zero `.rodata`, zero `.bss`, zero libc edges):

- **Minimal bare-metal fixture (`baseline` / `probe`):**
  - **`x86_64-none`:** baseline `4 B` `.text` (`44 B` file load), probe `27 B` `.text` (`67 B` file load, `8 B` static stack)
  - **`aarch64-none`:** baseline `8 B` `.text` (`48 B` file load), probe `32 B` `.text` (`72 B` file load, `0 B` static stack)
- **Layer-1 T0 4-root freestanding inventory (`--audit-t0`):**
  - **`x86_64-none`:** `4` verified leaves, **257 B** leaf binary (`261 B` `.text`, `301 B` file load, `4,397 B` memory load with 4 KiB stack, `no_libc_verified = true`)
  - **`aarch64-none`:** `4` verified leaves, **236 B** leaf binary (`244 B` `.text`, `284 B` file load, `4,380 B` memory load with 4 KiB stack, `no_libc_verified = true`)
