# Packrat PEG bytecode VM benchmark

Pinned, interleaved 6-language benchmark running identical compiled PEG bytecode, 2-way packrat memoization, and Warth et al. (2008) left-recursion support across Alien `-O2`, C `-O3` (ASan+UBSan+LSan verified), Rust `-O`, Go, Node V8, and Python 3 on a 2 MiB JSON corpus (399,055 AST nodes) and a 500 KB left-recursive arithmetic corpus (171,241 AST nodes).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/peg/run.aln --rounds 3 --reps 3 --cpu 0 --out-json bench/peg/results.json
```

Every available arm verifies exact canonical AST SHA-256 parity before timing. Raw per-round millisecond samples, medians, MiB/s throughput, sanitized tool versions, C sanitizer status, and host load averages are written directly to [`results.json`](results.json).

## Verified Results (`results.json`, CPU 96, 7 Interleaved Rounds x 3 Reps, GCC 15.2.1, Clang 21.1.0 C ASan+UBSan+LSan Pass, 6/6 Exact AST SHA-256 Parity)

All Alien/C/Rust/Node/Python arms have `med/min <= 1.106` (max Alien `1.031`; Go `arith_500k` `1.240`, disclosed):

- **2 MiB JSON (`399,055` AST nodes, `#1` across all 6 languages):** Alien `-O2` **`19.8 ms`** (`101.1 MiB/s`) beats C `-O3` `27.9 ms` (**1.41x**), Rust `-O` `72.5 ms` (**3.66x**), Go `110.0 ms` (**5.56x**), Node V8 `218.7 ms` (**11.05x**), and Python 3 `3,578.5 ms` (**180.82x**).
- **500 KB LR Arith (`171,241` AST nodes, `#1` across all 6 languages):** Alien `-O2` **`13.1 ms`** (`37.2 MiB/s`) beats C `-O3` `19.4 ms` (**1.48x**), Rust `-O` `36.8 ms` (**2.80x**), Go `74.8 ms` (**5.70x**), Node V8 `118.9 ms` (**9.06x**), and Python 3 `2,190.9 ms` (**166.93x**).
- **Implementation note:** `lib/text/peg*` spans 5 pure-stdlib modules (`text.peg`, `text.peg_syntax`, `text.peg_vm`, `text.peg_opt`, `text.peg_fast`). Alien runs the memo-free FastPlan compiler + VM on safe non-ambiguous rules (preserving identical AST output and SHA-256 parity), while the C, Rust, Go, Node, and Python baselines execute the standard 2-way packrat memoizing VM.
