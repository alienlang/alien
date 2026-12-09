# Alien Mobile Media: Wave 4A Addendum (Shared `deflate` Flat-Path Inflate & Checksum Speedup)

- **Status:** Draft v2.0 (for AlienBrowser maintainer co-sign and 3-way adversarial design review)
- **Parent design:** [`docs/ALIEN-MOBILE-MEDIA-DESIGN.md`](ALIEN-MOBILE-MEDIA-DESIGN.md) (Sections 4.3, 6.4, 7.2, 10.2 W4, 11, 13)
- **Target module:** [`lib/deflate.aln`](../lib/deflate.aln) (`--caps none --strict-types`)
- **Direct downstream importers (`lib/`):** `lib/png_zlib.aln`, `lib/png_enc.aln`, `lib/inflate_stream.aln`, `lib/archive.aln`, `lib/binfmt.aln`, `lib/browser/{aml_bin,aml_bin_enc,decode,net,net_live,storage}.aln`, `lib/dw/format.aln`, `lib/git_{obj,pack}.aln`, `lib/http2_frame.aln`, `lib/parquet_pages.aln`, `lib/pdf_filter.aln`, `lib/web/{aln_rpc,compress_core,compress_req,compress_static,compress_stream,compress_stream_io,mw}.aln`, `lib/xz_wire.aln`

## 1. Motivation, Scope Split, and Baseline Measurements

### 1.1 Split of Parent Wave 4 into Wave 4A and Wave 4B

The parent design ([`ALIEN-MOBILE-MEDIA-DESIGN.md`](ALIEN-MOBILE-MEDIA-DESIGN.md), Sections 4.3, 6.4, and 10.2 W4) specifies shared `deflate` inflate work toward the PNG decode goal **G1** (beating libpng on every scored PNG workload), including an incremental/resumable streaming interface with a separate 32 KiB filtered history (gated on a `>= 10%` 12 MP speedup with zero regressions on smaller images).

This addendum explicitly splits Wave 4 into two verified stages so all 22+ `lib/deflate.aln` consumers immediately receive zero-API-change inflate and checksum wins without blocking on a streaming API redesign:

- **Wave 4A (this addendum):** zero-API-change flat-path `lib/deflate.aln` inflate and R2/R3 hardware-checksum optimization, authorized for Mobile Media authorship by the coordination channel and gated on AlienBrowser maintainer co-sign plus unanimous 3-way adversarial review.
- **Wave 4B (deferred future addendum):** incremental/resumable streaming inflate cursor with a separate 32 KiB sliding history per parent Section 4.3 (retaining its `>= 10%` 12 MP adoption threshold, final Adler-32 validation before success, and zero-regression gate on smaller images).

Per parent Section 10.2 W4 and Section 11, the parent G1 target on every scored PNG workload and its honest fallback rule remain unchanged: any remaining PNG decode gap vs libpng after Wave 4A is reported candidly with measured numbers and forwarded to compiler/runtime owners or Wave 4B.

### 1.2 Baseline Breakdown on `main` (`44ec3c1ab`)

