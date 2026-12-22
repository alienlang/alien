//! examples/linear_vecn_par_demo.aln -- Linear length-indexed vectors and pure par-let borrows showcase
//! Demonstrates Wave-T21 linear vector length arithmetic and read-only par-let borrows:
//!   - Linear lengths (+ M N), (- N 1), (* 2 N) across vec-append, vec-push, vec-sub,
//!     vec-take, vec-drop, and vec-tail with static length tracking and guard-derived BCE
//!   - Zero-copy read-only &i64-vec and !i64-vec borrows inside pure par-let
//!   - Post-par-let FBIP in-place update preserving unique ownership
//!   - Formal verification of all 9 linear-length specs plus the inductive sum-pos-range
//!     postcondition (>= 0, termination, bounds safety) under --verify-native --caps none
//!     and live Lean 4 (10 proved theorems, 0 sorry)
//! Run:
//!   build/alien --strict-types --caps none --file examples/linear_vecn_par_demo.aln --run main
//! Verify:
//!   build/alien --verify-native --caps none --file examples/linear_vecn_par_demo.aln
//!   d=$(mktemp -d)
//!   build/alien-lean --file examples/linear_vecn_par_demo.aln --module LinearVecnParDemo \
//!     --out "$d/LinearVecnParDemo.lean" && lean -DwarningAsError=true "$d/LinearVecnParDemo.lean"

/// Structured summary returned by main so both compiled modes and Lean 4 share a typed result.
struct linearreport { `joined-len`: i64, `tail-len`: i64, `left-len`: i64, `right-len`: i64, `mid-len`: i64, `mid-head`: int, `rejoin-len`: i64, `shifted-tail`: int, `double-len`: i64, `fbip-total`: int }

/// Concatenates two length-indexed i64 vectors into one of exact static length (+ M N).
pub fn `join-tracks`<m, n>(a: `i64-vec`<m>, b: `i64-vec`<n>) -> `i64-vec`<(m + n)> {
  requires(`i64-vec-len`(a) + `i64-vec-len`(b) <= 33554432);
  `vec-append`(a, b)
}

/// Appends one sample to a length-N vector, producing exact static length (+ N 1).
pub fn `push-sample`<n>(v: `i64-vec`<n>, x: i64) -> `i64-vec`<(n + 1)> {
  requires(`i64-vec-len`(v) < 33554432);
  `vec-push`(v, x)
}

/// Drops the leading element of a length-N vector, producing exact static length (- N 1).
pub fn `drop-first`<n>(v: `i64-vec`<n>) -> `i64-vec`<(n - 1)> { `vec-tail`(v) }

/// Extracts the left length-M prefix from a combined (+ M N) vector via vec-take.
pub fn `split-left`<m, n>(ab: `i64-vec`<(m + n)>, a: `i64-vec`<m>, b: `i64-vec`<n>) -> `i64-vec`<m> { `vec-take`(ab, `i64-vec-len`(a)) }

/// Extracts the right length-N suffix from a combined (+ M N) vector via vec-drop.
pub fn `split-right`<m, n>(ab: `i64-vec`<(m + n)>, a: `i64-vec`<m>, b: `i64-vec`<n>) -> `i64-vec`<n> { `vec-drop`(ab, `i64-vec-len`(a)) }

/// Extracts an interior length-N window from a (+ M N 2) buffer via vec-sub.
sexp("(def (window-mid M N) ((v (i64-vec (+ M N 2))) (a (i64-vec M)) (b (i64-vec N))) -> (i64-vec N)\n  (vec-sub v (+ (i64-vec-len a) 1) (+ (+ (i64-vec-len a) (i64-vec-len b)) 1)))")

/// Splits a combined (+ M N) vector at (len a) and rejoins both halves, preserving (+ M N).
pub fn `split-rejoin`<m, n>(ab: `i64-vec`<(m + n)>, a: `i64-vec`<m>, b: `i64-vec`<n>) -> `i64-vec`<(m + n)> {
  requires(`i64-vec-len`(a) + `i64-vec-len`(b) <= 33554432);
  `vec-append`(`vec-take`(ab, `i64-vec-len`(a)), `vec-drop`(ab, `i64-vec-len`(a)))
}

/// Pushes one value and drops the head, statically returning to length N.
pub fn `shift-window`<n>(v: `i64-vec`<n>, x: i64) -> `i64-vec`<n> {
  requires(`i64-vec-len`(v) < 33554432);
  `vec-tail`(`vec-push`(v, x))
}

