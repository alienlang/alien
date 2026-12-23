# Alien Mobile Media W7 Addendum: VP8L Lossless Decode Optimization & Explicit 16 Mi-Pixel WebP Limits

- **Status:** Approved v1 (unanimous 3-way adversarial design review per `docs/design-review.md`; resolves `R5-1`).
- **Parent design:** [`docs/designs/media/alien-mobile-media-design.md`](alien-mobile-media-design.md) (Sections 0, 2.5, 4.4, 7.1, 7.2, 7.4, 9.3, 9.4, 10.2 Wave 7).
- **Owned files in scope:** [`lib/webp_huffman.aln`](../../../lib/webp_huffman.aln), [`lib/webp_pixels.aln`](../../../lib/webp_pixels.aln), [`lib/webp_transform.aln`](../../../lib/webp_transform.aln), [`lib/webp_lossless.aln`](../../../lib/webp_lossless.aln), and additive WebP-only limit constructor in [`lib/image_codec.aln`](../../../lib/image_codec.aln).
- **Out of scope:** `lib/webp_encode.aln` (Wave 9), VP8 lossy / `ALPH` / animation (Wave 8), `lib/deflate.aln` (Wave 4), `src/`, and existing `codec-limits` / `codec-default-limits` clamps (strictly preserved at 8,388,608 pixels / 32 MiB so zero existing GIF, BMP, `media_decode`, or `browser/decode` callers widen).

---

## 1. Post-W3 Measured Phase Profile (x86-64 Linux, CPU 4, `-O2`)

All three scored VP8L decode fixtures use multi-group spatial Huffman coding (`meta = 1, meta_shift = 5`, 32x32 tiles), and two use color caches (`cache_bits = 10` on `sticker1024_ll`, `cache_bits = 3` on `ui840_ll`). Because the shipped fast loops (`fast-pixels` and `fast-pixels-const-a` in `lib/webp_pixels.aln`) require both `meta_shift == 0` and `cache_bits == 0`, they achieve a **0% hit rate** across the scored corpus:

- **`photo1080_ll` (1920x1080, 1,878,164 B; `cache_bits = 0, meta = 1, shift = 5`; transforms: `subtract-green`, `predictor`, `cross-color`):**
  - Alien `147.85 ms` vs `libwebp 1.6.0` `43.82 ms` (`3.37x`).
  - Phase split: entropy decode `54%` (`~80 ms`), inverse transforms `40%` (`~59 ms`), RGBA pack + double copy `6%` (`~9 ms`).
- **`sticker1024_ll` (1024x1024, 1,039,266 B; `cache_bits = 10, meta = 1, shift = 5`; transforms: `subtract-green`, `predictor`, `cross-color`):**
  - Alien `77.74 ms` vs `libwebp 1.6.0` `24.54 ms` (`3.17x`).
  - Phase split: entropy decode `58%` (`~45 ms`), inverse transforms `39%` (`~30 ms`), RGBA pack + copy `3%` (`~2 ms`).
- **`ui840_ll` (840x630, 69,872 B; `cache_bits = 3, meta = 1, shift = 5`; transform: `color-indexing`, 247 colors, `bundle_bits = 0`):**
  - Alien `9.13 ms` vs `libwebp 1.6.0` `3.12 ms` (`2.93x`).
  - Phase split: entropy decode `62%`, inverse transforms `25%`, RGBA pack + copy `13%`.

Measured root causes in `lib/webp_{huffman,pixels,transform,lossless}.aln`:

- `webp_pixels/pixel-loop` calls `group-at` on every pixel, executing a 64-bit integer division `(fx/ i w)` 2.07M times per 1080p frame, plus 4 to 5 cross-module `h/read-symbol` calls per pixel.
- `webp_huffman` uses a 9-bit flat table with a linear bit-by-bit `match-code` fallback for codes of length 10..15.
- `webp_transform` allocates a fresh 8 MiB `i32-vec` for every inverse transform (`undo-color`, `undo-predict`, `undo-green`), executes 3 signed divisions `(fx/ ... 32)` per pixel in `undo-color`, looks up tile metadata per pixel, and makes ~15 cross-module `p/*` calls per pixel.
- `webp_lossless` packs RGBA into an 8 MiB `strbuf`, materializes an 8 MiB `str`, then allocates and copies into an 8 MiB `u8-vec` instead of writing directly via R1 `u8-vec-set-u32`.

---

## 2. Adaptive Two-Level Pre-Checked Huffman Tables & CVE-2023-4863 Safety (`lib/webp_huffman.aln`)

### 2.1 Public Boundary Validation & Representation

All exported entry points in `lib/webp_huffman.aln` validate inputs before touching memory:

