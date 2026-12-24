//! examples/hello_pure.aln -- Pure-by-default Alien v2 showcase
//! Showcases: (module)/(import :as), generic (data)/(struct), refined (type ...) aliases,
//! singleton symbol unions + exhaustive bare-key case, nullable (? T) with flow-sensitive narrowing,
//! heterogeneous (tuple ...), typed bind over (values ...), typed lambda, effect-polymorphic (!e) helpers,
//! inline refinements, verified recursion (decreases), scoped (with-arena ...), deep match with :when,
//! polymorphic length-indexed (i32-vec N) + linear !i32-vec + u8-vec SIMD ops, and full certification
//! under --strict-types, --verify (Lean 4), and --verify-native (alien-verify).
//! Run: build/alien --strict-types --file examples/hello_pure.aln --run demo

module adt.core {
  export { option, none, some, `option-p`, `none-p`, `some-p`, `some-val`, result, ok, err, `result-p`, `ok-p`, `err-p`, `ok-val`, `err-msg`, box, `make-box`, `box-p`, `box-val`, `box-with-val`, `unwrap-or`, `score-result` };

  /// Optional value ADT representing either absence (`None`) or a present payload (`Some`).
  enum option<a> { none(), some(val: a) }


  /// Fallible outcome ADT representing either a success value (`Ok`) or an error message (`Err`).
  enum result<ok, err> { ok(val: ok), err(msg: err) }


  /// Generic single-field immutable wrapper struct.
  struct box<a> { val: a }


  /// Extracts a positive Some payload or falls back to preserve the >= 0 refinement postcondition.
  pub fn `unwrap-or`(opt: option<i64>, fallback: i64 where fallback >= 0) -> (i64 where result >= 0) {
    match opt {
      none => fallback,
      some(v) if v > 0 => v,
      some(_) => fallback,
    }
  }


  /// Demonstrates nested Option/Result pattern matching with :when guards and a non-negative refinement.
  pub fn `score-result`(opt: option<result<i64, str>>) -> (i64 where result >= 0) {
    match opt {
      none => 0,
      some(res) => match res {
        ok(n) if n > 10 && n <= 1000000 => n * 2,
        ok(n) if n > 0 => n,
        ok(_) => 0,
        err(_msg) => 0,
      },
    }
  }
}

import adt.core as adt;

/// Non-negative 61-bit integer refinement alias.
type nonnegi64 = (i64 as n where n >= 0);

/// Strictly positive 61-bit integer refinement alias.
type posi64 = (i64 as n where n > 0);

/// Closed singleton symbol union tagging the outcome of demo.
type purestatus = '`pure-ok` | '`pure-degraded`;

/// Optional integer score returning nil outside the supported tier range.
type optscore = ?i64;

/// Fixed 2-tuple pairing quotient and remainder scores.
type scorepair = (i64, i64);

/// Fixed 6-tuple carrying budget, entry, and ADT scores produced inside the arena pass.
type arenareport = (i64, i64, i64, i64, i64, i64);

/// Fixed 4-tuple summarizing arena budget quotient, remainder, entry id, and squared id.
type arenastats = (i64, i64, i64, i64);

/// Fixed 2-tuple pairing scored Some/Ok and None fallback ADT outcomes.
type adtstats = (i64, i64);

/// Fixed 4-tuple summarizing packed i32-vec and u8-vec SIMD dot, sum, and find results.
type simdstats = (i64, i64, i64, i64);

/// Fixed 3-tuple packing magic tag, version number, and payload value.
type headerinfo = (str, i64, i64);

/// Top-level result tuple returned by demo combining status, arena, ADT, SIMD, and header summaries.
type demoresult = (sym, arenastats, adtstats, simdstats, headerinfo);

/// Generic polymorphic tuple swap demonstrating explicit function-level type parameters.
pub fn swap<a, b>(p: (a, b)) -> (b, a) { [`vec-ref`(p, 1), `vec-ref`(p, 0)] }

/// Computes an optional tier bonus returning nil outside the supported 1..100 range.
fn `lookup-bonus`(tier: i64) -> optscore { if tier > 0 && tier <= 100 { tier * 7 } else { nil } }

/// Unwraps a nullable score via flow-sensitive narrowing to a guaranteed i64.
pub fn `score-or`(opt: optscore, fallback: i64) -> i64 { if !null(opt) { opt } else { fallback } }

/// Accepts any effect-annotated endomorphism and returns its seed value while preserving effect !e.
pub fn `keep-seed`<a, !e>(_f: fn(a) !e -> a, x: a) -> a !e { x }

/// Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
fn `clamp-pos`(x: posi64) -> nonnegi64 { if x > 100 { 100 } else { x } }

/// Maps a closed PureStatus tag to its status code via exhaustive bare-key case (no catch-all arm).
fn `status-code`(st: purestatus) -> i64 {
  case st {
    (`pure-ok`) => 1,
    (`pure-degraded`) => 0,
  }
}

/// Computes a boxed, clamped, and scored ADT value from a seed integer with verified refinements.
fn `compute-adt-score`(seed: i64) -> i64 {
  let clamped = if seed > 0 { `clamp-pos`(seed) } else { 0 };
  let boxed = `adt/make-box`(clamped);
  `adt/score-result`(adt::some(adt::ok(`adt/box-val`(boxed))))
}

/// Unwraps an empty Option against a non-negative fallback with verified refinements.
fn `compute-adt-none`(fallback: i64) -> i64 {
  `adt/unwrap-or`(adt::none(), if fallback >= 0 { fallback } else { 0 })
}

