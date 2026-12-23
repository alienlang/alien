# Alien Mobile Media: Wave 4A Addendum (Shared `deflate` Flat-Path Inflate & Checksum Speedup)

- **Status:** Approved v1 (unanimous 3/3 adversarial design review; AlienBrowser 5-profile Wasm32 size/soak & 17-gate V12 suite enforced before landing implementation)
- **Parent design:** [`docs/designs/media/alien-mobile-media-design.md`](alien-mobile-media-design.md) (Sections 4.3, 6.4, 7.2, 9.3, 9.5, 10.2 W4, 11, 13)
- **Target module:** [`lib/deflate.aln`](../../../lib/deflate.aln) (`--caps none --strict-types`)
- **Direct downstream importers (`lib/`):** `lib/png_zlib.aln`, `lib/png_enc.aln`, `lib/inflate_stream.aln`, `lib/archive.aln`, `lib/binfmt.aln`, `lib/browser/{aml_bin,aml_bin_enc,decode,net,net_live,storage}.aln`, `lib/dw/format.aln`, `lib/git_{obj,pack}.aln`, `lib/http2_frame.aln`, `lib/parquet_pages.aln`, `lib/pdf_filter.aln`, `lib/web/{aln_rpc,compress_core,compress_req,compress_static,compress_stream,compress_stream_io,mw}.aln`, `lib/xz_wire.aln`

## 1. Motivation, Scope Split, and Baseline Measurements

### 1.1 Split of Parent Wave 4 into Wave 4A and Wave 4B

The parent design ([`alien-mobile-media-design.md`](alien-mobile-media-design.md), Sections 4.3, 6.4, and 10.2 W4) specifies shared `deflate` inflate work toward the PNG decode goal **G1** (beating libpng on every scored PNG workload), including an incremental/resumable streaming interface with a separate 32 KiB filtered history (gated on a `>= 10%` 12 MP speedup with zero regressions on smaller images).

This addendum splits Wave 4 into two verified stages so all 22+ `lib/deflate.aln` consumers immediately receive zero-API-change inflate and checksum wins without blocking on a streaming API redesign:

- **Wave 4A (this addendum):** zero-API-change flat-path `lib/deflate.aln` inflate and R2/R3 hardware-checksum optimization, authorized for Mobile Media authorship by the coordination channel and gated on AlienBrowser maintainer co-sign plus unanimous 3-way adversarial review.
- **Wave 4B (deferred future addendum):** incremental/resumable streaming inflate cursor with a separate 32 KiB sliding history per parent Section 4.3 (retaining its `>= 10%` 12 MP adoption threshold, final Adler-32 validation before success, and zero-regression gate on smaller images).

Per parent Section 10.2 W4 and Section 11, the parent G1 target on every scored PNG workload and its honest fallback rule remain unchanged: any remaining PNG decode gap vs libpng after Wave 4A is reported candidly with measured numbers and forwarded to compiler/runtime owners or Wave 4B.

### 1.2 Baseline Breakdown on `main` (`44ec3c1ab`)