- **`BitInput` span validation:** `BitInput` is backed by a private constructor (avoiding constructor shadowing) and `make-bitinput` clamps `end` to `[0, (len(data) << 3)]` (so a caller-constructed `BitInput` can never describe bits beyond the backing string). `read-bits` validates `0 <= n <= 24`, `p >= 0`, and `n <= span-bits(in, p)` before any load (returning `-1` for `n < 0`, `n > 24`, negative `p`, or truncation). `read-symbol` rejects `p < 0` or `p > (bitinput-end in)` cleanly with `-1`.
- **Alphabet domain validation:** `read-tree` and `read-tree-budget` reject `n < 1` or `n > 2328` (max VP8L green + 11-bit color cache alphabet `280 + 2048 = 2328`) with `"webp: invalid Huffman alphabet size"` before allocating any length vector or lookup table.
- **Adaptive `Huff` two-level packed `i32-vec` representation:**
  - `(struct Huff (single i64) (root-bits i64) (mask i64) (table i32-vec))` (the `make-huff` constructor is private and not exported; external callers interact only via `Huff` type and `huff-*` accessors).
  - **Singleton tree (`single >= 0`, `root-bits = 0`, `mask = 0`, `table` empty):** consumes 0 bits and returns `single`.
  - **Non-singleton tree (`single == -1`):** choose `root_bits = min(10, max_len)` (`1 <= root_bits <= 10`, `root_size = 1 << root_bits`, `mask = root_size - 1`). Small trees (such as 2-symbol `max_len = 1` trees common in multi-group streams) allocate only `2` entries (`8` bytes) instead of `1,024` entries (`4,096` bytes)!
    - **Primary leaf** (`len in 1..root_bits`): `(sym << 4) | len`. Since `0 <= sym <= 2327` and `1 <= len <= 10`, the packed value is in `[1, 37242]`, strictly positive in signed 32-bit `i32`, and distinguished by `(e & 15) > 0`.
    - **Primary link to secondary subtable** (only possible when `max_len > 10`, hence `root_bits == 10`, `root_size == 1024`): `(sub_off << 8) | (sub_bits << 4)` with `(e & 15) == 0`, where `sub_bits = (e >> 4) & 15` is in `1..5` and `sub_off = e >> 8` is in `[1024, total - (1 << sub_bits)]`. Because `total <= 33792`, `sub_off << 8 <= 8,650,752 < 2,147,483,647` (signed 32-bit max), so every entry is strictly positive with zero sign-extension hazards.
    - **Secondary leaf** (`len in 11..15`): `(sym << 4) | (len - 10)` where `nb2 = e2 & 15` is in `1..5` and total code length is `10 + nb2` (in `11..15`).
- **Export compatibility (`huff-lut` vs `huff-table`):**
  - Repository audit confirms `lib/webp_pixels.aln` is the sole caller of `huff-lut`. To preserve exact backward compatibility for any external caller, `lib/webp_huffman.aln` keeps `BitInput`, `make-bitinput`, `bitinput-data`, `bitinput-end`, `Huff`, `huff-single`, `read-bits`, `read-symbol`, `read-tree`, and `span-bits` with unchanged signatures, adds `huff-root-bits`, `huff-mask`, `huff-table`, and `read-tree-budget` for the packed two-level table, and keeps `huff-lut` returning an empty `i32-vec` for singletons (`single >= 0`) and a 512-entry 9-bit flat compatibility view (`0` for codes > 9 bits) for non-singletons (materialized only when `huff-lut` is explicitly called, zero cost in the decoder).

### 2.2 Exact `read-symbol` Ordering, Singleton Policy, & Truncation Guard

`read-symbol` preserves exact cursor and singleton ordering:

1. If `p < 0` or `p > (bitinput-end in)`: return `-1` (rejecting both negative and past-EOF cursors; note that exact-EOF `p == end` is permitted for zero-bit singletons).
2. If `(huff-single h) >= 0`: return `((p << 12) | single)` (succeeds even when `available == 0` at `p == end`, per RFC 9649).
3. Let `available = (bitinput-end in) - p`. If `available <= 0`: return `-1`.
4. Load `word` with at least `min(available, 15)` valid LSB-first bits (using `bytes-u32-at` when `(p >> 3) + 4 <= (end >> 3)`, else checked tail load zero-padded strictly above `available`).
5. Read `e = table[word & mask]` and `nb = e & 15`.
   - If `nb > 0`: accept iff `nb <= available`, returning `((p + nb) << 12) | (e >> 4)`, else `-1`.
   - If `nb == 0`: if `available <= 10`, return `-1`. Otherwise compute `sub_bits = (e >> 4) & 15`, `sub_off = e >> 8`, `idx2 = (word >> 10) & ((1 << sub_bits) - 1)`, read `e2 = table[sub_off + idx2]`, `nb2 = e2 & 15`, `tot = 10 + nb2`, and accept iff `tot <= available`, returning `((p + tot) << 12) | (e2 >> 4)`, else `-1`.
- **Singleton normalization compatibility:** Duplicate symbols in `simple-tree` continue to collapse to a single zero-bit symbol (`a == b -> single(a)`). In `normal-tree`, matching libwebp and existing `lib/webp_huffman.aln` (and preserving 100% mutant transcript parity), any single nonzero length in `1..15` continues to construct a zero-bit singleton (tested explicitly in Section 7).

### 2.3 Pre-Allocation Kraft Validation, CVE-2023-4863 Bounds, & Entry Budget

Table construction in `build-budget` executes in three strict pre-allocation phases:

1. **Histogram & Kraft validation (zero table allocation):**
   - Count `counts[0..15]` over `lens[0..n)`. Reject `nonzero == 0` (`"webp: empty Huffman tree"`). Return zero-bit singleton for `nonzero == 1` (0 entries charged).
   - Walk `len = 1..15`: maintain canonical `first`, check `next = first + counts[len] <= (1 << len)` at every level (reject `"webp: oversubscribed Huffman tree"`), track `max_len` (highest `len` with `counts[len] > 0`), and verify `first == 65536` at `len = 16` (reject `"webp: incomplete Huffman tree"`).
2. **Exact sizing & pre-allocation budget check:**
   - Set `root_bits = min(10, max_len)` and `root_size = 1 << root_bits`.
   - If `max_len <= 10`: `total = root_size` (zero secondary subtables, zero 1,024-byte `sec-bits` scratch!).
   - If `max_len > 10` (`root_bits == 10`): scan canonical codes of length `11..15` over a 1,024-byte `sec-bits` `u8-vec`, setting `sec_bits[pfx] = max(sec_bits[pfx], len - 10)` for `pfx = rev_bits(code, len) & 1023`, and compute `total = 1024 + sum_{sec_bits[pfx] > 0} (1 << sec_bits[pfx])` (structurally bounded by `<= 33,792` entries).
   - **Pre-allocation budget check:** compare `total` against caller-supplied `rem-entries` **before** calling `(i32-vec-make total 0)`. If `total > rem-entries`, return `(res/Err "webp: Huffman tables exceed memory limit")` without allocating the table.
