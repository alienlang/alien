# Alien Mobile Media: Wave 4 Addendum (Shared `deflate` Inflate & Checksum Speedup)

- **Status:** Draft v1.0 (for `alien browser` co-sign and 3-way adversarial design review)
- **Parent design:** [`docs/ALIEN-MOBILE-MEDIA-DESIGN.md`](ALIEN-MOBILE-MEDIA-DESIGN.md) (Sections 4.2, 6.4, 7.2, 10.2 W4, 13)
- **Target module:** [`lib/deflate.aln`](../lib/deflate.aln) (`--caps none --strict-types`, shared across PNG, Browser, Archive, Git, Parquet, PDF, and Web)
- **Companion consumers:** `lib/png_zlib.aln`, `lib/browser/{aml_bin,aml_bin_enc,decode,net,net_live,storage}.aln`, `lib/archive.aln`, `lib/git_{obj,pack}.aln`, `lib/parquet_pages.aln`, `lib/pdf_filter.aln`, `lib/web/compress_*.aln`

## 1. Motivation and Scope

Profiling PNG decode on the scored fixtures after Wave 3 (R1/R2/R3 adoption in owned PNG and camera modules) and Wave 7 (VP8L 2.11x decode speedup) shows that `lib/deflate.aln` inflate accounts for 57% to 66% of whole-file PNG decode time:

- `photo1080_rgb8.png` (1920x1080 RGB8): total 54.8 ms vs libpng 43.5 ms (1.26x); `inflate` is 35.4 ms (64.6%).
- `sticker1024_rgba8.png` (1024x1024 RGBA8): total 29.9 ms vs libpng 23.6 ms (1.27x); `inflate` is 19.2 ms (64.2%).
- `gray1080_g8.png` (1920x1080 Gray8): total 22.6 ms vs libpng 22.5 ms (1.00x); `inflate` is 10.9 ms (48.2%).
- `photo12mp_rgb8.png` (4032x3024 RGB8): total 344 ms vs libpng 263 ms (1.31x); `inflate` is 211 ms (61.3%).

An exact phase breakdown of `zlib-decompress-limit` on `photo1080_rgb8.png` (35.4 ms total) isolates four concrete, self-contained bottlenecks inside `lib/deflate.aln`:

- **Pure-Alien CRC-32 and Adler-32 (3.27 ms on 1080p PNG):** `crc32-update` still uses a pure-Alien slicing-by-4 loop (plus a redundant `archive_crc` 8 KiB static LUT import used once in `gz-wrap` and an 8 KiB dynamic table allocation per gzip stream), and `adler32-update` still uses a pure-Alien 4-byte loop (`adler-loop4`), even though hardware-accelerated pure (`0 caps`) R2 (`crc32-ieee-str`) and R3 (`adler32-update`) builtins are now landed on `main` (Adler-32 drops from 3.27 ms to 0.22 ms, 14.7x faster).
- **Hardcoded 4 KiB initial output buffer in `zlib-decompress-limit` and `gzip-decompress-limit` (~3.0 ms on 1080p PNG, ~22 ms on 12 MP PNG):** `zlib-decompress-limit` delegates to `zlib-decompress-at-limit`, which hardcodes `init-cap = 4096` regardless of compressed input length, triggering 11 to 14 doubling reallocations and `memcpy` passes on megapixel PNGs.
- **Recursive bit reversal and redundant secondary-table passes in `hb-build` (~3.65 ms across 193 dynamic blocks on 1080p PNG):** `hb-widths` and `hb-fast` invoke recursive `rev-bits` per symbol (700,000+ recursive calls per 1080p PNG), and `hb-build` runs the secondary-width, size, and link passes even when `max_len <= fb` (100% of code-length tables `ct` and most distance tables `dt`).
- **Slow-path exits on secondary Huffman codes inside `inf-codes` (54,328 exits on 1080p PNG, 34,150 on 1024px sticker):** whenever `inf-codes` encounters an 11..15-bit literal/length code (`e0 < 0`) or a 10..15-bit distance code (`de < 0`), it exits to `exit-inf-slow` -> `inf-codes-slow` -> `with-refill` -> `enter-inf-codes`, paying cross-function bit-buffer conversion overhead despite already holding >= 49 clean unread bits in `b`.

