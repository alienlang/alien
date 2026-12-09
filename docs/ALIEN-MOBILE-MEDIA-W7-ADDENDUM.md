# Alien Mobile Media W7 Addendum: VP8L Lossless Decode Optimization & 12 MP Limits

Status: Draft v1 (submitted for 3-way adversarial design review per `docs/DESIGN-REVIEW.md` prior to W7 implementation).

- **Parent design:** [`docs/ALIEN-MOBILE-MEDIA-DESIGN.md`](ALIEN-MOBILE-MEDIA-DESIGN.md) (Sections 2.5, 4.4, 7.2, 10.2 Wave 7).
- **Owned files in scope:** [`lib/webp_huffman.aln`](../lib/webp_huffman.aln), [`lib/webp_pixels.aln`](../lib/webp_pixels.aln), [`lib/webp_transform.aln`](../lib/webp_transform.aln), [`lib/webp_lossless.aln`](../lib/webp_lossless.aln), and additive limit ceiling update in [`lib/image_codec.aln`](../lib/image_codec.aln).
- **Out of scope:** `lib/webp_encode.aln` (Wave 9), VP8 lossy / `ALPH` / animation (Wave 8), `lib/deflate.aln` (Wave 4), `src/`, and existing `codec-default-limits` defaults (remain 8 MP / 32 MiB for all existing callers).

---

## 1. Post-W3 Measured Phase Profile (x86-64 Linux, CPU 4, `-O2`)

All three scored VP8L decode fixtures use multi-group spatial Huffman coding (`meta = 1, meta_shift = 5`, 32x32 tiles), and two use color caches (`cache_bits = 10` on `sticker1024_ll`, `cache_bits = 3` on `ui840_ll`). Because the existing fast loops (`fast-pixels` and `fast-pixels-const-a` in `lib/webp_pixels.aln`) require both `meta_shift == 0` and `cache_bits == 0`, they have a **0% hit rate** across the scored corpus:

- **`photo1080_ll` (1920x1080, 1,878,164 B; `cache_bits = 0, meta = 1, shift = 5`; transforms: `subtract-green`, `predictor`, `cross-color`):**
  - Alien `147.85 ms` vs libwebp `43.82 ms` (`3.37x`).
  - Phase split: entropy decode `54%` (`~80 ms`), inverse transforms `40%` (`~59 ms`), RGBA pack + double copy `6%` (`~9 ms`).
- **`sticker1024_ll` (1024x1024, 1,039,266 B; `cache_bits = 10, meta = 1, shift = 5`; transforms: `subtract-green`, `predictor`, `cross-color`):**
  - Alien `77.74 ms` vs libwebp `24.54 ms` (`3.17x`).
  - Phase split: entropy decode `58%` (`~45 ms`), inverse transforms `39%` (`~30 ms`), RGBA pack + copy `3%` (`~2 ms`).
- **`ui840_ll` (840x630, 69,872 B; `cache_bits = 3, meta = 1, shift = 5`; transform: `color-indexing`, 247 colors, `bundle_bits = 0`):**
  - Alien `9.13 ms` vs libwebp `3.12 ms` (`2.93x`).
  - Phase split: entropy decode `62%`, inverse transforms `25%`, RGBA pack + copy `13%`.

Root causes identified by direct inspection of `lib/webp_{huffman,pixels,transform,lossless}.aln`:

- `webp_pixels/pixel-loop` calls `group-at` on every pixel, executing a 64-bit integer division `(fx/ i w)` 2.07M times per 1080p frame, plus 4-5 cross-module `h/read-symbol` calls per pixel.
- `webp_huffman` uses a 9-bit flat table with a linear bit-by-bit `match-code` fallback for codes of length 10..15.
- `webp_transform` allocates a fresh 8 MiB `i32-vec` for every inverse transform (`undo-color`, `undo-predict`, `undo-green`), executes 3 signed divisions `(fx/ ... 32)` per pixel in `undo-color`, looks up the tile mode on every pixel, and makes ~15 cross-module `p/*` calls per pixel.
- `webp_lossless` packs RGBA into an 8 MiB `strbuf`, materializes an 8 MiB `str`, then allocates and copies into an 8 MiB `u8-vec` instead of writing directly via R1 `u8-vec-set-u32`.

---

## 2. Two-Level Pre-Checked Huffman Tables & CVE-2023-4863 Safety (`lib/webp_huffman.aln`)