3. **Single exact allocation & complete fill:**
   - Allocate `(i32-vec-make total 0)` once. Fill primary leaves (`1..root_bits`), assign disjoint sequential `sub_off` slots starting at `1024` for every `pfx` with `sec_bits[pfx] > 0`, and fill all secondary leaves (`11..15`). By Kraft completeness (`first == 65536`), every reachable slot in `[0, total)` is initialized to a valid leaf or secondary link.
- **Decode-wide cumulative decoding-LUT budget (`MAX_HUFF_ENTRIES = 8,388,608` `i32` entries = `32 MiB`):**
  - Thread remaining decoding-table entry budget `rem-huff` through every `decode-pixels-owned` / `read-groups` / `read-group` / `read-tree-budget` call across a single decode (both main image and all auxiliary sub-images: palette, predictor, cross-color, and entropy sub-image; Section 4.1 returns updated `rem-huff` in trailer slot `out[len - 1]`).
  - Scope of the 32 MiB budget vs parser scratch: `MAX_HUFF_ENTRIES` strictly charges the **decoding Huffman tables** (the 5 trees per group for main and auxiliary sub-images). Each temporary 19-symbol code-length tree built inside `normal-tree` has maximum code length `7` (`<= 128` `i32` entries = `512` bytes of transient scratch, no longer live after parsing the lengths) and is bounded separately at `<= 512` bytes peak live code-length LUT payload rather than charged against `rem-huff`.
  - Because adaptive `root_bits = min(10, max_len)` sizes trees to `2..1,024` primary entries, valid 4,096-group streams with small per-tile trees fit well below `8,388,608` entries (e.g., 4,096 groups of 5 2-symbol trees take only `40,960` entries = `160 KiB`, and 4,096 groups averaging 400 entries per group take `1.64M` entries = `6.4 MiB`).
  - If an adversarial 4,096-group stream with large 15-bit secondary tables exceeds `8,388,608` entries (`32 MiB`), it is rejected **pre-allocation** with `"webp: Huffman tables exceed memory limit"`. This resource-cap refusal is registered as an explicit documented divergence class in `bench/media/divergences.manifest` with a dedicated fixture per Design Section 7.4, and tested below, at, and above the boundary.

---

## 3. Division-Free Multi-Group & Color-Cache Interior Pixel Loop (`lib/webp_pixels.aln`)

### 3.1 Tile-Coherent State, Completion-First Exit, & Zero Divisions

Replace the single-group-only `fast-pixels`/`fast-pixels-const-a` dispatch with a unified **tile-coherent interior pixel loop** covering ALL VP8L streams (`meta_shift == 0` AND `meta_shift > 0`, `cache_bits == 0` AND `cache_bits in 1..11`):

- **Completion-first invariant (prevents out-of-range `meta` indexing on exact tile-height multiples):**
  - On EVERY loop entry and after EVERY literal, cache hit, or LZ77 match, check `(fx= i n)` FIRST and return success immediately **before** any `(x, y)` normalization, `meta` lookup, or bit read.
- **Explicit coordinates & horizontal tile countdown:**
  - Maintain `(i, x, y)` and `tile_end_x`:
    - When `meta_shift == 0`: `tile_end_x = w` (single group for the entire raster; never indexes `meta`).
    - When `meta_shift > 0`: at token start `(x, y)` with `i < n`, `tile_end_x = min(w, ((x >> shift) + 1) << shift)` and active `Group` is loaded from `meta[(y >> shift) * stride + (x >> shift)]` (guaranteed in bounds because `i < n` implies `0 <= x < w` and `0 <= y < height`).
  - Unbox the active group's fields (`g-one, g-mask, g-tab`, `r-one, r-mask, r-tab`, `b-one, b-mask, b-tab`, `a-one, a-mask, a-tab`, `d-one, d-mask, d-tab`) ONCE per tile span (e.g., once per 32 pixels for `shift = 5`), eliminating all 64-bit `(fx/ i w)` divisions from pixel decoding.
- **RFC 9649 multi-group boundary rule:**
  - Every literal, cache hit, or LZ77 match uses the `Group` at its starting pixel `(x, y)`.
  - After emitting 1 pixel (literal or cache hit): `i1 = i + 1`; if `i1 == n`, return immediately! Otherwise `x1 = x + 1`; if `x1 < tile_end_x`, stay in the same unboxed tile loop! If `x1 == tile_end_x`, wrap `x2 = (if (fx= x1 w) 0 x1)` and `y2 = (if (fx= x1 w) (fx+ y 1) y)` and refresh `Group` via the tile dispatcher.
  - After emitting an LZ77 match of length `len`: `i1 = i + len`; if `i1 == n`, return immediately! Otherwise `x1 = x + len`; if `x1 < tile_end_x`, stay in the same unboxed tile loop! Only when `x1 >= tile_end_x`, normalize `(x2, y2)` (`dy = x1 / w`, `y2 = y + dy`, `x2 = x1 - dy * w`, rare multi-row only) and refresh `Group`.

### 3.2 Proven Safe 56-Bit Window, Pre-Decode Reload Invariant, & Exact Color-Cache Hash

