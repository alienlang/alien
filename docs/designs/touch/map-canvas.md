# Map canvas and tile cache for AlienTouch Kit

Import [touch_kit.map_canvas](../../../lib/touch_kit/map_canvas.aln) for a camera, gestures and a tiled view.
Import [touch_kit.tile_cache](../../../lib/touch_kit/tile_cache.aln) independently for a persistent tile directory.
Both modules are pure under `--strict-types --caps none`. The host supplies time, draws the results, fetches tiles
and owns the data store. Neither changes the [Touch Kit](../../touch-kit.md) kernel or the [Touch](../../touch.md) VM.

## Camera and coordinates

Use a square world with x increasing to the right and y down. A map supplies its own projection. A floor plan,
large image or node graph can occupy a subrectangle of the square.

- `MapCam` holds the world point at the centre, fractional zoom, clockwise rotation in degrees and viewport dimensions
  in points. Use positive dimensions and finite coordinates. A view without an area or a finite place has no visible
  tiles, and a flight treats its shorter side as at least one point. Screen coordinates start at the top left.
- `MapLimits` sets the zoom interval within 0 through 24 and the world bounds. Set `wrap-x` for a world that repeats
  horizontally. `cam-clamp` wraps the centre into `[0, 1)`, never to 1 itself, or keeps the rotated view within the
  bounds. It centres a world smaller than the view on each constrained axis.
- `cam->screen` and `screen->cam` convert points in either direction. Use an unwrapped x coordinate for a particular
  copy. `cam-pin` moves the camera to keep a world point under a screen point, subject to the limits. `cam-fit` frames
  an upright box with top, right, bottom and left insets.
- At zoom zero the world spans 256 points. Every level doubles that span. `map-scale` stops at levels -59 and 59.
  `tile-key` packs valid addresses into 53 bits: 5 for the level, then 24 each for column and row. Both indices start
  at zero and must be below `2^z`.

## Drive a frame

1. Start with `gest-new`, `motion-new` and `pyr-new`. Use one monotonic clock in seconds for touches and frames.
2. Pass `gest-step` a phase (0 down, 1 move, 2 up, 3 cancel), nonnegative pointer ID, position and time. Deliver
   queued moves before `gest-tick`. Call it while `gest-waiting?` is true, even when the camera is still.
   - Travel beyond 8 points starts a drag. A second finger can pan, pinch or twist. A second tap can become a
     one-finger zoom after 4 points. The sample that crosses a threshold already moves the view, by all travel since
     landing, so a gesture sampled once works and a finger that returns to its start restores a view within the limits.
   - Turning has a dead zone of 7 degrees either way from the landing angle, subtracted from the twist. The view never
     jumps by it. Release uses the last tracked position.
   - Fingers of a pair report one by one, and half of a pan looks like a pinch or a twist. So every `ActPinch` covers
     all travel since the last pose the pair agreed on, and `again` marks one that replaces the act before it.
     `motion-apply` then starts over from the camera before that act. Nothing that a half reported pose turned or
     clamped at a limit stays behind, whichever finger comes first. Which finger reports first can decide whether a
     pair at the edge of the dead zone starts to pinch. If something else moved the camera since that act, only what
     the act did inside the limits is taken back. Apply all touch events of a frame before drawing it, so that no half
     pose is shown.
   - A pair agrees on its last pose when a sample of either finger comes more than 40 ms after the first one since the
     pose before. Once both fingers have reported, more than 2 ms after the last sample is enough. Give all samples of
     one frame the same time. Otherwise either limit can fall between the two halves of a pan that follows a move of
     one finger alone, and the first half counts as a pinch.
   - Speeds are measured between agreed poses. On release, a pose that both fingers reported counts at once. One finger
     alone counts only if more than 40 ms lie between its first and its last move sample since the last agreed pose.
     The time from the last move to the lift does not count. A shorter solo move zooms and turns the view but adds no
     speed. The speed measured up to the last agreed pose stays, so the lift can still emit `ActSpin`.
   - A released pinch coasts only in what it changed: zoom needs 12 points and turn 7 degrees from the landing pose. A
     plain two-finger pan therefore ends without a spin.
   - Deliver the samples of both fingers interleaved in order of time, or only the last sample of each finger per frame.
     A platform may instead hand over one batch per finger. Such batches are safe unmerged only while they cover the
     same times to within 2 ms and span at most 40 ms. Merge longer ones by time first, or one finger counts as alone.
   - Give finite times and positions. A landing or move with a time or position that is not finite, or beyond 1e300 in
     size, is ignored, and so is such a tick. A lift always ends the touch, but throws the map only at a finite time
     from 0 to 70 ms after the last move. A move whose time runs backwards still moves the view, and never sets the
     clock back. `motion-apply` takes a speed that is not finite, or beyond 1e300, as zero. A pan, pinch or quick zoom
     with any such number changes neither the motion nor the camera.
   - `ActQuickZoom` carries the zoom offset from the start of the gesture before and after the move. `motion-apply`
     remembers the starting zoom, so travel past a zoom limit counts on the way back and the anchor restores the exact
     zoom. Limits that close in meanwhile bound the zoom but keep the start, and so do acts for the app alone. Another
     change of zoom starts a new reference without a jump.
   - A hold fires on the second tick after half a second so a move behind a slow frame can win. `ActHoldMove` and
     `ActHoldEnd` report movement and cancellation without dragging the view.
