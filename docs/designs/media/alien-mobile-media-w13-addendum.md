# Alien Mobile Media: Wave 13 Addendum (Portable R5 SIMD Codec Leaves, JPEG 1/2-1/4-1/8 IDCT Thumbnails, Tiled Progressive JPEG & WebP Region Decode, Lean Proofs P20..P21 & Wasm32 Binary Size Diet)

- **Status:** approved (v6). Passed 5 rounds of 3-way adversarial design review (Claude Opus 5.5, Gemini 4 Neon, GPT-6.2 Sol) per `docs/design-review.md`; Round 5 closed with Claude Opus 5.5 `APPROVE` (`0C/0H/0M/2L`), Gemini 4 Neon `APPROVE` (`0C/0H/0M/0L`), and GPT-6.2 Sol (`0C/1H/2M/0L`). Per `docs/design-review.md` Section 2 (Neon Review-Outcome Authority), Gemini 4 Neon folded every remaining valid polish (Opus L1/L2 + Sol's 3 precision items: `check-span-live!` linear-memory trap vs arithmetic `-1` + `256 MiB` before `64 MiB` + `flags`/`max_w`/`max_h` checked after span validation; C11 `32768`/`32768`/`67108864` clamps + `validate-tail = nil` + separate `auto_orient` pass; VP8L per-subimage `<= 8 KiB` color cache x up to 4 retained ARGB vectors `<= 32 KiB` inside the `640 KiB` reserve) into v6 and approved v6 for implementation.
- **Parent design & scope amendment:** [`docs/designs/media/alien-mobile-media-design.md`](alien-mobile-media-design.md), [`docs/designs/media/alien-mobile-media-w11-addendum.md`](alien-mobile-media-w11-addendum.md), and [`docs/designs/media/alien-mobile-media-w12-addendum.md`](alien-mobile-media-w12-addendum.md). Wave 13 closes the remaining codec performance, region-tiling, mobile thumbnail, SDK parity, and Wasm32 size gaps with **zero new AIR opcodes** (reusing the existing `x64-hw-leaf`, `a64-media-hw`, and `xa-be-wasm-media-leaf` dispatch paths). Indexed in [`docs/README.md`](../../README.md).

## 1. Motivation & Measured Hotspot Evidence

Symbolized `perf record` profiling (`-g -O2`, 1080p synthetic photo fixtures, `alien-media-bench/3` with AVX2 `libjpeg-turbo 3.1.0`) identified the dominant scalar bottlenecks on the 18 trailing rows (all speedup estimates are engineering hypotheses until measured in matched `alien-media-bench/3` runs):

- **PNG decode (`1.26x-1.66x` vs Wuffs):** `51.41%` of 1080p RGB8 decode is scalar 3-byte Paeth row unfiltering (`png_unfilter/u8-paeth3-str!`).
- **VP8L lossless WebP decode (`1.44x-1.79x` vs `libwebp`):** `51.87%` of 1080p decode is scalar inverse pixel transforms over live `!i32-vec` `0xAARRGGBB` buffers (`webp_transform/pred-m11!` `43.63%` + `undo-green!` `8.24%`).
- **JPEG decode (`7.46x` vs AVX2 `libjpeg-turbo`, `3.13x` vs portable-C):** `37.74%` was scalar YCbCr420-to-RGB8 (accelerated via existing R4 `u8-vec-macc-u8` + `u8-vec-interleave`), and `~10-20%` (higher on 12MP progressive) is scalar 8x8 integer IDCT (`jpeg_idct/idct-st-pass1`) over live `i64-vec` dequantized blocks into live packed-4-px-per-i32 `!i32-vec` planes.
- **JPEG encode (`3.63x` vs `libjpeg-turbo-opt`, `8.10x` vs `-fast`):** `41.00%` is scalar 8x8 FDCT + quantization (`jpeg_fdct/fdct-pass2-quant!` `29.66%` + `fdct-load-pass1!` `11.34%`) into live `!i64-vec` workspace `ws`, and `24.10%` was RGB8-to-YCbCr420.
- **VP8 lossy WebP decode (`5.30x` vs `libwebp`):** `32.03%` is scalar RFC 6386 normal loop filtering (`normal-in-h-loop!` `11.10%` + `normal-mb-h-loop!` `7.90%` + `normal-in-v-loop!` `7.69%` + `normal-mb-v-loop!` `5.34%`) over live `!u8-vec` Y/U/V planes.

## 2. Goals, Non-Goals, and Core Safety Invariants

### 2.1 Goals

- **Part A (5 Portable R5 SIMD Codec Builtins, `0` new AIR opcodes, matching live container layouts verbatim):**
  1. `u8-vec-png-unfilter-row` (9 args, affine `!u8-vec` at index 2): PNG `None`/`Sub`/`Up`/`Avg`/`Paeth` plus first-row `FirstAvg`/`FirstPaeth` across `bpp` in `{1, 2, 3, 4, 6, 8}`, SIMD-accelerated on `bpp=3` (exact 3-byte stores) and `bpp=4`, plus `Up` across all `bpp`.
  2. `i32-vec-vp8l-xform` (6 args, affine `!i32-vec` at index 1): VP8L inverse `undo-green` and predictor modes `1..13` directly on live `!i32-vec` (`0xAARRGGBB`, LE bytes `[B, G, R, A]`, pixel-unit offsets).
  3. `i32-vec-jpeg-idct8x8` (5 args, affine `!i32-vec` at index 0): Bit-exact `libjpeg-turbo islow` 8x8 integer IDCT reading live `i64-vec` dequantized natural-order coefficients `st[soff..soff+63]` in `[-2147483647, 2147483647]` and writing 8 rows of 8 clamped `u8` pixels packed 4-pixels-per-i32 into live `!i32-vec` plane `dst` at word offset `doff` and word stride `stride4`.
  4. `i64-vec-jpeg-fdct8x8` (7 args, affine `!i64-vec` at index 0): Bit-exact `libjpeg-turbo islow` 8x8 integer FDCT + symmetric `8*q` quantization + zigzag store directly into live `!i64-vec` workspace `ws[coff..coff+63]` with `last-nz` (`0..63`) stored at `ws[0]` (leaving all other `ws` words untouched), reading an 8x8 `u8-vec` block and a natural-order `i64-vec` of 64 raw quantizers `q in 1..255` (built once per scan from `qpack`).
  5. `u8-vec-vp8-lpf` (6 args, affine `!u8-vec` at index 1): RFC 6386 Section 15.2-15.3 normal macroblock and inner H/V loop filter on live `!u8-vec` Y (`count = 16`) and U/V (`count = 8`) planes with distinct 16-byte and 8-byte SIMD kernels.
- **Part B (Fast JPEG `1/2`, `1/4`, `1/8` IDCT Thumbnail Decode & Native Mobile SDK Parity):**
  - Pure-Alien scaled JPEG IDCT (`lib/jpeg_thumb_geom.aln`, `4x4`/`2x2`/`1x1` IJG `jidctred.c` IDCTs in `lib/jpeg_idct.aln`, `jpeg/jpeg-decode-scaled` in `lib/jpeg.aln` with zero `media_resize` dependency, `media_tile/media-decode-thumbnail` in `lib/media_tile.aln`) matching `libjpeg-turbo` `jdmaster.c` on the explicit fast allowlist (`gray`, `4:4:4`, `4:2:0`) and falling back cleanly to `effective_scale = 1` + `media_resize/resize-frame` (`(ResizeBilinear)`) in `lib/media_tile.aln` for every layout outside that allowlist.
  - Additive `AMM_PROFILE=1` thumbnail symbol `amm_decode_thumbnail` returning `AmmError` in `ext/media_mobile/core/amm_core.{h,c}` plus full Wave 12+13 parity in Swift (`AlienMedia.swift`), Kotlin/JNI (`amm_jni.c`, `AlienMedia.kt`), and versioned Web/Wasm32 (`ext/media_mobile/web/index.mjs`, `lib/media_ffi_full_wasm.aln`).
- **Part C (Tiled Progressive JPEG `SOF2` & WebP Region Decode + Lean 4 Proofs P20..P21):**
  - Extend `lib/media_tile.aln` with audited, wrap-free region decode for `SOF2` progressive JPEG (`132 B/block` peak incl. DC staging arrays + bounded single-strip render scratch via shared `lib/jpeg_thumb_geom.aln`), `VP8 ` lossy WebP (unfiltered prediction rows + exact frontier `mb_end = min(mb_h, (y1 + 22) / 16)` + row-width state & zero-extra-plane `validate-tail` budget), and `VP8L` lossless WebP (capped `max-groups <= 512` + `rem-lut <= 65,536` + per-subimage color caches within `640 KiB` fixed reserve + ceiling-rounded subimage ledger + stride-aware `RgbaReady` crop sink).
  - Prove **P20..P21** in `bench/verify/media/MediaProofs.lean` (`9` new public theorems directly tied to production admission call sites, raising `73 -> 82` audited public theorems, `0 sorry`, `0 axiom`, `#print axioms` audited, plus `9` new bypass + argument-substitution mutation self-tests raising `43 -> 52`).
- **Part D (Wasm32 Binary Size Diet, Emitted-Code Reachability Audit & Non-Loosening Ratchets):**
  - Enforce hard non-loosening byte ceilings starting in W13-A and tighten monotonically via W13-D diet, with an emitted-Wasm reachability audit verified across all non-custom sections of the shipped stripped artifact.

### 2.2 Non-Goals

- **Zero new AIR opcodes:** All 5 R5 builtins reuse existing `x64-hw-leaf`, `a64-media-hw`, and `xa-be-wasm-media-leaf` dispatch hooks (`0%` AIR opcode growth). R5 runtime and backend code lives in sibling shards (`src/xa_air_rt_w1_r5.aln`, `src/xa_be_x64_r5_leaf.aln`, `src/xa_be_a64_r5_leaf.aln`, `src/xa_be_wasm_r5_leaf.aln`) to respect the `<= 3,000 LOC` compiler file cap, wired across `Makefile` `COMPILER_MODULES` and all 5 Phase-0 parity sites.
- **Strict 14-root decode-only closure:** `lib/media_tile.aln`, `lib/media_meta.aln`, `lib/media_resize.aln`, and `lib/webp_anim_enc.aln` remain strictly prohibited from all 14 decode-only roots (`check-media-extraction.aln`). Only `lib/jpeg_thumb_geom.aln` (~120 LOC pure integer geometry & shared `tile-jpeg-scratch-bytes` / `tile-prog-work-ok?` arithmetic, zero codec/tile/resize imports) may be newly imported by `lib/jpeg.aln` (and also imported by `lib/media_tile.aln` so both share ONE proved admission predicate).
- **No progressive JPEG streaming without bounded coefficient RAM, and no `VP8X+ALPH` or animated WebP in `media-decode-region`:** Over-budget `SOF2`, `VP8X+ALPH`, and animated WebP return typed `Err` in `media-decode-region`.

### 2.3 Core Safety Invariants

- **Invariant R5-1 (Exact Live Tags, Sign-Decoded Wrap-Free Bounds, and Fuel Before Any Allocation or HW Dispatch):**
  - Every R5 runtime entrypoint validates every operand tag BEFORE any header load, matching `src/xa_air_rt_core.aln:490-491` and `src/xa_air_lower_h2l_ops.aln:523-528` verbatim:
    - `u8-vec`: low tag `5`, `(load i64 (ptr dw) -5) & 248 == 248`, length at `+3`, payload at `+11`.
    - `str`: low tag `2`, length at `+6`, payload at `+14`.
    - `i32-vec`: low tag `5`, `(load i64 (ptr dw) -5) & 248 == 184`, element count at `+3`, payload at `+11`.
    - `i64-vec`: low tag `5`, `(load i64 (ptr dw) -5) & 248 == 136` (NOT `168`, which is `map`), element count at `+3`, payload at `+11`.
    - fixnums: low tag `0`, sign-decoded via `sar 3`.
  - Every bound checks `off <= len` BEFORE subtracting `len - off`, checks divisors `> 0` and `stride <= remaining` BEFORE any product, and rejects negative or non-fixnum operands with `rt_prim_oob_val` / `rt_err_type_val`.
  - Under `sb == 2`, fuel is charged via `rt_w1d_sb_charge` BEFORE any clone or kernel loop.
- **Invariant R5-2 (Immutability, Sandbox In-Place Rules, Clone-Before-Mutate, and GC Rooting):**
  - In-place mutation of `dst` is permitted ONLY when ALL four hold: `affine != 0`, `rt_w1d_vec_writable(dw - 5) == 1` (passed the **untagged** object base `dw - 5`, matching `src/xa_air_rt_w1_data.aln:627`), NO source operand overlaps `dst` in an unsafe direction, AND fuel has already been charged if `sb == 2`. (Promoted old-space/host buffers return `0` from `rt_w1d_vec_writable` and are cloned cleanly.)
  - Whenever cloning IS required, the runtime allocates a fresh clone (`rt_w1f_clone_u8v`, `rt_w1f_clone_i32v`, or new `rt_w1f_clone_i64v` in `src/xa_air_rt_w1_r5.aln`), keeping ALL tagged operands GC-rooted across allocation and deriving raw payload pointers ONLY AFTER allocation completes. Shared/frozen originals are NEVER mutated (tested via direct, closure/`apply`, and `GC64K` copying-path tests).
- **Invariant R5-3 (Zero OOB SIMD Access & Positive Per-Leaf Dispatch Witness):**
  - Every hardware leaf returns a non-zero processed count (or `1` on completion, `0` on unimplemented/stub); callers NEVER advance `done` from a zero/stub return.
  - Registration tables (`xa-x64-media-leaf-ir`, `xa-a64-media-leaf-ir`, `xa-be-wasm-media-leaf-rec`) distinguish an explicit `--wasm-no-simd` disable (returns `nil` intentionally) from an unregistered leaf name (fails closed with compiler error).
  - Tests assert positive SIMD execution witnesses on hosts supporting AVX2/SSSE3/NEON/Wasm32-SIMD128, exact scalar parity when HW dispatch is disabled, and 0 `0xFD` instructions across decoded function bodies and local types on both `wasm32-web` and `wasm32-wasi` under `--wasm-no-simd`.
- **Invariant R5-4 (Target ABI, CPUID/XGETBV Probe Reuse, & Compiler Registration):**
  - x86-64 SysV `x64-hw-leaf`: reuses `rt_media_hw_probe` (`src/xa_be_x64_leaf.aln:2273-2320`, verifying CPUID + OSXSAVE + `XGETBV(0) & 0x6 == 0x6`, setting cached flag bit `0x4` for AVX2 and `0x8` for SSSE3); passes at most 6 raw `i64` register arguments (`rdi..r9`, using stack `alloca` descriptor for >6 raw args); preserves `rbx, rbp, r12..r15`; keeps 16-byte stack alignment; executes `vzeroupper` whenever `ymm` is touched; dispatches to scalar on Windows (`xa-tgt-windows-p`).
  - AArch64 AAPCS64 `a64-media-hw`: preserves `x19..x28, x29, x30, d8..d15`, maintains 16-byte `sp` alignment, never clobbers Alien reserved registers, gates NEON on cached bit `0x4`.
  - All 5 R5 builtins are wired across `xa_comp_mac.aln` (direct + closure), `xa_comp_types.aln` (arity up to 9), `xa_air_lower_expr.aln` (`ro-upd-idx`, `ro-upd-base`), `xa_comp_caps_check.aln` (`xa-uq-ro-upd-idx`, `xa-uq-ro-upd-borrows`), `xa_comp_vecn_lin.aln`, `xa_comp_word.aln`, and `xa_air_rt_link.aln`.

## 3. Part A: Normative Contracts for the 5 R5 Builtins

### 3.1 `u8-vec-png-unfilter-row`

- **Signature:** `(u8-vec-png-unfilter-row filter bpp dst doff raw roff prev poff row-bytes) -> u8-vec` (arity 9; affine `!u8-vec` index 2 `dst`; read-only sibling borrow allowed for `prev` index 6 and `raw` index 4).
- **Tags:** `filter, bpp, doff, roff, poff, row-bytes`: i64; `dst, prev`: `u8-vec`; `raw`: `u8-vec` or `str`.
- **Wrap-Free Bounds:** `filter in 0..6` (`0`=None, `1`=Sub, `2`=Up, `3`=Avg, `4`=Paeth, `5`=FirstRowAvg `(x + (left >> 1)) & 0xFF`, `6`=FirstRowPaeth = Sub), `bpp in {1, 2, 3, 4, 6, 8}`, `doff <= dlen`, `row-bytes <= dlen - doff`, `roff <= rlen`, `row-bytes <= rlen - roff`, `poff <= plen`; and when `filter in {2, 3, 4}`: `row-bytes <= plen - poff` (`prev` is NEVER dereferenced for `filter in {0, 1, 5, 6}`). If `row-bytes == 0`, return `dst`.
- **Aliasing:** `prev_overlaps = (filter in {2, 3, 4}) && (dst == prev) && ((poff < doff && doff - poff < row-bytes) || (doff <= poff && poff - doff < row-bytes))`; `raw_bwd_overlap = (raw_is_u8v && dst == raw) && (roff < doff) && (doff - roff < row-bytes)`. Forward `roff >= doff` is safe left-to-right. Clone `dst` whenever `prev_overlaps || raw_bwd_overlap || affine == 0 || !writable(dst - 5)`.
- **Bit-Exact SIMD:** Exact RFC 2083 §6; floor average `(left + up) >> 1` (never rounding-up `pavgb`). `bpp=3` MUST emit exact **3-byte stores** (`u16` + `u8`) and read 4 bytes ONLY while `i + 4 <= row-bytes` (trailing pixel and any `row-bytes % bpp != 0` partial pixel run in scalar). `bpp=4` processes `floor(row-bytes / 4)` pixels in SIMD and trailing `row-bytes % 4` bytes in scalar. `Up` runs 32-byte AVX2 / 16-byte NEON / 16-byte Wasm32 SIMD128 `paddb`.

### 3.2 `i32-vec-vp8l-xform`

- **Signature:** `(i32-vec-vp8l-xform op dst doff prev poff px-count) -> i32-vec` (arity 6; affine `!i32-vec` index 1 `dst`; sibling read-only borrow allowed for `prev` index 3).
- **Tags:** `op, doff, poff, px-count`: i64; `dst, prev`: `i32-vec` (live LE `0xAARRGGBB` `[B, G, R, A]`, pixel-unit offsets).
- **Wrap-Free Bounds:** `op in 0..13` (`0`=SubtractGreen, `1..13`=RFC 9649 predictor modes `1..13`), `doff <= dlen`, `px-count <= dlen - doff`, `poff <= plen`. If `px-count == 0`, return `dst`. When `px-count > 0`:
  - `op in {1, 5, 6, 7, 10, 11, 12, 13}` (`reads_L`): require `doff >= 1`.
  - `op in {0, 1}`: `prev` NOT dereferenced (`prev_span = 0`).
  - `op in {4, 6}` (max `TL`): `px-count <= plen - poff` (`prev_span = px-count`).
  - `op in {2, 7, 8, 11, 12, 13}` (max `T`): `poff < plen && px-count <= plen - poff - 1` (`prev_span = px-count + 1`).
  - `op in {3, 5, 9, 10}` (max `TR`): `plen >= 2 && poff <= plen - 2 && px-count <= plen - poff - 2` (`prev_span = px-count + 2`).
- **Exact Math & Aliasing:** `L = dst[doff + i - 1]`, `TL = prev[poff + i]`, `T = prev[poff + i + 1]`, `TR = prev[poff + i + 2]`. Mode `11`: `pL = sad(T, TL)`, `pT = sad(L, TL)`, selects `L` if `pL < pT` else `T` (ties select `T`). Mode `13`: `a = (L + T) >> 1`, `clamp_u8(a + trunc_toward_zero((a - TL) / 2))`. Clone `dst` if `(prev_span > 0 && dst == prev && ((poff < doff && doff - poff < prev_span) || (doff <= poff && poff - doff < px-count))) || affine == 0 || !writable(dst - 5)`.
- **SIMD Dispatch & Spike Rule:** Modes `{0, 2, 3, 4, 8, 9}` use 4-px/8-px vector SIMD; serial modes `{1, 5, 6, 7, 10, 11, 12, 13}` use 1-px 4-channel SIMD (`xmm`/`v`/`v128`) or scalar, benchmarked in W13-A against scalar and deferred `undo-green` fusion (retaining whichever is faster).

### 3.3 `i32-vec-jpeg-idct8x8`

- **Signature:** `(i32-vec-jpeg-idct8x8 dst doff stride4 coeffs coff) -> i32-vec` (arity 5; affine `!i32-vec` index 0 `dst`; `dst`: packed 4-px-per-i32 `i32-vec`; `coeffs`: natural-order dequantized `i64-vec` `st[coff..coff+63]`).
- **Wrap-Free Bounds:** `doff <= dlen`, `dlen - doff >= 2`, `stride4 >= 2`, `stride4 <= (dlen - doff - 2) / 7`; `coff <= clen`, `64 <= clen - coff`.
- **Exact Input Domain & Provably Overflow-Free SIMD Schedule:**
  - Every coefficient `c = coeffs[coff + k]` MUST satisfy **`-2147483647 <= c <= 2147483647`** (checked BEFORE taking `abs(c)`; any `c` outside this symmetric range fails closed with `rt_prim_oob_val` so 64-bit runtime fallback and 61-bit `lib/jpeg_idct.aln` NEVER diverge).
  - **Proved L1 Narrow-Lane Threshold (`-1024 <= c <= 1024`):** In Loeffler Pass 1 (`lib/jpeg_idct.aln:72-95`), max L1 row sum is `61,214 / 2,048`; when all 64 coefficients satisfy `-1024 <= c <= 1024`, every Pass-1 output satisfies `|w_r| <= (1024 * 61214 + 1024) >> 11 = 30,607 <= 32,767` (strictly inside signed `int16`).
  - **Pass-2 Widening Rule (Zero 16-Bit Pre-Add Overflow):** Because `|w_r| <= 30,607`, the SIMD Pass-2 kernel MUST either (a) use direct `pmaddwd` / `smull`+`saddw` / `i32x4.dot_i16x8_s` dot-product form with ZERO 16-bit pre-adds, OR (b) widen `w_r` to `int32` BEFORE any `w5 + w3` pre-add. Every Pass-2 `int32` accumulator including the `+131,072` rounding bias satisfies `|acc| + 131,072 <= 1,873,707,970 < 2^31 - 1` (strictly inside signed `int32`).
    - When all 64 satisfy `-1024 <= c <= 1024`: executes exact SSSE3/AVX2 / NEON / Wasm32 SIMD128 `libjpeg-turbo islow` 8x8 IDCT (`CONST_BITS = 13`, `PASS1_BITS = 2`, exact arithmetic `DESCALE`, `+128`, clamp `[0, 255]`, 2 `i32` stores/row).
    - When ANY `1024 < |c| <= 2147483647`: executes exact 64-bit scalar `lib/jpeg_idct.aln` Loeffler formula (0-diff with `lib/jpeg_idct.aln` on ALL accepted inputs, tested at `±1024`, `±1025`, and `±2147483647`; 0-diff with `libjpeg-turbo 3.1.0` where `range_limit` does not wrap).
- **Caller Adapter:** Baseline (`jpeg_scan.aln:274`) populates `st[16..79]` and keeps DC-only/sparse-4x4 shortcuts in scalar; progressive (`jpeg_scan.aln:1323-1391`) unpacks into `st[16..79]` (zeroing stale slots via `written-slot` cleanup before calling `i32-vec-jpeg-idct8x8` for non-DC/non-sparse blocks).

### 3.4 `i64-vec-jpeg-fdct8x8`

- **Signature:** `(i64-vec-jpeg-fdct8x8 ws coff src soff stride quant qoff) -> i64-vec` (arity 7; affine `!i64-vec` index 0 `ws`; `src`: `u8-vec`; `quant`: `i64-vec` of 64 natural-order raw quantizers `1..255`).
- **Wrap-Free Bounds & Aliasing:** `wlen >= 1`, `coff >= 1`, `coff <= wlen`, `64 <= wlen - coff`; `soff <= slen`, `slen - soff >= 8`, `stride >= 8`, `stride <= (slen - soff - 8) / 7`; `qoff <= qlen`, `64 <= qlen - qoff`; every `quant[qoff + k]` in `1..255` (fails closed otherwise). Clone `ws` if `(ws == quant && (qoff == 0 || (qoff < coff && coff - qoff < 64) || (coff <= qoff && qoff - coff < 64))) || affine == 0 || !writable(ws - 5)`.
- **Exact Semantics & Workspace Contract:** Runs exact IJG `jpeg_fdct_islow` (`u8 - 128`, Pass 2 scaled by `8`) using private stack scratch (never exposing Pass-1 scratch into `ws`), quantizes with `sign(v) * (((abs(v) + (q << 2)) >> 3) / q)` (bit-exact with `lib/jpeg_fdct.aln:351-359` for all `q in 1..255`), writes zigzag-ordered quantized values into `ws[coff..coff+63]`, writes `last-nz` in `0..63` into `ws[0]`, and **leaves ALL words of `ws` outside `{0} U [coff, coff+64)` completely unchanged** (pinned by a whole-`ws` hash parity test between scalar and SIMD). Caller builds the 64-word raw `quant` `i64-vec` once per DQT table in `lib/jpeg_enc.aln`.

### 3.5 `u8-vec-vp8-lpf`

- **Signature:** `(u8-vec-vp8-lpf mode dst doff stride count blim-lim-hev) -> u8-vec` (arity 6; affine `!u8-vec` index 1 `dst`; `mode in 0..3`: `0`=normal MB H, `1`=normal MB V, `2`=normal inner H, `3`=normal inner V; `count in {8, 16}`; `blim-lim-hev = (blim << 16) | (lim << 8) | hev`).
- **Exact Thresholds (RFC 6386 §15.2-15.3 & `lib/webp_vp8_loop.aln:216-232,317-375`):** `blim in 0..193` (inner passes `E = 2*lvl + ilim`, MB passes `E_mb = 2*(lvl + 2) + ilim`), `lim in 0..63`, `hev in 0..2`, `blim-lim-hev == (blim << 16) | (lim << 8) | hev`. Filter mask checks `4*|p0 - q0| + |p1 - q1| <= 2*blim + 1` AND all 6 interior differences `<= lim` (double-failure case `p=[120,120,120,100], q=[104,124,124,124], blim=20, lim=10` retained as a regression test).
- **Wrap-Free Bounds (`doff <= dlen` checked BEFORE subtraction + row-local column guards for BOTH H and V):**
  - Horizontal (`mode in {0, 2}`): `doff <= dlen`, `stride >= count`, `stride <= dlen / 4`, `doff >= 4 * stride`, `dlen - doff >= count`, `3 * stride <= dlen - doff - count`, AND `(doff % stride) <= stride - count`.
  - Vertical (`mode in {1, 3}`): `doff <= dlen`, `dlen >= 8`, `stride >= 8`, `stride <= (dlen - 4) / (count - 1)`, `doff >= 4`, `dlen - doff >= 4`, `(count - 1) * stride <= dlen - doff - 4`, AND `col = doff % stride; 4 <= col && col <= stride - 4`.
- **Distinct Width Kernels:** Separate 16-byte (`count == 16`) and 8-byte (`count == 8`) horizontal SIMD paths and 8x8 transpose vertical paths writing ONLY modified columns (`p2..q2` for MB, `p1..q1` for inner, `p0..q0` on HEV, never rewriting `p3`/`q3`). Simple filter stays in scalar for Y-only mode.

## 4. Part B: JPEG `1/2`, `1/4`, `1/8` IDCT Thumbnails & Native Mobile SDK Parity

### 4.1 Scaled JPEG Thumbnail Geometry & Decode (`lib/jpeg_thumb_geom.aln`, `lib/jpeg_idct.aln`, `lib/jpeg.aln`, `lib/media_tile.aln`)

- **`lib/jpeg_thumb_geom.aln`** (pure, zero non-core imports, extracted to Lean 4 for P20 & shared by `lib/jpeg.aln` and `lib/media_tile.aln`):
  - `jpeg-scale-ok? ((scale i64)) -> bool`: `scale in {1, 2, 4, 8}`.
  - `jpeg-scaled-dim ((dim i64) (scale i64)) -> i64`: `(/ (+ dim (- scale 1)) scale)` for `1 <= dim <= 65535`.
  - `jpeg-thumb-fit-dims ((disp-w i64) (disp-h i64) (max-w i64) (max-h i64)) -> (list i64)`: integer aspect-preserving, no-upscale target `(tw, th)` in displayed coordinates clamped to `>= 1`.
  - `jpeg-choose-scale ((stored-w i64) (stored-h i64) (orient i64) (auto-orient bool) (max-w i64) (max-h i64)) -> i64`: returns `1` if any dim `<= 0`; swaps `(stored-w, stored-h)` when `auto-orient && orient in 5..8`; computes `(tw, th) = jpeg-thumb-fit-dims(disp-w, disp-h, max-w, max-h)`; returns largest `s in {8, 4, 2, 1}` satisfying `scaled(disp-w, s) >= tw && scaled(disp-h, s) >= th` (defaulting to `1`).
  - `tile-jpeg-scratch-bytes ((iw i64) (max-v i64)) -> i64` and `tile-prog-work-ok? ((iw i64) (max-v i64) (total-blocks i64) (nf i64) (mwb i64)) -> bool`: shared pure admission ledger so BOTH `lib/jpeg.aln` (`jpeg-decode-scaled`) and `lib/media_tile.aln` (`media-decode-region`) call the exact same Lean-proved predicate with zero banned imports in the 14-root decode closure.
- **Explicit Fast-Layout Allowlist & Clean Decode-Only Separation:**
  - **Allowlisted fast IDCT-scaled layouts (`0-diff` parity vs `libjpeg-turbo 3.1.0 djpeg -scale 1/2, 1/4, 1/8`):** Six exact layouts: (1) `gray` (`nf == 1`), (2) `4:4:4` (`nf == 3`, all `h_i == 1 && v_i == 1`), (3) `4:2:0` (`nf == 3`, comp 0 `h=2,v=2`, comp 1 & 2 `h=1,v=1`), (4) `4:2:2` (`h=2,v=1`), (5) `4:4:0` (`h=1,v=2`), and (6) `4:1:1` (`h=4,v=1`). Exact IJG `jidctred.c` `4x4`, `2x2`, and `1x1` (`clamp_u8(128 + ((dc + 4) >> 3))`, arithmetic shift) scalar references live in `lib/jpeg_idct.aln` and `lib/jpeg_thumb.aln`.
  - **Every layout outside that explicit allowlist (including `4x4/1x1`, `(2x2, 2x2, 1x1)`, CMYK, etc.):** `jpeg/jpeg-decode-scaled` decodes at **`effective_scale = 1`** and returns the full-resolution `img/Image` (ZERO import of `lib/media_resize.aln` in `lib/jpeg.aln`). All residual resizing happens strictly in `lib/media_tile.aln` (`media-decode-thumbnail`), which is outside the 14-root decode closure, via `media_resize/resize-frame` with `(ResizeBilinear)` (`lib/media_resize.aln:19-20, 851-854`).
- **Composed Per-Phase Thumbnail Memory & Work Admission (using the ACTUAL selected route):**
  - `jpeg/jpeg-decode-scaled ((data str) (scale i64) (lim img/ImageLimits)) -> (res/Result img/Image str)`: inspects header layout to determine `eff_scale` (`scale` if in allowlist else `1`), checks stored header dims `<= 65535`, checks `(eff_w, eff_h)` output bytes `<= lim.max-bytes`, and for `SOF2` progressive calls `tile-prog-work-ok?(iw, max-v, total-blocks, nf, lim.max-bytes)` BEFORE allocating coefficient planes.
  - `media_tile/media-decode-thumbnail ((data str) (max-w i64) (max-h i64) (auto-orient bool) (lim TileLimits)) -> (res/Result mf/Frame str)`:
    - Computes target `(tw, th)` and checks `final_bytes = tw * th * ch <= lim.max-roi-bytes` up front.
    - **Actual-route decode peak + concurrent orient + resize (including tap tables) `<= lim.max-working-bytes`:**
      - JPEG: determines `eff_scale` from header layout (`jpeg-choose-scale` if allowlisted else `1`), computes `(eff_w, eff_h)`, and reserves `decode_peak` (`SOF0`/`SOF1`: `tile-jpeg-scratch-bytes(eff_w, max-v) + eff_w * eff_h * ch`; `SOF2`: `tile-prog-work-ok?` peak + `eff_w * eff_h * ch`) + concurrent `orient_copy` (`eff_w * eff_h * ch` if `auto-orient && orient != 1`) + `media_resize` full admission result (output + band scratch + tap tables) `<= lim.max-working-bytes`. (At default `16 MiB` `max-working-bytes`, a 12MP `SOF2` JPEG whose coefficient plane is `~35.5 MiB` returns typed `Err` before allocation unless `max-working-bytes >= 40 MiB`.)
      - PNG: uses live `media_decode_core/png-admit-budget-with` (`pngbudget-working-bytes`, covering joined IDAT, inflate capacity, chunk metadata, reconstruction, and normalization) + concurrent `orient_copy` + full `media_resize` admission `<= lim.max-working-bytes`.
      - WebP (`VP8 ` / `VP8L`): uses full VP8 (`tile-vp8-work-ok?(mb_w, mb_h, ...)` + `4 * w * h` RGBA) or VP8L (`tile-vp8l-work-ok?` + `4 * w * h` RGBA) + concurrent `orient_copy` + full `media_resize` admission `<= lim.max-working-bytes`.
    - Debits ONE composed work budget across decode + orient + resize against `lim.max-work`.

### 4.2 Native C11, Swift, Kotlin/JNI & Raw Wasm32 Contracts

- **C11 (`ext/media_mobile/core/amm_core.h`, `amm_core.c`):**
  - Keeps `AMM_ABI_VERSION_CURRENT == 1`, all existing struct layouts, error codes `0..9` (`AMM_ERR_SHUTDOWN = 9`), and Wave 11/12 symbols untouched.
  - Adds ONE additive symbol following the exact live step order of `amm_decode_region` (`ext/media_mobile/core/amm_core.c:243-276, 1102-1193`, `lib/media_ffi_full_native.aln:473-499`):
    - `AmmError amm_decode_thumbnail(const uint8_t *data, size_t len, uint32_t max_w, uint32_t max_h, const AmmLimits *limits, AmmImage *out);`
  - **Exact Step Order & `TileLimits` Mapping:**
    1. Validate `out != NULL && out->struct_size == sizeof(AmmImage) && out->data == NULL` -> else `AMM_ERR_INVALID_ARG` (preserves `out` untouched).
    2. Under `AMM_PROFILE=0`: leave valid `out` untouched and return `AMM_ERR_PROFILE_DISABLED` immediately.
    3. Under `AMM_PROFILE=1`: check `max_w > 0 && max_h > 0 && max_w <= 65535 && max_h <= 65535` + overlap checks (`data`/`out`, `limits`/`out`) -> else `AMM_ERR_INVALID_ARG` (pre-submit, `out` untouched).
    4. Call live `amm_load_and_pack_limits(limits, ...)` (validating `struct_size == sizeof(AmmLimits)`, `auto_orient <= 1`, U60 caps; NULL loads `amm_limits_default()`).
    5. Check `data != NULL && len > 0 && len <= AMM_MAX_SPAN_BYTES (256 MiB)` -> else `AMM_ERR_INVALID_ARG`; check `len <= min(max_input_bytes, 64 MiB)` -> else `AMM_ERR_LIMIT_EXCEEDED` (pre-submit, `out` untouched).
    6. Submit via `amm_submit` (checks `AMM_ERR_SHUTDOWN`). On any post-submit failure, reset `out` via `amm_image_init(out)` (zero leaks); on success transfer ownership to `out` (freed via `amm_image_free`) and populate `out->orientation` and `out->orientation_applied`.
    7. Exact worker `TileLimits` mapping (matching `lib/media_ffi_full_native.aln:488-496` verbatim, passing `auto_orient` separately into `media-decode-thumbnail`): `max-input-bytes = eff_in`, `max-w = min(packed.max_w, 32768)` (so C11 SDK sources `> 32,768` on a side are rejected by `TileLimits`), `max-h = min(packed.max_h, 32768)`, `max-pixels = min(packed.max_pixels, 67108864)`, `max-roi-bytes = min(packed.max_bytes, packed.max_output_bytes, 67108864)`, `max-working-bytes = 16777216` (`16 MiB`), `max-work = 536870912`, `validate-tail = nil`, and separate `(auto-orient bool)` argument `(= eff_limits.auto_orient 1)`.
- **Swift & Kotlin/JNI:** Expose `decodeThumbnail` alongside Wave 12 `probe`, `decodeRegion`, `extractMeta` (W13 wrappers require the W13 C library).
- **Raw Wasm32 (`lib/media_ffi_full_wasm.aln`, `ext/media_mobile/web/index.mjs`):**
  - `alien_media_decode.wasm` stays at exact **0 imports / 20 exports**.
  - Raw Wasm32 export (26th export in W13 full bundle, matching `amm_wasm_decode_region` at `lib/media_ffi_full_wasm.aln:70-75, 564-654` & `_callGuarded` at `ext/media_mobile/web/index.mjs:370` verbatim):
    - `amm_wasm_decode_thumbnail(in_ptr c-ptr/i32, in_len i64, max_w i64, max_h i64, flags i64, out_ptr c-ptr/i32, out_cap i64, out_meta8_ptr c-ptr/i32) -> i64`
    - `flags`: bit 0 (`1`) = `auto_orient`; checked AFTER span validation (along with `max_w`/`max_h` in `1..65535`), returning `-AMM_ERR_INVALID_ARG` (`-1`) with zeroed `out_meta8_ptr` if `flags & ~1 != 0` or dims invalid.
    - `out_meta8_ptr` (32 bytes, 8 LE `u32` words): `[w, h, ch, pixelFormat, orient, orient_applied, required_bytes, 0]` (`required_bytes` at byte offset `24`).
    - **Exact Preflight Precedence, Return Codes & Write Contract:**
      1. **Arithmetically invalid/negative/overlapping spans or `in_len > 256 MiB` (`AMM_MAX_SPAN_BYTES`) preflight:** returns **`-1`** writing **0 bytes** to BOTH `out_ptr` AND `out_meta8_ptr`.
      2. **Arithmetically valid span beyond current Wasm linear memory (`check-span-live!`):** traps cleanly through the **`0` trap sentinel** (matching `amm_wasm_decode_region` verbatim, poisoning the JS wrapper via `_callGuarded`).
      3. **Post-span `in_len > 64 MiB`:** returns **`-3`** (`-AMM_ERR_LIMIT_EXCEEDED`), writes `0` bytes to `out_ptr`, and zeroes `out_meta8_ptr` (`required_bytes == 0`, distinguishing input-limit from output-cap retry).
      4. **Post-span invalid `flags`/`max_w`/`max_h` or decode/budget error (`-1..-9`):** writes `0` bytes to `out_ptr` and zeroes `out_meta8_ptr`.
      5. **`out_cap < required_bytes`:** returns **`-3`** (`-AMM_ERR_LIMIT_EXCEEDED`), writes `0` bytes to `out_ptr`, and writes full 8-word header with `required_bytes > 0` at `+24` into `out_meta8_ptr` for JS one-shot retry.
      6. **Success:** returns **`+1`** (`0` is reserved strictly as the trap sentinel), writes pixels into `out_ptr[0..required_bytes)` and full 8-word header into `out_meta8_ptr`.
  - `ext/media_mobile/web/index.mjs` accepts exact **20-export** decode, legacy **25-export** Wave 12 full, and **26-export** Wave 13 full manifests (old exact-25 loaders reject new 26-export modules; updated W13 loader loads all three cleanly and throws `AMM_ERR_PROFILE_DISABLED` on `decodeThumbnail` for 20-export and 25-export modules).

## 5. Part C: Tiled Progressive JPEG (`SOF2`) & WebP Region Decode + Lean 4 Proofs P20..P21

### 5.1 Progressive JPEG (`SOF2`) Region Decode (`lib/media_tile.aln`, `lib/jpeg_thumb_geom.aln`)

- Reuses `lib/jpeg.aln`'s full marker/scan engine through `EOI` via a dedicated **region/scaled SOF admission helper** (preserving per-component `media_geom/jpeg-comp-words` caps WITHOUT charging full-resolution output bytes on region/scaled calls).
- **Audited Peak Ledger (`tile-prog-work-ok?` in `lib/jpeg_thumb_geom.aln`):** Accounts for BOTH live packed planes (`128 B/block + 16 B/plane`) AND live per-component `i32` DC staging buffers (`4 B/block`, `lib/jpeg.aln:575-597`) -> **`132 B/block`** + `16 * nf` + `tile-jpeg-scratch-bytes(iw, max-v)` (`<= max-working-bytes`, checked in wrap-free division form BEFORE allocating any coefficient plane).
  - Example: 12MP (`4000x3000`) 4:2:0 has `282,000` padded blocks (`37,224,048 B` = `~35.5 MiB` coeff + DC staging) + `~1.30 MiB` single-MCU-row strip scratch = `~36.8 MiB <= 64 MiB` cap (admitted cleanly when `max-working-bytes >= 40 MiB`, rejected BEFORE allocation at default `16 MiB`).
- **Bounded Serial Strip Schedule:** Renders ROI `[x0, x1) x [y0, y1)` strictly **one MCU row at a time** (reusing one `tile-jpeg-scratch-bytes(iw, max-v)` strip buffer across rows), applying `±1` chroma block row halo and global coordinates; charges scan + render work under `TileLimits.max-work`.

### 5.2 WebP Region Decode (`VP8 ` & `VP8L`) (`lib/media_tile.aln`, `lib/media_tile_geom.aln`)

- **VP8 Lossy Bounded Prefix Region (`VP8 `):**
  - Exact finalized exclusive frontier `tile-vp8-mb-end(h, y1) = min(mb_h, (y1 + 22) / 16)` covering luma 6-tap filter + fancy 4:2:0 vertical chroma taps (`y1 = 9 -> 1`, `y1 = 10 -> 2`), tied directly to raster-order reconstruction (`0 .. mb_end - 1` unfiltered) -> raster-order loop filter (`0 .. mb_end - 1`) -> crop YUV->RGBA (`[y0, y1) x [x0, x1)`).
  - **Audited Peak Ledger (`tile-vp8-work-ok?` in `lib/media_tile_geom.aln`):** Covers `mb_w * mb_end * 388` (prefix Y/U/V + `lf-meta`) + row-width state (`p0-bytes = 88 + 192*mb_w`, `2*mb_w`, `3728 B`, `208*mb_w` fancy upsample scratch -> `408 * mb_w + 65536`): `mb_w * (mb_end * 388 + 408) + 65536 <= max-working-bytes` (wrap-free division form).
  - **Bounded `validate-tail=true` State:** RIFF + partition checks run unconditionally; when `validate-tail == true`, remaining macroblock rows `mb_end .. mb_h - 1` are entropy-validated in-place reusing the already-reserved `p0-bytes` row state and `3,728 B` `mb-ws` (allocating **0** extra pixel-plane bytes) and debiting `lim.max-work` BEFORE each tail MB row; when `false`, prefix-only validation. `VP8X+ALPH` and animated WebP return typed `Err`.
- **VP8L Lossless Bounded Region (`VP8L`):**
  - **Audited Peak Ledger (`tile-vp8l-work-ok?` in `lib/media_tile_geom.aln`):** Accounts explicitly for:
    - Main ARGB `4 * w * h` + `(if may-unbundle then 4 * w * h else 0)` (`unbundle-expand!` second copy).
    - Exact ceiling-rounded subimages `12 * ((w + 3) / 4) * ((h + 3) / 4)` (two spatial transform subimages + one entropy-group subimage, exact even for `1 x 16384` skinny strips).
    - Overall **`655,360 B` (`640 KiB`)** fixed metadata & table reserve, enforced by adding an explicit `max-groups` parameter to `tr/decode-transforms-for-rgba-budget` (keeping default `4096` for existing full-decode callers; passing `max-groups = 512` and `rem-lut = 65,536` from `media_tile`):
      - `<= 512` `FlatGroup` records (18-word struct + header + 5 vector headers + outer container `<= 320 B/group` = `<= 160 KiB`)
      - `rem-lut <= 65,536` `i32-vec` entries (`<= 256 KiB`)
      - Retained per-image color caches packed in up to 4 live ARGB vectors (main + 2 spatial transforms + entropy subimage, `<= 8 KiB` each = `<= 32 KiB`)
      - Huffman build scratch, palette, and trailer vectors (`<= 192 KiB` remaining headroom within `640 KiB` total; tested with both a many-singleton-group stream AND a color-cache-bearing boundary case!).
  - Uses a stride-aware crop sink over ALL `RgbaReady` variants (direct, deferred subtract-green, deferred palette, bundled palette) writing directly into `[y0, y1) x [x0, x1)` (zero full-frame RGBA allocation).

### 5.3 Lean 4 Proofs P20..P21 (`bench/verify/media/MediaProofs.lean`)

All `9` new public theorems live in `lib/jpeg_thumb_geom.aln` and `lib/media_tile_geom.aln`, directly guarding production admission/geometry call sites (`jpeg-decode-scaled` in `lib/jpeg.aln`, `media-decode-thumbnail` & `media-decode-region` in `lib/media_tile.aln`), extracted verbatim into `bench/verify/media/MediaExtracted.lean`, pinned in `MediaContract.txt`, and audited by `check-media-extraction.aln` (raising `73 -> 82` audited public theorems, `0 sorry`, `0 axiom`):

1. `p20_scale_valid`: `jpeg-scale-ok?(s) = true -> s = 1 \/ s = 2 \/ s = 4 \/ s = 8`.
2. `p20_scaled_dim_bounds`: `aIn61`, `1 <= dim <= 65535`, `jpeg-scale-ok?(s) -> 1 <= jpeg-scaled-dim(dim, s) <= dim /\ jpeg-scaled-dim(dim, 1) = dim` (intermediate non-wrap proved).
3. `p20_thumb_fit_bounds`: `aIn61`, `disp-w, disp-h, max-w, max-h in 1..65535 -> 1 <= tw <= min(disp-w, max-w) /\ 1 <= th <= min(disp-h, max-h)`.
4. `p20_choose_scale_covers_target`: `aIn61`, valid dims/orient -> `s = jpeg-choose-scale(...)` satisfies `jpeg-scale-ok?(s)` and `scaled(disp-w, s) >= tw /\ scaled(disp-h, s) >= th`.
5. `p20_choose_scale_nonpos_fallback`: `max-w <= 0 \/ max-h <= 0 -> jpeg-choose-scale(...) = 1`.
6. `p21_prog_work_ok_exact`: `aIn61`, `tile-prog-work-ok?(iw, max-v, total-blocks, nf, mwb) = true -> tile-jpeg-scratch-bytes(iw, max-v) + 16 * nf + 132 * total-blocks <= mwb` (nonzero divisor, zero 61-bit wrap).
7. `p21_vp8_mb_end_covers_luma_and_chroma_halo`: `aIn61`, `1 <= h <= 16383`, `0 <= y0 < y1 <= h`, `mb_end = tile-vp8-mb-end(h, y1) -> 1 <= mb_end <= (h + 15) / 16` AND every luma row `min(h - 1, y + 3)` and fancy-upsampled chroma row `min((h + 1) / 2 - 1, ((y + 1) / 2) + 3)` for `y in [y0, y1)` lies strictly inside decoded+filtered macroblock rows `0 .. mb_end - 1` (paired with production raster-order filter dominance check in `check-media-extraction.aln`).
8. `p21_vp8_work_ok_exact`: `aIn61`, `tile-vp8-work-ok?(mb-w, mb-end, mwb) = true -> mb-w * (mb-end * 388 + 408) + 65536 <= mwb` (nonzero divisor, zero 61-bit wrap).
9. `p21_vp8l_work_ok_exact`: `aIn61`, `tile-vp8l-work-ok?(w, h, may-unbundle, mwb) = true -> (if may-unbundle then 8 else 4) * w * h + 12 * ((w + 3) / 4) * ((h + 3) / 4) + 655360 <= mwb` (nonzero divisor, zero 61-bit wrap).

- **Non-Vacuity, Rejection & Call-Site Dominance:** Private positive + rejecting boundary witnesses (`p20_witness_ok`, `p20_witness_rej`, `p21_witness_ok`, `p21_witness_rej`) plus `9` new negative extraction, caller-bypass, AND argument-substitution self-tests (`44..52`, verifying every production guard call site in `lib/jpeg.aln` and `lib/media_tile.aln` passes live untampered arguments and cannot be bypassed).

## 6. Part D: Wasm32 Binary Size Ceilings, Reachability Audit & Verification Plan

### 6.1 Hard Non-Loosening Byte Ceilings (`--wasm-strip --wasm-compact`, `--target wasm32-web`)

- **Hard Caps Installed Starting in W13-A (never looser than Wave 12 baseline `f1f9eee70`):**
  - `alien_media_decode.wasm`: hard ceiling `<= 789,414 B` raw / `<= 302,273 B` `gzip -9n`; W13-D diet stretch goal `<= 680,000 B` raw / `<= 261,120 B` (`255 KiB`) `gzip -9n`.
  - `alien_media_full.wasm`: hard ceiling `<= 1,423,193 B` raw / `<= 553,989 B` `gzip -9n`; W13-D diet stretch goal `<= 1,220,000 B` raw / `<= 460,800 B` (`450 KiB`) `gzip -9n`.
- **Monotonic Tightening Rule:** Any ratchet update in `tests/media/wasm_parity_test.aln` computes `min(previous_ratchet, hard_ceiling, measured + slack)` independently for raw and `gzip -9n`. Missing `gzip` prints `[SKIP]` locally but CANNOT certify the compressed-size landing gate (`gzip` is required before landing).

### 6.2 Emitted-Wasm Reachability Audit & Wave Plan

- **Emitted-Wasm Reachability Audit (W13-D):** Compiles an unstripped sibling from the exact same IR/flags, verifies **ALL non-custom sections** (`Type, Import, Function, Table, Memory, Global, Export, Start, Element, Code, Data`) are byte-for-byte identical between the shipped stripped `.wasm` and its unstripped sibling (differing ONLY in the custom `name` section, and walking the shipped stripped module's own `exports + start + elem` roots directly), and asserts:
  - Concrete prohibited routines with genuine full-SDK routes (`rt_r5_fdct8x8_hw`, `rt_w1r5_jpeg_fdct8x8`, `jpeg_fdct/fdct-pass2-quant!`, `jpeg_enc/jpeg-encode-opts`, `media_tile/media-decode-region`, `media_meta/media-extract-meta`) are **unreachable** in `alien_media_decode.wasm` and **positively reachable** in `alien_media_full.wasm`. (Library-only `webp_anim_enc` continues to be enforced by the 14-root import-closure audit.)
  - Negative self-tests: (1) inserting a live **call** to a forbidden routine from a decode root fails closed; (2) mutating an export/root section while keeping code-section bytes identical fails the non-custom-section binding check.
- **Wave Sequence & Named Gates:**
  - **W13-A:** R5 SIMD leaves (`src/xa_air_rt_w1_r5.aln`, `src/xa_be_{x64,a64,wasm}_r5_leaf.aln`), compiler registration, `COMPILER_MODULES` + 5 parity sites, VP8L SIMD-vs-fusion spike, hard Wasm caps installed. Gates: `make templates-check`, `make compiler` Stage-2 == Stage-3 fixed point, `./build/alien-test --only 0`, per-leaf positive SIMD dispatch witness + forced-scalar + `--wasm-no-simd` 0-`0xFD` walker (`wasm32-web` & `wasm32-wasi`) + `map`-as-`i64-vec` / `±1024,±1025,±2147483647` IDCT / whole-`ws` FDCT / `2E+1,2E+2` LPF / `sb==2` 1080p fuel-bound / `2^60-1` / `GC64K` copying-path tests.
  - **W13-B:** `lib/jpeg_thumb_geom.aln`, `jidctred` `4x4`/`2x2`/`1x1`, `jpeg-decode-scaled` (zero `media_resize` import), `media-decode-thumbnail` (`(ResizeBilinear)`), C11 `amm_decode_thumbnail` (`AmmError`), Swift/Kotlin/JNI/Web (`20`/`25`/`26` allowlists, `+1` success, `0` linear-memory trap, exact 8-word `out_meta8_ptr`, `-3` retry vs input-limit). Gates: `djpeg -scale 1/2, 1/4, 1/8` matrix (`4:2:0`/`4:4:4`/`gray`/odd + `4:2:2` & `4x4/1x1` fallback + 8 EXIF orientations), composed PNG & `4:2:2` exact-budget tests, C11/Swift/Kotlin/Web contract tests (incl. invalid-span no-write, linear-memory trap, `256 MiB` vs `64 MiB` input, post-span `flags`), live Apple Silicon `XCFramework` + `swift test` via `ek` (`AMM_TEST_PROFILE=full` and `decode`), Android 15 16 KiB JNI + Valgrind 0-leak smoke tests.
  - **W13-C:** Tiled `SOF2` + `VP8` + `VP8L` region decode + Lean 4 proofs P20..P21 (`73 -> 82` audited public theorems, `43 -> 52` extraction/dominance/arg-substitution self-tests). Gates: `VERIFY_JOBS=1 make verify-media`, `MEDIA_TIER=fast make test-media` (exact-limit / limit-1, 12MP `SOF2` at 40 MiB & rejected at 16 MiB, wide shallow VP8 `mb_w=1024` with `validate-tail=true` and below-crop corruption, skinny `1x16384` VP8L, many-singleton-group `max-groups` cap, color-cache-bearing boundary case).
  - **W13-D:** Wasm32 diet + non-custom-section-bound emitted-Wasm reachability audit + whole-stack 3-provider adversarial maturation audit + live `gh-pages` `/media/` deployment verified on iOS Simulator Mobile Safari + fresh 23-row `alien-media-bench/3` PLUS matched thumbnail benchmark cells (latency & peak scratch per scale `1/2`, `1/4`, `1/8`, baseline vs progressive, scaled-decode vs end-to-end orient+resize) + SVGs + docs refresh.
