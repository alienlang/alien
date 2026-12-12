# Bzip2 and XZ codec benchmark

Pinned, interleaved 2 MiB file-to-file encode and decode benchmark comparing Alien (`lib/bzip2.aln`, `lib/xz.aln`) against the system `bzip2` and `xz` CLI tools, Python stdlib (`bz2`/`lzma`), and Go stdlib (`compress/bzip2` decode).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/bzip2_xz/run.aln /tmp/bz2_xz_bench 0 5 --out-json bench/bzip2_xz/results.json
```

All arms run pinned to a single logical CPU in rotated order and verify exact SHA-256 round-trip parity before recording samples. Raw per-round nanosecond samples, medians, output sizes, sanitized tool versions, and load averages are written to [`results.json`](results.json).

## Transparency Notes & Open Compiler Optimization Opportunities (Active WIP)

- **`bzip2` encode output size note:** Alien's Bzip2 encoder beats the `bzip2 -9` CLI on wall time while emitting a larger stream (109,395 B vs 76,572 B, +43%) because it uses a single fixed Huffman table per block rather than `bzip2 -9`'s iterative 6-table block optimization. Both streams pass `bzip2 -t` and decode identically.
- **`bzip2` decode, `xz` encode, and `xz` decode (Active WIP vs C CLI):** Alien matches `xz -0` CLI closely on `xz` encode (with slightly smaller output: 26,404 B vs 27,512 B) and beats Python and Go stdlib, while trailing the C `bzip2`/`xz` CLIs on decode. Roughly half of Alien's sub-20 ms `xz` decode wall time is fixed binary startup, GC initialization, and whole-file I/O rather than LZMA range decoding.