3. Feed acts in order to `motion-apply`. `ActTouch` stops motion. A double tap zooms in; a two-finger tap zooms out.
   Call `motion-tick` with the current time and elapsed frame time until `motion-moving?` is false. Coasting
   integrates exponential decay over the frame. A negative frame time counts as zero. `motion-zoom-by` accumulates
   steps; `motion-turn-to` takes the shorter turn. Both outlive a lift: the spin of a released pinch cannot erase
   their targets or push past them. A zoom target beyond the current limits ends at the limit. `motion-fly` follows a
   zoom arc based on van Wijk and Nuij, *Smooth and efficient zooming and panning* (2003), with rho 1.42. It uses the
   shorter wrapped path and snaps to the destination on arrival.
4. Call `tiles-visible` with the camera, limits and inclusive tile level range. It selects the nearest allowed level,
   returning no tiles for an invalid range or view. Avoid forcing a detailed level far above the view zoom: the
   complete visible list must fit in memory. In each copy of the world, the walk starts from the squares around the
   view at that level, or at the nearest level above it where they are 99 or fewer. It tests separating axes, pruning
   entire quadrants. Its list of pending squares holds that start and at most three siblings per level. A square within
   rounding error of an edge also checks the squares that contain it, at most one per level.
   - A pairing heap then puts the tiles in order, nearest first. Smaller keys, then smaller copies, go first at equal
     distance. For `q` visited squares, `e` of them at an edge, and `v` visible tiles at level `z`, the whole call costs
     `O(q + e z + v log v)` time and `O(v + z)` space. This holds for any camera and limits. All of it runs in loops, so
     the stack does not grow with the number of tiles.
5. `pyr-want` returns the next pyramid, keys to request nearest first and keys to cancel in ascending order. Only
   cancelled keys are sorted: `c` of them among `n` tiles cost `O(n + c log c)`. Copies share requests. Answer with
   `pyr-ready`, `pyr-empty` or `pyr-failed`. Retries wait 1, 2, 4, 8, 16 and then 30 seconds. The host schedules
   retries and filters superseded responses. Give distinct pictures unique handles. A duplicate delivery returns only a
   redundant handle to free, never the current handle.
6. `pyr-draw` returns the updated pyramid and a back-to-front list. Draw the normalized source square `(sx, sy, ss)`
   at `(x, y)` with the given size, clockwise turn about that corner and opacity. Missing or fading tiles use a cut
   from the nearest ready ancestor, then ready immediate children. Fade only with full backing coverage. Empty tiles
   are deliberately blank. Preload a root tile for coverage. Request frames while `pyr-moving?` reports a fade.
7. `pyr-sweep` returns old handles to release. Its cap counts ready pictures, not requests or negative results. It
   protects every key in the last draw list, even when that exceeds the cap or timestamps tie. The least recently used
   go first, smaller keys on a tie, whatever the hash seed or arrival order. Give finite times. If one is not a number,
   a sweep still releases as many tiles, but their order is not defined. Discard the pyramid when changing data sources;
   the host owns remaining handles and any in-flight requests. Empty and failed tiles stay recorded in the `Pyramid`
   until it is discarded, since a sweep releases ready pictures only.
   - A sweep scans all `R` ready entries once. The `m` of them that the last draw list did not use go into the same kind
     of pairing heap, which gives up the oldest `k`. A single removal can cost `O(m)`, but a whole sweep takes
     `O(R + k log(max(2, m)))` time and `O(m)` space for any times of last use. The heap runs in loops on a stack of
     fixed depth. A sweep within the cap costs `O(1)`.

## Bound the persistent store

`cache-new` accepts a byte cap. A negative cap means zero. `cache-bytes` counts unpinned bodies only;
`cache-pinned-bytes` counts the rest. `cache-count` includes both. The directory never holds the bodies.

- `cache-put` records size and time. `cache-hit` refreshes only newer times. `cache-drop` forgets a missing body. Keys
  and timestamps are unsigned 56-bit values, sizes unsigned 32-bit values. Validate before replacing a body: an
  invalid put leaves existing metadata alone and returns the rejected key for deletion only if it was absent.