### 2.1 Table Representation & Bit Packing

Replace the 9-bit flat table plus `levels`/`symbols` linear fallback with a **single packed `i32-vec` two-level lookup table** (`ROOT_BITS = 10`, `ROOT_SIZE = 1024`, `MAX_BITS = 15`, max secondary width `5` bits = `32` entries per primary prefix):

- **`Huff` struct:** `(struct Huff (single i64) (lut i32-vec))`.
  - Singleton tree (`single >= 0`, `lut` empty): consumes 0 bits and returns `single`.
  - Non-singleton tree (`single == -1`, `lut` non-empty, length `total >= 1024`):
    - **Primary leaf** (`len in 1..10`): `(sym << 4) | len`. Since `0 <= sym <= 2327` and `1 <= len <= 10`, the packed value is strictly in `[1, 37242]`, always positive in signed 32-bit `i32`, and distinguished by `(e & 15) > 0`.
    - **Primary link to secondary subtable** (`len in 11..15`): `(sub_off << 8) | (sub_bits << 4)` with low 4 bits equal to `0` (`(e & 15) == 0`), where `sub_bits = (e >> 4) & 15` is in `1..5` and `sub_off = e >> 8` is in `[1024, total - (1 << sub_bits)]`. Even at the theoretical worst case (`total <= 33792`), `sub_off << 8 <= 8,650,752 << 2^31 - 1`, so every entry is strictly positive in signed `i32` with zero sign-extension hazards.
    - **Secondary leaf** (`len in 11..15`): `(sym << 4) | (len - 10)` where `nb2 = e2 & 15` is in `1..5` and total code length is `10 + nb2` (in `11..15`).
- **Two-level lookup rule (exact truncation guard):**
  - Let `available = bitinput-end - p`. If `available <= 0`, return `-1`.
  - Load `word` (at least `min(available, 15)` valid LSB-first bits; bits above `available` zero-padded on tail reads).
  - Read `e = lut[word & 1023]` and `nb = e & 15`.
  - If `nb > 0`: accept iff `nb <= available`, returning `((p + nb) << 12) | (e >> 4)`, else `-1`.
  - If `nb == 0`: if `available <= 10`, return `-1` immediately (no secondary symbol can fit in `<= 10` bits!). Otherwise compute `sub_bits = (e >> 4) & 15`, `sub_off = e >> 8`, `idx2 = (word >> 10) & ((1 << sub_bits) - 1)`, read `e2 = lut[sub_off + idx2]`, `nb2 = e2 & 15`, `tot = 10 + nb2`, and accept iff `tot <= available`, returning `((p + tot) << 12) | (e2 >> 4)`, else `-1`.
  - Because `nb` and `10 + nb2` are strictly checked against `available`, zero-padding past `bitinput-end` can never manufacture a valid symbol from truncated input.

### 2.2 Pre-Allocation Kraft Validation & CVE-2023-4863 Bounds

Table construction in `build` executes in three strict, bounded phases:

1. **Histogram & Kraft validation (zero table allocation):**
   - Count `counts[0..15]` over `lens[0..n)`. Reject `nonzero == 0` (`"webp: empty Huffman tree"`). Return zero-bit singleton for `nonzero == 1`.
   - Walk `len = 1..15`: maintain canonical `first`, check `next = first + counts[len] <= (1 << len)` at every level (reject `"webp: oversubscribed Huffman tree"`), and verify `first == 65536` at `len = 16` (reject `"webp: incomplete Huffman tree"`).
   - No primary or secondary table memory is allocated until completeness and non-oversubscription are proven.
2. **Exact secondary sizing pass (over a 1,024-entry `u8-vec` `sec-bits`):**
   - For every canonical code of length `len in 11..15`, compute its 10-bit LSB-reversed prefix `pfx = rev_bits(code, len) & 1023` and set `sec_bits[pfx] = max(sec_bits[pfx], len - 10)` (in `1..5`).
   - Sum `total = 1024 + sum_{pfx=0..1023, sec_bits[pfx] > 0} (1 << sec_bits[pfx])`.
   - Mathematical bound: for any complete Kraft-sum-1 prefix tree of max length 15, every primary prefix `pfx` with `sec_bits[pfx] > 0` holds at least 2 symbols and `total <= 33,792` entries (`<= 135,168` bytes).