- **Strict safe-window invariant (eliminates any possibility of mid-token OOB `bytes-u56-at`):**
  - Maximum single-token bit width under RFC 9649:
    - **Literal:** `15 (G) + 15 (R) + 15 (B) + 15 (A) = 60` bits.
    - **LZ77 match:** `15 (G len prefix, sym 279) + 10 (len extra) + 15 (D dist prefix, dsym 39) + 18 (dist extra) = 58` bits.
  - A `bytes-u56-at s (q >> 3)` load reads 7 bytes `[q >> 3 .. (q >> 3) + 7)` and, after shifting right by `(q & 7) <= 7`, provides at least **`49` valid bits** (`56 - 7`).
  - Set **`safe_end = bitinput-end - 128`** (16 full bytes before `bitinput-end`, where `bitinput-end <= (len(s) << 3)` is guaranteed by Section 2.1).
  - **Proof of safety for EVERY load and mid-token reload (valid for arbitrary, including non-byte-aligned, logical `end`):** for any token starting at `p <= safe_end = end - 128`, any mid-token cursor `q` within the token satisfies `q <= p + 60 <= end - 68`. Because `(end - 68) >> 3 <= (end >> 3) - 8` for all `end` (including `end & 7 in 4..7`, where `((8k + 7) - 68) >> 3 = k - 8`), `(q >> 3) + 7 <= (end >> 3) - 8 + 7 = (end >> 3) - 1 < (end >> 3) <= len(s)`. Every `bytes-u56-at` reload is strictly in bounds by at least 1 full byte with zero chance of trapping or reading past `bitinput-end` (even into RIFF padding or a subsequent chunk).
  - **Pre-decode reload threshold:** maintain `w` (current shifted 56-bit word) and `used` (bits consumed since last load).
    - Before ANY 2-level Huffman symbol decode (max 15 bits): if `used > 34` (so `49 - used < 15`), reload `w = (bytes-u56-at s (q >> 3)) >> (q & 7)` and reset `used = 0`.
    - Before reading `eb` extra bits (`eb <= 18`): if `used + eb > 49`, reload `w = (bytes-u56-at s (q >> 3)) >> (q & 7)` and reset `used = 0`.
    - Inside `fast-huff-sym`: ALWAYS check `one >= 0` FIRST (zero-bit singleton; never indexes empty `table`), else `e = table[w & mask]`, `nb = e & 15`; if `nb > 0` consume `nb` bits (`sym = e >> 4`), else resolve secondary `sub_bits = (e >> 4) & 15`, `sub_off = e >> 8`, `e2 = table[sub_off + ((w >> 10) & ((1 << sub_bits) - 1))]`, consume `10 + (e2 & 15)` bits (`sym = e2 >> 4`).
  - Once `p > safe_end` (`p > end - 128`), exit cleanly before starting a token into the checked tail loop (`pixel-loop-tail`) using `h/read-symbol` and `h/read-bits`, preserving bit-exact truncation detection down to the final bit.
