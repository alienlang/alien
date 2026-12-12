# Packrat PEG bytecode VM benchmark

Pinned, interleaved 6-language benchmark running identical compiled PEG bytecode, 2-way packrat memoization, and Warth et al. (2008) left-recursion support across Alien `-O2`, C `-O3` (ASan+UBSan+LSan verified), Rust `-O`, Go, Node V8, and Python 3 on a 2 MiB JSON corpus (399,055 AST nodes) and a 500 KB left-recursive arithmetic corpus (171,241 AST nodes).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/peg/run.aln --rounds 3 --reps 3 --cpu 0 --out-json bench/peg/results.json
```

Every available arm verifies exact canonical AST SHA-256 parity before timing. Raw per-round millisecond samples, medians, MiB/s throughput, sanitized tool versions, C sanitizer status, and host load averages are written directly to [`results.json`](results.json).

## Open Compiler Optimization Opportunities (Active WIP)

- **JSON and LR Arith (Active WIP vs C and Rust):** Alien beats Go, Node V8, and Python 3 on both workloads, while trailing C `-O3` and Rust `-O`.
- **Hot VM dispatch and AST allocation:** C and Rust allocate flat mutable AST arenas without GC write barriers and compile the bytecode switch to dense jump tables with unboxed stack slots; lowering indirect dispatch overhead and persistent `PegNode` allocation cost are active compiler optimization opportunities.
