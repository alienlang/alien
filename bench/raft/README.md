# Raft Replicated Log Benchmark

Run from the repository root on Linux after building the compiler and tools (`make compiler tools`):

```sh
PATH="$PWD/build:$PATH" ./bench/raft/run.aln --cpu 72 --rounds 5 --reps 3 --out bench/raft/results.json
```

The runner pins every arm to the chosen CPU (`--cpu`), rotates arm order across rounds, verifies identical committed index, term, hash chain (`h1`, `h2`), and serialized log SHA-256 across all six arms (Alien, C, Rust, Go, Node, Python), and writes `results.json`. Set `ALIEN_CC` to select the C compiler.

## Workload

- **`commit100k`:** Append, replicate, CRC32-checksum, serialize, and commit 100,000 Raft log entries through a 3-node state machine.

## Verified Results (`results.json`, CPU 150, 7 Rounds x 3 Reps, GCC 15.2.1 `-O3`, Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan Clean, 6/6 Exact Log SHA-256 Parity)

All 6 arms have kernel `med/min <= 1.032` (Alien `1.006`):

- **`commit100k` (`#1` overall on throughput, kernel latency, and wall time):** Alien `-O2` **`61.84 ms`** (best `61.50 ms`, `1,617,041` entries/s, `189.81 ms` wall, `36 MiB` RSS) beats Go `82.80 ms` (**1.34x** faster, `259.60 ms` wall, `42 MiB` RSS), GCC 15.2.1 C `-O3` `87.79 ms` (**1.42x** faster, `265.56 ms` wall), Rust `-O` `119.99 ms` (**1.94x** faster, `375.70 ms` wall), Node V8 `532.85 ms` (**8.62x** faster), and Python 3.12.15 `1,379.26 ms` (**22.30x** faster).
- **Key pure-Alien wins:** Compact 6-field 64 B `RaftNode` and `RaftLogImpl` with bit-packed peer deltas and log flags, unboxed `LogEntryImpl.kind-b`, inline `u56+u16` 32-entry chunk packing, verified 28-slice GF(2) + slice-by-16 IEEE CRC-32 table, and generalized single-entry fast paths (`186.56 ms -> 79.98 ms -> 61.84 ms`, `104.6 -> 36 MiB` RSS). C `-O3` still leads peak RSS (`12 MiB`).
