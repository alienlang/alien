# Alien Mobile Media W7 Addendum: VP8L Lossless Decode Optimization & Explicit 16 Mi-Pixel WebP Limits

- **Status:** Approved v1 (unanimous 3-way adversarial design review per `docs/design-review.md`; resolves `R5-1`).
- **Parent design:** [`docs/designs/media/alien-mobile-media-design.md`](alien-mobile-media-design.md) (Sections 0, 2.5, 4.4, 7.1, 7.2, 7.4, 9.3, 9.4, 10.2 Wave 7).
- **Owned files in scope:** [`lib/webp_mods/webp_huffman.aln`](../../../lib/webp_mods/webp_huffman.aln), [`lib/webp_mods/webp_pixels.aln`](../../../lib/webp_mods/webp_pixels.aln), [`lib/webp_mods/webp_transform.aln`](../../../lib/webp_mods/webp_transform.aln), [`lib/webp_mods/webp_lossless.aln`](../../../lib/webp_mods/webp_lossless.aln), and an additive WebP-only limit constructor in [`lib/image_mods/image_codec.aln`](../../../lib/image_mods/image_codec.aln).
- **Out of scope:** `lib/webp_mods/webp_encode.aln` (Wave 9), VP8 lossy / `ALPH` / animation (Wave 8), `lib/compressors_mods/deflate.aln` (Wave 4), `src/`, and existing `codec-limits` / `codec-default-limits` clamps (preserved at 8,388,608 pixels / 32 MiB so no GIF, BMP, `media_decode`, or `browser/decode` caller widens).

---

## 1. Post-W3 Measured Phase Profile (x86-64 Linux, CPU 4, `-O2`)

- All three scored fixtures use multi-group Huffman (`meta = 1, meta_shift = 5`, 32x32 tiles), two with color caches (`cache_bits = 10` on `sticker1024_ll`, `cache_bits = 3` on `ui840_ll`); shipped `fast-pixels` / `fast-pixels-const-a` require `meta_shift == 0` and `cache_bits == 0`, so they hit **0%** of the corpus.
- Alien vs `libwebp 1.6.0`: `photo1080_ll` `3.37x` (entropy `54%`, transforms `40%`, RGBA pack + double copy `6%`), `sticker1024_ll` `3.17x` (`58%` / `39%` / `3%`), `ui840_ll` `2.93x` (`color-indexing`, 247 colors, `bundle_bits = 0`; `62%` / `25%` / `13%`).
- Root causes in `lib/webp_mods/webp_{huffman,pixels,transform,lossless}.aln`: `webp_pixels/pixel-loop` calls `group-at` per pixel (`(fx/ i w)` 2.07M times per 1080p frame) plus 4 to 5 `h/read-symbol` calls.
  - `webp_huffman` uses a 9-bit flat table with bit-by-bit `match-code` fallback for 10..15-bit codes; `webp_transform` allocates a fresh 8 MiB `i32-vec` per inverse transform (`undo-color`, `undo-predict`, `undo-green`), does 3 `(fx/ ... 32)` per pixel in `undo-color`, per-pixel tile lookups, ~15 `p/*` calls.
  - `webp_lossless` packs via 8 MiB `strbuf` -> `str` -> `u8-vec` instead of R1 `u8-vec-set-u32`.

---

## 2. Adaptive Two-Level Pre-Checked Huffman Tables & CVE-2023-4863 Safety (`lib/webp_mods/webp_huffman.aln`)

### 2.1 Public Boundary Validation & Representation

- **`BitInput` span validation:** private constructor (no shadowing); `make-bitinput` clamps `end` to `[0, (len(data) << 3)]`. `read-bits` validates `0 <= n <= 24`, `p >= 0`, `n <= span-bits(in, p)` before any load (returning `-1` for `n < 0`, `n > 24`, negative `p`, or truncation); `read-symbol` returns `-1` for `p < 0` or `p > (bitinput-end in)`.
- **Alphabet domain validation:** `read-tree` and `read-tree-budget` reject `n < 1` or `n > 2328` (green + 11-bit cache `280 + 2048 = 2328`) with `"webp: invalid Huffman alphabet size"` before any allocation.
- **Adaptive `Huff` two-level packed `i32-vec` representation:** `(struct Huff (single i64) (root-bits i64) (mask i64) (table i32-vec))` (private `make-huff`; callers use `Huff` and `huff-*` accessors).
  - **Singleton tree (`single >= 0`, `root-bits = 0`, `mask = 0`, `table` empty):** consumes 0 bits, returns `single`.
  - **Non-singleton tree (`single == -1`):** `root_bits = min(10, max_len)` (`1 <= root_bits <= 10`, `root_size = 1 << root_bits`, `mask = root_size - 1`); a 2-symbol `max_len = 1` tree takes `2` entries (`8` bytes), not `1,024` (`4,096` bytes).
  - **Primary leaf** (`len in 1..root_bits`): `(sym << 4) | len`; `0 <= sym <= 2327`, `1 <= len <= 10`, so value in `[1, 37242]`, positive `i32`, `(e & 15) > 0`.
  - **Primary link to secondary subtable** (only when `max_len > 10`, so `root_bits == 10`, `root_size == 1024`): `(sub_off << 8) | (sub_bits << 4)` with `(e & 15) == 0`, `sub_bits = (e >> 4) & 15` in `1..5`, `sub_off = e >> 8` in `[1024, total - (1 << sub_bits)]`; `total <= 33792` gives `sub_off << 8 <= 8,650,752 < 2,147,483,647`, no sign-extension hazard.
  - **Secondary leaf** (`len in 11..15`): `(sym << 4) | (len - 10)`; `nb2 = e2 & 15` in `1..5`, total length `10 + nb2`.