3. **Single exact allocation & fill:**
   - Allocate `(i32-vec-make total 0)` once.
   - Fill primary entries for `len in 1..10` (strided by `1 << len` across `0..1023`).
   - Assign sequential `sub_off` cursor starting at `1024` for each `pfx` with `sec_bits[pfx] > 0`, writing `(sub_off << 8) | (sec_bits[pfx] << 4)` into `lut[pfx]`.
   - Fill secondary entries for `len in 11..15`: given `rev = rev_bits(code, len)`, `pfx = rev & 1023`, `sub_off = lut[pfx] >> 8`, `sub_bits = (lut[pfx] >> 4) & 15`, `sub_len = 1 << sub_bits`, fill `(sym << 4) | (len - 10)` starting at `sub_off + (rev >> 10)` with stride `1 << (len - 10)` up to `sub_off + sub_len`.
   - Every secondary slot in `[sub_off, sub_off + sub_len)` is filled by the exact Kraft-sum-1 completeness invariant, leaving zero uninitialized `0` entries in any reachable subtable.

### 2.3 Multi-Group Aggregate Huffman Memory Cap

In `webp_pixels/read-groups`, track cumulative `lut` entry count across all groups decoded in one image (existing `count <= min(limit, 4096)` and `20 * count <= span_bits` checks remain unchanged). Reject with `"webp: Huffman tables exceed memory limit"` if cumulative `i32` entries across all groups in a decode exceed `4,194,304` (`16 MiB` total across all 5 trees x all groups), keeping worst-case Huffman working memory well inside the 256 MiB Wasm32 envelope.

### 2.4 Export Compatibility

`lib/webp_huffman.aln` keeps every existing export (`BitInput`, `make-bitinput`, `bitinput-data`, `bitinput-end`, `Huff`, `huff-single`, `huff-lut`, `read-bits`, `read-symbol`, `read-tree`, `span-bits`) with unchanged signatures and exact error/bit semantics.

---

## 3. Division-Free Multi-Group & Color-Cache Interior Pixel Loop (`lib/webp_pixels.aln`)

### 3.1 Tile-Coherent State & Zero Divisions

Replace the single-group-only `fast-pixels`/`fast-pixels-const-a` dispatch with a unified **tile-coherent interior pixel loop** that accelerates ALL VP8L streams (`meta_shift == 0` AND `meta_shift > 0`, `cache_bits == 0` AND `cache_bits in 1..11`):

- Track `(i, x, y)` explicitly alongside `tile_rem`:
  - When `meta_shift == 0`: `tile_rem = n - i` (single group for the entire raster).
  - When `meta_shift > 0`: at any token start `(x, y)`, `tile_end_x = min(w, ((x >> shift) + 1) << shift)` and `tile_rem = tile_end_x - x`.
  - Load active `Group` from `meta[(y >> shift) * stride + (x >> shift)]` and unbox its 10 fields (`g-one, g-lut, r-one, r-lut, b-one, b-lut, a-one, a-lut, d-one, d-lut`) **once per tile span** (e.g., once per 32 pixels for `shift = 5`), eliminating all 64-bit `(fx/ i w)` divisions from pixel decoding.
- **RFC 9649 multi-group boundary rule:**
  - Every literal, color-cache reference, or LZ77 match token uses the `Group` at its **first pixel** `(x, y)`.
  - After emitting a single pixel (literal or cache hit): `i += 1`, `x += 1`, `tile_rem -= 1`. When `tile_rem == 0`, if `x == w` advance `x = 0, y += 1`, then refresh `Group` and `tile_rem` via the outer tile dispatcher (zero division).
  - After emitting an LZ77 match of length `len`: advance `i += len`, `x += len`. If `x < tile_end_x`, stay in the same group with `tile_rem = tile_end_x - x`! Only when `x >= tile_end_x` normalize `(x, y)` (subtracting `w` while `x >= w`, or `dy = x / w; y += dy; x -= dy * w` once per multi-row match — rare) and refresh `Group` and `tile_rem`.

### 3.2 Safe 56-Bit Window & Two-Level Inline Decode

