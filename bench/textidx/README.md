# Full-text indexing and edit-distance benchmark

Run from the repository root after building the Alien compiler and tools:

```sh
PATH="$PWD/build:$PATH" ./bench/textidx/run.aln --out-json bench/textidx/results.json
```

The driver generates one binary fixture and supplies it to every arm. The first 500,000 bytes interleave seeded genomic bytes with English fragments. Next are 20,000 contiguous 20-byte queries, some crossing the genomic/English boundary and one in five absent. The final 176 bytes are two substrings with planted substitutions (48 and 128 bytes). The fixture hash, raw samples, medians, uptime and tool versions are recorded in [results.json](results.json).

- **`sais`**: SA-IS including the virtual sentinel, followed by permutation/order validation and Kasai LCP. The checksum covers both arrays.
- **`fm`**: SA-IS, BWT, 128-row occurrence checkpoints over the present byte symbols, and value-based SA sampling every 16 suffix positions. Residual ranks use the same bounded byte count: Go uses `bytes.Count`, Node uses 4-byte SWAR, Alien uses 7-byte SWAR, and Python uses `bytes.count`. Each query runs backward search for count, then backward search and LF for locate. The checksum covers every count and every sorted location.
- **`myers48` / `myers128`**: semiglobal Myers at `k=4`. Every arm runs the same bit-vector recurrence using its native integer representation: 56-bit fixnums in Alien, 64-bit unsigned words in C, Rust and Go, 30-bit integer words in Node, and Python integers with native limb carry. The checksum covers the minimum distance, all hit ends, and all hit distances.

Elapsed times include the listed kernels and output checksums, not fixture setup, compilation, or process startup. All run on the same pinned logical CPU; the driver rotates arm order and reports the median. The arms are Alien `-O2 --strict-types`, C `-O3 -march=native`, Rust `-C opt-level=3 -C target-cpu=native`, Go `GOAMD64=v3` with `GOMAXPROCS=1`, Node after one full workload warmup, and Python with NumPy packed arrays. The driver requires matching checksums and a clean C ASan+UBSan+LSan run before saving results.

Set `ALIEN_BENCH_CPU` to a quiet CPU in the allowed affinity mask, `ALIEN_BENCH_ROUNDS` to change the number of samples, and `ALIEN_CC`, `ALIEN_NODE_BIN`, or `ALIEN_PYTHON_BIN` to override executable discovery. If the C timing compiler cannot link sanitizer runtimes, choose a sanitizer-capable compiler with `ALIEN_SANITIZER_CC`.