On `main` (`44ec3c1ab`), `lib/png_zlib.aln` delegates PNG IDAT decompression directly to `deflate/zlib-decompress-limit` whenever **both** the combined IDAT payload and expected scanline output are at most 64 MiB ([`lib/png_zlib.aln`](../lib/png_zlib.aln#L573)). Measured with `bench/media/alien_arm.aln png-stages` and `dec-png` pinned to CPU 4 (`-O2`, 5 samples on shared Linux x86-64 devbox), `inflate` accounts for **48.2% to 64.6%** of whole-file PNG decode time:

- `photo1080_rgb8.png` (1920x1080 RGB8, 2.75 MiB IDAT -> 6.22 MiB scanlines): whole PNG median 54.8 ms vs libpng 43.5 ms (1.26x); `png-stages` `inflate` median 35.4 ms (64.6%).
- `sticker1024_rgba8.png` (1024x1024 RGBA8, 1.67 MiB IDAT -> 4.20 MiB scanlines): whole PNG median 29.9 ms vs libpng 23.6 ms (1.27x); `png-stages` `inflate` median 19.2 ms (64.2%).
- `gray1080_g8.png` (1920x1080 Gray8, 0.98 MiB IDAT -> 2.07 MiB scanlines): whole PNG median 22.6 ms vs libpng 22.5 ms (1.00x); `png-stages` `inflate` median 10.9 ms (48.2%).
- `ui840_pal8.png` (840x630 Pal8, 80 KiB IDAT -> 530 KiB scanlines): whole PNG median 4.04 ms vs libpng 2.37 ms (1.70x); `png-stages` `inflate` median 1.33 ms (32.9%).
- `photo12mp_rgb8.png` (4032x3024 RGB8, 17.14 MiB IDAT -> 36.58 MiB scanlines): whole PNG median 344.5 ms vs libpng 263.4 ms (1.31x); `png-stages` `inflate` median 215.0 ms (62.4%).

(Note: standalone `zlib-decompress-limit` timings on fresh single-shot processes in Section 5.2 differ slightly from `png-stages` resident-loop medians due to GC state and process warmup; all merge gates compare matched interleaved Before vs After binaries from the same harness invocation.)

Four concrete, self-contained bottlenecks inside `lib/deflate.aln` explain ~15% to 22% of current `zlib-decompress-limit` time:

- **Pure-Alien Adler-32 and CRC-32:** `adler32-update` runs a pure-Alien 4-byte loop (`adler-loop4`, measured 3.27 ms on `photo1080_rgb8.png` scanlines vs 0.22 ms with the landed pure R3 `adler32-update` builtin, 14.7x faster); `crc32-update` runs a pure-Alien slicing-by-4 loop plus an 8 KiB dynamic table allocation per gzip stream and an unused-elsewhere `(import archive_crc :as crc)` 8 KiB static table used once in `gz-wrap`.
- **Hardcoded 4 KiB initial `strbuf` hint in `zlib-decompress-limit` and `gzip-decompress-limit`:** `zlib-decompress-limit` delegates through `zlib-decompress-at-limit` (`init-cap = 4096`), triggering 11 to 14 doubling reallocations and `memcpy` passes on megapixel PNGs.
- **Recursive `rev-bits` and unconditional secondary-table passes in `hb-build`:** `hb-widths`, `hb-fast`, and encoder `hc-assign` invoke recursive `rev-bits` per symbol (700,000+ recursive calls across 193 dynamic blocks on `photo1080_rgb8.png`), and `hb-build` allocates and scans `roots` even when `mx <= fb` (100% of `ct` and fixed tables, and most `dt` tables).
- **Slow-path exits on secondary Huffman codes inside `inf-codes`:** 54,328 tokens on `photo1080_rgb8.png` (34,150 on `sticker1024_rgba8.png`) have 11..15-bit literal/length codes (`e0 < 0`) or 10..15-bit distance codes (`de < 0`) and exit `inf-codes` -> `exit-inf-slow` -> `inf-codes-slow` -> `enter-inf-codes` even though `inf-codes` already holds `>= 49` clean unread bits.

**Strict Wave 4A implementation scope:** edits `lib/deflate.aln` only (plus tests, committed benchmark harness, benchmark artifacts, and docs). Zero edits to `src/`, `lib/browser/`, `lib/touch/`, `lib/png*.aln`, or crypto files, and zero new `lib/` modules.

## 2. Public API, Compatibility, Memory Semantics, and Non-Goals

- **Zero API surface breakage:** every exported symbol of `lib/deflate.aln` retains its exact name, parameter types, return type, `--caps none --strict-types` purity, and error strings.
- **Exact `DeflateErr` and `InflateWork` preservation:** `gzip-decompress-single` and `zlib-decompress-budget` retain their exact `InflateWork` accounting (`data-left`, `empty-left`, `start`, `dynamic`), `DeflateErr` constructors, bounded `(imin cap (imax 64 (fx* 4 (len s))))` initial hint, and no-arena guarantee.
- **Explicit distinction between output length cap, initial reservation, and physical memory:**
  - **Output length cap (`lim = clamp-limit max-out` in `[0, 64 MiB]`):** every write in `inf-stored`, `inf-codes`, `inf-codes-slow`, and `inf-match` is checked before appending, so decoded byte length never exceeds `lim`.
  - **Initial `strbuf` reservation (`rt_b_strbuf_new`):** `rt_b_strbuf_new cap` allocates `((max(32, cap) + 32) & -8)` bytes (`src/xa_air_rt_w1_data_bytes.aln:918-950`). Wave 4A bounds speculative initial reservation independently of `lim` at `<= min(lim, max(4096, min(16 MiB, 3 * compressed_len)))` (and `4096 B` whenever header/first-block preflight detects an immediately invalid block type `BTYPE == 3`).
  - **Physical doubling capacity during growth (`rt_w1d_strbuf_reserve`):** when appended output outgrows the current builder capacity, `rt_w1d_strbuf_reserve` doubles capacity without knowing `lim` (so peak physical builder capacity can reach `< 2 * lim` on a growing valid stream, briefly holding both old and new builders during the `memcpy` resize).
  - **Returned string storage (`rt_b_strbuf_to_str`):** `rt_b_strbuf_to_str` (`src/xa_air_rt_w1_data_bytes.aln:1293-1325`) always allocates an exact-size string (`rt_str_alloc_any n`) and copies exact `n` bytes (`0` bytes of slack retained in the returned `str`, so incompressible Git/PDF streams never retain unused builder capacity).
  - **Zero and negative `max-out`:** `clamp-limit` maps negative values to `0`; empty valid streams succeed with `""` and any nonempty output fails with `"deflate: output exceeds limit"` (subject to `strbuf-new`'s 32-byte minimum builder box).
- **Non-goals:**
  - Changing encoder compression algorithms or output bitstreams (encoder `hc-assign` adopts O(1) `rev15` and `gz-wrap` adopts R2 `crc32` with byte-identical compressed output verified by gate).
  - Adding `src/` intrinsics, new `lib/` modules, or new public `deflate` exports.

## 3. Detailed Design Changes in `lib/deflate.aln`

### 3.1 W4-A: Hardware-Accelerated Checksums (R2 `crc32-ieee-str` and R3 `adler32-update`)

- **Unshadowed R3 Adler-32 bridge (proven compilation mechanism):**
  - Inside `(module deflate ...)`, the module exports its own 2-argument `adler32-update`, which shadows the 4-argument runtime builtin `adler32-update` and would fail with `Arity mismatch: deflate/adler32-update expects 2 arguments, got 4`.
  - Solution (verified live across `-O2`, `-O1`, `--acr`, `--target wasm32-web` with zero imports, `--caps none --strict-types`, `alien-fmt --check`, and multi-module diamond imports): define a private 2-line file-top bridge **before** `(module deflate ...)` in `lib/deflate.aln`:
    - `(def- deflate-rt-adler32-update ((adler i64) (s str) (off i64) (n i64)) -> i64 (adler32-update adler s off n))`
  - Inside `(module deflate ...)`, `adler32-update` reduces `adler` modulo `2^32` and canonicalizes both 16-bit halves modulo `65521`:
    - `a0 = (mod adler 4294967296)`
    - `s0 = (fxor (fxshl (fxmod (fxshr a0 16) 65521) 16) (fxmod (fxand a0 65535) 65521))`
    - `(if (fx= (len s) 0) s0 (deflate-rt-adler32-update s0 s 0 (len s)))`
  - Exact contract invariants (verified against `src/xa_air_rt_w1_fd.aln:708-738`): `rt_b_adler32_update` rejects non-canonical states (`a >= 65521` or `b >= 65521`, negative, or `>= 2^32`) BEFORE checking `count == 0`, and aborts via `rt_prim_oob` on out-of-range `(off, count)`. Canonicalizing `s0` first and passing `(0, len s)` guarantees `0 <= a, b <= 65520`, `0 <= off`, `0 <= count`, and `off + count == len s` on every call, preserving exact legacy behavior for negative seeds (for example `-1 -> 0x000e000e`), `>= 2^32` seeds, non-canonical seeds, and empty strings `""`.
  - Delete pure-Alien `adler-loop1` and `adler-loop4`.
- **R2 IEEE CRC-32 (`crc32-ieee-str`):**
  - `crc32-update` reduces `crc` via `(mod crc 4294967296)` (preserving legacy behavior for negative and `>= 2^32` seeds) and delegates directly to `(crc32-ieee-str (mod crc 4294967296) s 0 (len s))`.
  - Exact contract invariants (verified against `src/xa_air_rt_w1_fd.aln:606-630`): `rt_b_crc32_ieee_str` returns `seed & 0xffffffff` when `count == 0`, validates `0 <= off`, `0 <= count`, and `off + count <= len s` (`(len s, 0)` is valid).
  - Replace **all** pure-Alien CRC callers inside `lib/deflate.aln`:
    - `gz-fields` (`FHCRC`): `(fxand (crc32-ieee-str 0 s h (fx- p3 h)) 65535)` directly over `s[h..p3)`. `gz-header` and `gz-fields` establish `0 <= h <= p3` and `p3 + 2 <= len s` before hashing `[h, p3)`, so bounds are guaranteed and zero slice allocation occurs.
    - `gz-members` (multi-member gzip trailer): replace `(crc32-with tb o)` with `(crc32 o)`, preserving `"gzip: crc-32 mismatch"`.
    - `gzip-decompress-single` (single-member budgeted gzip trailer): replace `(crc32-with tb o)` with `(crc32 o)`, preserving `(DeflateCorrupt "gzip: invalid trailer")`.
    - `gz-wrap` (gzip encoder): replace `(crc/crc32 data)` with `(crc32 data)` (little-endian 4-byte trailer, seed 0) and remove `(import archive_crc :as crc)` (dropping its 8 KiB static slicing-by-8 table from binaries that import `deflate` without `archive_crc`).
    - Delete `crc-bits`, `crc-fill`, `crc-slice`, `crc-table`, `crc-loop1`, `crc-loop4`, and `crc32-with`, and drop the `tb` parameter from `gz-fields`, `gz-header`, and `gz-members`.
- **Sandbox and cross-target notes:**
  - On x86-64 (PCLMULQDQ / AVX2) and AArch64 (PMULL / NEON), both builtins use hardware acceleration with automatic software fallback (`ALIEN_NO_HW_MEDIA=1`).
  - On `wasm32`, both builtins dispatch to zero-import software routines (`rt_crc32_ieee_sw` with 1 KiB table, `rt_adler32_sw` with 0 static table bytes). Because `wasm32` uses a 4-unrolled 1-byte table rather than slicing-by-4, Section 5.2 records Wasm32 checksum parity and timing explicitly.
  - In sandbox mode 2, both builtins charge fuel via `rt_w1d_sb_charge` proportional to slice length (consistent with `strbuf` and other runtime primitives).

### 3.2 W4-B: Cap-Bounded, Input-Proportional Initial `strbuf` Hint

- **Helper `(def- zlib-init-hint ((src str) (offset i64) (lim i64)) -> i64)`:**
  - Native strings can reach up to `536,870,888` bytes (`src/xa_air_rt_w1_sys_io.aln:335-355`). To stay strictly overflow-proof regardless of future string-size increases, clamp the remaining compressed length to `16,777,216` **before** multiplying by `3`:
    - `rem = (imax 0 (fx- (len src) offset))`
    - `est = (imin 16777216 (fx* (imin rem 16777216) 3))`
    - `hint = (imin lim (imax 4096 est))`
  - **Header/block preflight before speculative reservation:** in `zlib-decompress-limit` (where `offset == 0`), `zlib-decompress-at-impl` already validates `len src >= 2`, `CM == 8`, `CINFO <= 7`, `FCHECK`, and `FDICT == 0` before allocating any `strbuf`. In addition, if `len src < 6` (too short for 2B header + 4B trailer) or the first DEFLATE block header has reserved `BTYPE == 3` (`(fx= (fxand (fxshr (byte src 2) 1) 3) 3)`), pass `init-cap = 4096` (actually `imin lim 4096`) instead of `hint` so obviously corrupt large-suffix inputs never trigger speculative multi-megabyte reservation!
- **`zlib-decompress-limit`:** calls `zlib-decompress-at-impl` with `hint` capped strictly at `<= min(lim, 16 MiB)` (matching existing `deflate-decompress-limit`'s 16 MiB ceiling, so Browser `net.aln`'s zlib-to-deflate fallback never reserves 64 MiB upfront and respects Wasm32's 96 MiB soak cap).
  - On 1080p/1024px PNGs whose compression ratio is `<= 3:1` (`photo1080_rgb8.png`, `sticker1024_rgba8.png`, `gray1080_g8.png` with `lim == expected <= 16 MiB`), `hint` equals `expected` (0 doubling reallocations); when compression ratio exceeds `3:1` (or for 12 MP `36.58 MiB` output starting at `16 MiB`), at most 1 to 2 doubling steps occur (down from 11 to 14).
  - On the existing `tests/deflate_bomb_time.aln` 100 MiB bomb (`max-out = 65,536 B`), `hint = 65,536 B`; on a 100 MiB bomb with `max-out = 16 MiB` and ~100 KiB compressed payload, `hint = ~300 KiB`.
- **`zlib-decompress-at-limit` and `zlib-decompress-at-ctx`:** keep their existing fixed `4096` and `65536` hints unchanged (safe for large containers such as Git packfiles and PDFs).
- **`gzip-decompress-limit`:** key the first-member speculative hint strictly on **`(fx= h 0)`** (NEVER `k == 0`, because `gz-members` keeps `k == 0` across empty members whereas every member after the first has `h >= 18`!).
  - When `(fx= h 0)` and `q <= len src` and `(and (fx< q (len src)) (not (fx= (fxand (fxshr (byte src q) 1) 3) 3)))`, pass `(zlib-init-hint src q lim)` (capped at `<= min(lim, 16 MiB)`); for every subsequent member (`h > 0`), pass `4096`.
  - This eliminates the `O(N^2)` allocation churn hazard on streams with thousands of leading empty gzip members.
- **`gzip-decompress-single` and `zlib-decompress-budget`:** keep `inflate-budget`'s exact existing `(imin cap (imax 64 (fx* 4 (len s))))` sizing and no-arena behavior unchanged.

### 3.3 W4-C: O(1) SWAR Bit Reversal and Flat-Table Fast Path in `hb-build`

- **O(1) SWAR `rev-bits` (`rev15`):**
  - Replace recursive `(rev-bits x k acc)` with branchless 4-step 16-bit SWAR reversal `(rev15 x k)` returning `(fxshr d (fx- 16 k))` using masks `21845` (`0x5555`), `13107` (`0x3333`), `3855` (`0x0F0F`), and `255` (`0x00FF`).
  - Verified exhaustively across all `65,535` canonical `(code, k)` pairs for `k in 0..15` (`0 <= code < 2^k`) to equal recursive `rev-bits` bit for bit.
  - All three live call sites in `lib/deflate.aln` (`hb-widths`, `hb-fast`, and encoder `hc-assign` at line 1015) operate exclusively on `k in 1..15` (`hb-widths` skips `l <= fb`, `hb-fast` skips `l == 0`, and encoder `hc-assign` skips `l == 0` on bounded trees from `huff-lens` or fixed tables). Byte-identical encoder output is verified by gate in Section 5.1.
- **Flat-table fast path in `hb-build`:**
  - Keep exact Kraft check (`hb-left`), incomplete-tree rules (`mx <= 1` for kinds 0/1, strict complete for kind 2), and error messages **before** dispatch.
  - When `(fx<= mx fb)` (100% of `ct` and fixed tables, most `dt` tables, and `mx == 0` / `mx == 1`): skip `hb-widths`, `hb-size`, and `hb-links` completely and pass `(i32-vec-make f 0)` directly into `hb-fast` (avoiding duplicating `hb-fast` while saving three full passes and two vector allocations; unused slots remain `0` = invalid, matching the existing table bit for bit).
  - When `(fx> mx fb)`: run the existing `hb-widths` -> `hb-size` -> `hb-links` -> `hb-fast` two-level path.

### 3.4 W4-D: Bounded In-Loop Secondary Huffman Lookup in `inf-codes`

Inside `inf-codes`, entry requires `(and (fx<= bp lim-bits) (fx<= (fx+ olen 258) lim))` where `lim-bits = (fxshl (fx- n 7) 3)`. At `bp == lim-bits`, `bp` is byte-aligned at `n - 7` so `bytes-u56-at` loads `src[n-7..n-1]` (56 clean bits). For any `bp < lim-bits`, shifting right by `(bp & 7) <= 7` leaves **at least 49 clean unread bits** in `b`. When `bp == lim-bits + 1` or `olen + 258 > lim`, the entry guard immediately hands off to `exit-inf-slow` without loading `src` or returning an error.

Wave 4A adds two bounded in-loop secondary lookups:

1. **Secondary distance lookup in the primary-length match branch (`e0 >= 4112` and `sym in 257..285`):**
   - Primary litlen length `ll <= 10` and length extra bits `lx <= 5`, so `lu = ll + lx <= 15`.
   - `b1 = (fxshr b lu)` holds **at least `49 - 15 = 34` clean unread bits**.
   - Read `rd = (i32-vec-ref dt (fxand b1 511))`; if `(fx< rd 0)`, resolve `de = (hd-sub dt rd (fxshr b1 9))`, else `de = rd`.
   - Secondary distance length `dl <= 15` and extra bits `dx <= 13`, so `du = dl + dx <= 28 <= 34`.
   - Maximum total bits consumed in one iteration is `10 + 5 + 15 + 13 = 43 <= 49` (6 bits of guaranteed unread headroom inside the single `bytes-u56-at` load).
   - Validation matches `inf-match`: require `(and (fx> de 0) (fx<= (fxand (fxshr de 4) 31) 29))`. If `dist > olen`, return `(inf-fail "deflate: invalid distance too far back")` (preserving `dist > olen` precedence over output-limit checks, and note `olen + 258 <= lim` already guarantees no output-limit error here). Otherwise push `(strbuf-push-backref! out dist ln)` and recurse in `inf-codes`. Any invalid `de == 0` or reserved distance `ds in 30..31` (reachable in fixed primary tables; dynamic `inf-dyn` already caps `ndist <= 30`) falls back to `exit-inf-slow` at the original `bp` with zero writes.
2. **Secondary literal lookup (`e0 < 0`):**
   - Resolve `es = (hd-sub lt e0 (fxshr b 10))`. Secondary code length is `11..15 <= 49` bits.
   - If `(and (fx> es 0) (fx< es 4096))` (valid literal `0..255`), emit 1 byte via `(strbuf-push-byte! out (fxshr es 4))`, advance **both** `bp` by `(fxand es 15)` and `olen` by `1` while carrying `cx` unchanged, and recurse in `inf-codes`.
   - Otherwise (`es == 0` invalid code, `sym == 256` EOB, or `sym >= 257` secondary length; note reserved `286..287` occur in fixed primary tables while `inf-dyn` caps `nlen <= 286`), fall back to `exit-inf-slow` at the original `bp` with zero writes.

**Exact transcript & work-budget preservation:**
- Because `inf-codes` never consumes EOB (`sym == 256`), every block terminates through `inf-codes-slow` -> `inf-finish-block`. Advancing `olen` on secondary literals ensures a dynamic block containing only a single secondary literal satisfies `olen > inflatework-start` and charges `data-left` (not `empty-left`), while an EOB-only dynamic block charges `empty-left`, identical to baseline.
- Truncated or invalid streams near `lim-bits` or `lim` hand off cleanly to `exit-inf-slow` -> `inf-codes-slow`, preserving the exact baseline error precedence (whether `"deflate: invalid literal/length code"`, `"deflate: invalid distance code"`, `"deflate: invalid distance too far back"`, `"deflate: unexpected end of stream"`, or `"deflate: output exceeds limit"`).

## 4. Browser Coordination and 5-Profile Wasm32 Size Gate

`lib/deflate.aln` is imported by AlienBrowser (`lib/browser/{aml_bin,aml_bin_enc,decode,net,net_live,storage}.aln`). `tests/browser/run_browser_tests.aln` builds and executes **five** zero-import Wasm32 profiles (Gate 6):

- **Core (`examples/alien_browser/browser_wasm_core.aln` -> `ab_core.wasm`, stripped via `strip_wasm.aln`):** baseline `538,051 B` on `44ec3c1ab`; blocking gates: `< 614,400 B` (600 KiB), `0 B` delta vs same-toolchain pre-Wave-4A baseline, zero host imports.
- **Slim (`examples/alien_browser/browser_wasm_slim.aln` -> `ab_slim.wasm`, stripped via `strip_wasm.aln`):** baseline `1,081,879 B` on `44ec3c1ab`; blocking gates: `< 1,258,291 B` (1.2 MiB), `<= +2,048 B` delta vs same-toolchain pre-Wave-4A baseline (target: net shrinkage), zero host imports.
- **Split Web (`examples/alien_browser/browser_wasm_web.aln` -> `ab_web.wasm`, `--wasm-strip`):** blocking gates: `<= 3,600,000 B`, `<= +2,048 B` delta vs same-toolchain pre-Wave-4A baseline, zero host imports.
- **Split Media (`examples/alien_browser/browser_wasm_media.aln` -> `ab_media.wasm`, `--wasm-strip`):** blocking gates: `<= 2,400,000 B`, `<= +2,048 B` delta vs same-toolchain pre-Wave-4A baseline, zero host imports.
- **Full (`examples/alien_browser/browser_wasm.aln` -> `ab.wasm`, stripped via `strip_wasm.aln`):** baseline `5,659,412 B` on `44ec3c1ab`; blocking gates: `<= +2,048 B` delta vs same-toolchain pre-Wave-4A baseline (target: net shrinkage from dropping `archive_crc`'s 8 KiB LUT and pure-Alien CRC/Adler loops), zero host imports, 43/43 exports, and 15-reload + 20-scroll Wasm32 soak (`peakMem < 96 MiB`, `memEnd <= mem3 + 4 MiB`).

**Enforcement rules:**
- Before/After builds of all 5 profiles MUST use the exact same `build/alien` binary and pinned strip commands (`strip_wasm.aln` for Core/Slim/Full; `--wasm-strip` for Web/Media), recording exact byte deltas in the review evidence.
- Live Node execution of Gate 6 is mandatory; a `[SKIP]` on Gate 6 is **not** valid merge evidence.
- **Co-sign requirement:** the AlienBrowser maintainer co-signs this addendum before Wave 4A edits `lib/deflate.aln`.

## 5. Verification Plan and Acceptance Gates

### 5.1 Correctness, Security, Allocation, and Downstream Matrix

Every command below is mandatory with zero skips (except optional `qemu-aarch64` if absent) before merging Wave 4A:

- **Deflate family suite (`./tests/run_pkg_test.aln deflate`):** `--caps none --strict-types` compile check, `-O1`/`-O2` modes, real-file ratios (`lib/deflate.aln`, `bench/ml/results.json`, `docs/language-guide.md`), optional `qemu-aarch64`, and `tests/deflate_bomb_time.aln` (`BOMB_OK`, `< 5 ms`).
- **New targeted Wave 4A tests in `tests/deflate_test.aln`:**
  - Independent RFC 1950/1952 known-answer vectors for `crc32`/`crc32-update` (`"123456789"` -> `0xcbf43926`) and `adler32`/`adler32-update` (`"Wikipedia"` -> `0x11e60398`), plus negative seeds (`-1`, `-100000`), `>= 2^32` seeds (`4294967297`), non-canonical Adler-32 seeds (`a, b in 65521..65535`, `-1 -> 0x000e000e`), empty string `""`, and multi-chunk streaming equivalence against single-shot.
  - Gzip `FHCRC` valid and 1-bit-flipped header checks on both member 0 (`h == 0`) and a later member (`h > 0`), plus both multi-member (`"gzip: crc-32 mismatch"`) and single-member (`DeflateCorrupt "gzip: invalid trailer"`) trailer checks.
  - Leading-empty-member gzip DoS test: `>= 10,000` leading empty gzip members followed by tiny nonempty members verifying exact decoded output, elapsed time `< 50 ms`, and bounded process RSS (no `O(N^2)` churn).
  - Rejected-input allocation bound test: `100 MiB` bomb under `64 KiB` and `16 MiB` caps, AND a 22 MiB invalid `BTYPE == 3` zlib stream under `64 MiB` cap, verifying typed `Err` and bounded peak RSS (`< 40 MiB` delta over baseline process RSS, proving speculative reservation never allocates `64 MiB` on rejected input).
  - Exhaustive `rev15` equivalence vs bit-by-bit reference across all `65,535` canonical `(code, k)` pairs (`k in 0..15`), plus byte-identical encoder output check (comparing SHA-256 of `deflate-compress-level`, `zlib-compress-level`, and `gzip-compress-level` outputs across levels `0..9` on `lib/deflate.aln` against pinned pre-Wave-4A digests).
  - W4-D secondary-code & boundary suite (compared verbatim against pre-Wave-4A baseline error/result transcripts):
    - Dynamic block with 11..15-bit secondary literal (`e0 < 0`), 10..15-bit secondary distance (`de < 0`), exact 43-bit primary-len + secondary-dist match (`ll=10, lx=5, dl=15, dx=13`), and exact `bp == lim-bits` / `bp == lim-bits + 1` truncation cuts.
    - Secondary invalid codes (`es == 0` -> `"deflate: invalid literal/length code"`, `de == 0` -> `"deflate: invalid distance code"`), fixed-table reserved symbols (`286..287`, `30..31`), secondary `dist > olen` precedence (`"deflate: invalid distance too far back"`), and exact `olen + ln == lim` (Ok) vs `olen + ln == lim + 1` (Err `"deflate: output exceeds limit"`).
    - `InflateWork` budget tests at exact exhaustion with enough input/output headroom to enter `inf-codes`: single-secondary-literal dynamic block charging `data-left` and EOB-only dynamic block charging `empty-left`.
    - Zero and negative `max-out` tests: empty stream succeeds (`""`), 1-byte stream fails with `"deflate: output exceeds limit"`.
- **Wasm32 deflate wrapper parity probe (`tests/media/wasm_parity_test.aln`):** add a `deflate_w4_parity` probe exercising `deflate/crc32`, `deflate/crc32-update`, `deflate/adler32`, `deflate/adler32-update`, `zlib-decompress-limit`, `gzip-decompress-limit` (including `FHCRC` and multi-member), and secondary-Huffman inflate across all 4 Wasm32 cells (`wasm32-wasi`/`wasm32-web` x `simd`/`nosimd`) on Node and Bun against native x86-64 `-O2`.
- **Mobile Media full + fast gates:**
  - `make test-media` (`MEDIA_TESTS_OK`, 0 skips, including 20+ Wasm32 probes).
  - `MEDIA_TIER=full make test-media` (100% verbatim transcript parity vs pre-Wave-4A `main` on `png_mutants_test` 100,000 mutants x `-O2` & `GC64K`, `golden_test` 69/69 PNG).
  - `make verify-media` (40 public Lean theorems, 0 drift).
- **Browser and downstream consumer suites (exact commands):**
  - `./build/alien-run tests/browser/run_browser_tests.aln` (all 17 V12 gates including 731/731 security assertions, 66/66 corpus, and live Node Gate 6 across all 5 Wasm32 profiles, with zero Gate 6 skips).
  - `./tests/run_pkg_test.aln png image archive git parquet pdf binfmt http2 bzip2xz dw` (covering `png_enc`, `archive`, `git_obj`/`git_pack`, `parquet_pages`, `pdf_filter`, `binfmt`, `http2_frame`, `xz_wire`, `dw/format`).
  - Web & streaming consumers: `./build/alien -O2 --lib-dir lib --file tests/compression_r54_regress_test.aln --run main`, plus `tests/web/w7_compress_req_pure_test.aln`, `tests/web/w8_compress_stream_pure_test.aln` (running `crc32-update`/`adler32-update` streaming state), `tests/web/w7_static_conformance_test.aln`, `tests/web/pure_web_test.aln` (`web/aln_rpc`, `web/mw`), `tests/web/fuzz_w7_hostile_test.aln`, `tests/web/fuzz_w8_hostile_test.aln`, and `tests/pdf_r70_regress_test.aln`.
- **Repository hygiene gates:** `./build/alien-test --only 0`, `make check-test-hygiene`, `./build/alien-fmt --check`, `./tools/scripts/sync-doc-links.aln --check`, `./bench/media/gen_charts.aln --check`, and OSS IP scan (`IP_HITS=0`, `EXPANDED_IP_HITS=0`).

### 5.2 Reproducible Performance Gate

A tracked benchmark script (`bench/media/w4_deflate_bench.aln`, registered in `tools/xa_run_tests_lib.aln`) runs matched Before (pre-Wave-4A `main` binary) vs After (Wave 4A candidate binary) arms interleaved in rotating order, compiled with the exact same `build/alien -O2` toolchain and pinned via `taskset -c 4`, with 1 untimed warmup and `>= 5` rotating rounds (`>= 5` timed samples per round, reporting raw samples, per-round medians, median-of-round-medians, spread `(max - min) / median`, CV%, and host loadavg before/after to an auditable JSON report).

Per parent Section 9.3, shared-devbox runs with host loadavg > 2 or CV >= 3% are explicitly labeled exploratory; publication-grade AArch64 Apple Silicon and quiet Linux runs follow the parent schedule.

**Pinned benchmark inputs:**
- **4 scored PNG IDAT zlib streams:** `photo1080_rgb8.png`, `sticker1024_rgba8.png`, `gray1080_g8.png`, `ui840_pal8.png` (plus `photo12mp_rgb8.png` 12 MP stream).
- **2 gzip non-PNG streams:** level-6 gzip of `lib/deflate.aln` (Alien source) and `bench/ml/results.json` (JSON).
- **1 MiB checksum payload:** deterministic 1,048,576-byte pseudo-random buffer (`xorshift64` seed `20261209`), timed for `deflate/crc32` and `deflate/adler32` in hardware-accelerated mode (PCLMULQDQ / AVX2 on x86-64) AND software-fallback mode (`ALIEN_NO_HW_MEDIA=1`), plus Wasm32 Node timing recorded diagnostically.

**Wave 4A blocking merge gates (median-of-round-medians, matched interleaved Before vs After):**
- **PNG IDAT `zlib-decompress-limit` geomean speedup:** `>= 1.15x` across the 4 scored PNG IDAT streams (`photo1080_rgb8`, `sticker1024_rgba8`, `gray1080_g8`, `ui840_pal8`), with every stream `>= 1.10x` faster and `photo12mp_rgb8` `>= 1.10x` faster.
- **Non-PNG gzip no-regression gate:** neither `lib/deflate.aln` nor `bench/ml/results.json` gzip decode median-of-round-medians regresses by more than `max(2%, base_spread)` (expected faster due to R2 CRC-32 + W4-B/C/D).
- **Whole-PNG decode gate (both vs pre-Wave-4A Alien AND vs pinned libpng 1.6.59 comparator):**
  - No scored PNG decode workload regresses by more than `max(2%, base_spread)` vs pre-Wave-4A Alien, and whole-PNG geometric-mean speedup across the 4 scored PNG workloads is `>= 1.08x`.
  - Report exact Alien / libpng ratios for every scored PNG workload (parent G1 goal is `< 1.00x` on every workload; any remaining gap is reported honestly without claiming G1).
  - Refresh `bench/media/results.json`, SVG charts (`docs/assets/bench/media/*.svg`), and `docs/benchmarks.md` in the same landing.
- **Hardware checksum gate (native x86-64 PCLMULQDQ / AVX2):** `>= 8.0x` speedup on 1 MiB `deflate/crc32` and `deflate/adler32` vs pre-Wave-4A `lib/deflate.aln` (software-fallback `ALIEN_NO_HW_MEDIA=1` and Wasm32 timings reported alongside, non-blocking for hardware ratio).

## 6. Size Caps and File Inventory

- Modified library file: `lib/deflate.aln` (current 1,689 LOC -> projected ~1,630 LOC, net reduction of ~55 LOC, within 2,000-LOC cap; every top-level definition `<= 150` LOC; zero waivers).
- Modified/added test, benchmark, and doc files: `tests/deflate_test.aln`, `tests/media/wasm_parity_test.aln`, `bench/media/w4_deflate_bench.aln` (registered in `tools/xa_run_tests_lib.aln`), `bench/media/results.json`, `docs/assets/bench/media/*.svg`, `docs/benchmarks.md`, `docs/ALIEN-MOBILE-MEDIA-DESIGN.md` (status/W4A-W4B split note and anchor sync).
- Zero new `lib/` modules, zero `src/` edits, zero `lib/browser/` edits, zero crypto edits.
