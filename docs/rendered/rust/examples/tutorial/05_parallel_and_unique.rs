// [Alien pure view (rust) | 5 fns, 0 structs | 1 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored

/// Sums elements in [i, n) of a borrowed &i64-vec without copying.
// local
fn sum_range(v: &[i64], i: i64, n: i64, acc: i64) -> i64 {
    if (i >= n) {
        acc
    } else {
        sum_range(v, (i + 1), n, (acc + al_vec_ref(v, i)))
    }
}

/// Pure helper summing a borrowed batch of expense amounts via pure par-let (scheduled across available cores when beneficial).
pub fn par_sum_batch(v: &[i64]) -> i64 {
    let n = v.len();
    let mid = al_div(n, 2);
    // par-let
    let lo = sum_range(v, 0, mid, 0);
    let hi = sum_range(v, mid, n, 0);
    (lo + hi)
}

/// Fills a uniquely owned !i64-vec in place (zero extra copies; each i64-vec-set returns the unique handle).
// !unique: buf: !i64-vec, -> !i64-vec
pub fn fill_buckets(buf: Vec<i64>, i: i64, n: i64) -> Vec<i64> {
    if (i >= n) {
        buf
    } else {
        fill_buckets(i64_vec_set(buf, i, ((i + 1) * 100)), (i + 1), n)
    }
}

/// Builds two unique !i64-vec buffers in place, sums both concurrently with pure par-let,
/// then updates slot 0 of buffer a in place (FBIP) and re-sums with zero copies.
pub fn analyze_parallel() -> (i64, i64, i64) {
    let a: Vec<i64> = fill_buckets(vec![0; (4) as usize], 0, 4); // !unique
    let b: Vec<i64> = fill_buckets(vec![0; (6) as usize], 0, 6); // !unique
    let totals = {
        // par-let
        let ta = par_sum_batch(&a);
        let tb = par_sum_batch(&b);
        vec![ta, tb]
    };
    let a2: Vec<i64> = i64_vec_set(a, 0, 500); // !unique
    let after_a = par_sum_batch(&a2);
    vec![totals[0], totals[1], after_a]
}

/// Prints deterministic parallel totals and post-FBIP sum.
// !caps: !io
pub fn main() -> i64 {
    let res = analyze_parallel();
    print(concat("Batch A=", res[0].to_string(), " Batch B=", res[1].to_string(), " After in-place update=", res[2].to_string()));
    0
}

