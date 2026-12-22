# Alien Mobile Media W10 Addendum: Pure-Alien JPEG Encoder, R4 SIMD Decode, Wasm32 Promotion, Lean Proofs P12..P14, and `libjpeg-turbo` Oracle

- **Status:** approved (v7), unanimous 3/3 adversarial design review (Claude Opus 5.5, Gemini 4 Neon, GPT-6.2 Sol; 0C/0H/0M).
- **Parent design:** [`docs/designs/media/alien-mobile-media-design.md`](alien-mobile-media-design.md) (Sections 1.2, 4, 5 H1, 6.3 R4, 7.1 to 7.4, 8, 9.1 to 9.5, 10.2 W10, 10.3). Parent Non-goals and Section 10.2 are amended in this revision to extend Mobile Media scope to Wave 10 JPEG encoding, R4 SIMD decode acceleration, formal proofs, Wasm32 promotion, and a pinned `libjpeg-turbo 3.1.0` oracle and benchmark.
- **Existing foundation:** Pure zero-dependency ISO/IEC 10918-1 JPEG decoder across [`lib/jpeg.aln`](../../../lib/jpeg.aln) (`832` LOC), [`lib/jpeg_scan.aln`](../../../lib/jpeg_scan.aln) (`1,349` LOC), [`lib/jpeg_color.aln`](../../../lib/jpeg_color.aln) (`562` LOC), [`lib/jpeg_idct.aln`](../../../lib/jpeg_idct.aln) (`200` LOC), and [`lib/jpeg_huff.aln`](../../../lib/jpeg_huff.aln) (`94` LOC). It is already wired into [`lib/media_decode.aln`](../../../lib/media_decode.aln) for H1 raster-limits-only dispatch, already implements a 10-bit standard plus 10-bit fused Huffman LUT (`lib/jpeg_huff.aln`), and already dispatches DC-only (`idct-dc-only-i32`) and sparse 4x4 (`idct-st-pass1-4`) IDCT paths (`lib/jpeg_scan.aln`).
- **Scope:**
  - Opt-in pure-Alien Baseline DCT (`SOF0`) JPEG encoder (`lib/jpeg_enc_geom.aln`, `lib/jpeg_fdct.aln`, `lib/jpeg_enc.aln`), strictly isolated from decode-only dependency graphs.
  - Net-new JPEG decode acceleration in `lib/jpeg_color.aln` using existing R4 builtins (`u8-vec-macc-u8`, `u8-vec-interleave`), preserving 0-diff parity against pinned `libjpeg-turbo 3.1.0` (`JDCT_ISLOW`).
  - Wasm32 promotion of all JPEG decode and encode modules (`jpeg_huff`, `jpeg_idct`, `jpeg_color`, `jpeg_scan`, `jpeg`, `jpeg_enc_geom`, `jpeg_fdct`, `jpeg_enc`) into `tests/media/wasm_parity_test.aln` across all 4 cells (`wasm32-wasi`/`wasm32-web` x `simd`/`nosimd`) on pinned Node and Bun.
  - Machine-checked Lean 4 proofs P12..P14 in [`bench/verify/media/MediaProofs.lean`](../../../bench/verify/media/MediaProofs.lean) and [`bench/verify/media/MediaContract.txt`](../../../bench/verify/media/MediaContract.txt), wired into [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) and [`bench/verify/media/check-media-extraction.aln`](../../../bench/verify/media/check-media-extraction.aln) (`0 sorry`, `0 sorryAx`).
  - Pinned `libjpeg-turbo 3.1.0` differential decode and encode oracle (plain SIMD + portable C + ASan/UBSan scalar C), deterministic 2,000-mutant fuzz suite (`tests/media/jpeg_mutants_test.aln`) with explicit divergence manifest (`bench/media/w10_jpeg_divergences.manifest`), and 4 scored JPEG rows migrating `bench/media/gen_charts.aln` from 19 to 23 rows (`alien-media-bench/3`).
  - Zero `src/` compiler or runtime edits.

---

## 1. Modular File Architecture, Zero-Bloat Opt-In Boundary & Size Caps

Every new and modified module obeys Wave R0 caps (`<= 2,000` LOC per file, `<= 150` LOC per `def`/`def-`) and compiles cleanly with `--caps none --strict-types` on x86-64, AArch64, `wasm32-wasi`, and `wasm32-web`.

- **Strict opt-in encoder boundary (explicit decode root closure & measured size budget):**
  - The transitive import closure of the decode-only roots (`lib/jpeg.aln`, `lib/jpeg_huff.aln`, `lib/jpeg_idct.aln`, `lib/jpeg_color.aln`, `lib/jpeg_scan.aln`, `lib/image.aln`, `lib/media_geom.aln`, `lib/media_decode.aln`) must NEVER include `lib/jpeg_enc_geom.aln`, `lib/jpeg_fdct.aln`, or `lib/jpeg_enc.aln`.
  - Encoder-only Lean predicates live in **`lib/jpeg_enc_geom.aln`**, NOT in `lib/media_geom.aln` (which is imported by `lib/image.aln` and therefore by decode-only apps).
  - **Measured isolation & size gate (Wave 10 test):**
    - Isolation audit runs on **unstripped** `wasm32-wasi` builds (`-O2 --target wasm32-wasi --lib-dir lib --out-obj ...` without `--wasm-strip`, preserving the Wasm `name` section) of two probes: (a) a minimal `jpeg`-only decode probe and (b) an H1 `media_decode`-only probe, asserting zero `jpeg_enc*` or `jpeg_fdct*` function symbols and zero Annex K encoder tables in either binary.
    - Stripped size measurement runs on matched `--wasm-strip --wasm-compact` builds compressed with `gzip -9n` at Wave 10 start (before W10 edits) vs after W10 edits for: (a) `jpeg`-only decode probe, (b) H1 `media_decode`-only probe, and (c) `jpeg_enc`-only encode probe.
    - Budget: net decode-only delta from R4 SIMD color acceleration `<= +16 KiB` raw (`<= +6 KiB` `gzip -9n`) on both `jpeg`-only and H1 decode probes.
- **New modules:**
  - **`lib/jpeg_enc_geom.aln` (~140 LOC):** Pure scalar (`i64`/`bool` only) encoder admission, exact IJG quantization scaling, and 16-arg canonical Huffman wire/Kraft postcondition checker extracted to Lean 4 (P14).
  - **`lib/jpeg_fdct.aln` (~260 LOC):** Exact IJG `jpeg_fdct_islow` 8x8 forward integer DCT (Pass 1 rows, Pass 2 columns, `CONST_BITS = 13`, `PASS1_BITS = 2`), exact IJG `rgb_ycc_convert` fixed-point conversion (`SCALEBITS = 16`, `Y` offset `32768`, `Cb`/`Cr` offset `(128 << 16) + 32767`), exact IJG `h2v2_downsample` with alternating `+1`/`+2` rounding bias, and edge-pixel replication for partial blocks.
  - **`lib/jpeg_enc.aln` (~780 LOC):** Opt-in Baseline DCT (`SOF0`) JPEG encoder (Gray8 and RGB8, chunked and contiguous `img/Image`, 1-pass Annex K or 2-pass frequency-counted Huffman with ITU-T T.81 Annex K.2 length-limiting, `DRI`/`RST0..RST7` support, and hard `max-output-bytes` cap).
