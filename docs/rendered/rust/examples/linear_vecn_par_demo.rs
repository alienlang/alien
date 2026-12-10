// [Alien pure view (rust) | 13 fns, 1 structs | 0 effectful]
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;
pub fn al_int_add(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_add(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_sub(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_sub(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_mul(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_mul(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}

fn _al_vec_append_max<T: Clone>(a: &[T], b: &[T], max_len: usize) -> Vec<T> { if a.len().checked_add(b.len()).map_or(true, |n| n > max_len) { panic!("vector size limit exceeded"); } [a, b].concat() }
fn al_vec_append<T: Clone>(a: &[T], b: &[T]) -> Vec<T> { _al_vec_append_max(a, b, 33554432) }
fn al_vec_push<T: Clone>(v: &[T], x: T) -> Vec<T> { if v.len() >= 33554432 { panic!("vector size limit exceeded"); } let mut out = v.to_vec(); out.push(x); out }
fn al_vec_sub<T: Clone>(v: &[T], lo: i64, hi: i64) -> Vec<T> { if lo < 0 || hi < lo || (hi as usize) > v.len() { panic!("Index out of bounds"); } v[lo as usize..hi as usize].to_vec() }
fn al_vec_take<T: Clone>(v: &[T], k: i64) -> Vec<T> { al_vec_sub(v, 0, k) }
fn al_vec_drop<T: Clone>(v: &[T], k: i64) -> Vec<T> { al_vec_sub(v, k, v.len() as i64) }
fn al_vec_tail<T: Clone>(v: &[T]) -> Vec<T> { al_vec_sub(v, 1, v.len() as i64) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored

/// Structured summary returned by main so both compiled modes and Lean 4 share a typed result.
pub struct LinearReport {
    pub joined_len: i64,
    pub tail_len: i64,
    pub left_len: i64,
    pub right_len: i64,
    pub mid_len: i64,
    pub mid_head: AlienInt,
    pub rejoin_len: i64,
    pub shifted_tail: AlienInt,
    pub double_len: i64,
    pub fbip_total: AlienInt,
}

pub fn make_linearreport(joined_len: i64, tail_len: i64, left_len: i64, right_len: i64, mid_len: i64, mid_head: AlienInt, rejoin_len: i64, shifted_tail: AlienInt, double_len: i64, fbip_total: AlienInt) -> LinearReport {
    LinearReport { joined_len, tail_len, left_len, right_len, mid_len, mid_head, rejoin_len, shifted_tail, double_len, fbip_total }
}

/// Concatenates two length-indexed i64 vectors into one of exact static length (+ M N).
pub fn join_tracks(a: Vec<i64> /* len=M */, b: Vec<i64> /* len=N */) -> Vec<i64> /* len=(+ M N) */ {
    debug_assert!(((a.len() + b.len()) <= 33554432));
    al_vec_append(&(a), &(b))
}

/// Appends one sample to a length-N vector, producing exact static length (+ N 1).
pub fn push_sample(v: Vec<i64> /* len=N */, x: i64) -> Vec<i64> /* len=(+ N 1) */ {
    debug_assert!((v.len() < 33554432));
    al_vec_push(&(v), x)
}

/// Drops the leading element of a length-N vector, producing exact static length (- N 1).
pub fn drop_first(v: Vec<i64> /* len=N */) -> Vec<i64> /* len=(- N 1) */ {
    al_vec_tail(&(v))
}

/// Extracts the left length-M prefix from a combined (+ M N) vector via vec-take.
pub fn split_left(ab: Vec<i64> /* len=(+ M N) */, a: Vec<i64> /* len=M */, b: Vec<i64> /* len=N */) -> Vec<i64> /* len=M */ {
    al_vec_take(&(ab), a.len())
}

/// Extracts the right length-N suffix from a combined (+ M N) vector via vec-drop.
pub fn split_right(ab: Vec<i64> /* len=(+ M N) */, a: Vec<i64> /* len=M */, b: Vec<i64> /* len=N */) -> Vec<i64> /* len=N */ {
    al_vec_drop(&(ab), a.len())
}

/// Extracts an interior length-N window from a (+ M N 2) buffer via vec-sub.
pub fn window_mid(v: Vec<i64> /* len=(+ M N 2) */, a: Vec<i64> /* len=M */, b: Vec<i64> /* len=N */) -> Vec<i64> /* len=N */ {
    al_vec_sub(&(v), (a.len() + 1), ((a.len() + b.len()) + 1))
}

/// Splits a combined (+ M N) vector at (len a) and rejoins both halves, preserving (+ M N).
pub fn split_rejoin(ab: Vec<i64> /* len=(+ M N) */, a: Vec<i64> /* len=M */, b: Vec<i64> /* len=N */) -> Vec<i64> /* len=(+ M N) */ {
    debug_assert!(((a.len() + b.len()) <= 33554432));
    al_vec_append(&(al_vec_take(&(ab), a.len())), &(al_vec_drop(&(ab), a.len())))
}

/// Pushes one value and drops the head, statically returning to length N.
pub fn shift_window(v: Vec<i64> /* len=N */, x: i64) -> Vec<i64> /* len=N */ {
    debug_assert!((v.len() < 33554432));
    al_vec_tail(&(al_vec_push(&(v), x)))
}

/// Verifies a 2*N length relationship anchored by parameter a of length N.
pub fn double_len_check(a: Vec<i64> /* len=N */, b: Vec<i64> /* len=(* 2 N) */) -> i64 {
    let result = b.len();
    debug_assert!((result == (2 * a.len())));
    result
}

/// Sums positive elements in [i, i+rem) of a borrowed &i64-vec, proving non-negativity and termination.
// local
fn sum_pos_range(v: &[i64], i: i64, rem: i64, acc: AlienInt) -> AlienInt {
    // decreases: rem
    debug_assert!(((i >= 0) && (rem >= 0) && ((i + rem) <= v.len()) && ((i + rem) <= 33554432) && (acc >= 0)));
    let result = (if (rem <= 0) { acc } else { (if (i < v.len()) { {
        let x = al_vec_ref(v, i);
        if (x > 0) {
            sum_pos_range(v, (i + 1), (rem - 1), al_int_add(acc, x))
        } else {
            sum_pos_range(v, (i + 1), (rem - 1), acc)
        }
    } } else { acc }) });
    debug_assert!((result >= 0));
    result
}

/// Reads both halves of a borrowed &i64-vec concurrently inside pure par-let without copying.
pub fn par_sum_borrowed(v: &[i64]) -> AlienInt {
    let n = v.len();
    if (n <= 33554432) {
        let mid = al_div(n, 2);
        // par-let
        let lo = sum_pos_range(v, 0, mid, 0);
        let hi = sum_pos_range(v, mid, (n - mid), 0);
        al_int_add(lo, hi)
    } else {
        0
    }
}

/// Borrows a unique !i64-vec concurrently in par-let, updates slot idx in place via FBIP, and re-sums in parallel.
// !unique: v: !i64-vec
pub fn par_borrow_fbip(v: Vec<i64>, idx: i64, val: i64) -> AlienInt {
    debug_assert!(((idx >= 0) && (idx < v.len()) && (v.len() <= 33554432)));
    let n = v.len();
    let before = {
        // par-let
        let s = sum_pos_range(&v, 0, n, 0);
        let cur = al_vec_ref(v, idx);
        al_int_add(s, cur)
    };
    let v2: Vec<i64> = i64_vec_set(v, idx, val); // !unique
    let after = par_sum_borrowed(&v2);
    al_int_add(before, after)
}

/// Runs the linear-length vector algebra and zero-copy par-let borrow + FBIP reuse showcase.
pub fn main() -> LinearReport {
    let a = i64_vec_set(vec![10; (2) as usize], 1, 20);
    let b = i64_vec_set(i64_vec_set(vec![30; (3) as usize], 1, 40), 2, 50);
    let ab = join_tracks(a, b);
    let ab_p = push_sample(ab, 60);
    let tail_v = drop_first(ab_p);
    let left_v = split_left(ab, a, b);
    let right_v = split_right(ab, a, b);
    let padded = push_sample(push_sample(ab, 70), 80);
    let mid_v = window_mid(padded, a, b);
    let rejoined = split_rejoin(ab, a, b);
    let shifted = shift_window(a, 99);
    let dbl_n = double_len_check(a, join_tracks(a, a));
    let u0: Vec<i64> = vec![1; (6) as usize]; // !unique
    let u1: Vec<i64> = i64_vec_set(i64_vec_set(i64_vec_set(u0, 1, 2), 2, 3), 3, 4); // !unique
    let uniq: Vec<i64> = i64_vec_set(i64_vec_set(u1, 4, 5), 5, 6); // !unique
    let fbip_total = par_borrow_fbip(uniq, 2, 13);
    make_linearreport(
        ab.len(),
        tail_v.len(),
        left_v.len(),
        right_v.len(),
        mid_v.len(),
        (if (mid_v.len() > 0) { mid_v[0] } else { 0 }),
        rejoined.len(),
        (if (shifted.len() > 1) { shifted[1] } else { 0 }),
        dbl_n,
        fbip_total
    )
}

