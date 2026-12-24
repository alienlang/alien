# Bzip2 and XZ codec benchmark

Pinned, interleaved 2 MiB file-to-file encode and decode benchmark comparing Alien (`lib/compress/bzip2.aln`, `lib/compress/xz.aln`) against the system `bzip2` and `xz` CLI tools, Python stdlib (`bz2`/`lzma`), and Go stdlib (`compress/bzip2` decode).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/bzip2_xz/run.aln /tmp/bz2_xz_bench 0 5 --out-json bench/bzip2_xz/results.json
```

All arms run pinned to a single logical CPU in rotated order and verify exact SHA-256 round-trip parity before recording samples. Raw per-round nanosecond samples, medians, output sizes, sanitized tool versions, and load averages are written to [`results.json`](results.json).

## Verified Results (`results.json`, CPU 132, 7 Interleaved Rounds, 2 MiB Input, 4/4 `#1` Clean Sweep)

One-minute host load ran from 59.97 to 61.29 on a 192-CPU AMD EPYC-Genoa host under symmetric `PR_SET_THP_DISABLE=0` policy. Note that the before/after comparison spans two different Genoa hosts (prior 166-CPU Genoa host vs this 192-CPU Genoa host) plus `PR_SET_THP_DISABLE=0`, so absolute deltas reflect both host/THP differences (for example, system `xz` CLI decode also sped up `12%`, `12.99 -> 11.38 ms`) and code changes: isolated on the same host, `9ba44dcffb` (flat `(3,0,2)` LZMA2 decoder) adds `+6-8%` on `xz_dec` while the other three workloads stay within `~1%`, with Alien sweeping `4/4 #1` across reruns (`1.79x-1.95x` CLI geomean). Every arm across all 4 workloads ran faster than the prior baseline (zero rival-slowdown inflation), all 13 arms have `med/min <= 1.135` (Alien: `bzip2_enc 1.098`, `bzip2_dec 1.065`, `xz_enc 1.101`, `xz_dec 1.045`; CLI `<= 1.082`; Python `<= 1.135`; Go `1.049`), exact SHA-256 round-trip parity (`bzip2 1.0.8`, `xz 5.2.5`, Go 1.27.4, Python 3.12.15), and `1.95x` (`1.950x`, vs prior 166-CPU `1.796x`) equal-suite geomean vs system CLIs on the 2 MiB corpus (`df7c986c5f3a...`):

- **Bzip2 encode (`#1`):** Alien `-O2` **`87.85 ms`** (`22 MiB/s`, `114,493 B`, vs prior 166-CPU `97.62 ms`) beats system `bzip2` CLI (`191.47 ms`, **2.18x**, `115,219 B`) and Python (`214.24 ms`, **2.44x**, `115,219 B`).
- **Bzip2 decode (`#1`):** Alien `-O2` **`21.43 ms`** (`93 MiB/s`, vs prior 166-CPU `25.70 ms`) beats system `bzip2` CLI (`47.23 ms`, **2.20x**, vs prior `1.99x`), Go stdlib (`54.50 ms`, **2.54x**, vs prior `2.29x`), and Python (`69.83 ms`, **3.26x**, vs prior `2.85x`).
- **XZ encode (`#1`):** Alien `-O2` **`10.50 ms`** (`190 MiB/s`, vs prior 166-CPU `13.19 ms`, smaller output `29,548` vs `29,988 B`) beats system `xz` CLI (`23.12 ms`, **2.20x**, vs prior `2.10x`) and Python (`42.60 ms`, **4.06x**, vs prior `3.60x`).
- **XZ decode (`#1`):** Alien `-O2` **`8.32 ms`** (`240 MiB/s`, vs prior 166-CPU `11.02 ms`; includes `+6-8%` same-host gain from `9ba44dcffb` flat `(3,0,2)` LZMA2 decoder plus the 192-CPU host/THP shift that also cut `xz` CLI `12%`) beats system `xz` CLI (`11.38 ms`, **1.37x**, vs prior `1.18x`) and Python (`30.88 ms`, **3.71x**, vs prior `3.15x`).