- **Modified decode modules:**
  - **`lib/jpeg_color.aln`:** Add exact 4-lane `u8-vec-macc-u8` + `u8-vec-interleave` R4 SIMD row conversion for 4:4:4 and pre-upsampled 4:2:0 (`h2v2`) YCbCr-to-RGB strips (`w >= 32`, keeping `cw <= 2` box upsampling fallback), keeping exact scalar `YccTabs` for 4:2:2 (`h2v1`), CMYK/YCCK, narrow widths `w < 32`, and general 1..4 sampling ratios.
  - **`lib/jpeg.aln` & `lib/jpeg_scan.aln`:** Wire `media_geom/jpeg-mcu-bounds-ok` (P12) into `check-frame-geom` (`lib/jpeg.aln:221-248`), `media_geom/jpeg-scan-spec-ok` (P13) into `handle-sos` and `parse-sos-comps` (`lib/jpeg.aln:315-317, 554-581`), and `media_geom/jpeg-ac-step-ok` (P13) into all 4 AC write sites: `base-ac-sym`, `base-ac-reg`, `pac-first-sym`, and `pac-first-dir` (`lib/jpeg_scan.aln:246, 282-290, 973, 998`), fixing the `k = 48, se = 63` ZRL boundary in both baseline and progressive paths.
  - **`lib/media_geom.aln`:** Add pure scalar decode geometry predicates `jpeg-mcu-bounds-ok`, `jpeg-scan-spec-ok`, and `jpeg-ac-step-ok` extracted to Lean 4 (P12 and P13).

---

## 2. Public Encoder API, Storage Contract & Wire Semantics (`lib/jpeg_enc.aln`)

### 2.1 Public Types, Constructors, Updaters & Entry Points
- `(struct JpegEncOpts (quality i64) (subsampling sym) (optimize-huffman bool) (restart-interval i64) (max-output-bytes i64))`
  - **Exported API (strictly typed, matching `JpegOpts` conventions):**
    - Predicate: `(jpegencopts-p (x any)) -> bool`
    - Default constructor: `(jpeg-enc-default-opts) -> JpegEncOpts` (`quality=75`, `subsampling='auto`, `optimize-huffman=t`, `restart-interval=0`, `max-output-bytes=67108864`)
    - Explicit constructor: `(jpeg-enc-opts (quality i64) (subsampling sym) (optimize-huffman bool) (restart-interval i64) (max-output-bytes i64)) -> JpegEncOpts`
    - Accessors: `jpegencopts-quality`, `jpegencopts-subsampling`, `jpegencopts-optimize-huffman`, `jpegencopts-restart-interval`, `jpegencopts-max-output-bytes`
    - Updaters: `jpegencopts-with-quality`, `jpegencopts-with-subsampling`, `jpegencopts-with-optimize-huffman`, `jpegencopts-with-restart-interval`, `jpegencopts-with-max-output-bytes`
  - **Validation rules and exact diagnostics:**
    - `quality` outside `1..100`: `(res/Err "jpeg: quality out of range (1..100)")`.
    - `subsampling` not in `{'auto, 'y420, 'y444, 'gray}`: `(res/Err "jpeg: unknown subsampling mode")`.
    - `subsampling` incompatible with image channels (e.g., `'y420`/`'y444` on 1-ch Gray8 or `'gray` on 3-ch RGB8; `'auto` resolves to `'gray` for 1-ch and `'y420` for 3-ch): `(res/Err "jpeg: subsampling incompatible with image channels")`.
    - `restart-interval` outside `0..65535`: `(res/Err "jpeg: restart interval out of range (0..65535)")`.
    - `max-output-bytes` outside `[1024, 67108864]`: `(res/Err "jpeg: max-output-bytes out of range (1024..67108864)")`.
- **Encode entry points:**
  - `(jpeg-encode (im img/Image) (quality i64)) -> (res/Result str str)` (`'auto`, `optimize-huffman=t`, `restart-interval=0`, `max-output-bytes=67108864`).
  - `(jpeg-encode-fast (im img/Image) (quality i64)) -> (res/Result str str)` (`'auto`, `optimize-huffman=nil`, `restart-interval=0`, `max-output-bytes=67108864`).
  - `(jpeg-encode-opts (im img/Image) (opts JpegEncOpts)) -> (res/Result str str)`.
- **Strict-typed client & chunked parity tests (Wave 10):** A `--strict-types` test constructs non-default `JpegEncOpts` via both `jpeg-enc-opts` and `jpegencopts-with-*`, and tests chunked vs flat `img/Image` bit-exact output equality with a chunk boundary strictly inside an MCU strip (e.g., `chunk-rows = 5` on a `32x24` `'y420` image whose MCU height is `16`).

### 2.2 Input Validation, Chunked `img/Image` Support & Target Memory Envelopes
- **Depth, colorspace, and channels (fail closed with exact diagnostics):**
  - `depth != 8`: `(res/Err "jpeg: only 8-bit samples supported")`.
  - 4-channel `'rgba`: `(res/Err "jpeg: alpha channel unsupported in JPEG; convert to RGB8 first")`.
  - `'cmyk` or any other colorspace/channel pair outside `(1, 'gray)` and `(3, 'rgb)`: `(res/Err "jpeg: unsupported colorspace or channel count")`.
- **Dimensions:** Reject `w <= 0`, `h <= 0`, `w > 65535`, `h > 65535`, or `w * h > 268435456` (256 MP).
- **Contiguous and chunked `img/Image` support (zero flattening):**
  - Validate backing invariants matching `lib/image.aln:141-167`: if contiguous, require `len(image-bytes) == w * h * ch`; if chunked (`image-chunked-p`), require `chunk-rows > 0`, valid chunk count, and exact per-chunk byte lengths.
  - Read input strictly **one MCU row strip at a time** (8 rows for `'gray`/`'y444`, 16 rows for `'y420`) directly from `image-bytes` or the spanning chunk(s) without flattening.
- **Working-memory & output-cap discipline:**
  - Output emission writes into a bounded byte buffer whose growth checks `next_len <= max-output-bytes <= 67,108,864` at every flush/growth step, returning `(res/Err "jpeg: encoded output exceeds max-output-bytes")` before any `str` 64 MiB runtime trap (`src/xa_air_rt_core.aln:38`) can fire.
  - **2-pass streaming memory bound:** For `optimize-huffman = t`, Pass 1 runs RGB-to-YCbCr + FDCT + quantization strip-by-strip (1 MCU row resident at a time, `O(w)` bytes) to accumulate exact DC/AC frequency histograms (`4 x 257` `i64` counters = `8.2 KiB`), and Pass 2 re-runs strip-by-strip to emit the entropy stream with identical DC predictors and restart resets (zero full-frame coefficient array allocation!).
  - **Combined Wasm32 memory envelope (explicit target policy):**
    - On `wasm32` (`--wasm-max-pages 4096` = 256 MiB standard envelope), resident input + strip scratch + output buffer growth + final `str` copy (`<= 2 * max-output-bytes` peak during finalization) fits cleanly within 256 MiB for images up to `wasm32-default-limits` (`8 MP`, `max-output-bytes <= 32 MiB`).
    - On tight 512-page (32 MiB) Wasm32 sandboxes, callers MUST explicitly select a tight `JpegEncOpts` profile (NOT default `jpeg-enc-default-opts` which allows `64 MiB`) with `max-output-bytes <= 4,194,304` (4 MiB, leaving `>= 24 MiB` for resident input, runtime, GC, and finalization copy) and input pixels `<= 2,097,152` (2 MP = 6 MiB RGB8). Wave 10 tests enforce BOTH an in-envelope 512-page encoder success (`640x480` RGB8) AND a 512-page typed encoder refusal (`max-output-bytes` exceeded with zero Wasm trap).
    - No optional coefficient cache is used on Wasm32; on native targets, any optional coefficient cache for `optimize-huffman = t` is strictly opt-in behind a combined admission check `(input_bytes + cache_bytes + 2 * max_output_bytes) <= 256 MiB` and `cache_bytes <= 16 MiB`, with identical emitted bytes verified against the streaming 2-pass encoder.

