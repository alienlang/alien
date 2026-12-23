# Bzip2 and XZ codec benchmark

Pinned, interleaved 2 MiB file-to-file encode and decode benchmark comparing Alien (`lib/compress/bzip2.aln`, `lib/compress/xz.aln`) against the system `bzip2` and `xz` CLI tools, Python stdlib (`bz2`/`lzma`), and Go stdlib (`compress/bzip2` decode).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/bzip2_xz/run.aln /tmp/bz2_xz_bench 0 5 --out-json bench/bzip2_xz/results.json
```

All arms run pinned to a single logical CPU in rotated order and verify exact SHA-256 round-trip parity before recording samples. Raw per-round nanosecond samples, medians, output sizes, sanitized tool versions, and load averages are written to [`results.json`](results.json).

## Verified Results (`results.json`, CPU 54, 7 Interleaved Rounds, 2 MiB Input, 4/4 `#1` Clean Sweep)

All 13 arms `med/min <= 1.126`, exact SHA-256 round-trip parity (`bzip2 1.0.8`, `xz 5.2.5`, Go 1.27.3, Python 3.12.15), `1.62x` equal-suite geomean vs system CLIs:

- **Bzip2 encode (`#1`):** Alien `-O2` **`103.59 ms`** (`19 MiB/s`, `111,926 B`) beats system `bzip2` CLI (`195.19 ms`, **1.88x**, `111,918 B`) and Python (`231.84 ms`, **2.24x**, `111,918 B`).
- **Bzip2 decode (`#1`):** Alien `-O2` **`31.25 ms`** (`64 MiB/s`) beats system `bzip2` CLI (`50.42 ms`, **1.61x**), Go stdlib (`60.07 ms`, **1.92x**), and Python (`72.16 ms`, **2.31x**).
- **XZ encode (`#1`):** Alien `-O2` **`13.50 ms`** (`148 MiB/s`, smaller output `28,516` vs `28,908 B`) beats system `xz` CLI (`26.97 ms`, **2.00x**) and Python (`45.19 ms`, **3.35x**).
- **XZ decode (`#1`):** Alien `-O2` **`14.19 ms`** (`140 MiB/s`) beats system `xz` CLI (`16.18 ms`, **1.14x**) and Python (`35.28 ms`, **2.49x**).