- **Export compatibility (`huff-lut` vs `huff-table`):** `lib/webp_mods/webp_pixels.aln` is the sole `huff-lut` caller; unchanged signatures for `BitInput`, `make-bitinput`, `bitinput-data`, `bitinput-end`, `Huff`, `huff-single`, `read-bits`, `read-symbol`, `read-tree`, `span-bits`; new `huff-root-bits`, `huff-mask`, `huff-table`, `read-tree-budget`.
  - `huff-lut` returns an empty `i32-vec` for singletons (`single >= 0`) and a 512-entry 9-bit flat view (`0` for codes > 9 bits) for non-singletons, materialized only when called (zero decoder cost).

### 2.2 Exact `read-symbol` Ordering, Singleton Policy, & Truncation Guard

1. `p < 0` or `p > (bitinput-end in)`: return `-1` (exact-EOF `p == end` allowed for zero-bit singletons).
2. `(huff-single h) >= 0`: return `((p << 12) | single)` (even with `available == 0` at `p == end`, per RFC 9649).
3. `available = (bitinput-end in) - p`; `available <= 0`: return `-1`.
4. Load `word` with `>= min(available, 15)` valid LSB-first bits (`bytes-u32-at` when `(p >> 3) + 4 <= (end >> 3)`, else a checked tail load zero-padded above `available`).
5. `e = table[word & mask]`, `nb = e & 15`. If `nb > 0`: accept iff `nb <= available`, returning `((p + nb) << 12) | (e >> 4)`, else `-1`. If `nb == 0`: `available <= 10` -> `-1`; else `sub_bits = (e >> 4) & 15`, `sub_off = e >> 8`, `idx2 = (word >> 10) & ((1 << sub_bits) - 1)`, `e2 = table[sub_off + idx2]`, `nb2 = e2 & 15`, `tot = 10 + nb2`; accept iff `tot <= available`, returning `((p + tot) << 12) | (e2 >> 4)`, else `-1`.

- **Singleton normalization compatibility:** duplicate `simple-tree` symbols collapse to one zero-bit symbol (`a == b -> single(a)`); in `normal-tree`, as libwebp and the existing decoder (100% mutant transcript parity), a single nonzero length in `1..15` builds a zero-bit singleton (tested in Section 7).

### 2.3 Pre-Allocation Kraft Validation, CVE-2023-4863 Bounds, & Entry Budget

`build-budget` runs three pre-allocation phases:

1. **Histogram & Kraft validation (zero table allocation):** count `counts[0..15]` over `lens[0..n)`; `nonzero == 0` -> `"webp: empty Huffman tree"`; `nonzero == 1` -> zero-bit singleton (0 entries charged). Walk `len = 1..15` with canonical `first`, requiring `next = first + counts[len] <= (1 << len)` (`"webp: oversubscribed Huffman tree"`), tracking `max_len` (highest `len` with `counts[len] > 0`), and `first == 65536` at `len = 16` (`"webp: incomplete Huffman tree"`).
2. **Exact sizing & pre-allocation budget check:** `root_bits = min(10, max_len)`, `root_size = 1 << root_bits`. `max_len <= 10`: `total = root_size` (no subtables, no 1,024-byte `sec-bits` scratch). `max_len > 10`: scan length-`11..15` codes over a 1,024-byte `sec-bits` `u8-vec`, `sec_bits[pfx] = max(sec_bits[pfx], len - 10)` for `pfx = rev_bits(code, len) & 1023`; `total = 1024 + sum_{sec_bits[pfx] > 0} (1 << sec_bits[pfx])` (`<= 33,792`).
   - Compare `total` with caller `rem-entries` **before** `(i32-vec-make total 0)`; `total > rem-entries` -> `(res/Err "webp: Huffman tables exceed memory limit")` without allocating.
