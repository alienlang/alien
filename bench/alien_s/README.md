# Typed Alien-S Bare-Metal Benchmark Suite

Reproducible freestanding `.text` footprint and live execution latency benchmarks comparing **Typed Alien-S** (`--target x86-64-none -O2 --verify-ir` and `--target aarch64-none -O2 --verify-ir`) against matched **GCC `-O3`**, **Clang `-O3`**, and **Rust `#![no_std]` `-O3`** baselines across five canonical checked byte-slice leaves.

See [Typed Alien-S Reference](../../docs/alien-s.md) for the surface dialect, bounds-check elimination, and freestanding target contracts.

## Suite Layout

- [`leaves.aln`](leaves.aln): Five canonical checked Typed Alien-S leaves (`cmp_bytes`, `eq_bytes`, `find_byte`, `scan_dec_exp`, `crc32c_sw`) using pure checked slice reads (`load-u64`, `load-u32`, `load-u16`, `at`, `len`) with zero GC, zero libc, and zero heap allocation.
- [`c_ref.c`](c_ref.c): Exact matched C11 freestanding implementations compiled with `-O3 -fno-builtin -ffreestanding` under both GCC and Clang.
- [`rs_ref.rs`](rs_ref.rs) and [`rs_panic_stub.als`](rs_panic_stub.als): Exact matched Rust 2021 `#![no_std]` checked-slice implementations compiled with `-C opt-level=3 -C panic=abort --crate-type=lib --emit=obj`, plus a minimal abort stub for any unelided Rust bounds-check panic symbols.
- [`harness.aln`](harness.aln): Alien controller that creates fixtures, checks **5/5 bit-exact result parity**, and rotates the order of the linked arms. It reports the median of the best three samples, or the fastest sample for one or two rounds.
- [`bench_loop.als`](bench_loop.als): Typed Alien-S loops with matching bodies for every arm. Each sample enters native code once. Two `CLOCK_MONOTONIC_RAW` reads bracket direct C-ABI kernel calls and a result reduction.
- [`run_bench.aln`](run_bench.aln): Pure-Alien reproducible runner discovering optional host compilers from `PATH`, printing `[SKIP]` cleanly when any optional baseline is absent, auditing [`freestanding_footprint.aln`](../../examples/alien_os/embedded/freestanding_footprint.aln), and writing [`results.json`](results.json).

## Reproduction

```bash
# Run the full suite (writes bench/alien_s/results.json)
./build/alien-run --lib-dir lib bench/alien_s/run_bench.aln --out-json bench/alien_s/results.json

# Customize interleaved round count (default and checked-in scorecard: 9, max: 64)
./build/alien-run --lib-dir lib bench/alien_s/run_bench.aln --rounds 15 --out-json bench/alien_s/results.json
```

## Scorecard (`AMD EPYC-Genoa`, x86-64)

The checked-in scorecard was collected with the original C harness over `9` interleaved rounds pinned to one CPU (`taskset -c 0`), `5/5` bit-exact parity verified across Alien-S (`--verify-ir`), GCC 11.5 `-O3`, Clang 23.1 `-O3`, and Rust 1.99 `#![no_std]` `-O3`. Raw structured output is checked into [`results.json`](results.json).

### Compiled `.text` Footprint (All 5 Canonical Leaves)

- **Alien-S `x86-64-none -O2 --verify-ir` (`--leaf-align 16`):**
  - **Total `.text`:** **1,295 B** (`1,270 B` leaves sum, `0` undefined symbols)
  - **Per leaf:** `cmp_bytes` 301 B, `eq_bytes` 275 B, `find_byte` 285 B, `scan_dec_exp` 170 B, `crc32c_sw` 239 B
- **Alien-S `aarch64-none -O2 --verify-ir` (`--leaf-align 16`):**
  - **Total `.text`:** **1,260 B** (`1,240 B` leaves sum, `0` undefined symbols)
  - **Per leaf:** `cmp_bytes` 324 B, `eq_bytes` 304 B, `find_byte` 220 B, `scan_dec_exp` 188 B, `crc32c_sw` 204 B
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

Each round uses 1,200,000 calls each for compare and equality, 1,000,000 for search,
3,000,000 for exponent scan, and 18,000 for CRC. Reported ratios use the paired
Alien-S and rival measurements for each compiler.

- **`cmp_bytes` (256 B SWAR unsigned lexicographic compare, differing at tail byte):**
  - **Alien-S `-O2`:** **16.57 ns/call** (**1.19x** GCC `19.66 ns`, **1.03x** Clang `17.24 ns`, **1.37x** Rust `22.64 ns`)
- **`eq_bytes` (256 B 8-byte word equality scan):**
  - **Alien-S `-O2`:** **11.35 ns/call** (**1.47x** GCC `16.68 ns`, **1.40x** Clang `16.17 ns`, **1.85x** Rust `20.95 ns`)
- **`find_byte` (256 B SWAR byte scan + `ctz` hit at offset 253):**
  - **Alien-S `-O2`:** **24.08 ns/call** (**1.25x** GCC `30.09 ns`, **1.25x** Clang `30.27 ns`, **1.30x** Rust `31.30 ns`)
- **`scan_dec_exp` (8-case decimal exponent scanner batch, ~10 B/call):**
  - **Alien-S `-O2`:** **5.86 ns/call** (**1.08x** GCC `6.30 ns`, **1.19x** Clang `7.19 ns`, **1.27x** Rust `7.47 ns`)
- **`crc32c_sw` (256 B branchless software Castagnoli CRC-32C, zero lookup table):**
  - **Alien-S `-O2`:** **1,344.86 ns/call** (**2.23x** GCC `3,004.65 ns`, **1.20x** Clang `1,628.52 ns`, **1.13x** Rust `1,518.88 ns`)

### Audited Bare-Metal Fixtures and Layer-1 T0 Footprint

Recorded via [`freestanding_footprint.aln`](../../examples/alien_os/embedded/freestanding_footprint.aln) (`--audit-fixtures` and `--audit-t0`, zero `.rodata`, zero `.bss`, zero libc edges):

- **Minimal bare-metal fixture (`baseline` / `probe`):**
  - **`x86_64-none`:** baseline `4 B` `.text` (`44 B` file load), probe `27 B` `.text` (`67 B` file load, `8 B` static stack)
  - **`aarch64-none`:** baseline `8 B` `.text` (`48 B` file load), probe `32 B` `.text` (`72 B` file load, `0 B` static stack)
- **Layer-1 T0 4-root freestanding inventory (`--audit-t0`):**
  - **`x86_64-none`:** `4` verified leaves, **252 B** leaf binary (`256 B` `.text`, `296 B` file load, `4,392 B` memory load with 4 KiB stack, `no_libc_verified = true`)
  - **`aarch64-none`:** `4` verified leaves, **236 B** leaf binary (`244 B` `.text`, `284 B` file load, `4,380 B` memory load with 4 KiB stack, `no_libc_verified = true`)