On `main` (`44ec3c1ab`), `lib/png_zlib.aln` delegates PNG IDAT decompression directly to `deflate/zlib-decompress-limit` whenever **both** the combined IDAT payload and expected scanline output are at most 64 MiB ([`lib/png_zlib.aln`](../../../lib/png_zlib.aln#L573)). Measured with `bench/media/alien_arm.aln png-stages` and `dec-png` pinned to CPU 4 (`-O2`, 5 samples on shared Linux x86-64 devbox), `inflate` accounts for **32.9% to 64.6%** of whole-file PNG decode time (48.2% to 64.6% on megapixel photos and stickers; 32.9% on `ui840_pal8.png`):

- `photo1080_rgb8.png` (1920x1080 RGB8, 2.75 MiB IDAT -> 6.22 MiB scanlines): whole PNG median 54.8 ms vs libpng 43.5 ms (1.26x); `png-stages` `inflate` median 35.4 ms (64.6%).
- `sticker1024_rgba8.png` (1024x1024 RGBA8, 1.67 MiB IDAT -> 4.20 MiB scanlines): whole PNG median 29.9 ms vs libpng 23.6 ms (1.27x); `png-stages` `inflate` median 19.2 ms (64.2%).
- `gray1080_g8.png` (1920x1080 Gray8, 0.98 MiB IDAT -> 2.07 MiB scanlines): whole PNG median 22.6 ms vs libpng 22.5 ms (1.00x); `png-stages` `inflate` median 10.9 ms (48.2%).
- `ui840_pal8.png` (840x630 Pal8, 80 KiB IDAT -> 530 KiB scanlines): whole PNG median 4.04 ms vs libpng 2.37 ms (1.70x); `png-stages` `inflate` median 1.33 ms (32.9%).
- `photo12mp_rgb8.png` (4032x3024 RGB8, 17.14 MiB IDAT -> 36.58 MiB scanlines): whole PNG median 344.5 ms vs libpng 263.4 ms (1.31x); `png-stages` `inflate` median 215.0 ms (62.4%).

(Standalone single-shot `zlib-decompress-limit` timings differ slightly from `png-stages` resident-loop medians due to GC state and process warmup; all merge gates compare matched interleaved Before vs After binaries from the same harness invocation.)

Four self-contained bottlenecks inside `lib/deflate.aln` drive the Wave 4A wins:

- **Pure-Alien Adler-32 and CRC-32:** `adler32-update` runs a pure-Alien 4-byte loop (`adler-loop4`, measured 3.27 ms on `photo1080_rgb8.png` scanlines vs 0.22 ms with the landed pure R3 `adler32-update` builtin, 14.7x faster); `crc32-update` runs a pure-Alien slicing-by-4 loop plus an 8 KiB dynamic table allocation per gzip stream and an otherwise-unused `(import archive_crc :as crc)` 8 KiB static table used once in `gz-wrap`.
- **Hardcoded 4 KiB initial `strbuf` hint in `zlib-decompress-limit` and `gzip-decompress-limit`:** `zlib-decompress-limit` delegates through `zlib-decompress-at-limit` (`init-cap = 4096`), triggering 11 to 14 doubling reallocations and `memcpy` passes on megapixel PNGs.
- **Recursive `rev-bits` and unconditional secondary-table passes in `hb-build`:** `hb-widths`, `hb-fast`, and encoder `hc-assign` invoke recursive `rev-bits` per symbol (700,000+ recursive calls across 193 dynamic blocks on `photo1080_rgb8.png`), and `hb-build` allocates and scans `roots` even when `mx <= fb` (100% of `ct` and fixed tables, and most `dt` tables).
- **Slow-path exits on secondary Huffman codes inside `inf-codes`:** 54,328 tokens on `photo1080_rgb8.png` (34,150 on `sticker1024_rgba8.png`) have 11..15-bit literal/length codes (`e0 < 0`) or 10..15-bit distance codes (`de < 0`) and exit `inf-codes` -> `exit-inf-slow` -> `inf-codes-slow` -> `enter-inf-codes` even though `inf-codes` already holds `>= 49` clean unread bits.

**Strict Wave 4A implementation scope:** edits `lib/deflate.aln` only (plus tests, committed benchmark harness, benchmark artifacts, and docs). Zero edits to `src/`, `lib/browser/`, `lib/touch/`, `lib/png*.aln`, or crypto files, and zero new `lib/` modules.

## 2. Public API, Compatibility, Memory Semantics, and Sandbox Contract

- **Zero API surface breakage:** every exported symbol of `lib/deflate.aln` retains its exact name, parameter types, return type, `--caps none --strict-types` purity, and error strings.
- **Exact `DeflateErr` and `InflateWork` preservation:** `gzip-decompress-single` and `zlib-decompress-budget` retain their exact `InflateWork` accounting (`data-left`, `empty-left`, `start`, `dynamic`), `DeflateErr` constructors, bounded `(imin cap (imax 64 (fx* 4 (len s))))` initial hint, and no-arena guarantee.
- **Explicit separation of output length cap, initial reservation, power-of-two doubling ladder, and returned string:**
  - **Output length cap (`lim = clamp-limit max-out` in `[0, 64 MiB]`):** every write in `inf-stored`, `inf-codes`, `inf-codes-slow`, and `inf-match` is checked before appending, so decoded byte length never exceeds `lim`.
  - **Power-of-two aligned initial `strbuf` reservation (`rt_b_strbuf_new`):** `rt_b_strbuf_new cap` allocates `((max(32, cap) + 32) & -8)` bytes (`src/xa_air_rt_w1_data_bytes.aln:918-956`). Wave 4A rounds the speculative estimate `est = min(16 MiB, 3 * compressed_len)` **up to the nearest power of two in `{4 KiB, 8 KiB, ..., 16 MiB}`** and clamps to `lim`:
    - `hint = (imin lim (pow2-up-4k est))` where `pow2-up-4k` returns the smallest `2^k` in `[4096, 16777216]` with `2^k >= est`.
  - **No growth-boundary capacity overshoot:** because `rt_w1d_strbuf_reserve` doubles capacity (`next <<= 1`) when `olen + extra > cap`, landing `hint` on the exact `{4 KiB, 8 KiB, ..., 16 MiB}` power-of-two ladder (or exact `lim` when `lim` is smaller, which never grows because `olen <= lim`) guarantees that for any valid stream whose output exceeds `hint`, the final physical `strbuf` capacity matches the old 4 KiB ladder (for example, a 5 MiB compressed stream expanding to 16 MiB starts and finishes at `16 MiB` without doubling `15 MiB -> 30 MiB`). On low-expansion valid streams (for example, a 5 MiB stored stream producing 5 MiB under `max-out = 64 MiB`), the builder starts at `16 MiB` instead of growing to `8 MiB`.
  - **Returned string storage (`strbuf-to-str`):** `rt_b_strbuf_to_str` (`src/xa_air_rt_w1_data_bytes.aln:1309-1341`) allocates an exact-size string (`rt_str_alloc_any n`) and copies exact `n` bytes (`0` slack retained), whereas an FBIP-optimized unique builder freeze (`rt_fbip_strbuf_to_str`, if lowered by the compiler) may reuse backing storage in place; accordingly, Wave 4A bounds builder capacity directly rather than relying on `strbuf-to-str` always shrinking slack.
  - **Zero and negative `max-out`:** `clamp-limit` maps negative values to `0`; empty valid streams succeed with `""` and any nonempty output fails with `"deflate: output exceeds limit"` (subject to `rt_b_strbuf_new`'s 32-byte minimum builder box).
- **Explicit Sandbox Mode 2 (`--sandbox`) resource contract:**
  - In sandbox mode 2, `rt_b_strbuf_new` charges `1 + (size >> 6)` fuel and `rt_w1d_strbuf_alloc` zero-fills all `size` bytes upfront (resident immediately). Furthermore, `rt_w1d_strbuf_writable` excludes old-generation builders in mode 2 (`src/xa_air_rt_w1_data_bytes.aln:969-991`), so a builder promoted to old-space can trigger same-capacity copies that re-zero and re-charge reserved capacity.
  - Existing `deflate-decompress-limit` (8x up to 16 MiB) and `inflate-budget` (4x up to `cap`, used by `gzip-decompress-single` and `zlib-decompress-budget`) already use input-proportional upfront reservation in mode 2. Wave 4A explicitly brings `zlib-decompress-limit` and first-member `gzip-decompress-limit` (`h == 0`) onto the same bounded input-proportional contract (`<= min(lim, 16 MiB)`, `<= min(lim, 4096)` when `BTYPE == 3` or `len < 6`).
  - Trade-off disclosed and approved as part of this addendum: in sandbox mode 2, total fuel and allocation charges may rise or fall relative to the old 4 KiB path depending on compression ratio, builder promotion, and whether `crc32-ieee-str` / `adler32-update` linear slice fuel offsets upfront `strbuf` reservation. Callers needing strict tiny-budget isolation for untrusted streams with arbitrary trailers should pass a tight `max-out` cap or use `zlib-decompress-budget` / `gzip-decompress-single`. Section 5.1 includes a fixed-budget sandbox mode 2 differential test (`--max-steps` and `--max-bytes`) covering favorable compressed decode, low-expansion stored decode, and typed `Err str` rejection on the changed wrappers.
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
  - Exact contract invariants (verified against `src/xa_air_rt_w1_fd.aln:708-738`): `rt_b_adler32_update` rejects non-canonical states (`a >= 65521` or `b >= 65521`, negative, or `>= 2^32`) BEFORE checking `count == 0`, and aborts via `rt_prim_oob` on out-of-range `(off, count)`. Canonicalizing `s0` first and passing `(0, len s)` guarantees `0 <= a, b <= 65520`, `0 <= off`, `0 <= count`, and `off + count == len s` on every call, preserving exact legacy behavior for negative seeds (`-1 -> 0x000e000e`), `>= 2^32` seeds, non-canonical seeds, and empty strings `""`.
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
- **Cross-target dispatch notes:**
  - On x86-64 and Linux AArch64, `rt_w1f_media_hw_flags` selects PCLMULQDQ/AVX2 or PMULL/NEON by default and honors `ALIEN_NO_HW_MEDIA=1` for forced software fallback.
  - On Apple Silicon AArch64, `rt_w1f_media_hw_flags` returns fixed hardware flags (`PMULL`/`NEON`) and does not consult `ALIEN_NO_HW_MEDIA`; forced-software checksum measurements are therefore scoped only to targets that honor `ALIEN_NO_HW_MEDIA`.
  - On `wasm32`, both builtins dispatch to zero-import software routines (`rt_crc32_ieee_sw` with 1 KiB table, `rt_adler32_sw` with 0 static table bytes).

### 3.2 W4-B: Power-of-Two Aligned, Cap-Bounded Initial `strbuf` Hint

- **Helpers `(def- pow2-up-4k ((v i64) (p i64)) -> i64)` and `(def- zlib-init-hint ((src str) (offset i64) (lim i64)) -> i64)`:**
  - `pow2-up-4k` starts at `p = 4096` and doubles `p` while `(and (fx< p v) (fx< p 16777216))`, returning `p` in `{4096, 8192, ..., 16777216}`.
  - Native strings can reach up to `536,870,888` bytes (`src/xa_air_rt_w1_sys_io.aln:335-355`). `zlib-init-hint` clamps remaining compressed length `rem = (imax 0 (fx- (len src) offset))` to `16,777,216` **before** multiplying by `3` so arithmetic is strictly overflow-free:
    - `est = (imin 16777216 (fx* (imin rem 16777216) 3))`
    - `hint = (imin lim (pow2-up-4k est 4096))`
  - **Narrow `BTYPE == 3` / short-input preflight:** in `zlib-decompress-limit`, `zlib-decompress-at-impl` already validates `len src >= 2`, `CM == 8`, `CINFO <= 7`, `FCHECK`, and `FDICT == 0` before allocating any `strbuf`. In addition, if `len src < 6` (too short for 2B header + 4B trailer) or the first DEFLATE block has reserved `BTYPE == 3` (`(fx= (fxand (fxshr (byte src 2) 1) 3) 3)`), pass `(imin lim 4096)` instead of `hint`. (Other invalid first blocks such as stored `LEN != ~NLEN` or `HLIT > 286` still use `hint <= min(lim, 16 MiB)` and fail on the first block header without growing.)
- **`zlib-decompress-limit`:** calls `zlib-decompress-at-impl` with `hint <= min(lim, 16 MiB)` (matching existing `deflate-decompress-limit`'s 16 MiB ceiling).
  - On `photo1080_rgb8.png` (`2.75 MiB -> 6.22 MiB`), `sticker1024_rgba8.png` (`1.67 MiB -> 4.20 MiB`), and `gray1080_g8.png` (`0.98 MiB -> 2.07 MiB`) when `lim == expected`, `hint == expected` (0 doubling reallocations). On `photo12mp_rgb8.png` (`17.14 MiB -> 36.58 MiB`), `hint = 16 MiB` (2 doubling steps: `16 -> 32 -> 64 MiB` vs 14 steps from `4 KiB`).
  - On `tests/stdlib/codec/deflate_bomb_time.aln` (`max-out = 65,536 B`), `hint = 65,536 B`; on a 100 MiB bomb with `max-out = 16 MiB` and ~100 KiB compressed input, `hint = 512 KiB` (`pow2-up-4k(300 KiB)`).
- **`zlib-decompress-at-limit` and `zlib-decompress-at-ctx`:** keep their existing fixed `4096` and `65536` hints unchanged (safe for large containers such as Git packfiles and PDFs).
- **`gzip-decompress-limit`:** key the first-member speculative hint strictly on **`(fx= h 0)`** (NEVER `k == 0`, because `gz-members` keeps `k == 0` across empty members whereas every member after the first has `h >= 18`).
  - When `(fx= h 0)` and `q < len src` and `(not (fx= (fxand (fxshr (byte src q) 1) 3) 3))`, pass `(zlib-init-hint src q lim)` (bounded `<= min(lim, 16 MiB)`); for every subsequent member (`h > 0`), pass `4096`.
  - Note on BGZF-style multi-member files: because member 0 computes `rem = len src - q` over the whole file, a multi-member archive of 64 KiB members reserves up to `16 MiB` once on member 0 (still strictly `<= min(lim, 16 MiB)`, with `rt_b_strbuf_to_str` copying exact member bytes on the copy path as qualified in Section 2), and `4 KiB` on every subsequent member.
- **`gzip-decompress-single` and `zlib-decompress-budget`:** keep `inflate-budget`'s exact existing `(imin cap (imax 64 (fx* 4 (len s))))` sizing and no-arena behavior unchanged.

### 3.3 W4-C: O(1) SWAR Bit Reversal and Flat-Table Fast Path in `hb-build`

- **O(1) SWAR `rev-bits` (`rev15`):**
  - Replace recursive `(rev-bits x k acc)` with branchless 4-step 16-bit SWAR reversal `(rev15 x k)` returning `(fxshr d (fx- 16 k))` using masks `21845` (`0x5555`), `13107` (`0x3333`), `3855` (`0x0F0F`), and `255` (`0x00FF`).
  - Verified exhaustively across all `65,535` canonical `(code, k)` pairs for `k in 0..15` (`0 <= code < 2^k`) to equal recursive `rev-bits` bit for bit.
  - All three live call sites in `lib/deflate.aln` (`hb-widths`, `hb-fast`, and encoder `hc-assign` at line 1015) operate exclusively on `k in 1..15`. Byte-identical encoder output is verified by gate in Section 5.1.
- **Flat-table fast path in `hb-build`:**
  - Keep exact Kraft check (`hb-left`), incomplete-tree rules (`mx <= 1` for kinds 0/1, strict complete for kind 2), and error messages **before** dispatch.
  - When `(fx<= mx fb)` (100% of `ct` and fixed tables, most `dt` tables, and `mx == 0` / `mx == 1`): skip `hb-widths`, `hb-size`, and `hb-links` completely and pass `(i32-vec-make f 0)` directly into `hb-fast` (reusing `hb-fast` with zero duplicate code; unused slots remain `0` = invalid, matching the existing table bit for bit).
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
   - Validation matches `inf-match`: require `(and (fx> de 0) (fx<= (fxand (fxshr de 4) 31) 29))`. If `dist > olen`, return `(inf-fail "deflate: invalid distance too far back")` (preserving `dist > olen` precedence over output-limit checks, and `olen + 258 <= lim` already guarantees no output-limit error here). Otherwise push `(strbuf-push-backref! out dist ln)` and recurse in `inf-codes`. Any invalid `de == 0` (internal defensive guard; note `hb-build` rejects incomplete trees with `mx > 1`, so valid secondary subtables are Kraft-complete and have no zero slots) or reserved distance `ds in 30..31` (reachable in fixed primary tables; dynamic `inf-dyn` caps `ndist <= 30`) falls back to `exit-inf-slow` at the original `bp` with zero writes.
2. **Secondary literal lookup (`e0 < 0`):**
   - Resolve `es = (hd-sub lt e0 (fxshr b 10))`. Secondary code length is `11..15 <= 49` bits.
   - If `(and (fx> es 0) (fx< es 4096))` (valid literal `0..255`), emit 1 byte via `(strbuf-push-byte! out (fxshr es 4))`, advance **both** `bp` by `(fxand es 15)` and `olen` by `1` while carrying `cx` unchanged, and recurse in `inf-codes`.
   - Otherwise (`es == 0` defensive guard, `sym == 256` EOB, or `sym >= 257` secondary length), fall back to `exit-inf-slow` at the original `bp` with zero writes.

**Exact transcript & work-budget preservation:**
- Because `inf-codes` never consumes EOB (`sym == 256`), every block terminates through `inf-codes-slow` -> `inf-finish-block`. Advancing `olen` on secondary literals ensures a dynamic block containing only a single secondary literal satisfies `olen > inflatework-start` and charges `data-left` (not `empty-left`), while an EOB-only dynamic block charges `empty-left`, identical to baseline.
- Truncated or invalid streams near `lim-bits` or `lim` hand off cleanly to `exit-inf-slow` -> `inf-codes-slow`, preserving the exact baseline error precedence.

## 4. Browser Coordination and 5-Profile Wasm32 Size Gate

`lib/deflate.aln` is imported by AlienBrowser (`lib/browser/{aml_bin,aml_bin_enc,decode,net,net_live,storage}.aln`). `tests/browser/run_browser_tests.aln` builds and executes **five** zero-import Wasm32 profiles (Gate 6):

- **Core (`examples/alien_browser/browser_wasm_core.aln` -> `ab_core.wasm`, stripped via `strip_wasm.aln`):** baseline `538,051 B` on `44ec3c1ab`; blocking gates: `< 614,400 B` (600 KiB), `0 B` delta vs same-toolchain pre-Wave-4A baseline, zero host imports.
- **Slim (`examples/alien_browser/browser_wasm_slim.aln` -> `ab_slim.wasm`, stripped via `strip_wasm.aln`):** baseline `1,081,879 B` on `44ec3c1ab`; blocking gates: `< 1,258,291 B` (1.2 MiB), `<= +2,048 B` delta vs same-toolchain pre-Wave-4A baseline (target: `0 B` or net shrinkage), zero host imports.
- **Split Web (`examples/alien_browser/browser_wasm_web.aln` -> `ab_web.wasm`, `--wasm-strip`):** blocking gates: `<= 3,600,000 B`, `<= +2,048 B` delta vs same-toolchain pre-Wave-4A baseline, zero host imports.
- **Split Media (`examples/alien_browser/browser_wasm_media.aln` -> `ab_media.wasm`, `--wasm-strip`):** blocking gates: `<= 2,400,000 B`, `<= +2,048 B` delta vs same-toolchain pre-Wave-4A baseline, zero host imports.
- **Full (`examples/alien_browser/browser_wasm.aln` -> `ab.wasm`, stripped via `strip_wasm.aln`):** baseline `5,659,412 B` on `44ec3c1ab` (upstream Gate 6 has no absolute byte cap for Full; Wave 4A adds an explicit `< 6,000,000 B` absolute ceiling plus `<= +2,048 B` delta vs same-toolchain pre-Wave-4A baseline, targeting net shrinkage from dropping `archive_crc`'s 8 KiB LUT and pure-Alien CRC/Adler loops), zero host imports, 43/43 exports, and 15-reload + 20-scroll Wasm32 soak (`peakMem < 96 MiB`, `memEnd <= mem3 + 4 MiB`).

**Enforcement rules:**
- Before/After builds of all 5 profiles MUST use the exact same `build/alien` binary and pinned strip commands (`strip_wasm.aln` for Core/Slim/Full; `--wasm-strip` for Web/Media), recording exact byte deltas in the review evidence.
- Live Node execution of Gate 6 is mandatory; a `[SKIP]` on Gate 6 is **not** valid merge evidence.
- **Browser Gate 17 exception:** `examples/touch/touch_cli.aln build ... --target ambc --release --aot-only --a11y-strict` inside `tests/browser/run_browser_tests.aln` Gate 17 fails identically on pre-Wave-4A `origin/main` (`169bf0d64`, rejecting guard in `examples/touch/touch_cli.aln` from AlienTouch Wave 19D `0a9ccda5d`, outside Mobile Media's ownership); this single command is recorded as a pre-existing out-of-scope exception while Browser Gates 1-16 and all three remaining Gate 17 commands (`test_browser_anet5_mock.aln`, `touch_cli.aln --target aot-c11 --aot-only --a11y-strict`, and `touch_browser_demo.aln`) pass with zero failures.
- **Co-sign requirement:** the AlienBrowser maintainer co-signs this addendum before Wave 4A edits `lib/deflate.aln`.

## 5. Verification Plan and Acceptance Gates

### 5.1 Correctness, Security, Allocation, Sandbox, and Downstream Matrix

- **Deflate family suite (`./tests/run_pkg_test.aln deflate`):** `--caps none --strict-types` compile check, `-O1`/`-O2` modes, real-file ratios (`lib/deflate.aln`, `bench/ml/results.json`, `docs/language-guide.md`), `tests/stdlib/codec/deflate_bomb_time.aln` (`BOMB_OK`, `< 5 ms`), and AArch64 execution (`qemu-aarch64` via `./tests/run_pkg_test.aln deflate`, which builds with `--target aarch64-linux -O2`). When `qemu-aarch64` is absent, the mandatory native AArch64 Linux substitute invocation explicitly targets `--target aarch64-linux`: `./build/alien -O2 --target aarch64-linux --caps none --strict-types --lib-dir lib --file tests/stdlib/codec/deflate_test.aln --bin /tmp/deflate_a64 && /tmp/deflate_a64 --call main` (exit 0, `ALL_TESTS_PASSED`), `./build/alien -O2 --target aarch64-linux --lib-dir lib --file tests/stdlib/codec/deflate_bomb_time.aln --bin /tmp/bomb_a64 && /tmp/bomb_a64 --call main` (exit 0, `BOMB_OK`), `./build/alien -O2 --target aarch64-linux --lib-dir lib --file tests/media/golden_test.aln --bin /tmp/golden_a64 && /tmp/golden_a64 --call main` (exit 0, `MEDIA_GOLDEN_OK`), and `./build/alien -O2 --target aarch64-linux --lib-dir lib --file tests/media/png_mutants_test.aln --bin /tmp/pngm_a64 && /tmp/pngm_a64 --call main-full` (exit 0, `MEDIA_PNG_MUTANTS_OK` on 100,000 cases with transcript matching BOTH the same-revision x86-64 `-O2` full-tier run AND the pre-Wave-4A cross-revision digest); this native evidence replaces only the skipped `qemu-aarch64` cells without waiving any unrelated `[SKIP]`. Missing both `qemu-aarch64` and native AArch64 evidence blocks merge unless explicitly waived by the Alien maintainer in the merge review log.
- **New targeted Wave 4A tests in `tests/stdlib/codec/deflate_test.aln`:**
  - Independent RFC 1950/1952 known-answer vectors for `crc32`/`crc32-update` (`"123456789"` -> `0xcbf43926`) and `adler32`/`adler32-update` (`"Wikipedia"` -> `0x11e60398`), plus negative seeds (`-1`, `-100000`), `>= 2^32` seeds (`4294967297`), non-canonical Adler-32 seeds (`a, b in 65521..65535`, `-1 -> 0x000e000e`), empty string `""`, and multi-chunk streaming equivalence against single-shot.
  - Gzip `FHCRC` valid and 1-bit-flipped header checks on both member 0 (`h == 0`) and a later member (`h > 0`), plus both multi-member (`"gzip: crc-32 mismatch"`) and single-member (`DeflateCorrupt "gzip: invalid trailer"`) trailer checks.
  - Exhaustive `rev15` equivalence vs bit-by-bit reference across all `65,535` canonical `(code, k)` pairs (`k in 0..15`), plus byte-identical encoder output check (SHA-256 of `deflate-compress-level`, `zlib-compress-level`, and `gzip-compress-level` outputs across levels `0..9` on a pinned deterministic input vs pre-Wave-4A digests).
  - W4-D secondary-code & boundary suite (verified verbatim against pre-Wave-4A baseline results and error strings):
    - Dynamic block with 11..15-bit secondary literal (`e0 < 0`), 10..15-bit secondary distance (`de < 0`), exact 43-bit primary-len + secondary-dist match (`ll=10, lx=5, dl=15, dx=13`), and exact `bp == lim-bits` / `bp == lim-bits + 1` truncation cuts.
    - Primary-table zero/incomplete/reserved codes (public decoder: fixed-table reserved `286..287` / `30..31`, incomplete `mx == 1` lone 1-bit tree, empty `mx == 0` distance tree), secondary `dist > olen` precedence (`"deflate: invalid distance too far back"`), and exact `olen + ln == lim` (Ok) vs `olen + ln == lim + 1` (Err `"deflate: output exceeds limit"`). (Note: zero entries inside secondary subtables cannot be produced by valid `hb-build` outputs because `hb-build` rejects incomplete trees with `mx > 1`; the `es == 0` / `de == 0` fallbacks in `inf-codes` are internal defensive guards.)
    - `InflateWork` budget tests at exact exhaustion with enough input/output headroom to enter `inf-codes`: single-secondary-literal dynamic block charging `data-left` and EOB-only dynamic block charging `empty-left`.
    - Zero and negative `max-out` tests: empty stream succeeds (`""`), 1-byte stream fails with `"deflate: output exceeds limit"`.
- **Deterministic Wasm32 & native allocation-bound gates (in `tests/media/wasm_parity_test.aln` and `tests/stdlib/codec/deflate_test.aln`):**
  - **`deflate_w4_parity` Wasm32 probe:** runs across all 4 cells (`wasm32-wasi`/`wasm32-web` x `simd`/`nosimd`) on Node and Bun against native x86-64 `-O2`, verifying `crc32`/`crc32-update`, `adler32`/`adler32-update`, `zlib-decompress-limit`, `gzip-decompress-limit` (`FHCRC` + multi-member), and secondary-Huffman inflate.
  - **Direct builder-capacity assertions & separate end-to-end Wasm32/native memory checks:**
    1. **Direct decoder-path builder-request unit assertions (`tests/stdlib/codec/deflate_test.aln`):** directly assert the computed initial `strbuf` capacity returned by the decoder's hint/preflight helper across all three edge shapes: `<= 4,096 B` on every gzip member with `h > 0` (bounding cumulative requested capacity across 10,000 leading empty members to `<= 16 MiB + 9,999 * 4 KiB`), `<= 4,096 B` on a 6 MiB invalid `BTYPE == 3` zlib stream under `max-out = 64 MiB`, and exact `16,777,216 B` (`16 MiB`) on a 5 MiB compressed -> 16 MiB output valid stream (proving power-of-two alignment avoids `15 MiB -> 30 MiB` doubling).
    2. **End-to-end Wasm32 linear-memory & native RSS checks (`tests/media/wasm_parity_test.aln` & `tests/stdlib/codec/deflate_test.aln`):** run separately from the direct capacity assertions above: (a) 10,000 leading empty gzip members completing in `< 50 ms` native and under `--wasm-max-pages 512` (32 MiB Wasm32 linear memory); (b) 6 MiB single-allocation invalid `BTYPE == 3` zlib stream returning exact `Err "deflate: invalid block type"` under `--wasm-max-pages 1024` (64 MiB) with After `memory.buffer.byteLength <= Before + 1 MiB`; and (c) valid 5 MiB -> 16 MiB growth-boundary stream under `--wasm-max-pages 2048` (128 MiB) with After `memory.buffer.byteLength <= Before + 1 MiB` AND matched native peak RSS `After <= Before + 1 MiB`.
- **Sandbox Mode 2 (`--sandbox`) differential test:** run a fixed-budget `--sandbox` test with explicit `--max-steps` and `--max-bytes` (calibrated to the larger measured cost on either arm plus a 25% headroom margin, with exact step/byte measurements recorded in the review evidence) comparing pre-Wave-4A and Wave 4A on the changed `zlib-decompress-limit` and `gzip-decompress-limit` wrappers across three cases with exact public `(res/Result str str)` outcomes: (1) a favorable compressed stream (`Ok`), (2) a valid low-expansion stored stream (`Ok`), and (3) a `BTYPE == 3` / output-limit rejection (`Err "deflate: invalid block type"` / `Err "deflate: output exceeds limit"`).
- **Mobile Media fast + full + cross-revision + oracle/sanitizer gates:**
  - `make test-media` (`MEDIA_TESTS_OK`, 0 skips).
  - `MEDIA_TIER=full make test-media` PLUS explicit cross-revision comparison confirming identical `transcript`, `set`, and `outcomes` SHA-256 digests on `png_mutants_test` (both 2,000 fast and 100,000 full x `-O2` and `GC64K`) against pre-Wave-4A `main`.
  - Pinned oracle/sanitizer job: `ALIEN_MEDIA_DEPS_DIR=<deps> ./bench/media/run.aln --oracles --prebuilt-only <scratch-dir>` requiring `MEDIA_ORACLES_OK` with zero skips, zero unlisted divergences, and zero ASan/UBSan reports.
  - `make verify-media` (40 public Lean theorems, 0 drift).
- **Browser and downstream consumer suites (exact commands):**
  - `./build/alien-run tests/browser/run_browser_tests.aln` (all 17 V12 gates including 731/731 security assertions, 66/66 corpus, and live Node Gate 6 across all 5 Wasm32 profiles, with zero Gate 6 skips).
  - `./tests/run_pkg_test.aln png image archive git parquet pdf binfmt http2 bzip2xz dw` (covering `png_enc`, `archive`, `git_obj`/`git_pack`, `parquet_pages`, `pdf_filter`, `binfmt`, `http2_frame`, `xz_wire`, `dw/format`).
  - Web & streaming consumers: `./build/alien -O2 --lib-dir lib --file tests/stdlib/codec/compression_r54_regress_test.aln --run main`, plus `tests/web/w7_compress_req_pure_test.aln`, `tests/web/w8_compress_stream_pure_test.aln`, `tests/web/w7_static_conformance_test.aln`, `tests/web/pure_web_test.aln`, `tests/web/fuzz_w7_hostile_test.aln`, `tests/web/fuzz_w8_hostile_test.aln`, and `tests/stdlib/formats/pdf_r70_regress_test.aln`.
- **Repository hygiene gates:** `./build/alien-test --only 0`, `make check-test-hygiene`, `./build/alien-fmt --check lib/deflate.aln tests/stdlib/codec/deflate_test.aln tests/media/wasm_parity_test.aln bench/media/w4_deflate_bench.aln`, `./tools/scripts/sync-doc-links.aln --check`, `./bench/media/gen_charts.aln --check`, and OSS IP scan (`IP_HITS=0`, `EXPANDED_IP_HITS=0`).

### 5.2 Reproducible Performance Gate

A tracked benchmark script (`bench/media/w4_deflate_bench.aln`, registered in `tools/xa_run_tests_lib.aln`) runs matched Before (pre-Wave-4A `main` binary) vs After (Wave 4A candidate binary) arms interleaved in rotating order, compiled with the exact same `build/alien -O2` toolchain and pinned to one core (`taskset -c 4`), with 1 untimed warmup and `>= 5` rotating rounds (`>= 5` timed samples per round). It writes an auditable JSON artifact containing raw samples, per-round medians, median-of-round-medians, `base_spread = (max - min) / median` over Before round medians, CV%, input SHA-256 digests, and host loadavg before/after.

**Noise and publishability rule (parent Section 9.3):**
- Publication-grade Linux certification follows parent Section 9.3 verbatim: `loadavg < 0.10 * online CPUs`, verified CPU pinning (`taskset`), per-round loadavg recorded, and CV `< 3%` on both arms; any scored row that violates this rule is marked **incomplete** for publication.
- On shared devboxes where `loadavg >= 0.10 * online CPUs` or CV `>= 3%`, runs are explicitly labeled `exploratory: true` (ineligible for publication certification; never used to excuse regressions via inflated `base_spread`). For exploratory Wave 4A merge checks, no-regression tolerances cap `base_spread` at `5%`, and publication-grade results wait for a quiet window or Apple Silicon run.

**Pinned benchmark inputs (all frozen by exact SHA-256 digest in the JSON report, with decoded length and SHA-256 verified on both arms):**
- **All 8 parent scored PNG decode workloads:** `photo1080_rgb8.png`, `photo1080_rgb8_adam7.png`, `photo12mp_rgb8.png`, `sticker1024_rgba8.png`, `gray1080_g8.png`, `ui840_pal8.png`, `ui840_rgba8.png`, `ui840_rgb8.png` (both whole-PNG decode vs pre-Wave-4A Alien & libpng 1.6.59, AND extracted IDAT `zlib-decompress-limit` timing on the 4 core streams + 12 MP).
- **Parent Section 6.4 no-regression deflate workload classes (deterministic generated buffers, pinned SHA-256):**
  - **Stored/incompressible (literal-heavy):** 1 MiB deterministic `xorshift64` (seed `20261209`, little-endian 8-byte words) compressed as zlib & gzip.
  - **Match-heavy (all-zeros / RLE):** 1 MiB zero buffer compressed at level 6 as zlib & gzip.
  - **Tiny-block stress (raw DEFLATE):** one valid single raw DEFLATE stream containing 256 consecutive 256-byte dynamic blocks (255 non-final `BFINAL=0` dynamic blocks + 1 final `BFINAL=1` dynamic block, 64 KiB total decoded output), verifying exact decoded length (`65,536 B`) and SHA-256 digest on both arms.
  - **Multi-member tiny gzip:** 256 concatenated 256-byte gzip members (64 KiB total decoded output), verifying exact decoded length (`65,536 B`) and SHA-256 digest on both arms.
  - **Small boundary:** 512-byte deterministic pseudo-text buffer compressed as zlib and gzip.
  - **Real-world text/JSON gzip:** deterministic pinned snapshot of Alien source + JSON payloads (frozen SHA-256 across both arms).
- **1 MiB checksum payload:** the same deterministic 1,048,576-byte `xorshift64` seed-`20261209` buffer, timed for `deflate/crc32` and `deflate/adler32` in hardware-accelerated mode (x86-64 PCLMULQDQ / AVX2) AND forced-software mode (`ALIEN_NO_HW_MEDIA=1` on targets that honor it; marked unavailable on Apple Silicon), plus Wasm32 Node timing recorded diagnostically.

**Wave 4A blocking merge gates (median-of-round-medians, matched interleaved Before vs After):**
- **PNG IDAT `zlib-decompress-limit` geomean speedup:** `>= 1.15x` across the 4 core PNG IDAT streams (`photo1080_rgb8`, `sticker1024_rgba8`, `gray1080_g8`, `ui840_pal8`), with every stream `>= 1.10x` faster and `photo12mp_rgb8` `>= 1.10x` faster.
- **Section 6.4 no-regression gate:** none of the stored/incompressible, match-heavy RLE, 256-block raw DEFLATE, 256-member gzip, 512-byte boundary, or text/JSON gzip streams regress by more than `max(2%, min(5%, base_spread))`.
- **Whole-PNG decode gate (all 8 parent scored PNG workloads):**
  - No scored PNG decode workload regresses by more than `max(2%, min(5%, base_spread))` vs pre-Wave-4A Alien.
  - Blocking whole-PNG geometric-mean speedup across the 4 megapixel/UI core streams (`photo1080_rgb8`, `sticker1024_rgba8`, `gray1080_g8`, `ui840_pal8`) is `>= 1.06x` (an empirical floor grounded in prototype 1.15x-1.24x inflate gains across 32.9%-64.6% inflate shares).
  - Report exact Alien / libpng 1.6.59 ratios for all 8 scored PNG workloads; refresh `bench/media/results.json`, SVG charts (`docs/assets/bench/media/*.svg`), and `docs/benchmarks.md` in the same landing.
- **Hardware checksum gate (native x86-64 PCLMULQDQ / AVX2):** `>= 8.0x` speedup on 1 MiB `deflate/crc32` and `deflate/adler32` vs pre-Wave-4A `lib/deflate.aln` (with `ALIEN_NO_HW_MEDIA=1` and Wasm32 timings reported alongside).

## 6. Size Caps and File Inventory

- Modified library file: `lib/deflate.aln` (current 1,689 LOC -> projected ~1,630 LOC, net reduction of ~55 LOC, within 2,000-LOC cap; every top-level definition `<= 150` LOC; zero waivers).
- Modified/added test, benchmark, and doc files: `tests/stdlib/codec/deflate_test.aln`, `tests/media/wasm_parity_test.aln`, `bench/media/w4_deflate_bench.aln` (registered in `tools/xa_run_tests_lib.aln`), `bench/media/results.json`, `docs/assets/bench/media/*.svg`, `docs/benchmarks.md`, `docs/designs/media/alien-mobile-media-design.md` (W4A/W4B split note and anchor sync).
- Zero new `lib/` modules, zero `src/` edits, zero `lib/browser/` edits, zero crypto edits.