### 2.3 Exact IJG Math, Edge Padding, Dummy Blocks, Huffman & Marker Framing
- **Exact IJG `rgb_ycc_convert` (`SCALEBITS = 16`, 61-bit fixnums):**
  - `Y  = (19595 * R + 38470 * G +  7471 * B + 32768) >> 16`
  - `Cb = (-11059 * R - 21709 * G + 32768 * B + 8421375) >> 16` (`8421375 = (128 << 16) + 32767 = CBCR_OFFSET + ONE_HALF - 1`, guaranteeing `0 <= Cb <= 255` even at `(0, 0, 255)`)
  - `Cr = (32768 * R - 27439 * G -  5329 * B + 8421375) >> 16` (guaranteeing `0 <= Cr <= 255` even at `(255, 0, 0)`)
  - **Wave 10 verification gate:** Exhaustive `256^3` `(R, G, B)` unit test verifying `[0..255]` range and 0-diff parity against `libjpeg-turbo 3.1.0` `jccolor.c`.
- **Edge-pixel replication, `h2v2` downsampling, and partial-MCU dummy blocks:**
  - Every partial edge block extends its rightmost valid column (`x = w - 1`) to the 8-pixel (`'gray`/`'y444`) or 16-pixel (`'y420`) MCU width and its bottommost valid row (`y = h - 1`) to the MCU height BEFORE downsampling and FDCT.
  - `'y420` chroma downsampling (`h2v2_downsample`, matching `libjpeg-turbo 3.1.0` `jcsample.c:286-290`): for each 2x2 chroma cell at column `cx`, alternate rounding bias `bias = 1 + (cx & 1)` and compute `(s00 + s01 + s10 + s11 + bias) >> 2`.
  - **Dummy blocks in partial `'y420` MCUs** (e.g., `w mod 16 in 1..8` or `h mod 16 in 1..8`): matching `libjpeg-turbo 3.1.0` `jccoefct.c:182-195`, any entirely out-of-image luma block inside an interleaved 2x2 MCU is encoded with `DC = prev_luma_DC` (difference `0`) and all `63` AC coefficients `0` (single EOB symbol), applied identically in both histogram and emission passes.
- **Exact IJG `jpeg_fdct_islow` (`lib/jpeg_fdct.aln`):**
  - Level-shift samples by `-128` (`[-128..127]`).
  - **Pass 1 on rows, Pass 2 on columns** (exact IJG `jfdctint.c` order, `CONST_BITS = 13`, `PASS1_BITS = 2`, exact signed `DESCALE(x, n) = (x + (1 << (n - 1))) >> n` using arithmetic right shift on 61-bit signed fixnums; all intermediate products stay strictly within `[-2^29, 2^29]`).
  - Quantization: exact symmetric round-to-nearest integer division by `d = 8 * qval[k]` (`if v >= 0 then (v + (d >> 1)) / d else -((-v + (d >> 1)) / d)`), where `qval[k]` follows exact IJG quality scaling (`scale = (if q < 50 then floor(5000 / q) else 200 - 2 * q)`; at `q = 50`, `scale = 100` so `qval[k] = base[k]`; `qval[k] = clamp(floor((base[k] * scale + 50) / 100), 1, 255)`).
  - Quantized range invariant: for level-shifted `[-128..127]` inputs and `qval >= 1`, quantized DC lies strictly in `[-1024..1016]`, so `|DC_i - DC_{i-1}| <= 2040 <= 2047` (legal Baseline category `0..11`), and quantized AC lies strictly in `[-1023..1023]` (legal Baseline category `1..10`). Never silently clamp a DC difference; if an internal check ever observes `|dc_diff| > 2047` or `|ac| > 1023`, return `(res/Err "jpeg: internal coefficient range invariant violated")`.
  - Negative amplitude encoding follows ITU-T T.81 Table F.1 (`val < 0 -> (val + (1 << cat) - 1)` in `cat` bits; `val > 0 -> val` in `cat` bits), with EOB (`0x00`) and ZRL (`0xF0`) run-length coding.
- **2-Pass Canonical Huffman with ITU-T T.81 Annex K.2 Length-Limiting:**
  - JPEG requires reserving the all-1s codeword via pseudo-symbol `256` (ITU-T T.81 Annex K.2, preventing spurious `0xFF` marker prefixes), whereas `deflate.aln` (`hz-clamp-bl`) and `webp_encode_huff.aln` permit full Kraft `= 2^L` trees containing all-1s codes.
  - Algorithm:
    1. Populate frequencies `freq[0..255]` from Pass 1, plus virtual pseudo-symbol `freq[256] = 1`.
    2. Build the Huffman tree and record leaf depths into a `64`-entry `BITS[0..63]` array (handles worst-case Fibonacci frequencies up to 256 MP without overflowing a 32-entry table).
    3. Run ITU-T T.81 Figure K.3 `Adjust_BITS` to pull all depths `> 16` down to `<= 16` while preserving the full-tree invariant.
    4. **After** `Adjust_BITS` completes, decrement the deepest non-zero `BITS[L]` by `1` to discard pseudo-symbol `256`. (For a 1-symbol alphabet, the real symbol gets length `1`, code `0`, and pseudo-symbol `256` takes `1`, leaving `BITS[1] = 1`, `sum = 1`, Kraft `= 2^15 < 2^16`.)
    5. Run the extracted Lean-verified fail-closed postcondition checker `jpeg_enc_geom/jpeg-enc-huff-kraft-ok` on `BITS[1..16]` AND validate `HUFFVAL` length (`== sum(BITS)`), symbol uniqueness, and exact legal symbol sets: DC symbols strictly in `0..11`; AC symbols strictly EOB (`0x00`), ZRL (`0xF0`), or `(run << 4) | size` with `run in 0..15` and `size in 1..10` (explicitly rejecting illegal symbols such as `0x10` or `0x0B`). Derive the emitted `(code, length)` encoding table directly from the exact serialized `BITS` and `HUFFVAL`, run the exact same validator on BOTH 1-pass Annex K tables and 2-pass optimized tables, and add negative unit tests for illegal AC symbols and mismatched code tables. Abort with `res/Err` if any check fails.
- **Marker Framing, Byte-Stuffing & Restart Intervals:**
  - Segment order: `SOI (FF D8)` -> `APP0 JFIF 1.01 (FF E0)` -> `DQT (FF DB, zigzag order, Pq=0)` -> `SOF0 (FF C0)` -> optional `DRI (FF DD, when restart-interval > 0)` -> `DHT (FF C4)` -> `SOS (FF DA)` -> entropy-coded MCU intervals -> `EOI (FF D9)`.
  - Every `0xFF` byte emitted inside an entropy-coded MCU interval is immediately followed by `0x00`.
  - Restart markers (`FF D0`..`FF D7`, cycling mod 8) are emitted strictly between MCU intervals (counting MCUs, never blocks), NEVER stuffed with `0x00`, and NEVER emitted after the final MCU of the scan. At each restart boundary (and before `EOI`), flush partial bits by padding with `1`-bits; if that padded final entropy byte equals `0xFF`, emit `0x00` before `FF Dm` / `FF D9` (producing `FF 00 FF D0`), and reset DC predictors for all components to `0`.

