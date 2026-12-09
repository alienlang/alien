# Alien Mobile Media W5 Addendum: Camera Pipeline, Presets, YUV Admission, and Resource Bounds

This addendum closes every specification item that [Alien Mobile Media Design](ALIEN-MOBILE-MEDIA-DESIGN.md) delegates to a reviewed W5 addendum before Wave 5 implementation begins: exact integer filter formulas and versioned presets (Sections 4.6 and 5 H2), `media_frame/premultiply` rounding and limit clamping (Section 4.1), public `media_yuv` entry points, Q14 reference tables, and libyuv C-path equations (Section 4.6), conservative per-format PNG admission accounting and H1/H3 fail-closed rules (Sections 5 and 7.2), pipeline working-memory and work formulas for serial and stock-parallel execution (Section 7.2), `wasm32` codec allowlist promotion with the 256 MiB resource envelope (Section 6.5), and `lib/media_geom.aln` Lean 4 proof obligations P4 through P8 (Section 8.2).

- **Parent design:** [Alien Mobile Media Design](ALIEN-MOBILE-MEDIA-DESIGN.md#102-waves) (Sections 4.1, 4.6, 5, 6.5, 7.2, 8.2, 9.5, 10.2).
- **Bridge alignment:** [`lib/touch/bridges.aln`](../lib/touch/bridges.aln#L140) (`touch.bridge.media.v1`, `bridge-media-spec`, `mediabridgecfg-filter-chain`, and `bridge-valid-id?`).
- **Golden YUV manifest:** [`tests/data/media/yuv_golden.manifest`](../tests/data/media/yuv_golden.manifest) and [`bench/media/c/yuv_arm.c`](../bench/media/c/yuv_arm.c#L114).

---

## 1. Exact Integer Filter Formulas (`lib/media_filter.aln`)

All filter stages operate on straight-alpha `rgba8` (4 bytes/pixel) or `rgb8` (3 bytes/pixel) frames. Any other format (`rgba8-premul`, `bgra8`, `gray8`, or any YUV format) is rejected with a typed format error before any allocation or write. Alpha (`A`) is copied unchanged by every color stage. Every stage quantizes RGB channels to `0..255` at its output; fused execution keeps the exact same per-stage quantization points so stage fusion never alters output bytes.

All arithmetic uses exact 61-bit signed fixnums (`i64`, no `f64`). Shared helpers:

- `clamp8(x)`: `0` when `x < 0`, `255` when `x > 255`, else `x`.
- `rshift_q8(x)`: `fxshr(x + 128, 8)`, arithmetic floor division by 256 after adding 128 (half-towards-plus-infinity rounding).
- `mul32(a, b)`: exact unsigned 32-bit wraparound product `(a * b) mod 2^32` split into 16-bit halves so no intermediate ever exceeds `2^50 << 2^60`:
  - `lo = (a & 0xFFFF) * (b & 0xFFFFFFFF)` (at most `65535 * 4294967295 < 2^49`)
  - `hi = (((a >> 16) & 0xFFFF) * (b & 0xFFFF)) << 16` (at most `65535^2 * 65536 < 2^49`)
  - `mul32(a, b) = (lo + hi) & 0xFFFFFFFF`

### 1.1 Stage specifications and parameter ranges

1. **Brightness (`FilterBrightness delta`):**
   - Parameter: `delta` in `[-255, 255]`; outside this range returns a typed parameter error.
   - Formula for `c in {R, G, B}`: `c' = clamp8(c + delta)`.
   - Identity: `delta = 0` yields `c' = c`.
   - Work units: `3` per pixel.

2. **Contrast (`FilterContrast gain_q8`):**
   - Parameter: `gain_q8` in `[0, 1024]` (`256` = 1.0x identity, `0` = flat 128 gray, `1024` = 4.0x); outside this range returns a typed parameter error.
   - Pivot: `128`.
   - Formula for `c in {R, G, B}`: `c' = clamp8(128 + rshift_q8((c - 128) * gain_q8))`.
   - Identity: at `gain_q8 = 256`, `rshift_q8((c - 128) * 256) = c - 128`, so `c' = c` for all `c in 0..255`.
   - Work units: `6` per pixel.

3. **Saturation (`FilterSaturation sat_q8`):**
   - Parameter: `sat_q8` in `[0, 1024]` (`256` = 1.0x identity, `0` = monochrome BT.601 luma, `1024` = 4.0x); outside this range returns a typed parameter error.
   - Luma (exact integer BT.601 full-range weights matching [Design Section 2.6](ALIEN-MOBILE-MEDIA-DESIGN.md#26-camera-building-blocks-1080p-rgba8)): `y = rshift_q8(77 * R + 150 * G + 29 * B)` (always in `0..255` since `77 + 150 + 29 = 256`).
   - Formula for `c in {R, G, B}`: `c' = clamp8(y + rshift_q8((c - y) * sat_q8))`.
   - Identity: at `sat_q8 = 256`, `c' = c` for all `(R, G, B)`; at `sat_q8 = 0`, `R' = G' = B' = y`.
   - Work units: `10` per pixel.

4. **3x4 Color Matrix (`FilterColorMatrix m`):**
   - Parameter: 12 signed Q8 integers `(m00 m01 m02 b0 m10 m11 m12 b1 m20 m21 m22 b2)` where each matrix entry `m_ij` is in `[-1024, 1024]` (`[-4.0, +4.0]`) and each bias entry `b_i` is in `[-65536, 65536]` (`[-256.0, +256.0]` in Q8); any entry outside range returns a typed parameter error.
   - Formulas:
     - `R' = clamp8(rshift_q8(m00 * R + m01 * G + m02 * B + b0))`
     - `G' = clamp8(rshift_q8(m10 * R + m11 * G + m12 * B + b1))`
     - `B' = clamp8(rshift_q8(m20 * R + m21 * G + m22 * B + b2))`
   - Overflow margin: `|m_i0 * R + m_i1 * G + m_i2 * B + b_i + 128| <= 3 * 1024 * 255 + 65536 + 128 = 849,056 << 2^60`.
   - Work units: `18` per pixel.

5. **Vignette (`FilterVignette strength_q8 inner_q8 outer_q8`):**
   - Parameters: `strength_q8` in `[0, 256]`, `inner_q8` in `[0, 255]`, `outer_q8` in `[inner_q8 + 1, 256]`; any violation returns a typed parameter error.
   - Normalized squared radius for global pixel `(x, y)` in a `w x h` frame (`0 <= x < w`, `0 <= y < h`, `1 <= w, h <= 1,048,576`):
     - `dx2 = 2 * x + 1 - w` (in `[-(w - 1), w - 1]`)
     - `dy2 = 2 * y + 1 - h` (in `[-(h - 1), h - 1]`)
     - `max_r2 = max(1, (w - 1) * (w - 1) + (h - 1) * (h - 1))`
     - `r2_q8 = min(256, ((dx2 * dx2 + dy2 * dy2) * 256 + (max_r2 >> 1)) / max_r2)` (integer quotient; for `w = h = 1`, `dx2 = dy2 = 0` and `r2_q8 = 0`; for any `w > 1` or `h > 1`, all four corners give `r2_q8 = 256` with exact four-quadrant symmetry).
     - Overflow margin: for `w = h = 1,048,576`, `max_r2 < 2.20 * 10^12` and numerator `< 5.65 * 10^14 << 2^60`.
   - Precomputed 257-entry gain table `G[0..256]` (stored in an `i32-vec`, `G[r2]` in `0..256`):
     - If `r2 <= inner_q8`: `t = 0`.
     - Else if `r2 >= outer_q8`: `t = 256`.
     - Else: `t = ((r2 - inner_q8) * 256 + ((outer_q8 - inner_q8) >> 1)) / (outer_q8 - inner_q8)`.
     - Quadratic ease: `s = rshift_q8(t * t)` (in `0..256`).
     - Gain: `G[r2] = 256 - rshift_q8(strength_q8 * s)` (in `0..256`).
   - Formula for `c in {R, G, B}`: `c' = rshift_q8(c * G[r2_q8])` (always in `0..255`).
   - Band invariance: uses global `(x, y)` and full-frame `(w, h)`, so band splitting never changes `r2_q8`.
   - Work units: `8` per pixel plus `257` table-build units.

6. **Film Grain (`FilterGrain amount seed`):**
   - Parameters: `amount` in `[0, 64]`, `seed` in `[0, 2,147,483,647]`; any violation returns a typed parameter error.
   - Pure 32-bit counter hash over global `(x, y)` and `seed` (overflow-free via `mul32`, identical across x86-64, AArch64, and `wasm32`):
     - `h0 = (mul32(x, 374761393) + mul32(y, 668265263) + mul32(seed, 2654435761)) & 0xFFFFFFFF`
     - `h1 = mul32(h0 ^ (h0 >> 13), 1274126177)`
     - `h2 = (h1 ^ (h1 >> 16)) & 0xFFFFFFFF`
   - Division-free triangular signed offset from two 8-bit lanes `u0 = h2 & 255` and `u1 = (h2 >> 8) & 255`:
     - `d = u0 - u1` (in `[-255, 255]`)
     - `noise = rshift_q8(d * amount)` (strictly in `[-amount, +amount]` for all `amount in 0..64` and `u0, u1 in 0..255`, and `0` whenever `amount = 0` or `u0 = u1`).
   - Formula for `c in {R, G, B}`: `c' = clamp8(c + noise)` (monochrome luma grain applied equally to R, G, and B; alpha unchanged).
   - Band invariance: depends only on global `(x, y)` and `seed`.
   - Work units: `12` per pixel.

---

## 2. Versioned Camera Presets (H2, `lib/media_pipeline.aln`)

Schema version constant: `MEDIA_PRESET_VERSION = 1`. Preset identifiers use lowercase ASCII letters and hyphens (`[a-z0-9-]`), so every preset ID passes [`bridge-valid-id?`](../lib/touch/bridges.aln#L85) for `mediabridgecfg-filter-chain` in [`bridge-media-spec`](../lib/touch/bridges.aln#L140) (`touch.bridge.media.v1`). Unknown preset IDs return a typed preset error.

- **`none`:** empty stage list `()` (identity pass; straight-alpha format validation still runs and rejects `rgba8-premul` and YUV formats).
- **`warm-film`:**
  1. `FilterColorMatrix (274 10 0 0  0 260 6 0  0 0 236 0)`
  2. `FilterContrast 276`
  3. `FilterVignette 90 96 256`
  4. `FilterGrain 8 frame_seed`
- **`mono`:**
  1. `FilterSaturation 0`
  2. `FilterContrast 294`
  3. `FilterVignette 64 112 256`
- **`vivid`:**
  1. `FilterSaturation 346`
  2. `FilterContrast 282`
  3. `FilterBrightness 6`
- **`vignette`:**
  1. `FilterVignette 154 64 256`

The `preset-stages ((name str) (frame-seed i64)) -> (res/Result (list FilterStage) str)` entry point validates both `name` and `frame-seed` (`0 <= frame-seed <= 2,147,483,647`) before returning the stage list.

**Default G5 camera benchmark pipeline:** `1920x1080` NV21 input -> `media_yuv` (`YuvLibyuvBt601`, straight-alpha `rgba8`) -> `media_resize` (area downscale to `1280x720`) -> `media_lut` (33-point tetrahedral 3D LUT) -> `FilterVignette 90 96 256` -> `FilterGrain 8 20261210` (all stages active, `1280x720` straight-alpha `rgba8` output).

---

## 3. Frame Limits and Explicit Premultiplication (`lib/media_frame.aln`)

- **Clamped limit constructors:** raw struct constructors for `FrameLimits` and `PipelineLimits` are module-private.
  - `frame-limits ((max-w i64) (max-h i64) (max-px i64) (max-bytes i64)) -> FrameLimits`: clamps each field to `[0, cap]` with caps `1,048,576`, `1,048,576`, `1,073,741,824`, and `8,589,934,592` (matching `image-limits`). Default `frame-default-limits`: `(16384, 16384, 67108864, 268435456)`.
  - `pipeline-limits ((max-working-bytes i64) (max-work i64)) -> PipelineLimits`: clamps `max-working-bytes` to `[0, 8,589,934,592]` and `max-work` to `[0, 1,099,511,627,776]` (`2^40`). Default `pipeline-default-limits`: `(1073741824, 17179869184)` (`1 GiB`, `2^34`).
- **Explicit premultiplication (`media_frame/premultiply`):**
  - Signature: `premultiply ((src Frame) (flim FrameLimits) (plim PipelineLimits)) -> (res/Result Frame str)`.
  - Accepts only `rgba8`; every other format, including `rgba8-premul`, returns `"media: premultiply requires straight rgba8"`.
  - Admission checks `(w, h, rgba8)` against `flim` and `256 MiB` single-vector cap, `working_bytes = cap_align(w * h * 4) <= plim.max-working-bytes`, and `work = 4 * w * h <= plim.max-work` before allocating.
  - Exact integer rounding for `c in {R, G, B}` and alpha `a`: `c' = (c * a + 127) / 255`, `a' = a`. Exact boundary properties: `a = 0 => c' = 0`, `a = 255 => c' = c`, `c = 255 => c' = a`, and `0 <= c' <= a <= 255` for all 65,536 `(c, a)` pairs.
  - Returns a validated `rgba8-premul` frame constructed through the module-private constructor (`frame-make` rejects `rgba8-premul`).

---

## 4. Public `media_yuv` Entry Points, Equations, and Admission (`lib/media_yuv.aln`)

### 4.1 Modes and exact integer equations

`YuvMode` selects one of five exact integer definitions:

- **Alien Q14 reference modes (covered by Lean obligation P7):** for every channel, `clamp8((Cy * (Y - y0) + Cu * (U - 128) + Cv * (V - 128) + 8192) >> 14)` where `>>` is arithmetic right shift (`fxshr`), `Cr_u = 0`, `Cb_v = 0`, and alpha is `255`:
  - `YuvRefBt601Limited`: `y0 = 16`, `Cy = 19077`, `Cr_v = 26149`, `Cg_u = -6419`, `Cg_v = -13320`, `Cb_u = 33050` (max error vs clamped exact rational ITU-R BT.601 limited: `0.5062 <= 1.0`).
  - `YuvRefBt601Full`: `y0 = 0`, `Cy = 16384`, `Cr_v = 22970`, `Cg_u = -5638`, `Cg_v = -11700`, `Cb_u = 29032` (max error vs clamped exact rational BT.601 full: `0.4735 <= 1.0`).
  - `YuvRefBt709Limited`: `y0 = 16`, `Cy = 19077`, `Cr_v = 29372`, `Cg_u = -3494`, `Cg_v = -8731`, `Cb_u = 34610` (max error vs clamped exact rational ITU-R BT.709 limited: `0.5037 <= 1.0`).
  - `YuvRefBt709Full`: `y0 = 0`, `Cy = 16384`, `Cr_v = 25802`, `Cg_u = -3069`, `Cg_v = -7670`, `Cb_u = 30402` (max error vs clamped exact rational BT.709 full: `0.4832 <= 1.0`).
- **libyuv-compatible BT.601 limited mode (`YuvLibyuvBt601`):** reproduces the pinned libyuv portable C row function (`kYuvI601Constants` with default `UB = 128`, `MaskCpuFlags(1)`):
  - `y1 = ((Y * 257 * 18997) >> 16) - 1160`
  - `ui = U - 128`, `vi = V - 128`
  - `R = clamp8((y1 + vi * 102) >> 6)`
  - `G = clamp8((y1 - (ui * 25 + vi * 52)) >> 6)`
  - `B = clamp8((y1 + ui * 128) >> 6)`
  - `A = 255`
  - Checked bit-for-bit against both digests in [`tests/data/media/yuv_golden.manifest`](../tests/data/media/yuv_golden.manifest) (`65^3` grid `I444ToABGR` and `nv21_64x48.yuv` `NV21ToABGR`).
- **Chroma sampling (all modes):** each `2x2` luma block reads chroma `(x >> 1, y >> 1)` from the validated chroma plane(s), which extends odd right and bottom edges automatically.

### 4.2 Public entry points and output admission

Accepted source formats: `nv12`, `nv21`, `i420`, and `yuv420-888` (validated `Frame` from `frame-make`). Any other format returns a typed format error.

1. **Allocating entry point:**
   `yuv-to-rgba ((src Frame) (mode YuvMode) (flim FrameLimits) (plim PipelineLimits)) -> (res/Result Frame str)`
   - Validates `src` format.
   - Checks output `(w, h, 4, 8)` against `flim` (width, height, `w * h <= max-pixels`, `w * h * 4 <= max-bytes`) and the `256 MiB` (`268,435,456` bytes) single-`u8-vec` ceiling before allocating.
   - Checks `work = 16 * w * h <= plim.max-work` and `working_bytes = cap_align(w * h * 4) <= plim.max-working-bytes` before allocating.
   - Allocates one exact `w * h * 4` `!u8-vec`, converts all rows, and wraps it into a validated `rgba8` `Frame`.

2. **Reused-destination entry point (affine ownership preserved on error):**
   ```lisp
   (data YuvIntoRes
     (YuvIntoOk (buf !u8-vec))
     (YuvIntoErr (buf !u8-vec) (msg str)))
   ```
   `yuv-to-rgba-into ((src Frame) (mode YuvMode) (dst !u8-vec) (dst-off i64) (dst-stride i64) (plim PipelineLimits)) -> YuvIntoRes`
   - Validates `src` format, `0 <= dst-off <= u8-vec-len(dst)`, `4 * w <= dst-stride <= 8,589,934,592`, and `(h - 1) * dst-stride + 4 * w <= u8-vec-len(dst) - dst-off` (checked via overflow-safe division before forming the product).
   - Checks `work = 16 * w * h <= plim.max-work` and `working_bytes = 0 <= plim.max-working-bytes`.
   - On any validation or budget error, returns `(YuvIntoErr dst msg)` without writing a single byte to `dst`, so the caller retains its affine buffer intact.
   - On success, converts directly into `dst` (zero heap allocation) and returns `(YuvIntoOk dst)`.

3. **Pure 4:4:4 single-pixel helper (for oracle grid testing and Lean P7):**
   `yuv-pixel-ref ((y i64) (u i64) (v i64) (mode YuvMode)) -> i64` and `yuv-pixel-libyuv ((y i64) (u i64) (v i64)) -> i64` return packed `0xFFBBGGRR` (`R | (G << 8) | (B << 16) | (255 << 24)`). The Q14 reference core lives in `lib/media_geom.aln` and is called by both `yuv-pixel-ref` and the row kernels.

---

## 5. Per-Format Admission Bounds and H1/H3 Policy (`lib/media_decode.aln`)

### 5.1 Conservative allocation size-class accounting

Every heap vector, string, or `strbuf` allocation of payload `n` bytes is charged at a conservative backing capacity:

- `cap_align(n)`: `0` when `n <= 0`, else `((n + 63) & ~63) + 64` (covers object header, length word, and 64-byte size-class rounding).
- `pow2_cap(init, target)`: smallest `init * 2^k >= target` (for doubling `strbuf` growth starting from `init`).
- Every formula below uses checked `i64` arithmetic clamped to `8,589,934,593` (one byte above `max-working-bytes`'s `8 GiB` hard ceiling) so intermediate sums can never overflow 61-bit fixnums.

### 5.2 PNG decode admission bound (`media_decode/png-admit-budget`)

`png-admit-budget` walks the PNG byte string `data` with **zero heap allocations** (no `idats` list, no slices, no vectors) before deciding admission.

1. **Count-only preflight and admission work:**
   - Check `len(data) <= mlim.max-input` first; reject oversized inputs with `"media: input exceeds limit"`.
   - Verify the 8-byte PNG signature and debit `8` work units.
   - Walk chunks by integer offset (`pos = 8`): before inspecting each chunk header, debit `32` work units against `plim.max-work`. If cumulative `W_preflight > plim.max-work`, fail immediately during admission with `"media: work limit exceeded during admission"`.
   - Validate `IHDR` first-chunk placement, `1 <= w, h <= 2^31 - 1`, `valid-ct-bd?`, `im in {0, 1}`, `S = png-expected-bytes(w, h, ct, bd, im) > 0`, and track `plte-n`, `has-trns`, `idat-count` (all `IDAT` chunks), `nonempty-idat-count`, and `tot-idat` up to `IEND` (rejecting truncated chunks or missing `IHDR`/`IDAT`/`IEND` during preflight).
   - Compute decoded raster `(out-ch, out-depth, out-bytes = w * h * out-ch * (out-depth >> 3))` and normalized H1 frame raster `(norm-ch, norm-bytes = w * h * norm-ch)` where `norm-ch = 1` for `gray`, `3` for `rgb`, and `4` for `gray-alpha` or `rgba`.
   - For H1 (`decode-image` / `thumbnail`): reject before dispatch if `(w, h, out-ch, out-depth)` or `(w, h, norm-ch, 8)` violates `flim`, or if `out-bytes > 268,435,456` or `norm-bytes > 268,435,456` (256 MiB single-vector ceiling; chunked > 256 MiB PNGs are rejected by H1 with `"media: decoded raster exceeds 256 MiB frame limit"`).
   - `png-admit-budget` itself also computes the exact conservative bound for strip-based PNGs (`out-bytes > 268,435,456`) so standalone PNG budget tests cover flat-to-strip and Adam7 strip paths per [Design Section 7.2](ALIEN-MOBILE-MEDIA-DESIGN.md#72-budgets).

2. **Conservative peak live working bytes (independent inflate and reconstruction routes):**
   - **Parser metadata & IDAT span lists (`B_meta`, held through inflate and reconstruction):**
     - `B_meta = cap_align(3 * plte-n) + (if has-trns and ct = 3 then cap_align(plte-n) else 0) + 2 * 48 * idat-count + 512` (covers `plte` `u8-vec`, `trns-alpha` `u8-vec`, both the `idats` cons list and its `reverse` copy, and `PngSt`/`PngSpec` structs).
   - **Inflate route peak (`B_inf`) and retained inflated size (`B_inf_live`):**
     - **One-shot route** (`S <= 67,108,864` and `tot-idat <= 67,108,864`):
       - `B_join = cap_align(tot-idat)` (charged for both `idat-count = 1`, where `str-slice` copies the single slice, and `idat-count > 1`, where `join-slices` joins all spans).
       - Let `sb_cap = pow2_cap(max(32, min(S, 4096)), max(32, S))` (accounts for `lib/deflate.aln`'s `strbuf-new (imin lim 4096)` doubling up to `S`).
       - `B_deflate_out = cap_align(sb_cap) + cap_align(max(sb_cap >> 1, S))` (dominates both peak doubling copy `sb_cap/2 + sb_cap` and `strbuf-to-str` copy `sb_cap + S`).
       - `B_deflate_ws = 65536` (fixed + dynamic Huffman tables and bit-reader context in `lib/deflate.aln`).
       - `B_inf = B_join + B_deflate_out + B_deflate_ws`.
       - Retained inflated output entering reconstruction: `B_inf_live = cap_align(S)`.
     - **Large chunked route** (`S > 67,108,864` or `tot-idat > 67,108,864`):
       - Require `nonempty-idat-count <= 33,554,432` (packed-span limit; otherwise fail with `"png: IDAT packed-span limit exceeded"`).
       - `B_pack = 2 * cap_align(8 * nonempty-idat-count)` (`starts` + `ends` `i64-vec`s, live through inflate and trailer check).
       - `n_pages = (S + 32767) >> 15`.
       - `B_pages = n_pages * cap_align(32768) + cap_align(8 * n_pages) + 48 * n_pages` (32 KiB `u8-vec` pages + `vec` spine + temporary cons list during chunk accumulation).
       - `B_inf = B_pack + B_pages + 131072` (Huffman tables + 32 KiB active scratch page + `InfCDone` state).
       - Retained inflated output entering reconstruction: `B_inf_live = B_pages`.
   - **Reconstruction route peak (`B_rec`, chosen independently of inflate route):**
     - **Flat-to-page conversion (`B_flat_to_page`):** when the one-shot inflate route (`S <= 64 MiB` and `tot-idat <= 64 MiB`) feeds strip-based reconstruction (`out-bytes > 256 MiB`), [`png-decode-pixels-str-with`](../lib/png_filter.aln#L1034) calls `str-to-chunks`, holding both `raw` and all 32 KiB pages simultaneously: `B_flat_to_page = n_pages * cap_align(32768) + cap_align(8 * n_pages) + 48 * n_pages`; otherwise `B_flat_to_page = 0`.
     - **Output pixel storage (`B_out`):**
       - Contiguous (`out-bytes <= 268,435,456`): `B_out = cap_align(out-bytes)`.
       - Strip-based (`out-bytes > 268,435,456`): `out_rb = w * out-ch * (out-depth >> 3)`, `crows = max(1, 33554432 / out_rb)`, `n_strips = ceil(h / crows)`, `B_out = n_strips * cap_align(crows * out_rb) + cap_align(8 * n_strips) + 48 * n_strips`.
     - **Retained Adam7 passes on strip path (`B_a7_strip`):** when `im = 1` and `out-bytes > 268,435,456`, `decode-a7-chunked` retains passes `p = 0..5` simultaneously:
       `B_a7_strip = sum_{p=0..5} (a7_pass_h(h, p) * (cap_align(raw_row_bytes(a7_pass_w(w, p), ct, bd)) + 48) + 128)`; otherwise `B_a7_strip = 0`.
     - **Expand lookup tables (`B_tables`):** `ExpandCtx` allocates `256 * 4` or `256 * 8` byte tables (`<= 8192` bytes conservatively).
     - **Live row scratch (`B_row`):** `raw_rb = raw_row_bytes(w, ct, bd)`, `out_rb = w * out-ch * (out-depth >> 3)`, `B_row = 3 * cap_align(raw_rb + 1) + 2 * cap_align(out_rb)` (covers `prev` row, unfiltered `cur` `strbuf` + string, and expanded row buffer).
     - `B_rec = B_inf_live + B_flat_to_page + B_out + B_a7_strip + B_tables + B_row`.
   - **Normalization peak (`B_norm_peak`, post-`png-decode-opts` scope boundary):**
     - Once `png/png-decode-opts` returns `PngDecoded`, only the decoded `Image` (`B_out`) and scalar metadata (`gama`, `srgb`) remain reachable; `PngSt`, `idats`, `raw`/`chunks`, and `ExpandCtx` are out of scope (stated scope boundary verified by a regression confirming `PngDecoded` retains no reference to scanlines or IDAT spans).
     - `B_norm`: `0` for 8-bit `gray`, `rgb`, `rgba` (zero-copy into `Frame`); `cap_align(w * h * 4)` for 8-bit `gray-alpha -> rgba8`; `cap_align(w * h * norm-ch)` for 16-bit -> 8-bit (plus `cap_align(w * h * 4)` if 16-bit `gray-alpha` converts in two steps, or `cap_align(w * h * 4)` fused in one pass).
     - `B_norm_peak = B_out + B_norm`.
   - **Total PNG working-bytes charge:** `B_png = max(B_meta + max(B_inf, B_rec), B_norm_peak)`.
   - **Total PNG work units:** `W_png = W_preflight + 8 * len(data) + 24 * S + 16 * w * h * out-ch` (covers whole-file CRC-32, inflate, unfilter, expansion, and H1 normalization).

### 5.3 H1 and H3 fail-closed policy and EXIF orientation

- **Fail-closed budgeted entry points (`decode-image`, `thumbnail`):**
  - Check `len(data) <= mlim.max-input` before sniffing.
  - Sniff container signature (`PNG`, `RIFF..WEBP`, `JPEG`, `GIF`, `BMP`).
  - For `PNG`: run `png-admit-budget`, check `B_png <= plim.max-working-bytes` and `W_png <= plim.max-work` (and for `thumbnail`, the combined H3 budget of Section 6.3), then decode and normalize to straight-alpha `Frame`.
  - For `JPEG`, `WEBP` (VP8L), `GIF`, and `BMP`: return `(res/Err "media: unsupported-budget")` before dispatching to any decoder, because those decoders do not yet have reviewed per-format working-memory bounds in W5.
- **Explicit raster-only entry point (`decode-image-raster-limits-only`):**
  - Accepts `MediaLimits`, checks `len(data) <= mlim.max-input`, maps `FrameLimits` to `ImageLimits` / `CodecLimits`, and explicitly documents that `PipelineLimits` (`max-working-bytes`, `max-work`) are NOT enforced for the decode step.
  - Supports PNG, static lossless WebP, JPEG (with EXIF orientation), first-frame GIF, and BMP. Rejects lossy or animated WebP with `"media: unsupported webp feature"`.
  - **JPEG EXIF orientation:** calls the JPEG decoder with `max_dim = max(flim.max-width, flim.max-height)` for both width and height caps (pixel and byte caps unchanged) and orientation deferred; checks post-orientation `(rot-w, rot-h, norm-ch, 8)` against `flim` and the `256 MiB` ceiling before applying orientation and CMYK-to-RGB (`image_ops/convert-to-rgb`, bypassing `image-to-rgb`'s fixed 16,384 default cap).

---

## 6. Pipeline Working-Memory and Work Formulas (`media_resize`, `media_lut`, `media_filter`, `media_pipeline`, `media_par`)

### 6.1 Deterministic band plan

A band plan partitions output height `dst_h` into `B` contiguous disjoint row bands `[y0_b, y1_b)` (`1 <= B <= dst_h`):

- **Serial executor (`media_pipeline`):** `B = 1` (single band `[0, dst_h)`), or an explicit caller-supplied `bands` parameter in `[1, dst_h]` for differential band-invariance tests.
- **Stock parallel executor (`media_par`):** `B = min(dst_h, 16)` by default, or an explicit caller-supplied `bands` parameter in `[1, dst_h]`. The band plan depends ONLY on `dst_h` (and explicit `bands`), never on runtime worker count.
- **4:2:0 YUV source band alignment:** when a band covers output rows `[y0, y1)` corresponding to source rows `[sy0, sy1)`, the YUV source slice widens to even row boundaries `sy0_even = sy0 & ~1` and `sy1_even = min(src_h, (sy1 + 1) & ~1)` so 2x2 chroma pairs are never split across bands.
- **Parity contract:** whenever two band plans or executors both admit a call, their output bytes are bit-identical. Admission may differ because parallel halo recomputation and stock-pool transfer copies increase working bytes and work.

### 6.2 Per-stage memory, representation limits, and work bounds

- **`media_resize` (`src_w x src_h -> dst_w x dst_h`, channels `ch in 1..4`, mode `ResizeBilinear` or `ResizeArea`):**
  - Destination checks first: `1 <= dst_w <= flim.max-width`, `1 <= dst_h <= flim.max-height`, `dst_w * dst_h <= flim.max-pixels`, `dst_w * dst_h * ch <= min(flim.max-bytes, 268,435,456)` (256 MiB `u8-vec` ceiling).
  - Tap counts per axis:
    - Bilinear: `taps_x = 2`, `taps_y = 2`.
    - Area: `taps_x = ceil(src_w / dst_w) + 1`, `taps_y = ceil(src_h / dst_h) + 1`.
  - Representation limits (checked before allocating any tap table or intermediate):
    - Tap index/weight `i64-vec` sizes: `dst_w * taps_x <= 33,554,432` and `dst_h * taps_y <= 33,554,432`.
    - Per-band source height with vertical tap halo: `band_dst_h = ceil(dst_h / B)`, `band_src_h = min(src_h, ceil(band_dst_h * src_h / dst_h) + taps_y + 1)` (conservative upper bound covering every vertical tap span of any band).
    - Horizontal Q8 intermediate element count `band_h_elems = band_src_h * dst_w * ch` stored in an `i32-vec` (4 bytes/element, exact range `0..65280`). Must satisfy BOTH `band_h_elems <= 134,217,724` (`i32-vec` cap and 256 MiB 16-bit intermediate cap per [Design Section 4.6](ALIEN-MOBILE-MEDIA-DESIGN.md#46-camera-pipeline-libmedia_aln-wave-5))! Any larger intermediate fails with `"media: resize intermediate exceeds single-vector limit"`.
  - Tap table memory: `B_taps = 2 * cap_align(8 * dst_w * taps_x) + 2 * cap_align(8 * dst_h * taps_y) + 2 * cap_align(8 * (dst_w + 1)) + 2 * cap_align(8 * (dst_h + 1))` (index + weight/overlap arrays + CSR offsets for both axes).
  - Per-band intermediate memory: `B_band_h = cap_align(4 * band_h_elems)`.
  - Per-band output memory: `B_band_out = cap_align(band_dst_h * dst_w * ch)`.
  - Final output memory: `B_final = cap_align(dst_w * dst_h * ch)`.
  - **Working bytes:**
    - Serial (`B = 1`): `B_resize_serial = B_taps + B_band_h + B_final`.
    - Serial banded (`B > 1`): `B_resize_serial_b = B_taps + B_band_h + B * B_band_out + B_final` (band outputs assembled once).
    - Stock parallel (`media_par`, conservative for any worker count `<= B`): `B_resize_par = B_taps + B * (B_band_h + 2 * B_band_out) + B_final` (covers every band running concurrently plus stock-pool transfer copies of band outputs plus final concatenation).
  - **Work units:**
    - `W_resize = (dst_w * taps_x + dst_h * taps_y) + ch * (src_h * dst_w * taps_x + dst_h * dst_w * taps_y + (B - 1) * taps_y * dst_w * taps_x)`.

- **`media_lut` (3D tetrahedral LUT of grid size `N in 2..65`):**
  - Stored in an `i32-vec` of `3 * N^3` Q8 integers (`0..65280`; for `N = 65`, `823,875` entries = `3.3 MiB << i32-vec` cap).
  - Table memory: `B_lut_tab = cap_align(4 * 3 * N * N * N)` (already allocated if passed in as a `Lut3D`; `.cube` parser charges `B_lut_tab + cap_align(len(cube_text))` and enforces `len(cube_text) <= min(33,554,432, 4096 + 104 * N^3)`).
  - Work units: `W_lut = 32 * w * h`.

- **`media_filter` (list of validated `FilterStage` items):**
  - Gain table memory: `B_vig_tab = cap_align(4 * 257)` per vignette stage in the list (`0` if none).
  - Per-stage work units: sum of Section 1.1 work units across all stages in the list, evaluated at the filter stage's `(w, h)` (plus `257` per vignette stage).
  - Serial in-place or single-allocation output: `B_filter_serial = B_vig_tab + cap_align(w * h * ch)`.

### 6.3 Whole pipeline (`media_pipeline` / `media_par`) and `thumbnail` (H3)

- **Whole camera pipeline** (optional `media_yuv` -> optional `media_resize` -> optional `media_lut` -> `media_filter` chain):
  - Shared read-only tables: `B_shared = B_taps + B_vig_tab` (LUT table is caller-owned input; if built inside the call, add `B_lut_tab`).
  - Per-band working scratch `B_band_work`:
    - If YUV input: `cap_align(band_src_h_even * src_w * 4)` (band-local converted RGBA strip, verified `<= 256 MiB`).
    - If resize: `+ B_band_h`.
    - Band output buffer: `B_band_out = cap_align(band_dst_h * dst_w * out_ch)`.
  - **Serial (`media_pipeline`, `B = 1`):** `B_pipe_serial = B_shared + B_band_work + B_final`.
  - **Serial banded (`B > 1`):** `B_pipe_serial_b = B_shared + B_band_work + B * B_band_out + B_final`.
  - **Stock parallel (`media_par`):** `B_pipe_par = B_shared + B * (B_band_work + 2 * B_band_out) + B_final`.
  - **Total work:** `W_pipe = W_yuv_with_halo + W_resize + W_lut + W_filter`, where `W_yuv_with_halo = 16 * (src_h + (B - 1) * (taps_y + 2)) * src_w` when YUV feeds banded resize (or `16 * src_w * src_h` without resize), checked against `plim.max-work` before any allocation.
- **`thumbnail` (H3: `media_decode/thumbnail`):**
  - Runs `png-admit-budget` first, computes the aspect-preserving target `(dst_w, dst_h)` (clamped to `>= 1`), then computes `B_resize_serial` and `W_resize` on the normalized decoded frame dimensions.
  - Single combined budget checked before decoding starts:
    - `W_total = W_png + W_resize <= plim.max-work`
    - `B_total = max(B_png, cap_align(norm_bytes) + B_resize_serial) <= plim.max-working-bytes` (the decoded normalized frame stays live while resize scratch and thumbnail output are live).
  - A regression test constructs a call where `W_png <= max-work`, `W_resize <= max-work`, `B_png <= max-working-bytes`, and `B_resize_serial <= max-working-bytes` each fit alone, while `W_total` or `B_total` exceeds the limit and is rejected before decoding begins.

---

## 7. `wasm32` Codec Allowlist Promotion and 256 MiB Resource Envelope (Section 6.5)

Request R6 (`931405f0d`) landed single-threaded serial lowering of pure `pmap-vec`, `pfold`, `par-let`, and `future` on `wasm32`. Live end-to-end PNG and VP8L encode+decode probes have been verified bit-identical to native x86-64 `-O2` across both `wasm32-wasi` and `wasm32-web` on Node and Bun.

Wave 5 therefore executes the `wasm32` transition specified in [Design Section 6.5](ALIEN-MOBILE-MEDIA-DESIGN.md#65-wasm32-builds-and-the-parallel-pool):

- **Allowlist promotion:** promote `png` (decode + encode), `webp_lossless` (decode + encode), and every new pool-free W5 module (`media_geom`, `media_frame`, `media_row`, `media_yuv`, `media_lut`, `media_resize`, `media_filter`, `media_pipeline`) onto `wasm-allowlist` in [`tests/media/run_media_tests.aln`](../tests/media/run_media_tests.aln#L32), verified across all four build cells (`wasm32-wasi` and `wasm32-web`, SIMD128 on and off) against native x86-64 `-O2` on both Node and Bun.
- **Retire `wasm-blocker`:** remove the dead `prlimit64` `[BLOCKED]` branch from `tests/media/run_media_tests.aln`; any build or runtime failure on a codec or media module is now a hard test failure.
- **Keep `media_par` native-only:** `media_par` wraps `pmap-vec` for multi-core native band execution; `wasm32` callers import `media_pipeline` directly.
- **Common `wasm32` resource envelope:**
  - Instance memory ceiling: `256 MiB` total (linear memory, heap, runtime, static data).
  - Admitted `wasm32` parity limits: `max-input = 16 MiB`, `max-width = 4096`, `max-height = 4096`, `max-pixels = 16,777,216` (16 MP), `max-bytes = 64 MiB`, `max-working-bytes = 128 MiB`.
  - Every golden vector (`<= 150 KiB`) and every W5 camera unit fixture fits well within this envelope; production-size `> 64 MiB` IDAT and `> 256 MiB` strip boundaries remain native x86-64 full-tier tests (`tests/media/routing_scale_test.aln`), while `wasm32` covers the exact same routing logic through reduced-ceiling self-checks (`png-zlib-check-selftest`, `png-filter-check-selftest`, and W5 admission self-checks).

---

## 8. Formal Verification Plan (`lib/media_geom.aln`, Obligations P4-P8)

Wave 5 adds pure, zero-allocation, division-safe integer module `lib/media_geom.aln` (`--caps none --strict-types`, no `f64`, no unsupported builtins), appends its roots to [`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln), regenerates [`bench/verify/media/MediaExtracted.lean`](../bench/verify/media/MediaExtracted.lean) via `./bench/verify/run_verify.aln --media-extract`, proves P4 through P8 in [`bench/verify/media/MediaProofs.lean`](../bench/verify/media/MediaProofs.lean) (Init-only, `0 sorry`, 100% `#print axioms` audited), freezes every new spec and theorem signature in [`bench/verify/media/MediaContract.txt`](../bench/verify/media/MediaContract.txt), and extends [`bench/verify/media/check-media-extraction.aln`](../bench/verify/media/check-media-extraction.aln) to assert every shipped caller still invokes its extracted root:

- **P4 (`media_geom/check-dims-bytes`, called by `image/image-check-dims` and `media_frame/frame-make`):** returns `>= 0` (exact byte count `w * h * ch * (depth / 8)`) iff `1 <= w <= max_w`, `1 <= h <= max_h`, `ch in 1..4`, `depth in {8, 16}`, `w * h <= max_px`, and `w * h * ch * (depth / 8) <= max_bytes` (with clamped ceilings `max_w, max_h <= 1,048,576`, `max_px <= 1,073,741,824`, `max_bytes <= 8,589,934,592`), with zero 61-bit fixnum wrap; returns `-1` otherwise.
- **P5 (`media_geom/bilinear-x0`, `bilinear-w1`, `area-overlap`, `area-tap-start`, `area-tap-end`, called by `media_resize`):** for valid `1 <= n_src, n_dst <= 1,048,576` and `0 <= d < n_dst`, tap indices lie in `[0, n_src - 1]`, bilinear weights lie in `[0, 16384]` and sum to `16384`, area overlaps lie in `[0, n_dst]` and sum to `n_src`, and horizontal/vertical accumulators stay strictly inside 61-bit fixnum range.
- **P6 (`media_geom/plane-row-span`, `plane-total-span`, `plane-in-bounds?`, `plane-row-offset`, `spans-disjoint?`, called by `media_frame/frame-make` and `media_row`):** for any plane accepted by `plane-in-bounds?` and any row `0 <= r < rows`, `[plane-row-offset(off, stride, r), plane-row-offset(off, stride, r) + row_span)` lies inside `[0, buf_len)` with no fixnum wrap; and when `spans-disjoint?` accepts two intervals on the same slot, no byte index belongs to both.
- **P7 (`media_geom/yuv-ref-r`, `yuv-ref-g`, `yuv-ref-b`, called by `media_yuv`):** for all four reference modes (`0..3`) and all `Y, U, V in 0..255`, no intermediate wraps 61-bit fixnum, every output lies in `[0, 255]`, and every output is within `1` of the exact clamped rational ITU-R BT.601 or BT.709 specification (proved in exact integer cross-multiplied form over `Int`).
- **P8 (`media_geom/lut-pos`, `lut-idx`, `lut-frac`, `lut-tet-w0..w3`, `lut-tet-interp`, called by `media_lut`):** for all `N in 2..65` and `v in 0..255`, `lut-idx` is in `[0, N - 2]`, `lut-frac` is in `[0, 256]`, the four tetrahedral weights are non-negative and sum to `256`, an identity lattice returns `v` identically for all `v in 0..255`, and any in-range affine lattice function is reproduced within `1`.

---

## 9. Wave 5 Acceptance and Benchmark Plan

Before Wave 5 merges to `main`, every item below must pass in addition to the standing repository gates (`alien-fmt --check`, Phase 0 size caps `<= 2,000` LOC / `<= 150` LOC per def, `make check-test-hygiene`, `make verify-media`, `make verify-domains`, `sync-doc-links --check`, `update-bench-docs --check`, IP scan, and 3-way adversarial code review):

- **Filter & preset parity:** exact byte-for-byte match against an independent integer reference for all 6 filter stages (including parameter boundary rejections, identity points, quadrant symmetry of vignette, overflow-free `mul32` grain at large coordinates and `seed = 2^31 - 1`), all 5 presets, and double-premultiply rejection (`rgba8-premul` rejected by every straight-alpha stage and by `premultiply` itself).
- **YUV & LUT parity:** exact SHA-256 match against [`tests/data/media/yuv_golden.manifest`](../tests/data/media/yuv_golden.manifest) for both the `65^3` grid and `nv21_64x48.yuv`; live libyuv C-path (`MaskCpuFlags(1)`) parity under `--oracles`; LUT identity and integral/fractional constant exactness for every `N in 2..65`, tetrahedral corner/tie/6-tetrahedra oracle tests, and `.cube` parser bounds/error tests.
- **Resize & band invariance:** exact match against 2-pass Q8 rational oracle for bilinear and area (including 32,768-to-1 half-black/half-white = 128, odd dimensions, oversized intermediate behind small valid output); bit-identical output across `B = 1`, `B = 2`, `B = 7`, `B = 16`, serial `media_pipeline`, and parallel `media_par` on 1-core and 4-core `taskset` runs.
- **Admission & H1/H3 boundary tests:** rejection just below (`bound - 1`) and acceptance at (`bound`) for `png-admit-budget` on tiny PNGs, fragmented one-shot streams, flat-to-strip PNGs, Adam7 strip PNGs, and the full G5 camera preset; admission work-limit failure during chunk preflight; `thumbnail` combined-budget failure when each phase fits alone; `decode-image` fail-closed `"media: unsupported-budget"` on JPEG/VP8L/GIF/BMP; `decode-image-raster-limits-only` JPEG EXIF orientation 6 boundary (`4000x3000` caps accepting stored `3000x4000` and rejecting stored `4000x3000`); `yuv-to-rgba` rejecting `16384x8192` NV12 -> 512 MiB RGBA; `yuv-to-rgba-into` leaving `dst` untouched on a 1-byte-short buffer.
- **Wasm32 parity:** `png`, `webp_lossless`, and all pool-free `media_*` modules passing live Node and Bun parity against x86-64 `-O2` across all four `(wasm32-wasi | wasm32-web) x (simd | nosimd)` cells with `wasm-blocker` retired.
- **Benchmarks (`bench/media/`):** add Alien W5 camera rows (`nv21-rgba` reused and fresh, `bilinear-720p`, `box-480x270`, `rgba-gray`, and full G5 `1080p -> 720p` pipeline on 1-core and 4-core `taskset`), refresh `bench/media/results.json`, SVG cards, and `BENCH:MEDIA` in `docs/benchmarks.md`.