**Strict scope:** Wave 4 edits only `lib/deflate.aln` (plus tests, benchmarks, and docs). No public function signature, exported ADT/struct layout, capability requirement (`--caps none --strict-types`), or error message string in `lib/deflate.aln` changes. `lib/png_zlib.aln` already delegates all <= 64 MiB PNG streams to `deflate/zlib-decompress-limit` and inherits the speedup automatically. No compiler (`src/`), browser (`lib/browser/`), touch (`lib/touch/`), or crypto files are modified.

## 2. Public API, Compatibility, and Non-Goals

- **Zero API surface breakage:** every currently exported symbol of `lib/deflate.aln` retains its exact name, parameter types, return type, capability set (`--caps none --strict-types`), and error strings (`deflate: output exceeds limit`, `deflate: unexpected end of stream`, `deflate: invalid literal/length code`, `deflate: invalid distance code`, `deflate: invalid distance too far back`, `deflate: invalid block type`, `deflate: invalid stored block lengths`, `deflate: too many length or distance codes`, `deflate: invalid code length repeat`, `deflate: missing end-of-block code`, `deflate: trailing data after end of stream`, `deflate: block budget exceeded`, `zlib: *`, `gzip: *`).
- **Zero `DeflateErr` or work-budget regression:** `gzip-decompress-single` and `zlib-decompress-budget` retain their exact `InflateWork` block-accounting semantics (`data-left`, `empty-left`, `start`, `dynamic`), `DeflateErr` constructors, bounded `(imin cap (imax 64 (fx* 4 (len s))))` initial buffer sizing, and no-arena guarantee.
- **Zero decompression-bomb regression:** `tests/deflate_bomb_time.aln` (100 MiB raw, zlib, and gzip bombs) must continue to reject cleanly in `< 5 ms` without allocating past `min(lim, O(compressed_len))`.
- **Non-goals:**
  - Changing the encoder (`deflate-compress*`, `zlib-compress*`, `gzip-compress*`) algorithms or compression ratios (only `crc32`/`adler32` checksum calls inside `zlib-compress` and `gzip-compress` inherit R2/R3 automatically).
  - Adding `src/` compiler intrinsics, SIMD runtime calls, or new `!u8-vec`-returning public APIs to `lib/deflate.aln`.
  - Modifying `lib/deflate.aln` beyond the 2,000-line file cap or 150-line per-function cap (Wave 4 produces a **net reduction** of roughly 45 to 60 lines in `lib/deflate.aln`).

## 3. Detailed Design Changes in `lib/deflate.aln`

### 3.1 W4-A: Hardware-Accelerated Checksums (R2 `crc32-ieee-str` and R3 `adler32-update`)

