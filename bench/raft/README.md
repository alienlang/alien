# Raft Replicated Log Benchmark

Run from the repository root on Linux after building the compiler and tools (`make compiler tools`):

```sh
PATH="$PWD/build:$PATH" ./bench/raft/run.aln --cpu 72 --rounds 5 --reps 3 --out bench/raft/results.json
```

The runner pins every arm to the chosen CPU (`--cpu`), rotates arm order across rounds, verifies identical committed index, term, hash chain (`h1`, `h2`), and serialized log SHA-256 across all six arms (Alien, C, Rust, Go, Node, Python), and writes `results.json`. Set `ALIEN_CC` to select the C compiler.

## Workload

- **`commit100k`:** Append, replicate, CRC32-checksum, serialize, and commit 100,000 Raft log entries through a 3-node state machine.

## Current Results and Open Compiler Optimization Opportunities

Latest CPU-72 GCC 15.2.1 kernel medians (`results.json`, C ASan+UBSan+LSan pass):

- **`commit100k`:** Alien **186.56 ms** (536,009 entries/s, beating Node 525.20 ms and Python 1922.39 ms; vs Go 82.52 ms, C 87.78 ms, Rust 103.95 ms)

Open compiler optimization opportunities on `commit100k`:

- **In-place unique byte-buffer mutation and zero-copy framing:** Switching `raft_log` CRC32 to hardware PCLMULQDQ `crc32-ieee-str` reduced `commit100k` from 221.6 ms to 186.6 ms. Remaining time is dominated by wire-record copying (`bytes-patch-copy`) and per-entry persistent vector/struct allocation across 100,000 log entries; mutable unique `!bytes` slices and arena-backed log slabs would close the gap to Go, C, and Rust.
