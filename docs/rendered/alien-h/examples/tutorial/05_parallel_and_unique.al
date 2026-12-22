//! examples/tutorial/05_parallel_and_unique.aln -- Lesson 5: Pure parallelism (par-let) & affine !T
//! Run: build/alien --strict-types --file examples/tutorial/05_parallel_and_unique.aln --run main

/// Sums elements in [i, n) of a borrowed &i64-vec without copying.
fn `sum-range`(v: &`i64-vec`, i: i64, n: i64, acc: i64) -> i64 {
  if i >= n { acc } else { `sum-range`(v, i + 1, n, acc + `i64-vec-ref`(v, i)) }
}

/// Pure helper summing a borrowed batch of expense amounts via pure par-let (scheduled across available cores when beneficial).
pub fn `par-sum-batch`(v: &`i64-vec`) -> i64 {
  let n = `i64-vec-len`(v);
  let mid = n / 2;
  par_let { lo = `sum-range`(v, 0, mid, 0), hi = `sum-range`(v, mid, n, 0) } { lo + hi }
}

/// Fills a uniquely owned !i64-vec in place (zero extra copies; each i64-vec-set returns the unique handle).
pub fn `fill-buckets`(buf: !`i64-vec`, i: i64, n: i64) -> !`i64-vec` {
  if i >= n { buf } else { `fill-buckets`(`i64-vec-set`(buf, i, (i + 1) * 100), i + 1, n) }
}

/// Builds two unique !i64-vec buffers in place, sums both concurrently with pure par-let,
/// then updates slot 0 of buffer a in place (FBIP) and re-sums with zero copies.
pub fn `analyze-parallel`() -> (i64, i64, i64) {
  let a: !`i64-vec` = `fill-buckets`(`i64-vec-make`(4, 0), 0, 4);
  let b: !`i64-vec` = `fill-buckets`(`i64-vec-make`(6, 0), 0, 6);
  let totals = par_let { ta = `par-sum-batch`(a), tb = `par-sum-batch`(b) } { [ta, tb] };
  let a2: !`i64-vec` = `i64-vec-set`(a, 0, 500);
  let `after-a` = `par-sum-batch`(a2);
  [`vec-ref`(totals, 0), `vec-ref`(totals, 1), `after-a`]
}

/// Prints deterministic parallel totals and post-FBIP sum.
pub fn main() -> i64 !io {
  let_par { res = `analyze-parallel`() } {
    print(cat("Batch A=", str(`vec-ref`(res, 0)), " Batch B=", str(`vec-ref`(res, 1)), " After in-place update=", str(`vec-ref`(res, 2))));
    0
  }
}