/// Increments elements [0, rem) of a linear 4-lane !i32-vec in place with verified bounds and termination.
fn `bump-i32`(iv: !`i32-vec`<4>, rem: nonnegi64) -> !`i32-vec`<4> {
  decreases(rem);
  if rem <= 0 { iv } else {
    let_par { idx = rem - 1 } {
      if idx >= 0 && idx < `i32-vec-len`(iv) {
        let_par { cur = `i32-vec-ref`(iv, idx) } {
          `bump-i32`(`i32-vec-set`(iv, idx, if cur >= -1000000 && cur <= 1000000 { cur + 1 } else { cur }), idx)
        }
      } else { iv }
    }
  }
}

/// Polymorphic bounded dot product requiring both packed i32 vectors to share the same static length N.
fn `dot-i32`<n>(a: `i32-vec`<n>, b: `i32-vec`<n>) -> nonnegi64 {
  let_par { raw = `i32-vec-dot`(a, b) } { if raw >= 0 && raw <= 1000000 { raw } else { 0 } }
}

/// Allocates a 4-element !i32-vec initialized to 10 and increments every slot in place.
fn `make-bumped-i32`() -> !`i32-vec`<4> { `bump-i32`(`i32-vec-make`(4, 10), 4) }

/// Allocates the 4-lane packed i32 weight vector consumed by the dot product.
fn `make-weights-i32`() -> `i32-vec`<4> { `i32-vec-make`(4, 2) }

/// Builds the 5-byte u8 tag buffer carrying a marker byte at index 2.
fn `make-tags-u8`() -> `u8-vec`<5> { `u8-vec-set`(`u8-vec-make`(5, 65), 2, 73) }

/// Exercises packed length-indexed !i32-vec and u8-vec SIMD primitives and returns a fixed-arity SimdStats tuple.
fn `simd-summary`() -> simdstats {
  let w0 = `make-weights-i32`();
  let iv1 = `make-bumped-i32`();
  let idot = `dot-i32`(w0, iv1);
  let `isum-raw` = `i32-vec-sum`(iv1);
  let isum = if `isum-raw` >= 0 && `isum-raw` <= 1000000 { `isum-raw` } else { 0 };
  let uv1 = `make-tags-u8`();
  let `uidx-raw` = `u8-vec-find`(uv1, 73, 0);
  let uidx = if `uidx-raw` >= -1 && `uidx-raw` <= 1000000 { `uidx-raw` } else { -1 };
  let `usum-raw` = `u8-vec-sum`(uv1);
  let usum = if `usum-raw` >= 0 && `usum-raw` <= 1000000 { `usum-raw` } else { 0 };
  [idot, isum, uidx, usum]
}

/// Packs a fixed-arity heterogeneous header record as (tuple str i64 i64).
fn `make-header`(magic: str, ver: i64, val: i64) -> headerinfo { [magic, ver, val] }

/// Returns a pure typed closure incrementing bounded integers by 2.
fn `make-stepper`() -> fn(i64) !pure -> i64 {
  |n: i64| -> i64 { if n >= -1000 && n <= 1000 { n + 2 } else { 0 } }
}

/// Splits a bounded total into quotient and remainder via typed bind over (values ...).
fn `split-budget`(total: i64) -> scorepair {
  if total >= 0 && total <= 10000 {
    let (q: i64, r: i64) = `values`(total / 4, total % 4);
    [q, r]
  } else { [0, 0] }
}

/// Builds a 2-element length-indexed (vec i64 2) holding (id, id^2) for bounded id values.
fn `make-entry`(id: i64) -> vec<i64; 2> { if id >= 0 && id <= 100000 { [id, id * id] } else { [0, 0] } }

/// Packs the 6 arena-pass integers into a fixed-arity ArenaReport tuple.
fn `pack-arena-report`(q: i64, r: i64, id: i64, sq: i64, `s-score`: i64, `s-none`: i64) -> arenareport { [q, r, id, sq, `s-score`, `s-none`] }

/// Runs the arena-scoped budget split, ADT scoring, and entry lookup, returning an ArenaReport tuple.
fn `run-arena-pass`(`seed-val`: i64, fallback: i64) -> arenareport {
  with_arena {
    let budget = `split-budget`(170);
    let `s-score` = `compute-adt-score`(`seed-val`);
    let `s-none` = `compute-adt-none`(fallback);
    let entry = `make-entry`(42);
    {
      let (q: i64, r: i64, id: i64, sq: i64) = `values`(`vec-ref`(budget, 0), `vec-ref`(budget, 1), `vec-get-or`(entry, 0, 0), `vec-get-or`(entry, 1, 0));
      `pack-arena-report`(q, r, id, sq, `s-score`, `s-none`)
    }
  }
}

/// End-to-end pure showcase combining qualified ADTs, strict types, nullable narrowing,
/// heterogeneous tuples, typed bind/lambda, effect polymorphism, arenas, and SIMD vecs.
pub fn demo() -> demoresult {
  let `seed-pair` = swap([0, 19]);
  let _stepper = `make-stepper`();
  let s0 = `vec-ref`(`seed-pair`, 0);
  let `seed-val` = if s0 > 0 && s0 <= 1000 { s0 + 2 } else { 1 };
  let fallback = `score-or`(`lookup-bonus`(1), 0);
  let `arena-res` = `run-arena-pass`(`seed-val`, fallback);
  let simd = `simd-summary`();
  let hdr = `make-header`("ALIEN", 2, `vec-ref`(`arena-res`, 2));
  let st = if `=`(`status-code`('`pure-ok`), 1) { '`pure-ok` } else { '`pure-degraded` };
  [st, [`vec-ref`(`arena-res`, 0), `vec-ref`(`arena-res`, 1), `vec-ref`(`arena-res`, 2), `vec-ref`(`arena-res`, 3)], [`vec-ref`(`arena-res`, 4), `vec-ref`(`arena-res`, 5)], simd, hdr]
}
