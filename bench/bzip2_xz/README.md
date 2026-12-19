# Bzip2 and XZ codec benchmark

Pinned, interleaved 2 MiB file-to-file encode and decode benchmark comparing Alien (`lib/bzip2.aln`, `lib/xz.aln`) against the system `bzip2` and `xz` CLI tools, Python stdlib (`bz2`/`lzma`), and Go stdlib (`compress/bzip2` decode).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/bzip2_xz/run.aln /tmp/bz2_xz_bench 0 5 --out-json bench/bzip2_xz/results.json
```

All arms run pinned to a single logical CPU in rotated order and verify exact SHA-256 round-trip parity before recording samples. Raw per-round nanosecond samples, medians, output sizes, sanitized tool versions, and load averages are written to [`results.json`](results.json).

## Verified Results (`results.json`, CPU 66, 7 Interleaved Rounds, 2 MiB Input, 3/4 `#1` + 1 Active WIP)

All 13 arms `med/min <= 1.092`, exact SHA-256 round-trip parity (`bzip2 1.0.8`, `xz 5.2.5`, Go 1.27.3, Python 3.12.15), `1.39x` equal-suite geomean vs system CLIs:

- **Bzip2 encode (`#1`):** Alien `-O2` **`103.99 ms`** (`19 MiB/s`) beats system `bzip2` CLI (`197.53 ms`, **1.90x**, smaller output `111,758` vs `111,776 B`) and Python (`232.06 ms`, **2.23x**).
- **XZ encode (`#1`):** Alien `-O2` **`13.18 ms`** (`151 MiB/s`) beats system `xz` CLI (`26.18 ms`, **1.99x**, smaller output `28,552` vs `28,928 B`) and Python (`46.29 ms`, **3.51x**).
- **XZ decode (`#1`):** Alien `-O2` **`13.34 ms`** (`149 MiB/s`) beats system `xz` CLI (`15.07 ms`, **1.13x**) and Python (`36.71 ms`, **2.75x**).
- **Bzip2 decode (`Active WIP`):** Alien `-O2` **`58.84 ms`** (`33 MiB/s`) beats Go stdlib (`59.93 ms`, **1.02x**) and Python (`71.31 ms`, **1.21x**) while trailing system `bzip2` CLI (`50.80 ms`, `0.86x`, `+15.8%`; Active WIP).