---

## 3. Decode Acceleration & Exact R4 SIMD Recipe (0-Diff Bit-Exact Contract)

Because `lib/jpeg_huff.aln` already implements 10-bit standard + fused Huffman LUTs and `lib/jpeg_scan.aln` already dispatches `idct-dc-only-i32` and `idct-st-pass1-4`, Wave 10 decode optimization focuses strictly on genuine net-new wins:

- **Exact 4-Lane `u8-vec-macc-u8` YCbCr-to-RGB Conversion (`lib/jpeg_color.aln`):**
  - `u8-vec-macc-u8` (`src/xa_air_rt_w1_fd.aln:1387-1474`) accepts `u8-vec` lanes with integer weights `|c_k| <= 65535`, `|bias| <= 2^29`, and `shift <= 31`, clamping output to `[0..255]`.
  - Split IJG's `Q16` weights (`Y*65536`, `Cr*91881`, `Cb*116130`, `Cb*-22554`, `Cr*-46802`) into 4 legal lanes (`|c_k| <= 65535`):
    - `R = macc4(Y, 32768, Y, 32768, Cr, 45940, Cr, 45941, bias = 32768 - 91881 * 128, shift = 16)`
    - `G = macc4(Y, 32768, Y, 32768, Cb, -22554, Cr, -46802, bias = 32768 + (22554 + 46802) * 128, shift = 16)`
    - `B = macc4(Y, 32768, Y, 32768, Cb, 58065, Cb, 58065, bias = 32768 - 116130 * 128, shift = 16)`
  - **Single-buffer planar layout for `u8-vec-interleave`:** Allocate ONE reusable `3 * w` `!u8-vec` planar RGB scratch buffer per strip worker (`R` at offset `0`, `G` at offset `w`, `B` at offset `2 * w`), write the 3 `u8-vec-macc-u8` passes into those 3 strided planes, and call `u8-vec-interleave` once to emit packed RGB8 directly into the strip output `!u8-vec`.
  - **Supported sampling modes & platform gating:**
    - Applies to 4:4:4 and 4:2:0 (`h2v2`, where chroma rows are pre-upsampled with exact `+8`/`+7` fancy bias, strip halos, and `cw <= 2` box fallback into reusable `O(w)` `row_cb`/`row_cr` `!u8-vec` buffers before `u8-vec-macc-u8`).
    - 4:2:2 (`h2v1`, which uses `+1`/`+2` rounding bias), CMYK/YCCK, narrow widths `w < 32`, and general 1..4 sampling stay on the existing exact scalar `YccTabs` path.
    - Because `--caps none` pure library code has no runtime CPUID query without `src/` edits, `u8-vec-macc-u8` selects AVX2 (x86-64 `wide` path), NEON (AArch64), SIMD128 (Wasm32 default, or scalar under `--wasm-no-simd`), or scalar (SSE-only x86-64) inside the builtin itself (after row unpacking), and on x86-64 `u8-vec-interleave` `ch == 3` (`src/xa_be_x64_media_leaf.aln:252-260`) uses scalar RGB24 packing. Therefore, Wave 10 measures the complete end-to-end `jpeg_color` R4 row-strip path (unpack + upsample + `u8-vec-macc-u8` + interleave) against the existing scalar `YccTabs` path across x86-64 AVX2, x86-64 SSE-only (forced via the supported runtime mask `ALIEN_NO_HW_MEDIA=2` in `src/xa_be_x64_leaf.aln:2271-2322`, verified by dispatch trace), AArch64 NEON, and Wasm32 (`node`/`bun`). Concrete numeric gate: enable the R4 path by default ONLY if it achieves `>= 5%` end-to-end decode speedup on AVX2 and NEON with `<= 5%` regression on `ALIEN_NO_HW_MEDIA=2` (SSE-only) and Wasm32 (otherwise keep `YccTabs` as default and record the measured ceiling honestly).
  - **Unchanged plane accounting:** `lib/jpeg_scan.aln` retains its compact 4-pixels-per-`i32` plane storage (plane memory accounting is unchanged; per-worker row scratch for `row_y`/`row_cb`/`row_cr`/`rgb3` is strictly bounded `O(w)` bytes).
  - **Wave 10 verification gate:** Exhaustive `256^3` `(Y, Cb, Cr)` parity test verifying 0-diff equivalence against `YccTabs` / `libjpeg-turbo` `ycc_rgb_convert`, plus vector-tail (`w mod 32 != 0`), multi-strip seam, and AVX2/NEON/SSE-only/Wasm32 dispatch evidence tests.
- **Baseline & Progressive ZRL `k = 48` Boundary Fix (`lib/jpeg_scan.aln:246, 282-290, 973, 998`):**
  - Fix BOTH baseline (`base-ac-sym` at `lib/jpeg_scan.aln:246`: `(fx>= (fx+ k 16) 64)` -> `(fx> (fx+ k 16) 64)`) and progressive (`pac-first-sym` at `lib/jpeg_scan.aln:973`: `(fx> (fx+ k 16) se)` -> `(fx> (fx+ k 16) (fx+ se 1))`, plus `pac-first-dir` at `998`) so a legal ZRL (`0xF0`) at `k = 48, se = 63` (covering the final 16 positions `48..63`) is accepted in both baseline and progressive scans, while `k = 49, se = 63` (overshoot past `se`) is rejected. Add explicit baseline and progressive regression vectors and a `"run overshoot past Se"` divergence policy entry (settle in W10).

---

## 4. Lean 4 Formal Verification Plan (P12..P14)