3. **Single exact allocation & complete fill:** one `(i32-vec-make total 0)`; fill primary leaves (`1..root_bits`), assign disjoint sequential `sub_off` from `1024` per `pfx` with `sec_bits[pfx] > 0`, fill secondary leaves (`11..15`). Kraft completeness (`first == 65536`) initializes every reachable slot in `[0, total)`.

- **Decode-wide cumulative decoding-LUT budget (`MAX_HUFF_ENTRIES = 8,388,608` `i32` entries = `32 MiB`):** `rem-huff` threads through every `decode-pixels-owned` / `read-groups` / `read-group` / `read-tree-budget` call of one decode (main image and palette, predictor, cross-color, entropy sub-images; Section 4.1 returns it in trailer slot `out[len - 1]`).
  - It charges only the **decoding Huffman tables** (5 trees per group); each transient 19-symbol code-length tree in `normal-tree` has max length `7` (`<= 128` entries = `512` bytes, dead after parsing) and is bounded separately at `<= 512` bytes peak, not charged to `rem-huff`.
  - Adversarial streams above `8,388,608` entries are rejected **pre-allocation** with `"webp: Huffman tables exceed memory limit"`, a documented divergence class in `bench/media/divergences.manifest` with a dedicated fixture (Design Section 7.4), tested below, at, and above the boundary.

---

## 3. Division-Free Multi-Group & Color-Cache Interior Pixel Loop (`lib/webp_mods/webp_pixels.aln`)

### 3.1 Tile-Coherent State, Completion-First Exit, & Zero Divisions

- Replace `fast-pixels`/`fast-pixels-const-a` with one **tile-coherent interior pixel loop** for ALL VP8L streams (`meta_shift == 0` AND `meta_shift > 0`, `cache_bits == 0` AND `cache_bits in 1..11`).
- **Completion-first invariant (prevents out-of-range `meta` indexing on exact tile-height multiples):** on EVERY loop entry and after EVERY literal, cache hit, or LZ77 match, check `(fx= i n)` FIRST and return **before** any `(x, y)` normalization, `meta` lookup, or bit read.
- **Explicit coordinates & horizontal tile countdown:** keep `(i, x, y)` and `tile_end_x`: `meta_shift == 0` -> `tile_end_x = w` (never indexes `meta`); `meta_shift > 0` -> at token start with `i < n`, `tile_end_x = min(w, ((x >> shift) + 1) << shift)` and `Group` from `meta[(y >> shift) * stride + (x >> shift)]` (in bounds since `i < n` gives `0 <= x < w`, `0 <= y < height`).
  - Unbox `g-one, g-mask, g-tab`, `r-one, r-mask, r-tab`, `b-one, b-mask, b-tab`, `a-one, a-mask, a-tab`, `d-one, d-mask, d-tab` ONCE per tile span (once per 32 pixels at `shift = 5`), removing all `(fx/ i w)` divisions.
- **RFC 9649 multi-group boundary rule:** each literal, cache hit, or match uses the `Group` at its start `(x, y)`.
  - After 1 pixel: `i1 = i + 1`; `i1 == n` -> return; else `x1 = x + 1`; `x1 < tile_end_x` stays in the tile loop; `x1 == tile_end_x` wraps `x2 = (if (fx= x1 w) 0 x1)`, `y2 = (if (fx= x1 w) (fx+ y 1) y)` and refreshes `Group`.
  - After a match of length `len`: `i1 = i + len`; `i1 == n` -> return; else `x1 = x + len`; `x1 < tile_end_x` stays; only when `x1 >= tile_end_x`, normalize `(x2, y2)` (`dy = x1 / w`, `y2 = y + dy`, `x2 = x1 - dy * w`, rare multi-row) and refresh `Group`.

### 3.2 Proven Safe 56-Bit Window, Pre-Decode Reload Invariant, & Exact Color-Cache Hash