- **Two specialized tile loops & exact modulo-32-bit color-cache hash (RFC 9649 §3.6.2.3):**
  - `fast-tile-nocache` (`cache_bits == 0`): zero cache hash/writes.
  - `fast-tile-cache` (`cache_bits in 1..11`): inlines the exact overflow-free 16-bit split modulo-32-bit hash matching existing `lib/webp_pixels.aln`:
    - `lo = (argb & 65535) * 506832829`
    - `hi = (((argb >> 16) & 65535) * 506832829 & 65535) << 16`
    - `idx = ((lo + hi) & 4294967295) >> (32 - cache_bits)`
    - Updates `cache[idx] = v` on every emitted pixel in scan order: literals, cache hits (preserving RFC 9649 §3.6.2.3 re-insertion of an untouched zero slot into `hash(0) = 0`), and LZ77 copies.
  - **LZ77 copy fast paths (`copy-match-nocache` / `copy-match-cache`):**
    - Validate `1 <= dist <= i` and `1 <= len <= n - i` before copying.
    - When `dist == 1`: read `v = out[i - 1]` once, fill `out[i .. i + len)` with `v`, and (in `copy-match-cache` when `len >= 1`) write `cache[hash(v)] = v` once. Because no reads from `cache` intervene during the run, inserting the identical value `v` once is mathematically identical to inserting it `len` times (explicitly noted as an exact equivalence for Parent Design Section 4.4's cache-order rule).
    - When `dist >= 2`: copy `out[i + k] = out[i + k - dist]` in scan order `k = 0..len-1` (handling overlapping periodic runs identically to scalar), updating `cache` per pixel in `copy-match-cache`.

---

## 4. Legal Affine In-Place, Tile-Hoisted, Division-Free Inverse Transforms (`lib/webp_transform.aln`)

### 4.1 Type-Legal Single-Owner Affine Handoff & Deferred Raster Allocation

Alien restricts `!T` uniqueness annotations to top-level parameters and return values (passing a `!` value consumes it; nested `!` inside `pair`, `Result`, or `values` is statically rejected). To achieve true zero-copy FBIP in-place inverse transforms under `--caps none --strict-types` while **preserving deferred raster allocation** (no pixel raster allocated until cache header, entropy sub-image, group count, and all Huffman tables validate):

- `lib/webp_pixels.aln` exports `decode-pixels-owned` (single top-level `!i32-vec` return; existing `decode-pixels` and `decode-pixels-lim` remain unchanged for callers):
  - Signature: `(def decode-pixels-owned ((in h/BitInput) (p i64) (w i64) (height i64) (main bool) (limit i64) (max-pixels i64) (rem-huff i64)) -> !i32-vec)`
  - **Phase 1 (zero raster allocation & strict argument bounds):** Rejects invalid arguments BEFORE any allocation or bit read: `w <= 0`, `height <= 0`, `max-pixels <= 0`, `max-pixels > 16,777,216`, `w > max-pixels / height`, `bitinput-end > 2,147,483,647` (preventing `next_bit` signed `i32` overflow on >256 MiB direct-call strings), `p < 0`, `p > bitinput-end`, `rem-huff < 0`, or `rem-huff > 8,388,608`. Then validates cache header, recursive entropy sub-image (also via `decode-pixels-owned`, threading updated `rem-huff`), group count and `20 * count <= span-bits` limits, and builds all Huffman tables under `rem-huff` (pre-allocation budget check).
  - **On any Phase 1 error:** Allocates ONLY a 3-element error trailer `(i32-vec-make 3 0)` (`12` bytes of return payload; any earlier already-validated auxiliary rasters or tables are outside this return buffer) holding `[err_code, 0, safe_rem]` with `err_code < 0` and `safe_rem = clamp(rem_huff, 0, 8388608)`, and returns it immediately (zero 32 MiB or 64 MiB main pixel raster allocation on malformed metadata!).
  - **Phase 2 (only after all metadata and Huffman tables succeed):** Allocates `(out !i32-vec)` of length `pixel_count + cache_size + 3` (`pixel_count = w * height`, `cache_size = 0` when uncached or `1 << cache_bits` when cached, embedding the color cache in `out[pixel_count .. pixel_count + cache_size - 1]` so leaf loops carry a single affine `!i32-vec`) ONCE, decodes all `pixel_count` pixels into `out[0..pixel_count-1]`, writes `[0, next_bit, rem_huff]` (or `[err_code, 0, rem_huff]` if pixel decoding fails mid-stream) into the final 3 trailing slots `out[tbase]`, `out[tbase + 1]`, `out[tbase + 2]` (`tbase = pixel_count + cache_size = blen - 3`), and returns `out` as the sole affine `!i32-vec`.
  - **Trailer value range proof (enforced in Phase 1 for all callers):** `status` is in `[-100, 0]`, `next_bit <= bitinput-end <= 2,147,483,647`, and `0 <= rem_huff <= 8,388,608 < 2,147,483,647`. Every trailer field fits unconditionally in signed 32-bit `i32`.
  - **Auxiliary sub-image pixel caps (independent of output `max-pixels` for palettes):** In `read-palette`, decode the `pal_n x 1` palette sub-image with its own fixed pixel cap of `256` (`1 <= pal_n <= 256`) rather than the caller's output `max-pixels` (so a valid `1x1` indexed image with `max-pixels = 1` and a 2..256-entry palette succeeds just like the existing decoder, while still charging the shared `rem-huff` budget). Spatial transform (`read-spatial`) and entropy (`decode-model`) sub-images have `shift >= 2`, so `ceil(w / 2^shift) * ceil(height / 2^shift) <= w * height <= max-pixels` holds automatically.
  - **Caller protocol (`webp_transform`):** Reads `blen = (i32-vec-len out)`, `status = (i32-vec-ref out (fx- blen 3))`, `next_bit = (i32-vec-ref out (fx- blen 2))`, and `rem_huff = (i32-vec-ref out (fx- blen 1))`. If `status < 0`, maps `status` deterministically to the exact `webp: ...` `res/Err` string (discarding `out`). If `status == 0`, `blen == pixel_count + cache_size + 3` holds and `out[0..pixel_count-1]` contains the decoded pixels while `rem_huff` threads cleanly into the next transform sub-image (`read-palette`, `read-spatial`) or main image.
- `inverses!` threads the owned affine `(buf !i32-vec)` through every inverse transform **in place** over logical range `0..pixel_count-1`:
  - `undo-predict!`: mutates `buf[0..pixel_count-1]` in place (reads residual `buf[i]` and writes reconstructed pixel `buf[i]` using already-reconstructed neighbors at indices `< i`).
  - `undo-color!`: mutates `buf[0..pixel_count-1]` in place per pixel.
  - `undo-green!`: mutates `buf[0..pixel_count-1]` in place per pixel (deferred into RGBA packing when `subtract-green` is the final inverse transform in `decode-transforms-for-rgba*`, and applied in place for `decode-transforms`).
  - `unbundle!`:
    - When `bundle_bits == 0` (`17 <= pal_n <= 256`, width unchanged, e.g. `ui840_ll`): in `read-palette`, allocate `tab` as a **256-entry zero-initialized `i32-vec`** (`(i32-vec-make 256 0)`) and fill `0..pal_n-1`. Then `unbundle-in-place!` maps `buf[i] = tab[(buf[i] >> 8) & 255]` **in place** over `0..pixel_count-1` with zero allocation and exact RFC 9649 §3.5.4 transparent-black (`0x00000000`) semantics for any index `>= pal_n`.
    - When `bundle_bits > 0` (`1 <= pal_n <= 16`, width expands from `ceil(w / 2^wb)` to `w`): allocate `(i32-vec-make pixel_count 0)` once, similarly padding `tab` to `(1 << bpp)` (`2`, `4`, or `16`) zero-initialized entries so `tab[k]` is branchless and total per RFC 9649 §3.5.4.
- **Exact length guarantee on public ARGB exports:**
  - Internal `decode-transforms-for-rgba-lim` (called by `webp_lossless/decode-chunk`) passes `buf` (length `pixel_count + 3` or `pixel_count`) directly to `rgba-u8!` / `rgba-green-u8!`, which iterate strictly `0..pixel_count-1` with zero trim copy.
  - Existing public exports `decode-transforms` and `decode-transforms-for-rgba` trim `buf` to exact length `pixel_count` when `(i32-vec-len buf) > pixel_count`, preserving `(i32-vec-len v) == w * height` for any external caller.
- **Original-dimension pre-check:** Every public entry point in `lib/webp_transform.aln` (`decode-transforms`, `decode-transforms-for-rgba`, `decode-transforms-for-rgba-lim`) validates the **original** `(w, height)` against `max-pixels` (`<= 16,777,216` for explicit `-lim`, `<= 8,388,608` for legacy defaults) BEFORE `read-palette` shrinks `w`, preventing a bundled stream from passing `decode-pixels-owned` and then allocating an oversized raster during `unbundle!`.
- **Peak allocation savings:** Eliminates 16 MiB of temporary `i32-vec` allocations on `photo1080_ll`, 8 MiB on `sticker1024_ll`, and 2 MiB on `ui840_ll`, while keeping Phase 1 metadata-error return trailers at 12 bytes (verified by explicit tests in Section 7.1).

### 4.2 Tile-Hoisted `undo-predict!` & Edge Exactness (RFC 9649 §3.5.1)

- Inline all channel arithmetic (`add-components`, `avg`, `sad`, `clamp-mix`, `signed32-pixel`, channel unpack/pack) using hygienic `#` macros inside `lib/webp_transform.aln` (zero cross-module calls per pixel).
- Replace `clamp-mix` division `(if (fx< d 0) (fx- 0 (fx/ (fx- 0 d) 2)) (fx/ d 2))` with division-free `(fxshr (fx+ d (if (fx< d 0) 1 0)) 1)` (verified identical for all `d in [-255, 255]`).
- **Border & tile-hoisting structure (handles `w == 1` and `height == 1` cleanly):**
  - `valid-modes` continues to validate ALL tile modes (`0..13`) in `read-spatial`, including border-only tiles when `w == 1` or `height == 1`.
  - **Row `y = 0`:** pixel `0` adds `0xFF000000`; pixels `x = 1..w-1` add `buf[i - 1]` (loop is empty when `w == 1`).
  - **Rows `y = 1..height-1` (loop is empty when `height == 1`):**
    - Pixel `x = 0` at `row_base = y * w`: adds `buf[row_base - w]`.
    - If `w > 1`: for each tile column `tx = 0..tw-1`, `x0 = (if (fx= tx 0) 1 (fxshl tx shift))` and `x1 = min(w, (tx + 1) << shift)`. If `x0 < x1`, read `mode = (tab[ty * tw + tx] >> 8) & 255` ONCE and dispatch directly to a tight mode-specialized inner loop (`pred-run-0!` .. `pred-run-13!`) over `[row_base + x0, row_base + x1)`.
    - **Rightmost column `x = w - 1` invariant (RFC 9649 §3.5.1):** for `x = w - 1` on row `y >= 1` (`w > 1`), `i = y * w + (w - 1)`, so `i - w + 1 == y * w` (the already-decoded `x = 0` pixel of row `y`). Reading `buf[i - w + 1]` in place yields the exact RFC 9649 `TR` neighbor for modes `3, 5, 9, 10` with zero special-case branch.

### 4.3 Tile-Hoisted, Division-Free `undo-color!` (RFC 9649 §3.5.2)

- For each tile `(tx, ty)`:
  - Read `k = tab[ty * tw + tx]` ONCE and unpack signed 8-bit multipliers `g2r = s8(k & 255)`, `g2b = s8((k >> 8) & 255)`, `r2b = s8((k >> 16) & 255)` ONCE per tile.
  - Run a tight inner loop over `[row_base + x0, row_base + x1)` computing:
    - `g_s = s8((v >> 8) & 255)`
    - `r_new = (((v >> 16) & 255) + ((g2r * g_s) >> 5)) & 255`
    - `b_new = ((v & 255) + ((g2b * g_s) >> 5) + ((r2b * s8(r_new)) >> 5)) & 255`
    - Overwrite `buf[i]` with `signed32((v & 0xFF00FF00) | (r_new << 16) | b_new)`.
  - Exactness: Alien's `fxshr` is arithmetic right shift (floor division by 32), matching RFC 9649 §3.5.2, `libwebp` `ColorTransformDelta`, and existing `(fx/ (fx* ...) 32)` identically across all `256 x 256` `(t, c)` byte pairs.

---

## 5. Direct R1 `u8-vec-set-u32` RGBA Output Pack (`lib/webp_lossless.aln`)

- Replace `rgba-buf` and `rgba-green-buf` (`strbuf-push-u32!` -> `strbuf-to-str` -> `u8-vec-copy-str`) with direct writes into `(u8-vec-make (fx* 4 pixel_count) 0)` via R1 `u8-vec-set-u32` (`rgba-u8!` and `rgba-green-u8!`).
- Packs `R | (G << 8) | (B << 16) | (A << 24)` in little-endian order at byte offset `4 * i` for `i in 0..pixel_count-1`, applying deferred subtract-green before packing when `cdr pixels` is true, without gating RGB on alpha (preserving straight-alpha RGB at `A == 0`).
- Eliminates the intermediate 8 MiB `strbuf` and 8 MiB string copy on 1080p.

---

## 6. Explicit WebP 16 Mi-Pixel Opt-In Without Widening Existing Callers (`lib/image_codec.aln`, `lib/webp_lossless.aln`)

- **Zero widening of existing callers:** `c/codec-limits` and `c/codec-default-limits` in `lib/image_codec.aln` stay **strictly unchanged** at `8,388,608` pixels (`8 Mi` pixels) and `33,554,432` bytes (`32 MiB`). Therefore `webp-lossless-decode`, `lib/media_decode.aln` (`media-codec-limits`), `lib/browser/decode.aln`, `lib/gif*.aln`, and `lib/bmp*.aln` experience zero limit or work-budget change.
- **Additive WebP-only opt-in:**
  - Export `codeclimits-max-pixels` and `codec-limits-webp` in `lib/image_codec.aln` (clamping `max-pixels` to `16,777,216` (`16 Mi` pixels) and `max-bytes` to `67,108,864` (`64 MiB`), leaving `codec-limits` untouched!).
  - Export `webp-16mp-limits` in `lib/webp_lossless.aln` returning `(c/codec-limits-webp 16384 16384 16777216 67108864 67108864 2048 524288)` (covers 12 MP `4032x3024` = `12,192,768` pixels / `46.51 MiB` RGBA8 up to `16 Mi` pixels / `64 MiB`).
  - Export `decode-pixels-lim` in `lib/webp_pixels.aln` and `decode-transforms-for-rgba-lim` in `lib/webp_transform.aln` accepting explicit `max-pixels` (clamped to `[0, 16777216]`, rejecting `max-pixels <= 0`, and threaded through `decode-model`'s recursive entropy sub-image call), while existing `decode-pixels`, `decode-transforms`, and `decode-transforms-for-rgba` delegate with `8,388,608`.
  - `decode-chunk` passes `(c/codeclimits-max-pixels lim)` to `decode-transforms-for-rgba-lim`.
- **Wasm32 256 MiB envelope honesty (aligned with W5 Addendum §6.4):**
  - At `4032x3024`, resident ARGB + RGBA rasters are `93.02 MiB` (`2 x 46.51 MiB`), excluding resident input bytes, transform maps, Huffman tables (`<= 32 MiB`), and copying-GC to-space reserve. Furthermore, Alien's current `wasm32` semi-space GC caps per-heap semi-space below `128 MiB` (`pages 2398` = `149.9 MiB` including runtime stack/static data), so even a bare `(u8-vec-make 48771072 0)` fails on a second call under `--wasm-max-pages 4096` whereas `<= 32 MiB` rasters repeat cleanly across GC cycles. W7 does **not** claim arbitrary `16 Mi`-pixel + `64 MiB`-input streams or repeated `46.51 MiB` allocations fit inside current `wasm32` semi-space limits.
  - Instead, W7 explicitly gates named, measured fixtures under `--wasm-max-pages 4096` on pinned Node `v24.19.0` and Bun `1.3.11`: (a) a multi-group + 15-bit secondary-table + color-cache + 4-transform VP8L parity probe (`webp_w7_parity`), (b) a repeated-call `2048x1536` (`12 MiB` x 3 decodes with predictor + subtract-green, exercising live Wasm32 GC reclamation) plus single-call `4032x3024` (`46.51 MiB` with predictor + subtract-green under `webp-16mp-limits`) probe (`webp_w7_soak`), and (c) a `--wasm-max-pages 512` (`32 MiB` linear memory) deferred-allocation probe proving malformed `4032x3024` metadata returns a typed `Err` without allocating a `46.51 MiB` raster.

---

## 7. Verification, Security Tests, & Performance Gates

### 7.1 Bit-Exactness, Hostile Security, & Regression Matrix

Appended to `tests/stdlib/media/gif_webp_test.aln`, `tests/stdlib/media/gif_webp_hostile_test.aln`, and `tests/media/wasm_parity_test.aln`:

- **Huffman, `read-bits`, `huff-lut`, & CVE-2023-4863 hostile tests:**
  - `read-bits` boundary validation at `n = -1, 0, 24, 25`; `huff-lut` compatibility check returning empty `i32-vec` for singletons and exact 512-entry flat view for non-singletons.
  - Oversubscribed 15-bit secondary subtables, incomplete non-singleton trees, empty trees, invalid alphabet size (`n = 0`, `n = 2329`), duplicate simple symbols, normal singleton lengths (`1` and `> 1`), exact-EOF zero-bit singletons (`p == end`), past-EOF cursor rejection (`p > end`), max 2,328-symbol green+cache alphabet with 15-bit codes, truncated code-length repeats.
  - Deferred raster allocation & direct boundary tests: direct `decode-pixels-owned` tests verifying rejection of `max-pixels > 16,777,216`, `rem-huff < 0`, `rem-huff > 8,388,608`, and `bitinput-end > 2,147,483,647` via a 3-slot trailer (`(i32-vec-len out) == 3`); malformed `4032x3024` metadata/Huffman stream returns `(i32-vec-len out) == 3` in `decode-pixels-owned` AND returns `Err` under `webp-lossless-decode-opts` with `webp-16mp-limits` while keeping peak heap below the 46.51 MiB raster size (verified by running under `--wasm-max-pages 512` = 32 MiB linear memory, which cannot hold a 46.51 MiB raster!).
  - Palette sub-image cap test: valid `1x1` indexed VP8L image with a 2-entry palette decoded via `webp-lossless-decode-opts` with `max-pixels = 1` succeeds (proving palette sub-image uses its own `256` cap while sharing `rem-huff`).
  - Pre-allocation aggregate Huffman entry cap: below, at, and above `8,388,608` entries (including cumulative accounting across auxiliary sub-images + main image), verifying pre-allocation rejection before allocating the offending LUT, registering the new resource-cap refusal in `bench/media/divergences.manifest` with a dedicated fixture, and checking the existing 4,096-group acceptance fixture.
  - Bit-exact truncation at every offset `1..128` bits before logical `bitinput-end` (varying start alignment and using a test-only logical `bitinput-end`, including non-byte-aligned `end & 7 in 4..7`, with poisoned trailing bytes `0xFF` immediately past `bitinput-end`) on streams containing 15-bit G/R/B/A literals and 58-bit LZ77 matches (`sym=279` + 10b + `dsym=39` + 18b).
- **Multi-group, LZ77, & color-cache edge tests:**
  - `dist == 1` RLE match (with and without cache), periodic overlap `dist >= 2` (`dist < len`), exact horizontal tile landing, exact row landing, multi-row match jump, `len == 4096`, `len > n - i` rejection, `dist > i` rejection, final-token literal and final-token match on an exact tile-height multiple (verifying completion exit before `meta` lookup), and fast-to-tail handoff with a live color cache.
  - Color-cache zero-reinsertion test: populate cache slot `0` with a nonzero pixel, read an untouched nonzero cache slot (`v = 0`), then verify slot `0` became `0` (`hash(0) == 0`).
  - Exhaustive signed packed pixel hash parity against scalar reference across all `cache_bits in 1..11`.
- **Inverse transform & border edge tests:**
  - `1x1`, `1x5`, `5x1` rasters; invalid predictor mode (`>= 14`) on border-only tiles rejected; rightmost column `x = w - 1` predictor modes `3, 5, 9, 10` (`tr = out[y * w]`); reverse transform ordering across width-changing color-indexing; bundled partial last group on odd widths (`bundle_bits in 1..3`); out-of-range palette indices equal to `len(tab)` and `255` (for `bundle_bits = 0`, `len(tab) = 17`) and max bundled index (for `bundle_bits in 1..3`) returning `0x00000000`.
  - Exhaustive verification of `(fxshr (fx* a b) 5) == (fx/ (fx* a b) 32)` over all `256 x 256` signed byte pairs and division-free `clamp-mix` over all `[-255, 255]`.
- **16 Mi-pixel opt-in & non-widening tests:**
  - Synthetic `4032x3024` lossless WebP rejected by default `webp-lossless-decode` (8 Mi-pixel default) AND by `media_decode/decode-image-raster-limits-only` with default limits, accepted by `webp-lossless-decode-opts` with `webp-16mp-limits`, and verified that `codec-limits` still clamps at 8,388,608 pixels / 32 MiB (preserving GIF/BMP/browser budgets).

### 7.2 Mandatory Repo, Oracle, Wasm32, & Downstream Gates

- **Fail-closed release invocations:**
  - `make test-media` (runs fast tier + `--require-wasm-rt` across all 17+ probes x 4 cells x 2 engines `node v24.19.0` & `bun 1.3.11`, now expanded with multi-group + secondary-table + color-cache + 4-transform VP8L Wasm32 parity probes + 22 extraction self-tests + size caps).
  - Full-tier mutant & oracle check: `build/alien-run --lib-dir lib tests/media/run_media_tests.aln --full --require-wasm-rt /tmp/alien-w7-full` (100,000 VP8L mutants across `-O2` & `GC64K`) and `build/alien-run --lib-dir lib bench/media/run.aln --oracles /tmp/alien-w7-oracles` (plain + ASan/UBSan `libwebp 1.6.0` differential parity on all 16 golden + 3 scored + 2,000 mutant fixtures).
  - Pre-W7 vs W7 native mutant parity gate: record the pinned pre-W7 `main` (`b443436d0`) `vp8l_mutants_test` transcript separately for each tier (fast 2,000 via `main` and full 100,000 via `main-full`, across `-O2` and `GC64K`) and compare directly against W7 on the matching tier, entry point, and mode. For any tier whose transcript matches verbatim (`0` differing rows), parity holds directly. For any tier/mode whose transcript differs, run a row-by-row comparison over EVERY row contributing to that transcript (both all generated mutants and all labeled Huffman-limit cases in `tests/media/vp8l_mutants_test.aln`) on that exact mismatching tier, entry point, and native mode, verifying that every differing row fails ONLY with `"webp: Huffman tables exceed memory limit"` AND that its already-charged decoding-LUT entries plus the exact pre-allocation size of the refused LUT strictly exceed `8,388,608` (with zero pixel or outcome changes on any accepted row).
  - Downstream & family suites (Design Section 0 & 9.4): `tests/stdlib/media/gif_webp_test.aln`, `tests/stdlib/media/gif_webp_hostile_test.aln`, `tests/stdlib/media/png_test.aln`, `tests/stdlib/media/image_test.aln`, `tests/stdlib/media/image_scale_test.aln`, `tests/run_pkg_test.aln` (`jpeg`, `gif`, `bmp`, `vision`, `raster`, `raytrace`, `qr`, `browser` corpus), plus refreshing `bench/gif_webp/` VP8L rows per Design Section 9.4.
  - Regression & repo hygiene: `make verify-media` (P1-P8 Lean 4 regression coverage for existing 40 theorems; W7 does not add new VP8L Lean proofs), `make check-test-hygiene`, `./build/alien-test --only 0` (every file `<= 2,000` LOC, every top-level def `<= 150` LOC, zero waivers), `alien-fmt --check`, `gen_charts.aln --check`, `sync-doc-links.aln --check`.

### 7.3 Performance Gate & G3 Reporting (Per Design Section 9.3)

- **Measurement protocol:** Interleaved Before (pre-W7 `main`) vs After (W7) runs on pinned CPU 4 using the allocation-inclusive native decode timing boundary on the three pinned scored VP8L fixtures (`photo1080_ll`, `sticker1024_ll`, `ui840_ll`). Median of 3+ rounds; publishable results require idle-host load `< 0.10 * online CPUs` and `CV < 3%` (loaded shared-host runs are marked exploratory per Design Section 9.3).
- **W7 blocking merge gate:**
  - Whole-decode geomean speedup **`>= 2.0x`** vs pre-W7 `main` across the three scored VP8L fixtures in the matched interleaved run.
  - **Per-row improvement rule:** every individual scored VP8L fixture must improve by at least `10%` (`new_median <= 0.90 * old_median`, zero regressions).
  - In-place transform allocation verification: confirm `undo-predict!`, `undo-color!`, and `unbundle-in-place!` allocate 0 new pixel vectors on `photo1080_ll`, `sticker1024_ll`, and `ui840_ll`.
- **G3 stage reporting (strictly matching Parent Design Section 0 against pinned `libwebp 1.6.0`):**
  - Report **G3 Stage 1** (`<= 1.5x` of `libwebp 1.6.0`) and **G3 Stage 2** (`< 1.0x`, strictly faster than `libwebp 1.6.0`) separately for each of the three scored fixtures.
  - Separate W7 stretch target (non-blocking relative to G3 Stage 1): `<= 1.25x` of `libwebp 1.6.0` on x86-64 scalar.