All new proofs extract pure scalar (`i64`/`bool`) functions via `alien-lean` into [`bench/verify/media/MediaContract.txt`](../../../bench/verify/media/MediaContract.txt) and [`bench/verify/media/MediaProofs.lean`](../../../bench/verify/media/MediaProofs.lean), and explicitly update:
- [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (add `lib/jpeg_enc_geom.aln` to the source list at line `3889` alongside `lib/png_geom.aln,lib/media_geom.aln`, register all new extraction roots, and add P12..P14 to the required theorem list),
- [`bench/verify/media/check-media-extraction.aln`](../../../bench/verify/media/check-media-extraction.aln) (verify production callers in `lib/jpeg.aln`, `lib/jpeg_scan.aln`, and `lib/jpeg_enc.aln` actually call the extracted predicates),
- `make verify-media` and `make check-test-hygiene` (`0 sorry`, `0 sorryAx`).

### P12: JPEG Decode Frame Geometry & Exact Allocated-Word Cap (`lib/media_geom.aln`, called by `lib/jpeg.aln:check-frame-geom` at lines `221-248`)
- **Exact scalar signature:**
  `(jpeg-mcu-bounds-ok (w i64) (h i64) (ncomp i64) (h1 i64) (v1 i64) (h2 i64) (v2 i64) (h3 i64) (v3 i64) (h4 i64) (v4 i64) (prog bool) (max-bytes i64)) -> bool`
- **No frame-level 10-block restriction:** Per ITU-T T.81 Section B.2.3, `sum(hi * vi) <= 10` applies only to interleaved scans (`ns > 1`) and is proved in scan-level P13, NOT in frame-level P12 (preserving valid non-interleaved JPEGs such as 3-component `2x2` separate scans or Gray `4x4`).
- **Exact live allocation & admission formula (matching `check-frame-geom` and `alloc-comp-buf` at `lib/jpeg.aln:221-248, 415`):**
  - Checks `1 <= w <= 65535`, `1 <= h <= 65535`, `1 <= ncomp <= 4`, active `(hi, vi) in 1..4`, inactive `(hi, vi) == 0`, and `max-bytes >= 1`.
  - Computes BOTH padded MCU grids (`mcu_cols = ceil(w / (8 * max_h))`, `mcu_rows = ceil(h / (8 * max_v))`, `padded_blks_i = (mcu_cols * hi) * (mcu_rows * vi)`) AND active non-interleaved grids (`ceil(comp_w_i / 8) * ceil(comp_h_i / 8)`), proving `1 <= active_blks_i <= padded_blks_i`.
  - Enforces the exact `i32-vec` word cap per component including the `+4` sentinel/padding words allocated by `alloc-comp-buf` (`16 * padded_blks_i + 4 <= 134,217,724` baseline, `32 * padded_blks_i + 4 <= 134,217,724` progressive), and charges exact allocated plane bytes `(64 * padded_blks_i + 16)` baseline / `(128 * padded_blks_i + 16)` progressive!
  - **Admission compatibility decision:** Preserve existing `lib/jpeg.aln:280` admission semantics (`init_used = (if prog then w * h * ncomp else 0)` with output raster separately bounded by `image-check-dims`, so baseline plane payload `<= max-bytes` and baseline output raster `<= max-bytes`, while progressive planes + output raster `<= max-bytes`). Adding the `+16` bytes (`+4` `i32` words) per plane closes the 1x1 `max-bytes = 64` undercount (`80 > 64`) and is verified by a dedicated tight-budget regression test.
  - **Honest peak-live memory disclosure (scan and render phases bounded separately, plus copying-GC high-water):** P12 proves the exact allocated plane/coefficient/raster payload bound and vector-word safety, NOT total peak live memory or copying-GC allocation high-water. Bounding each phase separately:
    - **Baseline scan phase:** `planes <= max-bytes` plus caller-supplied compressed input.
    - **Baseline render phase (`assemble-jpeg-image`, `lib/jpeg_color.aln:540-560`):** strip strings remain live while allocating the final `u8-vec` output raster while component planes are still live, so live payload is `planes + 2 * output <= 3 * max-bytes` plus compressed input and `O(w)` row scratch.
    - **Progressive scan phase:** coefficients (`coefs + output <= max-bytes`) plus flat DC vectors (`lib/jpeg.aln:515-516`, scaling with block count) plus compressed input.
    - **Progressive render phase (`assemble-prog-image`, `lib/jpeg_scan.aln:1271-1296, 1323-1345`, after scan-only flat DC vectors are dead):** coefficients plus temporary IDCT strip planes with halos (`O(strip_rows * w * ncomp)`) plus strip strings and the final `u8-vec`, so live payload is `coefs + 2 * output + idct_strip_planes` plus compressed input.
    - **Copying-GC high-water factor:** Wasm32 uses a two-generation copying GC plus large-object space, so committed pages exceed raw live payload. Callers on tight 512-page (32 MiB) Wasm32 sandboxes must therefore follow the empirically verified binding 512-page decode profile in Section 5.5 (`max-bytes <= 3 MiB`, caller-enforced `max-input <= 1 MiB`).

### P13: JPEG Scan Header & First-Scan AC Step Bounds (`lib/media_geom.aln`, called by `lib/jpeg.aln:handle-sos,parse-sos-comps` & `lib/jpeg_scan.aln`)
- **Two separated pure-scalar predicates with independent Lean specs:**
  1. `(jpeg-scan-spec-ok (prog bool) (ns i64) (ss i64) (se i64) (ah i64) (al i64) (blk-sum i64)) -> bool` (called from `handle-sos` and `parse-sos-comps` in `lib/jpeg.aln`):
     - Requires `1 <= ns <= 4` and `(ns == 1 || (1 <= blk-sum && blk-sum <= 10))` (exact ITU-T T.81 B.2.3 interleaved-scan MCU block cap!).
     - Baseline (`prog = nil`): accepts iff `ss == 0 && se == 63 && ah == 0 && al == 0`.
     - Progressive (`prog = t`): accepts iff `0 <= ss <= se <= 63`, `0 <= ah <= 13`, `0 <= al <= 13`, `(ah == 0 || ah == al + 1)`, and either DC scan (`ss == 0 && se == 0`) or single-component AC scan (`ss >= 1 && ns == 1`).
  2. `(jpeg-ac-step-ok (k i64) (r i64) (se i64) (is-zrl bool)) -> bool` (inlined/guarded before coefficient writes in ALL 4 AC write sites: `base-ac-sym`, `base-ac-reg` [`lib/jpeg_scan.aln:282-290`], `pac-first-sym`, and `pac-first-dir` in `lib/jpeg_scan.aln`, verified by `check-media-extraction.aln` with zero bypass and tested on both fused and slow baseline paths, with benchmark verification that inlining adds zero measurable overhead):
     - Exact domain: `1 <= k <= se <= 63`.
     - If `is-zrl = t` (no-write 16-zero skip): accepts iff `r == 16 && k + 16 <= se + 1` (accepting `k = 48, se = 63`; rejecting `k = 49, se = 63`).
     - If `is-zrl = nil` (non-zero AC write at `k + r`): accepts iff `0 <= r <= 15 && k + r <= se`, proving `1 <= k + r <= 63` (strictly in-bounds 64-entry zigzag write!).
- **Honest scope disclosure:** P13 explicitly excludes progressive progression history (`coef-bits` duplicate/missing refinement scans in `update-comp-bits`), progressive refinement zero-slot skipping, `EOBRUN`, and signed-16 shifted coefficient representability, all of which remain tested by `tests/jpeg_test.aln` and the 2,000-mutant suite.

### P14: Encoder DQT Scaling & Wire-Legal Canonical Huffman Postcondition (`lib/jpeg_enc_geom.aln`, called by `lib/jpeg_enc.aln`)
- **Honest scope:** P14 verifies the mandatory fail-closed postcondition checkers invoked by `lib/jpeg_enc.aln` on the exact DQT and DHT arrays serialized to the bitstream. The iterative Annex K.2 frequency-tree builder itself is differentially tested against `libjpeg-turbo 3.1.0` (not extracted to Lean).
- **Pure scalar predicates in `lib/jpeg_enc_geom.aln`:**
  1. `(jpeg-enc-qscale (base i64) (q i64)) -> i64`: exact IJG formula (`scale = (if q < 50 then floor(5000 / q) else 200 - 2 * q)`; `clamp(floor((base * scale + 50) / 100), 1, 255)`). Proves `1 <= jpeg-enc-qscale(base, q) <= 255` for all `base in 1..255, q in 1..100` and exact `jpeg-enc-qscale(base, 50) == base`! Paired with a unit test comparing all 64 emitted DQT entries (from distinct 1..64 input values) element-by-element against the exact ITU-T T.81 Figure A.6 zigzag order.
  2. `(jpeg-enc-huff-kraft-ok (b1 i64) (b2 i64) ... (b16 i64)) -> bool`: proves that whenever it returns `t`, every `bi` satisfies `0 <= bi <= 255` (wire-sized 1-byte DHT count, rejecting `b9 = 256`!), `1 <= sum(b1..b16) <= 256` (non-empty table, at most 256 symbols), and `sum_{L=1}^{16} bL * 2^(16 - L) < 65536` (strictly `< 2^16`, proving that no canonical codeword at any length `1..16` can be all-1s!).
  - Decoder legacy compatibility: `lib/jpeg_huff.aln` retains `<= 2^16` acceptance for third-party streams (recorded in the divergence manifest).

---

## 5. Pinned `libjpeg-turbo 3.1.0` Oracle, Mutant Triage & Wasm32 Promotion

### 5.1 Pinned C Reference Build Contract & Active-SIMD Verification
- **Archive pin (added to `bench/media/run.aln` `sources()`):**
  - Source: `https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/3.1.0/libjpeg-turbo-3.1.0.tar.gz`
  - Verified SHA-256: `9564c72b1dfd1d6fe6274c5f95a8d989b59854575d4bbee44ade7bc17aa9bc93`
- **Build Flavors (single in-process C harness using `libjpeg` `jpeg_mem_src`/`jpeg_mem_dest` API, static `libjpeg.a`, audited by `run.aln` build stamp + `instrumented-ok`):**
  - **Timed SIMD flavor:** Built with `-O3 -DENABLE_SHARED=OFF -DENABLE_STATIC=ON -DREQUIRE_SIMD=ON -DWITH_ARITH_DEC=OFF -DWITH_ARITH_ENC=OFF`. Fails closed if `nasm`/`yasm` is missing on x86-64 (never labels a scalar build as SIMD!). Records runtime active-SIMD dispatch verification (`jsimd_can_idct_islow()`, `jsimd_can_ycc_rgb()`, `jsimd_can_fdct_islow()`, `jsimd_can_rgb_ycc()` all returning non-zero with `JSIMD_FORCENONE` unset) in `results.json`.
  - **Portable-C semantic reference flavor:** Same static library invoked with `JSIMD_FORCENONE=1`, `cinfo.dct_method = JDCT_ISLOW`, `cinfo.do_fancy_upsampling = TRUE`, `cinfo.do_block_smoothing = FALSE`, `scale_num = 1, scale_denom = 1`, warning counter `num_warnings` (any warning is fatal on valid encode checks!).
  - **Sanitized oracle flavor:** Configured via CMake with `-DWITH_SIMD=OFF -DWITH_ARITH_DEC=OFF -DWITH_ARITH_ENC=OFF` and built with `ALIEN_MEDIA_SAN_CC` (`-fsanitize=address,undefined`). Rather than relying solely on `run.aln`'s existing archive-wide `instrumented-ok` smoke test (which skips missing archives), the Wave 10 build gate: (a) requires the exact pinned `libjpeg.a` archive to exist and be linked; (b) checks `WITH_SIMD:BOOL=OFF` in `CMakeCache.txt`, checks generated `jconfig.h`/`jconfigint.h` for SIMD disabled, and verifies zero SIMD `.o` members exist in `libjpeg.a`; (c) reconciles every `.o` member inside `libjpeg.a` against the CMake compile-command log (`compile_commands.json` / verbose build log), verifying every archived object was compiled with `-fsanitize=address,undefined` (rejecting missing or mixed-instrumentation archives); and (d) runs `nm` symbol checks as corroboration without demanding `__ubsan_*` calls from pure constant-table objects such as `jpeg_nbits.c.o`.

### 5.2 Differential Decode Oracle & CMYK/YCCK Polarity Contract
- **RGB and Gray fixtures:** 0-diff SHA-256 parity between Alien (`jpeg-decode`) and `libjpeg-turbo 3.1.0` (`JDCT_ISLOW`, `do_fancy_upsampling = TRUE`, `do_block_smoothing = FALSE`, verified on BOTH `JSIMD_FORCENONE=1` portable C and the timed SIMD build) across:
  - All 49 original AlienPic JPEGs (pinned by independent input SHA-256 manifest, read directly from repo source files rather than via `gen_fixtures.aln`),
  - All golden RGB/Gray fixtures in `tests/jpeg_test.aln`,
  - Both scored decode fixtures (`photo1080_q75.jpg`, `photo12mp_prog_q85.jpg`).
- **4-component CMYK / YCCK fixtures (APP14 vs non-APP14):** `lib/jpeg.aln` and `lib/jpeg_color.aln` (`row-4comp-sb`) invert (`255 - byte`) Adobe CMYK (`APP14` `"Adobe"` transform `0`) and YCCK (`APP14` `"Adobe"` transform `2`) channels, while decoding non-APP14 4-component CMYK raw (uninverted), matching `libjpeg-turbo` (`cinfo.saw_Adobe_marker`) and standard JPEG semantics. The decode oracle therefore inverts `JCS_CMYK` output from `libjpeg-turbo` strictly when `cinfo.saw_Adobe_marker` is set, verifies EXIF orientation metadata separately from raw pixels, and includes an explicit non-APP14 raw-CMYK regression fixture.

### 5.3 Finite Deterministic Encode Holdout Manifest (`183` Logical Cases / `186` Case-Mode Executions)
- **Exact cell roster (`168` base + `3` explicit restart boundary cases run under BOTH Huffman modes = `6` executions + `12` negative = `183` logical cases / `186` executions):**
  - **168 base valid cells:**
    - 14 boundary dimensions: `1x1`, `7x5`, `8x8`, `9x7`, `15x15`, `16x16`, `17x13`, `31x19`, `63x65`, `64x64`, `65x63`, `127x95`, `840x630`, `1920x1080` (generated by deterministic pinned PRNG seed `20261210` synthetic gradients + high-contrast checkerboards for `<= 127x95`, and pinned `ui_840x630` / `photo_1920x1080` rasters for the large cells).
    - 3 valid `(channels, colorspace, subsampling)` pairs: `(1, 'gray, 'gray)`, `(3, 'rgb, 'y420)`, `(3, 'rgb, 'y444)`.
    - 4 configs per `(dim, pair)`: `(q=1, opt=nil, dri=0)`, `(q=50, opt=t, dri=7)`, `(q=75, opt=t, dri=0)`, `(q=100, opt=nil, dri=1)`.
  - **3 explicit restart wire-contract cases (`6` executions: each tested under BOTH `optimize-huffman = nil` and `optimize-huffman = t` via a dedicated marker parser):**
    - `16x16` `'y444` (`4` MCUs) with `dri = 1` on a frozen deterministic witness pixel pattern (chosen and frozen in Wave 10 so that MCU interval 0 ends with 1..7 pad bits producing a padded `0xFF` entropy byte directly before `RST0` under BOTH `optimize-huffman = nil` and `optimize-huffman = t`): asserts exactly `3` restart markers (`FF D0`, `FF D1`, `FF D2`), zero trailing RST before `EOI`, AND **mandates** observing exact `FF 00 FF D0` in BOTH Huffman modes with an entropy/bit-flush verification confirming the stuffed `0xFF` carried `1..7` pad bits (not an already byte-aligned `0xFF`).
    - `16x16` `'y444` (`4` MCUs) with `dri = 4` (exact scan multiple): asserts `0` restart markers emitted (no trailing `RST0` before `EOI`).
    - `64x64` `'y444` (`64` MCUs) with `dri = 1`: asserts `63` restart markers cycling `RST0..RST7` modulo 8 (`7` full wraps + `7` markers) and bit-exact round-trip parity.
  - **12 negative rejection cells:** `quality=0`, `quality=101`, `RGBA8` rejection, `CMYK` rejection, `16-bit` depth rejection, `Gray8` with `'y420`, `RGB8` with `'gray`, unknown subsampling `'y411`, `dri=-1`, `dri=65536`, `max-output-bytes=512`, and forced `max-output-bytes=1024` refusal on a `64x64` deterministic high-entropy RGB block.
- **Exact pass criteria per valid cell (identical formula in holdout AND scored validator):**
  - Decodes cleanly in both plain and ASan/UBSan `libjpeg-turbo 3.1.0` (`num_warnings == 0`, 0 sanitizer findings) and matches Alien `jpeg-decode` bit-for-bit (`0`-diff SHA-256).
  - Exact reconstructed `W x H x C`.
  - **Unified one-sided PSNR rule (computed against the original input raster through the same `libjpeg-turbo 3.1.0` `islow` decoder):**
    - Compute `MSE_alien` and `MSE_turbo` over all `W * H * C` samples against the original input raster.
    - If `MSE_alien == 0.0`, pass unconditionally (infinite PSNR).
    - Else if `MSE_turbo == 0.0` (e.g., flat block), require `MSE_alien <= 0.25`.
    - Else require `PSNR(MSE_alien) >= PSNR(MSE_turbo) - 0.25 dB` (`PSNR(m) = 10 * log10(255^2 / m)`).
  - **Unified byte-size gate:** `<= 1.03x` `libjpeg-turbo` matched bytes on small holdout cells (`w * h < 262144`) and `<= 1.02x` on ALL large frames (`w * h >= 262144`, both holdout and scored rows!).

### 5.4 Deterministic 2,000-Mutant Fuzz Suite & Complete Triage Matrix
- **`tests/media/jpeg_mutants_test.aln` (offline presubmit, wired into `tests/media/run_media_tests.aln`, `<= 60s` fast-tier budget, `-O2` + `--gc-size 65536`):**
  - Frozen seed `20261210` and frozen mutation recipes generating 2,000 mutated JPEGs (truncated markers, invalid DQT/DHT lengths, duplicate/overlapping progressive scans, bad `DRI`/missing `RST`, `0xFF` stuffing corruption, `65535x65535` OOM bombs, CMYK/YCCK mismatches, fractional sampling, AC run overshoot).
  - Offline test verifies 0 traps/panics, identical `-O2` and `GC64K` transcript digests, and frozen set/outcome digests (zero C compiler dependency in `make test`).
- **Online C oracle cross-check (`bench/media/w10_jpeg_oracle.aln` + `bench/media/w10_jpeg_divergences.manifest`):**
  - Cross-checks all 2,000 mutants against BOTH plain and ASan/UBSan `libjpeg-turbo 3.1.0` under explicit memory caps and timeouts.
  - **Complete outcome matrix (every case accounted for):**
    - Any crash, trap, allocator failure (`null_returns > 0`), scratch cap kill (`cap_refusals > 0` outside explicit policy-limit test), timeout, or ASan/UBSan diagnostic on either side: **FAIL**.
    - `both-ok` (`num_warnings == 0`): **0-diff** SHA-256 required (after 4-ch CMYK polarity normalization); pixel mismatch is **FAIL**.
    - `both-err` (both classified clean codec rejections, NOT allocator/cap/timeout failures): **PASS**.
    - `alien-err + turbo-ok-with-warning` (`JWRN_JPEG_EOF`, `JWRN_HIT_MARKER`, `JWRN_EXTRANEOUS_DATA`, etc.): **PASS** (recorded strict-rejection class).
    - `alien-ok + turbo-ok-with-warning`: **FAIL** unless matched to an explicit justified entry in `w10_jpeg_divergences.manifest` (with input digest, expected warning code, and minimized replay).
    - `alien-err + turbo-ok-zero-warnings`: **FAIL** unless matched to an explicit justified policy entry in `w10_jpeg_divergences.manifest` (specifically: SOF3 lossless or `"run overshoot past Se"`).
    - `alien-ok + turbo-err`: **FAIL** unless matched to an explicit justified policy entry in `w10_jpeg_divergences.manifest` (specifically: legacy all-1s Huffman table in `jpeg_huff.aln` or fractional sampling `h = 3, max_h = 4`).

### 5.5 Wasm32 Promotion & 512-Page Decode + Encode Admission (`tests/media/wasm_parity_test.aln`)
- Promote `jpeg_huff`, `jpeg_idct`, `jpeg_color`, `jpeg_scan`, `jpeg`, `jpeg_enc_geom`, `jpeg_fdct`, and `jpeg_enc` across all 4 cells (`wasm32-wasi`/`wasm32-web` x `simd`/`nosimd`) on pinned Node and Bun, freezing exact expected outputs and error strings.
- **Parallel `pmap-vec` sequential-degradation parity probe:** Decode a `256x256` RGB8 JPEG (`65,536` pixels AND `h = 256 >= 32`, genuinely triggering the `pmap-vec` branch at `lib/jpeg_color.aln:550`!) across all 4 Wasm32 cells and native, asserting 0-diff SHA-256.
- **512-page (32 MiB linear memory) Decode & Encode Admission Probes (`--wasm-max-pages 512`):**
  - **Binding 512-page decode profile & fresh-instance lifetime contract (empirically verified on `wasm32-web -O2 --wasm-max-pages 512` in Node):** Accounting for separate scan/render phase peaks AND Alien's copying-GC high-water overhead (a `1400x1400` 4:4:4 baseline spike at `5.88 MB` raster reached `550` pages and OOM'd at `512` pages, and reusing a single 512-page instance across 3 to 5 consecutive near-cap decodes exhausts the 32 MiB linear-memory ceiling at `446-447` pages without `munmap`), the tight 512-page decode profile is explicitly scoped to **fresh-instance (single-shot) decode calls** with `ImageLimits.max-bytes <= 3,145,728` (3 MiB) and caller-enforced `len(input) <= 1,048,576` (1 MiB) checked BEFORE calling `jpeg-decode-opts` (since `JpegOpts` carries `ImageLimits` and has no `max-input` field). Long-lived / multi-call same-instance reuse requires the standard `--wasm-max-pages 4096` (256 MiB) envelope, verified by a 20-call same-instance decode+encode soak test checking BOTH zero Wasm traps AND `alien_exit_code() == 0` / empty `alien_last_error()`.
  - Decode accepted near-cap fresh-instance successes (both empirically verified on `wasm32-web -O2 --wasm-max-pages 512` under `max-bytes = 3,145,728` with exit code `0` and zero runtime error):
    - `1024x960` baseline 4:4:4 RGB8 JPEG (`2,949,120` B raster, `2,949,168` B P12 plane+sentinel charge `<= 3,145,728` B): verified live in Node at **`296 / 512` pages** (`18.5 MiB`, `13.5 MiB` headroom).
    - `720x640` progressive 4:2:0 RGB8 JPEG (`1,382,400` B raster + `1,382,400` B coefficients + `48` B sentinels = `2,764,848` B P12 charged total `<= 3,145,728` B; scan-only flat DC vectors and render-only IDCT strip halos are uncharged transient phase memory): verified live in Node at **`295 / 512` pages** (`18.4 MiB`, `13.6 MiB` headroom).
  - Decode near-cap baseline refusal: `2048x2040` baseline 4:4:4 RGB8 JPEG (`12,533,760` B raster `> 3,145,728` B) fails closed under the 512-page decode profile (`max-bytes = 3 MiB`) with exact typed byte-cap `Err` and zero Wasm trap.
  - Decode pixel-cap refusal: `4096x4096` (`16,777,216` px > `8,388,608` px) returns exact typed pixel-cap `Err` under `wasm32-default-limits` with zero Wasm trap.
  - Decode P12 working-buffer refusal: `3000x2500` progressive RGB 4:4:4 JPEG (`7,500,000` px `<= 8,388,608`, `22,500,000` B raster `<= 33,554,432` B, `67,572,048` B coefficients + raster after MCU padding and `+4`-word sentinels `> 33,554,432` B) passes dimension/pixel/output checks and fails closed at P12 `check-frame-geom` with exact typed byte-cap `Err` and zero Wasm trap.
  - Encode in-envelope success (tight 512-page encode profile: `max-output-bytes = 4 MiB`, `pixels <= 2 MP`): `640x480` RGB8 encodes cleanly and round-trips bit-identically with zero Wasm trap.
  - Encode refusal (tight 512-page encode profile): `64x64` high-entropy RGB8 with `max-output-bytes = 1024` fails closed with `"jpeg: encoded output exceeds max-output-bytes"` and zero Wasm trap.