/// Verifies a 2*N length relationship anchored by parameter a of length N.
pub fn `double-len-check`<n>(a: `i64-vec`<n>, b: `i64-vec`<(2 * n)>) -> i64 {
  ensures(`=`(result, 2 * `i64-vec-len`(a)));
  `i64-vec-len`(b)
}

/// Sums positive elements in [i, i+rem) of a borrowed &i64-vec, proving non-negativity and termination.
fn `sum-pos-range`(v: &`i64-vec`, i: i64, rem: i64, acc: int) -> int {
  requires(and(i >= 0, rem >= 0, i + rem <= `i64-vec-len`(v), i + rem <= 33554432, acc >= 0));
  ensures(result >= 0);
  decreases(rem);
  cond {
    rem <= 0 => acc,
    i < `i64-vec-len`(v) => let_par { x = `i64-vec-ref`(v, i) } {
      if x > 0 { `sum-pos-range`(v, i + 1, rem - 1, acc + x) } else { `sum-pos-range`(v, i + 1, rem - 1, acc) }
    },
    t => acc,
  }
}

/// Reads both halves of a borrowed &i64-vec concurrently inside pure par-let without copying.
pub fn `par-sum-borrowed`(v: &`i64-vec`) -> int {
  let_par { n = `i64-vec-len`(v) } {
    if n <= 33554432 {
      let_par { mid = n / 2 } {
        par_let { lo = `sum-pos-range`(v, 0, mid, 0), hi = `sum-pos-range`(v, mid, n - mid, 0) } { lo + hi }
      }
    } else { 0 }
  }
}

/// Borrows a unique !i64-vec concurrently in par-let, updates slot idx in place via FBIP, and re-sums in parallel.
pub fn `par-borrow-fbip`(v: !`i64-vec`, idx: i64, val: i64) -> int {
  requires(and(idx >= 0, idx < `i64-vec-len`(v), `i64-vec-len`(v) <= 33554432));
  {
    let n = `i64-vec-len`(v);
    let before = par_let { s = `sum-pos-range`(v, 0, n, 0), cur = `i64-vec-ref`(v, idx) } { s + cur };
    let v2: !`i64-vec` = `i64-vec-set`(v, idx, val);
    let after = `par-sum-borrowed`(v2);
    before + after
  }
}

/// Runs the linear-length vector algebra and zero-copy par-let borrow + FBIP reuse showcase.
pub fn main() -> linearreport {
  let a = `i64-vec-set`(`i64-vec-make`(2, 10), 1, 20);
  let b = `i64-vec-set`(`i64-vec-set`(`i64-vec-make`(3, 30), 1, 40), 2, 50);
  let ab = `join-tracks`(a, b);
  let `ab-p` = `push-sample`(ab, 60);
  let `tail-v` = `drop-first`(`ab-p`);
  let `left-v` = `split-left`(ab, a, b);
  let `right-v` = `split-right`(ab, a, b);
  let padded = `push-sample`(`push-sample`(ab, 70), 80);
  let `mid-v` = `window-mid`(padded, a, b);
  let rejoined = `split-rejoin`(ab, a, b);
  let shifted = `shift-window`(a, 99);
  let `dbl-n` = `double-len-check`(a, `join-tracks`(a, a));
  let u0: !`i64-vec` = `i64-vec-make`(6, 1);
  let u1: !`i64-vec` = `i64-vec-set`(`i64-vec-set`(`i64-vec-set`(u0, 1, 2), 2, 3), 3, 4);
  let uniq: !`i64-vec` = `i64-vec-set`(`i64-vec-set`(u1, 4, 5), 5, 6);
  let `fbip-total` = `par-borrow-fbip`(uniq, 2, 13);
  `make-linearreport`(`i64-vec-len`(ab), `i64-vec-len`(`tail-v`), `i64-vec-len`(`left-v`), `i64-vec-len`(`right-v`), `i64-vec-len`(`mid-v`), if `i64-vec-len`(`mid-v`) > 0 { `i64-vec-ref`(`mid-v`, 0) } else { 0 }, `i64-vec-len`(rejoined), if `i64-vec-len`(shifted) > 1 { `i64-vec-ref`(shifted, 1) } else { 0 }, `dbl-n`, `fbip-total`)
}
