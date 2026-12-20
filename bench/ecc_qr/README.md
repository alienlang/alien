# RS and QR matrix benchmark

`run.aln` compares Alien `-O2`, C `-O3 -march=native`, Go, Node V8, and CPython. Each arm reads the same corpus. The default RS workload is exactly 10 MiB of input plus 146 zero-padding bytes, split into 47,022 `(255,223)` blocks. Decode inputs contain 16 distinct nonzero byte errors per block. Pass `44843` as the final argument for the alternate 9,999,989-byte workload. The QR workload has 200 byte-mode symbols covering versions 1 to 40 and all four EC levels. Masks are fixed (all eight appear), so all five encoders must return identical module bits. The correctness suite separately checks automatic mask selection.

Timing includes codec calls and construction of their outputs, not compilation, corpus I/O, SHA-256, or printing. Decode starts with a sampled matrix, not an image. The harness cycles the arm order across rounds, pins every timed process to one logical CPU, records `uptime`, and verifies all four SHA-256 outputs in every run against the corpus. It also runs the C arm, including its reference libraries, under ASan, UBSan, and LSan before printing timing rows. Only compare results from quiet hosts. The Python matrix adapter handles the benchmark's clean, canonical Byte symbols, not general orientation or damaged metadata.

## Setup

Use a private scratch directory and put the repo's `build/` on `PATH`. In addition to the usual Alien tools, the benchmark uses `gcc`, an ASan/UBSan/LSan-capable C compiler (defaults to `gcc`, or set `ECCQR_SAN_CC`), Go, Node, Python 3, `taskset`, `timeout`, GNU `mktemp`, `sha256sum`, and `uptime`. It resolves system Node and Python before wrappers. The Go tool builds pure [gozxing](https://github.com/makiuchi-d/gozxing) v0.1.1 with the checked-in module checksum file.

```sh
scratch=$(mktemp -d)
mkdir "$scratch/c"
python3 -m pip install --target "$scratch/python" qrcode==8.2 reedsolo==1.7.0 qrcodegen==1.8.0
npm install --ignore-scripts --prefix "$scratch/node" --save-exact qrcode@1.5.4 @zxing/library@0.21.3
export PYTHONPATH="$scratch/python" NODE_PATH="$scratch/node/node_modules"
export GOMODCACHE="$scratch/gomodcache" GOCACHE="$scratch/gocache"
export PATH="$PWD/build:$PATH"
```

Download these pinned public C sources into `$scratch/c`; they are not vendored and are not needed for library use or tests:

- **[`quiet/libfec`](https://github.com/quiet/libfec) `9750ca0a6d0a786b506e44692776b541f90daa91`:** `fec.h`, `char.h`, `rs-common.h`, `init_rs.h`, `encode_rs.h`, `decode_rs.h`, `init_rs_char.c`, `encode_rs_char.c`, `decode_rs_char.c`
- **[`nayuki/QR-Code-generator`](https://github.com/nayuki/QR-Code-generator) `v1.8.0`:** `c/qrcodegen.c`, `c/qrcodegen.h`
- **[`dlbeer/quirc`](https://github.com/dlbeer/quirc) `v1.2`:** `lib/quirc.h`, `lib/quirc_internal.h`, `lib/decode.c`, `lib/version_db.c`

```sh
# Change 0 to an allowed, quiet logical CPU on the benchmark machine.
./bench/ecc_qr/run.aln "$scratch" "$scratch/c" 0 3
```

The output contains raw nanoseconds for RS encode, RS decode, QR encode, and QR decode (in that order), plus the verified digests. The default round count is two. A small block count, such as `50` after the round count, exercises the whole harness quickly while keeping all 200 QR symbols. Each execution writes to a fresh subdirectory under the scratch parent.

Run `python3 bench/ecc_qr/oracle.py` with the same `PYTHONPATH` to regenerate the pure test suite's Reed-Solomon and QR SHA-256 pins and the mixed-mode ECI fixture. It checks each forced-mask reference matrix against a second independent encoder.

## Latest Verified Results (`results.json`, CPU 60, 3 Rounds, GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan PASS)

All 20 arms `med/min <= 1.085` (max Alien `1.085`), exact 5-language SHA-256 corpus parity across 47,022 RS blocks and 200 QR symbols, `3.66x` equal-suite geomean vs best native (`4/4 #1` clean sweep):

- **`rs_encode` (`#1` overall):** Alien **73.48 ms** (**8.37x** vs C `615.11 ms`, **176.29x** Go `12,954.42 ms`, **414.21x** Python `30,437.31 ms`, **546.91x** Node `40,188.16 ms`).
- **`rs_decode` (`#1` overall):** Alien **360.32 ms** (**4.00x** vs C `1,440.15 ms`, **12.65x** Go `4,559.68 ms`, **23.26x** Node `8,382.66 ms`, **410.49x** Python `147,907.70 ms`).
- **`qr_encode` (`#1` overall):** Alien **20.31 ms** (**2.01x** vs C `40.91 ms`, **6.71x** Node `136.32 ms`, **9.54x** Go `193.70 ms`, **83.39x** Python `1,693.59 ms`).
- **`qr_decode` (`#1` overall):** Alien **23.12 ms** (**2.66x** vs C `61.60 ms`, **3.91x** Go `90.42 ms`, **7.72x** Node `178.45 ms`, **69.53x** Python `1,607.51 ms`).