---

## 6. Scored Benchmark Rows, Provenance & 19 -> 23 Schema Migration

- **Benchmark #1 Rule (`AGENTS.md`):** Target beating or matching `libjpeg-turbo 3.1.0` on every row (or proving a concrete measured SIMD/hardware ceiling with cycle/profile counters; never weaken baselines!). All timed processes are pinned to 1 CPU via `taskset` (disabling any multi-core `pmap-vec` advantage).
- **Deterministic fixture provenance (pinned to `fixture-commit` `69b03b567`):**
  - Generated inside `bench/media/c/media_arms.c` `prep` using `mosaic` (defined at `media_arms.c:298`, invoked at `media_arms.c:385` with starts `0` and `9` over the 49 pinned AlienPic tiles dumped by `gen_fixtures.aln`, keeping `gen_fixtures.aln` tile outputs byte-identical: `photo_1920x1080.rgb` written at `media_arms.c:386` and resident 4032x3024 mosaic `p12` in memory) encoded via pinned `libjpeg-turbo 3.1.0` (`JDCT_ISLOW`, `optimize_coding = TRUE`, `4:2:0`, Annex K quant tables, `restart_interval = 0`):
    - `photo1080_q75.jpg`: baseline 4:2:0 Q75.
    - `photo12mp_prog_q85.jpg`: progressive 4:2:0 Q85 (standard IJG progressive scan script).
  - Both fixtures are added to `fixtures.manifest` and verified by `bench/media/run.aln:check-fixtures`.
