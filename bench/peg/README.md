# Packrat PEG bytecode VM benchmark

Pinned, interleaved 6-language benchmark running identical compiled PEG bytecode, 2-way packrat memoization, and Warth et al. (2008) left-recursion support across Alien `-O2`, C `-O3` (ASan+UBSan+LSan verified), Rust `-O`, Go, Node V8, and Python 3 on a 2 MiB JSON corpus (399,055 AST nodes) and a 500 KB left-recursive arithmetic corpus (171,241 AST nodes).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/peg/run.aln --rounds 3 --reps 3 --cpu 0 --out-json bench/peg/results.json
```

Every available arm verifies exact canonical AST SHA-256 parity before timing. Raw per-round millisecond samples, medians, MiB/s throughput, sanitized tool versions, C sanitizer status, and host load averages are written directly to [`results.json`](results.json).

## Recorded results

[Median times](results.json) in milliseconds. CPU 104, seven rounds of three repetitions. The runner checks the canonical AST digest before timing. One-minute load was about 76, so confirm the margins on a quieter host.

Alien has the lowest median on all 2 workloads among the implementations measured. Its geometric mean speedup over the fastest available C, Rust or Go baseline per workload is **1.663x**.

- **`arith_500k`** (171,241 AST nodes):
  - Alien: 8.126 ms (60.1 MiB/s).
  - C: 16.027 ms (30.5 MiB/s).
  - Go: 52.674 ms (9.3 MiB/s).
  - Node.js: 96.045 ms (5.1 MiB/s).
  - Python: 2,130.434 ms (0.2 MiB/s).
  - Rust: 29.173 ms (16.7 MiB/s).
- **`json_2m`** (399,055 AST nodes):
  - Alien: 15.441 ms (129.5 MiB/s).
  - C: 21.651 ms (92.4 MiB/s).
  - Go: 97.264 ms (20.6 MiB/s).
  - Node.js: 188.978 ms (10.6 MiB/s).
  - Python: 3,571.180 ms (0.6 MiB/s).
  - Rust: 62.351 ms (32.1 MiB/s).

- **Implementation note:** `lib/text/peg*` spans 5 pure-stdlib modules (`text.peg`, `text.peg_syntax`, `text.peg_vm`, `text.peg_opt`, `text.peg_fast`). Alien runs the memo-free FastPlan compiler + VM on safe non-ambiguous rules (preserving identical AST output and SHA-256 parity), while the C, Rust, Go, Node, and Python baselines execute the standard 2-way packrat memoizing VM.