- Define `safe_end = bitinput-end - 64`.
- Whenever `p <= safe_end`:
  - `o = p >> 3` satisfies `o + 7 <= (bitinput-end >> 3)` (safe for 7-byte `bytes-u56-at` loads) AND at least 64 bits remain in the stream (`available >= 64`), so up to four 15-bit Huffman codes (max 60 bits) or a full 15-bit code + 11-bit extra bits can never cross `bitinput-end`.
  - **Inline 2-level symbol decode macro (`fast-huff-sym`):** reads `word = (bytes-u56-at s (p >> 3)) >> (p & 7)` (reusing the already-loaded word when consecutive channels stay within `<= 48` valid bits!), resolves 1-step primary hits (`nb > 0`) in one `i32-vec-ref` and 2-step secondary hits (`nb == 0`) in two `i32-vec-ref` loads — zero cross-module `h/read-symbol` calls!
  - **Literal fast path:** when `sym < 256`, decode R, B, A inline from the 56-bit word (reloading `bytes-u56-at` if total bits consumed would exceed 48, since `56 - 7 (max bit alignment) = 49` valid bits in one `bytes-u56-at` load!).
  - **Two specialized inner loops:**
    - `fast-tile-nocache`: `cache_bits == 0`, skips all cache hashing and writes (serves `photo1080_ll` and all non-cached streams).
    - `fast-tile-cache`: `cache_bits in 1..11`, inlines overflow-free 32-bit `hash` (`(0x1e35a7bd * argb) >> (32 - cache_bits)`) and updates `cache` on every emitted pixel in scan order (literals, cache hits, and every copied pixel of LZ77 matches).
  - **Cache-hit semantic invariant (RFC 9649 §4.2.1):** on a color-cache hit `sym >= 280`, read `v = cache[sym - 280]`, write `out[i] = v`, AND still call `cache[hash(v)] = v` (preserving exact RFC 9649 behavior even if an uninitialized nonzero cache slot containing `0` is referenced, which hashes to slot `0`).
  - **LZ77 copy fast path (`copy-match-nocache` / `copy-match-cache`):**
    - Validate `1 <= dist <= i` and `len <= n - i` before copying.
    - When `dist == 1`: read `v = out[i - 1]` once, fill `out[i .. i+len)` with `v`, and (when `cache_bits > 0` and `len >= 1`) write `cache[hash(v)] = v` once (mathematically identical to writing `v` `len` times).
    - When `dist >= 2`: copy `out[i + k] = out[i + k - dist]` in scan order `k = 0..len-1` (handling overlapping periodic runs identically to scalar), updating `cache` per pixel only in `copy-match-cache`.
- Once `p > safe_end`, exit cleanly to the checked tail loop (`pixel-loop-tail`) using `h/read-symbol` and `h/read-bits`, ensuring bit-exact truncation detection down to the very last bit.

---

## 4. In-Place, Tile-Hoisted, Division-Free Inverse Transforms (`lib/webp_transform.aln`)

### 4.1 In-Place Mutation & Ownership

- Add internal `decode-pixels-mut` in `lib/webp_pixels.aln` returning `(res/Result (pair !i32-vec i64) str)` (or carry affine `!i32-vec` through `transforms` and `inverses` in `lib/webp_transform.aln`) while preserving all existing exported function signatures.
- Execute `undo-predict!`, `undo-color!`, and `undo-green!` **in place** on the affine `!i32-vec`:
  - `undo-predict!` reads residual `buf[i]` and writes reconstructed pixel `buf[i]` after reading already-reconstructed neighbors `buf[i-1]`, `buf[i-w]`, `buf[i-w-1]`, `buf[i-w+1]` (all strictly `< i`).
  - `undo-color!` reads and overwrites `buf[i]` independently per pixel.
  - `undo-green!` reads and overwrites `buf[i]` independently per pixel (and remains deferred into RGBA output packing when `subtract-green` is the final inverse transform).
  - Only `unbundle` (when `bundle_bits > 0` expands packed width `ceil(w / 2^wb)` to `w`) allocates a new `!i32-vec` of `w * height` entries; when `bundle_bits == 0` (`wb == 0`, e.g., `ui840_ll` with 247 colors!), `unbundle-in-place!` maps `buf[i] = tab[green(buf[i])]` **in place** with zero allocation!
- Peak temporary allocation savings on 1080p: eliminates two 8 MiB `i32-vec` allocations (`16 MiB` saved on `photo1080_ll`, `8 MiB` saved on `sticker1024_ll`, `2 MiB` saved on `ui840_ll`).

### 4.2 Tile-Hoisted `undo-predict!` & Rightmost-Column Exactness