- **4 new scored rows (strictly matched arm pairs, resident-input-to-resident-output in-process timing boundary):**
  - `jpeg-decode/photo1080_q75`: `alien` vs `libjpeg-turbo` (verified active SIMD) and `libjpeg-turbo-c` (`JSIMD_FORCENONE=1`).
  - `jpeg-decode/photo12mp_prog_q85`: `alien` vs `libjpeg-turbo` (verified active SIMD) and `libjpeg-turbo-c` (`JSIMD_FORCENONE=1`).
  - `jpeg-encode/photo_1920x1080_q75`: matched pairs `alien` (`optimize-huffman=t`) vs `libjpeg-turbo-opt` (`optimize_coding=TRUE`), AND `alien-fast` (`optimize-huffman=nil`) vs `libjpeg-turbo-fast` (`optimize_coding=FALSE`), all with `JDCT_ISLOW`, Annex K quant tables, 4:2:0, baseline scan script, `restart_interval = 0`, in-memory `jpeg_mem_dest`.
  - `jpeg-encode/gray_1920x1080_q75`: matched pairs `alien` (`optimize-huffman=t`) vs `libjpeg-turbo-opt` (`optimize_coding=TRUE`), AND `alien-fast` (`optimize-huffman=nil`) vs `libjpeg-turbo-fast` (`optimize_coding=FALSE`), all with `JDCT_ISLOW`, Annex K quant tables, grayscale, baseline scan script, `restart_interval = 0`, in-memory `jpeg_mem_dest`.
