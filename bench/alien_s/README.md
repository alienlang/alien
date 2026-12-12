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

# Customize interleaved round count (default 9, checked-in scorecard uses 15, max 64)
./build/alien-run --lib-dir lib bench/alien_s/run_bench.aln --rounds 15 --out-json bench/alien_s/results.json
```

## Scorecard (`AMD EPYC-Genoa`, x86-64)

Measured with `15` interleaved rounds pinned to one CPU (`taskset -c 0`), `5/5` bit-exact parity verified across Alien-S (`--verify-ir`), GCC 11.5 `-O3`, Clang 23.1 `-O3`, and Rust 1.99 `#![no_std]` `-O3`. Raw structured output is checked into [`results.json`](results.json).

### Compiled `.text` Footprint (All 5 Canonical Leaves)

- **Alien-S `x86-64-none -O2 --verify-ir` (`--leaf-align 16`):**
  - **Total `.text`:** **1,295 B** (`1,264 B` leaves sum, `0` undefined symbols; smaller than Rust `no_std -O3` while 2x-unrolling the 8-byte word scans and unrolling `crc32c_sw` over GF(2))
  - **Per leaf:** `cmp_bytes` 309 B, `eq_bytes` 274 B, `find_byte` 270 B, `scan_dec_exp` 172 B, `crc32c_sw` 239 B
  - **Code size vs speed note:** Checked 2x stride-16 scan unrolling and GF(2) CRC-32C expansion trade ~300 B of `.text` relative to Clang's 1x unchecked loops for up to 2.35x faster execution while staying 60 B smaller than Rust `no_std -O3` with zero undefined symbols.
- **Alien-S `aarch64-none -O2 --verify-ir` (`--leaf-align 16`):**
  - **Total `.text`:** **1,340 B** (`1,304 B` leaves sum, `0` undefined symbols)
  - **Per leaf:** `cmp_bytes` 328 B, `eq_bytes` 324 B, `find_byte` 228 B, `scan_dec_exp` 220 B, `crc32c_sw` 204 B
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
  - **Alien-S `-O2`:** **13.95 ns/call** (`18.35 GB/s`, `71.69 Mcalls/s`; fastest of all 4 arms)
  - **Clang `-O3`:** `14.94 ns/call` (`17.14 GB/s`; Alien-S **1.07x** faster paired)
  - **GCC `-O3`:** `16.06 ns/call` (`15.94 GB/s`; Alien-S **1.10x** faster paired)
  - **Rust `no_std -O3`:** `20.74 ns/call` (`12.35 GB/s`; Alien-S **1.49x** faster)
- **`eq_bytes` (256 B 8-byte word equality scan):**
  - **Alien-S `-O2`:** **10.17 ns/call** (`25.16 GB/s`, `98.30 Mcalls/s`; fastest of all 4 arms)
  - **Clang `-O3`:** `13.95 ns/call` (`18.35 GB/s`; Alien-S **1.37x** faster paired)
  - **GCC `-O3`:** `15.89 ns/call` (`16.11 GB/s`; Alien-S **1.53x** faster paired)
  - **Rust `no_std -O3`:** `20.58 ns/call` (`12.44 GB/s`; Alien-S **2.02x** faster)
- **`find_byte` (256 B SWAR byte scan + `ctz` hit at offset 253):**
  - **Alien-S `-O2`:** **22.20 ns/call** (`11.53 GB/s`, `45.04 Mcalls/s`; fastest of all 4 arms)
  - **Clang `-O3`:** `26.79 ns/call` (`9.55 GB/s`; Alien-S **1.16x** faster paired)
  - **GCC `-O3`:** `26.92 ns/call` (`9.51 GB/s`; Alien-S **1.21x** faster paired)
  - **Rust `no_std -O3`:** `28.97 ns/call` (`8.84 GB/s`; Alien-S **1.31x** faster)
- **`scan_dec_exp` (8-case decimal exponent scanner batch, ~10 B/call):**
  - **Alien-S `-O2`:** **5.94 ns/call** (`168.24 Mcalls/s`; faster than Clang and Rust, within 0.27 ns of GCC)
  - **GCC `-O3`:** `5.68 ns/call` (`176.18 Mcalls/s`; leads by 0.27 ns on predictable loop-carried guard branch)
  - **Clang `-O3`:** `6.33 ns/call` (`158.08 Mcalls/s`; Alien-S **1.05x** faster paired)
  - **Rust `no_std -O3`:** `6.75 ns/call` (`148.17 Mcalls/s`; Alien-S **1.14x** faster)
- **`crc32c_sw` (256 B branchless software Castagnoli CRC-32C, zero lookup table):**
  - **Alien-S `-O2`:** **1,271.98 ns/call** (`201.26 MB/s`; fastest of all 4 arms via GF(2) parallel 8-bit unroll)
  - **Rust `no_std -O3`:** `1,476.73 ns/call` (`173.36 MB/s`; Alien-S **1.16x** faster)
  - **Clang `-O3`:** `1,583.94 ns/call` (`161.62 MB/s`; Alien-S **1.24x** faster paired)
  - **GCC `-O3`:** `2,994.74 ns/call` (`85.48 MB/s`; Alien-S **2.35x** faster paired)

### Audited Bare-Metal Fixtures and Layer-1 T0 Footprint

Recorded via [`freestanding_footprint.aln`](../../examples/alien_os/embedded/freestanding_footprint.aln) (`--audit-fixtures` and `--audit-t0`, zero `.rodata`, zero `.bss`, zero libc edges):

- **Minimal bare-metal fixture (`baseline` / `probe`):**
  - **`x86_64-none`:** baseline `4 B` `.text` (`44 B` file load), probe `27 B` `.text` (`67 B` file load, `8 B` static stack)
  - **`aarch64-none`:** baseline `8 B` `.text` (`48 B` file load), probe `32 B` `.text` (`72 B` file load, `0 B` static stack)
- **Layer-1 T0 4-root freestanding inventory (`--audit-t0`):**
  - **`x86_64-none`:** `4` verified leaves, **257 B** leaf binary (`261 B` `.text`, `301 B` file load, `4,397 B` memory load with 4 KiB stack, `no_libc_verified = true`)
  - **`aarch64-none`:** `4` verified leaves, **236 B** leaf binary (`244 B` `.text`, `284 B` file load, `4,380 B` memory load with 4 KiB stack, `no_libc_verified = true`)
