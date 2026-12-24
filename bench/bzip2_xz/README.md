# Bzip2 and XZ codec benchmark

Pinned, interleaved 2 MiB file-to-file encode and decode benchmark comparing Alien (`lib/compress/bzip2.aln`, `lib/compress/xz.aln`) against the system `bzip2` and `xz` CLI tools, Python stdlib (`bz2`/`lzma`), and Go stdlib (`compress/bzip2` decode).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/bzip2_xz/run.aln /tmp/bz2_xz_bench 0 5 --out-json bench/bzip2_xz/results.json
```

All arms run pinned to a single logical CPU in rotated order and verify exact SHA-256 round-trip parity before recording samples. Raw per-round nanosecond samples, medians, output sizes, sanitized tool versions, and load averages are written to [`results.json`](results.json).

## Verified Results (`results.json`, CPU 14, 7 Interleaved Rounds, 2 MiB Input, 4/4 `#1` Clean Sweep)

One-minute host load fell from 20.23 to 19.28 on a 166-CPU host under symmetric THP policy. All 13 arms have `med/min <= 1.150` (Alien: `bzip2_enc 1.016`, `bzip2_dec 1.061`, `xz_enc 1.101`, `xz_dec 1.150`; CLI `<= 1.092`; Python `<= 1.050`; Go `1.029`), exact SHA-256 round-trip parity (`bzip2 1.0.8`, `xz 5.2.5`, Go 1.27.4, Python 3.12.15), and `1.80x` (`1.796x`, up from `1.794x`) equal-suite geomean vs system CLIs on the 2 MiB corpus (`df7c986c5f3a...`):

- **Bzip2 encode (`#1`):** Alien `-O2` **`97.62 ms`** (`20 MiB/s`, `114,493 B`) beats system `bzip2` CLI (`205.93 ms`, **2.11x**, `115,219 B`) and Python (`240.46 ms`, **2.46x**, `115,219 B`).
- **Bzip2 decode (`#1`):** Alien `-O2` **`25.70 ms`** (`77 MiB/s`) beats system `bzip2` CLI (`51.23 ms`, **1.99x**, up from `1.84x`), Go stdlib (`58.77 ms`, **2.29x**), and Python (`73.31 ms`, **2.85x**).
- **XZ encode (`#1`):** Alien `-O2` **`13.19 ms`** (`151 MiB/s`, smaller output `29,548` vs `29,988 B`) beats system `xz` CLI (`27.67 ms`, **2.10x**, up from `2.02x`) and Python (`47.42 ms`, **3.60x**).
- **XZ decode (`#1`):** Alien `-O2` **`11.02 ms`** (`181 MiB/s`, vs prior `12.00 ms`) beats system `xz` CLI (`12.99 ms` vs prior `15.85 ms`, **1.18x**, down `-10.8%` from prior `1.32x` and flagged for follow-up) and Python (`34.76 ms`, **3.15x**).