- Inline all channel arithmetic (`add-components`, `avg`, `sad`, `clamp-mix`, `signed32-pixel`, channel unpack/pack) using hygienic `#` macros inside `lib/webp_transform.aln` (zero cross-module `p/*` calls per pixel).
- Replace `clamp-mix` division `(if (fx< d 0) (fx- 0 (fx/ (fx- 0 d) 2)) (fx/ d 2))` with division-free `(fxshr (fx+ d (if (fx< d 0) 1 0)) 1)` (exact truncation-toward-zero for all `d in [-255, 255]`).
- **Border & tile-hoisting structure:**
  - **Row `y = 0`:** pixel `0` adds `0xFF000000`; pixels `x = 1..w-1` add `buf[i - 1]`.
  - **Rows `y = 1..height-1`:**
    - Pixel `x = 0` (at index `row_base = y * w`): adds `buf[row_base - w]`.
    - For each tile column `tx = 0..tw-1`: compute `x0 = (if (fx= tx 0) 1 (fxshl tx shift))` and `x1 = min(w, (tx + 1) << shift)`. If `x0 < x1`, read `mode = (tab[ty * tw + tx] >> 8) & 255` ONCE and dispatch directly to a tight mode-specialized inner loop (`pred-run-0!` .. `pred-run-13!`) over `[row_base + x0, row_base + x1)`!
    - **Rightmost column `x = w - 1` invariant (RFC 9649 §4.2.2):** for `x = w - 1` on row `y >= 1`, `i = y * w + (w - 1)`, so `i - w + 1 == y * w` — the ALREADY-DECODED `x = 0` pixel of row `y`! Because `x = 0` of row `y` is updated in place before the tile loop begins, reading `buf[i - w + 1]` gives the exact RFC 9649 `tr` neighbor for modes `3, 5, 9, 10` without any branch at `x = w - 1`. (A dedicated regression test explicitly pins `x = w - 1` across modes `3, 5, 9, 10`!)

### 4.3 Tile-Hoisted, Division-Free `undo-color!`

- For each tile `(tx, ty)`:
  - Read `k = tab[ty * tw + tx]` ONCE and unpack signed 8-bit multipliers `g2r = s8(k & 255)`, `g2b = s8((k >> 8) & 255)`, `r2b = s8((k >> 16) & 255)` ONCE per tile (every 16 or 32 pixels).
  - Run a tight inner loop over `[row_base + x0, row_base + x1)` computing:
    - `g_s = s8((v >> 8) & 255)`
    - `r_new = (((v >> 16) & 255) + ((g2r * g_s) >> 5)) & 255`
    - `b_new = ((v & 255) + ((g2b * g_s) >> 5) + ((r2b * s8(r_new)) >> 5)) & 255`
    - Write packed `signed32((v & 0xFF00FF00) | (r_new << 16) | b_new)` back to `buf[i]`.
  - Exactness: Alien's `fxshr` is arithmetic right shift (floor division by 32), matching both RFC 9649 §4.2.2 (`(int8_t t * int8_t c) >> 5`), `libwebp` `ColorTransformDelta`, and Alien's previous `(fx/ (fx* ...) 32)` identically for all `256 x 256` `(t, c)` byte pairs while replacing 3 divisions per pixel with 1-cycle shifts.

---

## 5. Direct R1 `u8-vec-set-u32` RGBA Output Pack (`lib/webp_lossless.aln`)

- Replace `rgba-buf` and `rgba-green-buf` (`strbuf-push-u32!` -> `strbuf-to-str` -> `u8-vec-copy-str`) with direct writes into `(u8-vec-make n 0)` using R1 `u8-vec-set-u32` (`rgba-u8!` and `rgba-green-u8!`).
- Eliminates the intermediate 8 MiB `strbuf` and 8 MiB string copy on 1080p while preserving exact straight-alpha RGB values under zero alpha.

---

## 6. Explicit 12 MP WebP Limits Without Changing 8 MP Defaults (`lib/image_codec.aln`, `lib/webp_lossless.aln`)