- **Strict safe-window invariant (eliminates any possibility of mid-token OOB `bytes-u56-at`):** max token widths under RFC 9649: literal `15 (G) + 15 (R) + 15 (B) + 15 (A) = 60` bits; match `15 (G len prefix, sym 279) + 10 (len extra) + 15 (D dist prefix, dsym 39) + 18 (dist extra) = 58` bits. `bytes-u56-at s (q >> 3)` reads `[q >> 3 .. (q >> 3) + 7)` and, after shifting by `(q & 7) <= 7`, gives **`49` valid bits** (`56 - 7`).
  - **`safe_end = bitinput-end - 128`** (16 bytes before `bitinput-end`; `bitinput-end <= (len(s) << 3)` by Section 2.1).
  - **Proof (any, incl. non-byte-aligned, logical `end`):** a token starting at `p <= end - 128` has every cursor `q <= p + 60 <= end - 68`; `(end - 68) >> 3 <= (end >> 3) - 8` for all `end` (incl. `end & 7 in 4..7`: `((8k + 7) - 68) >> 3 = k - 8`), so `(q >> 3) + 7 <= (end >> 3) - 1 < (end >> 3) <= len(s)`: every reload is in bounds by `>= 1` byte, never past `bitinput-end`.
  - **Pre-decode reload threshold:** keep `w` (shifted 56-bit word) and `used`; before ANY Huffman decode (max 15 bits), if `used > 34` (`49 - used < 15`) reload `w = (bytes-u56-at s (q >> 3)) >> (q & 7)`, `used = 0`; before `eb` extra bits (`eb <= 18`), reload if `used + eb > 49`.
  - Inside `fast-huff-sym`: check `one >= 0` FIRST (zero-bit singleton; never indexes empty `table`), else `e = table[w & mask]`, `nb = e & 15`; `nb > 0` consumes `nb` (`sym = e >> 4`), else `sub_bits = (e >> 4) & 15`, `sub_off = e >> 8`, `e2 = table[sub_off + ((w >> 10) & ((1 << sub_bits) - 1))]`, consume `10 + (e2 & 15)` (`sym = e2 >> 4`).
  - Once `p > safe_end`, exit before the next token into checked `pixel-loop-tail` (`h/read-symbol`, `h/read-bits`), keeping bit-exact truncation detection to the final bit.
- **Two specialized tile loops & exact modulo-32-bit color-cache hash (RFC 9649 Section 3.6.2.3):** `fast-tile-nocache` (`cache_bits == 0`) has zero cache work; `fast-tile-cache` (`cache_bits in 1..11`) inlines the existing overflow-free hash: `lo = (argb & 65535) * 506832829`, `hi = (((argb >> 16) & 65535) * 506832829 & 65535) << 16`, `idx = ((lo + hi) & 4294967295) >> (32 - cache_bits)`.
  - `cache[idx] = v` on every emitted pixel in scan order: literals, cache hits (keeping RFC 9649 Section 3.6.2.3 re-insertion of an untouched zero slot into `hash(0) = 0`), and LZ77 copies.
- **LZ77 copy fast paths (`copy-match-nocache` / `copy-match-cache`):** validate `1 <= dist <= i` and `1 <= len <= n - i` first.
  - `dist == 1`: read `v = out[i - 1]` once, fill `out[i .. i + len)`, and (in `copy-match-cache`, `len >= 1`) write `cache[hash(v)] = v` once, exactly equivalent to `len` inserts since no cache reads intervene (Parent Design Section 4.4 cache-order rule).
  - `dist >= 2`: `out[i + k] = out[i + k - dist]` in scan order `k = 0..len-1` (overlapping runs as scalar), per-pixel cache updates in `copy-match-cache`.

---

## 4. Legal Affine In-Place, Tile-Hoisted, Division-Free Inverse Transforms (`lib/webp_mods/webp_transform.aln`)

### 4.1 Type-Legal Single-Owner Affine Handoff & Deferred Raster Allocation