- **Schema & validator migration (`bench/media/gen_charts.aln` & `bench/media/run.aln`):**
  - Bump schema from `"alien-media-bench/2"` to `"alien-media-bench/3"`, preserving all 19 existing row identities, arms, and oracle checks untouched, and fixing the stale `"18 frozen rows"` header comment in `gen_charts.aln:5`.
  - Expand `expected-rows` from `19` to `23` and `scored_parity` from `38` to `46`:
    - Each `jpeg-decode/*` row carries 2 parity records (`plain` and `sanitized`) binding 0-diff SHA-256 across Alien, `libjpeg-turbo` SIMD, and `libjpeg-turbo-c` (`JSIMD_FORCENONE=1`).
    - Each `jpeg-encode/*` row carries 2 parity records (`plain` and `sanitized`) of kind `"lossy-jpeg-encode"` with explicit structured fields for BOTH matched pairs (`opt` AND `fast`: `warnings=0`, exact geometry, unified PSNR check, and byte ratio `<= 1.02x`); the validator rejects any encode parity record missing either `opt` or `fast`.
  - Extend `gen_charts.aln` source-pin, geometry, fixture-manifest, and mutant-set validators (`png`, `vp8l`, and `jpeg`), add a responsive `media-4-{light,dark}.svg` JPEG card, and add negative tamper validator tests covering missing/relabeled JPEG rows, missing `opt`/`fast` pair evidence, wrong `libjpeg-turbo` settings, `turbo_simd_active = false`, and stale oracle evidence.

---

## 7. Landing Gates (Design Section 10.3)

1. Unanimous 3/3 adversarial design approval (`Claude Opus 5.5`, `Gemini 4 Neon`, `GPT-6.2 Sol`; 0C/0H/0M on core).
2. `alien-fmt --check`, Phase 0 size caps (`<= 2,000` LOC/file, `<= 150` LOC/defun), `make check-test-hygiene`, `sync-doc-links.aln --check`.
3. `make verify-media` (all Lean 4 proofs including P12..P14 + caller-link checks in `check-media-extraction.aln`, `0 sorry`, `0 sorryAx`).
4. `tests/jpeg_test.aln`, `tests/media/jpeg_mutants_test.aln` (`-O2` + `GC64K`), exhaustive `256^3` `rgb_ycc_convert` + R4 `u8-vec-macc-u8` parity tests, chunked-vs-flat mid-MCU strip parity test, restart marker-parser tests, unstripped isolation audit + stripped Wasm32 `gzip -9n` size-delta gate, and full `tests/media/wasm_parity_test.aln --require-wasm-rt` (including 512-page decode + encode probes and `256x256` `pmap-vec` 4-cell parity).
5. Full `bench/media/run.aln` run with plain SIMD (`-DREQUIRE_SIMD=ON`) + portable-C (`JSIMD_FORCENONE=1`) + ASan/UBSan (`-DWITH_SIMD=OFF`) `libjpeg-turbo 3.1.0` decode + 183-logical-case (186 case-mode execution) encode holdout + 2,000-mutant divergence oracle, plus `bench/media/gen_charts.aln --check` passing on the migrated 23-row `alien-media-bench/3` schema.
6. Unanimous 3-way adversarial code review (0C/0H/0M) before merging to `origin/main`.
