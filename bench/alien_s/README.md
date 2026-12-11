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

## Baseline Scorecard (`AMD EPYC-Genoa`, x86-64)

Measured with `9` interleaved rounds pinned to one CPU (`taskset -c 0`), `5/5` bit-exact parity verified across Alien-S (`--verify-ir`), GCC 11.5 `-O3`, Clang 23.1 `-O3`, and Rust 1.99 `#![no_std]` `-O3`. Raw structured output is checked into [`results.json`](results.json).

### Compiled `.text` Footprint (All 5 Canonical Leaves)

- **Alien-S `x86-64-none -O2 --verify-ir` (`--leaf-align 16`):**
  - **Total `.text`:** **926 B** (`895 B` leaves sum, `0` undefined symbols)
  - **Per leaf:** `cmp_bytes` 251 B, `eq_bytes` 205 B, `find_byte` 165 B, `scan_dec_exp` 196 B, `crc32c_sw` 78 B
  - **Relative size:** **1.07x** smaller than Clang `-O3`, **1.34x** smaller than GCC `-O3`, and **1.46x** smaller than Rust `no_std -O3`
- **Alien-S `aarch64-none -O2 --verify-ir` (`--leaf-align 16`):**
  - **Total `.text`:** **980 B** (`956 B` leaves sum, `0` undefined symbols)
  - **Per leaf:** `cmp_bytes` 252 B, `eq_bytes` 248 B, `find_byte` 156 B, `scan_dec_exp` 216 B, `crc32c_sw` 84 B
- **Clang `-O3 -fno-builtin -ffreestanding` (x86-64):**
  - **Total `.text`:** **995 B** (`957 B` leaves sum, `0` undefined symbols)
  - **Per leaf:** `cmp_bytes` 260 B, `eq_bytes` 135 B, `find_byte` 184 B, `scan_dec_exp` 151 B, `crc32c_sw` 227 B
- **GCC `-O3 -fno-builtin -ffreestanding` (x86-64):**
  - **Total `.text`:** **1,243 B** (`1,206 B` leaves sum, `0` undefined symbols)
  - **Per leaf:** `cmp_bytes` 424 B, `eq_bytes` 169 B, `find_byte` 231 B, `scan_dec_exp` 163 B, `crc32c_sw` 219 B
- **Rust `#![no_std]` `-C opt-level=3 -C panic=abort` (x86-64):**
  - **Total `.text`:** **1,355 B** (`1,355 B` leaves sum, `2` external bounds-check panic relocations)
  - **Per leaf:** `cmp_bytes` 385 B, `eq_bytes` 314 B, `find_byte` 224 B, `scan_dec_exp` 203 B, `crc32c_sw` 229 B

### Live Execution Latency and Throughput (x86-64)

- **`cmp_bytes` (256 B SWAR unsigned lexicographic compare, differing at tail byte):**
  - **Alien-S `-O2`:** **16.74 ns/call** (`15.29 GB/s`, `59.74 Mcalls/s`; fastest of all 4 arms)
  - **GCC `-O3`:** `17.04 ns/call` (`15.02 GB/s`; Alien-S **1.02x** faster)
  - **Rust `no_std -O3`:** `22.03 ns/call` (`11.62 GB/s`; Alien-S **1.32x** faster)
  - **Clang `-O3`:** `27.49 ns/call` (`9.31 GB/s`; Alien-S **1.60x** faster)
- **`eq_bytes` (256 B 8-byte word equality scan):**
  - **Alien-S `-O2`:** **27.45 ns/call** (`9.33 GB/s`, `36.43 Mcalls/s`)
  - **Clang `-O3`:** `28.10 ns/call` (`9.11 GB/s`)
  - **Rust `no_std -O3`:** `22.10 ns/call` (`11.58 GB/s`)
  - **GCC `-O3`:** `16.22 ns/call` (`15.78 GB/s`)
- **`find_byte` (256 B SWAR byte scan + `ctz` hit at offset 253):**
  - **Alien-S `-O2`:** **41.10 ns/call** (`6.23 GB/s`, `24.33 Mcalls/s`)
  - **Rust `no_std -O3`:** `30.60 ns/call` (`8.37 GB/s`)
  - **Clang `-O3`:** `29.58 ns/call` (`8.65 GB/s`)
  - **GCC `-O3`:** `27.74 ns/call` (`9.23 GB/s`)
- **`scan_dec_exp` (8-case decimal exponent scanner batch, ~10 B/call):**
  - **Alien-S `-O2`:** **7.41 ns/call** (`134.97 Mcalls/s`)
  - **Rust `no_std -O3`:** `6.84 ns/call`
  - **Clang `-O3`:** `6.77 ns/call`
  - **GCC `-O3`:** `6.24 ns/call`
- **`crc32c_sw` (256 B branchless software Castagnoli CRC-32C, zero lookup table):**
  - **Alien-S `-O2`:** **3,031.76 ns/call** (`84.44 MB/s`; matches GCC `-O3` at 78 B `.text` vs 219 B)
  - **GCC `-O3`:** `2,984.92 ns/call` (`85.77 MB/s`)
  - **Clang `-O3`:** `1,605.26 ns/call` (`159.48 MB/s`, inner 8-bit loop unrolled)
  - **Rust `no_std -O3`:** `1,503.01 ns/call` (`170.33 MB/s`, inner 8-bit loop unrolled)

### Audited Bare-Metal Fixtures and Layer-1 T0 Footprint

Recorded via [`freestanding_footprint.aln`](../../examples/alien_os/embedded/freestanding_footprint.aln) (`--audit-fixtures` and `--audit-t0`, zero `.rodata`, zero `.bss`, zero libc edges):

- **Minimal bare-metal fixture (`baseline` / `probe`):**
  - **`x86_64-none`:** baseline `4 B` `.text` (`44 B` file load), probe `27 B` `.text` (`67 B` file load, `8 B` static stack)
  - **`aarch64-none`:** baseline `8 B` `.text` (`48 B` file load), probe `32 B` `.text` (`72 B` file load, `0 B` static stack)
- **Layer-1 T0 4-root freestanding inventory (`--audit-t0`):**
  - **`x86_64-none`:** `4` verified leaves, **298 B** leaf binary (`302 B` `.text`, `342 B` file load, `4,438 B` memory load with 4 KiB stack, `no_libc_verified = true`)
  - **`aarch64-none`:** `4` verified leaves, **236 B** leaf binary (`244 B` `.text`, `284 B` file load, `4,380 B` memory load with 4 KiB stack, `no_libc_verified = true`)
