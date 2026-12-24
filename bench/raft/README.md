# Raft Replicated Log Benchmark

Run from the repository root on Linux after building the compiler and tools (`make compiler tools`):

```sh
PATH="$PWD/build:$PATH" ./bench/raft/run.aln --cpu 72 --rounds 5 --reps 3 --out bench/raft/results.json
```

The runner pins every arm to the chosen CPU (`--cpu`), rotates arm order across rounds, verifies identical committed index, term, hash chain (`h1`, `h2`), and serialized log SHA-256 across all six arms (Alien, C, Rust, Go, Node, Python), and writes `results.json`. Set `ALIEN_CC` to select the C compiler.

## Workload

- **`commit100k`:** Append, replicate, CRC32-checksum, serialize, and commit 100,000 Raft log entries through a 3-node state machine.

## Verified Results (`results.json`, CPU 14, 7 Rounds x 3 Reps, GCC 15.2.1 `-O3`, Rust 1.100.0, Go 1.27.4, Node v24.19.0, Python 3.12.15, 6/6 Exact Log SHA-256 Parity)

One-minute host load moved from 26.34 to 25.28 on a 166-CPU host under symmetric THP policy. C sanitizer runtimes (`libasan`/`libclang_rt.asan`) were unavailable on this measurement host (`c_asan_ubsan_lsan: [SKIP] sanitizer runtimes unavailable` recorded in `results.json`; prior runs verified C clean under Clang 23.1.3 ASan+UBSan+LSan; all 6 timed arms ran 100%).

All 5 compiled and Python arms have kernel `med/min <= 1.012` (Alien `1.009`, Go `1.008`, C `1.012`, Rust `1.008`, Python `1.007`), and Node has `1.050`:

- **`commit100k` (`#1` overall on throughput, kernel latency, and wall time):** Alien `-O2` **`55.96 ms`** (best `55.48 ms`, `1,787,120` entries/s, `174.18 ms` wall, `36.3 MiB` RSS) beats Go `82.18 ms` (**1.469x** faster vs prior `1.412x`, `259.12 ms` wall, `41.6 MiB` RSS), GCC 15.2.1 C `-O3` `88.63 ms` (**1.584x** faster vs prior `1.538x`, `267.62 ms` wall), Rust `-O` `118.13 ms` (**2.111x** faster vs prior `1.951x`, `371.14 ms` wall), Node V8 `555.24 ms` (**9.923x** faster vs prior `9.034x`), and Python 3.12.15 `1,379.87 ms` (**24.660x** faster vs prior `23.280x`). Note: absolute kernel times on CPU 14 were higher across all 6 arms than the prior CPU-4 run (`Alien 51.23 -> 55.96 ms`, `Go 72.36 -> 82.18 ms`, `C 78.79 -> 88.63 ms`, `Rust 99.96 -> 118.13 ms`), while Alien's relative speedup widened against every rival.
- **Key pure-Alien wins:** Compact 6-field 64 B `RaftNode` and `RaftLogImpl` with bit-packed peer deltas and log flags, zero-bias RPC ADTs, unboxed `LogEntryImpl.kind-b`, inline `u56+u16` 32-entry chunk packing, STLF-free decode with GF(2) CRC-32 basis + slice-by-16 IEEE CRC-32 table, and generalized single-entry fast paths. C `-O3` still leads peak RSS (`12.2 MiB` vs Alien `36.3 MiB`).