- `!T` is allowed only on top-level parameters and returns (passing consumes; nested `!` in `pair`, `Result`, `values` is rejected). For zero-copy FBIP transforms under `--caps none --strict-types` with **deferred raster allocation** (no raster until cache header, entropy sub-image, group count, and all Huffman tables validate), `lib/webp_mods/webp_pixels.aln` exports `decode-pixels-owned` (`decode-pixels` and `decode-pixels-lim` unchanged):
  - `(def decode-pixels-owned ((in h/BitInput) (p i64) (w i64) (height i64) (main bool) (limit i64) (max-pixels i64) (rem-huff i64)) -> !i32-vec)`
  - **Phase 1 (zero raster allocation & strict argument bounds):** before any allocation or bit read, reject `w <= 0`, `height <= 0`, `max-pixels <= 0`, `max-pixels > 16,777,216`, `w > max-pixels / height`, `bitinput-end > 2,147,483,647` (no `next_bit` `i32` overflow on >256 MiB strings), `p < 0`, `p > bitinput-end`, `rem-huff < 0`, `rem-huff > 8,388,608`.
    - Then validate the cache header, recursive entropy sub-image (via `decode-pixels-owned`, threading `rem-huff`), group count and `20 * count <= span-bits`, and build all tables under `rem-huff`.
  - **On any Phase 1 error:** allocate ONLY `(i32-vec-make 3 0)` (`12` bytes of return payload; earlier validated auxiliary rasters/tables are outside it) holding `[err_code, 0, safe_rem]` (`err_code < 0`, `safe_rem = clamp(rem_huff, 0, 8388608)`), and return it (no main raster).
  - **Phase 2 (only after all metadata and Huffman tables succeed):** allocate `(out !i32-vec)` of length `pixel_count + cache_size + 3` ONCE (`pixel_count = w * height`; `cache_size = 0` uncached or `1 << cache_bits`, cache embedded in `out[pixel_count .. pixel_count + cache_size - 1]` so leaves carry one affine `!i32-vec`).
    - Decode into `out[0..pixel_count-1]`, write `[0, next_bit, rem_huff]` (or `[err_code, 0, rem_huff]` on mid-stream failure) to `out[tbase]`, `out[tbase + 1]`, `out[tbase + 2]` (`tbase = pixel_count + cache_size = blen - 3`), return `out`.
  - **Trailer value range proof (enforced in Phase 1 for all callers):** `status` in `[-100, 0]`, `next_bit <= bitinput-end <= 2,147,483,647`, `0 <= rem_huff <= 8,388,608 < 2,147,483,647`; all fit in signed `i32`.
  - **Auxiliary sub-image pixel caps (independent of output `max-pixels` for palettes):** `read-palette` decodes the `pal_n x 1` palette with its own cap `256` (`1 <= pal_n <= 256`), so a `1x1` indexed image with `max-pixels = 1` and 2..256-entry palette succeeds (still charging `rem-huff`); `read-spatial` and `decode-model` sub-images have `shift >= 2`, so `ceil(w / 2^shift) * ceil(height / 2^shift) <= w * height <= max-pixels`.
  - **Caller protocol (`webp_transform`):** `blen = (i32-vec-len out)`, `status = (i32-vec-ref out (fx- blen 3))`, `next_bit = (i32-vec-ref out (fx- blen 2))`, `rem_huff = (i32-vec-ref out (fx- blen 1))`; `status < 0` maps deterministically to the exact `webp: ...` `res/Err` (discarding `out`); `status == 0` means `blen == pixel_count + cache_size + 3`, pixels in `out[0..pixel_count-1]`, `rem_huff` threads into the next sub-image (`read-palette`, `read-spatial`) or main image.
- `inverses!` threads the owned `(buf !i32-vec)` through every inverse **in place** over `0..pixel_count-1`: `undo-predict!` (residual `buf[i]` -> reconstructed `buf[i]` from neighbors `< i`); `undo-color!` per pixel; `undo-green!` per pixel (deferred into RGBA packing when `subtract-green` is last in `decode-transforms-for-rgba*`, in place for `decode-transforms`).
  - `unbundle!` with `bundle_bits == 0` (`17 <= pal_n <= 256`, width unchanged, e.g. `ui840_ll`): `read-palette` allocates `tab` as a **256-entry zero-initialized `i32-vec`** (`(i32-vec-make 256 0)`) filled `0..pal_n-1`; `unbundle-in-place!` maps `buf[i] = tab[(buf[i] >> 8) & 255]` **in place** with zero allocation and RFC 9649 Section 3.5.4 transparent black (`0x00000000`) for indices `>= pal_n`.
  - `bundle_bits > 0` (`1 <= pal_n <= 16`, width `ceil(w / 2^wb)` -> `w`): allocate `(i32-vec-make pixel_count 0)` once, padding `tab` to `(1 << bpp)` (`2`, `4`, `16`) zero entries so `tab[k]` is branchless and total per RFC 9649 Section 3.5.4.
- **Exact length guarantee on public ARGB exports:** internal `decode-transforms-for-rgba-lim` (from `webp_lossless/decode-chunk`) passes `buf` (length `pixel_count + 3` or `pixel_count`) to `rgba-u8!` / `rgba-green-u8!`, which iterate `0..pixel_count-1` (no trim copy); public `decode-transforms` and `decode-transforms-for-rgba` trim to `pixel_count` when longer, keeping `(i32-vec-len v) == w * height`.
- **Original-dimension pre-check:** `decode-transforms`, `decode-transforms-for-rgba`, `decode-transforms-for-rgba-lim` validate the **original** `(w, height)` against `max-pixels` (`<= 16,777,216` for `-lim`, `<= 8,388,608` legacy) BEFORE `read-palette` shrinks `w`, so `unbundle!` cannot allocate an oversized raster.
- **Peak allocation savings:** -16 MiB temporary `i32-vec` on `photo1080_ll`; Phase 1 error trailers stay 12 bytes (tested in Section 7.1).

### 4.2 Tile-Hoisted `undo-predict!` & Edge Exactness (RFC 9649 Section 3.5.1)