- `cache-pin` counts owners up to 65,535. `cache-unpin` makes an entry eligible for eviction when its last owner
  leaves. An unpinned write or final unpin larger than the cap discards just that key. When unpinned bytes exceed the
  cap, unpinned entries go in ascending order of time, then key, until at most `cap - floor(cap / 10)` bytes are left.
  - A write that overflows the cap and is itself larger than that target cannot stay. It takes with it every unpinned
    entry that sorts before it: all older ones, and those of the same time with a smaller key. Entries that sort after
    it stay if they fit the target. With rising times nothing sorts after a new write, so the cache keeps no unpinned
    entry. Avoid single tiles above 90 percent of the cap.
- A binary trie by time, then key, has exactly one leaf per unpinned entry. Each fork parts its entries by the highest
  bit in which any two of them differ, and repeats the oldest one, so the root names the next entry to evict. An entry's
  own time and key lead to its leaf. Changes and removals copy that one path, without scanning pinned tiles or
  accumulating stale records.
  - A path has at most `d = min(n, 112)` forks for `n` entries, one per bit of time and key, and about `log2(n)` when
    times are spread evenly. The recursion is as deep as the path, so no choice of times and keys can take it past 112.
  - With expected constant-time map operations, lookup costs `O(1)` and an age change or removal costs `O(d)`. Evicting
    `k` tiles costs `O(k d)`. `cache-load` adds its `n` entries one by one, in `O(n d)` for any order of times.
- `cache-dirty` returns a clean snapshot and changed shards, including empty replacements. Write bodies before
  publishing the shards that name them, then delete evicted bodies. Adopt the clean snapshot only after saving. A
  failed save can be retried from the previous snapshot. The host is responsible for atomic publication.
- Each of 64 shards stores `TKC1`, a one-byte shard ID, a four-byte count, records in key order and a four-byte CRC32C
  over header and records. Each record uses 7, 4, 7 and 2 little-endian bytes for key, size, time and pins. Encoding a
  shard with `m` entries costs `O(m log m)` for canonical key order.
- `cache-load` checks framing, length, checksum, key membership and uniqueness before accepting a shard. The first
  valid copy wins, even if empty. It returns the cache, evictions under the supplied cap and rejected shard IDs.
  Persist changes from a smaller cap before deleting the evicted bodies.

## Verification and isolation

The [Kit runner](../../../tests/touch_kit/run_touch_kit_tests.aln) runs both fixed-seed suites:

- [Canvas](../../../tests/touch_kit/test_map_canvas.aln): 100,000 round trips, 20,000 clamped views, 50,000 anchor
  checks, gesture scripts with slow frames, 4,000 motions and 1,000 flights. Polygon clipping checks the visible set
  through level 7. A deep view exercises level 24. Draw tests sample 24,000 points and track handle lifetime over
  3,000 steps. Pans by a pair run in 1,440 combinations of report order, spacing, direction, place and zoom, limits
  included, and 6,000 random rounds must not depend on which finger reports first. Another 1,152 pans follow a move of
  one finger alone and must coast alike in both orders. Pinches repeat 3,000 times after other changes of the camera,
  and 20,000 random touches and acts reach places up to 1e300. Exact cases cover single-sample gestures, zoom
  restoration at both limits and as they move, lifts after pans, pinches and twists, times, positions and speeds that
  are not finite, the wrapping seam, empty views, extreme zooms, tied sweeps and cancel order. Views and sweeps of
  about 4,000 and 16,000 tiles must take a similar time in every order: from the middle out, which is the worst for a
  sort that splits there, from both ends in, rising, falling and all equal. When Node is present, these run again as
  compact Wasm32 without tail calls.
- [Cache](../../../tests/touch_kit/test_tile_cache.aln): 60,000 operations against a scan-based reference, incremental
  saves and reloads, 3,000 damaged directories, duplicate shards, ties and oversized replacements. Loads of up to 5,000
  entries with falling, rising, tied and random times must drain in exact order, at once and after changes.

Both suites compile under `--strict-types` for x86-64. The cache suite also builds for Wasm32, and so does the canvas
suite without its last part, which starts Node.

These modules form the opt-in add-on tier of the
[Kit budget](alien-touch-kit-design.md#24-reconciled-file-and-loc-budget--3440-loc--3500-loc). The
[zero-bloat gate](../../../tests/touch_kit/test_zero_bloat.aln) caps the canvas at 600 lines and the cache at 170,
apart from the 19 core modules, which keep their 3,440-line cap (3,500 hard). Builds that import neither module do
not change by a byte. The limits of 600 lines per file and 120 per function apply to both tiers.