- **`crc32-update` (`(crc32-update (crc i64) (s str)) -> i64`):**
  - Reduce `crc` modulo `2^32` via `(mod crc 4294967296)` (preserving Alien's existing handling of arbitrary negative and `>= 2^32` seeds) and delegate directly to the pure (`0 caps`) R2 builtin `(crc32-ieee-str (mod crc 4294967296) s 0 (len s))`.
  - Delete the pure-Alien CRC helpers (`crc-bits`, `crc-fill`, `crc-slice`, `crc-table`, `crc-loop1`, `crc-loop4`, `crc32-with`) and remove the `(import archive_crc :as crc)` import, replacing `(crc/crc32 data)` in `gz-wrap` with `(crc32 data)`.
  - Update `gz-fields` (`FHCRC` check) to call `(fxand (crc32-ieee-str 0 s h (fx- p3 h)) 65535)` directly over `s[h..p3)` with zero slice allocation and remove the `tb` parameter from `gz-fields`, `gz-header`, `gz-members`, `gzip-decompress-limit`, and `gzip-decompress-single`.
  - Edge-case parity: on `len == 0`, `(crc32-ieee-str seed "" 0 0)` returns `seed` unchanged, matching the previous `crc-loop1` identity.
- **`adler32-update` (`(adler32-update (adler i64) (s str)) -> i64`):**
  - Reduce `adler` modulo `2^32` via `(mod adler 4294967296)` and canonicalize both halves modulo `65521`:
    - `s0 = (fxor (fxshl (fxmod (fxshr a0 16) 65521) 16) (fxmod (fxand a0 65535) 65521))`
  - Canonicalization before invoking the R3 builtin is mandatory because the R3 runtime enforces canonical `a, b in 0..65520` and raises on non-canonical states, whereas `deflate/adler32-update` accepts any integer (including negative integers and values with `a >= 65521` or `b >= 65521`, reducing them mod `65521` even on empty input `""`).
  - For `(fx= (len s) 0)` return `s0`; otherwise call the R3 builtin `(adler32-update s0 s 0 (len s))` directly on `str` (zero copy).
  - Delete `adler-loop1` and `adler-loop4`.
- **Cross-target parity:** both `crc32-ieee-str` and `adler32-update` are core pure builtins supported on x86-64 (PCLMULQDQ / AVX2 with software fallback), AArch64 (PMULL / NEON with software fallback), and `wasm32` (software fallback, zero host imports).

### 3.2 W4-B: Input-Proportional, Cap-Bounded Initial `strbuf` Capacity

- **`zlib-decompress-limit` (`(zlib-decompress-limit (src str) (max-out i64)) -> (res/Result str str)`):**
  - Instead of delegating through `zlib-decompress-at-limit` with hardcoded `init-cap = 4096`, call `zlib-decompress-at-impl` with:
    - `lim = (clamp-limit max-out)`
    - `hint = (imin lim (imax 4096 (fx* (len src) 3)))` (saturating safe because `len src <= 64 MiB`, so `3 * len src <= 192 MiB`, well within 61-bit fixnum range, and strictly clamped to `lim <= 64 MiB`).
  - **Decompression-bomb safety:** initial allocation is strictly `<= min(lim, max(4096, 3 * compressed_bytes))`. A 100 MiB decompression bomb compressed to ~100 KiB allocates only ~300 KiB before hitting `lim` and returning `deflate: output exceeds limit` in `< 1 ms`. A truncated 12-byte stream with `max-out = 64 MiB` allocates only 4 KiB. A 1080p or 12 MP PNG whose `max-out` equals `expected` scanline bytes allocates exact `expected` in one shot with zero doubling copies.
- **`zlib-decompress-at-limit` and `zlib-decompress-at-ctx`:**
  - Keep their existing fixed initial capacities (`4096` and `65536` respectively) because `src` may be a large container (such as a Git packfile or PDF) holding a small embedded zlib stream at `offset`.
- **`gzip-decompress-limit` (`(gzip-decompress-limit (src str) (max-out i64)) -> (res/Result str str)`):**
  - For the first member (`k == 0`, starting at compressed offset `q`), pass `init-cap = (imin lim (imax 4096 (imin 16777216 (fx* (fx- (len src) q) 3))))` to `inflate-at-ctx`.
  - For subsequent members (`k > 0` or after an empty member), keep `init-cap = 4096` so concatenated streams of many tiny members never over-allocate.
- **`gzip-decompress-single` and `zlib-decompress-budget`:**
  - Keep `inflate-budget`'s exact existing `(imin cap (imax 64 (fx* 4 (len s))))` sizing unchanged.

### 3.3 W4-C: O(1) SWAR Bit Reversal and Flat-Table Fast Path in `hb-build`

- **SWAR `rev-bits` replacement (`rev15`):**
  - Replace recursive `rev-bits` with a 4-step branchless SWAR 16-bit reversal shifted right by `(fx- 16 k)`:
    - masks `21845` (`0x5555`), `13107` (`0x3333`), `3855` (`0x0F0F`), `255` (`0x00FF`).
  - Domain: every caller in `lib/deflate.aln` passes `cd in [0, 2^k - 1]` and `k in [1, 15]` (checked in `hb-build` via Kraft inequality `hb-left` and nonzero code length `l in 1..15`). All intermediate values stay in `[0, 65535]`.
  - Note: check all call sites of `rev-bits` in `lib/deflate.aln` (decoder `hb-widths`/`hb-fast` and any encoder code-reversal helpers); if the encoder also uses `rev-bits` with `k in [1, 15]`, it benefits too (verify exact domain `k in [1, 15]`; for `k == 0` guard or keep `rev15` called only for `l >= 1`).
- **Flat-table fast path (`hb-fast-flat`) in `hb-build`:**
  - `hb-build` already computes `c = hb-count`, `left = hb-left`, and `mx = hb-maxlen`.
  - Whenever `mx <= fb` (which holds for 100% of 7-bit code-length tables `ct`, 100% of fixed Huffman tables, and most 9-bit distance tables `dt`):
    - Skip `hb-widths`, `hb-size`, and `hb-links` completely.
    - Allocate `(i32-vec-make f 0)` directly (exact size `2^fb`) and fill via `hb-fast-flat`, which omits the `(fx<= l fb)` secondary-table branch on every symbol.
  - Whenever `mx > fb`: execute the exact existing two-level `hb-widths` / `hb-size` / `hb-links` / `hb-fast` path (using `rev15`).
  - Exact Kraft validation (`hb-left`), incomplete-set rules (`kind == 2` vs `kind in {0, 1}`), and error messages are unchanged.

### 3.4 W4-D: In-Loop Secondary Huffman Lookup in `inf-codes`

Inside `inf-codes`, entry requires BOTH `(fx<= bp lim-bits)` (where `lim-bits = (fxshl (fx- n 7) 3)`) AND `(fx<= (fx+ olen 258) lim)`. Therefore:
- At least `7` bytes (`56` bits) exist from `src[bp >> 3]`, and shifting right by `(bp & 7)` (`<= 7`) leaves **at least `49` clean unread input bits** in `b`.
- At least `258` bytes of output headroom exist below `lim`.

Wave 4 adds two strictly bounded in-loop secondary lookups without exiting to `exit-inf-slow`:

1. **Secondary distance lookup inside the primary-length match branch (`e0 >= 4112`, `sym in 257..285`):**
   - Primary literal/length code length `ll <= 10` and length extra bits `lx <= 5`, so `lu = ll + lx <= 15`.
   - `b1 = (fxshr b lu)` therefore contains **at least `49 - 15 = 34` clean unread bits**.
   - Lookup `rd = (i32-vec-ref dt (fxand b1 511))`. If `rd < 0`, resolve the secondary entry inline via `(hd-sub dt rd (fxshr b1 9))`.
   - Maximum distance code length `dl <= 15` plus maximum distance extra bits `dx <= 13` gives `du = dl + dx <= 28 <= 34`.
   - Maximum total bits consumed in one match iteration is `10 + 5 + 15 + 13 = 43 <= 49`, leaving **6 bits of guaranteed unread headroom** inside the single `bytes-u56-at` load.
   - Validation is identical to `inf-match`: require `(and (fx> de 0) (fx<= (fxand (fxshr de 4) 31) 29))`; if `dist > olen`, fail with `"deflate: invalid distance too far back"`; otherwise push backref `(strbuf-push-backref! out dist ln)` and continue in `inf-codes`. Any invalid `de == 0` or `ds > 29` falls back to `exit-inf-slow` to preserve exact error ordering and messages.
2. **Secondary literal lookup (`e0 < 0`):**
   - Resolve `es = (hd-sub lt e0 (fxshr b 10))`.
   - Secondary literal code length is `11..15 <= 49` bits (34 bits of guaranteed headroom).
   - If `(and (fx> es 0) (fx< es 4096))` (valid literal symbol `0..255`), push 1 byte via `(strbuf-push-byte! out (fxshr es 4))` (`olen + 1 <= olen + 258 <= lim`), advance `bp` by `(fxand es 15)`, and continue directly in `inf-codes`.
   - Otherwise (invalid code `es == 0`, EOB `sym == 256`, or secondary length `sym >= 257`), fall through to `exit-inf-slow`.

**Invariant preservation:**
- `inf-codes` NEVER consumes EOB (`sym == 256`), so `inf-finish-block` and `InflateWork` accounting execute identically for every block.
- `inf-codes` NEVER reads past `bp + 49 <= n * 8`, so truncated streams always exit cleanly to `exit-inf-slow` -> `inf-codes-slow` and report exact `"deflate: unexpected end of stream"`.
- `inf-codes` NEVER writes past `lim`, so decompression bombs always exit to `exit-inf-slow` -> `inf-codes-slow` and report exact `"deflate: output exceeds limit"`.

## 4. Browser Coordination and Wasm32 Binary-Size Budget

`lib/deflate.aln` is imported by `lib/browser/{aml_bin,aml_bin_enc,decode,net,net_live,storage}.aln` and linked into AlienBrowser's Wasm32 profiles (`examples/alien_browser/browser_wasm*.aln`).

Baseline stripped Wasm32 sizes on `main` (`44ec3c1ab`):
- `browser_wasm_core.wasm` (Core, zero deflate): `538,051 B` (gate `< 614,400 B` / 600 KiB).
- `browser_wasm_slim.wasm` (Slim): `1,081,879 B` (gate `< 1,258,291 B` / 1.2 MiB).
- `browser_wasm.wasm` (Full, 43 exports): `5,659,412 B`.

**Wasm32 size gate for Wave 4:**
- Removing pure-Alien CRC-32/Adler-32 loops and dropping the `archive_crc` 8 KiB static LUT import from `lib/deflate.aln` is expected to produce a **net size decrease** (or `<= +2 KiB` hard ceiling if runtime CRC/Adler routines are newly linked) on `browser_wasm.wasm` and `browser_wasm_slim.wasm`, and `0 B` change on `browser_wasm_core.wasm`.
- Blocking browser gates before merging Wave 4:
  - `browser_wasm_core.wasm` stripped `< 614,400 B`, zero imports.
  - `browser_wasm_slim.wasm` stripped `< 1,258,291 B`, zero imports.
  - `browser_wasm.wasm` stripped `<= baseline + 2,048 B` (target: strictly smaller than `5,659,412 B`), zero imports, 43/43 exports, 15-reload + 20-scroll Wasm32 soak (`peakMem < 96 MiB`, `memEnd <= mem3 + 4 MiB`).
  - Full `tests/browser/run_browser_tests.aln` (all 17 V12 gates, including 731/731 security assertions, corpus 66/66, and Wasm32 profiles) passing cleanly.
- **Co-sign requirement:** `@agent:yariv.browser` co-signs this addendum before Wave 4 touches `lib/deflate.aln`.

## 5. Verification Plan and Acceptance Gates

### 5.1 Correctness and Security Gates (Zero Regressions)

- **Deflate family suite:** `./tests/run_pkg_test.aln deflate` passing across all compiler modes (`-O1`, `-O2`, `--caps none --strict-types`), AArch64 (`qemu-aarch64` if available), real-file compression ratios (`lib/deflate.aln`, `bench/ml/results.json`, `docs/language-guide.md`), and `tests/deflate_bomb_time.aln` (`< 5 ms` for 100 MiB raw/zlib/gzip bombs).
- **New targeted Wave 4 regression tests in `tests/deflate_test.aln`:**
  - `crc32-update` and `adler32-update` edge cases: empty string `""`, negative seeds (`-1`, `-100000`), `>= 2^32` seeds, non-canonical Adler-32 seeds (`a = 65521..65535`, `b = 65521..65535`), multi-chunk streaming equivalence against single-shot `crc32`/`adler32`.
  - Gzip `FHCRC` valid and 1-bit corrupted header CRC checks; multi-member gzip with tiny members (`>= 100` members) verifying no over-allocation.
  - Dynamic blocks with secondary 11..15-bit literal codes (`e0 < 0`), secondary 10..15-bit distance codes (`de < 0`), exact 43-bit max-width primary-len + secondary-dist match (`ll=10, lx=5, dl=15, dx=13`), and exact `bp == lim-bits` / `bp == lim-bits + 1` fast-to-slow handoff boundary with truncated input (verifying exact `"deflate: unexpected end of stream"`).
  - Exact `olen + ln == lim` (accepted) and `olen + ln == lim + 1` (rejected with `"deflate: output exceeds limit"`) across both `zlib-decompress-limit` and `deflate-decompress-limit`.
  - `gzip-decompress-single` and `zlib-decompress-budget` work-budget (`DeflateWorkBudget`), output-limit (`DeflateOutputLimit`), trailing-data (`DeflateTrailing`), and corrupt-checksum (`DeflateCorrupt`) checks.
- **Downstream suites:**
  - `make test-media` (100% verbatim transcript parity on `png_mutants_test` `main` 2,000 + `main-full` 100,000 x `-O2` & `GC64K`, `golden_test` 69/69 PNG, `wasm_parity_test` 19 probes x 4 cells x 2 engines Node/Bun).
  - `tests/png_test.aln`, `tests/image_test.aln`, `tests/archive_test.aln`, `tests/git_test.aln`, `tests/parquet_hostile_test.aln`, `tests/pdf_r70_regress_test.aln`, `tests/compression_r54_regress_test.aln`, and `tests/web/*compress*` / `tests/web/fuzz_w7_*` / `tests/web/fuzz_w8_*`.
  - `tests/browser/run_browser_tests.aln` (browser security, regress, corpus, and Wasm32 size/soak gates).
  - `make verify-media` (40 public Lean theorems, zero drift), `make check-test-hygiene`, `./build/alien-test --only 0`, `alien-fmt --check`, `sync-doc-links --check`, `gen_charts.aln --check`.

### 5.2 Performance Gate (Matched Interleaved CPU-Pinned Before vs After)

Prototype measurements (`w4_shootout.aln`, CPU 4, 3 interleaved rounds) on `zlib-decompress-limit` already demonstrate:
- `photo1080_rgb8.png`: `35.16 ms -> 29.82 ms` (`-15.2%`)
- `sticker1024_rgba8.png`: `22.68 ms -> 18.29 ms` (`-19.4%`)
- `gray1080_g8.png`: `12.96 ms -> 11.04 ms` (`-14.8%`)
- `ui840_pal8.png`: `1.67 ms -> 1.42 ms` (`-15.0%`)
- `photo12mp_rgb8.png`: `240.20 ms -> 187.87 ms` (`-21.8%`)

**Wave 4 blocking merge gates (matched interleaved CPU-pinned Before vs After on `main`):**
- **Inflate phase speedup:** `>= 1.15x` geometric-mean speedup on `zlib-decompress-limit` across the 4 scored megapixel/UI PNG IDAT streams (`photo1080_rgb8`, `sticker1024_rgba8`, `gray1080_g8`, `ui840_pal8`), with every stream `>= 10%` faster and zero regressions on `photo12mp_rgb8` or gzip text/JSON streams.
- **Whole-PNG decode speedup:** measurable improvement on every scored PNG decode row vs pre-Wave 4 baseline (`<= 1.00x` ratio on `gray1080_g8` and `ui840_pal8` where applicable, closing the remaining gap on `photo1080_rgb8` and `sticker1024_rgba8`), with `bench/media/results.json`, SVG charts, and `docs/benchmarks.md` refreshed in the same merge.
- **Checksum speedup:** `>= 8x` faster 1 MiB `deflate/crc32` and `deflate/adler32` vs pre-Wave 4 `lib/deflate.aln`.
- **Honest gap reporting (per parent design Section 10.2 W4 & Section 11):** any remaining PNG decode gap vs libpng/zlib after Wave 4 (attributable to Alien's out-of-line `rt_b_strbuf_push_*` register-clobbering calls inside `inf-codes`) is recorded honestly with measured disassembly evidence and forwarded to the compiler owners as a future runtime/inlining opportunity rather than blocking Wave 4.

## 6. Size Caps and File Inventory

- Modified implementation file: `lib/deflate.aln` (current 1,689 LOC -> projected ~1,635 LOC, well within 2,000-LOC file cap; every top-level definition `<= 150` LOC; zero waivers).
- Modified test/bench/doc files: `tests/deflate_test.aln`, `bench/media/results.json`, `docs/assets/bench/media/*.svg`, `docs/benchmarks.md`, `docs/ALIEN-MOBILE-MEDIA-DESIGN.md` (status/anchor sync only).
- Zero new `lib/` modules, zero `src/` edits, zero `lib/browser/` edits, zero crypto edits.
