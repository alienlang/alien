# Native GIF89a, Lossless WebP (VP8L), and BMP Benchmark

Head-to-head comparison of Alien's pure zero-dependency native image codecs (`gif`, `webp_lossless`, `bmp`) against C11 (`-O3`), Go stdlib (`image/gif`), Node.js (V8), and Python 3 (stdlib).

## Workloads

1. **GIF decode (published iOS GIF)**: Decode and composite all frames of [`touch-iteration-ios.gif`](https://github.com/alienlang/alien/releases/download/docs-assets/touch-iteration-ios.gif) (621 frames at 840x630, 6.5 MiB) to straight RGBA8.
2. **GIF decode (60f 512x512)**: Decode and composite a deterministic 60-frame 512x512 delta-cropped animated GIF to straight RGBA8.
3. **GIF encode (512x512)**: Quantize a 512x512 RGBA8 image to 256 colors and LZW-encode to GIF89a; every arm's output is verified by decoding with both Go `image/gif.DecodeAll` and Alien `gif`. Note: Alien, C, Node, and Python run the same undithered RGB444 popularity lookup table, whereas Go stdlib `image/gif.Encode` uses the fixed Plan9 palette with Floyd-Steinberg dithering (use `gif-encode-opts` with `dither = t` for Floyd-Steinberg in Alien).
4. **VP8L encode (512x512)**: Encode a 512x512 RGBA8 image to lossless WebP VP8L (Subtract-Green + LZ77 + canonical Huffman); every arm's output is decoded back to verify bit-exact SHA-256 parity with `raw_512.rgba`.
5. **VP8L decode (1024x1024)**: Decode a 1024x1024 lossless WebP VP8L image to RGBA8; every arm's decoded bytes match the exact SHA-256 of `raw_1024.rgba`.
6. **BMP24+32 decode (1024x1024)**: Decode both 1024x1024 BMP24 and v4 BMP32 images to RGBA8; every arm's decoded bytes match the exact SHA-256 digest.

## Reproduction

Run from the repository root (pass a scratch directory, a single CPU core for `taskset` pinning, and round count):

```bash
PATH="$PWD/build:$PATH" ./bench/gif_webp/run.aln /tmp/gif_webp_bench 4 5
```

The runner fetches the iOS capture from the `docs-assets` release into `${TMPDIR:-/tmp}/alien-docs-assets-<uid>/`, checking its pinned SHA-256, and `ALIEN_DOCS_ASSETS_DIR` can name a directory that already holds it. When a sanitizing C compiler is available (selected through `ALIEN_ML_SAN_CC`, `ALIEN_ML_SANITIZER_CC`, `clang`, `gcc`, or `cc`), `run.aln` first builds `baseline.c` with `-fsanitize=address,undefined -fno-sanitize-recover=undefined -Wall -Wextra -Werror` and verifies all 6 workloads cleanly before timing `-O3`.

## Measured Results

The iOS capture has been re-rendered since these numbers were taken, and it now holds 621 frames rather than 595, so the `gif-dec-ios` digest and timings below describe the earlier capture until somebody reruns the suite on a pinned host. The other workloads build their fixtures from fixed seeds and they haven't moved.

Medians of 3 interleaved rounds with rotating arm order, pinned to CPU 4 (`taskset -c 4`) on a shared 192-vCPU AMD EPYC Genoa host (load average `37.55, 32.38, 32.30` at start; `25.03, 30.23, 31.59` at end). C baseline verified ASan+UBSan clean on 6/6 workloads. All decode outputs and VP8L round-trips matched SHA-256 bit-for-bit across all participating arms:

- `gif-dec-ios` (595f): `e59203c3b78ff4a24fd8aa8f9a1499ac78433e436eb260b04e47f89d61e1dea9`
- `gif-dec-60` (60f): `ee30f481dae33f0e20573d62689b1b05cc9ae076ffe98034caa38f0a658b0085`
- `vp8l-enc-512` (round-trip): `940bd717cc2bf88a0d890efcc63d38f6129240be491b4be90deb5b87679ae865`
- `vp8l-dec-1024`: `78d911db3c6301601e985fe396767dc981d475a1b3d76484adc6cbd22f4c8a8d`
- `bmp-dec-1024`: `1147ddaa8af667a710d6cf35b37c0740d676d42368cc2acdbe498f3d50098b62`

- **GIF decode (published iOS GIF, 595f):**
  - **Alien -O2 (ms):** 392.7
  - **C -O3 (ms):** 428.5
  - **Go stdlib (ms):** 746.2
  - **Node V8 (ms):** 522.7
  - **Python 3 (ms):** -
- **GIF decode (60f 512x512):**
  - **Alien -O2 (ms):** 94.4
  - **C -O3 (ms):** 65.6
  - **Go stdlib (ms):** 132.9
  - **Node V8 (ms):** 120.4
  - **Python 3 (ms):** 5209.3
- **GIF encode (512x512):**
  - **Alien -O2 (ms):** 10.3
  - **C -O3 (ms):** 5.3
  - **Go stdlib (ms):** 165.5
  - **Node V8 (ms):** 14.2
  - **Python 3 (ms):** 955.3
- **VP8L encode (512x512):**
  - **Alien -O2 (ms):** 5.3
  - **C -O3 (ms):** 1.4
  - **Go stdlib (ms):** -
  - **Node V8 (ms):** 19.4
  - **Python 3 (ms):** 414.9
- **VP8L decode (1024x1024):**
  - **Alien -O2 (ms):** 21.7
  - **C -O3 (ms):** 17.4
  - **Go stdlib (ms):** -
  - **Node V8 (ms):** 52.3
  - **Python 3 (ms):** 1668.2
- **BMP24+32 decode (1024x1024):**
  - **Alien -O2 (ms):** 6.0
  - **C -O3 (ms):** 2.4
  - **Go stdlib (ms):** 6.2
  - **Node V8 (ms):** 11.1
  - **Python 3 (ms):** 12.2
