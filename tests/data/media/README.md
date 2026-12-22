# Mobile media golden vectors

Offline golden set for `tests/media/golden_test.aln` and the seed corpus of the presubmit fuzz tiers (`tests/media/png_mutants_test.aln`, `tests/media/vp8l_mutants_test.aln`), as specified in [the mobile media design](../../../docs/designs/media/alien-mobile-media-design.md#95-release-matrix-g7).

- Every file is small and synthetic, and the set stays under the 1 MiB golden budget.
  - The pinned libpng 1.6.59 (zlib 1.3.1) and libwebp 1.6.0 encoders write all of them except one.
  - `vp8l_cache11_len15.webp` is assembled bit by bit by `golden_gen.c`'s own VP8L writer (`method=-1` in the manifest), and its oracle hash comes from libwebp's decode.
- `golden.manifest` records, per file, the oracle decode (libpng or libwebp) in the layout Alien's decoders return: dimensions, channels, depth, and the SHA-256 of the decoded bytes.
- The PNG files cover every color type and bit depth, plain and Adam7, every forced filter type, tRNS keys and palette alpha, edge sizes, and many small IDAT chunks. The VP8L files cover all four transforms, with and without a color cache, as recorded from libwebp's own header decode.
- Huffman tables at their size limits: `png_huff_len15_ct2_bd8.png` has 15-bit literal codes (the DEFLATE maximum), `png_huff_alphabets_ct2_bd8.png` has one dynamic block with HLIT 286 and HDIST 30 (the largest literal/length and distance alphabets), `vp8l_huff_len15.webp` has a 15-bit VP8L code, and `vp8l_cache11_len15.webp` combines an 11-bit color cache with a 15-bit code at known bit offsets (its `cache_at=` and `len15_at=` labels) for the table-limit cases of the VP8L fuzz tier. The generator checks each fact from the written stream (the `deflate=` label) or from libwebp's own Huffman tables (the `maxlen=` label, re-derived by the bench oracle job) and fails otherwise.
- `yuv_golden.manifest` and `nv21_64x48.yuv` hold the libyuv C-path data of the design's Section 9.5 for the W5 libyuv-compatible YUV mode: the SHA-256 of libyuv's RGBA output for the 65^3 grid of Y, U, V triples and for the 64x48 NV21 frame, written by [`bench/media/c/yuv_arm.c`](../../../bench/media/c/yuv_arm.c) `golden` and re-checked by the bench oracle job.
- Regenerate with [`bench/media/c/golden_gen.c`](../../../bench/media/c/golden_gen.c), never by hand.