- **Backwards compatibility guarantee:** `c/codec-default-limits` stays at **8 MP / 32 MiB** (`8,388,608` pixels, `33,554,432` bytes), so `webp-lossless-decode`, `gif`, and `bmp` defaults do not change for any existing caller.
- **Additive 16 MP / 64 MiB hard ceiling in `lib/image_codec.aln`:**
  - Raise `codec-limits` upper clamp for `max-pixels` from `8,388,608` to `16,777,216` (`16 MP`) and `max-bytes` from `33,554,432` to `67,108,864` (`64 MiB`), and export `codeclimits-max-pixels`.
  - Add `webp-12mp-limits` export in `lib/webp_lossless.aln` returning `(c/codec-limits 16384 16384 16777216 67108864 67108864 2048 524288)` (covers 12 MP `4032x3024` = `12,192,768` pixels / `48,771,072` B RGBA8 cleanly inside Wasm32's 256 MiB envelope).
  - Add `decode-pixels-lim` in `lib/webp_pixels.aln` and `decode-transforms-for-rgba-lim` in `lib/webp_transform.aln` taking explicit `max-pixels` (clamped to `<= 16,777,216`), while keeping existing `decode-pixels`, `decode-transforms`, and `decode-transforms-for-rgba` delegating with `8,388,608`.
  - `decode-chunk` passes `(c/codeclimits-max-pixels lim)` to `decode-transforms-for-rgba-lim`, so default 8 MP calls still reject >8 MP images while explicit `webp-12mp-limits` calls decode up to 16 MP cleanly!

---

## 7. Verification, Security Tests, & Performance Gates

- **Bit-exactness & differential parity:**
  - All 16 golden VP8L fixtures in `tests/data/media/` bit-identical.
  - All 3 scored VP8L decode fixtures bit-identical to both plain and ASan/UBSan `libwebp` C oracles.
  - 100% transcript identity on `tests/media/vp8l_mutants_test.aln` (fast 2,000 and full 100,000 mutants across `-O2` and `GC64K`).
  - Live Wasm32 parity (`tests/media/wasm_parity_test.aln` `webp_lossless` + `media_decode` across all 4 `(wasm32-wasi | wasm32-web) x (simd | nosimd)` cells on pinned Node `v24.19.0` and Bun `1.3.11`).
- **Dedicated W7 regression & hostile tests (appended to `tests/gif_webp_test.aln` and `tests/gif_webp_hostile_test.aln`):**
  - CVE-2023-4863 hostile Huffman cases: oversubscribed 15-bit secondary subtables, incomplete non-singleton trees, max 2,328-symbol green+cache alphabet with 15-bit codes, truncated code-length repeats, and aggregate multi-group Huffman table entry cap (`> 4,194,304` entries rejected cleanly).
  - Bit-exact truncation at every bit offset `1..64` before `bitinput-end` (verifying 2-level secondary lookup never reads or accepts zero-padded bits past `bitinput-end`).
  - Multi-group LZ77 match crossing horizontal tile boundary and row boundary (verifying starting-pixel group selection per RFC 9649).
  - Color-cache overlapping backward reference (`dist < len`) AND uninitialized nonzero cache-slot hit (`hash(0) == 0` update invariant).
  - Rightmost-column `x = w - 1` predictor modes `3, 5, 9, 10` (verifying `tr = out[y * w]`) and exhaustive verification of `(fxshr (fx* a b) 5) == (fx/ (fx* a b) 32)` over all `256 x 256` signed byte pairs and division-free `clamp-mix` over all `[-255, 255]`.
  - 8 MP default rejection vs 12 MP (`webp-12mp-limits`) acceptance on a synthetic `4032x3024` lossless WebP image (compressed via RLE to ~10 KiB so the test runs in milliseconds).
- **Repository & proof gates:**
  - All 40 Lean 4 proofs (`make verify-media`), `make test-media`, `tests/gif_webp_test.aln`, `tests/gif_webp_hostile_test.aln`, `make check-test-hygiene`, `./build/alien-test --only 0` (every file `<= 2,000` LOC, every top-level def `<= 150` LOC, zero waivers), `alien-fmt --check`, `gen_charts --check`, `sync-doc-links --check`.
- **Performance targets (x86-64 Linux, CPU 4, matched Before vs After):**
  - Whole-decode geomean speedup `>= 2.0x` across the 3 scored VP8L decode fixtures (`photo1080_ll`, `sticker1024_ll`, `ui840_ll`) with zero regressions, targeting `photo1080_ll <= 55 ms` (closing the `3.37x` gap toward libwebp `43.8 ms`) and `sticker1024_ll <= 30 ms`.
