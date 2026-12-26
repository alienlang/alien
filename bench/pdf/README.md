# PDF Writer & Reader Benchmark (`pdf`)

Compares pure-Alien PDF generation and parsing (`lib/document_mods/pdf*.aln`) against Python `fpdf2` and `pypdf` on a 200-page document across 7 repetitions (`results.json`).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/pdf/run_pdf_bench.aln --out-json bench/pdf/results.json
```

## Verified Results (`results.json`, 200 Pages, 7 Reps, CPU 24)

- **Write 200-page PDF (`#1`):** Alien **`66.0 ms`** (`4.5 MiB` RSS) vs `fpdf2` `3,527.5 ms` (`58.8 MiB` RSS, **53.5x** faster wall and **12.9x** lower RSS).
- **Read Alien-generated PDF (`#1`):** Alien **`29.3 ms`** (`4.5 MiB` RSS) vs `pypdf` `709.7 ms` (`31.7 MiB` RSS, **24.2x** faster wall and **7.0x** lower RSS).
- **Read `fpdf2`-generated PDF (`#1`):** Alien **`34.1 ms`** (`4.5 MiB` RSS) vs `pypdf` `765.9 ms` (`33.2 MiB` RSS, **22.5x** faster wall and **7.3x** lower RSS).