- Inline channel arithmetic (`add-components`, `avg`, `sad`, `clamp-mix`, `signed32-pixel`, unpack/pack) via hygienic `#` macros in `lib/webp_mods/webp_transform.aln` (zero cross-module calls per pixel).
- Replace `clamp-mix` division `(if (fx< d 0) (fx- 0 (fx/ (fx- 0 d) 2)) (fx/ d 2))` with `(fxshr (fx+ d (if (fx< d 0) 1 0)) 1)` (identical for all `d in [-255, 255]`).
- **Border & tile-hoisting structure (handles `w == 1` and `height == 1` cleanly):** `valid-modes` still validates ALL tile modes (`0..13`) in `read-spatial`, incl. border-only tiles when `w == 1` or `height == 1`. Row `y = 0`: pixel `0` adds `0xFF000000`; `x = 1..w-1` add `buf[i - 1]` (empty when `w == 1`).
  - Rows `y = 1..height-1` (empty when `height == 1`): `x = 0` at `row_base = y * w` adds `buf[row_base - w]`; if `w > 1`, per tile column `tx = 0..tw-1`, `x0 = (if (fx= tx 0) 1 (fxshl tx shift))`, `x1 = min(w, (tx + 1) << shift)`; if `x0 < x1`, read `mode = (tab[ty * tw + tx] >> 8) & 255` ONCE and run `pred-run-0!` .. `pred-run-13!` over `[row_base + x0, row_base + x1)`.
  - **Rightmost column `x = w - 1` invariant (RFC 9649 Section 3.5.1):** on row `y >= 1` (`w > 1`), `i = y * w + (w - 1)`, so `i - w + 1 == y * w` (row `y`'s decoded `x = 0` pixel); in-place `buf[i - w + 1]` is the exact `TR` for modes `3, 5, 9, 10`, no special case.

### 4.3 Tile-Hoisted, Division-Free `undo-color!` (RFC 9649 Section 3.5.2)

- Per tile `(tx, ty)`: read `k = tab[ty * tw + tx]` ONCE and unpack `g2r = s8(k & 255)`, `g2b = s8((k >> 8) & 255)`, `r2b = s8((k >> 16) & 255)`; loop over `[row_base + x0, row_base + x1)`:
  - `g_s = s8((v >> 8) & 255)`, `r_new = (((v >> 16) & 255) + ((g2r * g_s) >> 5)) & 255`, `b_new = ((v & 255) + ((g2b * g_s) >> 5) + ((r2b * s8(r_new)) >> 5)) & 255`; `buf[i] = signed32((v & 0xFF00FF00) | (r_new << 16) | b_new)`.
- Exactness: `fxshr` is arithmetic right shift (floor division by 32), matching RFC 9649 Section 3.5.2, `libwebp` `ColorTransformDelta`, and existing `(fx/ (fx* ...) 32)` across all `256 x 256` `(t, c)` byte pairs.

---

## 5. Direct R1 `u8-vec-set-u32` RGBA Output Pack (`lib/webp_mods/webp_lossless.aln`)

- Replace `rgba-buf` / `rgba-green-buf` (`strbuf-push-u32!` -> `strbuf-to-str` -> `u8-vec-copy-str`) with direct R1 `u8-vec-set-u32` writes into `(u8-vec-make (fx* 4 pixel_count) 0)` (`rgba-u8!`, `rgba-green-u8!`), removing the 8 MiB `strbuf` and 8 MiB string copy on 1080p.
- Packs `R | (G << 8) | (B << 16) | (A << 24)` little-endian at byte `4 * i` for `i in 0..pixel_count-1`, applying deferred subtract-green when `cdr pixels` is true, without gating RGB on alpha (straight-alpha RGB kept at `A == 0`).

---

## 6. Explicit WebP 16 Mi-Pixel Opt-In Without Widening Existing Callers (`lib/image_mods/image_codec.aln`, `lib/webp_mods/webp_lossless.aln`)

- **Zero widening of existing callers:** `c/codec-limits` and `c/codec-default-limits` stay **unchanged** at `8,388,608` pixels (`8 Mi`) and `33,554,432` bytes (`32 MiB`), so `webp-lossless-decode`, `lib/media_mods/media_decode.aln` (`media-codec-limits`), `lib/browser/decode.aln`, `lib/image_mods/gif*.aln`, `lib/image_mods/bmp*.aln` see zero limit or work-budget change.
- **Additive WebP-only opt-in:** `lib/image_mods/image_codec.aln` exports `codeclimits-max-pixels` and `codec-limits-webp` (clamping `max-pixels` to `16,777,216` (`16 Mi`) and `max-bytes` to `67,108,864` (`64 MiB`); `codec-limits` untouched).
  - `lib/webp_mods/webp_lossless.aln` exports `webp-16mp-limits` = `(c/codec-limits-webp 16384 16384 16777216 67108864 67108864 2048 524288)` (covers 12 MP `4032x3024` = `12,192,768` pixels / `46.51 MiB` RGBA8, up to `16 Mi` pixels / `64 MiB`).
  - `decode-pixels-lim` (`lib/webp_mods/webp_pixels.aln`) and `decode-transforms-for-rgba-lim` (`lib/webp_mods/webp_transform.aln`) take explicit `max-pixels` (clamped to `[0, 16777216]`, rejecting `max-pixels <= 0`, threaded through `decode-model`'s recursive entropy sub-image); `decode-pixels`, `decode-transforms`, `decode-transforms-for-rgba` delegate with `8,388,608`. `decode-chunk` passes `(c/codeclimits-max-pixels lim)` to `decode-transforms-for-rgba-lim`.
- **Wasm32 256 MiB envelope honesty (aligned with W5 Addendum Section 6.4):** at `4032x3024`, ARGB + RGBA rasters are `93.02 MiB` (`2 x 46.51 MiB`), excluding input, transform maps, Huffman tables (`<= 32 MiB`), and GC to-space; the `wasm32` semi-space GC caps a semi-space below `128 MiB` (`pages 2398` = `149.9 MiB` incl. stack/static), so a bare `(u8-vec-make 48771072 0)` fails on a second call under `--wasm-max-pages 4096` while `<= 32 MiB` rasters repeat cleanly.
  - W7 does **not** claim arbitrary `16 Mi`-pixel + `64 MiB`-input streams or repeated `46.51 MiB` allocations fit current `wasm32` semi-space limits.
  - W7 gates named fixtures under `--wasm-max-pages 4096` on pinned Node `v24.19.0` and Bun `1.3.11`: (a) multi-group + 15-bit secondary + color-cache + 4-transform parity probe (`webp_w7_parity`).
  - (b) `webp_w7_soak`: repeated-call `2048x1536` (`12 MiB` x 3 decodes, predictor + subtract-green, live GC reclamation) plus single-call `4032x3024` (`46.51 MiB`, predictor + subtract-green, `webp-16mp-limits`).
  - (c) a `--wasm-max-pages 512` (`32 MiB`) probe where malformed `4032x3024` metadata returns a typed `Err` without allocating a `46.51 MiB` raster.

---

## 7. Verification, Security Tests, & Performance Gates

### 7.1 Bit-Exactness, Hostile Security, & Regression Matrix

Appended to `tests/stdlib/media/gif_webp_test.aln`, `tests/stdlib/media/gif_webp_hostile_test.aln`, and `tests/media/wasm_parity_test.aln`:

- **Huffman, `read-bits`, `huff-lut`, & CVE-2023-4863 hostile tests:** `read-bits` at `n = -1, 0, 24, 25`; `huff-lut` empty for singletons, exact 512-entry view otherwise; oversubscribed 15-bit secondaries, incomplete non-singleton, empty trees, alphabet `n = 0` / `n = 2329`, duplicate simple symbols, normal singleton lengths (`1`, `> 1`), exact-EOF singletons (`p == end`), past-EOF rejection (`p > end`), max 2,328-symbol alphabet with 15-bit codes, truncated code-length repeats.
  - Deferred allocation: direct `decode-pixels-owned` rejects `max-pixels > 16,777,216`, `rem-huff < 0`, `rem-huff > 8,388,608`, `bitinput-end > 2,147,483,647` via a 3-slot trailer (`(i32-vec-len out) == 3`); malformed `4032x3024` metadata gives `(i32-vec-len out) == 3` AND `Err` from `webp-lossless-decode-opts` with `webp-16mp-limits`, peak heap below 46.51 MiB (run under `--wasm-max-pages 512` = 32 MiB).
  - Palette cap: `1x1` indexed image with a 2-entry palette via `webp-lossless-decode-opts`, `max-pixels = 1`, succeeds (own `256` cap, shared `rem-huff`).
  - Aggregate Huffman cap below, at, and above `8,388,608` entries (cumulative across auxiliary + main), rejected pre-allocation, registered in `bench/media/divergences.manifest` with a fixture; existing 4,096-group acceptance fixture still passes.
  - Bit-exact truncation at every offset `1..128` bits before logical `bitinput-end` (varied alignment, test-only logical `bitinput-end` incl. `end & 7 in 4..7`, poisoned `0xFF` trailing bytes) on streams with 15-bit G/R/B/A literals and 58-bit matches (`sym=279` + 10b + `dsym=39` + 18b).
- **Multi-group, LZ77, & color-cache edge tests:** `dist == 1` RLE (with/without cache), periodic `dist >= 2` (`dist < len`), exact tile and row landing, multi-row jump, `len == 4096`, `len > n - i` and `dist > i` rejection, final-token literal and match on an exact tile-height multiple (completion before `meta` lookup), fast-to-tail handoff with live cache.
  - Zero-reinsertion: slot `0` holds a nonzero pixel, read an untouched slot (`v = 0`), verify slot `0` became `0` (`hash(0) == 0`); exhaustive signed packed hash parity vs scalar for `cache_bits in 1..11`.
- **Inverse transform & border edge tests:** `1x1`, `1x5`, `5x1`; predictor mode `>= 14` on border-only tiles rejected; rightmost-column modes `3, 5, 9, 10` (`tr = out[y * w]`); reverse ordering across width-changing color-indexing; bundled partial last group on odd widths (`bundle_bits in 1..3`); palette indices `len(tab)` and `255` (`bundle_bits = 0`, `len(tab) = 17`) and max bundled index (`bundle_bits in 1..3`) -> `0x00000000`.
  - Exhaustive `(fxshr (fx* a b) 5) == (fx/ (fx* a b) 32)` over all `256 x 256` signed byte pairs and division-free `clamp-mix` over `[-255, 255]`.
- **16 Mi-pixel opt-in & non-widening tests:** synthetic `4032x3024` lossless WebP rejected by default `webp-lossless-decode` and by `media_decode/decode-image-raster-limits-only` with default limits, accepted by `webp-lossless-decode-opts` with `webp-16mp-limits`; `codec-limits` still clamps at 8,388,608 pixels / 32 MiB.

### 7.2 Mandatory Repo, Oracle, Wasm32, & Downstream Gates

- **Fail-closed release invocations:** `make test-media` (fast tier + `--require-wasm-rt` across all 17+ probes x 4 cells x 2 engines `node v24.19.0` & `bun 1.3.11`, incl. the new VP8L Wasm32 parity probes, 22 extraction self-tests, size caps).
  - Full tier: `build/alien-run --lib-dir lib --lib-dir tools/scripts tests/media/run_media_tests.aln --full --require-wasm-rt /tmp/alien-w7-full` (100,000 VP8L mutants, `-O2` & `GC64K`) and `build/alien-run --lib-dir lib --lib-dir tools/scripts --lib-dir tests/media bench/media/run.aln --oracles /tmp/alien-w7-oracles` (plain + ASan/UBSan `libwebp 1.6.0` parity on 16 golden + 3 scored + 2,000 mutant fixtures).
  - **Pre-W7 vs W7 native mutant parity:** record pinned pre-W7 `main` (`ad75f88c0`) `vp8l_mutants_test` transcripts per tier (fast 2,000 via `main`, full 100,000 via `main-full`, `-O2` and `GC64K`) and compare with W7 on the same tier, entry point, and mode; identical transcripts (`0` differing rows) pass directly.
  - For any differing tier/mode, compare EVERY contributing row (all mutants and labeled Huffman-limit cases in `tests/media/vp8l_mutants_test.aln`): each differing row must fail ONLY with `"webp: Huffman tables exceed memory limit"` with already-charged entries plus the refused LUT size strictly exceeding `8,388,608`, and no accepted row may change pixels or outcome.
  - Downstream (Design Sections 0, 9.4): `tests/stdlib/media/gif_webp_test.aln`, `tests/stdlib/media/gif_webp_hostile_test.aln`, `tests/stdlib/media/png_test.aln`, `tests/stdlib/media/image_test.aln`, `tests/stdlib/media/image_scale_test.aln`, `tests/run_pkg_test.aln` (`jpeg`, `gif`, `bmp`, `vision`, `raster`, `raytrace`, `qr`, `browser` corpus), refreshing `bench/gif_webp/` VP8L rows.
  - Hygiene: `make verify-media` (P1-P8 coverage of the existing 40 theorems; no new VP8L Lean proofs), `make check-test-hygiene`, `./build/alien-test --only 0` (`<= 2,000` LOC per file, `<= 150` LOC per top-level def, zero waivers), `alien-fmt --check`, `gen_charts.aln --check`, `sync-doc-links.aln --check`.

### 7.3 Performance Gate & G3 Reporting (Per Design Section 9.3)

- **Measurement protocol:** interleaved Before (pre-W7 `main`) vs After on pinned CPU 4 with the allocation-inclusive native decode boundary on `photo1080_ll`, `sticker1024_ll`, `ui840_ll`; median of 3+ rounds; publishable only with load `< 0.10 * online CPUs` and `CV < 3%` (else exploratory per Design Section 9.3).
- **W7 blocking merge gate:** whole-decode geomean **`>= 2.0x`** vs pre-W7 `main` over the three fixtures; **per-row improvement rule:** each improves by `>= 10%` (`new_median <= 0.90 * old_median`, zero regressions); `undo-predict!`, `undo-color!`, `unbundle-in-place!` allocate 0 new pixel vectors on all three.
- **G3 stage reporting (strictly matching Parent Design Section 0 against pinned `libwebp 1.6.0`):** report **G3 Stage 1** (`<= 1.5x` of `libwebp 1.6.0`) and **G3 Stage 2** (`< 1.0x`) separately per fixture; non-blocking W7 stretch target `<= 1.25x` of `libwebp 1.6.0` on x86-64 scalar.
