// [Alien pure view (rust) | 771 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// List of physical register names for target register descriptors and ABI pools.
pub type XaAirRaRegList = Vec<String>;

/// Canonical sorted ascending deduplicated integer set used by liveness and CFG passes.
pub type XaAirRaIset = Vec<i64>;

/// Sorted integer position vector used for safepoint, call, and clobber binary searches.
pub type XaAirRaIntVec = Vec<i64>;

/// Register-name to 0-based index map used by target descriptors.
pub type XaAirRaRegIdxMap = HashMap<String, i64>;

/// Integer membership set used by worklists and handler must-spill maps.
pub type XaAirRaIntSet = HashMap<i64, bool>;

/// String/register membership set used for physical register tracking.
pub type XaAirRaStrSet = HashMap<String, bool>;

/// Integer-to-integer map alias (e.g. block order positions, raw slot sizes).
pub type XaAirRaIntMap = HashMap<i64, i64>;

/// Pair of fixnum integers (e.g. `[start . end]` live spans and slot tallies).
pub type XaAirRaIntPair = (i64, i64);

/// Map from vreg ID to its `[start . end]` linear live-interval span pair.
pub type XaAirRaSpanMap = HashMap<i64, XaAirRaIntPair>;

/// Amortized-O(1) two-list FIFO queue `(cons front back)` parameterized by element type.
pub type XaAirRaQueue<A> = (Vec<A>, Vec<A>);

/// Checked strict-less-than comparator function type for polymorphic sorting.
pub type XaAirRaCmp<A> = Box<dyn Fn(A, A) -> bool>;

/// Normalizes a list or vector into a vector for O(1) indexed access in RA passes.
pub fn xa_air_ra_to_vec(xs: Val) -> Vec<Val> {
    if vecp(xs) {
        xs
    } else {
        xa_air_list_to_vec(xs)
    }
}

/// Returns the element count of either a vector or a plain list.
pub fn xa_air_ra_vlen(v: Val) -> i64 {
    if vecp(v) {
        v.len()
    } else {
        xa_list_len(v)
    }
}

/// Indexed element lookup that works uniformly over vectors and lists.
pub fn xa_air_ra_vref(v: Val, i: i64) -> Val {
    if vecp(v) {
        al_vec_ref(v, i)
    } else {
        nth(i, v)
    }
}

/// Structural membership predicate over a list using `equal`.
pub fn xa_air_ra_in_list_p<A>(x: A, xs: Vec<A>) -> bool {
    if xs.is_none() {
        None
    } else if (x == head(xs)) {
        true
    } else {
        xa_air_ra_in_list_p(x, tail(xs))
    }
}

/// Prepends an element to a list only if an `equal` entry is not already present.
pub fn xa_air_ra_add_unique<A>(x: A, xs: Vec<A>) -> Vec<A> {
    if al_truthy(xa_air_ra_in_list_p(x, xs)) {
        xs
    } else {
        cons(x, xs)
    }
}

/// Tail-recursively drops all elements `equal` to the target while preserving order.
pub fn xa_air_ra_filter_neq<A>(x: A, xs: Vec<A>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        reverse(acc)
    } else if (x == head(xs)) {
        xa_air_ra_filter_neq(x, tail(xs), acc)
    } else {
        xa_air_ra_filter_neq(x, tail(xs), cons(head(xs), acc))
    }
}

/// Accumulator loop indexing list elements to their 0-based positions for O(1) class lookup.
pub fn xa_air_ra_map_from_list_loop<A>(xs: Vec<A>, idx: i64, m: HashMap<A, i64>) -> HashMap<A, i64> {
    if xs.is_none() {
        m
    } else {
        xa_air_ra_map_from_list_loop(tail(xs), al_wrap((idx + 1)), map_put(m, head(xs), idx))
    }
}

/// Builds an element-to-index map from a register or symbol list for fast membership tests.
pub fn xa_air_ra_map_from_list<A>(xs: Vec<A>) -> HashMap<A, i64> {
    xa_air_ra_map_from_list_loop(xs, 0, HashMap::new())
}

/// Inserts every item of a list into a boolean set map used by worklists and checks.
pub fn xa_air_ra_wl_set_loop<A>(xs: Vec<A>, m: HashMap<A, bool>) -> HashMap<A, bool> {
    if xs.is_none() {
        m
    } else {
        xa_air_ra_wl_set_loop(tail(xs), map_put(m, head(xs), true))
    }
}

/// Rounds a byte size up to the next multiple of the required stack alignment boundary.
pub fn xa_air_ra_align_up(n: i64, align: i64) -> i64 {
    if ((align <= 1) || (n <= 0)) {
        if (n < 0) {
            0
        } else {
            n
        }
    } else {
        let rem = al_mod(n, align);
        if (rem == 0) {
            n
        } else {
            al_wrap((n + al_wrap((align - rem))))
        }
    }
}

/// Fixnum maximum used for extending live-interval endpoints and frame alignment.
pub fn xa_air_ra_max2(a: i64, b: i64) -> i64 {
    if (a >= b) {
        a
    } else {
        b
    }
}

/// Fixnum minimum used for tracking earliest live-interval start positions.
pub fn xa_air_ra_min2(a: i64, b: i64) -> i64 {
    if (a <= b) {
        a
    } else {
        b
    }
}

/// Two-list FIFO queue: (cons front back)
/// Returns true when both front and back stacks of the amortized-O(1) FIFO queue are empty.
pub fn xa_air_ra_q_empty_p<A>(q: XaAirRaQueue<A>) -> bool {
    (head(q).is_none() && tail(q).is_none())
}

/// Enqueues an item at the back of the two-list FIFO worklist queue in O(1).
pub fn xa_air_ra_q_push<A>(x: A, q: XaAirRaQueue<A>) -> XaAirRaQueue<A> {
    cons(head(q), cons(x, tail(q)))
}

/// Enqueues every element of a list in order onto the FIFO worklist queue.
pub fn xa_air_ra_q_push_list<A>(xs: Vec<A>, q: XaAirRaQueue<A>) -> XaAirRaQueue<A> {
    if xs.is_none() {
        q
    } else {
        xa_air_ra_q_push_list(tail(xs), xa_air_ra_q_push(head(xs), q))
    }
}

/// Dequeues the head item and returns `(cons item next-queue)`, reversing the back stack when needed.
pub fn xa_air_ra_q_pop<A>(q: XaAirRaQueue<A>) -> (A, XaAirRaQueue<A>) {
    let front = head(q);
    let back = tail(q);
    if (!front.is_none()) {
        cons(head(front), cons(tail(front), back))
    } else {
        let nf = reverse(back);
        cons(head(nf), cons(tail(nf), front))
    }
}

/// Sorted ascending integer lists (deduplicated)
/// Two-pointer merge loop computing the deduplicated union of two sorted integer sets.
pub fn xa_air_ra_iset_union_loop(a: XaAirRaIset, b: XaAirRaIset, acc: XaAirRaIset) -> XaAirRaIset {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else {
        let x = head(a);
        let y = head(b);
        if (x < y) {
            xa_air_ra_iset_union_loop(tail(a), b, cons(x, acc))
        } else if (x > y) {
            xa_air_ra_iset_union_loop(a, tail(b), cons(y, acc))
        } else {
            xa_air_ra_iset_union_loop(tail(a), tail(b), cons(x, acc))
        }
    }
}

/// Computes the sorted set union of two deduplicated integer lists for dataflow liveness.
pub fn xa_air_ra_iset_union(a: XaAirRaIset, b: XaAirRaIset) -> XaAirRaIset {
    if a.is_none() {
        b
    } else if b.is_none() {
        a
    } else {
        xa_air_ra_iset_union_loop(a, b, None)
    }
}

/// Two-pointer merge loop subtracting sorted integer set `b` from `a`.
pub fn xa_air_ra_iset_diff_loop(a: XaAirRaIset, b: XaAirRaIset, acc: XaAirRaIset) -> XaAirRaIset {
    if a.is_none() {
        reverse(acc)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else {
        let x = head(a);
        let y = head(b);
        if (x < y) {
            xa_air_ra_iset_diff_loop(tail(a), b, cons(x, acc))
        } else if (x > y) {
            xa_air_ra_iset_diff_loop(a, tail(b), acc)
        } else {
            xa_air_ra_iset_diff_loop(tail(a), tail(b), acc)
        }
    }
}

/// Computes the sorted set difference `a \ b` used for live-out minus block defs/params.
pub fn xa_air_ra_iset_diff(a: XaAirRaIset, b: XaAirRaIset) -> XaAirRaIset {
    if a.is_none() {
        None
    } else if b.is_none() {
        a
    } else {
        xa_air_ra_iset_diff_loop(a, b, None)
    }
}

/// Merge loop of xa-air-ra-iset-union-diff: `x` the remaining set to keep, `a` the remaining set to filter by the
/// sorted set `b`, `out` the reversed result.
pub fn xa_air_ra_iset_ud_loop(x: XaAirRaIset, a: XaAirRaIset, b: XaAirRaIset, out: XaAirRaIset) -> XaAirRaIset {
    if a.is_none() {
        xa_rev_prepend(out, x)
    } else {
        let v = head(a);
        if (pairp(b) && (head(b) < v)) {
            xa_air_ra_iset_ud_loop(x, a, tail(b), out)
        } else if (pairp(b) && (head(b) == v)) {
            xa_air_ra_iset_ud_loop(x, tail(a), tail(b), out)
        } else if (pairp(x) && (head(x) < v)) {
            xa_air_ra_iset_ud_loop(tail(x), a, b, cons(head(x), out))
        } else if (pairp(x) && (head(x) == v)) {
            xa_air_ra_iset_ud_loop(tail(x), tail(a), b, cons(v, out))
        } else {
            xa_air_ra_iset_ud_loop(x, tail(a), b, cons(v, out))
        }
    }
}

/// Computes `x U (a \ b)` on sorted deduplicated integer sets in one merge pass (the liveness transfer function
/// without the intermediate difference list).
pub fn xa_air_ra_iset_union_diff(x: XaAirRaIset, a: XaAirRaIset, b: XaAirRaIset) -> XaAirRaIset {
    if a.is_none() {
        x
    } else if b.is_none() {
        xa_air_ra_iset_union(x, a)
    } else if x.is_none() {
        xa_air_ra_iset_diff(a, b)
    } else {
        xa_air_ra_iset_ud_loop(x, a, b, None)
    }
}

/// Linear equality check on canonical sorted integer sets for liveness fixpoint detection.
pub fn xa_air_ra_iset_eq_p(a: XaAirRaIset, b: XaAirRaIset) -> bool {
    if (a.is_none() && b.is_none()) {
        true
    } else if (a.is_none() || b.is_none()) {
        None
    } else if (head(a) == head(b)) {
        xa_air_ra_iset_eq_p(tail(a), tail(b))
    } else {
        None
    }
}

/// Early-exit membership test on a sorted ascending integer set.
pub fn xa_air_ra_iset_has_p(a: XaAirRaIset, x: i64) -> bool {
    if a.is_none() {
        None
    } else if (head(a) == x) {
        true
    } else if (head(a) > x) {
        None
    } else {
        xa_air_ra_iset_has_p(tail(a), x)
    }
}

/// 60-bit fixnum bitmask helpers (valid for element IDs in 0..59)
/// Computes bitwise `a & ~b` on 60-bit fixnum bitmasks for fast small-CFG liveness.
pub fn xa_air_ra_bm_andnot(a: i64, b: i64) -> i64 {
    (a ^ (a & b))
}

/// Encodes integer IDs into a 60-bit bitmask, returning `-1` if any ID falls outside `0..59`.
pub fn xa_air_ra_bm_from_list_loop(xs: Vec<Val>, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else {
        let x = head(xs);
        if ((!numberp(x)) || (x < 0) || (x >= 60)) {
            -1
        } else {
            xa_air_ra_bm_from_list_loop(tail(xs), (acc | al_wrap((1 << (x & 63)))))
        }
    }
}

/// Extracts set bit indices from a bitmask into an ascending integer list, skipping 8 zero bits at a time.
pub fn xa_air_ra_bm_to_list_loop(m: i64, v: i64, acc: XaAirRaIset) -> XaAirRaIset {
    if (m == 0) {
        reverse(acc)
    } else if ((m & 255) == 0) {
        xa_air_ra_bm_to_list_loop((m >> 8), al_wrap((v + 8)), acc)
    } else if ((m & 15) == 0) {
        xa_air_ra_bm_to_list_loop((m >> 4), al_wrap((v + 4)), acc)
    } else {
        xa_air_ra_bm_to_list_loop((m >> 1), al_wrap((v + 1)), (if (!((m & 1) == 0)) { cons(v, acc) } else { acc }))
    }
}

/// Conses the set bit indices of bitmask `m`, biased by the current bit offset `v`, onto `acc` and returns it
/// unreversed (descending order), for callers that already hold a reversed accumulator.
pub fn xa_air_ra_bm_to_list_rev(m: i64, v: i64, acc: XaAirRaIset) -> XaAirRaIset {
    if (m == 0) {
        acc
    } else if ((m & 255) == 0) {
        xa_air_ra_bm_to_list_rev((m >> 8), al_wrap((v + 8)), acc)
    } else if ((m & 15) == 0) {
        xa_air_ra_bm_to_list_rev((m >> 4), al_wrap((v + 4)), acc)
    } else {
        xa_air_ra_bm_to_list_rev((m >> 1), al_wrap((v + 1)), (if (!((m & 1) == 0)) { cons(v, acc) } else { acc }))
    }
}

/// Converts a 60-bit liveness bitmask back into the canonical sorted integer-set list.
pub fn xa_air_ra_bm_to_list(m: Val) -> XaAirRaIset {
    if (m.is_none() || (m == 0)) {
        None
    } else {
        xa_air_ra_bm_to_list_loop(m, 0, None)
    }
}

/// Tail-recursive bottom-up merge sort
/// Strict-less-than comparator for ascending integer sorting.
pub fn xa_air_ra_cmp_int_lt(a: i64, b: i64) -> bool {
    (a < b)
}

/// Strict-less-than comparator ordering live intervals by start position, breaking ties by vreg ID.
pub fn xa_air_ra_cmp_iv_start_lt(a: Vec<Val>, b: Vec<Val>) -> bool {
    let sa = a[2];
    let sb = b[2];
    if (sa == sb) {
        (a[0] < b[0])
    } else {
        (sa < sb)
    }
}

/// Strict-less-than comparator ordering pairs by their integer `car`.
pub fn xa_air_ra_cmp_pair_car_lt(a: (Val, Val), b: (Val, Val)) -> bool {
    (head(a) < head(b))
}

/// Strict-less-than comparator ordering strings via fast length-first reverse-byte order.
pub fn xa_air_ra_cmp_str_lt(a: String, b: String) -> bool {
    (xa_str_cmp(a, b) < 0)
}

/// Dispatches strict-less-than comparison for merge sort across ints, interval starts, pairs, and strings.
pub fn xa_air_ra_cmp_lt(cmp_kind: Val, a: Val, b: Val) -> bool {
    if al_eq(cmp_kind, sym("int")) {
        xa_air_ra_cmp_int_lt(a, b)
    } else if al_eq(cmp_kind, sym("iv-start")) {
        xa_air_ra_cmp_iv_start_lt(a, b)
    } else if al_eq(cmp_kind, sym("pair-car-int")) {
        xa_air_ra_cmp_pair_car_lt(a, b)
    } else if al_eq(cmp_kind, sym("str")) {
        xa_air_ra_cmp_str_lt(a, b)
    } else {
        None
    }
}

/// Tail-recursive stable merge of two sorted runs under a checked comparator function.
pub fn xa_air_ra_msort_merge_by<A>(xs: Vec<A>, ys: Vec<A>, lt: XaAirRaCmp<A>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        xa_rev_prepend(acc, ys)
    } else if ys.is_none() {
        xa_rev_prepend(acc, xs)
    } else if al_truthy(lt(head(ys), head(xs))) {
        xa_air_ra_msort_merge_by(xs, tail(ys), lt, cons(head(ys), acc))
    } else {
        xa_air_ra_msort_merge_by(tail(xs), ys, lt, cons(head(xs), acc))
    }
}

/// Tail-recursive stable merge of two sorted runs under the selected comparator kind.
pub fn xa_air_ra_msort_merge(a: Vec<Val>, b: Vec<Val>, cmp_kind: Val, acc: Vec<Val>) -> Vec<Val> {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if al_truthy(xa_air_ra_cmp_lt(cmp_kind, head(b), head(a))) {
        xa_air_ra_msort_merge(a, tail(b), cmp_kind, cons(head(b), acc))
    } else {
        xa_air_ra_msort_merge(tail(a), b, cmp_kind, cons(head(a), acc))
    }
}

/// Wraps each input element into a singleton run to seed bottom-up merge sort.
pub fn xa_air_ra_msort_wrap<A>(xs: Vec<A>, acc: Vec<Vec<A>>) -> Vec<Vec<A>> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_ra_msort_wrap(tail(xs), cons(vec![head(xs)], acc))
    }
}

/// Merges adjacent pairs of sorted runs for one bottom-up merge-sort level using a checked comparator.
pub fn xa_air_ra_msort_pass_by<A>(runs: Vec<Vec<A>>, lt: XaAirRaCmp<A>, acc: Vec<Vec<A>>) -> Vec<Vec<A>> {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_air_ra_msort_pass_by(tail(tail(runs)), lt, cons(xa_air_ra_msort_merge_by(head(runs), head(tail(runs)), lt, None), acc))
    }
}

/// Repeatedly merges runs until a single fully sorted list remains under a checked comparator.
pub fn xa_air_ra_msort_outer_by<A>(runs: Vec<Vec<A>>, lt: XaAirRaCmp<A>) -> Vec<A> {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_air_ra_msort_outer_by(xa_air_ra_msort_pass_by(runs, lt, None), lt)
    }
}

/// Collects an ascending run (no element less than its predecessor) from `xs` after `prev`, reversed in `acc`;
/// returns `(reversed-run . rest)`.
pub fn xa_air_ra_nat_asc<A>(xs: Vec<A>, lt: XaAirRaCmp<A>, prev: Val, acc: Vec<A>) -> (Val, Val) {
    if (xs.is_none() || al_truthy(lt(head(xs), prev))) {
        cons(acc, xs)
    } else {
        xa_air_ra_nat_asc(tail(xs), lt, head(xs), cons(head(xs), acc))
    }
}

/// Collects a strictly descending run from `xs` after `prev` (accumulating it in ascending order); returns
/// `(ascending-run . rest)`.
pub fn xa_air_ra_nat_desc<A>(xs: Vec<A>, lt: XaAirRaCmp<A>, prev: Val, acc: Vec<A>) -> (Val, Val) {
    if (pairp(xs) && al_truthy(lt(head(xs), prev))) {
        xa_air_ra_nat_desc(tail(xs), lt, head(xs), cons(head(xs), acc))
    } else {
        cons(acc, xs)
    }
}

/// Splits `xs` into its maximal natural runs, each ascending (strictly descending runs are reversed, so equal elements
/// keep their order), returned in order: nearly sorted input (intervals by start, mostly ascending vreg lists) yields a
/// few long runs instead of one singleton run per element.
pub fn xa_air_ra_nat_runs<A>(xs: Vec<A>, lt: XaAirRaCmp<A>, acc: Vec<Vec<A>>) -> Vec<Vec<A>> {
    if xs.is_none() {
        reverse(acc)
    } else if (pairp(tail(xs)) && al_truthy(lt(head(tail(xs)), head(xs)))) {
        let r = xa_air_ra_nat_desc(tail(xs), lt, head(xs), vec![head(xs)]);
        xa_air_ra_nat_runs(tail(r), lt, cons(head(r), acc))
    } else {
        let r = xa_air_ra_nat_asc(tail(xs), lt, head(xs), vec![head(xs)]);
        xa_air_ra_nat_runs(tail(r), lt, cons(reverse(head(r)), acc))
    }
}

/// Collects an ascending run of pairs by integer `car` from `xs` after car `prev`, reversed in `acc`;
/// returns `(reversed-run . rest)`.
pub fn xa_air_ra_csort_asc(xs: Val, prev: Val, acc: Val) -> Val {
    if (xs.is_none() || (head(head(xs)) < prev)) {
        cons(acc, xs)
    } else {
        xa_air_ra_csort_asc(tail(xs), head(head(xs)), cons(head(xs), acc))
    }
}

/// Collects a strictly descending run of pairs by integer `car` (accumulated ascending); returns `(run . rest)`.
pub fn xa_air_ra_csort_desc(xs: Val, prev: Val, acc: Val) -> Val {
    if (pairp(xs) && (head(head(xs)) < prev)) {
        xa_air_ra_csort_desc(tail(xs), head(head(xs)), cons(head(xs), acc))
    } else {
        cons(acc, xs)
    }
}

/// Natural runs of a pair list by integer `car`, each ascending, in order.
pub fn xa_air_ra_csort_runs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (pairp(tail(xs)) && (head(head(tail(xs))) < head(head(xs)))) {
        let r = xa_air_ra_csort_desc(tail(xs), head(head(xs)), vec![head(xs)]);
        xa_air_ra_csort_runs(tail(r), cons(head(r), acc))
    } else {
        let r = xa_air_ra_csort_asc(tail(xs), head(head(xs)), vec![head(xs)]);
        xa_air_ra_csort_runs(tail(r), cons(reverse(head(r)), acc))
    }
}

/// Stable merge of two pair lists ascending by integer `car` (ties keep `a` first).
pub fn xa_air_ra_csort_merge(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if (head(head(b)) < head(head(a))) {
        xa_air_ra_csort_merge(a, tail(b), cons(head(b), acc))
    } else {
        xa_air_ra_csort_merge(tail(a), b, cons(head(a), acc))
    }
}

/// One pairwise merge pass over the runs.
pub fn xa_air_ra_csort_pass(runs: Val, acc: Val) -> Val {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_air_ra_csort_pass(tail(tail(runs)), cons(xa_air_ra_csort_merge(head(runs), head(tail(runs)), None), acc))
    }
}

/// Merges the runs until one remains.
pub fn xa_air_ra_csort_outer(runs: Val) -> Val {
    if tail(runs).is_none() {
        head(runs)
    } else {
        xa_air_ra_csort_outer(xa_air_ra_csort_pass(runs, None))
    }
}

/// Stable natural merge sort of pairs by integer `car`, specialized (no comparator call) for the interval walk's
/// vid-keyed hint events.
pub fn xa_air_ra_sort_car(xs: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xa_air_ra_csort_outer(xa_air_ra_csort_runs(xs, None))
    }
}

/// Drops the leading events of `vid`.
pub fn xa_air_ra_ev_drop_eq(evs: Val, vid: Val) -> Val {
    if (pairp(evs) && (head(head(evs)) == vid)) {
        xa_air_ra_ev_drop_eq(tail(evs), vid)
    } else {
        evs
    }
}

/// Value of the first leading event of `vid`, or nil.
pub fn xa_air_ra_ev_first(evs: Val, vid: Val) -> Val {
    if (pairp(evs) && (head(head(evs)) == vid)) {
        tail(head(evs))
    } else {
        None
    }
}

/// Folds the leading tied-hint events of `vid` in program order: `(vid . src)` (a tied def) sets the hint, `(vid src)`
/// (a pure copy) sets it only while unset.
pub fn xa_air_ra_ev_tied(evs: Val, vid: Val, acc: Val) -> Val {
    if (pairp(evs) && (head(head(evs)) == vid)) {
        let x = tail(head(evs));
        xa_air_ra_ev_tied(tail(evs), vid, (if pairp(x) { (if acc.is_none() { head(x) } else { acc }) } else { x }))
    } else {
        acc
    }
}

/// Folds the leading partner events of `vid` in program order into a list of distinct partners (newest first).
pub fn xa_air_ra_ev_uniq(evs: Val, vid: Val, acc: Val) -> Val {
    if (pairp(evs) && (head(head(evs)) == vid)) {
        xa_air_ra_ev_uniq(tail(evs), vid, xa_air_ra_add_unique(tail(head(evs)), acc))
    } else {
        acc
    }
}

/// Stable, polymorphic tail-recursive natural merge sort parameterized by a checked comparator (adjacent natural runs
/// merge pairwise until one remains).
pub fn xa_air_ra_sort_by<A>(xs: Vec<A>, lt: XaAirRaCmp<A>) -> Vec<A> {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xa_air_ra_msort_outer_by(xa_air_ra_nat_runs(xs, lt, None), lt)
    }
}

/// Merge intervals by (start, vreg ID), keeping the left run first on exact ties. This is the hot merge
/// path; avoid dispatching a comparator closure for each pair of interval heads.
// local
fn xa_air_ra_ivsort_merge(a: Vec<Val>, b: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else {
        let av = head(a);
        let bv = head(b);
        let ap = av[2];
        let bp = bv[2];
        if ((bp < ap) || ((bp == ap) && (bv[0] < av[0]))) {
            xa_air_ra_ivsort_merge(a, tail(b), cons(bv, acc))
        } else {
            xa_air_ra_ivsort_merge(tail(a), b, cons(av, acc))
        }
    }
}

/// Collects an ascending run of intervals (none ordered before its predecessor by (start, vreg ID), the order of
/// xa-air-ra-cmp-iv-start-lt) from `xs` after `prev`, reversed in `acc`; returns `(reversed-run . rest)`.
// local
fn xa_air_ra_ivsort_asc(xs: Val, prev: Val, sp: i64, acc: Val) -> Val {
    if xs.is_none() {
        cons(acc, xs)
    } else {
        let x = head(xs);
        let sx = x[2];
        if ((sx < sp) || ((sx == sp) && (x[0] < prev[0]))) {
            cons(acc, xs)
        } else {
            xa_air_ra_ivsort_asc(tail(xs), x, sx, cons(x, acc))
        }
    }
}

/// Collects a strictly descending run of intervals by (start, vreg ID) (accumulated ascending); returns `(run . rest)`.
// local
fn xa_air_ra_ivsort_desc(xs: Val, prev: Val, sp: i64, acc: Val) -> Val {
    if xs.is_none() {
        cons(acc, xs)
    } else {
        let x = head(xs);
        let sx = x[2];
        if ((sx < sp) || ((sx == sp) && (x[0] < prev[0]))) {
            xa_air_ra_ivsort_desc(tail(xs), x, sx, cons(x, acc))
        } else {
            cons(acc, xs)
        }
    }
}

/// Natural ascending runs of an interval list by (start, vreg ID), in order: xa-air-ra-nat-runs specialized to the
/// interval order so the hot interval sort makes no comparator call per element.
pub fn xa_air_ra_ivsort_runs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x0 = head(xs);
        let rest = tail(xs);
        let s0 = x0[2];
        if (pairp(rest) &&
            al_truthy({
                let x1 = head(rest);
                let s1 = x1[2];
                ((s1 < s0) || ((s1 == s0) && (x1[0] < x0[0])))
            })) {
            let r = xa_air_ra_ivsort_desc(rest, x0, s0, vec![x0]);
            xa_air_ra_ivsort_runs(tail(r), cons(head(r), acc))
        } else {
            let r = xa_air_ra_ivsort_asc(rest, x0, s0, vec![x0]);
            xa_air_ra_ivsort_runs(tail(r), cons(reverse(head(r)), acc))
        }
    }
}

/// Merges adjacent pairs of sorted runs for one bottom-up merge-sort level.
pub fn xa_air_ra_msort_pass(runs: Vec<Val>, cmp_kind: Val, acc: Vec<Val>) -> Vec<Val> {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        let a = head(runs);
        let tail_2 = tail(runs);
        let b = head(tail_2);
        let ab = if al_eq(cmp_kind, sym("iv-start")) {
            xa_air_ra_ivsort_merge(a, b, None)
        } else {
            xa_air_ra_msort_merge(a, b, cmp_kind, None)
        };
        xa_air_ra_msort_pass(tail(tail_2), cmp_kind, cons(ab, acc))
    }
}

/// Repeatedly merges runs until a single fully sorted list remains.
pub fn xa_air_ra_msort_outer(runs: Vec<Val>, cmp_kind: Val) -> Vec<Val> {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_air_ra_msort_outer(xa_air_ra_msort_pass(runs, cmp_kind, None), cmp_kind)
    }
}

/// Stable, tail-recursive bottom-up merge sort used to order intervals and integer sets.
pub fn xa_air_ra_sort(xs: Vec<Val>, cmp_kind: Val) -> Vec<Val> {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else if al_eq(cmp_kind, sym("int")) {
        xa_air_ra_sort_by(xs, xa_air_ra_cmp_int_lt)
    } else if al_eq(cmp_kind, sym("iv-start")) {
        xa_air_ra_msort_outer(xa_air_ra_ivsort_runs(xs, None), cmp_kind)
    } else if al_eq(cmp_kind, sym("pair-car-int")) {
        xa_air_ra_sort_by(xs, xa_air_ra_cmp_pair_car_lt)
    } else if al_eq(cmp_kind, sym("str")) {
        xa_air_ra_sort_by(xs, xa_air_ra_cmp_str_lt)
    } else {
        xa_air_ra_msort_outer(xa_air_ra_msort_wrap(xs, None), cmp_kind)
    }
}

/// Collapses adjacent duplicate integers in an already-sorted list.
pub fn xa_air_ra_dedup_sorted_int_loop(xs: XaAirRaIset, prev: i64, has_prev: bool, acc: XaAirRaIset) -> XaAirRaIset {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        if (al_truthy(has_prev) && (x == prev)) {
            xa_air_ra_dedup_sorted_int_loop(tail(xs), prev, has_prev, acc)
        } else {
            xa_air_ra_dedup_sorted_int_loop(tail(xs), x, true, cons(x, acc))
        }
    }
}

/// Collects an ascending (non-decreasing) integer run from `xs` after `prev`, reversed in `acc`; returns
/// `(reversed-run . rest)`.
pub fn xa_air_ra_isort_asc(xs: Val, prev: Val, acc: Val) -> Val {
    if (xs.is_none() || (head(xs) < prev)) {
        cons(acc, xs)
    } else {
        xa_air_ra_isort_asc(tail(xs), head(xs), cons(head(xs), acc))
    }
}

/// Collects a strictly descending integer run (accumulated ascending); returns `(run . rest)`.
pub fn xa_air_ra_isort_desc(xs: Val, prev: Val, acc: Val) -> Val {
    if (pairp(xs) && (head(xs) < prev)) {
        xa_air_ra_isort_desc(tail(xs), head(xs), cons(head(xs), acc))
    } else {
        cons(acc, xs)
    }
}

/// Natural ascending runs of an integer list, in order.
pub fn xa_air_ra_isort_runs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (pairp(tail(xs)) && (head(tail(xs)) < head(xs))) {
        let r = xa_air_ra_isort_desc(tail(xs), head(xs), vec![head(xs)]);
        xa_air_ra_isort_runs(tail(r), cons(head(r), acc))
    } else {
        let r = xa_air_ra_isort_asc(tail(xs), head(xs), vec![head(xs)]);
        xa_air_ra_isort_runs(tail(r), cons(reverse(head(r)), acc))
    }
}

/// Merge of two ascending integer lists.
pub fn xa_air_ra_isort_merge(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if (head(b) < head(a)) {
        xa_air_ra_isort_merge(a, tail(b), cons(head(b), acc))
    } else {
        xa_air_ra_isort_merge(tail(a), b, cons(head(a), acc))
    }
}

/// One pairwise merge pass over integer runs.
pub fn xa_air_ra_isort_pass(runs: Val, acc: Val) -> Val {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_air_ra_isort_pass(tail(tail(runs)), cons(xa_air_ra_isort_merge(head(runs), head(tail(runs)), None), acc))
    }
}

/// Merges integer runs until one remains.
pub fn xa_air_ra_isort_outer(runs: Val) -> Val {
    if tail(runs).is_none() {
        head(runs)
    } else {
        xa_air_ra_isort_outer(xa_air_ra_isort_pass(runs, None))
    }
}

/// Ascending natural merge sort of an integer list, specialized (no comparator call) for vreg sets.
pub fn xa_air_ra_isort(xs: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xa_air_ra_isort_outer(xa_air_ra_isort_runs(xs, None))
    }
}

/// Canonicalizes an arbitrary integer list into a sorted, deduplicated integer set.
pub fn xa_air_ra_iset_from_list(xs: XaAirRaIset) -> XaAirRaIset {
    if xs.is_none() {
        None
    } else {
        xa_air_ra_dedup_sorted_int_loop(xa_air_ra_isort(xs), 0, None, None)
    }
}

/// Iterative tail-recursive skew min-heap: node = (vec key val left right)
/// Min-heap ordering comparator breaking key ties deterministically on numeric values.
pub fn xa_air_ra_heap_lt(k1: i64, v1: Val, k2: i64, v2: Val) -> bool {
    if (k1 == k2) {
        if (numberp(v1) && numberp(v2)) {
            (v1 < v2)
        } else {
            None
        }
    } else {
        (k1 < k2)
    }
}

/// Rebuilds skew-heap nodes along the merge spine while swapping children to preserve amortized balance.
pub fn xa_air_ra_heap_up(acc: Val, stk: Vec<Val>) -> Val {
    if stk.is_none() {
        acc
    } else {
        let fr = head(stk);
        xa_air_ra_heap_up(vec![fr[0], fr[1], acc, fr[2]], tail(stk))
    }
}

/// Iteratively descends the right spines of two skew heaps onto an explicit continuation stack.
pub fn xa_air_ra_heap_down(h1: Val, h2: Val, stk: Vec<Val>) -> Val {
    if h1.is_none() {
        xa_air_ra_heap_up(h2, stk)
    } else if h2.is_none() {
        xa_air_ra_heap_up(h1, stk)
    } else if al_truthy(xa_air_ra_heap_lt(h1[0], h1[1], h2[0], h2[1])) {
        xa_air_ra_heap_down(h1[3], h2, cons(vec![h1[0], h1[1], h1[2]], stk))
    } else {
        xa_air_ra_heap_down(h1, h2[3], cons(vec![h2[0], h2[1], h2[2]], stk))
    }
}

/// Merges two skew min-heaps in amortized O(log n) for spill-slot expiration and recycling.
pub fn xa_air_ra_heap_merge(h1: Val, h2: Val) -> Val {
    if h1.is_none() {
        h2
    } else if h2.is_none() {
        h1
    } else {
        xa_air_ra_heap_down(h1, h2, None)
    }
}

/// Inserts a `(key, val)` entry into the skew min-heap by merging a singleton node.
pub fn xa_air_ra_heap_push(h: Val, k: i64, v: Val) -> Vec<Val> {
    xa_air_ra_heap_merge(h, vec![k, v, None, None])
}

/// Reads the minimum key at the root of a non-empty skew min-heap.
pub fn xa_air_ra_heap_min_key(h: Vec<Val>) -> i64 {
    h[0]
}

/// Reads the payload value associated with the root of a non-empty skew min-heap.
pub fn xa_air_ra_heap_min_val(h: Vec<Val>) -> Val {
    h[1]
}

/// Removes the minimum root node by merging its left and right sub-heaps.
pub fn xa_air_ra_heap_pop(h: Vec<Val>) -> Val {
    xa_air_ra_heap_merge(h[2], h[3])
}

/// Binary search on sorted int vector: returns t iff any x in v satisfies lo < x < hi
pub fn xa_air_ra_vec_any_between_loop(v: XaAirRaIntVec, lo: i64, hi: i64, l: i64, r: i64) -> bool {
    if (l > r) {
        None
    } else {
        let mid = (al_wrap((l + r)) >> 1);
        let x = al_vec_ref(v, mid);
        if (x <= lo) {
            xa_air_ra_vec_any_between_loop(v, lo, hi, al_wrap((mid + 1)), r)
        } else if (x >= hi) {
            xa_air_ra_vec_any_between_loop(v, lo, hi, l, al_wrap((mid - 1)))
        } else {
            true
        }
    }
}

/// Entry point checking via binary search whether any sorted position lies strictly inside `(lo, hi)`.
/// Used to detect safepoint, call, and register-clobber crossings over a live interval.
pub fn xa_air_ra_vec_any_between_p(v: Val, lo: i64, hi: i64) -> bool {
    if (v.is_none() || (v.len() == 0) || (al_wrap((lo + 1)) >= hi)) {
        None
    } else {
        xa_air_ra_vec_any_between_loop(v, lo, hi, 0, al_wrap((v.len() - 1)))
    }
}

/// Binary search over sorted int vector index range [l, r): index of the first element strictly greater than `x`
/// (`r` when none is).
pub fn xa_air_ra_vec_first_gt(v: XaAirRaIntVec, x: i64, l: i64, r: i64) -> i64 {
    if (l >= r) {
        l
    } else {
        let mid = (al_wrap((l + r)) >> 1);
        if (al_vec_ref(v, mid) <= x) {
            xa_air_ra_vec_first_gt(v, x, al_wrap((mid + 1)), r)
        } else {
            xa_air_ra_vec_first_gt(v, x, l, mid)
        }
    }
}

/// Membership test on a sorted int vector (nil or empty vectors contain nothing).
pub fn xa_air_ra_vec_has_p(v: Val, x: i64) -> bool {
    if (v.is_none() || (v.len() == 0)) {
        None
    } else {
        let k = xa_air_ra_vec_first_gt(v, al_wrap((x - 1)), 0, v.len());
        ((k < v.len()) && (al_vec_ref(v, k) == x))
    }
}

/// Constructs a target register descriptor with pre-indexed class maps and combined unprotected pools, plus the
/// register numbering the linear scan works in (slots 23..27: index -> name vector, name -> index map, caller-saved
/// mask, and the nine candidate pools as index lists with their masks, see xa-air-ra-lx-cand-code).
pub fn xa_air_ra_mk_target(name: String, root: XaAirRaRegList, rawsave: XaAirRaRegList, scratch: XaAirRaRegList, fp: XaAirRaRegList, fpsave: XaAirRaRegList, pinned: XaAirRaRegList, reserved: XaAirRaRegList, stack_align: i64, args: XaAirRaRegList, rets: XaAirRaRegList) -> Vec<Val> {
    let names = xa_append_fast(root, xa_append_fast(rawsave, xa_append_fast(scratch, xa_append_fast(fp, fpsave))));
    let _lim = if (xa_list_len(names) > 60) {
        panic!("{}", concat("air-ra: more than 60 allocatable registers on ", name))
    } else {
        None
    };
    let idx_m = xa_air_ra_map_from_list(names);
    let pools = vec![
        root,
        xa_append_fast(scratch, root),
        rawsave,
        xa_append_fast(rawsave, root),
        xa_append_fast(scratch, rawsave),
        xa_append_fast(xa_append_fast(scratch, rawsave), root),
        fpsave,
        xa_append_fast(fp, fpsave),
        fp
    ];
    let ipools = xa_air_ra_tgt_idx_pools(pools, idx_m, None);
    vec![
        sym("ra-target"),
        name,
        root,
        rawsave,
        scratch,
        fp,
        fpsave,
        pinned,
        reserved,
        stack_align,
        args,
        rets,
        xa_air_ra_map_from_list(root),
        xa_air_ra_map_from_list(rawsave),
        xa_air_ra_map_from_list(scratch),
        xa_air_ra_map_from_list(fp),
        xa_air_ra_map_from_list(fpsave),
        xa_air_ra_map_from_list(pinned),
        xa_air_ra_map_from_list(reserved),
        xa_append_fast(scratch, root),
        xa_append_fast(scratch, rawsave),
        xa_append_fast(fp, fpsave),
        xa_append_fast(scratch, fp),
        xa_air_list_to_vec(names),
        idx_m,
        xa_air_ra_tgt_idx_mask(xa_append_fast(scratch, fp), idx_m, 0),
        xa_air_list_to_vec(ipools),
        xa_air_list_to_vec(xa_air_ra_tgt_pool_masks(ipools, None))
    ]
}

/// Register indices of every name list in `pools`, in order (names outside the numbering are dropped).
pub fn xa_air_ra_tgt_idx_pools(pools: Val, idx_m: Val, acc: Val) -> Val {
    if pools.is_none() {
        reverse(acc)
    } else {
        xa_air_ra_tgt_idx_pools(tail(pools), idx_m, cons(xa_air_ra_tgt_idx_list(head(pools), idx_m, None), acc))
    }
}

/// Register indices of a name list, in order.
pub fn xa_air_ra_tgt_idx_list(regs: Val, idx_m: Val, acc: Val) -> Val {
    if regs.is_none() {
        reverse(acc)
    } else {
        let i = idx_m.get(head(regs));
        xa_air_ra_tgt_idx_list(tail(regs), idx_m, (if i.is_none() { acc } else { cons(i, acc) }))
    }
}

/// Fixnum register mask of a name list.
pub fn xa_air_ra_tgt_idx_mask(regs: Val, idx_m: Val, acc: Val) -> Val {
    if regs.is_none() {
        acc
    } else {
        let i = idx_m.get(head(regs));
        xa_air_ra_tgt_idx_mask(tail(regs), idx_m, (if i.is_none() { acc } else { (acc | al_wrap((1 << (i & 63)))) }))
    }
}

/// Fixnum masks of index lists.
pub fn xa_air_ra_tgt_pool_masks(ipools: Val, acc: Val) -> Val {
    if ipools.is_none() {
        reverse(acc)
    } else {
        xa_air_ra_tgt_pool_masks(tail(ipools), cons(xa_air_ra_idx_list_mask(head(ipools), 0), acc))
    }
}

/// Fixnum mask of a register index list.
pub fn xa_air_ra_idx_list_mask(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_air_ra_idx_list_mask(tail(xs), (acc | al_wrap((1 << (head(xs) & 63)))))
    }
}

/// Accessor for the target architecture name (e.g. `"x86-64"` or `"aarch64"`).
pub fn xa_air_ra_tgt_name(tgt: Vec<Val>) -> String {
    tgt[1]
}

/// Accessor for callee-saved GPRs scanned as GC roots across safepoints.
pub fn xa_air_ra_tgt_root(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[2]
}

/// Accessor for callee-saved GPRs reserved for raw non-GC integers across calls/safepoints.
pub fn xa_air_ra_tgt_rawsave(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[3]
}

/// Accessor for caller-saved GPRs clobbered across calls and safepoints.
pub fn xa_air_ra_tgt_scratch(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[4]
}

/// Accessor for caller-saved FP/SIMD registers clobbered across calls and safepoints.
pub fn xa_air_ra_tgt_fp(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[5]
}

/// Accessor for callee-saved FP registers preserved across calls and safepoints.
pub fn xa_air_ra_tgt_fpsave(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[6]
}

/// Accessor for ABI/runtime-pinned registers (e.g. heap/frame/stack pointers) never allocatable.
pub fn xa_air_ra_tgt_pinned(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[7]
}

/// Accessor for dedicated scratch registers reserved for parallel-copy cycle breaking and fixups.
pub fn xa_air_ra_tgt_reserved(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[8]
}

/// Accessor for the target's minimum stack frame alignment in bytes (8 on x86-64, 16 on AArch64).
pub fn xa_air_ra_tgt_stack_align(tgt: Vec<Val>) -> i64 {
    tgt[9]
}

/// Accessor for the ordered integer ABI argument registers used when lowering call uses.
pub fn xa_air_ra_tgt_args(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[10]
}

/// Accessor for the ordered integer ABI return registers used when lowering call/ret defs.
pub fn xa_air_ra_tgt_rets(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[11]
}

/// Accessor for the pre-concatenated `scratch + root` register pool for non-crossing GC values.
pub fn xa_air_ra_tgt_val_unprot(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[19]
}

/// Accessor for the pre-concatenated `scratch + rawsave` register pool for non-crossing raw ints.
pub fn xa_air_ra_tgt_raw_unprot(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[20]
}

/// Accessor for the pre-concatenated `fp + fpsave` register pool for non-crossing FP values.
pub fn xa_air_ra_tgt_fp_unprot(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[21]
}

/// Accessor for the pre-concatenated `scratch + fp` caller-saved register clobber list.
pub fn xa_air_ra_tgt_all_caller(tgt: Vec<Val>) -> XaAirRaRegList {
    tgt[22]
}

/// Accessor for the allocatable register names by linear-scan register index (root, rawsave, scratch, fp, fpsave).
pub fn xa_air_ra_tgt_reg_names(tgt: Vec<Val>) -> Vec<Val> {
    tgt[23]
}

/// Accessor for the register name -> linear-scan index map.
pub fn xa_air_ra_tgt_reg_idx_map(tgt: Vec<Val>) -> Val {
    tgt[24]
}

/// Accessor for the fixnum mask of the caller-saved registers (scratch and fp) a call or default safepoint clobbers.
pub fn xa_air_ra_tgt_caller_mask(tgt: Vec<Val>) -> i64 {
    tgt[25]
}

/// Accessor for the nine candidate pools as register index lists (see xa-air-ra-lx-cand-code for the numbering).
pub fn xa_air_ra_tgt_idx_pools_vec(tgt: Vec<Val>) -> Vec<Val> {
    tgt[26]
}

/// Accessor for the fixnum masks of the nine candidate pools.
pub fn xa_air_ra_tgt_pool_mask_vec(tgt: Vec<Val>) -> Vec<Val> {
    tgt[27]
}

/// O(1) predicate testing whether a physical register belongs to the target's GC root class.
pub fn xa_air_ra_tgt_is_root_p(tgt: Vec<Val>, r: Val) -> bool {
    tgt[12].contains_key(r)
}

/// O(1) predicate testing whether a physical register belongs to the callee-saved raw GPR class.
pub fn xa_air_ra_tgt_is_rawsave_p(tgt: Vec<Val>, r: Val) -> bool {
    tgt[13].contains_key(r)
}

/// O(1) predicate testing whether a physical register belongs to the caller-saved GPR class.
pub fn xa_air_ra_tgt_is_scratch_p(tgt: Vec<Val>, r: Val) -> bool {
    tgt[14].contains_key(r)
}

/// O(1) predicate testing whether a physical register belongs to the caller-saved FP/SIMD class.
pub fn xa_air_ra_tgt_is_fp_p(tgt: Vec<Val>, r: Val) -> bool {
    tgt[15].contains_key(r)
}

/// O(1) predicate testing whether a physical register belongs to the callee-saved FP class.
pub fn xa_air_ra_tgt_is_fpsave_p(tgt: Vec<Val>, r: Val) -> bool {
    tgt[16].contains_key(r)
}

/// O(1) predicate testing whether a physical register is runtime-pinned and forbidden to RA.
pub fn xa_air_ra_tgt_is_pinned_p(tgt: Vec<Val>, r: Val) -> bool {
    tgt[17].contains_key(r)
}

/// O(1) predicate testing whether a physical register is reserved for lowering temporaries.
pub fn xa_air_ra_tgt_is_reserved_p(tgt: Vec<Val>, r: Val) -> bool {
    tgt[18].contains_key(r)
}

/// Classifies a physical register name into its target register class symbol for legality checks.
pub fn xa_air_ra_tgt_reg_class(tgt: Vec<Val>, r: Val) -> Symbol {
    if al_truthy(xa_air_ra_tgt_is_root_p(tgt, r)) {
        sym("root")
    } else if al_truthy(xa_air_ra_tgt_is_rawsave_p(tgt, r)) {
        sym("rawsave")
    } else if al_truthy(xa_air_ra_tgt_is_scratch_p(tgt, r)) {
        sym("scratch")
    } else if al_truthy(xa_air_ra_tgt_is_fp_p(tgt, r)) {
        sym("fp")
    } else if al_truthy(xa_air_ra_tgt_is_fpsave_p(tgt, r)) {
        sym("fpsave")
    } else if al_truthy(xa_air_ra_tgt_is_pinned_p(tgt, r)) {
        sym("pinned")
    } else if al_truthy(xa_air_ra_tgt_is_reserved_p(tgt, r)) {
        sym("reserved")
    } else {
        sym("unknown")
    }
}

/// Defines the x86-64 target register descriptor (root `rbx/r14/r15`, pinned `r12/r13/rbp/rsp`, reserved `r11`).
pub fn xa_air_ra_target_x64() -> Val {
    xa_air_ra_mk_target("x86-64", vec!["rbx", "r14", "r15"], None, vec!["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], vec![
        "xmm0",
        "xmm1",
        "xmm2",
        "xmm3",
        "xmm4",
        "xmm5",
        "xmm6",
        "xmm7",
        "xmm8",
        "xmm9",
        "xmm10",
        "xmm11",
        "xmm12",
        "xmm13",
        "xmm14",
        "xmm15"
    ], None, vec!["r12", "r13", "rbp", "rsp"], vec!["r11"], 8, vec!["rdi", "rsi", "rdx", "rcx", "r8", "r9"], vec!["rax", "rdx", "rcx", "r8"])
}

/// Defines the x86-64 r15-pinned-TC descriptor (x86-64 Android: root `rbx/r14`, pinned `r12/r13/r15/rbp/rsp`).
pub fn xa_air_ra_target_x64_r15() -> Val {
    xa_air_ra_mk_target("x86-64", vec!["rbx", "r14"], None, vec!["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], vec![
        "xmm0",
        "xmm1",
        "xmm2",
        "xmm3",
        "xmm4",
        "xmm5",
        "xmm6",
        "xmm7",
        "xmm8",
        "xmm9",
        "xmm10",
        "xmm11",
        "xmm12",
        "xmm13",
        "xmm14",
        "xmm15"
    ], None, vec!["r12", "r13", "r15", "rbp", "rsp"], vec!["r11"], 8, vec!["rdi", "rsi", "rdx", "rcx", "r8", "r9"], vec!["rax", "rdx", "rcx", "r8"])
}

/// Defines the Windows x64 descriptor (root `rbx/r14`, pinned `r12/r13/r15/rbp/rsp`, volatile FP `xmm0..xmm5` only).
pub fn xa_air_ra_target_win64() -> Val {
    xa_air_ra_mk_target("x86-64", vec!["rbx", "r14"], None, vec!["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], vec!["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5"], None, vec!["r12", "r13", "r15", "rbp", "rsp"], vec!["r11"], 8, vec!["rdi", "rsi", "rdx", "rcx", "r8", "r9"], vec!["rax", "rdx", "rcx", "r8"])
}

/// Select the appropriate x86-64 RA target descriptor for a canonical target descriptor (or nil for default Linux).
pub fn xa_air_ra_target_for_x64_td(td: Val) -> Val {
    if ((!td.is_none()) && al_truthy(xa_tgt_win64_abi_p(td))) {
        xa_air_ra_target_win64()
    } else if ((!td.is_none()) && al_truthy(xa_tgt_tc_r15_p(td))) {
        xa_air_ra_target_x64_r15()
    } else {
        xa_air_ra_target_x64()
    }
}

/// Defines the AArch64 target register descriptor (root `x19..x22`, rawsave `x23..x25`, fpsave `d8..d15`, reserved `x16/x17`).
pub fn xa_air_ra_target_a64() -> Val {
    xa_air_ra_mk_target("aarch64", vec!["x19", "x20", "x21", "x22"], vec!["x23", "x24", "x25"], vec![
        "x0",
        "x1",
        "x2",
        "x3",
        "x4",
        "x5",
        "x6",
        "x7",
        "x8",
        "x9",
        "x10",
        "x11",
        "x12",
        "x13",
        "x14",
        "x15"
    ], vec![
        "d0",
        "d1",
        "d2",
        "d3",
        "d4",
        "d5",
        "d6",
        "d7",
        "d16",
        "d17",
        "d18",
        "d19",
        "d20",
        "d21",
        "d22",
        "d23",
        "d24",
        "d25",
        "d26",
        "d27",
        "d28",
        "d29"
    ], vec!["d8", "d9", "d10", "d11", "d12", "d13", "d14", "d15"], vec!["x26", "x27", "x28", "x29", "x30", "sp", "x18"], vec!["x16", "x17"], 16, vec!["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"], vec!["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"])
}

/// vreg: (vec vid name rep-type)
/// Constructs a virtual register record after normalizing its AIR representation type.
pub fn xa_air_ra_mk_vreg(vid: Val, name: Val, rep_type: Val) -> Val {
    vec![vid, name, xa_air_ra_norm_rep(rep_type)]
}

/// Accessor for the dense integer virtual register ID.
pub fn xa_air_ra_vreg_id(v: Val) -> Val {
    v[0]
}

/// Accessor for the source AIR variable name associated with a vreg.
pub fn xa_air_ra_vreg_name(v: Val) -> Val {
    v[1]
}

/// Accessor for the normalized representation string (`"val"`, `"i64"`, `"f64"`, `"ptr"`, `"b1"`, `"simd"`).
pub fn xa_air_ra_vreg_rep(v: Val) -> Val {
    v[2]
}

/// use / def operands
/// Constructs an instruction use operand pairing a vreg ID with its register constraint.
pub fn xa_air_ra_mk_use(vid: Val, constraint: Val) -> Val {
    vec![sym("use"), vid, constraint]
}

/// Constructs an instruction def operand pairing a vreg ID with its register/tied/early constraint.
pub fn xa_air_ra_mk_def(vid: Val, constraint: Val) -> Val {
    vec![sym("def"), vid, constraint]
}

/// Accessor for the vreg ID inside a MIR use or def operand.
pub fn xa_air_ra_opnd_vid(o: Val) -> Val {
    o[1]
}

/// Accessor for the allocation constraint (`'any`, `'fp`, `'scratch`, `'early`, `(fixed r)`, `(tied i)`) on an operand.
pub fn xa_air_ra_opnd_con(o: Val) -> Val {
    o[2]
}

/// minst: (vec op uses defs clobbers flags)
/// flags bitmask: 1=safepoint, 2=call, 4=flag-def, 8=flag-use,
///                16=arena-enter, 32=arena-exit, 64=catch-enter, 128=catch-exit
pub fn xa_air_ra_mk_minst(op: Val, uses: Val, defs: Val, clobbers: Val, flags: Val) -> Val {
    vec![op, uses, defs, clobbers, flags]
}

/// Accessor for the MIR instruction opcode string.
pub fn xa_air_ra_minst_op(mi: Val) -> Val {
    mi[0]
}

/// Accessor for the MIR instruction's list of use operands.
pub fn xa_air_ra_minst_uses(mi: Val) -> Val {
    mi[1]
}

/// Accessor for the MIR instruction's list of def operands.
pub fn xa_air_ra_minst_defs(mi: Val) -> Val {
    mi[2]
}

/// Accessor for the list of physical registers explicitly clobbered by a MIR instruction.
pub fn xa_air_ra_minst_clobbers(mi: Val) -> Val {
    mi[3]
}

/// Accessor for the MIR instruction's effect/control bitmask (safepoint, call, flags, arena, catch).
pub fn xa_air_ra_minst_flags(mi: Val) -> Val {
    mi[4]
}

/// mblk: (vec bid name cold-p params minsts succs edge-copies handler-p)
/// Constructs a standard (non-handler) MIR basic block with its instructions stored as a vector.
pub fn xa_air_ra_mk_mblk(bid: Val, name: Val, cold_p: Val, params: Val, minsts: Val, succs: Val, edge_copies: Val) -> Val {
    vec![bid, name, cold_p, params, xa_air_ra_to_vec(minsts), succs, edge_copies, None]
}

/// Constructs a MIR basic block with an explicit catch-handler flag for must-spill enforcement.
pub fn xa_air_ra_mk_mblk_h(bid: Val, name: Val, cold_p: Val, handler_p: Val, params: Val, minsts: Val, succs: Val, edge_copies: Val) -> Val {
    vec![
        bid,
        name,
        cold_p,
        params,
        xa_air_ra_to_vec(minsts),
        succs,
        edge_copies,
        (!handler_p.is_none())
    ]
}

/// Constructs a MIR basic block with an explicit catch-handler flag and optional `h.catch.enter` target list
/// `((inst-idx . handler-bid) ...)` so arena-CFG analysis snapshots each handler's entry stack at `h.catch.enter`.
/// Every successor of a block built here is a normal successor; one with abnormal catch edges uses
/// xa-air-ra-mk-mblk-hca.
pub fn xa_air_ra_mk_mblk_hc(bid: Val, name: Val, cold_p: Val, handler_p: Val, params: Val, minsts: Val, succs: Val, edge_copies: Val, catch_enters: Val) -> Val {
    if pairp(catch_enters) {
        vec![
            bid,
            name,
            cold_p,
            params,
            xa_air_ra_to_vec(minsts),
            succs,
            edge_copies,
            (!handler_p.is_none()),
            catch_enters
        ]
    } else {
        vec![
            bid,
            name,
            cold_p,
            params,
            xa_air_ra_to_vec(minsts),
            succs,
            edge_copies,
            (!handler_p.is_none())
        ]
    }
}

/// Constructs a MIR basic block whose normal successors `norm-succs` (ascending, a subset of `succs`) are given
/// explicitly, for hand-built fixtures: `succs` minus `norm-succs` are abnormal catch edges, and slot 9 keeps the
/// normal successors only when some successor is reached solely by such an edge.
pub fn xa_air_ra_mk_mblk_hn(bid: Val, name: Val, cold_p: Val, handler_p: Val, params: Val, minsts: Val, succs: Val, norm_succs: Val, edge_copies: Val, catch_enters: Val) -> Val {
    if (!(al_eq(norm_succs, succs) || al_truthy(xa_air_ra_iset_eq_p(norm_succs, succs)))) {
        xa_air_ra_mk_mblk_hca(bid, name, cold_p, handler_p, params, minsts, succs, edge_copies, catch_enters, norm_succs)
    } else {
        xa_air_ra_mk_mblk_hc(bid, name, cold_p, handler_p, params, minsts, succs, edge_copies, catch_enters)
    }
}

/// Constructs a MIR basic block carrying both `catch-enters` and the exact normal successor list `norm-succs`
/// (excluding abnormal catch-unwind edges) whenever abnormal edges are present on the block.
pub fn xa_air_ra_mk_mblk_hca(bid: Val, name: Val, cold_p: Val, handler_p: Val, params: Val, minsts: Val, succs: Val, edge_copies: Val, catch_enters: Val, norm_succs: Val) -> Val {
    vec![
        bid,
        name,
        cold_p,
        params,
        xa_air_ra_to_vec(minsts),
        succs,
        edge_copies,
        (!handler_p.is_none()),
        catch_enters,
        norm_succs
    ]
}

/// Accessor for the dense integer block ID.
pub fn xa_air_ra_mblk_id(b: Val) -> Val {
    b[0]
}

/// Accessor for the symbolic/string block label name.
pub fn xa_air_ra_mblk_name(b: Val) -> Val {
    b[1]
}

/// Accessor for the cold-block attribute used to push slow paths to the end of RPO layout.
pub fn xa_air_ra_mblk_cold_p(b: Val) -> Val {
    b[2]
}

/// Accessor for the block's SSA parameter vreg IDs.
pub fn xa_air_ra_mblk_params(b: Val) -> Val {
    b[3]
}

/// Accessor for the block's vector of MIR instructions (including its lowered terminator).
pub fn xa_air_ra_mblk_minsts(b: Val) -> Val {
    b[4]
}

/// Accessor for the block's sorted successor block IDs (including abnormal catch edges).
pub fn xa_air_ra_mblk_succs(b: Val) -> Val {
    b[5]
}

/// Accessor for outgoing SSA block-argument parallel copies `((succ-bid ((dst . src) ...)) ...)`.
pub fn xa_air_ra_mblk_edge_copies(b: Val) -> Val {
    b[6]
}

/// Returns true if the block carries the catch-handler flag at index 7.
pub fn xa_air_ra_mblk_handler_p(b: Val) -> Val {
    b[7]
}

/// Returns the ascending `((inst-idx . handler-bid) ...)` list of `h.catch.enter` targets in `b`, or nil.
pub fn xa_air_ra_mblk_catch_enters(b: Val) -> Val {
    if (b.len() > 8) {
        b[8]
    } else {
        None
    }
}

/// Returns true when the block carries an explicit normal-successor list (slot 9) separate from abnormal catch edges.
pub fn xa_air_ra_mblk_has_norm_succs_p(b: Val) -> Val {
    (b.len() > 9)
}

/// Returns the block's normal CFG successor IDs (excluding abnormal catch-unwind edges when slot 9 is populated).
pub fn xa_air_ra_mblk_norm_succs(b: Val) -> Val {
    if (b.len() > 9) {
        b[9]
    } else {
        b[5]
    }
}

/// mfn: (vec 'ra-mfn name vregs blks has-safepoint has-catch attrs)
/// Constructs a MIR function record with vreg and block vectors plus safepoint/catch summary flags.
pub fn xa_air_ra_mk_mfn(name: Val, vregs: Val, blks: Val, has_safepoint: Val, has_catch: Val, attrs: Val) -> Val {
    vec![
        sym("ra-mfn"),
        name,
        xa_air_ra_to_vec(vregs),
        xa_air_ra_to_vec(blks),
        has_safepoint,
        has_catch,
        attrs
    ]
}

/// Accessor for the MIR function name.
pub fn xa_air_ra_mfn_name(f: Val) -> Val {
    f[1]
}

/// Accessor for the MIR function's vreg descriptor vector.
pub fn xa_air_ra_mfn_vregs(f: Val) -> Val {
    f[2]
}

/// Accessor for the MIR function's MIR basic block vector.
pub fn xa_air_ra_mfn_blks(f: Val) -> Val {
    f[3]
}

/// Accessor for whether the function contains any safepoint (forcing a GC-counted frame).
pub fn xa_air_ra_mfn_has_safepoint(f: Val) -> Val {
    f[4]
}

/// Accessor for whether the function uses exception catching (forcing full callee-saved preservation).
pub fn xa_air_ra_mfn_has_catch(f: Val) -> Val {
    f[5]
}

/// Accessor for the function-level AIR attributes propagated onto the MIR function.
pub fn xa_air_ra_mfn_attrs(f: Val) -> Val {
    f[6]
}

/// Canonicalizes AIR value types (including narrow ints, f32/f64, and vector forms) to allocator rep strings.
/// Already-canonical lowercase spellings (the common case) return without allocating a downcased copy.
pub fn xa_air_ra_norm_rep(ty: Val) -> Val {
    if stringp(ty) {
        if (ty == "val") {
            "val"
        } else if (ty == "i64") {
            "i64"
        } else if (ty == "ptr") {
            "ptr"
        } else if (ty == "f64") {
            "f64"
        } else if (ty == "b1") {
            "b1"
        } else {
            xa_air_ra_norm_rep_slow(ty)
        }
    } else if symbolp(ty) {
        xa_air_ra_norm_rep(string_downcase(symbol_to_string(ty)))
    } else if (pairp(ty) && ((head(ty) == sym("vec")) || (head(ty) == sym("v")))) {
        "simd"
    } else {
        "val"
    }
}

/// Case-insensitive fallback of `xa-air-ra-norm-rep` for string types outside the canonical fast path.
pub fn xa_air_ra_norm_rep_slow(ty: Val) -> Val {
    let s = string_downcase(ty);
    if (s == "val") {
        "val"
    } else if ((s == "i64") || (s == "i32") || (s == "i16") || (s == "i8")) {
        "i64"
    } else if ((s == "f64") || (s == "f32")) {
        "f64"
    } else if (s == "ptr") {
        "ptr"
    } else if (s == "b1") {
        "b1"
    } else if (s == "simd") {
        "simd"
    } else {
        "val"
    }
}

/// Maps a normalized rep string into the allocator's four register/spill classes: `val`, `fp`, `simd`, or `raw-int`.
pub fn xa_air_ra_rep_kind(rep: Val) -> Val {
    let nr = xa_air_ra_norm_rep(rep);
    if (nr == "val") {
        sym("val")
    } else if (nr == "f64") {
        sym("fp")
    } else if (nr == "simd") {
        sym("simd")
    } else {
        sym("raw-int")
    }
}

/// Vreg id of AIR variable `nm` in a name table: a name -> id map, or a function value table whose `(vid ty ...)` entries
/// carry the bridge ids (see `xa-air-ra-bridge-vregs-v`); nil when absent.
pub fn xa_air_ra_vmap_get(vmap: Val, nm: Val) -> Val {
    let v = vmap.get(nm);
    if pairp(v) {
        head(v)
    } else {
        v
    }
}

/// Representation of vreg `vid` in a rep table: a vector indexed by vreg id, or a vid -> rep map; nil when absent.
pub fn xa_air_ra_vrep_get(vrep: Val, vid: Val) -> Val {
    if vecp(vrep) {
        if (numberp(vid) && (vid >= 0) && (vid < vrep.len())) {
            al_vec_ref(vrep, vid)
        } else {
            None
        }
    } else {
        vrep.get(vid)
    }
}

/// Bridge vregs for the ordered variables `vars` with no map insert per variable: `(list vmap vrep vregs)` with the same
/// ids as `xa-air-ra-bridge-vregs-loop`, where vrep is the rep vector indexed by vreg id and vmap is `valtbl` itself
/// when its entries already carry every variable's position as their id (a freshly rebuilt table holding exactly the
/// variables), else a name -> id map. Read both through `xa-air-ra-vmap-get` and `xa-air-ra-vrep-get`.
pub fn xa_air_ra_bridge_vregs_v(vars: Val, valtbl: Val) -> Val {
    let r = xa_air_ra_bridge_vregs_scan(vars, valtbl, 0, true, None, None);
    vec![
        if (al_truthy(r[0]) && (!valtbl.is_none()) && (valtbl.len() == r[1])) {
            valtbl
        } else {
            xa_air_ra_bridge_vmap_loop(vars, 0, HashMap::new())
        },
        xa_air_list_to_vec(reverse(r[2])),
        xa_air_list_to_vec(reverse(r[3]))
    ]
}

/// One pass of `xa-air-ra-bridge-vregs-v`: `(vec ok n reps-rev vregs-rev)`, `ok` while each variable's value-table
/// entry holds its own position as the id.
pub fn xa_air_ra_bridge_vregs_scan(vars: Val, valtbl: Val, vid: Val, ok: Val, reps: Val, acc: Val) -> Val {
    if vars.is_none() {
        vec![ok, vid, reps, acc]
    } else {
        let nm = head(vars);
        let ent = (if valtbl.is_none() { None } else { valtbl.get(nm) });
        let ty = nth(1, ent);
        let rep = xa_air_ra_norm_rep((if ty.is_none() { "val" } else { ty }));
        xa_air_ra_bridge_vregs_scan(tail(vars), valtbl, al_wrap((vid + 1)), (if al_truthy(ok) { (pairp(ent) && al_eq(head(ent), vid)) } else { None }), cons(rep, reps), cons(vec![vid, nm, rep], acc))
    }
}

/// Name -> vreg id map of the ordered variables `vars` (a later duplicate name keeps the later id).
pub fn xa_air_ra_bridge_vmap_loop(vars: Val, vid: Val, vmap: Val) -> Val {
    if vars.is_none() {
        vmap
    } else {
        xa_air_ra_bridge_vmap_loop(tail(vars), al_wrap((vid + 1)), map_put(vmap, head(vars), vid))
    }
}

/// AIR -> Mock-MIR Bridge (xa-air-ra-from-air-fn)
/// Assigns dense sequential vreg IDs to ordered AIR variables and builds name-to-vid and vid-to-rep maps.
pub fn xa_air_ra_bridge_vregs_loop(vars: Val, valtbl: Val, vid: Val, vmap: Val, vrep_m: Val, acc: Val) -> Val {
    if vars.is_none() {
        vec![vmap, vrep_m, xa_air_list_to_vec(reverse(acc))]
    } else {
        let nm = head(vars);
        let ty = nth(1, (if valtbl.is_none() { None } else { valtbl.get(nm) }));
        let rep = xa_air_ra_norm_rep((if ty.is_none() { "val" } else { ty }));
        xa_air_ra_bridge_vregs_loop(tail(vars), valtbl, al_wrap((vid + 1)), map_put(vmap, nm, vid), map_put(vrep_m, vid, rep), cons(vec![vid, nm, rep], acc))
    }
}

/// Maps every AIR block label name to its dense integer block ID.
pub fn xa_air_ra_bridge_blk_map_loop(blocks: Val, i: Val, n: Val, bmap: Val) -> Val {
    if (i >= n) {
        bmap
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let bname = xa_air_blk_name(blk);
        xa_air_ra_bridge_blk_map_loop(blocks, al_wrap((i + 1)), n, map_put(bmap, bname, i))
    }
}

/// Resolves an AIR block's formal parameter names to their assigned MIR vreg IDs.
pub fn xa_air_ra_bridge_param_vids(params: Val, vmap: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        let nm = xa_air_v_param_name(head(params));
        let vid = xa_air_ra_vmap_get(vmap, nm);
        xa_air_ra_bridge_param_vids(tail(params), vmap, (if vid.is_none() { acc } else { cons(vid, acc) }))
    }
}

/// Builds a block-indexed vector of formal parameter vreg ID lists for edge-copy construction.
pub fn xa_air_ra_bridge_blk_param_vids_loop(blocks: Val, i: Val, n: Val, vmap: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        xa_air_ra_bridge_blk_param_vids_loop(blocks, al_wrap((i + 1)), n, vmap, cons(xa_air_ra_bridge_param_vids(xa_air_blk_params(blk), vmap, None), acc))
    }
}

/// Classifies high-level AIR heap/runtime ops that may trigger GC and therefore act as safepoints.
pub fn xa_air_ra_bridge_is_h_gc_op_p(opstr: Val) -> Val {
    (
        (opstr == "h.cons") ||
        (
            (opstr == "h.vec.new") ||
            (
                (opstr == "h.vec.set") ||
                (
                    (opstr == "h.vec.set.reuse") ||
                    (
                        (opstr == "h.map.put") ||
                        (
                            (opstr == "h.map.put.reuse") ||
                            (
                                (opstr == "h.rev.reuse") ||
                                (
                                    (opstr == "h.str.cat") ||
                                    (
                                        (opstr == "h.struct.new") ||
                                        (
                                            (opstr == "h.clo.new") ||
                                            (
                                                (opstr == "h.f64.box") ||
                                                (
                                                    (opstr == "h.add") ||
                                                    (
                                                        (opstr == "h.sub") ||
                                                        (
                                                            (opstr == "h.mul") ||
                                                            (
                                                                (opstr == "h.div") ||
                                                                (
                                                                    (opstr == "h.mod") ||
                                                                    (
                                                                        (opstr == "h.equal") ||
                                                                        (
                                                                            (opstr == "l.alloc") ||
                                                                            (
                                                                                (opstr == "l.alloc.fill") ||
                                                                                (
                                                                                    (opstr == "h.car") ||
                                                                                    (
                                                                                        (opstr == "h.cdr") ||
                                                                                        ((opstr == "h.vec.ref") || ((opstr == "h.map.get") || (opstr == "h.catch.exit")))
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Classifies AIR comparison and overflow-arithmetic ops that define hardware condition flags.
pub fn xa_air_ra_bridge_is_flag_def_op_p(opstr: Val) -> Val {
    (
        (opstr == "l.add.ovf") ||
        (
            (opstr == "l.sub.ovf") ||
            (
                (opstr == "l.mul.ovf") ||
                (
                    (opstr == "l.add.c") ||
                    (
                        (opstr == "l.sub.c") ||
                        (
                            (opstr == "l.eq") ||
                            (
                                (opstr == "l.ne") ||
                                (
                                    (opstr == "l.lt") ||
                                    (
                                        (opstr == "l.le") ||
                                        (
                                            (opstr == "l.gt") ||
                                            (
                                                (opstr == "l.ge") ||
                                                (
                                                    (opstr == "l.ult") ||
                                                    (
                                                        (opstr == "l.ule") ||
                                                        (
                                                            (opstr == "l.ugt") ||
                                                            (
                                                                (opstr == "l.uge") ||
                                                                (
                                                                    (opstr == "l.fcmp") ||
                                                                    (
                                                                        (opstr == "h.is") ||
                                                                        (
                                                                            (opstr == "h.null?") ||
                                                                            (
                                                                                (opstr == "h.lt") ||
                                                                                (
                                                                                    (opstr == "h.le") ||
                                                                                    ((opstr == "h.gt") || ((opstr == "h.ge") || ((opstr == "h.eq") || (opstr == "h.ne"))))
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Classifies AIR binary ops lowered to destructive two-address x86-64 instructions needing a tied def.
pub fn xa_air_ra_bridge_is_x64_2addr_p(opstr: Val) -> Val {
    (
        (opstr == "l.add") ||
        (
            (opstr == "l.sub") ||
            (
                (opstr == "l.and") ||
                (
                    (opstr == "l.or") ||
                    (
                        (opstr == "l.xor") ||
                        (
                            (opstr == "l.shl") ||
                            (
                                (opstr == "l.shr") ||
                                (
                                    (opstr == "l.sar") ||
                                    (
                                        (opstr == "l.add.ovf") ||
                                        (
                                            (opstr == "l.sub.ovf") ||
                                            (
                                                (opstr == "h.fx.add") ||
                                                (
                                                    (opstr == "h.fx.sub") ||
                                                    (
                                                        (opstr == "h.fx.and") ||
                                                        (
                                                            (opstr == "h.fx.or") ||
                                                            (
                                                                (opstr == "h.fx.xor") ||
                                                                ((opstr == "l.fadd") || ((opstr == "l.fsub") || ((opstr == "l.fmul") || (opstr == "l.fdiv"))))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Resolves an AIR instruction's destination names to their MIR vreg IDs.
pub fn xa_air_ra_bridge_dst_vids(dsts: Val, vmap: Val, acc: Val) -> Val {
    if dsts.is_none() {
        reverse(acc)
    } else {
        let vid = xa_air_ra_vmap_get(vmap, xa_air_v_dst_name(head(dsts)));
        xa_air_ra_bridge_dst_vids(tail(dsts), vmap, (if vid.is_none() { acc } else { cons(vid, acc) }))
    }
}

/// Build uses preserving raw argument positions!
/// For calls: handles closure arg0 (`clo-reg`) + separate GPR vs FP arg register indices.
pub fn xa_air_ra_bridge_build_uses_raw(raw_args: Val, raw_idx: Val, vmap: Val, vrep_m: Val, opstr: Val, target: Val, call_p: Val, clo_call_p: Val, x64_p: Val, gidx: Val, fidx: Val, acc: Val) -> Val {
    if raw_args.is_none() {
        reverse(acc)
    } else {
        let a = head(raw_args);
        if (!(al_eq(xa_air_v_op_tag(a), sym("var")))) {
            xa_air_ra_bridge_build_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, gidx, fidx, acc)
        } else {
            let vid = xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(a));
            if vid.is_none() {
                xa_air_ra_bridge_build_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, gidx, fidx, acc)
            } else {
                let rep0 = xa_air_ra_vrep_get(vrep_m, vid);
                let rep = (if rep0.is_none() { "val" } else { rep0 });
                let rk = xa_air_ra_rep_kind(rep);
                let targs = xa_air_ra_tgt_args(target);
                let tfp = xa_air_ra_tgt_fp(target);
                let clo_reg = (if al_truthy(x64_p) { "r10" } else { "x9" });
                let sdiv_p = ((opstr == "l.sdiv") || ((opstr == "l.udiv") || ((opstr == "l.srem") || (opstr == "l.urem"))));
                let mulh_p = ((opstr == "l.mulh") || (opstr == "l.umulh"));
                let shift_p = ((opstr == "l.shl") || ((opstr == "l.shr") || (opstr == "l.sar")));
                let con = (if (al_truthy(clo_call_p) && (raw_idx == 0)) { vec![sym("fixed"), clo_reg] } else { (if al_truthy(call_p) { (if al_eq(rk, sym("fp")) { (if (fidx < 8) { vec![sym("fixed"), nth(fidx, tfp)] } else { sym("fp") }) } else { (if al_eq(rk, sym("simd")) { sym("fp") } else { (if (gidx < xa_list_len(targs)) { vec![sym("fixed"), nth(gidx, targs)] } else { sym("any") }) }) }) } else { (if (al_truthy(x64_p) && (al_truthy(sdiv_p) || al_truthy(mulh_p)) && (raw_idx == 0)) { vec![sym("fixed"), "rax"] } else { (if (al_truthy(x64_p) && al_truthy(sdiv_p) && (raw_idx == 1)) { sym("scratch") } else { (if (al_truthy(x64_p) && al_truthy(shift_p) && (raw_idx == 1)) { vec![sym("fixed"), "rcx"] } else { (if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) { sym("fp") } else { sym("any") }) }) }) }) }) });
                let gidx1 = if (al_truthy(call_p) &&
                        (!(al_truthy(clo_call_p) && (raw_idx == 0))) &&
                        (!(al_eq(rk, sym("fp")))) &&
                        (!(al_eq(rk, sym("simd"))))) {
                    al_wrap((gidx + 1))
                } else {
                    gidx
                };
                let fidx1 = (if (al_truthy(call_p) && al_eq(rk, sym("fp"))) { al_wrap((fidx + 1)) } else { fidx });
                xa_air_ra_bridge_build_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, gidx1, fidx1, cons(xa_air_ra_mk_use(vid, con), acc))
            }
        }
    }
}

/// Build defs separating GPR vs FP return regs and checking raw arg0 for tied0
pub fn xa_air_ra_bridge_build_defs(dvids: Val, idx: Val, vrep_m: Val, opstr: Val, target: Val, call_p: Val, ret_p: Val, tied0_ok: Val, x64_p: Val, gidx: Val, fidx: Val, acc: Val) -> Val {
    if dvids.is_none() {
        reverse(acc)
    } else {
        let vid = head(dvids);
        let rep0 = xa_air_ra_vrep_get(vrep_m, vid);
        let rep = (if rep0.is_none() { "val" } else { rep0 });
        let rk = xa_air_ra_rep_kind(rep);
        let trets = xa_air_ra_tgt_rets(target);
        let tfp = xa_air_ra_tgt_fp(target);
        let sdiv_p = ((opstr == "l.sdiv") || (opstr == "l.udiv"));
        let srem_p = ((opstr == "l.srem") || (opstr == "l.urem"));
        let mulh_p = ((opstr == "l.mulh") || (opstr == "l.umulh"));
        let con = (if ((idx == 0) && al_truthy(x64_p) && al_truthy(sdiv_p)) { vec![sym("fixed"), "rax"] } else { (if ((idx == 0) && al_truthy(x64_p) && (al_truthy(srem_p) || al_truthy(mulh_p))) { vec![sym("fixed"), "rdx"] } else { (if ((idx == 0) && al_truthy(tied0_ok)) { vec![sym("tied"), 0] } else { (if (al_truthy(call_p) || al_truthy(ret_p)) { (if al_eq(rk, sym("fp")) { (if (fidx < 8) { vec![sym("fixed"), nth(fidx, tfp)] } else { sym("fp") }) } else { (if al_eq(rk, sym("simd")) { sym("fp") } else { (if (gidx < xa_list_len(trets)) { vec![sym("fixed"), nth(gidx, trets)] } else { sym("any") }) }) }) } else { (if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) { sym("fp") } else { sym("any") }) }) }) }) });
        let gidx1 = if ((al_truthy(call_p) || al_truthy(ret_p)) &&
                (!(al_eq(rk, sym("fp")))) &&
                (!(al_eq(rk, sym("simd"))))) {
            al_wrap((gidx + 1))
        } else {
            gidx
        };
        let fidx1 = if ((al_truthy(call_p) || al_truthy(ret_p)) && al_eq(rk, sym("fp"))) {
            al_wrap((fidx + 1))
        } else {
            fidx
        };
        xa_air_ra_bridge_build_defs(tail(dvids), al_wrap((idx + 1)), vrep_m, opstr, target, call_p, ret_p, tied0_ok, x64_p, gidx1, fidx1, cons(xa_air_ra_mk_def(vid, con), acc))
    }
}

/// Checks whether raw argument 0 is a variable operand so x86-64 two-address ops can legally tie def0 to use0.
pub fn xa_air_ra_bridge_raw_arg0_var_p(raw_args: Val) -> Val {
    (pairp(raw_args) && al_eq(xa_air_v_op_tag(head(raw_args)), sym("var")))
}

/// Lowers one AIR instruction into a MIR instruction with ABI constraints, clobber sets, and effect flags.
pub fn xa_air_ra_bridge_inst(ins: Val, vmap: Val, vrep_m: Val, target: Val) -> Val {
    let op = xa_air_inst_op(ins);
    let opstr = op.to_string();
    let x64_p = (xa_air_ra_tgt_name(target) == "x86-64");
    let raw_args = xa_air_inst_args(ins);
    let def_vids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None);
    let attrs = xa_air_inst_attrs(ins);
    let call_p = xa_air_v_any_call_op_p(opstr);
    let ext_call_p = (opstr == "call.ext");
    let ext_raw_p = (opstr == "call.ext.raw");
    let clo_call_p = ((opstr == "call.clo") || (opstr == "h.mv.call"));
    let ng_attr = xa_air_v_get_attr(attrs, "nogc");
    let aeres = xa_air_v_attr_eff_mask(attrs, 0, None);
    let nogc_call_p = if al_truthy(ext_raw_p) {
        ext_raw_p
    } else {
        (
            (opstr == "call.rt") &&
            (
                (!ng_attr.is_none()) &&
                (
                    (!tail(ng_attr).is_none()) &&
                    (((tail(aeres) & 28) == 0) && (xa_air_v_has_attr_p(attrs, "safepoint")).is_none())
                )
            )
        )
    };
    let arena_enter_p = (opstr == "h.arena.enter");
    let arena_exit_p = (opstr == "h.arena.exit");
    let catch_enter_p = (opstr == "h.catch.enter");
    let catch_exit_p = (opstr == "h.catch.exit");
    let safepoint_p = al_or(
        (if al_truthy(call_p) { (!al_truthy(nogc_call_p)) } else { None }),
        || if al_truthy(arena_exit_p) {
            arena_exit_p
        } else {
            if al_truthy(catch_enter_p) {
                catch_enter_p
            } else {
                (if al_truthy(catch_exit_p) { catch_exit_p } else { xa_air_ra_bridge_is_h_gc_op_p(opstr) })
            }
        }
    );
    let flag_def_p = xa_air_ra_bridge_is_flag_def_op_p(opstr);
    let flag_use_p = (opstr == "l.select");
    let f0 = (if al_truthy(safepoint_p) { 1 } else { 0 });
    let f1 = (if al_truthy(call_p) { (f0 | 2) } else { f0 });
    let f2 = (if al_truthy(flag_def_p) { (f1 | 4) } else { f1 });
    let f3 = (if al_truthy(flag_use_p) { (f2 | 8) } else { f2 });
    let f4 = (if al_truthy(arena_enter_p) { (f3 | 16) } else { f3 });
    let f5 = (if al_truthy(arena_exit_p) { (f4 | 32) } else { f4 });
    let f6 = (if al_truthy(catch_enter_p) { (f5 | 64) } else { f5 });
    let flags = (if al_truthy(catch_exit_p) { (f6 | 128) } else { f6 });
    let sdiv_p = ((opstr == "l.sdiv") || ((opstr == "l.udiv") || ((opstr == "l.srem") || (opstr == "l.urem"))));
    let mul_clob_p = (
        (opstr == "l.mulh") ||
        (
            (opstr == "l.umulh") ||
            ((opstr == "l.mul.ovf") || ((opstr == "h.fx.div") || (opstr == "h.fx.mod")))
        )
    );
    let sys_p = (opstr == "l.sys");
    let clobbers = (if al_truthy(ext_call_p) { append(xa_air_ra_tgt_all_caller(target), xa_air_ra_tgt_root(target)) } else { (if (al_truthy(call_p) ||
        al_truthy(arena_exit_p) ||
        al_truthy(safepoint_p) ||
        al_truthy(arena_enter_p)) { xa_air_ra_tgt_all_caller(target) } else { (if (al_truthy(x64_p) && al_truthy(sys_p)) { vec!["rax", "rcx", "r11"] } else { (if al_truthy(sys_p) { xa_air_ra_tgt_scratch(target) } else { (if (al_truthy(x64_p) && (al_truthy(sdiv_p) || al_truthy(mul_clob_p))) { vec!["rax", "rdx"] } else { None }) }) }) }) });
    let uses = xa_air_ra_bridge_build_uses_raw(raw_args, 0, vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, 0, 0, None);
    let tied0_ok = if al_truthy(x64_p) {
        if al_truthy(xa_air_ra_bridge_is_x64_2addr_p(opstr)) {
            if al_truthy(xa_air_ra_bridge_raw_arg0_var_p(raw_args)) {
                (pairp(uses) && pairp(def_vids))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let defs = xa_air_ra_bridge_build_defs(def_vids, 0, vrep_m, opstr, target, call_p, None, tied0_ok, x64_p, 0, 0, None);
    xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)
}

/// Lowers all body instructions of an AIR block into an ordered list of MIR instructions.
pub fn xa_air_ra_bridge_insts_loop(insts: Val, i: Val, n: Val, vmap: Val, vrep_m: Val, target: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_air_ra_bridge_insts_loop(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, cons(xa_air_ra_bridge_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target), acc))
    }
}

/// Zips successor block parameter vregs with branch variable arguments to form `(dst . src)` edge-copy pairs.
pub fn xa_air_ra_bridge_edge_pairs(params: Val, args: Val, vmap: Val, acc: Val) -> Val {
    if (params.is_none() || args.is_none()) {
        reverse(acc)
    } else {
        let pvid = head(params);
        let aop = head(args);
        if al_eq(xa_air_v_op_tag(aop), sym("var")) {
            let vid = xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(aop));
            if vid.is_none() {
                xa_air_ra_bridge_edge_pairs(tail(params), tail(args), vmap, acc)
            } else {
                xa_air_ra_bridge_edge_pairs(tail(params), tail(args), vmap, cons(cons(pvid, vid), acc))
            }
        } else {
            xa_air_ra_bridge_edge_pairs(tail(params), tail(args), vmap, acc)
        }
    }
}

/// Extracts successor block IDs and edge-copy lists from branch/switch target operands.
pub fn xa_air_ra_bridge_blk_refs_loop(xs: Val, bmap: Val, bpvids: Val, vmap: Val, succs_acc: Val, ec_acc: Val) -> Val {
    if xs.is_none() {
        cons(reverse(succs_acc), reverse(ec_acc))
    } else {
        let it = head(xs);
        let bref = (if al_eq(xa_air_v_op_tag(it), sym("sw-arm")) { xa_air_v_op_arg2(it) } else { it });
        if al_eq(xa_air_v_op_tag(bref), sym("blk-ref")) {
            let bname = xa_air_v_op_arg1(bref);
            let bargs = xa_air_v_op_arg2(bref);
            let sbid = bmap.get(bname);
            if sbid.is_none() {
                xa_air_ra_bridge_blk_refs_loop(tail(xs), bmap, bpvids, vmap, succs_acc, ec_acc)
            } else {
                let sparams = (if (vecp(bpvids) && (sbid < bpvids.len())) { al_vec_ref(bpvids, sbid) } else { None });
                let pairs = xa_air_ra_bridge_edge_pairs(sparams, bargs, vmap, None);
                xa_air_ra_bridge_blk_refs_loop(tail(xs), bmap, bpvids, vmap, cons(sbid, succs_acc), (if pairs.is_none() { ec_acc } else { cons(vec![sbid, pairs], ec_acc) }))
            }
        } else {
            xa_air_ra_bridge_blk_refs_loop(tail(xs), bmap, bpvids, vmap, succs_acc, ec_acc)
        }
    }
}

/// Scans block body instructions for `h.case` dispatch ops to collect their target successors and edge copies.
pub fn xa_air_ra_bridge_hcase_refs_insts(insts: Val, i: Val, n: Val, bmap: Val, bpvids: Val, vmap: Val, succs_acc: Val, ec_acc: Val) -> Val {
    if (i >= n) {
        cons(succs_acc, ec_acc)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let opstr = xa_air_inst_op(ins).to_string();
        if (opstr == "h.case") {
            let refs = xa_air_ra_bridge_blk_refs_loop(xa_air_inst_args(ins), bmap, bpvids, vmap, None, None);
            xa_air_ra_bridge_hcase_refs_insts(insts, al_wrap((i + 1)), n, bmap, bpvids, vmap, xa_append_fast(succs_acc, head(refs)), xa_append_fast(ec_acc, tail(refs)))
        } else {
            xa_air_ra_bridge_hcase_refs_insts(insts, al_wrap((i + 1)), n, bmap, bpvids, vmap, succs_acc, ec_acc)
        }
    }
}

/// Compute catch handler targets & active catch stack per block on air-fn
/// Simulates `h.catch.enter`/`h.catch.exit` stack updates across a block and records abnormal edges to active handlers.
pub fn xa_air_ra_bridge_catch_step_insts(insts: Val, i: Val, n: Val, bmap: Val, cstk: Val, abn_acc: Val, htargets_acc: Val, pushed_full: Val) -> Val {
    if (i >= n) {
        vec![cstk, abn_acc, htargets_acc]
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let opstr = xa_air_inst_op(ins).to_string();
        if (opstr == "h.catch.enter") {
            let refs = xa_air_ra_bridge_blk_refs_loop(xa_air_inst_args(ins), bmap, vec![], HashMap::new(), None, None);
            let hid = (if pairp(head(refs)) { head(head(refs)) } else { None });
            if hid.is_none() {
                xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, cstk, abn_acc, htargets_acc, pushed_full)
            } else {
                xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, cons(hid, cstk), cons(hid, abn_acc), cons(vec![hid, cstk], htargets_acc), None)
            }
        } else if (opstr == "h.catch.exit") {
            xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, (if pairp(cstk) { tail(cstk) } else { None }), abn_acc, htargets_acc, None)
        } else {
            let call_p = xa_air_v_any_call_op_p(opstr);
            if (al_truthy(call_p) && pairp(cstk)) {
                if al_truthy(pushed_full) {
                    xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, cstk, abn_acc, htargets_acc, true)
                } else {
                    xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, cstk, xa_append_fast(cstk, abn_acc), htargets_acc, true)
                }
            } else {
                xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, cstk, abn_acc, htargets_acc, pushed_full)
            }
        }
    }
}

/// Collects normal CFG successors of an AIR block for forward catch-stack propagation.
pub fn xa_air_ra_bridge_catch_succs(blocks: Val, blk: Val, bmap: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    let term = xa_air_blk_term(blk);
    let hr = xa_air_ra_bridge_hcase_refs_insts(insts, 0, xa_air_v_ninsts(insts), bmap, vec![], HashMap::new(), None, None);
    let tr = if term.is_none() {
        cons(None, None)
    } else {
        xa_air_ra_bridge_blk_refs_loop(xa_air_term_args(term), bmap, vec![], HashMap::new(), None, None)
    };
    xa_air_ra_iset_from_list(xa_append_fast(head(hr), head(tr)))
}

/// Seeds unvisited successor blocks onto the catch-stack BFS worklist with the outgoing catch stack.
pub fn xa_air_ra_bridge_catch_wl_push(targets: Val, cstk: Val, cstk_in: Val, q: Val, vis: Val) -> Val {
    if targets.is_none() {
        vec![cstk_in, q, vis]
    } else {
        let tb = head(targets);
        if (!vis.contains_key(tb)) {
            xa_air_ra_bridge_catch_wl_push(tail(targets), cstk, map_put(cstk_in, tb, cstk), xa_air_ra_q_push(tb, q), map_put(vis, tb, true))
        } else {
            xa_air_ra_bridge_catch_wl_push(tail(targets), cstk, cstk_in, q, vis)
        }
    }
}

/// Enqueues newly discovered catch handler blocks with the enclosing catch stack active before `h.catch.enter`.
pub fn xa_air_ra_bridge_catch_prop_handlers(htargets: Val, cstk_in: Val, q: Val, vis: Val) -> Val {
    if htargets.is_none() {
        vec![cstk_in, q, vis]
    } else {
        let h = head(htargets);
        let res = xa_air_ra_bridge_catch_wl_push(vec![nth(0, h)], nth(1, h), cstk_in, q, vis);
        xa_air_ra_bridge_catch_prop_handlers(tail(htargets), nth(0, res), nth(1, res), nth(2, res))
    }
}

/// Runs forward BFS over the AIR CFG to compute abnormal control-flow edges from throwing blocks to active handlers.
pub fn xa_air_ra_bridge_catch_wl(q: Val, vis: Val, blocks: Val, bmap: Val, cstk_in: Val, abn_edges_m: Val) -> Val {
    if al_truthy(xa_air_ra_q_empty_p(q)) {
        abn_edges_m
    } else {
        let pop = xa_air_ra_q_pop(q);
        let bid = head(pop);
        let q1 = tail(pop);
        let blk = xa_air_v_blk_at(blocks, bid);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let tm_op = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        let stk0 = cstk_in.get(bid);
        let sr = xa_air_ra_bridge_catch_step_insts(insts, 0, xa_air_v_ninsts(insts), bmap, stk0, None, None, None);
        let stk1 = nth(0, sr);
        let abn0 = nth(1, sr);
        let htargets = nth(2, sr);
        let abn2 = (if (pairp(stk1) && (tm_op == "h.catch-ret")) { xa_append_fast(stk1, abn0) } else { abn0 });
        let abn_m1 = if abn2.is_none() {
            abn_edges_m
        } else {
            map_put(abn_edges_m, bid, xa_air_ra_iset_from_list(abn2))
        };
        let succs = xa_air_ra_bridge_catch_succs(blocks, blk, bmap);
        let pr1 = xa_air_ra_bridge_catch_wl_push(succs, stk1, cstk_in, q1, vis);
        let pr2 = xa_air_ra_bridge_catch_prop_handlers(htargets, nth(0, pr1), nth(1, pr1), nth(2, pr1));
        xa_air_ra_bridge_catch_wl(nth(1, pr2), nth(2, pr2), blocks, bmap, nth(0, pr2), abn_m1)
    }
}

/// Scans AIR block body instructions for `h.catch.enter` sites and returns `(inst-idx . handler-bid)` pairs in order.
pub fn xa_air_ra_bridge_catch_enters_insts(insts: Val, i: Val, n: Val, bmap: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins);
        if (al_eq(op, sym("h.catch.enter")) || (op == "h.catch.enter")) {
            let refs = xa_air_ra_bridge_blk_refs_loop(xa_air_inst_args(ins), bmap, vec![], HashMap::new(), None, None);
            let hid = (if pairp(head(refs)) { head(head(refs)) } else { None });
            xa_air_ra_bridge_catch_enters_insts(insts, al_wrap((i + 1)), n, bmap, (if hid.is_none() { acc } else { cons(cons(i, hid), acc) }))
        } else {
            xa_air_ra_bridge_catch_enters_insts(insts, al_wrap((i + 1)), n, bmap, acc)
        }
    }
}

/// Returns true if any MIR instruction in a list has at least one bit set from the given flags mask.
pub fn xa_air_ra_bridge_any_flag_p(minsts: Val, mask: Val) -> Val {
    if minsts.is_none() {
        None
    } else if (!((head(minsts)[4] & mask) == 0)) {
        true
    } else {
        xa_air_ra_bridge_any_flag_p(tail(minsts), mask)
    }
}

/// Lowers every AIR block (body, terminator, normal/abnormal successors, edge copies) and tracks function-wide safepoint/catch flags.
pub fn xa_air_ra_bridge_blocks_loop(blocks: Val, i: Val, n: Val, bmap: Val, bpvids: Val, vmap: Val, vrep_m: Val, abn_edges_m: Val, target: Val, blk_acc: Val, sp_p: Val, catch_p: Val) -> Val {
    if (i >= n) {
        vec![xa_air_list_to_vec(reverse(blk_acc)), sp_p, catch_p]
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let bname = xa_air_blk_name(blk);
        let battrs = xa_air_blk_attrs(blk);
        let cold_p = xa_air_v_has_attr_p(battrs, "cold");
        let handler_p = xa_air_v_has_attr_p(battrs, "handler");
        let params = al_vec_ref(bpvids, i);
        let insts = xa_air_blk_insts(blk);
        let minsts_body = xa_air_ra_bridge_insts_loop(insts, 0, xa_air_v_ninsts(insts), vmap, vrep_m, target, None);
        let tm = xa_air_blk_term(blk);
        let tm_op = xa_air_term_op(tm).to_string();
        let tm_args = xa_air_term_args(tm);
        let tcall_p = xa_air_v_tailcall_op_p(tm_op);
        let clo_tcall_p = (tm_op == "tailcall.clo");
        let ret_p = (tm_op == "ret");
        let br_p = (tm_op == "br");
        let cret_p = (tm_op == "h.catch-ret");
        let user_trap_p = ((tm_op == "trap") && (pairp(tm_args) && (xa_air_v_op_arg1(head(tm_args)) == "user")));
        let x64_p = (xa_air_ra_tgt_name(target) == "x86-64");
        let tm_uses = xa_air_ra_bridge_build_uses_raw(tm_args, 0, vmap, vrep_m, tm_op, target, (if al_truthy(ret_p) { ret_p } else { tcall_p }), clo_tcall_p, x64_p, 0, 0, None);
        let tm_flags = ((if al_truthy(br_p) { 8 } else { 0 }) | (if (al_truthy(cret_p) || al_truthy(user_trap_p)) { 1 } else { 0 }));
        let tm_minst = xa_air_ra_mk_minst(tm_op, tm_uses, None, None, tm_flags);
        let minsts = xa_append_fast(minsts_body, vec![tm_minst]);
        let hcase_refs = xa_air_ra_bridge_hcase_refs_insts(insts, 0, xa_air_v_ninsts(insts), bmap, bpvids, vmap, None, None);
        let trefs = xa_air_ra_bridge_blk_refs_loop(tm_args, bmap, bpvids, vmap, None, None);
        let abn_succs = abn_edges_m.get(i);
        let norm_succs = xa_air_ra_iset_from_list(xa_append_fast(head(hcase_refs), head(trefs)));
        let succs = (if abn_succs.is_none() { norm_succs } else { xa_air_ra_iset_union(abn_succs, norm_succs) });
        let ecs = xa_append_fast(tail(hcase_refs), tail(trefs));
        let has_ce = xa_air_ra_bridge_any_flag_p(minsts_body, 64);
        let ce_targets = if al_truthy(has_ce) {
            xa_air_ra_bridge_catch_enters_insts(insts, 0, xa_air_v_ninsts(insts), bmap, None)
        } else {
            None
        };
        let blk_catch = if al_truthy(handler_p) {
            handler_p
        } else {
            if al_truthy(has_ce) {
                has_ce
            } else {
                al_or(xa_air_ra_bridge_any_flag_p(minsts, 128), || cret_p)
            }
        };
        let blk_sp = (if al_truthy(blk_catch) { blk_catch } else { xa_air_ra_bridge_any_flag_p(minsts, 1) });
        let mblk = if abn_succs.is_none() {
            xa_air_ra_mk_mblk_hc(i, bname, cold_p, handler_p, params, minsts, succs, ecs, ce_targets)
        } else {
            xa_air_ra_mk_mblk_hca(i, bname, cold_p, handler_p, params, minsts, succs, ecs, ce_targets, norm_succs)
        };
        xa_air_ra_bridge_blocks_loop(blocks, al_wrap((i + 1)), n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, cons(mblk, blk_acc), (if al_truthy(sp_p) { sp_p } else { blk_sp }), (if al_truthy(catch_p) { catch_p } else { blk_catch }))
    }
}

/// Fast pre-check detecting whether any AIR block has the `handler` attribute so non-catching functions skip catch BFS.
pub fn xa_air_ra_blocks_have_handler_p(blocks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(xa_air_v_blk_at(blocks, i)), "handler")) {
        true
    } else {
        xa_air_ra_blocks_have_handler_p(blocks, al_wrap((i + 1)), n)
    }
}

/// Top-level AIR-to-MIR bridge producing a complete `ra-mfn` ready for RPO, liveness, and register allocation.
pub fn xa_air_ra_from_air_fn(air_fn: Val, target: Val) -> Val {
    let blocks = xa_air_fn_blocks(air_fn);
    let nblks = xa_air_v_nblks(blocks);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let vars = xa_air_v_ordered_vars(air_fn);
    let vr = xa_air_ra_bridge_vregs_loop(vars, valtbl, 0, HashMap::new(), HashMap::new(), None);
    let vmap = nth(0, vr);
    let vrep_m = nth(1, vr);
    let vregs = nth(2, vr);
    let bmap = xa_air_ra_bridge_blk_map_loop(blocks, 0, nblks, HashMap::new());
    let bpvids = xa_air_ra_bridge_blk_param_vids_loop(blocks, 0, nblks, vmap, None);
    let abn_edges_m = if ((nblks == 0) || (!(al_truthy(xa_air_ra_blocks_have_handler_p(blocks, 0, nblks))))) {
        HashMap::new()
    } else {
        xa_air_ra_bridge_catch_wl(xa_air_ra_q_push(0, cons(None, None)), map_put(HashMap::new(), 0, true), blocks, bmap, map_put(HashMap::new(), 0, None), HashMap::new())
    };
    let bres = xa_air_ra_bridge_blocks_loop(blocks, 0, nblks, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, None, None, None);
    xa_air_ra_mk_mfn(xa_air_fn_name(air_fn), vregs, nth(0, bres), nth(1, bres), nth(2, bres), xa_air_fn_attrs(air_fn))
}

/// Returns true if `needle` occurs anywhere inside `hay` (non-allocating native substring search).
pub fn xa_air_ra_str_has_p(hay: Val, needle: Val) -> Val {
    (string_find(hay, needle, 0) >= 0)
}

/// True when all bytes of `s` from index `i` to `n` are ASCII digits `0..9`.
pub fn xa_air_ra_all_digits_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xa_air_ra_all_digits_p(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Fast negative filter for compiler-generated `<2..3 lowercase letters>_<digits>` block names (such as `lb_0`,
/// `cth_1`, `cel_2`, `thn_0`, `els_1`, `ifj_3`, `and_2`, `or_3`, `entry`) that cannot contain slow/err/trap/oob/fail.
pub fn xa_air_ra_cold_name_p(nm: Val) -> Val {
    let n = nm.len();
    if (n < 3) {
        None
    } else if ((n == 5) && (nm == "entry")) {
        None
    } else if ((n >= 4) && (al_at(nm, 2) == 95) && al_truthy(xa_air_ra_all_digits_p(nm, 3, n))) {
        None
    } else if ((n >= 5) &&
        (al_at(nm, 3) == 95) &&
        al_truthy(xa_air_ra_all_digits_p(nm, 4, n)) &&
        al_truthy({
            let c0 = al_at(nm, 0);
            ((!(c0 == 101)) && ((!(c0 == 69)) && ((!(c0 == 111)) && (!(c0 == 79)))))
        })) {
        None
    } else {
        let low = string_downcase(nm);
        al_or(
            xa_air_ra_str_has_p(low, "slow"),
            || al_or(
                xa_air_ra_str_has_p(low, "err"),
                || al_or(
                    xa_air_ra_str_has_p(low, "trap"),
                    || al_or(xa_air_ra_str_has_p(low, "oob"), || xa_air_ra_str_has_p(low, "fail"))
                )
            )
        )
    }
}

/// Heuristically identifies cold blocks (cold/handler attr, trap/tailcall terminator, or slow/err/oob label) to defer in layout.
pub fn xa_air_ra_rpo_cold_blk_p(blk: Val) -> Val {
    al_or(
        blk[2],
        || al_or(
            blk[7],
            || {
                let minsts = blk[4];
                let nm = minsts.len();
                let tm_op = (if (nm > 0) { (al_vec_ref(minsts, al_wrap((nm - 1))))[0] } else { "" });
                al_or(
                    xa_air_v_tailcall_op_p(tm_op),
                    || if (tm_op == "trap") {
                        true
                    } else {
                        {
                            let bn = blk[1];
                            xa_air_ra_cold_name_p((if stringp(bn) { bn } else { bn.to_string() }))
                        }
                    }
                )
            }
        )
    )
}

/// Evaluates `xa-air-ra-rpo-cold-blk-p` once per block into a vector so successor ordering never re-derives it per edge.
pub fn xa_air_ra_rpo_cold_vec_loop(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_ra_rpo_cold_vec_loop(blks, al_wrap((i + 1)), n, cons(xa_air_ra_rpo_cold_blk_p(al_vec_ref(blks, i)), acc))
    }
}

/// Orders DFS successors with cold blocks pushed first so reverse postorder places hot paths before cold paths
/// (`cold-v` holds the precomputed per-block cold predicate).
pub fn xa_air_ra_rpo_split_succs(succs: Val, cold_v: Val, hot_acc: Val, cold_acc: Val) -> Val {
    if succs.is_none() {
        xa_append_fast(reverse(cold_acc), reverse(hot_acc))
    } else {
        let s = head(succs);
        let cold_p = (if (s >= 0) { (if (s < cold_v.len()) { al_vec_ref(cold_v, s) } else { None }) } else { None });
        if al_truthy(cold_p) {
            xa_air_ra_rpo_split_succs(tail(succs), cold_v, hot_acc, cons(s, cold_acc))
        } else {
            xa_air_ra_rpo_split_succs(tail(succs), cold_v, cons(s, hot_acc), cold_acc)
        }
    }
}

/// Block-id sets for the DFS walks: a fixnum bitmask when the function has at most 60 blocks, else a persistent
/// i64-vec of 32-bit words (an update copies only nblks/32 words, no map node).
pub fn xa_air_ra_bset_new(nblks: Val) -> Val {
    if (nblks <= 60) {
        0
    } else {
        vec![0; (al_wrap(((nblks >> 5) + 1))) as usize]
    }
}

/// True when block `b` is in block set `bs`.
pub fn xa_air_ra_bset_has(bs: Val, b: Val) -> Val {
    if numberp(bs) {
        (!((bs & al_wrap((1 << (b & 63)))) == 0))
    } else {
        (!((al_vec_ref(bs, (b >> 5)) & al_wrap((1 << ((b & 31) & 63)))) == 0))
    }
}

/// Block set `bs` with `b` added.
pub fn xa_air_ra_bset_add(bs: Val, b: Val) -> Val {
    if numberp(bs) {
        (bs | al_wrap((1 << (b & 63))))
    } else {
        let w = (b >> 5);
        i64_vec_set(bs, w, (al_vec_ref(bs, w) | al_wrap((1 << ((b & 31) & 63)))))
    }
}

/// Block set `bs` with `b` removed.
pub fn xa_air_ra_bset_del(bs: Val, b: Val) -> Val {
    if numberp(bs) {
        xa_air_ra_bm_andnot(bs, al_wrap((1 << (b & 63))))
    } else {
        let w = (b >> 5);
        i64_vec_set(bs, w, xa_air_ra_bm_andnot(al_vec_ref(bs, w), al_wrap((1 << ((b & 31) & 63)))))
    }
}

/// Returns the DFS-path successor of loop header `hd` on the explicit stack (frames top first): the block of the
/// frame directly above hd's frame, i.e. the successor of hd whose subtree just closed a back edge to hd.
pub fn xa_air_ra_rpo_path_child(frames: Val, hd: Val) -> Val {
    if frames.is_none() {
        None
    } else if (head(head(frames)) == hd) {
        hd
    } else if (pairp(tail(frames)) && (head(head(tail(frames))) == hd)) {
        head(head(frames))
    } else {
        xa_air_ra_rpo_path_child(tail(frames), hd)
    }
}

/// Finds loop headers by an explicit-stack DFS from entry: a successor still on the stack closes a back edge, and the
/// header's successor on the current DFS path is recorded as inside the loop (`heads`: header -> in-loop successors).
pub fn xa_air_ra_rpo_heads_loop(stk: Val, blks: Val, nblks: Val, vis: Val, onstk: Val, heads: Val) -> Val {
    if stk.is_none() {
        heads
    } else {
        let top = head(stk);
        let rem_stk = tail(stk);
        let bid = head(top);
        let rem_succs = tail(top);
        if rem_succs.is_none() {
            xa_air_ra_rpo_heads_loop(rem_stk, blks, nblks, vis, xa_air_ra_bset_del(onstk, bid), heads)
        } else {
            let s = head(rem_succs);
            let nstk = cons(cons(bid, tail(rem_succs)), rem_stk);
            if ((s < 0) || (s >= nblks)) {
                xa_air_ra_rpo_heads_loop(nstk, blks, nblks, vis, onstk, heads)
            } else if al_truthy(xa_air_ra_bset_has(onstk, s)) {
                let child = xa_air_ra_rpo_path_child(nstk, s);
                let cur = heads.get(s);
                xa_air_ra_rpo_heads_loop(nstk, blks, nblks, vis, onstk, map_put(heads, s, (if child.is_none() { cur } else { cons(child, cur) })))
            } else if al_truthy(xa_air_ra_bset_has(vis, s)) {
                xa_air_ra_rpo_heads_loop(nstk, blks, nblks, vis, onstk, heads)
            } else {
                xa_air_ra_rpo_heads_loop(cons(cons(s, (al_vec_ref(blks, s))[5]), nstk), blks, nblks, xa_air_ra_bset_add(vis, s), xa_air_ra_bset_add(onstk, s), heads)
            }
        }
    }
}

/// Membership test of a block id in a small id list.
pub fn xa_air_ra_rpo_mem_p(x: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == x) {
        true
    } else {
        xa_air_ra_rpo_mem_p(x, tail(xs))
    }
}

/// Splits a loop header's successors into those outside the loop and the in-loop ones (recorded DFS path children).
pub fn xa_air_ra_rpo_loop_split(succs: Val, inl: Val, out_acc: Val, in_acc: Val) -> Val {
    if succs.is_none() {
        xa_append_fast(reverse(out_acc), reverse(in_acc))
    } else {
        let s = head(succs);
        if al_truthy(xa_air_ra_rpo_mem_p(s, inl)) {
            xa_air_ra_rpo_loop_split(tail(succs), inl, out_acc, cons(s, in_acc))
        } else {
            xa_air_ra_rpo_loop_split(tail(succs), inl, cons(s, out_acc), in_acc)
        }
    }
}

/// DFS successor order of block `bid`: cold successors first, then hot ones; at a loop header the successors leaving
/// the loop precede those inside it, so reverse postorder lays the loop body out right after its header (intervals of
/// loop-carried values then cover only the loop, not the code after it).
pub fn xa_air_ra_rpo_order_succs(bid: Val, blks: Val, cold_v: Val, heads: Val, nblks: Val) -> Val {
    let ss = xa_air_ra_rpo_split_succs((al_vec_ref(blks, bid))[5], cold_v, None, None);
    if (pairp(ss) && pairp(tail(ss)) && heads.contains_key(bid)) {
        xa_air_ra_rpo_loop_split(ss, heads.get(bid), None, None)
    } else {
        ss
    }
}

/// Iterative explicit-stack DFS building reverse postorder over reachable CFG blocks.
pub fn xa_air_ra_rpo_dfs_loop(stk: Val, blks: Val, cold_v: Val, heads: Val, nblks: Val, vis: Val, rpo: Val) -> Val {
    if stk.is_none() {
        cons(vis, rpo)
    } else {
        let top = head(stk);
        let rem_stk = tail(stk);
        let bid = head(top);
        let rem_succs = tail(top);
        if rem_succs.is_none() {
            xa_air_ra_rpo_dfs_loop(rem_stk, blks, cold_v, heads, nblks, vis, cons(bid, rpo))
        } else {
            let s = head(rem_succs);
            let nstk = cons(cons(bid, tail(rem_succs)), rem_stk);
            if ((s >= 0) && (s < nblks) && (!(al_truthy(xa_air_ra_bset_has(vis, s))))) {
                let ssuccs = xa_air_ra_rpo_order_succs(s, blks, cold_v, heads, nblks);
                xa_air_ra_rpo_dfs_loop(cons(cons(s, ssuccs), nstk), blks, cold_v, heads, nblks, xa_air_ra_bset_add(vis, s), rpo)
            } else {
                xa_air_ra_rpo_dfs_loop(nstk, blks, cold_v, heads, nblks, vis, rpo)
            }
        }
    }
}

/// Appends RPO traversals of any unreachable blocks after reachable blocks so every block gets a linear span.
pub fn xa_air_ra_rpo_unreached_loop(i: Val, nblks: Val, blks: Val, cold_v: Val, heads: Val, vis: Val, acc: Val) -> Val {
    if (i >= nblks) {
        acc
    } else if (!(al_truthy(xa_air_ra_bset_has(vis, i)))) {
        let ssuccs = xa_air_ra_rpo_order_succs(i, blks, cold_v, heads, nblks);
        let res = xa_air_ra_rpo_dfs_loop(vec![cons(i, ssuccs)], blks, cold_v, heads, nblks, xa_air_ra_bset_add(vis, i), None);
        xa_air_ra_rpo_unreached_loop(al_wrap((i + 1)), nblks, blks, cold_v, heads, head(res), xa_append_fast(acc, tail(res)))
    } else {
        xa_air_ra_rpo_unreached_loop(al_wrap((i + 1)), nblks, blks, cold_v, heads, vis, acc)
    }
}

/// Stable partition separating non-cold blocks ahead of explicitly `cold`-marked blocks.
pub fn xa_air_ra_rpo_partition_cold(order: Val, blks: Val, hot_acc: Val, cold_acc: Val) -> Val {
    if order.is_none() {
        xa_append_fast(reverse(hot_acc), reverse(cold_acc))
    } else {
        let bid = head(order);
        let cold_p = (al_vec_ref(blks, bid))[2];
        if al_truthy(cold_p) {
            xa_air_ra_rpo_partition_cold(tail(order), blks, hot_acc, cons(bid, cold_acc))
        } else {
            xa_air_ra_rpo_partition_cold(tail(order), blks, cons(bid, hot_acc), cold_acc)
        }
    }
}

/// Computes the linear block order for interval numbering with entry block 0 first and cold/unreachable blocks last.
pub fn xa_air_ra_rpo_order(mfn: Val) -> Val {
    let blks = mfn[3];
    xa_air_ra_rpo_order_cv(mfn, xa_air_ra_rpo_cold_vec_loop(blks, 0, blks.len(), None))
}

/// In-place block set of `nblks` (more than 60) blocks holding block 0.
// local
// !unique: -> !i64-vec
fn xa_air_ra_bset_u0(nblks: Val) -> Vec<i64> {
    i64_vec_set(vec![0; (al_wrap(((nblks >> 5) + 1))) as usize], 0, 1)
}

/// xa-air-ra-rpo-heads-loop over in-place block sets (`vis`, `onstk`: unique bsets of more than 60 blocks).
// local
// !unique: vis: !i64-vec, onstk: !i64-vec
fn xa_air_ra_rpo_heads_loop_u(stk: Val, blks: Val, nblks: Val, vis: Vec<i64>, onstk: Vec<i64>, heads: Val) -> Val {
    if stk.is_none() {
        heads
    } else {
        let top = head(stk);
        let rem_stk = tail(stk);
        let bid = head(top);
        let rem_succs = tail(top);
        if rem_succs.is_none() {
            xa_air_ra_rpo_heads_loop_u(rem_stk, blks, nblks, vis, i64_vec_set(
                onstk,
                (bid >> 5),
                xa_air_ra_bm_andnot(al_vec_ref(onstk, (bid >> 5)), al_wrap((1 << ((bid & 31) & 63))))
            ), heads)
        } else {
            let s = head(rem_succs);
            let nstk = cons(cons(bid, tail(rem_succs)), rem_stk);
            if ((s < 0) || (s >= nblks)) {
                xa_air_ra_rpo_heads_loop_u(nstk, blks, nblks, vis, onstk, heads)
            } else if (!((al_vec_ref(onstk, (s >> 5)) & al_wrap((1 << ((s & 31) & 63)))) == 0)) {
                let child = xa_air_ra_rpo_path_child(nstk, s);
                let cur = heads.get(s);
                xa_air_ra_rpo_heads_loop_u(nstk, blks, nblks, vis, onstk, map_put(heads, s, (if child.is_none() { cur } else { cons(child, cur) })))
            } else if (!((al_vec_ref(vis, (s >> 5)) & al_wrap((1 << ((s & 31) & 63)))) == 0)) {
                xa_air_ra_rpo_heads_loop_u(nstk, blks, nblks, vis, onstk, heads)
            } else {
                xa_air_ra_rpo_heads_loop_u(cons(cons(s, (al_vec_ref(blks, s))[5]), nstk), blks, nblks, i64_vec_set(vis, (s >> 5), (al_vec_ref(vis, (s >> 5)) | al_wrap((1 << ((s & 31) & 63))))), i64_vec_set(onstk, (s >> 5), (al_vec_ref(onstk, (s >> 5)) | al_wrap((1 << ((s & 31) & 63))))), heads)
            }
        }
    }
}

/// xa-air-ra-rpo-dfs-loop then xa-air-ra-rpo-unreached-loop over an in-place visited set `vis` (more than 60 blocks):
/// a finished traversal `rpo` is appended to `acc`, then the next unvisited block from `i` on starts another; returns
/// the whole order.
// local
// !unique: vis: !i64-vec
fn xa_air_ra_rpo_dfs_all_u(stk: Val, i: Val, blks: Val, cold_v: Val, heads: Val, nblks: Val, vis: Vec<i64>, rpo: Val, acc: Val) -> Val {
    if stk.is_none() {
        let acc1 = (if rpo.is_none() { acc } else { xa_append_fast(acc, rpo) });
        if (i >= nblks) {
            acc1
        } else if ((al_vec_ref(vis, (i >> 5)) & al_wrap((1 << ((i & 31) & 63)))) == 0) {
            xa_air_ra_rpo_dfs_all_u(vec![cons(i, xa_air_ra_rpo_order_succs(i, blks, cold_v, heads, nblks))], al_wrap((i + 1)), blks, cold_v, heads, nblks, i64_vec_set(vis, (i >> 5), (al_vec_ref(vis, (i >> 5)) | al_wrap((1 << ((i & 31) & 63))))), None, acc1)
        } else {
            xa_air_ra_rpo_dfs_all_u(None, al_wrap((i + 1)), blks, cold_v, heads, nblks, vis, None, acc1)
        }
    } else {
        let top = head(stk);
        let rem_stk = tail(stk);
        let bid = head(top);
        let rem_succs = tail(top);
        if rem_succs.is_none() {
            xa_air_ra_rpo_dfs_all_u(rem_stk, i, blks, cold_v, heads, nblks, vis, cons(bid, rpo), acc)
        } else {
            let s = head(rem_succs);
            let nstk = cons(cons(bid, tail(rem_succs)), rem_stk);
            if ((s >= 0) &&
                (s < nblks) &&
                ((al_vec_ref(vis, (s >> 5)) & al_wrap((1 << ((s & 31) & 63)))) == 0)) {
                xa_air_ra_rpo_dfs_all_u(cons(cons(s, xa_air_ra_rpo_order_succs(s, blks, cold_v, heads, nblks)), nstk), i, blks, cold_v, heads, nblks, i64_vec_set(vis, (s >> 5), (al_vec_ref(vis, (s >> 5)) | al_wrap((1 << ((s & 31) & 63))))), rpo, acc)
            } else {
                xa_air_ra_rpo_dfs_all_u(nstk, i, blks, cold_v, heads, nblks, vis, rpo, acc)
            }
        }
    }
}

/// xa-air-ra-rpo-order with the per-block cold predicates `cold-v` already computed (in-place visited and on-stack
/// sets above 60 blocks).
pub fn xa_air_ra_rpo_order_cv(mfn: Val, cold_v: Val) -> Val {
    let blks = mfn[3];
    let nblks = blks.len();
    if (nblks == 0) {
        None
    } else if (nblks > 60) {
        let heads = xa_air_ra_rpo_heads_loop_u(vec![cons(0, blks[0][5])], blks, nblks, xa_air_ra_bset_u0(nblks), xa_air_ra_bset_u0(nblks), HashMap::new());
        let s0 = xa_air_ra_rpo_order_succs(0, blks, cold_v, heads, nblks);
        xa_air_ra_rpo_dfs_all_u(vec![cons(0, s0)], 1, blks, cold_v, heads, nblks, xa_air_ra_bset_u0(nblks), None, None)
    } else {
        let s00 = xa_air_ra_bset_add(xa_air_ra_bset_new(nblks), 0);
        let heads = xa_air_ra_rpo_heads_loop(vec![cons(0, blks[0][5])], blks, nblks, s00, s00, HashMap::new());
        let s0 = xa_air_ra_rpo_order_succs(0, blks, cold_v, heads, nblks);
        let res0 = xa_air_ra_rpo_dfs_loop(vec![cons(0, s0)], blks, cold_v, heads, nblks, s00, None);
        let reach_rpo = tail(res0);
        let all_rpo = xa_air_ra_rpo_unreached_loop(1, nblks, blks, cold_v, heads, head(res0), reach_rpo);
        all_rpo
    }
}

/// Extracts all vreg IDs from a MIR operand list for per-block use/def scanning.
pub fn xa_air_ra_liv_opnds_vids(opnds: Val, acc: Val) -> Val {
    if opnds.is_none() {
        acc
    } else {
        xa_air_ra_liv_opnds_vids(tail(opnds), cons(head(opnds)[1], acc))
    }
}

/// Records upward-exposed uses (vregs read before being defined earlier in the same block).
pub fn xa_air_ra_liv_scan_uses(uvids: Val, def_m: Val, use_m: Val, use_acc: Val) -> Val {
    if uvids.is_none() {
        cons(use_m, use_acc)
    } else {
        let v = head(uvids);
        if ((!def_m.contains_key(v)) && (!use_m.contains_key(v))) {
            xa_air_ra_liv_scan_uses(tail(uvids), def_m, map_put(use_m, v, true), cons(v, use_acc))
        } else {
            xa_air_ra_liv_scan_uses(tail(uvids), def_m, use_m, use_acc)
        }
    }
}

/// Records vregs defined within a block so later uses in the block are not marked upward-exposed.
pub fn xa_air_ra_liv_scan_defs(dvids: Val, def_m: Val, def_acc: Val) -> Val {
    if dvids.is_none() {
        cons(def_m, def_acc)
    } else {
        let v = head(dvids);
        if (!def_m.contains_key(v)) {
            xa_air_ra_liv_scan_defs(tail(dvids), map_put(def_m, v, true), cons(v, def_acc))
        } else {
            xa_air_ra_liv_scan_defs(tail(dvids), def_m, def_acc)
        }
    }
}

/// Records upward-exposed uses directly from MIR use operands without allocating an intermediate vid list.
pub fn xa_air_ra_liv_scan_use_opnds(opnds: Val, def_m: Val, use_m: Val, use_acc: Val) -> Val {
    if opnds.is_none() {
        cons(use_m, use_acc)
    } else {
        let v = head(opnds)[1];
        if ((!def_m.contains_key(v)) && (!use_m.contains_key(v))) {
            xa_air_ra_liv_scan_use_opnds(tail(opnds), def_m, map_put(use_m, v, true), cons(v, use_acc))
        } else {
            xa_air_ra_liv_scan_use_opnds(tail(opnds), def_m, use_m, use_acc)
        }
    }
}

/// Records block definitions directly from MIR def operands without allocating an intermediate vid list.
pub fn xa_air_ra_liv_scan_def_opnds(opnds: Val, def_m: Val, def_acc: Val) -> Val {
    if opnds.is_none() {
        cons(def_m, def_acc)
    } else {
        let v = head(opnds)[1];
        if (!def_m.contains_key(v)) {
            xa_air_ra_liv_scan_def_opnds(tail(opnds), map_put(def_m, v, true), cons(v, def_acc))
        } else {
            xa_air_ra_liv_scan_def_opnds(tail(opnds), def_m, def_acc)
        }
    }
}

/// Computes a block's sorted `(use-set . def-set)` summary by scanning its MIR instructions forward.
pub fn xa_air_ra_liv_blk_ud_insts(minsts: Val, i: Val, n: Val, use_m: Val, def_m: Val, use_acc: Val, def_acc: Val) -> Val {
    if (i >= n) {
        cons(xa_air_ra_iset_from_list(use_acc), xa_air_ra_iset_from_list(def_acc))
    } else {
        let mi = al_vec_ref(minsts, i);
        let r1 = xa_air_ra_liv_scan_use_opnds(mi[1], def_m, use_m, use_acc);
        let r2 = xa_air_ra_liv_scan_def_opnds(mi[2], def_m, def_acc);
        xa_air_ra_liv_blk_ud_insts(minsts, al_wrap((i + 1)), n, head(r1), head(r2), tail(r1), tail(r2))
    }
}

/// True when integer `x` occurs in list `xs`.
pub fn xa_air_ra_memq_int(x: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == x) {
        true
    } else {
        xa_air_ra_memq_int(x, tail(xs))
    }
}

/// Prepends the use operands of `opnds` not defined earlier in the block (`defs`, a plain list) to `acc`.
pub fn xa_air_ra_liv_small_uses(opnds: Val, defs: Val, acc: Val) -> Val {
    if opnds.is_none() {
        acc
    } else {
        let v = head(opnds)[1];
        xa_air_ra_liv_small_uses(tail(opnds), defs, (if al_truthy(xa_air_ra_memq_int(v, defs)) { acc } else { cons(v, acc) }))
    }
}

/// Prepends the def operands of `opnds` to `acc`.
pub fn xa_air_ra_liv_small_defs(opnds: Val, acc: Val) -> Val {
    if opnds.is_none() {
        acc
    } else {
        xa_air_ra_liv_small_defs(tail(opnds), cons(head(opnds)[1], acc))
    }
}

/// Small-block form of xa-air-ra-liv-blk-ud-insts with plain lists for the def set (a short block's linear membership
/// test beats map updates); the final sorted sets are identical.
pub fn xa_air_ra_liv_small_ud_insts(minsts: Val, i: Val, n: Val, use_acc: Val, def_acc: Val) -> Val {
    if (i >= n) {
        cons(xa_air_ra_iset_from_list(use_acc), xa_air_ra_iset_from_list(def_acc))
    } else {
        let mi = al_vec_ref(minsts, i);
        xa_air_ra_liv_small_ud_insts(minsts, al_wrap((i + 1)), n, xa_air_ra_liv_small_uses(mi[1], def_acc, use_acc), xa_air_ra_liv_small_defs(mi[2], def_acc))
    }
}

/// Bitset form of xa-air-ra-liv-scan-use-opnds over vreg ids `0..lim-1` (`use-s` / `def-s`: block sets, see
/// xa-air-ra-bset-has); returns `(use-s . use-acc)`, or nil at an operand id that is not a fixnum in range.
pub fn xa_air_ra_liv_bs_scan_uses(opnds: Val, lim: Val, def_s: Val, use_s: Val, use_acc: Val) -> Val {
    if opnds.is_none() {
        cons(use_s, use_acc)
    } else {
        let v = head(opnds)[1];
        if ((!numberp(v)) || (v < 0) || (v >= lim)) {
            None
        } else if (al_truthy(xa_air_ra_bset_has(def_s, v)) || al_truthy(xa_air_ra_bset_has(use_s, v))) {
            xa_air_ra_liv_bs_scan_uses(tail(opnds), lim, def_s, use_s, use_acc)
        } else {
            xa_air_ra_liv_bs_scan_uses(tail(opnds), lim, def_s, xa_air_ra_bset_add(use_s, v), cons(v, use_acc))
        }
    }
}

/// Bitset form of xa-air-ra-liv-scan-def-opnds; returns `(def-s . def-acc)`, or nil at an out-of-range operand id.
pub fn xa_air_ra_liv_bs_scan_defs(opnds: Val, lim: Val, def_s: Val, def_acc: Val) -> Val {
    if opnds.is_none() {
        cons(def_s, def_acc)
    } else {
        let v = head(opnds)[1];
        if ((!numberp(v)) || (v < 0) || (v >= lim)) {
            None
        } else if al_truthy(xa_air_ra_bset_has(def_s, v)) {
            xa_air_ra_liv_bs_scan_defs(tail(opnds), lim, def_s, def_acc)
        } else {
            xa_air_ra_liv_bs_scan_defs(tail(opnds), lim, xa_air_ra_bset_add(def_s, v), cons(v, def_acc))
        }
    }
}

/// Bitset form of xa-air-ra-liv-blk-ud-insts (a set update copies lim/32 words instead of a map path); nil when an
/// operand id falls outside `0..lim-1`.
pub fn xa_air_ra_liv_bs_ud_insts(minsts: Val, i: Val, n: Val, lim: Val, use_s: Val, def_s: Val, use_acc: Val, def_acc: Val) -> Val {
    if (i >= n) {
        cons(xa_air_ra_iset_from_list(use_acc), xa_air_ra_iset_from_list(def_acc))
    } else {
        let mi = al_vec_ref(minsts, i);
        let r1 = xa_air_ra_liv_bs_scan_uses(mi[1], lim, def_s, use_s, use_acc);
        if r1.is_none() {
            None
        } else {
            let r2 = xa_air_ra_liv_bs_scan_defs(mi[2], lim, def_s, def_acc);
            if r2.is_none() {
                None
            } else {
                xa_air_ra_liv_bs_ud_insts(minsts, al_wrap((i + 1)), n, lim, head(r1), head(r2), tail(r1), tail(r2))
            }
        }
    }
}

/// A block's sorted `(use-set . def-set)`: lists for blocks of at most 12 instructions, beyond them block sets over the
/// vreg ids `0..lim-1` when `lim` is positive and every operand id is in range, else maps.
pub fn xa_air_ra_liv_blk_ud(minsts: Val, lim: Val) -> Val {
    let n = minsts.len();
    if (n <= 12) {
        xa_air_ra_liv_small_ud_insts(minsts, 0, n, None, None)
    } else {
        let r = if (lim > 0) {
            xa_air_ra_liv_bs_ud_insts(minsts, 0, n, lim, xa_air_ra_bset_new(lim), xa_air_ra_bset_new(lim), None, None)
        } else {
            None
        };
        if r.is_none() {
            xa_air_ra_liv_blk_ud_insts(minsts, 0, n, HashMap::new(), HashMap::new(), None, None)
        } else {
            r
        }
    }
}

/// Collects source vreg IDs read by outgoing SSA edge copies on a single CFG edge.
pub fn xa_air_ra_liv_ec_srcs(pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        acc
    } else {
        xa_air_ra_liv_ec_srcs(tail(pairs), cons(tail(head(pairs)), acc))
    }
}

/// Value of integer key `k` in association list `al`, or nil.
pub fn xa_air_ra_alist_get_int(k: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == k) {
        tail(head(al))
    } else {
        xa_air_ra_alist_get_int(k, tail(al))
    }
}

/// Association list `al` with integer key `k` bound to `v` (an existing binding is replaced where it stands).
pub fn xa_air_ra_alist_put_int(k: Val, v: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        cons(cons(k, v), reverse(acc))
    } else if (head(head(al)) == k) {
        xa_rev_prepend(acc, cons(cons(k, v), tail(al)))
    } else {
        xa_air_ra_alist_put_int(k, v, tail(al), cons(head(al), acc))
    }
}

/// Builds a per-successor association list of sorted edge-copy source vreg sets for a block (a block has few
/// successors, so a list beats a map).
pub fn xa_air_ra_liv_ec_map_loop(ecs: Val, ec_map: Val) -> Val {
    if ecs.is_none() {
        ec_map
    } else {
        let e = head(ecs);
        let sbid = nth(0, e);
        let srcs = xa_air_ra_iset_from_list(xa_air_ra_liv_ec_srcs(nth(1, e), None));
        let prev = xa_air_ra_alist_get_int(sbid, ec_map);
        let merged = (if prev.is_none() { srcs } else { xa_air_ra_iset_union(prev, srcs) });
        xa_air_ra_liv_ec_map_loop(tail(ecs), xa_air_ra_alist_put_int(sbid, merged, ec_map, None))
    }
}

/// Total length of the successor lists of blocks `i..n-1`: an upper bound on the predecessor entries.
pub fn xa_air_ra_lp_nsucc(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_ra_lp_nsucc(blks, al_wrap((i + 1)), n, al_wrap((acc + xa_list_len((al_vec_ref(blks, i))[5]))))
    }
}

/// Counts block `b1 - 1` once in `pv[s]` for each in-range successor `s` of `succs`.
// local
// !unique: pv: !i64-vec, -> !i64-vec
fn xa_air_ra_lp_count_succs(succs: Val, b1: Val, n: Val, pv: Vec<i64>) -> Vec<i64> {
    if succs.is_none() {
        pv
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < n) && (!(al_vec_ref(pv, al_wrap((n + s))) == b1))) {
            xa_air_ra_lp_count_succs(tail(succs), b1, n, i64_vec_set(i64_vec_set(pv, s, al_wrap((al_vec_ref(pv, s) + 1))), al_wrap((n + s)), b1))
        } else {
            xa_air_ra_lp_count_succs(tail(succs), b1, n, pv)
        }
    }
}

/// Predecessor counts from the successor lists of blocks `i..n-1`.
// local
// !unique: pv: !i64-vec, -> !i64-vec
fn xa_air_ra_lp_count(blks: Val, i: Val, n: Val, pv: Vec<i64>) -> Vec<i64> {
    if (i >= n) {
        pv
    } else {
        xa_air_ra_lp_count(blks, al_wrap((i + 1)), n, xa_air_ra_lp_count_succs((al_vec_ref(blks, i))[5], al_wrap((i + 1)), n, pv))
    }
}

/// Replaces the counts of blocks `i..n-1` by their first entry index (`acc`: the running total), clearing the scratch.
// local
// !unique: pv: !i64-vec, -> !i64-vec
fn xa_air_ra_lp_starts(pv: Vec<i64>, i: Val, n: Val, acc: Val) -> Vec<i64> {
    if (i >= n) {
        pv
    } else {
        let c = al_vec_ref(pv, i);
        xa_air_ra_lp_starts(i64_vec_set(i64_vec_set(pv, i, acc), al_wrap((n + i)), 0), al_wrap((i + 1)), n, al_wrap((acc + c)))
    }
}

/// Appends block `b1 - 1` to the entries of each in-range successor `s` of `succs` (`pv[s]`: its next free entry).
// local
// !unique: pv: !i64-vec, -> !i64-vec
fn xa_air_ra_lp_fill_succs(succs: Val, b1: Val, n: Val, pv: Vec<i64>) -> Vec<i64> {
    if succs.is_none() {
        pv
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < n) && (!(al_vec_ref(pv, al_wrap((n + s))) == b1))) {
            let k = al_vec_ref(pv, s);
            xa_air_ra_lp_fill_succs(tail(succs), b1, n, i64_vec_set(
                i64_vec_set(
                    i64_vec_set(pv, al_wrap((al_wrap((2 * n)) + k)), al_wrap((b1 - 1))),
                    s,
                    al_wrap((k + 1))
                ),
                al_wrap((n + s)),
                b1
            ))
        } else {
            xa_air_ra_lp_fill_succs(tail(succs), b1, n, pv)
        }
    }
}

/// Fills the predecessor entries from the successor lists of blocks `i..n-1`.
// local
// !unique: pv: !i64-vec, -> !i64-vec
fn xa_air_ra_lp_fill(blks: Val, i: Val, n: Val, pv: Vec<i64>) -> Vec<i64> {
    if (i >= n) {
        pv
    } else {
        xa_air_ra_lp_fill(blks, al_wrap((i + 1)), n, xa_air_ra_lp_fill_succs((al_vec_ref(blks, i))[5], al_wrap((i + 1)), n, pv))
    }
}

/// Prepends `(s . b)` for each in-range successor `s` of `succs` (block `b`) not already listed earlier in `succs`
/// (`seen`: the successors emitted for `b` so far).
pub fn xa_air_ra_lp_edges_succs(succs: Val, b: Val, n: Val, seen: Val, acc: Val) -> Val {
    if succs.is_none() {
        acc
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < n) && (!(al_truthy(xa_air_ra_memq_int(s, seen))))) {
            xa_air_ra_lp_edges_succs(tail(succs), b, n, cons(s, seen), cons(cons(s, b), acc))
        } else {
            xa_air_ra_lp_edges_succs(tail(succs), b, n, seen, acc)
        }
    }
}

/// The `(succ . pred)` CFG edges of blocks `i..n-1` in ascending predecessor order (reversed in `acc` until done).
pub fn xa_air_ra_lp_edges(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_air_ra_lp_edges(blks, al_wrap((i + 1)), n, xa_air_ra_lp_edges_succs((al_vec_ref(blks, i))[5], i, n, None, acc))
    }
}

/// Predecessors of the edges `es` (sorted by successor), in order, consed onto `tail`.
pub fn xa_air_ra_lp_dat(es: Val, acc: Val, tail_2: Val) -> Val {
    if es.is_none() {
        xa_rev_prepend(acc, tail_2)
    } else {
        xa_air_ra_lp_dat(tail(es), cons(tail(head(es)), acc), tail_2)
    }
}

/// Entry end offsets of blocks `s..n-1` from the edges `es` sorted by successor (`k`: the running end, `acc`: the reversed
/// ends so far), consed onto `tail`.
pub fn xa_air_ra_lp_ends(es: Val, s: Val, n: Val, k: Val, acc: Val, tail_2: Val) -> Val {
    if (s >= n) {
        xa_rev_prepend(acc, tail_2)
    } else if (pairp(es) && (head(head(es)) == s)) {
        xa_air_ra_lp_ends(tail(es), s, n, al_wrap((k + 1)), acc, tail_2)
    } else {
        xa_air_ra_lp_ends(es, al_wrap((s + 1)), n, k, cons(k, acc), tail_2)
    }
}

/// Predecessor table of the `n` blocks of `blks` (see the section comment).
pub fn xa_air_ra_liv_preds_pv(blks: Val, n: Val) -> Val {
    let nsucc = xa_air_ra_lp_nsucc(blks, 0, n, 0);
    if ((nsucc > 6) && (al_wrap((al_wrap((2 * n)) + nsucc)) <= 4000)) {
        xa_air_ra_lp_fill(blks, 0, n, xa_air_ra_lp_starts(xa_air_ra_lp_count(blks, 0, n, vec![0; (al_wrap((al_wrap((2 * n)) + nsucc))) as usize]), 0, n, 0))
    } else {
        let es = xa_air_ra_sort_car(xa_air_ra_lp_edges(blks, 0, n, None));
        (xa_air_ra_lp_ends(es, 0, n, 0, None, xa_air_ra_pa_rep(0, n, xa_air_ra_lp_dat(es, None, None)))).clone()
    }
}

/// Index (relative to `2 * nblks`) of the first predecessor entry of block `b` in table `pv`.
pub fn xa_air_ra_lp_start(pv: Val, b: Val) -> Val {
    if (b == 0) {
        0
    } else {
        al_vec_ref(pv, al_wrap((b - 1)))
    }
}

/// In-place fill of a fresh block-set word vector with the blocks of `bs` (the word form of xa-air-ra-bset-add).
// local
// !unique: w: !i64-vec, -> !i64-vec
fn xa_air_ra_bset_fill(bs: Val, w: Vec<i64>) -> Vec<i64> {
    if bs.is_none() {
        w
    } else {
        let b = head(bs);
        let k = (b >> 5);
        xa_air_ra_bset_fill(tail(bs), i64_vec_set(w, k, (al_vec_ref(w, k) | al_wrap((1 << ((b & 31) & 63))))))
    }
}

/// Persistent block-indexed arrays of the general liveness solver: a vector of 32-slot chunk vectors, so an update
/// copies one chunk and the chunk vector instead of a map path. `n` nil entries, all chunks sharing one empty chunk.
pub fn xa_air_ra_pa_new(n: Val) -> Val {
    xa_air_list_to_vec(xa_air_ra_pa_rep(xa_air_list_to_vec(xa_air_ra_lx_nils(32, None)), (al_wrap((n + 31)) >> 5), None))
}

/// `k` copies of `x` consed onto `acc`.
pub fn xa_air_ra_pa_rep(x: Val, k: Val, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_air_ra_pa_rep(x, al_wrap((k - 1)), cons(x, acc))
    }
}

/// Entry `i` of persistent array `pa`.
pub fn xa_air_ra_pa_ref(pa: Val, i: Val) -> Val {
    al_vec_ref(al_vec_ref(pa, (i >> 5)), (i & 31))
}

/// Persistent array `pa` with entry `i` set to `v`.
pub fn xa_air_ra_pa_set(pa: Val, i: Val, v: Val) -> Val {
    let c = (i >> 5);
    vec_set(pa, c, vec_set(al_vec_ref(pa, c), (i & 31), v))
}

/// Block-indexed vector of the entries `[i, n)` of persistent array `pa`.
pub fn xa_air_ra_pa_to_vec(pa: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_ra_pa_to_vec(pa, al_wrap((i + 1)), n, cons(xa_air_ra_pa_ref(pa, i), acc))
    }
}

/// Precomputes per-block use, def, param and edge-copy tables before the general liveness worklist (`lim`: the vreg id
/// bound of the block-set use/def scan, 0 for maps).
pub fn xa_air_ra_liv_precompute_loop(blks: Val, i: Val, nblks: Val, lim: Val, use_acc: Val, def_acc: Val, param_acc: Val, ec_acc: Val) -> Val {
    if (i >= nblks) {
        vec![
            xa_air_list_to_vec(reverse(use_acc)),
            xa_air_list_to_vec(reverse(def_acc)),
            xa_air_list_to_vec(reverse(param_acc)),
            xa_air_list_to_vec(reverse(ec_acc))
        ]
    } else {
        let blk = al_vec_ref(blks, i);
        let minsts = blk[4];
        let ud = xa_air_ra_liv_blk_ud(minsts, lim);
        let p_iset = xa_air_ra_iset_from_list(blk[3]);
        let ec_map = xa_air_ra_liv_ec_map_loop(blk[6], None);
        xa_air_ra_liv_precompute_loop(blks, al_wrap((i + 1)), nblks, lim, cons(head(ud), use_acc), cons(tail(ud), def_acc), cons(p_iset, param_acc), cons(ec_map, ec_acc))
    }
}

/// Initial queued-block set of the liveness worklists holding the blocks of `bs`: a fixnum bitmask for at most 60
/// blocks, else a block-set word vector (xa-air-ra-bset-has).
pub fn xa_air_ra_liv_wl_init(bs: Val, nblks: Val) -> Val {
    if (nblks <= 60) {
        xa_air_ra_bm_from_list_loop(bs, 0)
    } else {
        xa_air_ra_bset_fill(bs, vec![0; (al_wrap(((nblks >> 5) + 1))) as usize])
    }
}

/// Enqueues the predecessor entries `pv[base + k]` (`k` in [k, e)) not already in the queued-block set `in-wl`; returns
/// `(cons q in-wl)`.
pub fn xa_air_ra_liv_q_push_pv(pv: Val, base: Val, k: Val, e: Val, q: Val, in_wl: Val) -> Val {
    if (k >= e) {
        cons(q, in_wl)
    } else {
        let b = al_vec_ref(pv, al_wrap((base + k)));
        if al_truthy(xa_air_ra_bset_has(in_wl, b)) {
            xa_air_ra_liv_q_push_pv(pv, base, al_wrap((k + 1)), e, q, in_wl)
        } else {
            xa_air_ra_liv_q_push_pv(pv, base, al_wrap((k + 1)), e, xa_air_ra_q_push(b, q), xa_air_ra_bset_add(in_wl, b))
        }
    }
}

/// Evaluates `live-out(B) = U_{S in succs(B)} ((live-in(S) \ params(S)) U ec-srcs(B->S))` on sorted integer sets
/// (`live-in`: a persistent array, xa-air-ra-pa-ref).
pub fn xa_air_ra_liv_compute_out(succs: Val, nblks: Val, live_in: Val, param_vec: Val, ec_map: Val, acc: Val) -> Val {
    if succs.is_none() {
        acc
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < nblks)) {
            let s_in = xa_air_ra_pa_ref(live_in, s);
            let ec_srcs = xa_air_ra_alist_get_int(s, ec_map);
            let acc1 = if s_in.is_none() {
                acc
            } else {
                xa_air_ra_iset_union_diff(acc, s_in, al_vec_ref(param_vec, s))
            };
            xa_air_ra_liv_compute_out(tail(succs), nblks, live_in, param_vec, ec_map, (if ec_srcs.is_none() { acc1 } else { xa_air_ra_iset_union(acc1, ec_srcs) }))
        } else {
            xa_air_ra_liv_compute_out(tail(succs), nblks, live_in, param_vec, ec_map, acc)
        }
    }
}

/// Backward chaotic worklist computing sorted-set `live-in`/`live-out` fixpoints (persistent arrays) with an iteration
/// cap against DoS; predecessors come from the table `pv`, queued blocks are the block set `in-wl`.
pub fn xa_air_ra_liv_wl_loop(q: Val, in_wl: Val, blks: Val, nblks: Val, use_vec: Val, def_vec: Val, param_vec: Val, ec_vec: Val, pv: Val, live_in: Val, live_out: Val, iters: Val, max_iters: Val) -> Val {
    if al_truthy(xa_air_ra_q_empty_p(q)) {
        vec![live_in, live_out, iters, None]
    } else if ((max_iters > 0) && (iters >= max_iters)) {
        vec![live_in, live_out, iters, true]
    } else {
        let pop = xa_air_ra_q_pop(q);
        let bid = head(pop);
        let q1 = tail(pop);
        let in_wl1 = xa_air_ra_bset_del(in_wl, bid);
        let blk = al_vec_ref(blks, bid);
        let new_out = xa_air_ra_liv_compute_out(blk[5], nblks, live_in, param_vec, al_vec_ref(ec_vec, bid), None);
        let old_in = xa_air_ra_pa_ref(live_in, bid);
        let old_out = xa_air_ra_pa_ref(live_out, bid);
        let out_same = xa_air_ra_iset_eq_p(old_out, new_out);
        let keep_in = (if al_truthy(out_same) { (!old_in.is_none()) } else { None });
        let new_in = if al_truthy(keep_in) {
            old_in
        } else {
            xa_air_ra_iset_union_diff(al_vec_ref(use_vec, bid), new_out, al_vec_ref(def_vec, bid))
        };
        let live_out1 = (if al_truthy(out_same) { live_out } else { xa_air_ra_pa_set(live_out, bid, new_out) });
        if (al_truthy(keep_in) || al_truthy(xa_air_ra_iset_eq_p(old_in, new_in))) {
            xa_air_ra_liv_wl_loop(q1, in_wl1, blks, nblks, use_vec, def_vec, param_vec, ec_vec, pv, live_in, live_out1, al_wrap((iters + 1)), max_iters)
        } else {
            let pr = xa_air_ra_liv_q_push_pv(pv, al_wrap((2 * nblks)), xa_air_ra_lp_start(pv, bid), al_vec_ref(pv, bid), q1, in_wl1);
            xa_air_ra_liv_wl_loop(head(pr), tail(pr), blks, nblks, use_vec, def_vec, param_vec, ec_vec, pv, xa_air_ra_pa_set(live_in, bid, new_in), live_out1, al_wrap((iters + 1)), max_iters)
        }
    }
}

/// Checks whether every vreg ID fits in `0..59`, enabling the fast 60-bit fixnum bitmask liveness path.
pub fn xa_air_ra_liv_vregs_bm_ok_p(vregs: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let vid = (al_vec_ref(vregs, i))[0];
        if (numberp(vid) && (vid >= 0) && (vid < 60)) {
            xa_air_ra_liv_vregs_bm_ok_p(vregs, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Accumulates upward-exposed uses into a 60-bit bitmask, returning `-1` on out-of-range vreg IDs.
pub fn xa_air_ra_liv_bm_scan_uses(opnds: Val, def_bm: Val, use_bm: Val) -> Val {
    if opnds.is_none() {
        use_bm
    } else if (use_bm < 0) {
        -1
    } else {
        let v = head(opnds)[1];
        if ((!numberp(v)) || (v < 0) || (v >= 60)) {
            -1
        } else {
            let bit = al_wrap((1 << (v & 63)));
            if ((def_bm & bit) == 0) {
                xa_air_ra_liv_bm_scan_uses(tail(opnds), def_bm, (use_bm | bit))
            } else {
                xa_air_ra_liv_bm_scan_uses(tail(opnds), def_bm, use_bm)
            }
        }
    }
}

/// Accumulates block definitions into a 60-bit bitmask, returning `-1` on out-of-range vreg IDs.
pub fn xa_air_ra_liv_bm_scan_defs(opnds: Val, def_bm: Val) -> Val {
    if opnds.is_none() {
        def_bm
    } else {
        let v = head(opnds)[1];
        if ((!numberp(v)) || (v < 0) || (v >= 60)) {
            -1
        } else {
            xa_air_ra_liv_bm_scan_defs(tail(opnds), (def_bm | al_wrap((1 << (v & 63)))))
        }
    }
}

/// Scans one block's instructions into `(use-bm def-bm has-arena)` bitmasks, returning `nil` if any vreg ID >= 60.
pub fn xa_air_ra_liv_bm_blk_ud_insts(minsts: Val, i: Val, n: Val, use_bm: Val, def_bm: Val, has_a: Val) -> Val {
    if (i >= n) {
        vec![use_bm, def_bm, has_a]
    } else {
        let mi = al_vec_ref(minsts, i);
        let ha = (if al_truthy(has_a) { has_a } else { (!((mi[4] & 16) == 0)) });
        let ubm = xa_air_ra_liv_bm_scan_uses(mi[1], def_bm, use_bm);
        if (ubm < 0) {
            None
        } else {
            let dbm = xa_air_ra_liv_bm_scan_defs(mi[2], def_bm);
            if (dbm < 0) {
                None
            } else {
                xa_air_ra_liv_bm_blk_ud_insts(minsts, al_wrap((i + 1)), n, ubm, dbm, ha)
            }
        }
    }
}

/// Encodes outgoing edge-copy source vregs into a 60-bit bitmask for the fast liveness path.
pub fn xa_air_ra_liv_bm_ec_srcs(pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        acc
    } else {
        let v = tail(head(pairs));
        if ((!numberp(v)) || (v < 0) || (v >= 60)) {
            -1
        } else {
            xa_air_ra_liv_bm_ec_srcs(tail(pairs), (acc | al_wrap((1 << (v & 63)))))
        }
    }
}

/// Builds a per-successor association list of edge-copy source bitmasks (`(vec)` when the block has no edge copies),
/// returning `nil` if fallback to general sets is needed.
pub fn xa_air_ra_liv_bm_ec_map_loop(ecs: Val, ec_map: Val) -> Val {
    if ecs.is_none() {
        if ec_map.is_none() {
            vec![]
        } else {
            ec_map
        }
    } else {
        let e = head(ecs);
        let sbid = nth(0, e);
        let srcs = xa_air_ra_liv_bm_ec_srcs(nth(1, e), 0);
        if (srcs < 0) {
            None
        } else {
            let prev = (if vecp(ec_map) { None } else { xa_air_ra_alist_get_int(sbid, ec_map) });
            let merged = (if prev.is_none() { srcs } else { (prev | srcs) });
            xa_air_ra_liv_bm_ec_map_loop(tail(ecs), xa_air_ra_alist_put_int(sbid, merged, (if vecp(ec_map) { None } else { ec_map }), None))
        }
    }
}

/// Precomputes bitmask use/def/param/edge-copy tables and arena presence for small-vreg functions; returns
/// `(use-vec def-vec param-vec ec-vec has-arena)` or nil when an id needs the general solver.
pub fn xa_air_ra_liv_bm_precompute_loop(blks: Val, i: Val, nblks: Val, use_acc: Val, def_acc: Val, param_acc: Val, ec_acc: Val, has_a: Val) -> Val {
    if (i >= nblks) {
        vec![
            xa_air_list_to_vec(reverse(use_acc)),
            xa_air_list_to_vec(reverse(def_acc)),
            xa_air_list_to_vec(reverse(param_acc)),
            xa_air_list_to_vec(reverse(ec_acc)),
            has_a
        ]
    } else {
        let blk = al_vec_ref(blks, i);
        let minsts = blk[4];
        let ud = xa_air_ra_liv_bm_blk_ud_insts(minsts, 0, minsts.len(), 0, 0, has_a);
        if ud.is_none() {
            None
        } else {
            let p_bm = xa_air_ra_bm_from_list_loop(blk[3], 0);
            if (p_bm < 0) {
                None
            } else {
                let ec_map = xa_air_ra_liv_bm_ec_map_loop(blk[6], None);
                if ec_map.is_none() {
                    None
                } else {
                    xa_air_ra_liv_bm_precompute_loop(blks, al_wrap((i + 1)), nblks, cons(nth(0, ud), use_acc), cons(nth(1, ud), def_acc), cons(p_bm, param_acc), cons(ec_map, ec_acc), nth(2, ud))
                }
            }
        }
    }
}

/// Initial bitmask-solver state: `2W*n + n + W` zeros with the queued flags of `bs` set when `wl` is -1.
// local
// !unique: -> !i64-vec
fn xa_air_ra_liv_st_new(bs: Val, wl: Val, w: Val, n: Val) -> Vec<i64> {
    let st: Vec<i64> = vec![0; (al_wrap((al_wrap((al_wrap((al_wrap((2 * w)) * n)) + n)) + w))) as usize]; // !unique
    if (wl < 0) {
        xa_air_ra_liv_st_flags(bs, al_wrap((al_wrap((2 * w)) * n)), st)
    } else {
        st
    }
}

/// Sets the queued flags (base slot `base`) of the blocks of `bs`.
// local
// !unique: st: !i64-vec, -> !i64-vec
fn xa_air_ra_liv_st_flags(bs: Val, base: Val, st: Vec<i64>) -> Vec<i64> {
    if bs.is_none() {
        st
    } else {
        xa_air_ra_liv_st_flags(tail(bs), base, i64_vec_set(st, al_wrap((base + head(bs))), 1))
    }
}

/// Initial queued set `wl` of a bitmask solver: the fixnum mask of `bs` for at most 60 blocks, else -1 (flags in `st`).
pub fn xa_air_ra_liv_st_wl(bs: Val, nblks: Val) -> Val {
    if (nblks <= 60) {
        let b0 = xa_air_ra_bm_from_list_loop(bs, 0);
        if (b0 < 0) {
            -1
        } else {
            b0
        }
    } else {
        -1
    }
}

/// 60-bit live-out of a block: ORs `(live-in(S) & ~params(S)) | ec-srcs(B->S)` over its successors `succs` into the
/// scratch slot `st[3n]`.
// local
// !unique: st: !i64-vec, -> !i64-vec
fn xa_air_ra_liv_bm_out(succs: Val, n: Val, param_vec: Val, ec_map: Val, acc: Val, st: Vec<i64>) -> Vec<i64> {
    if succs.is_none() {
        i64_vec_set(st, al_wrap((3 * n)), acc)
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < n)) {
            let ec0 = (if vecp(ec_map) { None } else { xa_air_ra_alist_get_int(s, ec_map) });
            let edge_live = (xa_air_ra_bm_andnot(al_vec_ref(st, s), al_vec_ref(param_vec, s)) | (if ec0.is_none() { 0 } else { ec0 }));
            xa_air_ra_liv_bm_out(tail(succs), n, param_vec, ec_map, (acc | edge_live), st)
        } else {
            xa_air_ra_liv_bm_out(tail(succs), n, param_vec, ec_map, acc, st)
        }
    }
}

/// 60-bit worklist (see the section comment): one state read per successor and at most two writes per work item.
// local
// !unique: st: !i64-vec
fn xa_air_ra_liv_bm_wl_loop(q: Val, wl: Val, k: Val, e: Val, blks: Val, n: Val, use_vec: Val, def_vec: Val, param_vec: Val, ec_vec: Val, pv: Val, st: Vec<i64>, iters: Val, max_iters: Val) -> Val {
    if (k < e) {
        let b = al_vec_ref(pv, al_wrap((al_wrap((2 * n)) + k)));
        if (wl >= 0) {
            let bit = al_wrap((1 << (b & 63)));
            if ((wl & bit) == 0) {
                xa_air_ra_liv_bm_wl_loop(xa_air_ra_q_push(b, q), (wl | bit), al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
            } else {
                xa_air_ra_liv_bm_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
            }
        } else if (al_vec_ref(st, al_wrap((al_wrap((2 * n)) + b))) == 0) {
            xa_air_ra_liv_bm_wl_loop(xa_air_ra_q_push(b, q), wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, i64_vec_set(st, al_wrap((al_wrap((2 * n)) + b)), 1), iters, max_iters)
        } else {
            xa_air_ra_liv_bm_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
        }
    } else if al_truthy(xa_air_ra_q_empty_p(q)) {
        vec![st, iters, None]
    } else if ((max_iters > 0) && (iters >= max_iters)) {
        vec![st, iters, true]
    } else {
        let pop = xa_air_ra_q_pop(q);
        let bid = head(pop);
        let q1 = tail(pop);
        let st1: Vec<i64> = (if (wl < 0) { i64_vec_set(st, al_wrap((al_wrap((2 * n)) + bid)), 0) } else { st }); // !unique
        let st2: Vec<i64> = xa_air_ra_liv_bm_out((al_vec_ref(blks, bid))[5], n, param_vec, al_vec_ref(ec_vec, bid), 0, st1); // !unique
        let new_out = al_vec_ref(st2, al_wrap((3 * n)));
        let new_in = (al_vec_ref(use_vec, bid) | xa_air_ra_bm_andnot(new_out, al_vec_ref(def_vec, bid)));
        let same_in = (new_in == al_vec_ref(st2, bid));
        let st3: Vec<i64> = if (al_truthy(same_in) && (new_out == al_vec_ref(st2, al_wrap((n + bid))))) {
            st2
        } else {
            i64_vec_set(i64_vec_set(st2, bid, new_in), al_wrap((n + bid)), new_out)
        }; // !unique
        let wl1 = (if (wl < 0) { wl } else { xa_air_ra_bm_andnot(wl, al_wrap((1 << (bid & 63)))) });
        if al_truthy(same_in) {
            xa_air_ra_liv_bm_wl_loop(q1, wl1, 0, 0, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st3, al_wrap((iters + 1)), max_iters)
        } else {
            xa_air_ra_liv_bm_wl_loop(q1, wl1, xa_air_ra_lp_start(pv, bid), al_vec_ref(pv, bid), blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st3, al_wrap((iters + 1)), max_iters)
        }
    }
}

/// Decodes the live-in and live-out masks of blocks [i, n) of a 60-bit solver state `st` in one pass.
pub fn xa_air_ra_liv_bm_decode(i: Val, n: Val, st: Val, ins: Val, outs: Val) -> Val {
    if (i >= n) {
        cons(xa_air_list_to_vec(reverse(ins)), xa_air_list_to_vec(reverse(outs)))
    } else {
        xa_air_ra_liv_bm_decode(al_wrap((i + 1)), n, st, cons(xa_air_ra_bm_to_list(al_vec_ref(st, i)), ins), cons(xa_air_ra_bm_to_list(al_vec_ref(st, al_wrap((n + i)))), outs))
    }
}

/// General unbounded-vreg backward liveness solver using sorted integer sets and a bounded FIFO worklist.
pub fn xa_air_ra_liveness_general(mfn: Val, order: Val, max_iters: Val) -> Val {
    let blks = mfn[3];
    let nblks = blks.len();
    let vregs = mfn[2];
    let nv = vregs.len();
    let lim = if ((nv <= 1024) && al_truthy(xa_air_ra_liv_vregs_lim_ok_p(vregs, 0, nv, nv))) {
        nv
    } else {
        0
    };
    let pre = xa_air_ra_liv_precompute_loop(blks, 0, nblks, lim, None, None, None, None);
    let init_front = reverse(order);
    let eff_max = (if (numberp(max_iters) && (max_iters > 0)) { max_iters } else { al_wrap((nblks * 32)) });
    let res = xa_air_ra_liv_wl_loop(cons(init_front, None), xa_air_ra_liv_wl_init(init_front, nblks), blks, nblks, nth(0, pre), nth(1, pre), nth(2, pre), nth(3, pre), xa_air_ra_liv_preds_pv(blks, nblks), xa_air_ra_pa_new(nblks), xa_air_ra_pa_new(nblks), 0, eff_max);
    vec![
        xa_air_ra_pa_to_vec(nth(0, res), 0, nblks, None),
        xa_air_ra_pa_to_vec(nth(1, res), 0, nblks, None),
        nth(2, res),
        nth(3, res),
        true
    ]
}

/// Checks whether all vregs carry valid IDs in `0..lim-1` so a fixed-width bitmask liveness solver applies.
pub fn xa_air_ra_liv_vregs_lim_ok_p(vregs: Val, i: Val, n: Val, lim: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let vid = (al_vec_ref(vregs, i))[0];
        if (numberp(vid) && (vid >= 0) && (vid < lim)) {
            xa_air_ra_liv_vregs_lim_ok_p(vregs, al_wrap((i + 1)), n, lim)
        } else {
            None
        }
    }
}

/// 2-word (120-bit) bitmask liveness helpers for functions with 61..120 vregs.
/// Scans instruction use operands into a 2-word `(lo . hi)` use bitmask, skipping vregs already defined in the block.
pub fn xa_air_ra_liv_bm2_scan_uses(opnds: Val, d0: Val, d1: Val, u0: Val, u1: Val) -> Val {
    if opnds.is_none() {
        cons(u0, u1)
    } else {
        let v = head(opnds)[1];
        if ((!numberp(v)) || (v < 0) || (v >= 120)) {
            None
        } else if (v < 60) {
            let bit = al_wrap((1 << (v & 63)));
            xa_air_ra_liv_bm2_scan_uses(tail(opnds), d0, d1, (if ((d0 & bit) == 0) { (u0 | bit) } else { u0 }), u1)
        } else {
            let bit = al_wrap((1 << (al_wrap((v - 60)) & 63)));
            xa_air_ra_liv_bm2_scan_uses(tail(opnds), d0, d1, u0, (if ((d1 & bit) == 0) { (u1 | bit) } else { u1 }))
        }
    }
}

/// Scans instruction def operands into a 2-word `(lo . hi)` def bitmask.
pub fn xa_air_ra_liv_bm2_scan_defs(opnds: Val, d0: Val, d1: Val) -> Val {
    if opnds.is_none() {
        cons(d0, d1)
    } else {
        let v = head(opnds)[1];
        if ((!numberp(v)) || (v < 0) || (v >= 120)) {
            None
        } else if (v < 60) {
            xa_air_ra_liv_bm2_scan_defs(tail(opnds), (d0 | al_wrap((1 << (v & 63)))), d1)
        } else {
            xa_air_ra_liv_bm2_scan_defs(tail(opnds), d0, (d1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))))
        }
    }
}

/// Computes 2-word `(use-pair def-pair has-arena)` for one block's instructions.
pub fn xa_air_ra_liv_bm2_blk_ud(minsts: Val, i: Val, n: Val, u0: Val, u1: Val, d0: Val, d1: Val, has_a: Val) -> Val {
    if (i >= n) {
        vec![cons(u0, u1), cons(d0, d1), has_a]
    } else {
        let mi = al_vec_ref(minsts, i);
        let ha = (if al_truthy(has_a) { has_a } else { (!((mi[4] & 16) == 0)) });
        let ur = xa_air_ra_liv_bm2_scan_uses(mi[1], d0, d1, u0, u1);
        if ur.is_none() {
            None
        } else {
            let dr = xa_air_ra_liv_bm2_scan_defs(mi[2], d0, d1);
            if dr.is_none() {
                None
            } else {
                xa_air_ra_liv_bm2_blk_ud(minsts, al_wrap((i + 1)), n, head(ur), tail(ur), head(dr), tail(dr), ha)
            }
        }
    }
}

/// Encodes a list of vreg IDs in `0..119` into a 2-word `(lo . hi)` bitmask, or nil on out-of-range.
pub fn xa_air_ra_bm2_from_list(xs: Val, w0: Val, w1: Val) -> Val {
    if xs.is_none() {
        cons(w0, w1)
    } else {
        let v = head(xs);
        if ((!numberp(v)) || (v < 0) || (v >= 120)) {
            None
        } else if (v < 60) {
            xa_air_ra_bm2_from_list(tail(xs), (w0 | al_wrap((1 << (v & 63)))), w1)
        } else {
            xa_air_ra_bm2_from_list(tail(xs), w0, (w1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))))
        }
    }
}

/// Encodes edge-copy source vreg IDs in `0..119` into a 2-word `(lo . hi)` bitmask, or nil on out-of-range.
pub fn xa_air_ra_liv_bm2_ec_srcs(pairs: Val, w0: Val, w1: Val) -> Val {
    if pairs.is_none() {
        cons(w0, w1)
    } else {
        let v = tail(head(pairs));
        if ((!numberp(v)) || (v < 0) || (v >= 120)) {
            None
        } else if (v < 60) {
            xa_air_ra_liv_bm2_ec_srcs(tail(pairs), (w0 | al_wrap((1 << (v & 63)))), w1)
        } else {
            xa_air_ra_liv_bm2_ec_srcs(tail(pairs), w0, (w1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))))
        }
    }
}

/// Builds a per-successor assoc list of 2-word edge-copy source bitmasks, or nil if out-of-range.
pub fn xa_air_ra_liv_bm2_ec_map(ecs: Val, ec_map: Val) -> Val {
    if ecs.is_none() {
        if ec_map.is_none() {
            vec![]
        } else {
            ec_map
        }
    } else {
        let e = head(ecs);
        let sbid = nth(0, e);
        let srcs = xa_air_ra_liv_bm2_ec_srcs(nth(1, e), 0, 0);
        if srcs.is_none() {
            None
        } else {
            let prev = (if vecp(ec_map) { None } else { xa_air_ra_alist_get_int(sbid, ec_map) });
            let merged = (if prev.is_none() { srcs } else { cons((head(prev) | head(srcs)), (tail(prev) | tail(srcs))) });
            xa_air_ra_liv_bm2_ec_map(tail(ecs), xa_air_ra_alist_put_int(sbid, merged, (if vecp(ec_map) { None } else { ec_map }), None))
        }
    }
}

/// Precomputes 2-word bitmask tables and arena presence across all blocks; returns
/// `(use-vec def-vec param-vec ec-vec has-arena)` or nil.
pub fn xa_air_ra_liv_bm2_precompute(blks: Val, i: Val, nblks: Val, use_acc: Val, def_acc: Val, param_acc: Val, ec_acc: Val, has_a: Val) -> Val {
    if (i >= nblks) {
        vec![
            xa_air_list_to_vec(reverse(use_acc)),
            xa_air_list_to_vec(reverse(def_acc)),
            xa_air_list_to_vec(reverse(param_acc)),
            xa_air_list_to_vec(reverse(ec_acc)),
            has_a
        ]
    } else {
        let blk = al_vec_ref(blks, i);
        let minsts = blk[4];
        let ud = xa_air_ra_liv_bm2_blk_ud(minsts, 0, minsts.len(), 0, 0, 0, 0, has_a);
        if ud.is_none() {
            None
        } else {
            let p_bm = xa_air_ra_bm2_from_list(blk[3], 0, 0);
            if p_bm.is_none() {
                None
            } else {
                let ec_map = xa_air_ra_liv_bm2_ec_map(blk[6], None);
                if ec_map.is_none() {
                    None
                } else {
                    xa_air_ra_liv_bm2_precompute(blks, al_wrap((i + 1)), nblks, cons(nth(0, ud), use_acc), cons(nth(1, ud), def_acc), cons(p_bm, param_acc), cons(ec_map, ec_acc), nth(2, ud))
                }
            }
        }
    }
}

/// 120-bit live-out of a block over its successors `succs` (live-in words `st[2s]`, `st[2s+1]`) into the scratch
/// slots `st[5n]`, `st[5n+1]`.
// local
// !unique: st: !i64-vec, -> !i64-vec
fn xa_air_ra_liv_bm2_out(succs: Val, n: Val, param_vec: Val, ec_map: Val, a0: Val, a1: Val, st: Vec<i64>) -> Vec<i64> {
    if succs.is_none() {
        i64_vec_set(i64_vec_set(st, al_wrap((5 * n)), a0), al_wrap((al_wrap((5 * n)) + 1)), a1)
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < n)) {
            let sp = al_vec_ref(param_vec, s);
            let ec = (if vecp(ec_map) { None } else { xa_air_ra_alist_get_int(s, ec_map) });
            let e0 = (xa_air_ra_bm_andnot(al_vec_ref(st, al_wrap((2 * s))), head(sp)) | (if ec.is_none() { 0 } else { head(ec) }));
            let e1 = (xa_air_ra_bm_andnot(al_vec_ref(st, al_wrap((al_wrap((2 * s)) + 1))), tail(sp)) | (if ec.is_none() { 0 } else { tail(ec) }));
            xa_air_ra_liv_bm2_out(tail(succs), n, param_vec, ec_map, (a0 | e0), (a1 | e1), st)
        } else {
            xa_air_ra_liv_bm2_out(tail(succs), n, param_vec, ec_map, a0, a1, st)
        }
    }
}

/// 120-bit worklist (see the bitmask solver section comment, W = 2).
// local
// !unique: st: !i64-vec
fn xa_air_ra_liv_bm2_wl_loop(q: Val, wl: Val, k: Val, e: Val, blks: Val, n: Val, use_vec: Val, def_vec: Val, param_vec: Val, ec_vec: Val, pv: Val, st: Vec<i64>, iters: Val, max_iters: Val) -> Val {
    if (k < e) {
        let b = al_vec_ref(pv, al_wrap((al_wrap((2 * n)) + k)));
        if (wl >= 0) {
            let bit = al_wrap((1 << (b & 63)));
            if ((wl & bit) == 0) {
                xa_air_ra_liv_bm2_wl_loop(xa_air_ra_q_push(b, q), (wl | bit), al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
            } else {
                xa_air_ra_liv_bm2_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
            }
        } else if (al_vec_ref(st, al_wrap((al_wrap((4 * n)) + b))) == 0) {
            xa_air_ra_liv_bm2_wl_loop(xa_air_ra_q_push(b, q), wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, i64_vec_set(st, al_wrap((al_wrap((4 * n)) + b)), 1), iters, max_iters)
        } else {
            xa_air_ra_liv_bm2_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
        }
    } else if al_truthy(xa_air_ra_q_empty_p(q)) {
        vec![st, iters, None]
    } else if ((max_iters > 0) && (iters >= max_iters)) {
        vec![st, iters, true]
    } else {
        let pop = xa_air_ra_q_pop(q);
        let bid = head(pop);
        let q1 = tail(pop);
        let st1: Vec<i64> = (if (wl < 0) { i64_vec_set(st, al_wrap((al_wrap((4 * n)) + bid)), 0) } else { st }); // !unique
        let st2: Vec<i64> = xa_air_ra_liv_bm2_out((al_vec_ref(blks, bid))[5], n, param_vec, al_vec_ref(ec_vec, bid), 0, 0, st1); // !unique
        let no0 = al_vec_ref(st2, al_wrap((5 * n)));
        let no1 = al_vec_ref(st2, al_wrap((al_wrap((5 * n)) + 1)));
        let uv = al_vec_ref(use_vec, bid);
        let dv = al_vec_ref(def_vec, bid);
        let ni0 = (head(uv) | xa_air_ra_bm_andnot(no0, head(dv)));
        let ni1 = (tail(uv) | xa_air_ra_bm_andnot(no1, tail(dv)));
        let ib = al_wrap((2 * bid));
        let ob = al_wrap((al_wrap((2 * n)) + ib));
        let in_same = ((ni0 == al_vec_ref(st2, ib)) && (ni1 == al_vec_ref(st2, al_wrap((ib + 1)))));
        let out_same = ((no0 == al_vec_ref(st2, ob)) && (no1 == al_vec_ref(st2, al_wrap((ob + 1)))));
        let st3: Vec<i64> = if al_truthy(out_same) {
            st2
        } else {
            i64_vec_set(i64_vec_set(st2, ob, no0), al_wrap((ob + 1)), no1)
        }; // !unique
        let st4: Vec<i64> = if al_truthy(in_same) {
            st3
        } else {
            i64_vec_set(i64_vec_set(st3, ib, ni0), al_wrap((ib + 1)), ni1)
        }; // !unique
        let wl1 = (if (wl < 0) { wl } else { xa_air_ra_bm_andnot(wl, al_wrap((1 << (bid & 63)))) });
        if al_truthy(in_same) {
            xa_air_ra_liv_bm2_wl_loop(q1, wl1, 0, 0, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st4, al_wrap((iters + 1)), max_iters)
        } else {
            xa_air_ra_liv_bm2_wl_loop(q1, wl1, xa_air_ra_lp_start(pv, bid), al_vec_ref(pv, bid), blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st4, al_wrap((iters + 1)), max_iters)
        }
    }
}

/// Decodes the 2-word sets of blocks [i, n) at word base `base` of a 120-bit solver state `st` into canonical
/// ascending integer-set lists (a block vector).
pub fn xa_air_ra_liv_bm2_decode(st: Val, base: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let k = al_wrap((base + al_wrap((2 * i))));
        xa_air_ra_liv_bm2_decode(st, base, al_wrap((i + 1)), n, cons(
            reverse(xa_air_ra_bm_to_list_rev(al_vec_ref(st, al_wrap((k + 1))), 60, xa_air_ra_bm_to_list_rev(al_vec_ref(st, k), 0, None))),
            acc
        ))
    }
}

/// 4-word (240-bit) bitmask liveness helpers for functions with 121..240 vregs (zero inner loops).
/// Scans use operands into a 4-word `(vec u0 u1 u2 u3)` bitmask, skipping vregs already defined in the block.
pub fn xa_air_ra_liv_bm4_scan_uses(opnds: Val, d0: Val, d1: Val, d2: Val, d3: Val, u0: Val, u1: Val, u2: Val, u3: Val) -> Val {
    if opnds.is_none() {
        vec![u0, u1, u2, u3]
    } else {
        let v = head(opnds)[1];
        if ((!numberp(v)) || (v < 0) || (v >= 240)) {
            None
        } else if (v < 120) {
            if (v < 60) {
                let bit = al_wrap((1 << (v & 63)));
                xa_air_ra_liv_bm4_scan_uses(tail(opnds), d0, d1, d2, d3, (if ((d0 & bit) == 0) { (u0 | bit) } else { u0 }), u1, u2, u3)
            } else {
                let bit = al_wrap((1 << (al_wrap((v - 60)) & 63)));
                xa_air_ra_liv_bm4_scan_uses(tail(opnds), d0, d1, d2, d3, u0, (if ((d1 & bit) == 0) { (u1 | bit) } else { u1 }), u2, u3)
            }
        } else if (v < 180) {
            let bit = al_wrap((1 << (al_wrap((v - 120)) & 63)));
            xa_air_ra_liv_bm4_scan_uses(tail(opnds), d0, d1, d2, d3, u0, u1, (if ((d2 & bit) == 0) { (u2 | bit) } else { u2 }), u3)
        } else {
            let bit = al_wrap((1 << (al_wrap((v - 180)) & 63)));
            xa_air_ra_liv_bm4_scan_uses(tail(opnds), d0, d1, d2, d3, u0, u1, u2, (if ((d3 & bit) == 0) { (u3 | bit) } else { u3 }))
        }
    }
}

/// Scans def operands into a 4-word `(vec d0 d1 d2 d3)` bitmask.
pub fn xa_air_ra_liv_bm4_scan_defs(opnds: Val, d0: Val, d1: Val, d2: Val, d3: Val) -> Val {
    if opnds.is_none() {
        vec![d0, d1, d2, d3]
    } else {
        let v = head(opnds)[1];
        if ((!numberp(v)) || (v < 0) || (v >= 240)) {
            None
        } else if (v < 120) {
            if (v < 60) {
                xa_air_ra_liv_bm4_scan_defs(tail(opnds), (d0 | al_wrap((1 << (v & 63)))), d1, d2, d3)
            } else {
                xa_air_ra_liv_bm4_scan_defs(tail(opnds), d0, (d1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))), d2, d3)
            }
        } else if (v < 180) {
            xa_air_ra_liv_bm4_scan_defs(tail(opnds), d0, d1, (d2 | al_wrap((1 << (al_wrap((v - 120)) & 63)))), d3)
        } else {
            xa_air_ra_liv_bm4_scan_defs(tail(opnds), d0, d1, d2, (d3 | al_wrap((1 << (al_wrap((v - 180)) & 63)))))
        }
    }
}

/// Computes 4-word `(use-vec def-vec has-arena)` for one block's instructions.
pub fn xa_air_ra_liv_bm4_blk_ud(minsts: Val, i: Val, n: Val, u0: Val, u1: Val, u2: Val, u3: Val, d0: Val, d1: Val, d2: Val, d3: Val, has_a: Val) -> Val {
    if (i >= n) {
        vec![vec![u0, u1, u2, u3], vec![d0, d1, d2, d3], has_a]
    } else {
        let mi = al_vec_ref(minsts, i);
        let ha = (if al_truthy(has_a) { has_a } else { (!((mi[4] & 16) == 0)) });
        let ur = xa_air_ra_liv_bm4_scan_uses(mi[1], d0, d1, d2, d3, u0, u1, u2, u3);
        if ur.is_none() {
            None
        } else {
            let dr = xa_air_ra_liv_bm4_scan_defs(mi[2], d0, d1, d2, d3);
            if dr.is_none() {
                None
            } else {
                xa_air_ra_liv_bm4_blk_ud(minsts, al_wrap((i + 1)), n, ur[0], ur[1], ur[2], ur[3], dr[0], dr[1], dr[2], dr[3], ha)
            }
        }
    }
}

/// Encodes integer IDs in `0..239` into a 4-word vector bitmask, or nil on out-of-range.
pub fn xa_air_ra_bm4_from_list(xs: Val, w0: Val, w1: Val, w2: Val, w3: Val) -> Val {
    if xs.is_none() {
        vec![w0, w1, w2, w3]
    } else {
        let v = head(xs);
        if ((!numberp(v)) || (v < 0) || (v >= 240)) {
            None
        } else if (v < 120) {
            if (v < 60) {
                xa_air_ra_bm4_from_list(tail(xs), (w0 | al_wrap((1 << (v & 63)))), w1, w2, w3)
            } else {
                xa_air_ra_bm4_from_list(tail(xs), w0, (w1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))), w2, w3)
            }
        } else if (v < 180) {
            xa_air_ra_bm4_from_list(tail(xs), w0, w1, (w2 | al_wrap((1 << (al_wrap((v - 120)) & 63)))), w3)
        } else {
            xa_air_ra_bm4_from_list(tail(xs), w0, w1, w2, (w3 | al_wrap((1 << (al_wrap((v - 180)) & 63)))))
        }
    }
}

/// Encodes edge-copy source vreg IDs in `0..239` into a 4-word vector bitmask, or nil on out-of-range.
pub fn xa_air_ra_liv_bm4_ec_srcs(pairs: Val, w0: Val, w1: Val, w2: Val, w3: Val) -> Val {
    if pairs.is_none() {
        vec![w0, w1, w2, w3]
    } else {
        let v = tail(head(pairs));
        if ((!numberp(v)) || (v < 0) || (v >= 240)) {
            None
        } else if (v < 120) {
            if (v < 60) {
                xa_air_ra_liv_bm4_ec_srcs(tail(pairs), (w0 | al_wrap((1 << (v & 63)))), w1, w2, w3)
            } else {
                xa_air_ra_liv_bm4_ec_srcs(tail(pairs), w0, (w1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))), w2, w3)
            }
        } else if (v < 180) {
            xa_air_ra_liv_bm4_ec_srcs(tail(pairs), w0, w1, (w2 | al_wrap((1 << (al_wrap((v - 120)) & 63)))), w3)
        } else {
            xa_air_ra_liv_bm4_ec_srcs(tail(pairs), w0, w1, w2, (w3 | al_wrap((1 << (al_wrap((v - 180)) & 63)))))
        }
    }
}

/// Builds a per-successor assoc list of 4-word edge-copy source bitmasks, or nil if out-of-range.
pub fn xa_air_ra_liv_bm4_ec_map(ecs: Val, ec_map: Val) -> Val {
    if ecs.is_none() {
        if ec_map.is_none() {
            vec![]
        } else {
            ec_map
        }
    } else {
        let e = head(ecs);
        let sbid = nth(0, e);
        let srcs = xa_air_ra_liv_bm4_ec_srcs(nth(1, e), 0, 0, 0, 0);
        if srcs.is_none() {
            None
        } else {
            let prev = (if vecp(ec_map) { None } else { xa_air_ra_alist_get_int(sbid, ec_map) });
            let merged = if prev.is_none() {
                srcs
            } else {
                vec![(prev[0] | srcs[0]), (prev[1] | srcs[1]), (prev[2] | srcs[2]), (prev[3] | srcs[3])]
            };
            xa_air_ra_liv_bm4_ec_map(tail(ecs), xa_air_ra_alist_put_int(sbid, merged, (if vecp(ec_map) { None } else { ec_map }), None))
        }
    }
}

/// Precomputes 4-word bitmask tables and arena presence across all blocks; returns
/// `(use-vec def-vec param-vec ec-vec has-arena)` or nil.
pub fn xa_air_ra_liv_bm4_precompute(blks: Val, i: Val, nblks: Val, use_acc: Val, def_acc: Val, param_acc: Val, ec_acc: Val, has_a: Val) -> Val {
    if (i >= nblks) {
        vec![
            xa_air_list_to_vec(reverse(use_acc)),
            xa_air_list_to_vec(reverse(def_acc)),
            xa_air_list_to_vec(reverse(param_acc)),
            xa_air_list_to_vec(reverse(ec_acc)),
            has_a
        ]
    } else {
        let blk = al_vec_ref(blks, i);
        let minsts = blk[4];
        let ud = xa_air_ra_liv_bm4_blk_ud(minsts, 0, minsts.len(), 0, 0, 0, 0, 0, 0, 0, 0, has_a);
        if ud.is_none() {
            None
        } else {
            let p_bm = xa_air_ra_bm4_from_list(blk[3], 0, 0, 0, 0);
            if p_bm.is_none() {
                None
            } else {
                let ec_map = xa_air_ra_liv_bm4_ec_map(blk[6], None);
                if ec_map.is_none() {
                    None
                } else {
                    xa_air_ra_liv_bm4_precompute(blks, al_wrap((i + 1)), nblks, cons(nth(0, ud), use_acc), cons(nth(1, ud), def_acc), cons(p_bm, param_acc), cons(ec_map, ec_acc), nth(2, ud))
                }
            }
        }
    }
}

/// 240-bit live-out of a block over its successors `succs` (live-in words `st[4s..4s+3]`) into the scratch slots
/// `st[9n..9n+3]`.
// local
// !unique: st: !i64-vec, -> !i64-vec
fn xa_air_ra_liv_bm4_out(succs: Val, n: Val, param_vec: Val, ec_map: Val, a0: Val, a1: Val, a2: Val, a3: Val, st: Vec<i64>) -> Vec<i64> {
    if succs.is_none() {
        let x = al_wrap((9 * n));
        i64_vec_set(
            i64_vec_set(i64_vec_set(i64_vec_set(st, x, a0), al_wrap((x + 1)), a1), al_wrap((x + 2)), a2),
            al_wrap((x + 3)),
            a3
        )
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < n)) {
            let sp = al_vec_ref(param_vec, s);
            let ec = (if vecp(ec_map) { None } else { xa_air_ra_alist_get_int(s, ec_map) });
            let b = al_wrap((4 * s));
            let e0 = (xa_air_ra_bm_andnot(al_vec_ref(st, b), sp[0]) | (if ec.is_none() { 0 } else { ec[0] }));
            let e1 = (xa_air_ra_bm_andnot(al_vec_ref(st, al_wrap((b + 1))), sp[1]) | (if ec.is_none() { 0 } else { ec[1] }));
            let e2 = (xa_air_ra_bm_andnot(al_vec_ref(st, al_wrap((b + 2))), sp[2]) | (if ec.is_none() { 0 } else { ec[2] }));
            let e3 = (xa_air_ra_bm_andnot(al_vec_ref(st, al_wrap((b + 3))), sp[3]) | (if ec.is_none() { 0 } else { ec[3] }));
            xa_air_ra_liv_bm4_out(tail(succs), n, param_vec, ec_map, (a0 | e0), (a1 | e1), (a2 | e2), (a3 | e3), st)
        } else {
            xa_air_ra_liv_bm4_out(tail(succs), n, param_vec, ec_map, a0, a1, a2, a3, st)
        }
    }
}

/// 240-bit worklist (see the bitmask solver section comment, W = 4).
// local
// !unique: st: !i64-vec
fn xa_air_ra_liv_bm4_wl_loop(q: Val, wl: Val, k: Val, e: Val, blks: Val, n: Val, use_vec: Val, def_vec: Val, param_vec: Val, ec_vec: Val, pv: Val, st: Vec<i64>, iters: Val, max_iters: Val) -> Val {
    if (k < e) {
        let b = al_vec_ref(pv, al_wrap((al_wrap((2 * n)) + k)));
        if (wl >= 0) {
            let bit = al_wrap((1 << (b & 63)));
            if ((wl & bit) == 0) {
                xa_air_ra_liv_bm4_wl_loop(xa_air_ra_q_push(b, q), (wl | bit), al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
            } else {
                xa_air_ra_liv_bm4_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
            }
        } else if (al_vec_ref(st, al_wrap((al_wrap((8 * n)) + b))) == 0) {
            xa_air_ra_liv_bm4_wl_loop(xa_air_ra_q_push(b, q), wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, i64_vec_set(st, al_wrap((al_wrap((8 * n)) + b)), 1), iters, max_iters)
        } else {
            xa_air_ra_liv_bm4_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
        }
    } else if al_truthy(xa_air_ra_q_empty_p(q)) {
        vec![st, iters, None]
    } else if ((max_iters > 0) && (iters >= max_iters)) {
        vec![st, iters, true]
    } else {
        let pop = xa_air_ra_q_pop(q);
        let bid = head(pop);
        let q1 = tail(pop);
        let st1: Vec<i64> = (if (wl < 0) { i64_vec_set(st, al_wrap((al_wrap((8 * n)) + bid)), 0) } else { st }); // !unique
        let st2: Vec<i64> = xa_air_ra_liv_bm4_out((al_vec_ref(blks, bid))[5], n, param_vec, al_vec_ref(ec_vec, bid), 0, 0, 0, 0, st1); // !unique
        let x = al_wrap((9 * n));
        let no0 = al_vec_ref(st2, x);
        let no1 = al_vec_ref(st2, al_wrap((x + 1)));
        let no2 = al_vec_ref(st2, al_wrap((x + 2)));
        let no3 = al_vec_ref(st2, al_wrap((x + 3)));
        let uv = al_vec_ref(use_vec, bid);
        let dv = al_vec_ref(def_vec, bid);
        let ni0 = (uv[0] | xa_air_ra_bm_andnot(no0, dv[0]));
        let ni1 = (uv[1] | xa_air_ra_bm_andnot(no1, dv[1]));
        let ni2 = (uv[2] | xa_air_ra_bm_andnot(no2, dv[2]));
        let ni3 = (uv[3] | xa_air_ra_bm_andnot(no3, dv[3]));
        let ib = al_wrap((4 * bid));
        let ob = al_wrap((al_wrap((4 * n)) + ib));
        let in_same = (
            (ni0 == al_vec_ref(st2, ib)) &&
            (
                (ni1 == al_vec_ref(st2, al_wrap((ib + 1)))) &&
                ((ni2 == al_vec_ref(st2, al_wrap((ib + 2)))) && (ni3 == al_vec_ref(st2, al_wrap((ib + 3)))))
            )
        );
        let out_same = (
            (no0 == al_vec_ref(st2, ob)) &&
            (
                (no1 == al_vec_ref(st2, al_wrap((ob + 1)))) &&
                ((no2 == al_vec_ref(st2, al_wrap((ob + 2)))) && (no3 == al_vec_ref(st2, al_wrap((ob + 3)))))
            )
        );
        let st3: Vec<i64> = if al_truthy(out_same) {
            st2
        } else {
            i64_vec_set(
                i64_vec_set(i64_vec_set(i64_vec_set(st2, ob, no0), al_wrap((ob + 1)), no1), al_wrap((ob + 2)), no2),
                al_wrap((ob + 3)),
                no3
            )
        }; // !unique
        let st4: Vec<i64> = if al_truthy(in_same) {
            st3
        } else {
            i64_vec_set(
                i64_vec_set(i64_vec_set(i64_vec_set(st3, ib, ni0), al_wrap((ib + 1)), ni1), al_wrap((ib + 2)), ni2),
                al_wrap((ib + 3)),
                ni3
            )
        }; // !unique
        let wl1 = (if (wl < 0) { wl } else { xa_air_ra_bm_andnot(wl, al_wrap((1 << (bid & 63)))) });
        if al_truthy(in_same) {
            xa_air_ra_liv_bm4_wl_loop(q1, wl1, 0, 0, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st4, al_wrap((iters + 1)), max_iters)
        } else {
            xa_air_ra_liv_bm4_wl_loop(q1, wl1, xa_air_ra_lp_start(pv, bid), al_vec_ref(pv, bid), blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st4, al_wrap((iters + 1)), max_iters)
        }
    }
}

/// Decodes the 4-word sets of blocks [i, n) at word base `base` of a 240-bit solver state `st` into canonical
/// ascending integer-set lists (a block vector).
pub fn xa_air_ra_liv_bm4_decode(st: Val, base: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let k = al_wrap((base + al_wrap((4 * i))));
        xa_air_ra_liv_bm4_decode(st, base, al_wrap((i + 1)), n, cons(
            reverse(xa_air_ra_bm_to_list_rev(al_vec_ref(st, al_wrap((k + 3))), 180, xa_air_ra_bm_to_list_rev(al_vec_ref(st, al_wrap((k + 2))), 120, xa_air_ra_bm_to_list_rev(al_vec_ref(st, al_wrap((k + 1))), 60, xa_air_ra_bm_to_list_rev(al_vec_ref(st, k), 0, None))))),
            acc
        ))
    }
}

/// General-solver liveness of `mfn` reporting the arena presence `has-a` found by a bitmask precompute (the fallback of
/// the bitmask solvers for functions whose state vector would exceed the in-place size cap).
pub fn xa_air_ra_liveness_general_ha(mfn: Val, order: Val, max_iters: Val, has_a: Val) -> Val {
    let g = xa_air_ra_liveness_general(mfn, order, max_iters);
    vec![nth(0, g), nth(1, g), nth(2, g), nth(3, g), has_a]
}

/// Top-level liveness entry point dispatching to 60-bit, 120-bit, or 240-bit bitmask solvers before falling back
/// to sorted integer sets; returns `(live-in live-out iters truncated-p has-arena-p)`. A bitmask solver keeps its
/// in-place state vector within 4000 slots (larger vectors leave the nursery, where every in-place update copies).
pub fn xa_air_ra_liveness(mfn: Val, order: Val, max_iters: Val) -> Val {
    let blks = mfn[3];
    let nblks = blks.len();
    let vregs = mfn[2];
    let nv = vregs.len();
    if (nblks == 0) {
        vec![vec![], vec![], 0, None, None]
    } else if ((nv <= 60) && al_truthy(xa_air_ra_liv_vregs_bm_ok_p(vregs, 0, nv))) {
        let pre = xa_air_ra_liv_bm_precompute_loop(blks, 0, nblks, None, None, None, None, None);
        if pre.is_none() {
            xa_air_ra_liveness_general(mfn, order, max_iters)
        } else if (nblks > 1333) {
            xa_air_ra_liveness_general_ha(mfn, order, max_iters, nth(4, pre))
        } else {
            let init_front = reverse(order);
            let wl = xa_air_ra_liv_st_wl(init_front, nblks);
            let eff_max = (if (numberp(max_iters) && (max_iters > 0)) { max_iters } else { al_wrap((nblks * 32)) });
            let res = xa_air_ra_liv_bm_wl_loop(cons(init_front, None), wl, 0, 0, blks, nblks, nth(0, pre), nth(1, pre), nth(2, pre), nth(3, pre), xa_air_ra_liv_preds_pv(blks, nblks), xa_air_ra_liv_st_new(init_front, wl, 1, nblks), 0, eff_max);
            let sets = xa_air_ra_liv_bm_decode(0, nblks, nth(0, res), None, None);
            vec![head(sets), tail(sets), nth(1, res), nth(2, res), nth(4, pre)]
        }
    } else if ((nv <= 120) && al_truthy(xa_air_ra_liv_vregs_lim_ok_p(vregs, 0, nv, 120))) {
        let pre = xa_air_ra_liv_bm2_precompute(blks, 0, nblks, None, None, None, None, None);
        if pre.is_none() {
            xa_air_ra_liveness_general(mfn, order, max_iters)
        } else if (nblks > 799) {
            xa_air_ra_liveness_general_ha(mfn, order, max_iters, nth(4, pre))
        } else {
            let init_front = reverse(order);
            let wl = xa_air_ra_liv_st_wl(init_front, nblks);
            let eff_max = (if (numberp(max_iters) && (max_iters > 0)) { max_iters } else { al_wrap((nblks * 32)) });
            let res = xa_air_ra_liv_bm2_wl_loop(cons(init_front, None), wl, 0, 0, blks, nblks, nth(0, pre), nth(1, pre), nth(2, pre), nth(3, pre), xa_air_ra_liv_preds_pv(blks, nblks), xa_air_ra_liv_st_new(init_front, wl, 2, nblks), 0, eff_max);
            let st = nth(0, res);
            vec![
                xa_air_ra_liv_bm2_decode(st, 0, 0, nblks, None),
                xa_air_ra_liv_bm2_decode(st, al_wrap((2 * nblks)), 0, nblks, None),
                nth(1, res),
                nth(2, res),
                nth(4, pre)
            ]
        }
    } else if ((nv <= 240) && al_truthy(xa_air_ra_liv_vregs_lim_ok_p(vregs, 0, nv, 240))) {
        let pre = xa_air_ra_liv_bm4_precompute(blks, 0, nblks, None, None, None, None, None);
        if pre.is_none() {
            xa_air_ra_liveness_general(mfn, order, max_iters)
        } else if (nblks > 443) {
            xa_air_ra_liveness_general_ha(mfn, order, max_iters, nth(4, pre))
        } else {
            let init_front = reverse(order);
            let wl = xa_air_ra_liv_st_wl(init_front, nblks);
            let eff_max = (if (numberp(max_iters) && (max_iters > 0)) { max_iters } else { al_wrap((nblks * 32)) });
            let res = xa_air_ra_liv_bm4_wl_loop(cons(init_front, None), wl, 0, 0, blks, nblks, nth(0, pre), nth(1, pre), nth(2, pre), nth(3, pre), xa_air_ra_liv_preds_pv(blks, nblks), xa_air_ra_liv_st_new(init_front, wl, 4, nblks), 0, eff_max);
            let st = nth(0, res);
            vec![
                xa_air_ra_liv_bm4_decode(st, 0, 0, nblks, None),
                xa_air_ra_liv_bm4_decode(st, al_wrap((4 * nblks)), 0, nblks, None),
                nth(1, res),
                nth(2, res),
                nth(4, pre)
            ]
        }
    } else {
        xa_air_ra_liveness_general(mfn, order, max_iters)
    }
}

/// Accessor for the virtual register ID of a live interval.
pub fn xa_air_ra_iv_vid(iv: Val) -> Val {
    iv[0]
}

/// Accessor for the normalized representation string of a live interval.
pub fn xa_air_ra_iv_rep(iv: Val) -> Val {
    iv[1]
}

/// Accessor for the first linear program position where the interval is live (`-1` if unreferenced).
pub fn xa_air_ra_iv_start(iv: Val) -> Val {
    iv[2]
}

/// Accessor for the last linear program position where the interval is live.
pub fn xa_air_ra_iv_end(iv: Val) -> Val {
    iv[3]
}

/// Accessor for whether the interval strictly spans at least one GC safepoint position.
pub fn xa_air_ra_iv_crosses_sp(iv: Val) -> Val {
    iv[4]
}

/// Accessor for whether the interval strictly spans at least one call position.
pub fn xa_air_ra_iv_crosses_call(iv: Val) -> Val {
    iv[5]
}

/// Accessor for the interval's first fixed physical-register preference hint, or `nil`.
pub fn xa_air_ra_iv_fixed(iv: Val) -> Val {
    iv[6]
}

/// Accessor for the source vreg ID that this interval prefers to coalesce with for two-address ops.
pub fn xa_air_ra_iv_tied(iv: Val) -> Val {
    iv[7]
}

/// Accessor for the positive arena region ID where this vreg was defined (nil when not arena-born), used for arena-exit scrubbing.
pub fn xa_air_ra_iv_arena_born(iv: Val) -> Val {
    iv[8]
}

/// Accessor for whether this vreg must reside in a stack slot (e.g. catch-handler live-in).
pub fn xa_air_ra_iv_must_spill(iv: Val) -> Val {
    iv[9]
}

/// Accessor for crossed call, safepoint and clobber positions. Checked intervals carry a list; allocator records
/// carry nil, `crossed` or `csp` (includes a cold safepoint); `span` means only the linear span is known.
pub fn xa_air_ra_iv_xp(iv: Val) -> Val {
    if (iv.len() > 11) {
        iv[11]
    } else {
        sym("span")
    }
}

/// Accessor for the vregs edge-copied into this interval's block parameter (its copy sources), or nil.
pub fn xa_air_ra_iv_ein(iv: Val) -> Val {
    if (iv.len() > 12) {
        iv[12]
    } else {
        None
    }
}

/// Accessor for the block parameters this interval's vreg is edge-copied into, or nil.
pub fn xa_air_ra_iv_eout(iv: Val) -> Val {
    if (iv.len() > 13) {
        iv[13]
    } else {
        None
    }
}

/// Accessor for the exact live ranges `((lo . hi) ...)` (ascending, disjoint, closed), or the single span range when the
/// record carries none (single-block and fast-allocator intervals).
pub fn xa_air_ra_iv_ranges(iv: Val) -> Val {
    let rs = (if (iv.len() > 14) { iv[14] } else { None });
    if rs.is_none() {
        vec![cons(iv[2], iv[3])]
    } else {
        rs
    }
}

/// Accessor for the copy-class root: the single-def vreg whose bits this pure re-typing copy holds, or nil.
pub fn xa_air_ra_iv_croot(iv: Val) -> Val {
    if (iv.len() > 15) {
        iv[15]
    } else {
        None
    }
}

/// Secondary tie of an interval (x86-64 commutative ops): the second operand, whose register the destination takes
/// when the first operand's is busy (the backend then operates on it in place), or nil.
pub fn xa_air_ra_iv_tied2(iv: Val) -> Val {
    if (iv.len() > 17) {
        iv[17]
    } else {
        None
    }
}

/// Copy-class identity of an interval: its class root when it is a pure copy, else its own vreg ID.
pub fn xa_air_ra_iv_class(iv: Val) -> Val {
    let r = xa_air_ra_iv_croot(iv);
    if r.is_none() {
        iv[0]
    } else {
        r
    }
}

/// Accessor for the list of all built live intervals inside an `ra-ivinfo` bundle.
pub fn xa_air_ra_ivinfo_ivs(info: Val) -> Val {
    info[1]
}

/// Accessor for the list of `(start . end)` hardware condition-flag live ranges.
pub fn xa_air_ra_ivinfo_flag_ranges(info: Val) -> Val {
    info[2]
}

/// Accessor for the ordered list of linear safepoint instruction positions.
pub fn xa_air_ra_ivinfo_safepoints(info: Val) -> Val {
    info[3]
}

/// Accessor for the ordered list of linear non-tail call instruction positions.
pub fn xa_air_ra_ivinfo_calls(info: Val) -> Val {
    info[4]
}

/// Accessor for explicit `(pos . reg-list)` clobber records collected during interval numbering.
pub fn xa_air_ra_ivinfo_clobbers(info: Val) -> Val {
    info[5]
}

/// Accessor for `(ae-pos res-vids closing-rid)` descriptors driving arena-exit root scrubbing.
pub fn xa_air_ra_ivinfo_arena_exits(info: Val) -> Val {
    info[6]
}

/// Accessor for the map from block ID to `(blk-start . blk-end)` linear position bounds.
pub fn xa_air_ra_ivinfo_blk_spans(info: Val) -> Val {
    info[7]
}

/// Accessor for the set map of vregs forced to spill due to catch-handler live-in requirements.
pub fn xa_air_ra_ivinfo_must_spill_m(info: Val) -> Val {
    info[8]
}

/// Accessor for linear positions where a MIR op illegally clobbers live hardware flags.
pub fn xa_air_ra_ivinfo_flag_clobs(info: Val) -> Val {
    info[9]
}

/// Accessor for the ascending cold-safepoint positions (nil for bundles built before the full interval walk).
pub fn xa_air_ra_ivinfo_csps(info: Val) -> Val {
    if (info.len() > 10) {
        info[10]
    } else {
        None
    }
}

/// Accessor for the soft fixed-operand uses `(reg pos . vid)` of non-call instructions, latest first (nil for bundles
/// built without the interval walk).
pub fn xa_air_ra_ivinfo_soft(info: Val) -> Val {
    if (info.len() > 11) {
        info[11]
    } else {
        None
    }
}

/// Accessor for the clobber structure built with the intervals for a target (records in compact crossing form with
/// clobber masks), or nil for the checker's bundles.
pub fn xa_air_ra_ivinfo_clob_map(info: Val) -> Val {
    if (info.len() > 12) {
        info[12]
    } else {
        None
    }
}

/// Assign unique deterministic integer region IDs (1, 2, ...) to each arena-enter site (bid . idx)
/// Packs a `(bid, inst-idx)` arena-enter coordinate into a unique integer map key.
pub fn xa_air_ra_arena_id_key(bid: Val, idx: Val) -> Val {
    al_wrap((al_wrap((bid * 65536)) + idx))
}

/// Scans one block's instructions and assigns sequential positive region IDs to each `h.arena.enter` site.
pub fn xa_air_ra_assign_arena_ids_insts(minsts: Val, i: Val, n: Val, bid: Val, next_rid: Val, id_map: Val) -> Val {
    if (i >= n) {
        cons(next_rid, id_map)
    } else {
        let fl = (al_vec_ref(minsts, i))[4];
        if (!((fl & 16) == 0)) {
            xa_air_ra_assign_arena_ids_insts(minsts, al_wrap((i + 1)), n, bid, al_wrap((next_rid + 1)), map_put(id_map, xa_air_ra_arena_id_key(bid, i), next_rid))
        } else {
            xa_air_ra_assign_arena_ids_insts(minsts, al_wrap((i + 1)), n, bid, next_rid, id_map)
        }
    }
}

/// Assigns deterministic integer arena region IDs across all blocks of a MIR function.
pub fn xa_air_ra_assign_arena_ids_blks(blks: Val, i: Val, n: Val, next_rid: Val, id_map: Val) -> Val {
    if (i >= n) {
        id_map
    } else {
        let blk = al_vec_ref(blks, i);
        let minsts = blk[4];
        let r = xa_air_ra_assign_arena_ids_insts(minsts, 0, minsts.len(), i, next_rid, id_map);
        xa_air_ra_assign_arena_ids_blks(blks, al_wrap((i + 1)), n, head(r), tail(r))
    }
}

/// Forward CFG propagation of explicit arena region stack (list of enclosing rid ints, innermost at car).
/// Steps enclosing arena and catch stacks through a block's instructions, snapshotting `(hid astk cstk)` at each
/// `h.catch.enter` site (`ce-rem`: ascending `(inst-idx . handler-bid)`); returns `(vec astk cstk snapshots)`.
pub fn xa_air_ra_arena_blk_step(minsts: Val, i: Val, n: Val, bid: Val, id_map: Val, astk: Val, cstk: Val, ce_rem: Val, h_acc: Val) -> Val {
    if (i >= n) {
        vec![astk, cstk, reverse(h_acc)]
    } else {
        let fl = xa_air_ra_minst_flags(al_vec_ref(minsts, i));
        let ce_hit = (pairp(ce_rem) && (head(head(ce_rem)) == i));
        let ce_next = (if al_truthy(ce_hit) { tail(ce_rem) } else { ce_rem });
        let h_acc1 = (if al_truthy(ce_hit) { cons(vec![tail(head(ce_rem)), astk, cstk], h_acc) } else { h_acc });
        let cstk1 = (if al_truthy(ce_hit) { cons(tail(head(ce_rem)), cstk) } else { (if (!((fl & 128) == 0)) { (if pairp(cstk) { tail(cstk) } else { None }) } else { cstk }) });
        let astk1 = (if (!((fl & 16) == 0)) { {
            let rid0 = id_map.get(xa_air_ra_arena_id_key(bid, i));
            let rid = (if rid0.is_none() { 1 } else { rid0 });
            cons(rid, astk)
        } } else { (if (!((fl & 32) == 0)) { (if pairp(astk) { tail(astk) } else { None }) } else { astk }) });
        xa_air_ra_arena_blk_step(minsts, al_wrap((i + 1)), n, bid, id_map, astk1, cstk1, ce_next, h_acc1)
    }
}

/// Propagates handler entry arena and catch stacks captured at `h.catch.enter` sites to unvisited handlers.
pub fn xa_air_ra_arena_prop_handlers(h_edges: Val, nblks: Val, arena_in: Val, cstk_in: Val, q: Val, vis: Val) -> Val {
    if h_edges.is_none() {
        vec![arena_in, cstk_in, q, vis]
    } else {
        let he = head(h_edges);
        let s = nth(0, he);
        let h_astk = nth(1, he);
        let h_cstk = nth(2, he);
        if ((s >= 0) && (s < nblks) && (!vis.contains_key(s))) {
            xa_air_ra_arena_prop_handlers(tail(h_edges), nblks, map_put(arena_in, s, h_astk), map_put(cstk_in, s, h_cstk), xa_air_ra_q_push(s, q), map_put(vis, s, true))
        } else {
            xa_air_ra_arena_prop_handlers(tail(h_edges), nblks, arena_in, cstk_in, q, vis)
        }
    }
}

/// Propagates a block's exit arena and catch stacks to unvisited normal CFG successors on the BFS queue. Its
/// abnormal catch edges are not among them: their handlers enter with the snapshot of their own `h.catch.enter`.
pub fn xa_air_ra_arena_prop_succs(succs: Val, out_astk: Val, out_cstk: Val, nblks: Val, arena_in: Val, cstk_in: Val, q: Val, vis: Val) -> Val {
    if succs.is_none() {
        vec![arena_in, cstk_in, q, vis]
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < nblks) && (!vis.contains_key(s))) {
            xa_air_ra_arena_prop_succs(tail(succs), out_astk, out_cstk, nblks, map_put(arena_in, s, out_astk), map_put(cstk_in, s, out_cstk), xa_air_ra_q_push(s, q), map_put(vis, s, true))
        } else {
            xa_air_ra_arena_prop_succs(tail(succs), out_astk, out_cstk, nblks, arena_in, cstk_in, q, vis)
        }
    }
}

/// Forward CFG BFS computing each reachable block's entry arena region stack and active catch stack.
pub fn xa_air_ra_arena_wl_loop(q: Val, vis: Val, blks: Val, nblks: Val, id_map: Val, arena_in: Val, cstk_in: Val) -> Val {
    if al_truthy(xa_air_ra_q_empty_p(q)) {
        cons(arena_in, cstk_in)
    } else {
        let pop = xa_air_ra_q_pop(q);
        let bid = head(pop);
        let q1 = tail(pop);
        let blk = al_vec_ref(blks, bid);
        let in_astk = arena_in.get(bid);
        let in_cstk = cstk_in.get(bid);
        let minsts = xa_air_ra_mblk_minsts(blk);
        let step = xa_air_ra_arena_blk_step(minsts, 0, minsts.len(), bid, id_map, in_astk, in_cstk, xa_air_ra_mblk_catch_enters(blk), None);
        let r1 = xa_air_ra_arena_prop_handlers(step[2], nblks, arena_in, cstk_in, q1, vis);
        let res = xa_air_ra_arena_prop_succs(xa_air_ra_mblk_norm_succs(blk), step[0], step[1], nblks, r1[0], r1[1], r1[2], r1[3]);
        xa_air_ra_arena_wl_loop(res[2], res[3], blks, nblks, id_map, res[0], res[1])
    }
}

/// True when two arena region stacks are the same list of region ids.
pub fn xa_air_ra_arena_stk_eq_p(a: Val, b: Val) -> Val {
    if a.is_none() {
        b.is_none()
    } else if b.is_none() {
        None
    } else if (!(head(a) == head(b))) {
        None
    } else {
        xa_air_ra_arena_stk_eq_p(tail(a), tail(b))
    }
}

/// True when target block `s` is in range and was either never reached by the forward pass or reached with a
/// different region stack than `stk`, leaving its entry region undetermined.
pub fn xa_air_ra_arena_snap_conflict_p(s: Val, stk: Val, nblks: Val, arena_in: Val) -> Val {
    (
        (s >= 0) &&
        (
            (s < nblks) &&
            ((!arena_in.contains_key(s)) || (!(al_truthy(xa_air_ra_arena_stk_eq_p(arena_in.get(s), stk)))))
        )
    )
}

/// Returns the first handler block id whose `h.catch.enter` snapshot disagrees with its recorded entry stack, or nil.
pub fn xa_air_ra_arena_hsnap_conflict_blk(hsnaps: Val, nblks: Val, arena_in: Val) -> Val {
    if hsnaps.is_none() {
        None
    } else {
        let he = head(hsnaps);
        let s = nth(0, he);
        if al_truthy(xa_air_ra_arena_snap_conflict_p(s, nth(1, he), nblks, arena_in)) {
            s
        } else {
            xa_air_ra_arena_hsnap_conflict_blk(tail(hsnaps), nblks, arena_in)
        }
    }
}

/// Returns the first normal successor block id whose recorded entry stack is missing or disagrees with `stk`, or nil.
/// A jump, branch or back edge into a handler is checked like any other edge; an abnormal catch edge is not in the
/// list, since its unwind leaves from inside the block and xa-air-ra-arena-hsnap-conflict-blk settles its snapshot.
pub fn xa_air_ra_arena_succ_conflict_blk(succs: Val, stk: Val, nblks: Val, arena_in: Val) -> Val {
    if succs.is_none() {
        None
    } else {
        let s = head(succs);
        if ((s < 0) || (s >= nblks)) {
            xa_air_ra_arena_succ_conflict_blk(tail(succs), stk, nblks, arena_in)
        } else if ((!arena_in.contains_key(s)) || (!(al_truthy(xa_air_ra_arena_stk_eq_p(arena_in.get(s), stk))))) {
            s
        } else {
            xa_air_ra_arena_succ_conflict_blk(tail(succs), stk, nblks, arena_in)
        }
    }
}

/// Returns the target block id of the first merge reached with two different arena region stacks, else nil.
/// Checks `h.catch.enter` snapshots and normal edges (xa-air-ra-mblk-norm-succs) strictly over reached blocks, so an
/// unreachable `h.catch.enter` exempts nothing and no normal edge into a handler is skipped.
pub fn xa_air_ra_arena_conflict_blk(blks: Val, i: Val, nblks: Val, id_map: Val, arena_in: Val, cstk_in: Val) -> Val {
    if (i >= nblks) {
        None
    } else if (!arena_in.contains_key(i)) {
        xa_air_ra_arena_conflict_blk(blks, al_wrap((i + 1)), nblks, id_map, arena_in, cstk_in)
    } else {
        let blk = al_vec_ref(blks, i);
        let minsts = xa_air_ra_mblk_minsts(blk);
        let step = xa_air_ra_arena_blk_step(minsts, 0, minsts.len(), i, id_map, arena_in.get(i), cstk_in.get(i), xa_air_ra_mblk_catch_enters(blk), None);
        let hc = xa_air_ra_arena_hsnap_conflict_blk(step[2], nblks, arena_in);
        if (!hc.is_none()) {
            hc
        } else {
            let sc = xa_air_ra_arena_succ_conflict_blk(xa_air_ra_mblk_norm_succs(blk), step[0], nblks, arena_in);
            if (!sc.is_none()) {
                sc
            } else {
                xa_air_ra_arena_conflict_blk(blks, al_wrap((i + 1)), nblks, id_map, arena_in, cstk_in)
            }
        }
    }
}

/// Runs the forward region pass over a MIR block vector and returns `(id-map arena-in conflict-bid cstk-in)` without
/// refusing anything, so the allocator can raise the refusal while self-tests and checkers inspect conflicts cleanly.
pub fn xa_air_ra_arena_cfg_probe(blks: Val) -> Val {
    let nblks = blks.len();
    if (nblks == 0) {
        vec![HashMap::new(), HashMap::new(), None, HashMap::new()]
    } else {
        let id_map = xa_air_ra_assign_arena_ids_blks(blks, 0, nblks, 1, HashMap::new());
        if (id_map.len() == 0) {
            vec![id_map, HashMap::new(), None, HashMap::new()]
        } else {
            let init_q = xa_air_ra_q_push(0, cons(None, None));
            let init_vis = map_put(HashMap::new(), 0, true);
            let wl = xa_air_ra_arena_wl_loop(init_q, init_vis, blks, nblks, id_map, map_put(HashMap::new(), 0, None), map_put(HashMap::new(), 0, None));
            let arena_in = head(wl);
            let cstk_in = tail(wl);
            vec![
                id_map,
                arena_in,
                xa_air_ra_arena_conflict_blk(blks, 0, nblks, id_map, arena_in, cstk_in),
                cstk_in
            ]
        }
    }
}

/// Builds the `(id-map . arena-in)` arena region context needed to tag arena-born vregs and exit sites, raising
/// when an edge disagrees about its target's stack. Guessing the first stack seen leaves dead roots of the other
/// region rooted into rewound memory, and widening every region into one lets the fast allocator zero live values.
pub fn xa_air_ra_compute_arena_cfg(blks: Val, order: Val) -> Val {
    let pr = xa_air_ra_arena_cfg_probe(blks);
    let bid = nth(2, pr);
    if bid.is_none() {
        cons(nth(0, pr), nth(1, pr))
    } else {
        panic!("{}", concat("air-ra: ambiguous arena region stack at block ", concat(bid.to_string(), concat(" (", concat((xa_air_ra_mblk_name(al_vec_ref(blks, bid))).to_string(), "): it is reached with two different enclosing with-arena regions")))));
    }
}

/// Marks non-parameter vregs live-in to any catch handler block as must-spill so unwinding restores them safely.
pub fn xa_air_ra_compute_must_spill_loop(blks: Val, ord: Val, live_in: Val, m: Val) -> Val {
    if ord.is_none() {
        m
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        if al_truthy(blk[7]) {
            let lin = al_vec_ref(live_in, bid);
            let ps = xa_air_ra_iset_from_list(blk[3]);
            let nonp = xa_air_ra_iset_diff(lin, ps);
            xa_air_ra_compute_must_spill_loop(blks, tail(ord), live_in, xa_air_ra_wl_set_loop(nonp, m))
        } else {
            xa_air_ra_compute_must_spill_loop(blks, tail(ord), live_in, m)
        }
    }
}

/// Widens a vreg's `[start, end]` linear span to include `pos`, initializing it if first seen.
pub fn xa_air_ra_iv_extend_span(vid: i64, pos: i64, spans: XaAirRaSpanMap) -> XaAirRaSpanMap {
    let sp = spans.get(vid);
    if sp.is_none() {
        map_put(spans, vid, cons(pos, pos))
    } else {
        let s0 = head(sp);
        let e0 = tail(sp);
        if ((pos >= s0) && (pos <= e0)) {
            spans
        } else {
            map_put(spans, vid, cons(xa_air_ra_min2(s0, pos), xa_air_ra_max2(e0, pos)))
        }
    }
}

/// Records a vreg's span start at its first sighting; the forward interval walk visits positions in non-decreasing
/// order, so the first sighting is the minimum (span ends are found by the reverse pass `xa-air-ra-iv-rev-blks`).
pub fn xa_air_ra_iv_note_start(vid: i64, pos: i64, starts: XaAirRaIntMap) -> XaAirRaIntMap {
    if starts.contains_key(vid) {
        starts
    } else {
        map_put(starts, vid, pos)
    }
}

/// Start update for an early-clobber def at `ipos`: the only event that can sit below an already-recorded start,
/// namely a normal def (`ipos+1`) of the same vreg listed earlier in the same instruction; keeps the minimum.
pub fn xa_air_ra_iv_note_start_min(vid: Val, pos: Val, starts: Val) -> Val {
    let cur = starts.get(vid);
    if (cur.is_none() || (pos < cur)) {
        map_put(starts, vid, pos)
    } else {
        starts
    }
}

/// Records span starts for every vreg ID in a list (such as block live-in or live-out sets) at `pos`.
pub fn xa_air_ra_iv_note_start_vids(vids: XaAirRaIset, pos: i64, starts: XaAirRaIntMap) -> XaAirRaIntMap {
    if vids.is_none() {
        starts
    } else {
        xa_air_ra_iv_note_start_vids(tail(vids), pos, xa_air_ra_iv_note_start(head(vids), pos, starts))
    }
}

/// Records span starts (when `st-p`) for an instruction's use operands at `ipos` and prepends a `(vid . reg)` event
/// to `fixed-ev` per fixed-register use (the first one per vreg in program order becomes its preference).
pub fn xa_air_ra_iv_extend_uses(uses: Val, ipos: Val, st_p: Val, spans: Val, fixed_ev: Val) -> Val {
    if uses.is_none() {
        cons(spans, fixed_ev)
    } else {
        let u = head(uses);
        let vid = u[1];
        let con = u[2];
        let sp1 = (if al_truthy(st_p) { xa_air_ra_iv_note_start(vid, ipos, spans) } else { spans });
        let fe1 = if (pairp(con) && al_eq(head(con), sym("fixed"))) {
            cons(cons(vid, nth(1, con)), fixed_ev)
        } else {
            fixed_ev
        };
        xa_air_ra_iv_extend_uses(tail(uses), ipos, st_p, sp1, fe1)
    }
}

/// Records span starts (when `st-p`) for def operands (at `ipos` for early-clobber, `ipos+1` otherwise), fixed and
/// tied hint events (`(vid . reg)`, `(vid . src)`), and arena metadata.
pub fn xa_air_ra_iv_extend_defs(defs: Val, uses: Val, ipos: Val, cur_rid: Val, st_p: Val, spans: Val, fixed_ev: Val, tied_ev: Val, arena_m: Val) -> Val {
    if defs.is_none() {
        vec![spans, fixed_ev, tied_ev, arena_m]
    } else {
        let d = head(defs);
        let vid = d[1];
        let con = d[2];
        let dpos = (if al_eq(con, sym("early")) { ipos } else { al_wrap((ipos + 1)) });
        let sp1 = (if (!al_truthy(st_p)) { spans } else { (if al_eq(con, sym("early")) { xa_air_ra_iv_note_start_min(vid, dpos, spans) } else { xa_air_ra_iv_note_start(vid, dpos, spans) }) });
        let fm1 = if (pairp(con) && al_eq(head(con), sym("fixed"))) {
            cons(cons(vid, nth(1, con)), fixed_ev)
        } else {
            fixed_ev
        };
        let tm1 = if (pairp(con) && al_eq(head(con), sym("tied")) && pairp(tail(con))) {
            {
                let uidx = nth(1, con);
                if (numberp(uidx) && (uidx >= 0) && (uidx < xa_list_len(uses))) {
                    cons(cons(vid, (nth(uidx, uses))[1]), tied_ev)
                } else {
                    tied_ev
                }
            }
        } else {
            tied_ev
        };
        let am1 = (if (!cur_rid.is_none()) { map_put(arena_m, vid, cur_rid) } else { arena_m });
        xa_air_ra_iv_extend_defs(tail(defs), uses, ipos, cur_rid, st_p, sp1, fm1, tm1, am1)
    }
}

/// Tags a block's formal parameter vregs with the innermost enclosing arena region ID active on block entry.
pub fn xa_air_ra_iv_mark_vids_arena(vids: Val, rid: Val, arena_m: Val) -> Val {
    if (vids.is_none() || rid.is_none()) {
        arena_m
    } else {
        xa_air_ra_iv_mark_vids_arena(tail(vids), rid, map_put(arena_m, head(vids), rid))
    }
}

/// True when no operand of `opnds` carries a pair constraint (`(fixed r)` / `(tied k)`), so the interval walk has no
/// hint to record for them.
pub fn xa_air_ra_opnds_plain_p(opnds: Val) -> Val {
    if opnds.is_none() {
        true
    } else if pairp(head(opnds)[2]) {
        None
    } else {
        xa_air_ra_opnds_plain_p(tail(opnds))
    }
}

/// Prepends `(reg pos . vid)` for every fixed-register use among `uses` at `ipos` (soft fixed-operand clobbers of a
/// non-call instruction, see xa-air-ra-clob-map-with-soft).
pub fn xa_air_ra_walk_soft_uses(uses: Val, ipos: Val, acc: Val) -> Val {
    if uses.is_none() {
        acc
    } else {
        let u = head(uses);
        let con = u[2];
        xa_air_ra_walk_soft_uses(tail(uses), ipos, if (pairp(con) && al_eq(head(con), sym("fixed"))) {
            cons(cons(nth(1, con), cons(ipos, u[1])), acc)
        } else {
            acc
        })
    }
}

/// Linearly numbers one block's instructions (2 slots per inst) while tracking spans, fixed/tied hint events (newest
/// first), flag ranges/clobbers, safepoints, calls, arena exits, and (fused into the same pass) cold-safepoint positions
/// `csp-acc`, soft fixed-operand uses `soft-acc`, defined vregs `dlist` and the candidate pure copies `cand-l`.
// local
fn xa_air_ra_iv_walk_insts(minsts: Vec<Val>, i: i64, n: i64, blk_start: i64, bid: i64, id_map: Val, astk: Val, st_p: Val, spans: Val, fixed_ev: Val, tied_ev: Val, arena_m: Val, cand: Val, flag_open: Val, fr_acc: Val, sp_acc: Val, call_acc: Val, clob_acc: Val, ae_acc: Val, fclob_acc: Val, csp_acc: Val, soft_acc: Val, dlist: Val, cand_l: Val, x64_p: Val, cold_p: Val, tied2_ev: Val) -> Val {
    if (i >= n) {
        let blk_end = al_wrap((blk_start + al_wrap((2 * al_wrap((n + 1))))));
        let fr_acc1 = (if flag_open.is_none() { fr_acc } else { cons(cons(flag_open, blk_end), fr_acc) });
        vec![
            blk_end,
            spans,
            fixed_ev,
            tied_ev,
            arena_m,
            fr_acc1,
            sp_acc,
            call_acc,
            clob_acc,
            ae_acc,
            fclob_acc,
            cand,
            csp_acc,
            soft_acc,
            dlist,
            cand_l,
            tied2_ev
        ]
    } else {
        let mi = al_vec_ref(minsts, i);
        let clobs = mi[3];
        let fl = mi[4];
        if ((fl == 0) && clobs.is_none() && astk.is_none()) {
            let ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))));
            let uses = mi[1];
            let defs = mi[2];
            let ur = if (uses.is_none() ||
                    ((!al_truthy(st_p)) &&
                        al_truthy((if tail(uses).is_none() { (!pairp(head(uses)[2])) } else { xa_air_ra_opnds_plain_p(uses) })))) {
                None
            } else {
                xa_air_ra_iv_extend_uses(uses, ipos, st_p, spans, fixed_ev)
            };
            let sp1 = (if ur.is_none() { spans } else { head(ur) });
            let fm1 = (if (ur.is_none() || al_truthy(cold_p)) { fixed_ev } else { tail(ur) });
            let dr = if (defs.is_none() ||
                    ((!al_truthy(st_p)) &&
                        al_truthy((if tail(defs).is_none() { (!pairp(head(defs)[2])) } else { xa_air_ra_opnds_plain_p(defs) })))) {
                None
            } else {
                xa_air_ra_iv_extend_defs(defs, uses, ipos, None, st_p, sp1, fm1, tied_ev, arena_m)
            };
            let one_def = (pairp(defs) && tail(defs).is_none());
            let ohk = if (al_truthy(one_def) && pairp(uses)) {
                xa_air_ra_op_hint_kind(mi[0], x64_p, tail(uses).is_none())
            } else {
                0
            };
            let copy_p = (ohk == 4);
            let hk0 = (if al_truthy(copy_p) { 0 } else { ohk });
            let hk = (if (hk0 == 0) { 0 } else { (if (!pairp(head(defs)[2])) { hk0 } else { (if ((hk0 == 2) && pairp(tail(uses))) { 2 } else { 0 }) }) });
            let tm1 = (if dr.is_none() { tied_ev } else { dr[2] });
            let tm2 = if (al_truthy(copy_p) || (hk == 1) || (hk == 3)) {
                xa_air_ra_iv_copy_hint(uses, defs, tm1)
            } else {
                tm1
            };
            let t2e = if ((hk >= 2) && pairp(tail(uses)) && (!(head(uses)[1] == head(tail(uses))[1]))) {
                cons(cons(head(defs)[1], head(tail(uses))[1]), tied2_ev)
            } else {
                tied2_ev
            };
            let cand_new_p = (if al_truthy(copy_p) { (!(head(defs)[1] == head(uses)[1])) } else { None });
            xa_air_ra_iv_walk_insts(minsts, al_wrap((i + 1)), n, blk_start, bid, id_map, astk, st_p, (if dr.is_none() { sp1 } else { dr[0] }), (if dr.is_none() { fm1 } else { dr[1] }), tm2, (if dr.is_none() { arena_m } else { dr[3] }), (if al_truthy(cand_new_p) { map_put(cand, head(defs)[1], head(uses)[1]) } else { cand }), flag_open, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, csp_acc, (if ur.is_none() { soft_acc } else { xa_air_ra_walk_soft_uses(uses, ipos, soft_acc) }), (if defs.is_none() { dlist } else { (if al_truthy(one_def) { cons(head(defs)[1], dlist) } else { xa_air_ra_liv_small_defs(defs, dlist) }) }), (if al_truthy(cand_new_p) { cons(head(defs)[1], cand_l) } else { cand_l }), x64_p, cold_p, t2e)
        } else {
            let ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))));
            let uses = mi[1];
            let defs = mi[2];
            let tcall_p = (if ((fl & 3) == 0) { None } else { xa_air_v_tailcall_op_p(mi[0]) });
            let sp_p = ((!al_truthy(tcall_p)) && ((!((fl & 1) == 0)) && ((fl & 256) == 0)));
            let call_p = ((!al_truthy(tcall_p)) && (!((fl & 2) == 0)));
            let fdef_p = (!((fl & 4) == 0));
            let fuse_p = (!((fl & 8) == 0));
            let aenter_p = (!((fl & 16) == 0));
            let aexit_p = (!((fl & 32) == 0));
            let fclob_acc1 = if ((!flag_open.is_none()) &&
                    (!al_truthy(fuse_p)) &&
                    (al_truthy(fdef_p) ||
                        al_truthy(call_p) ||
                        (pairp(clobs) && al_truthy(xa_air_ra_in_list_p("flags", clobs))))) {
                cons(ipos, fclob_acc)
            } else {
                fclob_acc
            };
            let fr_acc1 = if (al_truthy(fuse_p) && (!flag_open.is_none())) {
                cons(cons(flag_open, ipos), fr_acc)
            } else {
                fr_acc
            };
            let flag_open1 = (if al_truthy(fdef_p) { ipos } else { (if al_truthy(fuse_p) { None } else { flag_open }) });
            let closing_rid = (if (al_truthy(aexit_p) && pairp(astk)) { head(astk) } else { None });
            let astk_after_exit = (if (al_truthy(aexit_p) && pairp(astk)) { tail(astk) } else { astk });
            let def_rid = (if pairp(astk_after_exit) { head(astk_after_exit) } else { None });
            let ur = if (uses.is_none() ||
                    ((!al_truthy(st_p)) &&
                        ((al_truthy(cold_p) && (!((fl & 2) == 0))) ||
                            al_truthy((if tail(uses).is_none() { (!pairp(head(uses)[2])) } else { xa_air_ra_opnds_plain_p(uses) }))))) {
                None
            } else {
                xa_air_ra_iv_extend_uses(uses, ipos, st_p, spans, fixed_ev)
            };
            let sp1 = (if ur.is_none() { spans } else { head(ur) });
            let fm1 = (if (ur.is_none() || al_truthy(cold_p)) { fixed_ev } else { tail(ur) });
            let dr = if (defs.is_none() ||
                    ((!al_truthy(st_p)) &&
                        def_rid.is_none() &&
                        al_truthy((if tail(defs).is_none() { (!pairp(head(defs)[2])) } else { xa_air_ra_opnds_plain_p(defs) })))) {
                None
            } else {
                xa_air_ra_iv_extend_defs(defs, uses, ipos, def_rid, st_p, sp1, fm1, tied_ev, arena_m)
            };
            let one_def = (pairp(defs) && tail(defs).is_none());
            let ohk = if (al_truthy(one_def) && pairp(uses)) {
                xa_air_ra_op_hint_kind(mi[0], x64_p, tail(uses).is_none())
            } else {
                0
            };
            let copy_p = (ohk == 4);
            let hk0 = (if al_truthy(copy_p) { 0 } else { ohk });
            let hk = (if (hk0 == 0) { 0 } else { (if (!pairp(head(defs)[2])) { hk0 } else { (if ((hk0 == 2) && pairp(tail(uses))) { 2 } else { 0 }) }) });
            let sp2 = (if dr.is_none() { sp1 } else { dr[0] });
            let fm2 = (if dr.is_none() { fm1 } else { dr[1] });
            let tm1 = (if dr.is_none() { tied_ev } else { dr[2] });
            let tm2 = if (al_truthy(copy_p) || (hk == 1) || (hk == 3)) {
                xa_air_ra_iv_copy_hint(uses, defs, tm1)
            } else {
                tm1
            };
            let t2e = if ((hk >= 2) && pairp(tail(uses)) && (!(head(uses)[1] == head(tail(uses))[1]))) {
                cons(cons(head(defs)[1], head(tail(uses))[1]), tied2_ev)
            } else {
                tied2_ev
            };
            let cand_new_p = (if al_truthy(copy_p) { (!(head(defs)[1] == head(uses)[1])) } else { None });
            let cand1 = (if al_truthy(cand_new_p) { map_put(cand, head(defs)[1], head(uses)[1]) } else { cand });
            let am2 = (if dr.is_none() { arena_m } else { dr[3] });
            let astk_next = if al_truthy(aenter_p) {
                {
                    let rid0 = id_map.get(xa_air_ra_arena_id_key(bid, i));
                    let rid = (if rid0.is_none() { 1 } else { rid0 });
                    cons(rid, astk_after_exit)
                }
            } else {
                astk_after_exit
            };
            let sp_acc1 = (if al_truthy(sp_p) { cons(ipos, sp_acc) } else { sp_acc });
            let call_acc1 = (if al_truthy(call_p) { cons(ipos, call_acc) } else { call_acc });
            let clob_acc1 = (if clobs.is_none() { clob_acc } else { cons(cons(ipos, clobs), clob_acc) });
            let ae_acc1 = if al_truthy(aexit_p) {
                cons(vec![ipos, xa_air_ra_liv_opnds_vids(defs, None), closing_rid], ae_acc)
            } else {
                ae_acc
            };
            let csp_acc1 = (if ((fl & 256) == 0) { csp_acc } else { cons(ipos, csp_acc) });
            let soft_acc1 = if ((!((fl & 2) == 0)) || ur.is_none()) {
                soft_acc
            } else {
                xa_air_ra_walk_soft_uses(uses, ipos, soft_acc)
            };
            let dlist1 = (if defs.is_none() { dlist } else { (if al_truthy(one_def) { cons(head(defs)[1], dlist) } else { xa_air_ra_liv_small_defs(defs, dlist) }) });
            xa_air_ra_iv_walk_insts(minsts, al_wrap((i + 1)), n, blk_start, bid, id_map, astk_next, st_p, sp2, fm2, tm2, am2, cand1, flag_open1, fr_acc1, sp_acc1, call_acc1, clob_acc1, ae_acc1, fclob_acc1, csp_acc1, soft_acc1, dlist1, (if al_truthy(cand_new_p) { cons(head(defs)[1], cand_l) } else { cand_l }), x64_p, cold_p, t2e)
        }
    }
}

/// Fused single-dispatch hint classification for a single-def instruction: 4 for pure re-typing copies (when 1 use),
/// 1 for x86-64 unary in-place ops, 2 for x86-64 commutative ALU ops, 3 for x86-64 l.mul, else 0.
pub fn xa_air_ra_op_hint_kind(op: Val, x64_p: Val, one_use_p: Val) -> Val {
    let n = op.len();
    if ((n < 4) || (!(al_at(op, 0) == 108)) || (!(al_at(op, 1) == 46))) {
        0
    } else {
        let c = al_at(op, 2);
        if (al_truthy(one_use_p) &&
            (n >= 10) &&
            (((c == 118) && ((op == "l.val.bits") || (op == "l.val.from.i64"))) ||
                ((c == 105) && (op == "l.i64.to.ptr")) ||
                ((c == 112) && (op == "l.ptr.to.i64")))) {
            4
        } else if (!al_truthy(x64_p)) {
            0
        } else if (c == 97) {
            if ((op == "l.add") || (op == "l.and")) {
                2
            } else {
                0
            }
        } else if (c == 111) {
            if (op == "l.or") {
                2
            } else {
                0
            }
        } else if (c == 120) {
            if (op == "l.xor") {
                2
            } else {
                0
            }
        } else if (c == 109) {
            if (op == "l.mul") {
                3
            } else {
                0
            }
        } else if (c == 110) {
            if ((op == "l.not") || (op == "l.neg")) {
                1
            } else {
                0
            }
        } else if (c == 98) {
            if (op == "l.bswap") {
                1
            } else {
                0
            }
        } else {
            0
        }
    }
}

/// x86-64 two-address hint kind of an AIR-L op: 1 when the backend copies operand 0 into the destination before an
/// in-place unary op (`l.not`, `l.neg`, `l.bswap`), 2 for commutative ALU ops it can also apply in place to operand 1
/// (`l.add`, `l.and`, `l.or`, `l.xor`, already tied to operand 0), 3 for `l.mul` (both), else 0.
pub fn xa_air_ra_x64_hint_kind(op: Val) -> Val {
    if ((op.len() < 4) || (!(al_at(op, 0) == 108)) || (!(al_at(op, 1) == 46))) {
        0
    } else {
        let c = al_at(op, 2);
        if (c == 97) {
            if ((op == "l.add") || (op == "l.and")) {
                2
            } else {
                0
            }
        } else if (c == 111) {
            if (op == "l.or") {
                2
            } else {
                0
            }
        } else if (c == 120) {
            if (op == "l.xor") {
                2
            } else {
                0
            }
        } else if (c == 109) {
            if (op == "l.mul") {
                3
            } else {
                0
            }
        } else if (c == 110) {
            if ((op == "l.not") || (op == "l.neg")) {
                1
            } else {
                0
            }
        } else if (c == 98) {
            if (op == "l.bswap") {
                1
            } else {
                0
            }
        } else {
            0
        }
    }
}

/// Returns true for AIR-L ops that only re-type a register (the backend lowers them to a move or nothing).
pub fn xa_air_ra_copy_op_p(op: Val) -> Val {
    (
        (op.len() >= 10) &&
        (
            (al_at(op, 0) == 108) &&
            (
                (op == "l.i64.to.ptr") ||
                ((op == "l.ptr.to.i64") || ((op == "l.val.bits") || (op == "l.val.from.i64")))
            )
        )
    )
}

/// Records a coalescing preference for a re-typing op with one def and one use: the def prefers the source's
/// register, which linear scan can reuse when the source's interval ends at this instruction (no move). Prepends a
/// `(dv uv)` event, which applies only while the def has no tied hint yet (see xa-air-ra-ev-tied).
pub fn xa_air_ra_iv_copy_hint(uses: Val, defs: Val, tied_ev: Val) -> Val {
    let dv = head(defs)[1];
    let uv = head(uses)[1];
    if (numberp(dv) && numberp(uv) && (uv >= 0)) {
        cons(cons(dv, vec![uv]), tied_ev)
    } else {
        tied_ev
    }
}

/// Walks blocks in RPO order to assign linear positions and accumulate span starts (when `st-p`), instruction
/// metadata, the candidate pure copies `cand` (`d -> u`, see xa-air-ra-cc-roots; `cand-l` lists their defs), cold
/// safepoints, soft fixed-operand uses, the defined vregs (parameters included) for copy-class def counting and, for
/// x86-64 (`x64-p`), two-address hints (secondary ties in `tied2-ev`).
pub fn xa_air_ra_iv_walk_blks(ord: Val, blks: Val, live_in: Val, live_out: Val, id_map: Val, arena_in: Val, cur_pos: Val, st_p: Val, spans: Val, fixed_ev: Val, tied_ev: Val, arena_m: Val, cand: Val, fr_acc: Val, sp_acc: Val, call_acc: Val, clob_acc: Val, ae_acc: Val, fclob_acc: Val, blk_spans: Val, csp_acc: Val, soft_acc: Val, dlist: Val, cand_l: Val, x64_p: Val, tied2_ev: Val) -> Val {
    if ord.is_none() {
        vec![
            spans,
            fixed_ev,
            tied_ev,
            arena_m,
            reverse(fr_acc),
            reverse(sp_acc),
            reverse(call_acc),
            reverse(clob_acc),
            reverse(ae_acc),
            reverse(fclob_acc),
            blk_spans,
            cand,
            reverse(csp_acc),
            soft_acc,
            dlist,
            cand_l,
            cur_pos,
            tied2_ev
        ]
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let blk_start = cur_pos;
        let params = blk[3];
        let minsts = blk[4];
        let astk = (if (arena_in.len() == 0) { None } else { arena_in.get(bid) });
        let in_rid = (if pairp(astk) { head(astk) } else { None });
        let sp1 = if al_truthy(st_p) {
            xa_air_ra_iv_note_start_vids(params, blk_start, xa_air_ra_iv_note_start_vids(al_vec_ref(live_in, bid), blk_start, spans))
        } else {
            spans
        };
        let am0 = xa_air_ra_iv_mark_vids_arena(params, in_rid, arena_m);
        let wres = xa_air_ra_iv_walk_insts(minsts, 0, minsts.len(), blk_start, bid, id_map, astk, st_p, sp1, fixed_ev, tied_ev, am0, cand, None, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, csp_acc, soft_acc, xa_rev_prepend(params, dlist), cand_l, x64_p, blk[2], tied2_ev);
        let blk_end = wres[0];
        let sp2 = if al_truthy(st_p) {
            xa_air_ra_iv_note_start_vids(al_vec_ref(live_out, bid), blk_end, wres[1])
        } else {
            wres[1]
        };
        let bs1 = map_put(blk_spans, bid, cons(blk_start, blk_end));
        xa_air_ra_iv_walk_blks(tail(ord), blks, live_in, live_out, id_map, arena_in, blk_end, st_p, sp2, wres[2], wres[3], wres[4], wres[11], wres[5], wres[6], wres[7], wres[8], wres[9], wres[10], bs1, wres[12], wres[13], wres[14], wres[15], x64_p, wres[16])
    }
}

/// Records a vreg's final `(start . end)` span at its first sighting in the reverse walk (= its last forward position).
pub fn xa_air_ra_iv_note_end(vid: Val, pos: Val, starts: Val, spans: Val) -> Val {
    if spans.contains_key(vid) {
        spans
    } else {
        map_put(spans, vid, cons(starts.get(vid), pos))
    }
}

/// Reverse-walk span ends for every vreg ID in a list at `pos`.
pub fn xa_air_ra_iv_note_end_vids(vids: Val, pos: Val, starts: Val, spans: Val) -> Val {
    if vids.is_none() {
        spans
    } else {
        xa_air_ra_iv_note_end_vids(tail(vids), pos, starts, xa_air_ra_iv_note_end(head(vids), pos, starts, spans))
    }
}

/// Reverse-walk span ends for MIR operands sitting at `pos` (instruction uses).
pub fn xa_air_ra_iv_note_end_uses(uses: Val, pos: Val, starts: Val, spans: Val) -> Val {
    if uses.is_none() {
        spans
    } else {
        xa_air_ra_iv_note_end_uses(tail(uses), pos, starts, xa_air_ra_iv_note_end(head(uses)[1], pos, starts, spans))
    }
}

/// Reverse-walk end update for a normal def at `ipos+1`: the only event that can sit above an already-recorded end,
/// namely an early-clobber def (`ipos`) of the same vreg listed earlier in the same instruction; keeps the maximum.
pub fn xa_air_ra_iv_note_end_max(vid: Val, pos: Val, starts: Val, spans: Val) -> Val {
    let cur = spans.get(vid);
    if cur.is_none() {
        map_put(spans, vid, cons(starts.get(vid), pos))
    } else if (tail(cur) < pos) {
        map_put(spans, vid, cons(head(cur), pos))
    } else {
        spans
    }
}

/// Reverse-walk span ends for def operands (`ipos` for early-clobber, `ipos+1` otherwise).
pub fn xa_air_ra_iv_note_end_defs(defs: Val, ipos: Val, starts: Val, spans: Val) -> Val {
    if defs.is_none() {
        spans
    } else {
        let d = head(defs);
        xa_air_ra_iv_note_end_defs(tail(defs), ipos, starts, if al_eq(d[2], sym("early")) {
            xa_air_ra_iv_note_end(d[1], ipos, starts, spans)
        } else {
            xa_air_ra_iv_note_end_max(d[1], al_wrap((ipos + 1)), starts, spans)
        })
    }
}

/// Visits one block's instructions last-to-first (defs before uses) recording span ends.
pub fn xa_air_ra_iv_rev_insts(minsts: Val, i: Val, blk_start: Val, starts: Val, spans: Val) -> Val {
    if (i < 0) {
        spans
    } else {
        let ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))));
        let mi = al_vec_ref(minsts, i);
        let s1 = xa_air_ra_iv_note_end_defs(mi[2], ipos, starts, spans);
        xa_air_ra_iv_rev_insts(minsts, al_wrap((i - 1)), blk_start, starts, xa_air_ra_iv_note_end_uses(mi[1], ipos, starts, s1))
    }
}

/// Reverse of the forward interval walk over `rord` (reversed block order): live-out, instructions, params
/// (`blk-start+1`), live-in; yields each vreg's `(min . max)` position span with one map insert per vreg.
pub fn xa_air_ra_iv_rev_blks(rord: Val, blks: Val, live_in: Val, live_out: Val, blk_spans: Val, starts: Val, spans: Val) -> Val {
    if rord.is_none() {
        spans
    } else {
        let bid = head(rord);
        let blk = al_vec_ref(blks, bid);
        let bs = blk_spans.get(bid);
        let blk_start = head(bs);
        let minsts = blk[4];
        let s1 = xa_air_ra_iv_note_end_vids(al_vec_ref(live_out, bid), tail(bs), starts, spans);
        let s2 = xa_air_ra_iv_rev_insts(minsts, al_wrap((minsts.len() - 1)), blk_start, starts, s1);
        let s3 = xa_air_ra_iv_note_end_vids(blk[3], al_wrap((blk_start + 1)), starts, s2);
        xa_air_ra_iv_rev_blks(tail(rord), blks, live_in, live_out, blk_spans, starts, xa_air_ra_iv_note_end_vids(al_vec_ref(live_in, bid), blk_start, starts, s3))
    }
}

/// Positions of the `(pos . regs)` explicit clobber records, in record order.
pub fn xa_air_ra_xp_clob_poss(clob_list: Val, acc: Val) -> Val {
    if clob_list.is_none() {
        reverse(acc)
    } else {
        xa_air_ra_xp_clob_poss(tail(clob_list), cons(head(head(clob_list)), acc))
    }
}

/// Sorted, deduplicated positions of every instruction that is a call, a safepoint or declares register clobbers.
pub fn xa_air_ra_xp_positions(sp_list: Val, call_list: Val, clob_list: Val) -> Val {
    xa_air_ra_iset_union(xa_air_ra_iset_union(xa_air_ra_ensure_iset(sp_list), xa_air_ra_ensure_iset(call_list)), xa_air_ra_ensure_iset(xa_air_ra_xp_clob_poss(clob_list, None)))
}

/// Drops the elements below `p` from the front of an ascending list.
pub fn xa_air_ra_xp_drop_below(xs: Val, p: Val) -> Val {
    if (pairp(xs) && (head(xs) < p)) {
        xa_air_ra_xp_drop_below(tail(xs), p)
    } else {
        xs
    }
}

/// Merges position kinds: bit 0 is a safepoint, bit 1 a call, bit 2 a cold safepoint, and bit 3 any crossing.
/// The last bit preserves explicit-clobber-only positions in the compact interval record.
pub fn xa_air_ra_xp_kinds(ips: Val, sps: Val, calls: Val, csps: Val, acc: Val) -> Val {
    if ips.is_none() {
        reverse(acc)
    } else {
        let p = head(ips);
        let s1 = xa_air_ra_xp_drop_below(sps, p);
        let c1 = xa_air_ra_xp_drop_below(calls, p);
        let k1 = xa_air_ra_xp_drop_below(csps, p);
        xa_air_ra_xp_kinds(tail(ips), s1, c1, k1, cons(
            (((if (pairp(s1) && (head(s1) == p)) { 9 } else { 8 }) | (if (pairp(c1) && (head(c1) == p)) { 2 } else { 0 })) | (if (pairp(k1) && (head(k1) == p)) { 4 } else { 0 })),
            acc
        ))
    }
}

/// Collects the positions ipv[k..] below `hi`, OR-ing their kind bits; returns `(bits . positions-reversed)`.
pub fn xa_air_ra_xp_range_scan(hi: Val, ipv: Val, kv: Val, k: Val, n: Val, bits: Val, acc: Val) -> Val {
    if ((k >= n) || (al_vec_ref(ipv, k) >= hi)) {
        cons(bits, acc)
    } else {
        xa_air_ra_xp_range_scan(hi, ipv, kv, al_wrap((k + 1)), n, (bits | al_vec_ref(kv, k)), cons(al_vec_ref(ipv, k), acc))
    }
}

/// Crossing scan of one vreg over its ascending live ranges `rs`: the interesting positions strictly inside a range.
/// Returns `(kind-bits . positions)`, positions ascending.
pub fn xa_air_ra_xp_ranges(rs: Val, ipv: Val, kv: Val, n: Val, bits: Val, acc: Val) -> Val {
    if rs.is_none() {
        cons(bits, reverse(acc))
    } else {
        let r = xa_air_ra_xp_range_scan(tail(head(rs)), ipv, kv, xa_air_ra_vec_first_gt(ipv, head(head(rs)), 0, n), n, bits, acc);
        xa_air_ra_xp_ranges(tail(rs), ipv, kv, n, head(r), tail(r))
    }
}

/// Builds the crossing context `(vec ipv kv)` (interesting positions and their kind bits) from the interval walk
/// results, or nil when the function has no call, safepoint or clobbering instruction. Cold-safepoint positions
/// (`csp-list`) get kind bit 4.
pub fn xa_air_ra_xp_context(sp_list: Val, call_list: Val, clob_list: Val, csp_list: Val) -> Val {
    let sps = xa_air_ra_ensure_iset(sp_list);
    let calls = xa_air_ra_ensure_iset(call_list);
    let csps = xa_air_ra_ensure_iset(csp_list);
    let ips = xa_air_ra_iset_union(xa_air_ra_xp_positions(sps, calls, clob_list), csps);
    if ips.is_none() {
        None
    } else {
        vec![xa_air_list_to_vec(ips), xa_air_list_to_vec(xa_air_ra_xp_kinds(ips, sps, calls, csps, None))]
    }
}

/// Linear positions of the cold-safepoint instructions (MIR flag 256: GC and caller-saved clobbers only on an
/// out-of-line slow path whose live caller-saved registers the backend saves per the RA save plan), ascending.
pub fn xa_air_ra_csp_positions(ord: Val, blks: Val, blk_spans: Val, acc: Val) -> Val {
    if ord.is_none() {
        reverse(acc)
    } else {
        let bid = head(ord);
        let bs = blk_spans.get(bid);
        let minsts = (al_vec_ref(blks, bid))[4];
        xa_air_ra_csp_positions(tail(ord), blks, blk_spans, (if bs.is_none() { acc } else { xa_air_ra_csp_insts(minsts, 0, minsts.len(), head(bs), acc) }))
    }
}

/// Prepends the positions of one block's cold-safepoint instructions (reversed accumulation).
pub fn xa_air_ra_csp_insts(minsts: Val, i: Val, n: Val, blk_start: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_ra_csp_insts(minsts, al_wrap((i + 1)), n, blk_start, if (((al_vec_ref(minsts, i))[4] & 256) == 0) {
            acc
        } else {
            cons(al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1)))))), acc)
        })
    }
}

/// Prepends the partner events of one edge-copy list (`(dst . src)` to `ein`, `(src . dst)` to `eout`; self-copies
/// skipped).
pub fn xa_air_ra_ec_partner_pairs(pairs: Val, ein: Val, eout: Val) -> Val {
    if pairs.is_none() {
        cons(ein, eout)
    } else {
        let d = head(head(pairs));
        let sv = tail(head(pairs));
        if (d == sv) {
            xa_air_ra_ec_partner_pairs(tail(pairs), ein, eout)
        } else {
            xa_air_ra_ec_partner_pairs(tail(pairs), cons(cons(d, sv), ein), cons(cons(sv, d), eout))
        }
    }
}

/// Prepends the partner events of every pair of one block's outgoing edge-copy lists.
pub fn xa_air_ra_ec_partner_ecs(ecs: Val, ein: Val, eout: Val) -> Val {
    if ecs.is_none() {
        cons(ein, eout)
    } else {
        let r = xa_air_ra_ec_partner_pairs(nth(1, head(ecs)), ein, eout);
        xa_air_ra_ec_partner_ecs(tail(ecs), head(r), tail(r))
    }
}

/// Edge-copy partner events over the block order, each list sorted by vid (program order kept per vid): `(ein . eout)`
/// with `(param . vreg copied into it)` and `(vreg . param it is copied into)` events (copy-coalescing hints for linear
/// scan, folded per vreg by xa-air-ra-ev-uniq).
pub fn xa_air_ra_ec_partner_maps(ord: Val, blks: Val, ein: Val, eout: Val) -> Val {
    if ord.is_none() {
        cons(xa_air_ra_sort_car(reverse(ein)), xa_air_ra_sort_car(reverse(eout)))
    } else {
        let r = xa_air_ra_ec_partner_ecs((al_vec_ref(blks, head(ord)))[6], ein, eout);
        xa_air_ra_ec_partner_maps(tail(ord), blks, head(r), tail(r))
    }
}

/// Prepends range [lo, hi] to the ascending ranges `rest` (all after it), merging when the first one starts at hi+1.
pub fn xa_air_ra_rng_add(lo: Val, hi: Val, rest: Val) -> Val {
    if (pairp(rest) && (al_wrap((hi + 1)) >= head(head(rest)))) {
        cons(cons(lo, xa_air_ra_max2(hi, tail(head(rest)))), tail(rest))
    } else {
        cons(cons(lo, hi), rest)
    }
}

/// Opens a run of `vid` ending at `hi` (its last position in the current block).
pub fn xa_air_ra_rng_open(vid: Val, hi: Val, rng: Val) -> Val {
    let ent = rng.get(vid);
    if ent.is_none() {
        map_put(rng, vid, vec![true, hi, None, hi])
    } else if al_truthy(ent[0]) {
        rng
    } else {
        map_put(rng, vid, vec![true, hi, ent[2], ent[3]])
    }
}

/// Closes `vid`'s open run at `lo`; with no open run, adds [lo, hi0] (a dead def or parameter) unless already covered.
pub fn xa_air_ra_rng_close(vid: Val, lo: Val, hi0: Val, rng: Val) -> Val {
    let ent = rng.get(vid);
    if ent.is_none() {
        map_put(rng, vid, vec![None, 0, vec![cons(lo, hi0)], hi0])
    } else if al_truthy(ent[0]) {
        map_put(rng, vid, vec![None, 0, xa_air_ra_rng_add(lo, ent[1], ent[2]), ent[3]])
    } else if (pairp(ent[2]) && (head(head(ent[2])) <= lo) && (hi0 <= tail(head(ent[2])))) {
        rng
    } else {
        map_put(rng, vid, vec![None, 0, xa_air_ra_rng_add(lo, hi0, ent[2]), ent[3]])
    }
}

/// Removes key `k` from a small association list `al` (preserving order of remaining entries).
pub fn xa_air_ra_alist_del_int(k: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        reverse(acc)
    } else if (head(head(al)) == k) {
        xa_rev_prepend(acc, tail(al))
    } else {
        xa_air_ra_alist_del_int(k, tail(al), cons(head(al), acc))
    }
}

/// Converts a small `(vid . pos)` association list into a map once local open runs exceed 16.
pub fn xa_air_ra_lm_alist_to_map(al: Val, m: Val) -> Val {
    if al.is_none() {
        m
    } else {
        xa_air_ra_lm_alist_to_map(tail(al), map_put(m, head(head(al)), tail(head(al))))
    }
}

/// Looks up `vid` in hybrid block-local map `lm` (nil, small assoc list, or map).
pub fn xa_air_ra_lm_get(lm: Val, vid: Val) -> Val {
    if lm.is_none() {
        None
    } else if pairp(lm) {
        xa_air_ra_alist_get_int(vid, lm)
    } else {
        lm.get(vid)
    }
}

/// Inserts absent `vid -> pos` into hybrid block-local map `lm` (promoting to map past 16 entries).
pub fn xa_air_ra_lm_put(lm: Val, nlm: Val, vid: Val, pos: Val) -> Val {
    if (lm.is_none() || pairp(lm)) {
        if (nlm < 16) {
            cons(cons(vid, pos), lm)
        } else {
            map_put(xa_air_ra_lm_alist_to_map(lm, HashMap::new()), vid, pos)
        }
    } else {
        map_put(lm, vid, pos)
    }
}

/// Deletes `vid` from hybrid block-local map `lm`.
pub fn xa_air_ra_lm_del(lm: Val, vid: Val) -> Val {
    if lm.is_none() {
        None
    } else if pairp(lm) {
        xa_air_ra_alist_del_int(vid, lm, None)
    } else {
        map_del(lm, vid)
    }
}

/// Collects the vreg keys of the association-list form `al` of a hybrid block-local map onto `acc`.
pub fn xa_air_ra_lm_keys_al(al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        xa_air_ra_lm_keys_al(tail(al), cons(head(head(al)), acc))
    }
}

/// Returns all keys currently held in hybrid block-local map `lm`.
pub fn xa_air_ra_lm_keys(lm: Val) -> Val {
    if lm.is_none() {
        None
    } else if pairp(lm) {
        xa_air_ra_lm_keys_al(lm, None)
    } else {
        map_keys(lm)
    }
}

/// Backward walk over one block, closing defs before opening uses at each instruction. Keep both
/// operand cursors to load each MIR instruction once. `i` counts instructions not yet loaded.
// local
fn xa_air_ra_rngl_insts(minsts: Vec<Val>, i: i64, defs: Val, uses: Val, ipos: i64, rng: Val, lm: Val, nlm: Val, lout: Val) -> Val {
    if pairp(defs) {
        let d = head(defs);
        let vid = d[1];
        let p = (if al_eq(d[2], sym("early")) { ipos } else { al_wrap((ipos + 1)) });
        let h = (if (nlm == 0) { None } else { xa_air_ra_lm_get(lm, vid) });
        if h.is_none() {
            xa_air_ra_rngl_insts(minsts, i, tail(defs), uses, ipos, xa_air_ra_rng_close(vid, p, p, rng), lm, nlm, lout)
        } else {
            xa_air_ra_rngl_insts(minsts, i, tail(defs), uses, ipos, rng, xa_air_ra_lm_del(lm, vid), al_wrap((nlm - 1)), cons(cons(vid, cons(p, h)), lout))
        }
    } else if pairp(uses) {
        let vid = head(uses)[1];
        if ((nlm > 0) && (!(xa_air_ra_lm_get(lm, vid)).is_none())) {
            xa_air_ra_rngl_insts(minsts, i, None, tail(uses), ipos, rng, lm, nlm, lout)
        } else {
            let ent = rng.get(vid);
            if ((!ent.is_none()) && al_truthy(ent[0])) {
                xa_air_ra_rngl_insts(minsts, i, None, tail(uses), ipos, rng, lm, nlm, lout)
            } else {
                xa_air_ra_rngl_insts(minsts, i, None, tail(uses), ipos, rng, xa_air_ra_lm_put(lm, nlm, vid, ipos), al_wrap((nlm + 1)), lout)
            }
        }
    } else if (i <= 0) {
        vec![rng, lm, nlm, lout]
    } else {
        let j = al_wrap((i - 1));
        let mi = al_vec_ref(minsts, j);
        xa_air_ra_rngl_insts(minsts, j, mi[2], mi[1], al_wrap((ipos - 2)), rng, lm, nlm, lout)
    }
}

/// Closes the runs of the block parameters `ps` at block start `bs` (a never-sighted one covers [bs, bs+1]); returns
/// `(vec rng lm nlm lout)`.
pub fn xa_air_ra_rngl_params(ps: Val, bs: Val, rng: Val, lm: Val, nlm: Val, lout: Val) -> Val {
    if ps.is_none() {
        vec![rng, lm, nlm, lout]
    } else {
        let v = head(ps);
        let h = (if (nlm == 0) { None } else { xa_air_ra_lm_get(lm, v) });
        if h.is_none() {
            xa_air_ra_rngl_params(tail(ps), bs, xa_air_ra_rng_close(v, bs, al_wrap((bs + 1)), rng), lm, nlm, lout)
        } else {
            xa_air_ra_rngl_params(tail(ps), bs, rng, xa_air_ra_lm_del(lm, v), al_wrap((nlm - 1)), cons(cons(v, cons(bs, h)), lout))
        }
    }
}

/// Moves the local run of `vid` opened at `h` into `rng` (it continues into the previous block).
pub fn xa_air_ra_rngl_transfer(vid: Val, h: Val, rng: Val) -> Val {
    let ent = rng.get(vid);
    if ent.is_none() {
        map_put(rng, vid, vec![true, h, None, h])
    } else {
        map_put(rng, vid, vec![true, h, ent[2], xa_air_ra_max2(h, ent[3])])
    }
}

/// Closes at `bs` the runs of the live-in vregs `a` that are not live out of the previous block (local runs emit a
/// segment; parameters are already closed); returns `(vec rng lout nloc)`, `nloc` counting the local runs closed.
pub fn xa_air_ra_rngl_close_ins(a: Val, bs: Val, params: Val, rng: Val, lm: Val, lout: Val, nloc: Val) -> Val {
    if a.is_none() {
        vec![rng, lout, nloc]
    } else {
        let v = head(a);
        let h = (if lm.is_none() { None } else { xa_air_ra_lm_get(lm, v) });
        if (!h.is_none()) {
            xa_air_ra_rngl_close_ins(tail(a), bs, params, rng, lm, cons(cons(v, cons(bs, h)), lout), al_wrap((nloc + 1)))
        } else if ((!params.is_none()) && al_truthy(xa_air_ra_memq_int(v, params))) {
            xa_air_ra_rngl_close_ins(tail(a), bs, params, rng, lm, lout, nloc)
        } else {
            xa_air_ra_rngl_close_ins(tail(a), bs, params, xa_air_ra_rng_close(v, bs, bs, rng), lm, lout, nloc)
        }
    }
}

/// Opens runs for every vreg of `vids` at `hi`.
pub fn xa_air_ra_rng_open_vids(vids: Val, hi: Val, rng: Val) -> Val {
    if vids.is_none() {
        rng
    } else {
        xa_air_ra_rng_open_vids(tail(vids), hi, xa_air_ra_rng_open(head(vids), hi, rng))
    }
}

/// Fast-path block boundary when `lm` is empty and the block has no parameters (zero `lm` or `params` checks).
pub fn xa_air_ra_rngl_boundary_fast(a: Val, b: Val, bs: Val, hi: Val, rng: Val) -> Val {
    if a.is_none() {
        xa_air_ra_rng_open_vids(b, hi, rng)
    } else if b.is_none() {
        xa_air_ra_rngl_close_ins_fast(a, bs, rng)
    } else if (head(a) == head(b)) {
        xa_air_ra_rngl_boundary_fast(tail(a), tail(b), bs, hi, rng)
    } else if (head(a) < head(b)) {
        xa_air_ra_rngl_boundary_fast(tail(a), b, bs, hi, xa_air_ra_rng_close(head(a), bs, bs, rng))
    } else {
        xa_air_ra_rngl_boundary_fast(a, tail(b), bs, hi, xa_air_ra_rng_open(head(b), hi, rng))
    }
}

/// Fast-path close of live-in vregs `a` at `bs` when `lm` and `params` are both empty.
pub fn xa_air_ra_rngl_close_ins_fast(a: Val, bs: Val, rng: Val) -> Val {
    if a.is_none() {
        rng
    } else {
        xa_air_ra_rngl_close_ins_fast(tail(a), bs, xa_air_ra_rng_close(head(a), bs, bs, rng))
    }
}

/// Block boundary at `bs`: merges the sorted live-in set `a` of the block starting there (local runs `lm`) with the
/// sorted live-out set `b` of the block before it (ending at `hi` + 1). A run in both stays open (a local one moves into
/// `rng`), one only live-in closes at `bs`, a vreg only live-out opens a run at `hi`. Returns `(vec rng lout nloc)`.
pub fn xa_air_ra_rngl_boundary(a: Val, b: Val, bs: Val, hi: Val, params: Val, rng: Val, lm: Val, lout: Val, nloc: Val) -> Val {
    if a.is_none() {
        vec![xa_air_ra_rng_open_vids(b, hi, rng), lout, nloc]
    } else if b.is_none() {
        xa_air_ra_rngl_close_ins(a, bs, params, rng, lm, lout, nloc)
    } else if (head(a) == head(b)) {
        let v = head(a);
        let h = (if lm.is_none() { None } else { xa_air_ra_lm_get(lm, v) });
        if (!h.is_none()) {
            xa_air_ra_rngl_boundary(tail(a), tail(b), bs, hi, params, xa_air_ra_rngl_transfer(v, h, rng), lm, lout, al_wrap((nloc + 1)))
        } else if ((!params.is_none()) && al_truthy(xa_air_ra_memq_int(v, params))) {
            xa_air_ra_rngl_boundary(tail(a), tail(b), bs, hi, params, xa_air_ra_rng_open(v, hi, rng), lm, lout, nloc)
        } else {
            xa_air_ra_rngl_boundary(tail(a), tail(b), bs, hi, params, rng, lm, lout, nloc)
        }
    } else if (head(a) < head(b)) {
        let v = head(a);
        let h = (if lm.is_none() { None } else { xa_air_ra_lm_get(lm, v) });
        if (!h.is_none()) {
            xa_air_ra_rngl_boundary(tail(a), b, bs, hi, params, rng, lm, cons(cons(v, cons(bs, h)), lout), al_wrap((nloc + 1)))
        } else if ((!params.is_none()) && al_truthy(xa_air_ra_memq_int(v, params))) {
            xa_air_ra_rngl_boundary(tail(a), b, bs, hi, params, rng, lm, lout, nloc)
        } else {
            xa_air_ra_rngl_boundary(tail(a), b, bs, hi, params, xa_air_ra_rng_close(v, bs, bs, rng), lm, lout, nloc)
        }
    } else {
        xa_air_ra_rngl_boundary(a, tail(b), bs, hi, params, xa_air_ra_rng_open(head(b), hi, rng), lm, lout, nloc)
    }
}

/// Local runs of `ks` (keys of `lm`) not in the sorted live-in set `ins` (only with inconsistent liveness): they stay
/// open into the previous block (moved into `rng`), or close at position 0 after the entry block (`entry-p`, segments).
pub fn xa_air_ra_rngl_leftovers(ks: Val, ins: Val, lm: Val, entry_p: Val, rng: Val, lout: Val) -> Val {
    if ks.is_none() {
        cons(rng, lout)
    } else if al_truthy(xa_air_ra_memq_int(head(ks), ins)) {
        xa_air_ra_rngl_leftovers(tail(ks), ins, lm, entry_p, rng, lout)
    } else if al_truthy(entry_p) {
        xa_air_ra_rngl_leftovers(tail(ks), ins, lm, entry_p, rng, cons(cons(head(ks), cons(0, xa_air_ra_lm_get(lm, head(ks)))), lout))
    } else {
        xa_air_ra_rngl_leftovers(tail(ks), ins, lm, entry_p, xa_air_ra_rngl_transfer(head(ks), xa_air_ra_lm_get(lm, head(ks)), rng), lout)
    }
}

/// Walks `rord`, the reversed linear block order (instructions, parameters, then the boundary with the block before),
/// threading the range map `rng` and the local segments `lout`; returns `(rng . lout)`.
pub fn xa_air_ra_rng_blks(rord: Val, blks: Val, live_in: Val, live_out: Val, blk_spans: Val, rng: Val, lout: Val) -> Val {
    if rord.is_none() {
        cons(rng, lout)
    } else {
        let bid = head(rord);
        let bs = head(blk_spans.get(bid));
        let blk = al_vec_ref(blks, bid);
        let minsts = blk[4];
        let n = minsts.len();
        let params = blk[3];
        let r1 = if (n == 0) {
            vec![rng, None, 0, lout]
        } else {
            xa_air_ra_rngl_insts(minsts, n, None, None, al_wrap((bs + al_wrap((2 * al_wrap((n + 1)))))), rng, None, 0, lout)
        };
        let r2 = if params.is_none() {
            r1
        } else {
            xa_air_ra_rngl_params(params, bs, r1[0], r1[1], r1[2], r1[3])
        };
        let rng2 = r2[0];
        let lm = r2[1];
        let nlm = r2[2];
        let lout2 = r2[3];
        let ins = al_vec_ref(live_in, bid);
        let nxt = tail(rord);
        if ((nlm == 0) && params.is_none()) {
            let rng3 = if nxt.is_none() {
                xa_air_ra_rngl_close_ins_fast(ins, bs, rng2)
            } else {
                xa_air_ra_rngl_boundary_fast(ins, al_vec_ref(live_out, head(nxt)), bs, al_wrap((bs - 1)), rng2)
            };
            xa_air_ra_rng_blks(nxt, blks, live_in, live_out, blk_spans, rng3, lout2)
        } else {
            let r3 = if nxt.is_none() {
                xa_air_ra_rngl_close_ins(ins, bs, params, rng2, lm, lout2, 0)
            } else {
                xa_air_ra_rngl_boundary(ins, al_vec_ref(live_out, head(nxt)), bs, al_wrap((bs - 1)), params, rng2, lm, lout2, 0)
            };
            let r4 = if (r3[2] < nlm) {
                xa_air_ra_rngl_leftovers(xa_air_ra_lm_keys(lm), ins, lm, nxt.is_none(), r3[0], r3[1])
            } else {
                cons(r3[0], r3[1])
            };
            xa_air_ra_rng_blks(nxt, blks, live_in, live_out, blk_spans, head(r4), tail(r4))
        }
    }
}

/// Live ranges of a multi-block function (see the section comment): `(rng . segs)`, the range map of the runs crossing
/// a block boundary and the block-local segments `(vid lo . hi)` sorted by vid (ascending positions per vid).
pub fn xa_air_ra_rng_build(rord: Val, blks: Val, live_in: Val, live_out: Val, blk_spans: Val) -> Val {
    let b0 = head(rord);
    let r = xa_air_ra_rng_blks(rord, blks, live_in, live_out, blk_spans, xa_air_ra_rng_open_vids(al_vec_ref(live_out, b0), al_wrap((tail(blk_spans.get(b0)) - 1)), HashMap::new()), None);
    cons(head(r), xa_air_ra_sort_car(tail(r)))
}

/// Union of two ascending range lists, merging overlapping or adjacent (hi + 1 >= lo) ranges.
pub fn xa_air_ra_rng_union(a: Val, b: Val, acc: Val) -> Val {
    if (a.is_none() && b.is_none()) {
        reverse(acc)
    } else {
        let take_a = (b.is_none() || (pairp(a) && (head(head(a)) <= head(head(b)))));
        let r = (if al_truthy(take_a) { head(a) } else { head(b) });
        xa_air_ra_rng_union((if al_truthy(take_a) { tail(a) } else { a }), (if al_truthy(take_a) { b } else { tail(b) }), if (pairp(acc) && (al_wrap((tail(head(acc)) + 1)) >= head(r))) {
            cons(cons(head(head(acc)), xa_air_ra_max2(tail(head(acc)), tail(r))), tail(acc))
        } else {
            cons(r, acc)
        })
    }
}

/// The leading local segments of `vid` in `segs` as an ascending range list (in reverse in `acc` until done).
pub fn xa_air_ra_lseg_take(segs: Val, vid: Val, acc: Val) -> Val {
    if (pairp(segs) && (head(head(segs)) == vid)) {
        xa_air_ra_lseg_take(tail(segs), vid, cons(tail(head(segs)), acc))
    } else {
        reverse(acc)
    }
}

/// Largest end of the ranges `rs`, at least `m`.
pub fn xa_air_ra_ranges_max_hi(rs: Val, m: Val) -> Val {
    if rs.is_none() {
        m
    } else {
        xa_air_ra_ranges_max_hi(tail(rs), xa_air_ra_max2(m, tail(head(rs))))
    }
}

/// Ranges and last position `(rs . emax)` of a vreg from its range map entry `rent` (or nil) and its block-local
/// segments `locs` (an ascending range list, or nil).
pub fn xa_air_ra_rng_join(rent: Val, locs: Val) -> Val {
    if locs.is_none() {
        if rent.is_none() {
            None
        } else {
            cons(xa_air_ra_rng_final(rent), rent[3])
        }
    } else if rent.is_none() {
        if tail(locs).is_none() {
            cons(locs, tail(head(locs)))
        } else {
            let u = xa_air_ra_rng_union(locs, None, None);
            cons(u, xa_air_ra_ranges_max_hi(u, -1))
        }
    } else {
        cons(
            xa_air_ra_rng_union(xa_air_ra_rng_final(rent), locs, None),
            xa_air_ra_ranges_max_hi(locs, rent[3])
        )
    }
}

/// Final ascending ranges of a range map entry (a still-open run closes at position 0).
pub fn xa_air_ra_rng_final(ent: Val) -> Val {
    if al_truthy(ent[0]) {
        xa_air_ra_rng_add(0, ent[1], ent[2])
    } else {
        ent[2]
    }
}

/// True when some range of `rs` holds position `p` strictly inside it (the vreg is live across an instruction at `p`).
pub fn xa_air_ra_ranges_across_p(rs: Val, p: Val) -> Val {
    if rs.is_none() {
        None
    } else if (head(head(rs)) >= p) {
        None
    } else if (tail(head(rs)) > p) {
        true
    } else {
        xa_air_ra_ranges_across_p(tail(rs), p)
    }
}

/// Initializes zero counts for both ends of every candidate copy in `ds` so `cc-count-list` uses one lookup per def.
pub fn xa_air_ra_cc_want(ds: Val, cand: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        xa_air_ra_cc_want(tail(ds), cand, map_put(map_put(m, head(ds), 0), cand.get(head(ds)), 0))
    }
}

/// Definition counts of the tracked vregs (pre-seeded to 0 in `cnt`) among the defined vregs `dlist`.
pub fn xa_air_ra_cc_count_list(dlist: Val, cnt: Val) -> Val {
    if dlist.is_none() {
        cnt
    } else {
        let v = head(dlist);
        let c = cnt.get(v);
        xa_air_ra_cc_count_list(tail(dlist), (if c.is_none() { cnt } else { map_put(cnt, v, al_wrap((c + 1))) }))
    }
}

/// Definition count of tracked vreg `v` in `cnt`, a map or a dense i64-vec (-1 for an untracked id); nil if untracked.
pub fn xa_air_ra_cc_cnt(cnt: Val, v: Val) -> Val {
    if i64_vecp(cnt) {
        let c = al_vec_ref(cnt, v);
        if (c < 0) {
            None
        } else {
            c
        }
    } else {
        cnt.get(v)
    }
}

/// True when candidate `d` is a qualifying pure copy: it and its source are each defined exactly once.
pub fn xa_air_ra_cc_valid_p(d: Val, cand: Val, cnt: Val) -> Val {
    let u = cand.get(d);
    ((!u.is_none()) && ((xa_air_ra_cc_cnt(cnt, d) == 1) && (xa_air_ra_cc_cnt(cnt, u) == 1)))
}

/// Class root of qualifying copy `v`: follows copy sources while they qualify, at most `k` hops (the checker's
/// xa-air-ra-chk-cc-follow bound); nil when the chain is longer, which leaves the copy a class of its own.
pub fn xa_air_ra_cc_follow(v: Val, cand: Val, cnt: Val, k: Val) -> Val {
    if (!(al_truthy(xa_air_ra_cc_valid_p(v, cand, cnt)))) {
        v
    } else if (k <= 0) {
        None
    } else {
        xa_air_ra_cc_follow(cand.get(v), cand, cnt, al_wrap((k - 1)))
    }
}

/// Prepends root events `(d . root)` for the qualifying copies among `ds` (copies whose root lies more than 64 hops away
/// get none).
pub fn xa_air_ra_cc_roots_loop(ds: Val, cand: Val, cnt: Val, acc: Val) -> Val {
    if ds.is_none() {
        acc
    } else if al_truthy(xa_air_ra_cc_valid_p(head(ds), cand, cnt)) {
        let r = xa_air_ra_cc_follow(head(ds), cand, cnt, 64);
        xa_air_ra_cc_roots_loop(tail(ds), cand, cnt, (if r.is_none() { acc } else { cons(cons(head(ds), r), acc) }))
    } else {
        xa_air_ra_cc_roots_loop(tail(ds), cand, cnt, acc)
    }
}

/// True when every candidate copy def of `ds` and its source (`cand`) is a fixnum vreg id in `0..n-1`, so the
/// definition counts fit a dense vector.
pub fn xa_air_ra_ccd_ok_p(ds: Val, cand: Val, n: Val) -> Val {
    if ds.is_none() {
        true
    } else {
        let d = head(ds);
        let u = cand.get(head(ds));
        if (numberp(d) && (d >= 0) && (d < n) && numberp(u) && (u >= 0) && (u < n)) {
            xa_air_ra_ccd_ok_p(tail(ds), cand, n)
        } else {
            None
        }
    }
}

/// Dense xa-air-ra-cc-want: seeds the counts of both ends of every candidate copy of `ds` to 0 (untracked ids hold -1).
// local
// !unique: cnt: !i64-vec, -> !i64-vec
fn xa_air_ra_ccd_want(ds: Val, cand: Val, cnt: Vec<i64>) -> Vec<i64> {
    if ds.is_none() {
        cnt
    } else {
        xa_air_ra_ccd_want(tail(ds), cand, i64_vec_set(i64_vec_set(cnt, head(ds), 0), cand.get(head(ds)), 0))
    }
}

/// Dense xa-air-ra-cc-count-list: counts the definitions in `dlist` of the tracked vreg ids below `n`, in place.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
fn xa_air_ra_ccd_count(dlist: Val, n: Val, cnt: Vec<i64>) -> Vec<i64> {
    if dlist.is_none() {
        cnt
    } else {
        let v = head(dlist);
        if (numberp(v) && (v >= 0) && (v < n) && (al_vec_ref(cnt, v) >= 0)) {
            xa_air_ra_ccd_count(tail(dlist), n, i64_vec_set(cnt, v, al_wrap((al_vec_ref(cnt, v) + 1))))
        } else {
            xa_air_ra_ccd_count(tail(dlist), n, cnt)
        }
    }
}

/// Materializes only the single-definition copy links. Subsequent walks need no map lookups or count checks.
// local
// !unique: links: !i64-vec, -> !i64-vec
fn xa_air_ra_ccd_links(ds: Val, cand: Val, cnt: Vec<i64>, links: Vec<i64>) -> Vec<i64> {
    if ds.is_none() {
        links
    } else {
        let d = head(ds);
        let u = cand.get(d);
        xa_air_ra_ccd_links(tail(ds), cand, cnt, if ((al_vec_ref(cnt, d) == 1) && (al_vec_ref(cnt, u) == 1)) {
            i64_vec_set(links, d, u)
        } else {
            links
        })
    }
}

/// Same 64-hop cutoff as the checker, including cycles and exactly-64-hop paths to a terminal root.
// local
fn xa_air_ra_ccd_follow(v: i64, links: Vec<i64>, k: i64) -> i64 {
    let u = al_vec_ref(links, v);
    if (u < 0) {
        v
    } else if (k <= 0) {
        -1
    } else {
        xa_air_ra_ccd_follow(u, links, al_wrap((k - 1)))
    }
}

/// Looks up qualifying copy roots in the dense link table; emits events in the same order as the sparse walk.
// local
fn xa_air_ra_ccd_roots(ds: Val, links: Vec<i64>, acc: Val) -> Val {
    if ds.is_none() {
        acc
    } else {
        let d = head(ds);
        let u = al_vec_ref(links, d);
        let r = (if (u < 0) { -1 } else { xa_air_ra_ccd_follow(u, links, 63) });
        xa_air_ra_ccd_roots(tail(ds), links, (if (r < 0) { acc } else { cons(cons(d, r), acc) }))
    }
}

/// Copy-class roots as vid-sorted `(vid . root)` events from the candidate copies `cand` (`d -> u`: a copy op with one
/// def and one use, collected by the interval walk with their defs in `cand-l`). Use dense tables only for in-range IDs
/// and sufficiently many candidates to amortize initialization; preserve the sparse walk for all other cases.
pub fn xa_air_ra_cc_roots(cand: Val, cand_l: Val, dlist: Val, n: Val) -> Val {
    if cand_l.is_none() {
        None
    } else {
        xa_air_ra_sort_car(if ((n <= 4000) && al_truthy(xa_air_ra_ccd_ok_p(cand_l, cand, n))) {
            {
                let cnt = xa_air_ra_ccd_count(dlist, n, xa_air_ra_ccd_want(cand_l, cand, vec![-1; (n) as usize]));
                if pairp(tail(tail(tail(tail(cand_l))))) {
                    xa_air_ra_ccd_roots(cand_l, xa_air_ra_ccd_links(cand_l, cand, cnt, vec![-1; (n) as usize]), None)
                } else {
                    xa_air_ra_cc_roots_loop(cand_l, cand, cnt, None)
                }
            }
        } else {
            xa_air_ra_cc_roots_loop(cand_l, cand, xa_air_ra_cc_count_list(dlist, xa_air_ra_cc_want(cand_l, cand, HashMap::new())), None)
        })
    }
}

/// Next sparse-table level from `v`: `w[i] = v[i] | v[i + half]` for i in [0, n - half).
pub fn xa_air_ra_st_level(v: Val, half: Val, i: Val, n: Val, acc: Val) -> Val {
    if (al_wrap((i + half)) >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_ra_st_level(v, half, al_wrap((i + 1)), n, cons((al_vec_ref(v, i) | al_vec_ref(v, al_wrap((i + half)))), acc))
    }
}

/// Remaining levels from `prev` (level j-1, `half` = 2^(j-1)) while the next one is non-empty.
pub fn xa_air_ra_st_build_loop(prev: Val, half: Val, acc: Val) -> Val {
    if (half >= prev.len()) {
        reverse(acc)
    } else {
        let w = xa_air_ra_st_level(prev, half, 0, prev.len(), None);
        xa_air_ra_st_build_loop(w, al_wrap((half * 2)), cons(w, acc))
    }
}

/// Range-OR sparse table of fixnum vector `v`: a vector of levels, level j holding the OR of each window of 2^j elements.
pub fn xa_air_ra_st_build(v: Val) -> Val {
    xa_air_list_to_vec(xa_air_ra_st_build_loop(v, 1, vec![v]))
}

/// floor(log2 n) for n >= 1.
pub fn xa_air_ra_ilog2(n: Val, acc: Val) -> Val {
    if (n <= 1) {
        acc
    } else {
        xa_air_ra_ilog2((n >> 1), al_wrap((acc + 1)))
    }
}

/// OR of the table's base elements [lo, hi) (lo < hi) from two overlapping power-of-two windows,
/// fast-pathing lengths 1 and 2 without computing ilog2.
pub fn xa_air_ra_st_query(st: Val, lo: Val, hi: Val) -> Val {
    let d = al_wrap((hi - lo));
    if (d == 1) {
        al_vec_ref(st[0], lo)
    } else if (d == 2) {
        let lv0 = st[0];
        (al_vec_ref(lv0, lo) | al_vec_ref(lv0, al_wrap((lo + 1))))
    } else {
        let j = xa_air_ra_ilog2(d, 0);
        let lv = al_vec_ref(st, j);
        (al_vec_ref(lv, lo) | al_vec_ref(lv, al_wrap((hi - al_wrap((1 << (j & 63)))))))
    }
}

/// Packs kind bits (low 4 bits) and clobber register mask (bits 4..) per interesting position into one 61-bit fixnum.
pub fn xa_air_ra_xq_packed_vals(ipv: Val, kv: Val, k: Val, n: Val, csp_v: Val, pos_mask: Val, caller: Val, acc: Val) -> Val {
    if (k >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let p = al_vec_ref(ipv, k);
        let m0 = (if al_truthy(xa_air_ra_vec_has_p(csp_v, p)) { caller } else { 0 });
        let pm = (if pos_mask.is_none() { None } else { pos_mask.get(p) });
        let mk = (if pm.is_none() { m0 } else { (m0 | pm) });
        xa_air_ra_xq_packed_vals(ipv, kv, al_wrap((k + 1)), n, csp_v, pos_mask, caller, cons((al_wrap((mk << 4)) | al_vec_ref(kv, k)), acc))
    }
}

/// Clobber masks of the interesting positions `ipv[k..n)`: every caller-saved register at a call or default safepoint
/// (`csp-v`), plus the registers explicitly clobbered there (`pos-mask`, nil when none).
pub fn xa_air_ra_xq_pos_masks(ipv: Val, k: Val, n: Val, csp_v: Val, pos_mask: Val, caller: Val, acc: Val) -> Val {
    if (k >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let p = al_vec_ref(ipv, k);
        let m0 = (if al_truthy(xa_air_ra_vec_has_p(csp_v, p)) { caller } else { 0 });
        let pm = (if pos_mask.is_none() { None } else { pos_mask.get(p) });
        xa_air_ra_xq_pos_masks(ipv, al_wrap((k + 1)), n, csp_v, pos_mask, caller, cons((if pm.is_none() { m0 } else { (m0 | pm) }), acc))
    }
}

/// Fills the next-position table in place for positions `p..maxp`: `nv[p]` is the index of the first interesting
/// position of `ipv` above `p`.
// local
// !unique: nv: !i64-vec, -> !i64-vec
fn xa_air_ra_xq_next_fill(nv: Vec<i64>, ipv: Val, n: Val, k: Val, p: Val, maxp: Val) -> Vec<i64> {
    if (p > maxp) {
        nv
    } else if ((k < n) && (al_vec_ref(ipv, k) <= p)) {
        xa_air_ra_xq_next_fill(nv, ipv, n, al_wrap((k + 1)), p, maxp)
    } else {
        xa_air_ra_xq_next_fill(i64_vec_set(nv, p, k), ipv, n, k, al_wrap((p + 1)), maxp)
    }
}

/// Compact crossing context `(vec ipv n table-a table-b nil next-v)`, `next-v` an i64-vec: when the target has <= 56
/// numbered registers (both x86-64 and AArch64), packs `(mask << 4) | kind` into one sparse table (`table-b = nil`) to
/// halve build/query work.
pub fn xa_air_ra_xq_context(xpc: Val, clob_map: Val, target: Val, maxp: Val) -> Val {
    let ipv = xpc[0];
    let kv = xpc[1];
    let n = ipv.len();
    let exp_m = clob_map[2];
    let pos_mask = if (exp_m.len() == 0) {
        None
    } else {
        xa_air_ra_lx_pos_masks(map_keys(exp_m), exp_m, xa_air_ra_tgt_reg_idx_map(target), HashMap::new())
    };
    let csp_v = clob_map[1];
    let caller = xa_air_ra_tgt_caller_mask(target);
    let next_v = xa_air_ra_xq_next_fill(vec![0; ((if (maxp < 0) { 0 } else { al_wrap((maxp + 1)) })) as usize], ipv, n, 0, 0, maxp);
    if (xa_air_ra_tgt_reg_names(target).len() <= 56) {
        vec![
            ipv,
            n,
            xa_air_ra_st_build(xa_air_ra_xq_packed_vals(ipv, kv, 0, n, csp_v, pos_mask, caller, None)),
            None,
            None,
            next_v
        ]
    } else {
        vec![
            ipv,
            n,
            xa_air_ra_st_build(kv),
            xa_air_ra_st_build(xa_air_ra_xq_pos_masks(ipv, 0, n, csp_v, pos_mask, caller, None)),
            None,
            next_v
        ]
    }
}

/// Queries the packed `(mask << 4) | kind` sparse table over ascending live ranges, accumulating OR in `acc`.
pub fn xa_air_ra_xq_ranges_packed(rs: Val, nv: Val, pt: Val, acc: Val) -> Val {
    if rs.is_none() {
        if (acc == 0) {
            None
        } else {
            cons((acc & 15), (acc >> 4))
        }
    } else {
        let r0 = head(rs);
        let lo = head(r0);
        let hi = tail(r0);
        if (al_wrap((hi - lo)) < 2) {
            xa_air_ra_xq_ranges_packed(tail(rs), nv, pt, acc)
        } else {
            let k0 = al_vec_ref(nv, lo);
            let k1 = al_vec_ref(nv, al_wrap((hi - 1)));
            xa_air_ra_xq_ranges_packed(tail(rs), nv, pt, (if (k0 < k1) { (acc | xa_air_ra_st_query(pt, k0, k1)) } else { acc }))
        }
    }
}

/// Queries the kinds and clobber mask strictly inside the live ranges; returns `(bits . mask)` or nil.
/// When `mt` is nil, `kt` is a single packed `(mask << 4) | kind` sparse table.
pub fn xa_air_ra_xq_ranges(rs: Val, nv: Val, kt: Val, mt: Val, bits: Val, mask: Val) -> Val {
    if mt.is_none() {
        if (pairp(rs) && tail(rs).is_none()) {
            let r0 = head(rs);
            let lo = head(r0);
            let hi = tail(r0);
            if (al_wrap((hi - lo)) < 2) {
                None
            } else {
                let k0 = al_vec_ref(nv, lo);
                let k1 = al_vec_ref(nv, al_wrap((hi - 1)));
                if (k0 < k1) {
                    let pv = xa_air_ra_st_query(kt, k0, k1);
                    if (pv == 0) {
                        None
                    } else {
                        cons((pv & 15), (pv >> 4))
                    }
                } else {
                    None
                }
            }
        } else {
            xa_air_ra_xq_ranges_packed(rs, nv, kt, 0)
        }
    } else if rs.is_none() {
        if (bits == 0) {
            None
        } else {
            cons(bits, mask)
        }
    } else {
        let lo = head(head(rs));
        let hi = tail(head(rs));
        if (al_wrap((hi - lo)) < 2) {
            xa_air_ra_xq_ranges(tail(rs), nv, kt, mt, bits, mask)
        } else {
            let k0 = al_vec_ref(nv, lo);
            let k1 = al_vec_ref(nv, al_wrap((hi - 1)));
            if (k0 < k1) {
                xa_air_ra_xq_ranges(tail(rs), nv, kt, mt, (bits | xa_air_ra_st_query(kt, k0, k1)), (mask | xa_air_ra_st_query(mt, k0, k1)))
            } else {
                xa_air_ra_xq_ranges(tail(rs), nv, kt, mt, bits, mask)
            }
        }
    }
}

/// Cold-safepoint positions of the sorted vector `cv` strictly inside the ascending ranges `rs`, ascending.
pub fn xa_air_ra_xq_csps(rs: Val, cv: Val, acc: Val) -> Val {
    if rs.is_none() {
        reverse(acc)
    } else {
        xa_air_ra_xq_csps(tail(rs), cv, xa_air_ra_xq_csps_scan(cv, xa_air_ra_vec_first_gt(cv, head(head(rs)), 0, cv.len()), tail(head(rs)), acc))
    }
}

/// Prepends the positions `cv[k..]` below `hi`.
pub fn xa_air_ra_xq_csps_scan(cv: Val, k: Val, hi: Val, acc: Val) -> Val {
    if ((k >= cv.len()) || (al_vec_ref(cv, k) >= hi)) {
        acc
    } else {
        xa_air_ra_xq_csps_scan(cv, al_wrap((k + 1)), hi, cons(al_vec_ref(cv, k), acc))
    }
}

/// True when the interval is live across some call, safepoint or clobbering instruction (compact, list or span form).
pub fn xa_air_ra_iv_crosses_any_p(iv: Val) -> Val {
    (!xa_air_ra_iv_xp(iv).is_none())
}

/// Folds vid-sorted hint events into a map `vid -> hint` (`kind`: 'first, 'tied, 'uniq or 'segs; the fallback for vregs
/// whose ids are not their indices).
pub fn xa_air_ra_ev_to_map(evs: Val, kind: Val, m: Val) -> Val {
    if evs.is_none() {
        m
    } else {
        let vid = head(head(evs));
        let v = (if al_eq(kind, sym("tied")) { xa_air_ra_ev_tied(evs, vid, None) } else { (if al_eq(kind, sym("uniq")) { xa_air_ra_ev_uniq(evs, vid, None) } else { (if al_eq(kind, sym("segs")) { xa_air_ra_lseg_take(evs, vid, None) } else { xa_air_ra_ev_first(evs, vid) }) }) });
        xa_air_ra_ev_to_map(xa_air_ra_ev_drop_eq(evs, vid), kind, (if v.is_none() { m } else { map_put(m, vid, v) }))
    }
}

/// Materializes the final list of interval records with hole-aware safepoint/call crossing flags and crossed positions
/// (compact form with a clobber mask when `xq-mode` is set: `xq` the compact context, or nil without interesting
/// positions; such records also carry the secondary tie in slot 17). The fixed/tied/edge-copy/copy-root/secondary-tie
/// hints `fe te ie oe ce t2e` and the local range segments `le` are vid-sorted event lists zipped in vreg order while
/// `zip-p` (returning 'restart at the first vreg whose id is not its index), else maps of the folded hints.
// local
fn xa_air_ra_iv_build_list_loop(vregs: Vec<Val>, i: i64, n: i64, spans: Val, arena_m: Val, must_spill_m: Val, xpc: Val, rng: Val, has_arena: Val, has_ms: Val, xq_mode: Val, xq: Val, zip_p: Val, fe: Val, te: Val, ie: Val, oe: Val, ce: Val, le: Val, t2e: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let vr = al_vec_ref(vregs, i);
        let vid = vr[0];
        let rep = vr[2];
        let rent = (if rng.is_none() { None } else { rng.get(vid) });
        let l_p = (if al_truthy(zip_p) { (pairp(le) && (head(head(le)) == vid)) } else { None });
        let locs = (if al_truthy(l_p) { xa_air_ra_lseg_take(le, vid, None) } else { (if al_truthy(zip_p) { None } else { le.get(vid) }) });
        let rj = (if rng.is_none() { None } else { xa_air_ra_rng_join(rent, locs) });
        let rr = (if rj.is_none() { None } else { head(rj) });
        let sph = (if rng.is_none() { spans.get(vid) } else { None });
        let s = (if pairp(rr) { head(head(rr)) } else { (if sph.is_none() { -1 } else { head(sph) }) });
        let e = (if pairp(rr) { tail(rj) } else { (if sph.is_none() { -1 } else { tail(sph) }) });
        let rs = (if pairp(rr) { rr } else { (if (s < 0) { None } else { vec![cons(s, e)] }) });
        let xr = (if al_truthy(xq_mode) { if (xq.is_none() || (s < 0)) {
            None
        } else {
            xa_air_ra_xq_ranges(rs, xq[5], xq[2], xq[3], 0, 0)
        } } else { (if (xpc.is_none() || (s < 0)) { cons(0, None) } else { {
            let ipv = xpc[0];
            xa_air_ra_xp_ranges(rs, ipv, xpc[1], ipv.len(), 0, None)
        } }) });
        let kbits = (if xr.is_none() { 0 } else { head(xr) });
        let cross_sp = (!((kbits & 1) == 0));
        let cross_call = (
            (!((kbits & 2) == 0)) ||
            ((!((kbits & 4) == 0)) && al_eq(xa_air_ra_rep_kind(rep), sym("simd")))
        );
        let xp = if al_truthy(xq_mode) {
            (if xr.is_none() { None } else { (if ((kbits & 4) == 0) { sym("crossed") } else { sym("csp") }) })
        } else {
            tail(xr)
        };
        let f_p = (if al_truthy(zip_p) { (pairp(fe) && (head(head(fe)) == vid)) } else { None });
        let t_p = (if al_truthy(zip_p) { (pairp(te) && (head(head(te)) == vid)) } else { None });
        let i_p = (if al_truthy(zip_p) { (pairp(ie) && (head(head(ie)) == vid)) } else { None });
        let o_p = (if al_truthy(zip_p) { (pairp(oe) && (head(head(oe)) == vid)) } else { None });
        let c_p = (if al_truthy(zip_p) { (pairp(ce) && (head(head(ce)) == vid)) } else { None });
        let fh = (if al_truthy(f_p) { tail(head(fe)) } else { (if al_truthy(zip_p) { None } else { fe.get(vid) }) });
        let th = (if al_truthy(t_p) { xa_air_ra_ev_tied(te, vid, None) } else { (if al_truthy(zip_p) { None } else { te.get(vid) }) });
        let ah = (if al_truthy(has_arena) { arena_m.get(vid) } else { None });
        let msh = (if al_truthy(has_ms) { must_spill_m.contains_key(vid) } else { None });
        let ein = (if al_truthy(i_p) { xa_air_ra_ev_uniq(ie, vid, None) } else { (if al_truthy(zip_p) { None } else { ie.get(vid) }) });
        let eout = (if al_truthy(o_p) { xa_air_ra_ev_uniq(oe, vid, None) } else { (if al_truthy(zip_p) { None } else { oe.get(vid) }) });
        let cr = (if al_truthy(c_p) { tail(head(ce)) } else { (if al_truthy(zip_p) { None } else { ce.get(vid) }) });
        let t2_p = (if al_truthy(zip_p) { (pairp(t2e) && (head(head(t2e)) == vid)) } else { None });
        let t2 = (if al_truthy(t2_p) { tail(head(t2e)) } else { (if al_truthy(zip_p) { None } else { t2e.get(vid) }) });
        if (al_truthy(zip_p) && (!(vid == i))) {
            sym("restart")
        } else {
            xa_air_ra_iv_build_list_loop(vregs, al_wrap((i + 1)), n, spans, arena_m, must_spill_m, xpc, rng, has_arena, has_ms, xq_mode, xq, zip_p, (if al_truthy(f_p) { xa_air_ra_ev_drop_eq(tail(fe), vid) } else { fe }), (if al_truthy(t_p) { xa_air_ra_ev_drop_eq(tail(te), vid) } else { te }), (if al_truthy(i_p) { xa_air_ra_ev_drop_eq(tail(ie), vid) } else { ie }), (if al_truthy(o_p) { xa_air_ra_ev_drop_eq(tail(oe), vid) } else { oe }), (if al_truthy(c_p) { xa_air_ra_ev_drop_eq(tail(ce), vid) } else { ce }), (if al_truthy(l_p) { xa_air_ra_ev_drop_eq(tail(le), vid) } else { le }), (if al_truthy(t2_p) { xa_air_ra_ev_drop_eq(tail(t2e), vid) } else { t2e }), cons(
                if al_truthy(xq_mode) {
                    vec![
                        vid,
                        rep,
                        s,
                        e,
                        cross_sp,
                        cross_call,
                        fh,
                        th,
                        ah,
                        msh,
                        None,
                        xp,
                        ein,
                        eout,
                        rs,
                        cr,
                        (if xr.is_none() { 0 } else { tail(xr) }),
                        t2
                    ]
                } else {
                    vec![vid, rep, s, e, cross_sp, cross_call, fh, th, ah, msh, None, xp, ein, eout, rs, cr]
                },
                acc
            ))
        }
    }
}

/// Builds full `ra-ivinfo` (intervals, flag ranges, safepoints, calls, clobbers, arena exits), with a fast single-block bypass.
pub fn xa_air_ra_build_intervals_core(mfn: Val, order: Val, live_in: Val, live_out: Val, single_blk_p: Val) -> Val {
    xa_air_ra_build_intervals_tgt(mfn, order, live_in, live_out, single_blk_p, None)
}

/// xa-air-ra-build-intervals-core for the allocator of `target` (nil: the checker's explicit records): the records get
/// the compact crossing form with clobber masks and the bundle carries the clobber structure (slot 12).
/// When `has-arena-p` is nil, skips the whole-function arena-CFG scan.
pub fn xa_air_ra_build_intervals_tgt_opt(mfn: Val, order: Val, live_in: Val, live_out: Val, single_blk_p: Val, target: Val, has_arena_p: Val) -> Val {
    let vregs = mfn[2];
    let blks = mfn[3];
    let acfg = (if (!al_truthy(has_arena_p)) { cons(HashMap::new(), HashMap::new()) } else { (if al_truthy(single_blk_p) { {
        let minsts0 = blks[0][4];
        cons(
            tail(xa_air_ra_assign_arena_ids_insts(minsts0, 0, minsts0.len(), 0, 1, HashMap::new())),
            HashMap::new()
        )
    } } else { xa_air_ra_compute_arena_cfg(blks, order) }) });
    let id_map = head(acfg);
    let arena_in = tail(acfg);
    let must_spill_m = if (al_truthy(single_blk_p) || mfn[5].is_none()) {
        HashMap::new()
    } else {
        xa_air_ra_compute_must_spill_loop(blks, order, live_in, HashMap::new())
    };
    let x64_p = ((!target.is_none()) && (xa_air_ra_tgt_name(target) == "x86-64"));
    let wres = xa_air_ra_iv_walk_blks(order, blks, live_in, live_out, id_map, arena_in, 0, single_blk_p, HashMap::new(), None, None, HashMap::new(), HashMap::new(), None, None, None, None, None, None, HashMap::new(), None, None, None, None, x64_p, None);
    let arena_m = wres[3];
    let fr_list = wres[4];
    let sp_list = wres[5];
    let call_list = wres[6];
    let clob_list = wres[7];
    let ae_list = wres[8];
    let fclob_list = wres[9];
    let blk_spans = wres[10];
    let rngs = if al_truthy(single_blk_p) {
        None
    } else {
        xa_air_ra_rng_build(reverse(order), blks, live_in, live_out, blk_spans)
    };
    let rng = (if al_truthy(single_blk_p) { None } else { head(rngs) });
    let segs = (if al_truthy(single_blk_p) { None } else { tail(rngs) });
    let spans1 = if al_truthy(single_blk_p) {
        xa_air_ra_iv_rev_blks(reverse(order), blks, live_in, live_out, blk_spans, wres[0], HashMap::new())
    } else {
        None
    };
    let csp_list = wres[12];
    let xpc = xa_air_ra_xp_context(sp_list, call_list, clob_list, csp_list);
    let clob_map = if target.is_none() {
        None
    } else {
        xa_air_ra_build_clob_map(target, sp_list, call_list, clob_list)
    };
    let xq = if (target.is_none() || xpc.is_none()) {
        None
    } else {
        xa_air_ra_xq_context(xpc, clob_map, target, wres[16])
    };
    let ecp = if al_truthy(single_blk_p) {
        cons(None, None)
    } else {
        xa_air_ra_ec_partner_maps(order, blks, None, None)
    };
    let fixed_ev = xa_air_ra_sort_car(reverse(wres[1]));
    let tied_ev = xa_air_ra_sort_car(reverse(wres[2]));
    let tied2_ev = xa_air_ra_sort_car(reverse(wres[17]));
    let croots = xa_air_ra_cc_roots(wres[11], wres[15], wres[14], vregs.len());
    let nv = vregs.len();
    let has_arena = (arena_m.len() > 0);
    let has_ms = (must_spill_m.len() > 0);
    let ivs0 = xa_air_ra_iv_build_list_loop(vregs, 0, nv, spans1, arena_m, must_spill_m, xpc, rng, has_arena, has_ms, (!target.is_none()), xq, true, fixed_ev, tied_ev, head(ecp), tail(ecp), croots, segs, tied2_ev, None);
    let ivs = if al_eq(ivs0, sym("restart")) {
        xa_air_ra_iv_build_list_loop(vregs, 0, nv, spans1, arena_m, must_spill_m, xpc, rng, has_arena, has_ms, (!target.is_none()), xq, None, xa_air_ra_ev_to_map(fixed_ev, sym("first"), HashMap::new()), xa_air_ra_ev_to_map(tied_ev, sym("tied"), HashMap::new()), xa_air_ra_ev_to_map(head(ecp), sym("uniq"), HashMap::new()), xa_air_ra_ev_to_map(tail(ecp), sym("uniq"), HashMap::new()), xa_air_ra_ev_to_map(croots, sym("first"), HashMap::new()), xa_air_ra_ev_to_map(segs, sym("segs"), HashMap::new()), xa_air_ra_ev_to_map(tied2_ev, sym("first"), HashMap::new()), None)
    } else {
        ivs0
    };
    vec![
        sym("ra-ivinfo"),
        ivs,
        fr_list,
        sp_list,
        call_list,
        clob_list,
        ae_list,
        blk_spans,
        must_spill_m,
        fclob_list,
        csp_list,
        wres[13],
        clob_map
    ]
}

/// Compatibility wrapper for `xa-air-ra-build-intervals-tgt-opt` with arena scanning enabled.
pub fn xa_air_ra_build_intervals_tgt(mfn: Val, order: Val, live_in: Val, live_out: Val, single_blk_p: Val, target: Val) -> Val {
    xa_air_ra_build_intervals_tgt_opt(mfn, order, live_in, live_out, single_blk_p, target, true)
}

/// Multi-block interval-construction entry point wrapping `xa-air-ra-build-intervals-core`.
pub fn xa_air_ra_build_intervals(mfn: Val, order: Val, live_in: Val, live_out: Val) -> Val {
    xa_air_ra_build_intervals_core(mfn, order, live_in, live_out, None)
}

/// Returns true when a parallel-copy location is a stack/memory slot (`gc-slot`, `raw-slot`, `simd-slot`, or `scratch-slot`).
pub fn xa_air_ra_parcopy_slot_p(loc: Val) -> Val {
    (
        pairp(loc) &&
        (
            al_eq(head(loc), sym("gc-slot")) ||
            (
                al_eq(head(loc), sym("raw-slot")) ||
                (al_eq(head(loc), sym("simd-slot")) || al_eq(head(loc), sym("scratch-slot")))
            )
        )
    )
}

/// Prefix-matching helper used to classify FP and SIMD register names (non-allocating).
pub fn xa_air_ra_parcopy_starts_with_p(s: Val, pfx: Val) -> Val {
    string_eq_at(s, 0, pfx)
}

/// Checks whether an ASCII code point is a decimal digit `'0'..'9'`.
pub fn xa_air_ra_parcopy_digit_p(cc: Val) -> Val {
    ((cc >= 48) && (cc <= 57))
}

/// Identifies scalar/vector FP register names (`xmm*` on x86-64, `d<digit>*` on AArch64).
pub fn xa_air_ra_parcopy_fp_reg_p(loc: Val) -> Val {
    if stringp(loc) {
        al_or(
            xa_air_ra_parcopy_starts_with_p(loc, "xmm"),
            || if (loc.len() >= 2) {
                (if (al_at(loc, 0) == 100) { xa_air_ra_parcopy_digit_p(al_at(loc, 1)) } else { None })
            } else {
                None
            }
        )
    } else {
        None
    }
}

/// Identifies 128-bit+ SIMD locations (tagged SIMD slots, `ymm*`/`zmm*`, or AArch64 `q*`/`v*` regs).
pub fn xa_air_ra_parcopy_simd_loc_p(loc: Val) -> Val {
    if pairp(loc) {
        (
            al_eq(head(loc), sym("simd-slot")) ||
            (
                al_eq(head(loc), sym("raw-slot")) &&
                (pairp(tail(tail(loc))) && al_eq(nth(2, loc), sym("simd")))
            )
        )
    } else if stringp(loc) {
        al_or(
            xa_air_ra_parcopy_starts_with_p(loc, "ymm"),
            || al_or(
                xa_air_ra_parcopy_starts_with_p(loc, "zmm"),
                || if (loc.len() >= 2) {
                    if ((al_at(loc, 0) == 113) || (al_at(loc, 0) == 118)) {
                        xa_air_ra_parcopy_digit_p(al_at(loc, 1))
                    } else {
                        None
                    }
                } else {
                    None
                }
            )
        )
    } else {
        None
    }
}

/// True when the list `xs` has at most `k` elements; walks at most k+1 cells.
pub fn xa_air_ra_len_le_p(xs: Val, k: Val) -> Val {
    if xs.is_none() {
        true
    } else if (k <= 0) {
        None
    } else {
        xa_air_ra_len_le_p(tail(xs), al_wrap((k - 1)))
    }
}

/// xa-air-ra-parcopy-validate for a short copy list: the destinations seen so far live in a list compared with `equal`,
/// as the map keys compare, so the verdict and its order are unchanged without hashing every location.
pub fn xa_air_ra_parcopy_validate_l(copies: Val, tmp_reg: Val, seen: Val) -> Val {
    if copies.is_none() {
        None
    } else {
        let p = head(copies);
        let d = head(p);
        let s = tail(p);
        if ((d == tmp_reg) || (s == tmp_reg)) {
            vec![sym("err"), concat("parcopy tmp-reg conflict: ", format_sexp(tmp_reg))]
        } else if al_truthy(xa_air_ra_in_list_p(d, seen)) {
            vec![sym("err"), concat("parcopy duplicate destination: ", format_sexp(d))]
        } else {
            xa_air_ra_parcopy_validate_l(tail(copies), tmp_reg, cons(d, seen))
        }
    }
}

/// Rejects parallel copies that touch the reserved cycle-break temp register or assign the same destination twice.
pub fn xa_air_ra_parcopy_validate(copies: Val, tmp_reg: Val, dsts: Val) -> Val {
    if copies.is_none() {
        None
    } else {
        let p = head(copies);
        let d = head(p);
        let s = tail(p);
        if ((d == tmp_reg) || (s == tmp_reg)) {
            vec![sym("err"), concat("parcopy tmp-reg conflict: ", format_sexp(tmp_reg))]
        } else if dsts.contains_key(d) {
            vec![sym("err"), concat("parcopy duplicate destination: ", format_sexp(d))]
        } else {
            xa_air_ra_parcopy_validate(tail(copies), tmp_reg, map_put(dsts, d, true))
        }
    }
}

/// Drops trivial `dst == src` identity moves before parallel-copy scheduling.
pub fn xa_air_ra_parcopy_filter_self(copies: Val, acc: Val) -> Val {
    if copies.is_none() {
        reverse(acc)
    } else {
        let p = head(copies);
        let d = head(p);
        let s = tail(p);
        if (d == s) {
            xa_air_ra_parcopy_filter_self(tail(copies), acc)
        } else {
            xa_air_ra_parcopy_filter_self(tail(copies), cons(p, acc))
        }
    }
}

/// Classifies any location belonging to the unified FP/SIMD register-and-slot partition: SIMD slots and the register
/// names `xmm*`/`ymm*`/`zmm*` and `d`/`q`/`v` followed by a digit (`simd-loc-p` or `fp-reg-p`, dispatched on the
/// first character so general-purpose register names cost one test).
pub fn xa_air_ra_parcopy_fp_simd_p(loc: Val) -> Val {
    if pairp(loc) {
        xa_air_ra_parcopy_simd_loc_p(loc)
    } else if stringp(loc) {
        let n = loc.len();
        if (n == 0) {
            None
        } else {
            let c0 = al_at(loc, 0);
            if (c0 == 120) {
                xa_air_ra_parcopy_starts_with_p(loc, "xmm")
            } else if (c0 == 121) {
                xa_air_ra_parcopy_starts_with_p(loc, "ymm")
            } else if (c0 == 122) {
                xa_air_ra_parcopy_starts_with_p(loc, "zmm")
            } else if ((c0 == 113) || (c0 == 118) || (c0 == 100)) {
                (if (n >= 2) { xa_air_ra_parcopy_digit_p(al_at(loc, 1)) } else { None })
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Checks whether an FP/SIMD copy partition touches any 16-byte SIMD location to select wide scratch temporaries.
pub fn xa_air_ra_parcopy_has_simd_p(copies: Val) -> Val {
    if copies.is_none() {
        None
    } else if (al_truthy(xa_air_ra_parcopy_simd_loc_p(head(head(copies)))) ||
        al_truthy(xa_air_ra_parcopy_simd_loc_p(tail(head(copies))))) {
        true
    } else {
        xa_air_ra_parcopy_has_simd_p(tail(copies))
    }
}

/// Checks whether a copy partition names a 256-bit "ymm" register (x86-64 edges carrying AVX vectors), whose cycles
/// must break through the 32-byte `ymm-tmp` rather than a 16-byte temp.
pub fn xa_air_ra_parcopy_has_ymm_p(copies: Val) -> Val {
    if copies.is_none() {
        None
    } else if ((stringp(head(head(copies))) &&
            al_truthy(xa_air_ra_parcopy_starts_with_p(head(head(copies)), "ymm"))) ||
        (stringp(tail(head(copies))) &&
            al_truthy(xa_air_ra_parcopy_starts_with_p(tail(head(copies)), "ymm")))) {
        true
    } else {
        xa_air_ra_parcopy_has_ymm_p(tail(copies))
    }
}

/// Splits parallel copies into initial FP/SIMD and GPR buckets while seeding the set of FP/SIMD-touched locations.
pub fn xa_air_ra_parcopy_seed(copies: Val, fp_locs: Val, fp_simd_acc: Val, gpr_acc: Val) -> Val {
    if copies.is_none() {
        vec![fp_locs, fp_simd_acc, reverse(gpr_acc)]
    } else {
        let p = head(copies);
        let d = head(p);
        let s = tail(p);
        if (al_truthy(xa_air_ra_parcopy_fp_simd_p(d)) || al_truthy(xa_air_ra_parcopy_fp_simd_p(s))) {
            xa_air_ra_parcopy_seed(tail(copies), map_put(map_put(fp_locs, d, true), s, true), cons(p, fp_simd_acc), gpr_acc)
        } else {
            xa_air_ra_parcopy_seed(tail(copies), fp_locs, fp_simd_acc, cons(p, gpr_acc))
        }
    }
}

/// Iterates transitive closure over shared slots so any move touching an FP/SIMD-connected slot stays in the FP/SIMD partition.
pub fn xa_air_ra_parcopy_expand(rem: Val, fp_locs: Val, fp_simd_acc: Val, gpr_acc: Val, changed: Val) -> Val {
    if rem.is_none() {
        if al_truthy(changed) {
            xa_air_ra_parcopy_expand(reverse(gpr_acc), fp_locs, fp_simd_acc, None, None)
        } else {
            vec![reverse(gpr_acc), reverse(fp_simd_acc)]
        }
    } else {
        let p = head(rem);
        let d = head(p);
        let s = tail(p);
        if (fp_locs.contains_key(d) || fp_locs.contains_key(s)) {
            xa_air_ra_parcopy_expand(tail(rem), map_put(map_put(fp_locs, d, true), s, true), cons(p, fp_simd_acc), gpr_acc, true)
        } else {
            xa_air_ra_parcopy_expand(tail(rem), fp_locs, fp_simd_acc, cons(p, gpr_acc), changed)
        }
    }
}

/// Partition GPR vs unified FP/SIMD moves (with transitive slot-closure so shared raw-slots stay together); without an
/// FP/SIMD move no location can join that partition, so the closure is skipped.
pub fn xa_air_ra_parcopy_partition(copies: Val) -> Val {
    let seeded = xa_air_ra_parcopy_seed(copies, HashMap::new(), None, None);
    if (nth(1, seeded)).is_none() {
        vec![nth(2, seeded), None]
    } else {
        xa_air_ra_parcopy_expand(nth(2, seeded), nth(0, seeded), nth(1, seeded), None, None)
    }
}

/// Counts how many pending parallel copies still read each source location to find safe overwrite targets.
pub fn xa_air_ra_parcopy_src_counts(rem: Val, counts: Val) -> Val {
    if rem.is_none() {
        counts
    } else {
        let s = tail(head(rem));
        let c0 = counts.get(s);
        let c = (if c0.is_none() { 0 } else { c0 });
        xa_air_ra_parcopy_src_counts(tail(rem), map_put(counts, s, al_wrap((c + 1))))
    }
}

/// Finds a pending copy whose destination has zero remaining readers so it can be emitted without clobbering live inputs.
pub fn xa_air_ra_parcopy_find_ready(rem: Val, counts: Val, prev_rev: Val) -> Val {
    if rem.is_none() {
        None
    } else {
        let p = head(rem);
        let d = head(p);
        let c0 = counts.get(d);
        let c = (if c0.is_none() { 0 } else { c0 });
        if (c == 0) {
            cons(p, xa_rev_prepend(prev_rev, tail(rem)))
        } else {
            xa_air_ra_parcopy_find_ready(tail(rem), counts, cons(p, prev_rev))
        }
    }
}

/// True when some pending copy of `rem` reads location `d`.
pub fn xa_air_ra_parcopy_read_p(rem: Val, d: Val) -> Val {
    if rem.is_none() {
        None
    } else if (tail(head(rem)) == d) {
        true
    } else {
        xa_air_ra_parcopy_read_p(tail(rem), d)
    }
}

/// xa-air-ra-parcopy-find-ready for a short pending list `all`: a copy is ready when no pending copy reads its
/// destination (a zero source count), found by scanning instead of building the count map; same pick and order.
pub fn xa_air_ra_parcopy_find_ready_l(rem: Val, all: Val, prev_rev: Val) -> Val {
    if rem.is_none() {
        None
    } else {
        let p = head(rem);
        if al_truthy(xa_air_ra_parcopy_read_p(all, head(p))) {
            xa_air_ra_parcopy_find_ready_l(tail(rem), all, cons(p, prev_rev))
        } else {
            cons(p, xa_rev_prepend(prev_rev, tail(rem)))
        }
    }
}

/// Picks a slot-targeted copy within a cycle so x86-64 can break memory cycles via `scratch-slot` instead of starving `r11`.
pub fn xa_air_ra_parcopy_find_slot_pair(rem: Val) -> Val {
    if rem.is_none() {
        None
    } else if al_truthy(xa_air_ra_parcopy_slot_p(head(head(rem)))) {
        head(rem)
    } else {
        xa_air_ra_parcopy_find_slot_pair(tail(rem))
    }
}

/// Redirects all pending copies reading `old-src` to read from the cycle-break temporary `new-src`.
pub fn xa_air_ra_parcopy_rewrite_src(rem: Val, old_src: Val, new_src: Val, acc: Val) -> Val {
    if rem.is_none() {
        reverse(acc)
    } else {
        let p = head(rem);
        if (tail(p) == old_src) {
            xa_air_ra_parcopy_rewrite_src(tail(rem), old_src, new_src, cons(cons(head(p), new_src), acc))
        } else {
            xa_air_ra_parcopy_rewrite_src(tail(rem), old_src, new_src, cons(p, acc))
        }
    }
}

/// Emit move lowering mem-to-mem via `mem-tmp` (never emitting mem-to-mem directly!)
pub fn xa_air_ra_parcopy_emit_mov(dst: Val, src: Val, mem_tmp: Val, acc: Val) -> Val {
    if (al_truthy(xa_air_ra_parcopy_slot_p(dst)) && al_truthy(xa_air_ra_parcopy_slot_p(src))) {
        cons(vec![sym("mov"), dst, mem_tmp], cons(vec![sym("mov"), mem_tmp, src], acc))
    } else {
        cons(vec![sym("mov"), dst, src], acc)
    }
}

/// Sequentializes a register-class copy partition by emitting ready moves and breaking remaining cycles with bounded steps.
pub fn xa_air_ra_parcopy_loop(rem: Val, cycle_tmp: Val, mem_tmp: Val, slot_cycle_tmp: Val, steps: Val, max_steps: Val, acc: Val) -> Val {
    if rem.is_none() {
        reverse(acc)
    } else if (steps >= max_steps) {
        vec![sym("err"), "parcopy iteration cap exceeded"]
    } else {
        let ready = if al_truthy(xa_air_ra_len_le_p(rem, 8)) {
            xa_air_ra_parcopy_find_ready_l(rem, rem, None)
        } else {
            xa_air_ra_parcopy_find_ready(rem, xa_air_ra_parcopy_src_counts(rem, HashMap::new()), None)
        };
        if (!ready.is_none()) {
            let p = head(ready);
            let nrem = tail(ready);
            xa_air_ra_parcopy_loop(nrem, cycle_tmp, mem_tmp, slot_cycle_tmp, al_wrap((steps + 1)), max_steps, xa_air_ra_parcopy_emit_mov(head(p), tail(p), mem_tmp, acc))
        } else {
            let slot_p = xa_air_ra_parcopy_find_slot_pair(rem);
            let use_slot_break = ((!slot_p.is_none()) && (!slot_cycle_tmp.is_none()));
            let p0 = (if al_truthy(use_slot_break) { slot_p } else { head(rem) });
            let d0 = head(p0);
            let ctmp = (if al_truthy(use_slot_break) { slot_cycle_tmp } else { cycle_tmp });
            let nrem = xa_air_ra_parcopy_rewrite_src(rem, d0, ctmp, None);
            let acc1 = xa_air_ra_parcopy_emit_mov(ctmp, d0, mem_tmp, acc);
            xa_air_ra_parcopy_loop(nrem, cycle_tmp, mem_tmp, slot_cycle_tmp, al_wrap((steps + 1)), max_steps, acc1)
        }
    }
}

/// Runs the parallel-copy scheduler on one non-empty class partition with a `4*(N+1)` step bound.
pub fn xa_air_ra_parcopy_run_part(part: Val, cycle_tmp: Val, mem_tmp: Val, slot_cycle_tmp: Val) -> Val {
    if part.is_none() {
        None
    } else {
        xa_air_ra_parcopy_loop(part, cycle_tmp, mem_tmp, slot_cycle_tmp, 0, al_wrap((4 * al_wrap((1 + xa_list_len(part))))), None)
    }
}

/// Top-level parallel-copy resolver validating inputs, partitioning GPR vs FP/SIMD copies, and emitting mem-to-mem-free moves.
pub fn xa_air_ra_resolve_parcopy(copies: Val, tmp_reg: Val) -> Val {
    let verr = if al_truthy(xa_air_ra_len_le_p(copies, 8)) {
        xa_air_ra_parcopy_validate_l(copies, tmp_reg, None)
    } else {
        xa_air_ra_parcopy_validate(copies, tmp_reg, HashMap::new())
    };
    if (!verr.is_none()) {
        verr
    } else {
        let filtered = xa_air_ra_parcopy_filter_self(copies, None);
        if filtered.is_none() {
            None
        } else if tail(filtered).is_none() {
            let d = head(head(filtered));
            let s = tail(head(filtered));
            reverse(xa_air_ra_parcopy_emit_mov(d, s, (if (!(al_truthy(xa_air_ra_parcopy_fp_simd_p(d)) || al_truthy(xa_air_ra_parcopy_fp_simd_p(s)))) { (if (tmp_reg == "x16") { "x17" } else { tmp_reg }) } else { (if (al_truthy(xa_air_ra_parcopy_simd_loc_p(d)) || al_truthy(xa_air_ra_parcopy_simd_loc_p(s))) { vec![sym("simd-tmp2")] } else { vec![sym("fp-tmp2")] }) }), None))
        } else {
            let parts = xa_air_ra_parcopy_partition(filtered);
            let gpr_part = nth(0, parts);
            let fp_simd_part = nth(1, parts);
            let is_a64 = (tmp_reg == "x16");
            let gpr_mem_tmp = (if al_truthy(is_a64) { "x17" } else { tmp_reg });
            let gpr_slot_tmp = (if al_truthy(is_a64) { None } else { vec![sym("scratch-slot")] });
            let r_gpr = xa_air_ra_parcopy_run_part(gpr_part, tmp_reg, gpr_mem_tmp, gpr_slot_tmp);
            if (pairp(r_gpr) && al_eq(head(r_gpr), sym("err"))) {
                r_gpr
            } else {
                let has_ymm = xa_air_ra_parcopy_has_ymm_p(fp_simd_part);
                let has_simd = xa_air_ra_parcopy_has_simd_p(fp_simd_part);
                let fp_cycle_tmp = (if al_truthy(has_ymm) { vec![sym("ymm-tmp")] } else { (if al_truthy(has_simd) { vec![sym("simd-tmp")] } else { vec![sym("fp-tmp")] }) });
                let fp_mem_tmp = (if al_truthy(has_simd) { vec![sym("simd-tmp2")] } else { vec![sym("fp-tmp2")] });
                let r_fp_simd = xa_air_ra_parcopy_run_part(fp_simd_part, fp_cycle_tmp, fp_mem_tmp, None);
                if (pairp(r_fp_simd) && al_eq(head(r_fp_simd), sym("err"))) {
                    r_fp_simd
                } else {
                    xa_append_fast(r_gpr, r_fp_simd)
                }
            }
        }
    }
}

/// Result record:
/// (vec 'ra-result mode target-name loc-map loc-vec counted-p n-gc-slots
///      saved-roots saved-rawsave saved-fpsave raw-bytes total-frame-bytes
///      scrub-plan parcopies moves order ivinfo save-plan)
/// Accessor for the allocator mode (`'full` or `'fast`) recorded in an `ra-result`.
pub fn xa_air_ra_res_mode(r: Val) -> Val {
    r[1]
}

/// Accessor for the target architecture name recorded in an `ra-result`.
pub fn xa_air_ra_res_target_name(r: Val) -> Val {
    r[2]
}

/// Accessor for the vreg-ID-to-location map (physical register or stack slot) in an `ra-result`.
pub fn xa_air_ra_res_loc_map(r: Val) -> Val {
    r[3]
}

/// Accessor for the dense vreg-index-ordered location vector in an `ra-result`.
pub fn xa_air_ra_res_loc_vec(r: Val) -> Val {
    r[4]
}

/// Accessor for whether the function requires a GC-counted root frame.
pub fn xa_air_ra_res_counted_p(r: Val) -> Val {
    r[5]
}

/// Accessor for the total number of GC root slots (saved roots plus GC spills and alignment padding).
pub fn xa_air_ra_res_n_gc_slots(r: Val) -> Val {
    r[6]
}

/// Accessor for callee-saved root registers (paired with GC slot indices when counted, bare names otherwise).
pub fn xa_air_ra_res_saved_roots(r: Val) -> Val {
    r[7]
}

/// Accessor for callee-saved raw GPRs that must be preserved in the raw frame area.
pub fn xa_air_ra_res_saved_rawsave(r: Val) -> Val {
    r[8]
}

/// Accessor for callee-saved FP registers that must be preserved in the raw frame area.
pub fn xa_air_ra_res_saved_fpsave(r: Val) -> Val {
    r[9]
}

/// Accessor for the aligned byte size of the non-GC raw spill and callee-save frame area.
pub fn xa_air_ra_res_raw_bytes(r: Val) -> Val {
    r[10]
}

/// Accessor for the aligned total stack frame size (GC header + GC slots + raw area).
pub fn xa_air_ra_res_total_frame_bytes(r: Val) -> Val {
    r[11]
}

/// Accessor for the per-`h.arena.exit` list of dead root locations to zero before releasing an arena.
pub fn xa_air_ra_res_scrub_plan(r: Val) -> Val {
    r[12]
}

/// Accessor for the resolved per-edge sequentialized move lists for all CFG block arguments.
pub fn xa_air_ra_res_parcopies(r: Val) -> Val {
    r[13]
}

/// Accessor for pre/post-instruction constraint fixup, reload, spill, and tied-copy move records.
pub fn xa_air_ra_res_moves(r: Val) -> Val {
    r[14]
}

/// Accessor for the RPO block order used to linearize and allocate the function.
pub fn xa_air_ra_res_order(r: Val) -> Val {
    r[15]
}

/// Accessor for the `ra-ivinfo` interval and instruction metadata bundle.
pub fn xa_air_ra_res_ivinfo(r: Val) -> Val {
    r[16]
}

/// Accessor for the cold-safepoint save plan `((pos (reg save-loc rk) ...) ...)` (ascending positions; nil if none).
pub fn xa_air_ra_res_save_plan(r: Val) -> Val {
    if (r.len() > 17) {
        r[17]
    } else {
        None
    }
}

/// Returns true if a location is a GC-traced stack slot `(gc-slot idx)`.
pub fn xa_air_ra_gc_slot_p(loc: Val) -> Val {
    (pairp(loc) && al_eq(head(loc), sym("gc-slot")))
}

/// Returns true if a location is an untraced raw stack slot `(raw-slot idx)`.
pub fn xa_air_ra_raw_slot_p(loc: Val) -> Val {
    (pairp(loc) && al_eq(head(loc), sym("raw-slot")))
}

/// Returns true if a location is either a GC stack slot or a raw stack slot.
pub fn xa_air_ra_any_slot_p(loc: Val) -> Val {
    al_or(xa_air_ra_gc_slot_p(loc), || xa_air_ra_raw_slot_p(loc))
}

/// Flag-liveness checks:
/// pre-inst moves (reload, fixup-in, tied-copy) at ipos: fstart < ipos <= fend
/// post-inst moves (spill, fixup-out) at dpos: fstart < dpos < fend
pub fn xa_air_ra_in_flag_pre_p(pos: Val, flag_ranges: Val) -> Val {
    if flag_ranges.is_none() {
        None
    } else if al_truthy({
        let fr = head(flag_ranges);
        ((head(fr) < pos) && (pos <= tail(fr)))
    }) {
        true
    } else {
        xa_air_ra_in_flag_pre_p(pos, tail(flag_ranges))
    }
}

/// Checks via linear scan whether a post-instruction move at `pos` lies strictly inside any live condition-flag range.
pub fn xa_air_ra_in_flag_post_p(pos: Val, flag_ranges: Val) -> Val {
    if flag_ranges.is_none() {
        None
    } else if al_truthy({
        let fr = head(flag_ranges);
        ((head(fr) < pos) && (pos < tail(fr)))
    }) {
        true
    } else {
        xa_air_ra_in_flag_post_p(pos, tail(flag_ranges))
    }
}

/// Advances a sorted flag-range cursor past ranges that ended strictly before `pos` for amortized-O(1) queries.
pub fn xa_air_ra_advance_fr(pos: Val, frs: Val) -> Val {
    if (pairp(frs) && (tail(head(frs)) < pos)) {
        xa_air_ra_advance_fr(pos, tail(frs))
    } else {
        frs
    }
}

/// Fast sorted-cursor flag-liveness test (`fstart < pos <= fend`) for pre-instruction moves.
pub fn xa_air_ra_in_flag_pre_sorted_p(pos: Val, frs: Val) -> Val {
    if frs.is_none() {
        None
    } else {
        let fr = head(frs);
        if (head(fr) >= pos) {
            None
        } else if (pos <= tail(fr)) {
            true
        } else {
            xa_air_ra_in_flag_pre_sorted_p(pos, tail(frs))
        }
    }
}

/// Fast sorted-cursor flag-liveness test (`fstart < pos < fend`) for post-instruction moves.
pub fn xa_air_ra_in_flag_post_sorted_p(pos: Val, frs: Val) -> Val {
    if frs.is_none() {
        None
    } else {
        let fr = head(frs);
        if (head(fr) >= pos) {
            None
        } else if (pos < tail(fr)) {
            true
        } else {
            xa_air_ra_in_flag_post_sorted_p(pos, tail(frs))
        }
    }
}

/// Build compact clobber structure: (vec target call-sp-vec explicit-clob-map)
/// Calls and default safepoints (safepoints without explicit clobbers) share one sorted vector
/// for all scratch+fp regs instead of duplicating & sorting 24+ times per function.
pub fn xa_air_ra_clob_add_regs(regs: Val, pos: Val, cmap: Val) -> Val {
    if regs.is_none() {
        cmap
    } else {
        let r = head(regs);
        let cur = cmap.get(r);
        xa_air_ra_clob_add_regs(tail(regs), pos, map_put(cmap, r, cons(pos, cur)))
    }
}

/// Records instruction-specific clobber lists and tracks which positions supplied explicit clobbers.
pub fn xa_air_ra_clob_add_explicit(clob_list: Val, tgt_all: Val, all_ptr: Val, all_pos: Val, cmap: Val, pos_m: Val) -> Val {
    if clob_list.is_none() {
        vec![cmap, pos_m, reverse(all_pos)]
    } else {
        let it = head(clob_list);
        let pos = head(it);
        let regs = tail(it);
        if ((!all_ptr.is_none()) && al_eq(regs, all_ptr)) {
            xa_air_ra_clob_add_explicit(tail(clob_list), tgt_all, all_ptr, cons(pos, all_pos), cmap, map_put(pos_m, pos, true))
        } else if (regs == tgt_all) {
            xa_air_ra_clob_add_explicit(tail(clob_list), tgt_all, regs, cons(pos, all_pos), cmap, map_put(pos_m, pos, true))
        } else {
            xa_air_ra_clob_add_explicit(tail(clob_list), tgt_all, all_ptr, all_pos, xa_air_ra_clob_add_regs(regs, pos, cmap), map_put(pos_m, pos, true))
        }
    }
}

/// Applies default caller-saved clobbers at safepoints that did not declare an explicit clobber list.
pub fn xa_air_ra_clob_filter_sps(sps: Val, explicit_pos_m: Val, acc: Val) -> Val {
    if sps.is_none() {
        reverse(acc)
    } else {
        let p = head(sps);
        if explicit_pos_m.contains_key(p) {
            xa_air_ra_clob_filter_sps(tail(sps), explicit_pos_m, acc)
        } else {
            xa_air_ra_clob_filter_sps(tail(sps), explicit_pos_m, cons(p, acc))
        }
    }
}

/// Checks whether an integer list is already strictly ascending after `prev`.
pub fn xa_air_ra_strict_asc_loop(xs: Val, prev: Val) -> Val {
    if xs.is_none() {
        true
    } else if (head(xs) <= prev) {
        None
    } else {
        xa_air_ra_strict_asc_loop(tail(xs), head(xs))
    }
}

/// Normalizes an integer list into a strictly ascending sorted set, returning it unchanged when already canonical.
pub fn xa_air_ra_ensure_iset(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if tail(xs).is_none() {
        xs
    } else if al_truthy(xa_air_ra_strict_asc_loop(tail(xs), head(xs))) {
        xs
    } else {
        xa_air_ra_iset_from_list(xs)
    }
}

/// Sorts, deduplicates, and converts each register's clobber positions into a binary-searchable vector.
pub fn xa_air_ra_clob_finalize_regs(regs: Val, cmap: Val, out: Val) -> Val {
    if regs.is_none() {
        out
    } else {
        let r = head(regs);
        let h = cmap.get(r);
        if h.is_none() {
            xa_air_ra_clob_finalize_regs(tail(regs), cmap, out)
        } else {
            let sorted = xa_air_ra_iset_from_list(h);
            xa_air_ra_clob_finalize_regs(tail(regs), cmap, map_put(out, r, xa_air_list_to_vec(sorted)))
        }
    }
}

/// Builds the per-physical-register sorted clobber position table from calls, safepoints, and explicit clobbers.
pub fn xa_air_ra_build_clob_map(target: Val, safepoints: Val, calls: Val, clob_list: Val) -> Val {
    let has_exp = (!clob_list.is_none());
    let tgt_all = xa_air_ra_tgt_all_caller(target);
    let er = if al_truthy(has_exp) {
        xa_air_ra_clob_add_explicit(clob_list, tgt_all, None, None, HashMap::new(), HashMap::new())
    } else {
        vec![HashMap::new(), HashMap::new(), None]
    };
    let exp_raw = nth(0, er);
    let exp_pos_m = nth(1, er);
    let all_pos = nth(2, er);
    let def_sps = if al_truthy(has_exp) {
        xa_air_ra_clob_filter_sps(safepoints, exp_pos_m, None)
    } else {
        safepoints
    };
    let csp0 = xa_air_ra_iset_union(xa_air_ra_ensure_iset(calls), xa_air_ra_ensure_iset(def_sps));
    let csp_list = if all_pos.is_none() {
        csp0
    } else {
        xa_air_ra_iset_union(csp0, xa_air_ra_ensure_iset(all_pos))
    };
    let csp_vec = (if csp_list.is_none() { None } else { xa_air_list_to_vec(csp_list) });
    let exp_out = if (exp_raw.len() == 0) {
        HashMap::new()
    } else {
        xa_air_ra_clob_finalize_regs(map_keys(exp_raw), exp_raw, HashMap::new())
    };
    vec![target, csp_vec, exp_out]
}

/// Groups soft fixed-operand uses `(reg pos . vid)` (latest first) into `reg -> ((pos . vid) ...)` lists in ascending
/// position order.
pub fn xa_air_ra_soft_group(evs: Val, m: Val) -> Val {
    if evs.is_none() {
        m
    } else {
        let ev = head(evs);
        let r = head(ev);
        xa_air_ra_soft_group(tail(evs), map_put(m, r, cons(tail(ev), m.get(r))))
    }
}

/// Extends a clobber structure with the soft fixed-operand map built from the interval walk's soft uses `soft-l`
/// (element 3; unchanged when there is none).
pub fn xa_air_ra_clob_map_with_soft(clob_map: Val, soft_l: Val) -> Val {
    if soft_l.is_none() {
        clob_map
    } else {
        vec![clob_map[0], clob_map[1], clob_map[2], xa_air_ra_soft_group(soft_l, HashMap::new())]
    }
}

/// Tests via binary search whether physical register `preg` is clobbered strictly inside live interval `(s, e)`.
pub fn xa_air_ra_reg_clobbered_p(preg: Val, s: Val, e: Val, clob_map: Val) -> Val {
    if (s < 0) {
        None
    } else {
        let tgt = clob_map[0];
        let csp_v = clob_map[1];
        let exp_m = clob_map[2];
        if ((!csp_v.is_none()) &&
            (al_truthy(xa_air_ra_tgt_is_scratch_p(tgt, preg)) ||
                al_truthy(xa_air_ra_tgt_is_fp_p(tgt, preg))) &&
            al_truthy(xa_air_ra_vec_any_between_p(csp_v, s, e))) {
            true
        } else if (exp_m.len() == 0) {
            None
        } else {
            let v = exp_m.get(preg);
            if v.is_none() {
                None
            } else {
                xa_air_ra_vec_any_between_p(v, s, e)
            }
        }
    }
}

/// Walks crossed positions `ps`: a call or default safepoint (in `csp-v`) clobbers every scratch/FP register (`all-p`),
/// an explicit clobber list only the registers indexed in `ev`.
pub fn xa_air_ra_reg_clobbered_at_loop(ps: Val, all_p: Val, csp_v: Val, ev: Val) -> Val {
    if ps.is_none() {
        None
    } else if (al_truthy(all_p) && al_truthy(xa_air_ra_vec_has_p(csp_v, head(ps)))) {
        true
    } else if ((!ev.is_none()) && al_truthy(xa_air_ra_vec_has_p(ev, head(ps)))) {
        true
    } else {
        xa_air_ra_reg_clobbered_at_loop(tail(ps), all_p, csp_v, ev)
    }
}

/// True when physical register `preg` is clobbered at any of the positions in `ps`.
pub fn xa_air_ra_reg_clobbered_at_p(preg: Val, ps: Val, clob_map: Val) -> Val {
    if ps.is_none() {
        None
    } else {
        let tgt = clob_map[0];
        let csp_v = clob_map[1];
        let exp_m = clob_map[2];
        let all_p = if (!csp_v.is_none()) {
            al_or(xa_air_ra_tgt_is_scratch_p(tgt, preg), || xa_air_ra_tgt_is_fp_p(tgt, preg))
        } else {
            None
        };
        xa_air_ra_reg_clobbered_at_loop(ps, all_p, csp_v, (if (exp_m.len() == 0) { None } else { exp_m.get(preg) }))
    }
}

/// True when `preg` is clobbered by an instruction interval `iv` is live across: its hole-aware crossed positions when
/// known, else any clobber strictly inside its linear span.
pub fn xa_air_ra_iv_clobbered_p(preg: Val, iv: Val, clob_map: Val) -> Val {
    let xp = xa_air_ra_iv_xp(iv);
    if al_eq(xp, sym("span")) {
        xa_air_ra_reg_clobbered_p(preg, iv[2], iv[3], clob_map)
    } else {
        xa_air_ra_reg_clobbered_at_p(preg, xp, clob_map)
    }
}

/// True when two ascending closed range lists `((lo . hi) ...)` share a position.
pub fn xa_air_ra_ranges_meet_p(a: Val, b: Val) -> Val {
    if (a.is_none() || b.is_none()) {
        None
    } else if (tail(head(a)) < head(head(b))) {
        xa_air_ra_ranges_meet_p(tail(a), b)
    } else if (tail(head(b)) < head(head(a))) {
        xa_air_ra_ranges_meet_p(a, tail(b))
    } else {
        true
    }
}

/// True when ascending range list `a` intersects single closed range `[lo, hi]`.
pub fn xa_air_ra_ranges_meet1_p(a: Val, lo: Val, hi: Val) -> Val {
    if a.is_none() {
        None
    } else if (tail(head(a)) < lo) {
        xa_air_ra_ranges_meet1_p(tail(a), lo, hi)
    } else if (head(head(a)) <= hi) {
        true
    } else {
        None
    }
}

/// Fast-path occupancy fit check for a single closed range `[lo, hi]`.
pub fn xa_air_ra_lx_fits1_p(occ: Val, lo: Val, hi: Val) -> Val {
    if occ.is_none() {
        true
    } else {
        let e0 = head(occ);
        let oend = head(e0);
        if (oend < lo) {
            xa_air_ra_lx_fits1_p(tail(occ), lo, hi)
        } else {
            let ors = head(tail(e0));
            if tail(ors).is_none() {
                if (head(head(ors)) <= hi) {
                    None
                } else {
                    xa_air_ra_lx_fits1_p(tail(occ), lo, hi)
                }
            } else if al_truthy(xa_air_ra_ranges_meet1_p(ors, lo, hi)) {
                None
            } else {
                xa_air_ra_lx_fits1_p(tail(occ), lo, hi)
            }
        }
    }
}

/// True when no unexpired occupant in `occ` has a live range meeting the ranges `rs` of an interval starting at `s`.
pub fn xa_air_ra_lx_fits_p(occ: Val, rs: Val, s: Val) -> Val {
    if occ.is_none() {
        true
    } else if (pairp(rs) && tail(rs).is_none()) {
        xa_air_ra_lx_fits1_p(occ, head(head(rs)), tail(head(rs)))
    } else if ((head(head(occ)) >= s) && al_truthy(xa_air_ra_ranges_meet_p(head(tail(head(occ))), rs))) {
        None
    } else {
        xa_air_ra_lx_fits_p(tail(occ), rs, s)
    }
}

/// True when every unexpired occupant of `occ` whose ranges meet `rs` belongs to copy class `cls` (it holds the same bits).
pub fn xa_air_ra_lx_fits_class_p(occ: Val, rs: Val, s: Val, cls: Val) -> Val {
    if occ.is_none() {
        true
    } else if ((head(head(occ)) >= s) &&
        (!(xa_air_ra_iv_class(tail(tail(head(occ)))) == cls)) &&
        al_truthy(xa_air_ra_ranges_meet_p(head(tail(head(occ))), rs))) {
        None
    } else {
        xa_air_ra_lx_fits_class_p(tail(occ), rs, s, cls)
    }
}

/// True when pure copy `iv` may take its source's register (occupancy `occ`): it is live across no call, safepoint or
/// clobber (so no save plan or scrub ever sees two co-located copies) and conflicts only with members of its copy class.
pub fn xa_air_ra_lx_copy_fits_p(occ: Val, iv: Val, rs: Val, s: Val) -> Val {
    let r = xa_air_ra_iv_croot(iv);
    if (!r.is_none()) {
        if (!al_truthy(xa_air_ra_iv_crosses_any_p(iv))) {
            xa_air_ra_lx_fits_class_p(occ, rs, s, r)
        } else {
            None
        }
    } else {
        None
    }
}

/// Unexpired occupants (span end at or after `s`) of an occupancy list (reversed).
pub fn xa_air_ra_occ_live(occ: Val, s: Val, acc: Val) -> Val {
    if occ.is_none() {
        acc
    } else if (head(head(occ)) < s) {
        xa_air_ra_occ_live(tail(occ), s, acc)
    } else if (acc.is_none() && tail(occ).is_none()) {
        occ
    } else {
        xa_air_ra_occ_live(tail(occ), s, cons(head(occ), acc))
    }
}

/// Returns nil for no conflict, the only conflicting occupancy record, or 'many. Eviction can never
/// take a second conflicting occupant, so stop there instead of materializing and traversing a list.
// local
fn xa_air_ra_lx_conflict(occ: Val, rs: Val, s: Val, first: Val) -> Val {
    if occ.is_none() {
        first
    } else if ((head(head(occ)) >= s) && al_truthy(xa_air_ra_ranges_meet_p(head(tail(head(occ))), rs))) {
        if first.is_none() {
            xa_air_ra_lx_conflict(tail(occ), rs, s, head(occ))
        } else {
            sym("many")
        }
    } else {
        xa_air_ra_lx_conflict(tail(occ), rs, s, first)
    }
}

/// Occupancy list without the entry `ent` (identity), reversed.
pub fn xa_air_ra_occ_drop(occ: Val, ent: Val, acc: Val) -> Val {
    if occ.is_none() {
        acc
    } else if al_eq(head(occ), ent) {
        xa_air_ra_occ_drop(tail(occ), ent, acc)
    } else {
        xa_air_ra_occ_drop(tail(occ), ent, cons(head(occ), acc))
    }
}

/// True when an ascending `(pos . vid)` list holds a position strictly inside a range of `rs` that belongs to another vreg.
pub fn xa_air_ra_soft_hit_p(ps: Val, vid: Val, rs: Val) -> Val {
    if (ps.is_none() || rs.is_none()) {
        None
    } else if (tail(head(rs)) <= head(head(ps))) {
        xa_air_ra_soft_hit_p(ps, vid, tail(rs))
    } else if (head(head(rs)) >= head(head(ps))) {
        xa_air_ra_soft_hit_p(tail(ps), vid, rs)
    } else if (tail(head(ps)) == vid) {
        xa_air_ra_soft_hit_p(tail(ps), vid, rs)
    } else {
        true
    }
}

/// First register of index list `cands` that interval `vid` (ranges `rs`, start `s`, clobber mask `cm`) fits in and is
/// unclobbered at, skipping soft fixed-operand clobbers (a variable shift count in rcx: the backend saves and restores
/// that register around the instruction) when `softv` (index -> ascending `(pos . vid)` list) is given; -1 if none.
pub fn xa_air_ra_lx_free_pass(cands: Val, active: Val, rs: Val, s: Val, cm: Val, softv: Val, vid: Val) -> Val {
    if cands.is_none() {
        -1
    } else {
        let i = head(cands);
        if (((cm & al_wrap((1 << (i & 63)))) == 0) &&
            al_truthy({
                let occ = al_vec_ref(active, i);
                (if occ.is_none() { true } else { xa_air_ra_lx_fits_p(occ, rs, s) })
            }) &&
            (softv.is_none() ||
                al_truthy({
                    let ps = al_vec_ref(softv, i);
                    (ps.is_none() || (!(al_truthy(xa_air_ra_soft_hit_p(ps, vid, rs)))))
                }))) {
            i
        } else {
            xa_air_ra_lx_free_pass(tail(cands), active, rs, s, cm, softv, vid)
        }
    }
}

/// Free candidate register index for an interval, preferring one without soft fixed-operand clobbers; -1 if none.
pub fn xa_air_ra_lx_pick_free(cands: Val, active: Val, rs: Val, s: Val, cm: Val, softv: Val, vid: Val) -> Val {
    if softv.is_none() {
        xa_air_ra_lx_free_pass(cands, active, rs, s, cm, None, vid)
    } else {
        let i = xa_air_ra_lx_free_pass(cands, active, rs, s, cm, softv, vid);
        if (i < 0) {
            xa_air_ra_lx_free_pass(cands, active, rs, s, cm, None, vid)
        } else {
            i
        }
    }
}

/// Moves stack slots whose active intervals ended strictly before `s` from the active min-heap to the free-slot heap.
pub fn xa_air_ra_expire_slots(act_heap: Val, free_heap: Val, s: Val) -> Val {
    if (act_heap.is_none() || (xa_air_ra_heap_min_key(act_heap) >= s)) {
        cons(act_heap, free_heap)
    } else {
        let slot = xa_air_ra_heap_min_val(act_heap);
        xa_air_ra_expire_slots(xa_air_ra_heap_pop(act_heap), xa_air_ra_heap_push(free_heap, slot, slot), s)
    }
}

/// Allocates the lowest-indexed recycled stack slot available at `s`, or allocates a fresh slot index.
pub fn xa_air_ra_alloc_slot(act_heap: Val, free_heap: Val, next_idx: Val, s: Val, e: Val) -> Val {
    let exp = xa_air_ra_expire_slots(act_heap, free_heap, s);
    let act1 = head(exp);
    let free1 = tail(exp);
    if (!free1.is_none()) {
        let slot = xa_air_ra_heap_min_val(free1);
        let free2 = xa_air_ra_heap_pop(free1);
        let act2 = xa_air_ra_heap_push(act1, e, slot);
        vec![slot, act2, free2, next_idx]
    } else {
        let act2 = xa_air_ra_heap_push(act1, e, next_idx);
        vec![next_idx, act2, free1, al_wrap((next_idx + 1))]
    }
}

/// Linear scan records register locations immediately and queues spills for a separate, start-ordered slot pass.
/// An eviction spills the occupant's whole interval, including its history before the current scan position.
/// State: `(vec loc-map active spills wst used)`; only a weighted eviction materializes the lazy spill weights.
pub fn xa_air_ra_ls_spill_iv(iv: Val, st: Val) -> Val {
    vec![st[0], st[1], cons(iv, st[2]), st[3], st[4]]
}

/// Assigns a register to `iv`, spilling the one non-fixed interfering occupant when necessary.
pub fn xa_air_ra_lx_evict_and_take(iv: Val, rs: Val, i: Val, nm: Val, st: Val) -> Val {
    let s = iv[2];
    let occ = al_vec_ref(st[1], i);
    let ent = xa_air_ra_lx_conflict(occ, rs, s, None);
    if ent.is_none() {
        xa_air_ra_lx_assign(iv, rs, i, nm, st)
    } else if al_eq(ent, sym("many")) {
        None
    } else {
        let other = tail(tail(ent));
        if (!other[6].is_none()) {
            None
        } else {
            let active = map_put(st[1], i, xa_air_ra_occ_drop(occ, ent, None));
            let evicted = vec![map_del(st[0], other[0]), active, st[2], st[3], st[4]];
            xa_air_ra_ls_spill_iv(other, xa_air_ra_lx_assign(iv, rs, i, nm, evicted))
        }
    }
}

/// Pack spill homes by closed intervals, never reusing a slot at a touching boundary. Keep traced and raw homes separate.
/// Doing this after all evictions gives every spill the same reuse opportunities, regardless of discovery order.
pub fn xa_air_ra_pack_spill_slots(ivs: Val, allow_gc_p: Val, locs: Val, ga: Val, gf: Val, gn: Val, ra: Val, rf: Val, rn: Val, sizes: Val) -> Val {
    if ivs.is_none() {
        vec![locs, gn, rn, sizes]
    } else {
        let iv = head(ivs);
        let vid = iv[0];
        let rk = xa_air_ra_rep_kind(iv[1]);
        let s = iv[2];
        let e = iv[3];
        if (al_truthy(allow_gc_p) && al_eq(rk, sym("val"))) {
            let a = xa_air_ra_alloc_slot(ga, gf, gn, s, e);
            xa_air_ra_pack_spill_slots(tail(ivs), allow_gc_p, map_put(locs, vid, vec![sym("gc-slot"), head(a)]), nth(1, a), nth(2, a), nth(3, a), ra, rf, rn, sizes)
        } else {
            let a = xa_air_ra_alloc_slot(ra, rf, rn, s, e);
            let slot = head(a);
            xa_air_ra_pack_spill_slots(tail(ivs), allow_gc_p, map_put(locs, vid, vec![sym("raw-slot"), slot]), ga, gf, gn, nth(1, a), nth(2, a), nth(3, a), (if al_eq(rk, sym("simd")) { map_put(sizes, slot, 16) } else { sizes }))
        }
    }
}

/// Build the final spill map only after register choices are fixed; keep the no-spill path allocation-free.
pub fn xa_air_ra_lx_spill_homes(st: Val, allow_gc_p: Val) -> Val {
    let spills = st[2];
    let locs = st[0];
    if spills.is_none() {
        vec![locs, 0, 0, HashMap::new()]
    } else {
        xa_air_ra_pack_spill_slots(xa_air_ra_sort(spills, sym("iv-start")), allow_gc_p, locs, None, None, 0, None, None, 0, HashMap::new())
    }
}

/// Builds a map from block ID to RPO position index for back-edge detection.
pub fn xa_air_ra_ord_pos_loop(ord: Val, idx: Val, m: Val) -> Val {
    if ord.is_none() {
        m
    } else {
        xa_air_ra_ord_pos_loop(tail(ord), al_wrap((idx + 1)), map_put(m, head(ord), idx))
    }
}

/// Appends backward CFG edges `(hdr-pos . latch-pos)` and marks loop-header block IDs for one block's successors.
pub fn xa_air_ra_be_succs_loop(succs: Val, src_pos: Val, ord_pos: Val, be_acc: Val, hdr_m: Val) -> Val {
    if succs.is_none() {
        cons(be_acc, hdr_m)
    } else {
        let sbid = head(succs);
        let spos = ord_pos.get(sbid);
        if ((!spos.is_none()) && (spos <= src_pos)) {
            xa_air_ra_be_succs_loop(tail(succs), src_pos, ord_pos, cons(cons(spos, src_pos), be_acc), map_put(hdr_m, sbid, true))
        } else {
            xa_air_ra_be_succs_loop(tail(succs), src_pos, ord_pos, be_acc, hdr_m)
        }
    }
}

/// Collects all backward RPO index ranges `(lo . hi)` and loop-header block IDs across `order`.
pub fn xa_air_ra_collect_backedges(ord: Val, blks: Val, ord_pos: Val, be_acc: Val, hdr_m: Val) -> Val {
    if ord.is_none() {
        cons(be_acc, hdr_m)
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let src_pos = ord_pos.get(bid);
        let sr = xa_air_ra_be_succs_loop(blk[5], src_pos, ord_pos, be_acc, hdr_m);
        xa_air_ra_collect_backedges(tail(ord), blks, ord_pos, head(sr), tail(sr))
    }
}

/// Counts enclosing back-edge spans containing RPO index `pos` (clamped at depth 2).
pub fn xa_air_ra_loop_depth(pos: Val, backedges: Val, depth: Val) -> Val {
    if (backedges.is_none() || (depth >= 2)) {
        depth
    } else {
        let be = head(backedges);
        if ((head(be) <= pos) && (pos <= tail(be))) {
            xa_air_ra_loop_depth(pos, tail(backedges), al_wrap((depth + 1)))
        } else {
            xa_air_ra_loop_depth(pos, tail(backedges), depth)
        }
    }
}

/// Adds `delta` to `vid`'s accumulated spill weight in `wm`.
pub fn xa_air_ra_w_add(vid: Val, delta: Val, wm: Val) -> Val {
    let cur = wm.get(vid);
    map_put(wm, vid, (if cur.is_none() { delta } else { al_wrap((cur + delta)) }))
}

/// Adds `delta` spill weight for every operand vreg in `opnds`.
pub fn xa_air_ra_w_opnds(opnds: Val, delta: Val, wm: Val) -> Val {
    if opnds.is_none() {
        wm
    } else {
        xa_air_ra_w_opnds(tail(opnds), delta, xa_air_ra_w_add(head(opnds)[1], delta, wm))
    }
}

/// Adds `delta` spill weight for every vreg ID in `vids`.
pub fn xa_air_ra_w_vids(vids: Val, delta: Val, wm: Val) -> Val {
    if vids.is_none() {
        wm
    } else {
        xa_air_ra_w_vids(tail(vids), delta, xa_air_ra_w_add(head(vids), delta, wm))
    }
}

/// Adds `delta` spill weight for source and destination vregs of edge-copy pairs.
pub fn xa_air_ra_w_ec_pairs(pairs: Val, delta: Val, wm: Val) -> Val {
    if pairs.is_none() {
        wm
    } else {
        let p = head(pairs);
        xa_air_ra_w_ec_pairs(tail(pairs), delta, xa_air_ra_w_add(head(p), delta, xa_air_ra_w_add(tail(p), delta, wm)))
    }
}

/// Adds `delta` spill weight across all outgoing edge copies of a block.
pub fn xa_air_ra_w_ecs(ecs: Val, delta: Val, wm: Val) -> Val {
    if ecs.is_none() {
        wm
    } else {
        xa_air_ra_w_ecs(tail(ecs), delta, xa_air_ra_w_ec_pairs(nth(1, head(ecs)), delta, wm))
    }
}

/// Accumulates per-vreg spill weights across one block's MIR instructions.
pub fn xa_air_ra_w_insts(minsts: Val, i: Val, n: Val, bw: Val, wm: Val) -> Val {
    if (i >= n) {
        wm
    } else {
        let mi = al_vec_ref(minsts, i);
        let __th_1 = wm;
        let __th_2 = xa_air_ra_w_opnds(mi[1], bw, __th_1);
        let __th_3 = xa_air_ra_w_opnds(mi[2], bw, __th_2);
        xa_air_ra_w_insts(minsts, al_wrap((i + 1)), n, bw, __th_3)
    }
}

/// Loop-depth weight of block `blk` at RPO index `pos`: 1 when cold, else 8 / 128 / 2048 at depth 0 / 1 / 2+.
pub fn xa_air_ra_w_blk_bw(blk: Val, pos: Val, backedges: Val) -> Val {
    if al_truthy(blk[2]) {
        1
    } else if backedges.is_none() {
        8
    } else {
        let d = xa_air_ra_loop_depth(pos, backedges, 0);
        if (d == 0) {
            8
        } else if (d == 1) {
            128
        } else {
            2048
        }
    }
}

/// Accumulates loop-depth-weighted spill costs for all vregs across `order`.
pub fn xa_air_ra_w_blks(ord: Val, blks: Val, ord_pos: Val, backedges: Val, hdr_m: Val, wm: Val) -> Val {
    if ord.is_none() {
        wm
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let bw = xa_air_ra_w_blk_bw(blk, ord_pos.get(bid), backedges);
        let params = blk[3];
        let wm0 = if (pairp(params) && hdr_m.contains_key(bid)) {
            xa_air_ra_w_vids(params, al_wrap((2 * bw)), wm)
        } else {
            xa_air_ra_w_vids(params, bw, wm)
        };
        let minsts = blk[4];
        let __th_1 = wm0;
        let __th_2 = xa_air_ra_w_insts(minsts, 0, minsts.len(), bw, __th_1);
        let __th_3 = xa_air_ra_w_ecs(blk[6], bw, __th_2);
        xa_air_ra_w_blks(tail(ord), blks, ord_pos, backedges, hdr_m, __th_3)
    }
}

/// Dense twin of xa-air-ra-w-add on a unique vid-indexed weight vector, updated in place. A vid outside the vector
/// names no vreg record (the length covers every vreg id), so it owns no interval and its weight is never read.
// local
// !unique: wm: !i64-vec, -> !i64-vec
fn xa_air_ra_wv_add(vid: Val, delta: Val, wm: Vec<i64>) -> Vec<i64> {
    if (numberp(vid) && (vid >= 0) && (vid < wm.len())) {
        i64_vec_set(wm, vid, al_wrap((al_vec_ref(wm, vid) + delta)))
    } else {
        wm
    }
}

/// Dense twin of xa-air-ra-w-opnds (operand vids read in place, each added as xa-air-ra-wv-add does).
// local
// !unique: wm: !i64-vec, -> !i64-vec
fn xa_air_ra_wv_opnds(opnds: Val, delta: Val, wm: Vec<i64>) -> Vec<i64> {
    if opnds.is_none() {
        wm
    } else {
        let vid = head(opnds)[1];
        if (numberp(vid) && (vid >= 0) && (vid < wm.len())) {
            xa_air_ra_wv_opnds(tail(opnds), delta, i64_vec_set(wm, vid, al_wrap((al_vec_ref(wm, vid) + delta))))
        } else {
            xa_air_ra_wv_opnds(tail(opnds), delta, wm)
        }
    }
}

/// Dense twin of xa-air-ra-w-vids.
// local
// !unique: wm: !i64-vec, -> !i64-vec
fn xa_air_ra_wv_vids(vids: Val, delta: Val, wm: Vec<i64>) -> Vec<i64> {
    if vids.is_none() {
        wm
    } else {
        xa_air_ra_wv_vids(tail(vids), delta, xa_air_ra_wv_add(head(vids), delta, wm))
    }
}

/// Dense twin of xa-air-ra-w-ec-pairs.
// local
// !unique: wm: !i64-vec, -> !i64-vec
fn xa_air_ra_wv_ec_pairs(pairs: Val, delta: Val, wm: Vec<i64>) -> Vec<i64> {
    if pairs.is_none() {
        wm
    } else {
        let p = head(pairs);
        xa_air_ra_wv_ec_pairs(tail(pairs), delta, xa_air_ra_wv_add(head(p), delta, xa_air_ra_wv_add(tail(p), delta, wm)))
    }
}

/// Dense twin of xa-air-ra-w-ecs.
// local
// !unique: wm: !i64-vec, -> !i64-vec
fn xa_air_ra_wv_ecs(ecs: Val, delta: Val, wm: Vec<i64>) -> Vec<i64> {
    if ecs.is_none() {
        wm
    } else {
        xa_air_ra_wv_ecs(tail(ecs), delta, xa_air_ra_wv_ec_pairs(nth(1, head(ecs)), delta, wm))
    }
}

/// Dense twin of xa-air-ra-w-insts (uses and defs of each MIR instruction).
// local
// !unique: wm: !i64-vec, -> !i64-vec
fn xa_air_ra_wv_insts(minsts: Val, i: Val, n: Val, bw: Val, wm: Vec<i64>) -> Vec<i64> {
    if (i >= n) {
        wm
    } else {
        let mi = al_vec_ref(minsts, i);
        xa_air_ra_wv_insts(minsts, al_wrap((i + 1)), n, bw, xa_air_ra_wv_opnds(mi[2], bw, xa_air_ra_wv_opnds(mi[1], bw, wm)))
    }
}

/// Dense twin of xa-air-ra-w-blks: the same sums (accumulation order is irrelevant) without a map update per operand.
// local
// !unique: wm: !i64-vec, -> !i64-vec
fn xa_air_ra_wv_blks(ord: Val, blks: Val, ord_pos: Val, backedges: Val, hdr_m: Val, wm: Vec<i64>) -> Vec<i64> {
    if ord.is_none() {
        wm
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let bw = xa_air_ra_w_blk_bw(blk, ord_pos.get(bid), backedges);
        let params = blk[3];
        let minsts = blk[4];
        xa_air_ra_wv_blks(tail(ord), blks, ord_pos, backedges, hdr_m, xa_air_ra_wv_ecs(blk[6], bw, xa_air_ra_wv_insts(minsts, 0, minsts.len(), bw, xa_air_ra_wv_vids(params, (if (pairp(params) && hdr_m.contains_key(bid)) { al_wrap((2 * bw)) } else { bw }), wm))))
    }
}

/// Dense weight-vector length (one past the largest vreg id), or -1 when an id is not a non-negative fixnum or the ids
/// are too sparse to index densely (the map-based weights then apply).
pub fn xa_air_ra_w_dense_len(vregs: Val, i: Val, n: Val, hi: Val) -> Val {
    if (i >= n) {
        if (hi > al_wrap((al_wrap((4 * n)) + 1024))) {
            -1
        } else {
            hi
        }
    } else {
        let vid = (al_vec_ref(vregs, i))[0];
        if (numberp(vid) && (vid >= 0)) {
            xa_air_ra_w_dense_len(vregs, al_wrap((i + 1)), n, (if (vid >= hi) { al_wrap((vid + 1)) } else { hi }))
        } else {
            -1
        }
    }
}

/// Computes per-vreg loop-depth-weighted spill costs for multi-block linear-scan eviction: a dense vid-indexed vector
/// when the vreg ids of `vregs` allow it (the normal case), else a map.
pub fn xa_air_ra_compute_weights(order: Val, blks: Val, vregs: Val) -> Val {
    let ord_pos = xa_air_ra_ord_pos_loop(order, 0, HashMap::new());
    let ber = xa_air_ra_collect_backedges(order, blks, ord_pos, None, HashMap::new());
    let n = (if vecp(vregs) { xa_air_ra_w_dense_len(vregs, 0, vregs.len(), 0) } else { -1 });
    if (n < 0) {
        xa_air_ra_w_blks(order, blks, ord_pos, head(ber), tail(ber), HashMap::new())
    } else {
        xa_air_ra_wv_blks(order, blks, ord_pos, head(ber), tail(ber), vec![0; (n) as usize])
    }
}

/// Reads the accumulated spill weight for `vid` from a dense weight vector or map, defaulting to 0 when no weight
/// table is active.
pub fn xa_air_ra_iv_weight(vid: Val, weight_m: Val) -> Val {
    if weight_m.is_none() {
        0
    } else if i64_vecp(weight_m) {
        if (numberp(vid) && (vid >= 0) && (vid < weight_m.len())) {
            al_vec_ref(weight_m, vid)
        } else {
            0
        }
    } else {
        let w = weight_m.get(vid);
        if w.is_none() {
            0
        } else {
            w
        }
    }
}

/// Computes the smoothed spill-density `weight * 1024 / (16 + max(0, e - s))` (with block weights
/// 1/8/128/2048 for cold/depth0/depth1/depth2+) for linear-scan eviction decisions.
pub fn xa_air_ra_iv_density(iv: Val, weight_m: Val) -> Val {
    if weight_m.is_none() {
        0
    } else {
        let w = xa_air_ra_iv_weight(iv[0], weight_m);
        if (w <= 0) {
            0
        } else {
            let s = iv[2];
            let e = iv[3];
            let span = (if (e > s) { al_wrap((16 + al_wrap((e - s)))) } else { 16 });
            al_wrap(al_div(al_wrap((w * 1024)), span))
        }
    }
}

/// Binds `iv` to register index `i` (name `nm`) in `loc-map` and adds it, with its live ranges `rs`, to the register's
/// occupants (expired ones dropped; an unreferenced interval occupies nothing).
pub fn xa_air_ra_lx_assign(iv: Val, rs: Val, i: Val, nm: Val, st: Val) -> Val {
    let s = iv[2];
    let active = st[1];
    let ar1 = if (s < 0) {
        active
    } else {
        map_put(active, i, cons(cons(iv[3], cons(rs, iv)), xa_air_ra_occ_live(al_vec_ref(active, i), s, None)))
    };
    vec![map_put(st[0], iv[0], nm), ar1, st[2], st[3], (st[4] | al_wrap((1 << (i & 63))))]
}

/// Density of the sole non-fixed conflict `ent` when spilling it is worthwhile, or -1 when
/// `ent` is nil, 'many, fixed, or too valuable to evict.
pub fn xa_air_ra_evict_one_w(ent: Val, e: Val, iv_w: Val, weight_m: Val) -> Val {
    if ((!pairp(ent)) || (!tail(tail(ent))[6].is_none())) {
        -1
    } else {
        let oend = head(ent);
        let ow = xa_air_ra_iv_density(tail(tail(ent)), weight_m);
        if (((oend > e) && (ow <= iv_w)) || (al_wrap((ow * 2)) < iv_w)) {
            ow
        } else {
            -1
        }
    }
}

/// Spill-density eviction heuristic: among unclobbered candidate registers where the interval conflicts with exactly one
/// non-fixed occupant worth evicting (xa-air-ra-evict-one-w), the lowest occupant density (farthest end on ties); -1
/// when none qualifies.
pub fn xa_air_ra_lx_find_evict(cands: Val, active: Val, rs: Val, s: Val, cm: Val, e: Val, iv_w: Val, weight_m: Val, best: Val, best_w: Val, best_end: Val) -> Val {
    if cands.is_none() {
        best
    } else {
        let i = head(cands);
        let ent = if ((cm & al_wrap((1 << (i & 63)))) == 0) {
            xa_air_ra_lx_conflict(al_vec_ref(active, i), rs, s, None)
        } else {
            None
        };
        let ow = xa_air_ra_evict_one_w(ent, e, iv_w, weight_m);
        if ((ow >= 0) && ((best < 0) || (ow < best_w) || ((ow == best_w) && (head(ent) > best_end)))) {
            xa_air_ra_lx_find_evict(tail(cands), active, rs, s, cm, e, iv_w, weight_m, i, ow, head(ent))
        } else {
            xa_air_ra_lx_find_evict(tail(cands), active, rs, s, cm, e, iv_w, weight_m, best, best_w, best_end)
        }
    }
}

/// Spill weights of a linear-scan state, computed on first use from its lazy `(vec 'lazy order blks vregs)` marker
/// (most functions never evict, so they never pay for the weights); nil when the state carries no weights.
pub fn xa_air_ra_lx_weights(st: Val) -> Val {
    let w = st[3];
    if vecp(w) {
        xa_air_ra_compute_weights(w[1], w[2], (if (w.len() > 3) { w[3] } else { None }))
    } else {
        w
    }
}

/// The state with its weight slot holding the materialized spill weight map.
pub fn xa_air_ra_lx_with_weights(st: Val, wm: Val) -> Val {
    if al_eq(wm, st[3]) {
        st
    } else {
        map_put(st, 3, wm)
    }
}

/// Accessor for an interval's soft register preference (an entry parameter's incoming ABI register), or `nil`.
pub fn xa_air_ra_iv_pref(iv: Val) -> Val {
    iv[10]
}

/// Representation of vreg vid (vregs are indexed by their dense IDs), or nil when the vector disagrees.
pub fn xa_air_ra_vid_rep(vregs: Val, vid: Val) -> Val {
    if (numberp(vid) && (vid >= 0) && (vid < vregs.len())) {
        let vr = al_vec_ref(vregs, vid);
        if (vr[0] == vid) {
            vr[2]
        } else {
            None
        }
    } else {
        None
    }
}

/// Maps entry-block parameter vregs to their incoming registers: GPR-class params take the target's integer
/// argument registers in order, FP/SIMD params the first 8 FP registers (the backends' entry ABI split).
/// A parameter whose representation is unknown stops the mapping (no guesses past it).
pub fn xa_air_ra_param_prefs(params: Val, vregs: Val, target: Val, gidx: Val, fidx: Val, m: Val) -> Val {
    if params.is_none() {
        m
    } else {
        let vid = head(params);
        let rep = xa_air_ra_vid_rep(vregs, vid);
        if rep.is_none() {
            m
        } else {
            let rk = xa_air_ra_rep_kind(rep);
            let fp_p = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
            let args = xa_air_ra_tgt_args(target);
            let reg = (if al_truthy(fp_p) { (if (fidx < 8) { nth(fidx, xa_air_ra_tgt_fp(target)) } else { None }) } else { (if (gidx < xa_list_len(args)) { nth(gidx, args) } else { None }) });
            xa_air_ra_param_prefs(tail(params), vregs, target, (if al_truthy(fp_p) { gidx } else { al_wrap((gidx + 1)) }), (if al_truthy(fp_p) { al_wrap((fidx + 1)) } else { fidx }), (if reg.is_none() { m } else { map_put(m, vid, reg) }))
        }
    }
}

/// Stores a soft register preference in slot 10 of the intervals in pref-m, copying only the list prefix
/// up to the last annotated interval (left counts the preferences still to place).
pub fn xa_air_ra_add_prefs(ivs: Val, pref_m: Val, left: Val, acc: Val) -> Val {
    if (ivs.is_none() || (left <= 0)) {
        xa_rev_prepend(acc, ivs)
    } else {
        let iv = head(ivs);
        let p = pref_m.get(iv[0]);
        if p.is_none() {
            xa_air_ra_add_prefs(tail(ivs), pref_m, left, cons(iv, acc))
        } else {
            xa_air_ra_add_prefs(tail(ivs), pref_m, al_wrap((left - 1)), cons(map_put(iv, 10, p), acc))
        }
    }
}

/// Attaches entry-parameter preferences so parameters stay in their incoming registers when those are free.
pub fn xa_air_ra_prefer_entry_params(ivs: Val, mfn: Val, target: Val) -> Val {
    let blks = mfn[3];
    let params = (if (blks.len() > 0) { blks[0][3] } else { None });
    let pref_m = if params.is_none() {
        None
    } else {
        xa_air_ra_param_prefs(params, mfn[2], target, 0, 0, HashMap::new())
    };
    if (pref_m.is_none() || (pref_m.len() == 0)) {
        ivs
    } else {
        xa_air_ra_add_prefs(ivs, pref_m, pref_m.len(), None)
    }
}

/// Copy-coalescing register hint (index) for `iv`: among the registers of its edge-copy partners (the sources copied
/// into this block parameter, then the parameters it is copied into) that `iv` fits in, the one held by the most
/// partners (each partner sharing it turns one edge copy into a self-move; a source live only up to its block's end-1
/// never meets the parameter's ranges); -1 when none qualifies.
pub fn xa_air_ra_lx_partner(iv: Val, cmask: Val, active: Val, rs: Val, s: Val, cm: Val, loc_map: Val, idx_m: Val) -> Val {
    let ein = xa_air_ra_iv_ein(iv);
    let eout = xa_air_ra_iv_eout(iv);
    if (ein.is_none() && eout.is_none()) {
        -1
    } else {
        let locs = if eout.is_none() {
            xa_air_ra_lx_partner_idxs(ein, loc_map, idx_m, None)
        } else {
            xa_air_ra_lx_partner_idxs(eout, loc_map, idx_m, (if ein.is_none() { None } else { xa_air_ra_lx_partner_idxs(ein, loc_map, idx_m, None) }))
        };
        if locs.is_none() {
            -1
        } else {
            let eligible = xa_air_ra_bm_andnot(cmask, cm);
            if (eligible == 0) {
                -1
            } else if tail(locs).is_none() {
                let i = head(locs);
                if ((!((eligible & al_wrap((1 << (i & 63)))) == 0)) &&
                    al_truthy(xa_air_ra_lx_fits_p(al_vec_ref(active, i), rs, s))) {
                    i
                } else {
                    -1
                }
            } else {
                let counts = if (nth(8, locs)).is_none() {
                    locs
                } else {
                    {
                        let a: Vec<i64> = vec![0; (active.len()) as usize]; // !unique
                        xa_air_ra_lx_partner_hist(locs, a)
                    }
                };
                xa_air_ra_lx_partner_best(reverse(locs), counts, eligible, active, rs, s, -1, 0)
            }
        }
    }
}

/// Prepends the register indices of the partners `ps` held in registers to `acc`.
pub fn xa_air_ra_lx_partner_idxs(ps: Val, loc_map: Val, idx_m: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        let l = loc_map.get(head(ps));
        let i = (if stringp(l) { idx_m.get(l) } else { None });
        xa_air_ra_lx_partner_idxs(tail(ps), loc_map, idx_m, (if i.is_none() { acc } else { cons(i, acc) }))
    }
}

/// Number of occurrences of register index `x` in a short partner list.
pub fn xa_air_ra_lx_count_eq(x: Val, xs: Val, k: Val) -> Val {
    if xs.is_none() {
        k
    } else if (x == head(xs)) {
        xa_air_ra_lx_count_eq(x, tail(xs), al_wrap((k + 1)))
    } else {
        xa_air_ra_lx_count_eq(x, tail(xs), k)
    }
}

/// Count a large fan-in once in a dense register-indexed histogram. The vector is unique while building it.
// local
// !unique: counts: !i64-vec, -> !i64-vec
fn xa_air_ra_lx_partner_hist(ps: Val, counts: Vec<i64>) -> Vec<i64> {
    if ps.is_none() {
        counts
    } else {
        let i = head(ps);
        let n = al_vec_ref(counts, i);
        xa_air_ra_lx_partner_hist(tail(ps), i64_vec_set(counts, i, al_wrap((n + 1))))
    }
}

/// Visit only the first occurrence of each eligible register. A strict count comparison preserves
/// the original edge order as the tie breaker, including when some candidate registers do not fit.
pub fn xa_air_ra_lx_partner_best(ps: Val, all: Val, eligible: Val, active: Val, rs: Val, s: Val, best: Val, best_k: Val) -> Val {
    if (ps.is_none() || (eligible == 0)) {
        best
    } else {
        let i = head(ps);
        let bit = al_wrap((1 << (i & 63)));
        if ((eligible & bit) == 0) {
            xa_air_ra_lx_partner_best(tail(ps), all, eligible, active, rs, s, best, best_k)
        } else {
            let k = (if pairp(all) { xa_air_ra_lx_count_eq(i, all, 0) } else { al_vec_ref(all, i) });
            let rest_mask = al_wrap((eligible - bit));
            if ((k > best_k) && al_truthy(xa_air_ra_lx_fits_p(al_vec_ref(active, i), rs, s))) {
                xa_air_ra_lx_partner_best(tail(ps), all, rest_mask, active, rs, s, i, k)
            } else {
                xa_air_ra_lx_partner_best(tail(ps), all, rest_mask, active, rs, s, best, best_k)
            }
        }
    }
}

/// Linear-scan context `(vec target clob-map allow-gc-p allow-raw-root-p names idx-map pools pool-masks csp-v pos-mask
/// caller-mask softv)`: the register numbering of `target`, the clobber structure's call/default-safepoint vector, its
/// explicit clobbers as position -> register mask (nil when none, or when `masks-p`: every record carries its clobber
/// mask) and its soft fixed-operand uses by register index (nil when none).
pub fn xa_air_ra_lx_context(target: Val, clob_map: Val, allow_gc_p: Val, allow_raw_root_p: Val, masks_p: Val) -> Val {
    let names = xa_air_ra_tgt_reg_names(target);
    let idx_m = xa_air_ra_tgt_reg_idx_map(target);
    let exp_m = clob_map[2];
    let soft_m = (if (clob_map.len() > 3) { clob_map[3] } else { None });
    vec![
        target,
        clob_map,
        allow_gc_p,
        allow_raw_root_p,
        names,
        idx_m,
        xa_air_ra_tgt_idx_pools_vec(target),
        xa_air_ra_tgt_pool_mask_vec(target),
        clob_map[1],
        if (al_truthy(masks_p) || (exp_m.len() == 0)) {
            None
        } else {
            xa_air_ra_lx_pos_masks(map_keys(exp_m), exp_m, idx_m, HashMap::new())
        },
        xa_air_ra_tgt_caller_mask(target),
        if (soft_m.is_none() || (soft_m.len() == 0)) {
            None
        } else {
            xa_air_ra_lx_soft_vec(0, names.len(), names, soft_m, None)
        }
    ]
}

/// Adds the register bit of every numbered register in `regs` at each of its explicit clobber positions (`exp-m`:
/// register -> ascending position vector) to the position -> register mask map `m`.
pub fn xa_air_ra_lx_pos_masks(regs: Val, exp_m: Val, idx_m: Val, m: Val) -> Val {
    if regs.is_none() {
        m
    } else {
        let i = idx_m.get(head(regs));
        xa_air_ra_lx_pos_masks(tail(regs), exp_m, idx_m, if i.is_none() {
            m
        } else {
            xa_air_ra_lx_pos_masks_v(exp_m.get(head(regs)), 0, al_wrap((1 << (i & 63))), m)
        })
    }
}

/// Adds register bit `bit` at every position of vector `v` from index `k`.
pub fn xa_air_ra_lx_pos_masks_v(v: Val, k: Val, bit: Val, m: Val) -> Val {
    if (k >= v.len()) {
        m
    } else {
        let p = al_vec_ref(v, k);
        let c = m.get(p);
        xa_air_ra_lx_pos_masks_v(v, al_wrap((k + 1)), bit, map_put(m, p, (if c.is_none() { bit } else { (c | bit) })))
    }
}

/// Vector of the soft fixed-operand `(pos . vid)` lists by register index (registers `names[i..n)`).
pub fn xa_air_ra_lx_soft_vec(i: Val, n: Val, names: Val, soft_m: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_ra_lx_soft_vec(al_wrap((i + 1)), n, names, soft_m, cons(soft_m.get(al_vec_ref(names, i)), acc))
    }
}

/// Fixnum mask of the registers clobbered where `iv` is live across an instruction: its hole-aware crossed positions
/// against the calls and default safepoints (every caller-saved register) and the explicit per-position clobbers; a
/// span-only record (xp = `span`) falls back to the per-register span test.
pub fn xa_air_ra_lx_clob_mask(iv: Val, cx: Val) -> Val {
    let xp = xa_air_ra_iv_xp(iv);
    if (iv.len() > 16) {
        iv[16]
    } else if xp.is_none() {
        0
    } else if al_eq(xp, sym("span")) {
        xa_air_ra_lx_span_mask(iv, cx[1], cx[4], 0, 0)
    } else {
        xa_air_ra_lx_xp_mask(xp, cx[8], cx[9], cx[10], 0)
    }
}

/// Clobber mask over ascending crossed positions `xp` (`csp-v`: call/default-safepoint positions clobbering the caller
/// mask `caller`; `pos-mask`: explicit clobbers by position, or nil).
pub fn xa_air_ra_lx_xp_mask(xp: Val, csp_v: Val, pos_mask: Val, caller: Val, acc: Val) -> Val {
    if xp.is_none() {
        acc
    } else {
        let p = head(xp);
        let a1 = (if al_truthy(xa_air_ra_vec_has_p(csp_v, p)) { (acc | caller) } else { acc });
        let pm = (if pos_mask.is_none() { None } else { pos_mask.get(p) });
        xa_air_ra_lx_xp_mask(tail(xp), csp_v, pos_mask, caller, (if pm.is_none() { a1 } else { (a1 | pm) }))
    }
}

/// Span-only clobber mask: bit i is set when xa-air-ra-reg-clobbered-p holds for register `names[i]` over the span.
pub fn xa_air_ra_lx_span_mask(iv: Val, clob_map: Val, names: Val, i: Val, acc: Val) -> Val {
    if (i >= names.len()) {
        acc
    } else {
        xa_air_ra_lx_span_mask(iv, clob_map, names, al_wrap((i + 1)), if al_truthy(xa_air_ra_reg_clobbered_p(al_vec_ref(names, i), iv[2], iv[3], clob_map)) {
            (acc | al_wrap((1 << (i & 63))))
        } else {
            acc
        })
    }
}

/// Candidate pool number of an interval (nil: spill), indexing the target's pool vectors: 0 val crossing, 1 val, 2/3
/// raw crossing (without/with the root registers), 4/5 raw (without/with the root registers), 6 fp crossing, 7 fp,
/// 8 simd; must-spill intervals and SIMD values crossing a call or safepoint get none. Raw values crossing a call or
/// safepoint never use scratch or fp; `allow-raw-root-p` (no safepoints, no staging) unlocks the root registers.
pub fn xa_air_ra_lx_cand_code(iv: Val, allow_raw_root_p: Val) -> Val {
    if al_truthy(iv[9]) {
        None
    } else {
        let rk = xa_air_ra_rep_kind(iv[1]);
        let protected_p = al_or(iv[4], || iv[5]);
        if al_eq(rk, sym("val")) {
            if al_truthy(protected_p) {
                0
            } else {
                1
            }
        } else if al_eq(rk, sym("raw-int")) {
            if al_truthy(protected_p) {
                if al_truthy(allow_raw_root_p) {
                    3
                } else {
                    2
                }
            } else if al_truthy(allow_raw_root_p) {
                5
            } else {
                4
            }
        } else if al_eq(rk, sym("fp")) {
            if al_truthy(protected_p) {
                6
            } else {
                7
            }
        } else if al_eq(rk, sym("simd")) {
            if al_truthy(protected_p) {
                None
            } else {
                8
            }
        } else {
            None
        }
    }
}

/// Register index of name `r` when it is a candidate (mask `cmask`), else -1.
pub fn xa_air_ra_lx_cand_idx(r: Val, idx_m: Val, cmask: Val) -> Val {
    if r.is_none() {
        -1
    } else {
        let i = idx_m.get(r);
        if ((!i.is_none()) && (!((cmask & al_wrap((1 << (i & 63)))) == 0))) {
            i
        } else {
            -1
        }
    }
}

/// Evicts for `iv` into register index `ev` (xa-air-ra-lx-evict-and-take), spilling `iv` when `ev` is -1 or the eviction
/// is refused.
pub fn xa_air_ra_lx_evict_or_spill(iv: Val, rs: Val, ev: Val, cx: Val, st: Val) -> Val {
    if (ev < 0) {
        xa_air_ra_ls_spill_iv(iv, st)
    } else {
        let r = xa_air_ra_lx_evict_and_take(iv, rs, ev, al_vec_ref(cx[4], ev), st);
        if r.is_none() {
            xa_air_ra_ls_spill_iv(iv, st)
        } else {
            r
        }
    }
}

/// Linear-scan allocation step honoring must-spill, fixed hints, tied coalescing, edge-copy partners, entry-parameter
/// preferences, free registers and density eviction, in that order.
pub fn xa_air_ra_ls_step(iv: Val, cx: Val, st: Val) -> Val {
    let s = iv[2];
    let code = xa_air_ra_lx_cand_code(iv, cx[3]);
    let cands = (if code.is_none() { None } else { al_vec_ref(cx[6], code) });
    if cands.is_none() {
        xa_air_ra_ls_spill_iv(iv, st)
    } else if (s < 0) {
        xa_air_ra_lx_assign(iv, None, head(cands), al_vec_ref(cx[4], head(cands)), st)
    } else {
        xa_air_ra_lx_step_live(iv, s, cands, al_vec_ref(cx[7], code), cx, st)
    }
}

/// ls-step for a referenced interval with candidate index list `cands` (mask `cmask`): the fixed hint first.
pub fn xa_air_ra_lx_step_live(iv: Val, s: Val, cands: Val, cmask: Val, cx: Val, st: Val) -> Val {
    let e = iv[3];
    let rs = xa_air_ra_iv_ranges(iv);
    let cm = xa_air_ra_lx_clob_mask(iv, cx);
    let active = st[1];
    let names = cx[4];
    let fi = xa_air_ra_lx_cand_idx(iv[6], cx[5], cmask);
    if ((fi >= 0) && ((cm & al_wrap((1 << (fi & 63)))) == 0)) {
        if al_truthy(xa_air_ra_lx_fits_p(al_vec_ref(active, fi), rs, s)) {
            xa_air_ra_lx_assign(iv, rs, fi, al_vec_ref(names, fi), st)
        } else {
            let alt = xa_air_ra_lx_pick_free(cands, active, rs, s, cm, cx[11], iv[0]);
            if (alt >= 0) {
                xa_air_ra_lx_assign(iv, rs, alt, al_vec_ref(names, alt), st)
            } else {
                let wm = xa_air_ra_lx_weights(st);
                let st1 = xa_air_ra_lx_with_weights(st, wm);
                let iv_w = xa_air_ra_iv_density(iv, wm);
                let fconf = xa_air_ra_lx_conflict(al_vec_ref(active, fi), rs, s, None);
                let ev = if (xa_air_ra_evict_one_w(fconf, e, iv_w, wm) >= 0) {
                    fi
                } else {
                    xa_air_ra_lx_find_evict(cands, active, rs, s, cm, e, iv_w, wm, -1, 0, -1)
                };
                xa_air_ra_lx_evict_or_spill(iv, rs, ev, cx, st1)
            }
        }
    } else {
        xa_air_ra_lx_step_hints(iv, s, e, rs, cm, cands, cmask, cx, st)
    }
}

/// Hint tiers after the fixed hint: the tied source's register (a pure copy may also share it), then the secondary tie's
/// (x86-64 commutative ops), then xa-air-ra-lx-step-rest.
pub fn xa_air_ra_lx_step_hints(iv: Val, s: Val, e: Val, rs: Val, cm: Val, cands: Val, cmask: Val, cx: Val, st: Val) -> Val {
    let active = st[1];
    let loc_map = st[0];
    let names = cx[4];
    let idx_m = cx[5];
    let tied = iv[7];
    let tloc = (if tied.is_none() { None } else { loc_map.get(tied) });
    let ti = (if stringp(tloc) { xa_air_ra_lx_cand_idx(tloc, idx_m, cmask) } else { -1 });
    if ((ti >= 0) &&
        ((cm & al_wrap((1 << (ti & 63)))) == 0) &&
        al_truthy({
            let tocc = al_vec_ref(active, ti);
            al_or(xa_air_ra_lx_fits_p(tocc, rs, s), || xa_air_ra_lx_copy_fits_p(tocc, iv, rs, s))
        })) {
        xa_air_ra_lx_assign(iv, rs, ti, al_vec_ref(names, ti), st)
    } else {
        let t2 = xa_air_ra_iv_tied2(iv);
        let t2loc = (if t2.is_none() { None } else { loc_map.get(t2) });
        let t2i = (if stringp(t2loc) { xa_air_ra_lx_cand_idx(t2loc, idx_m, cmask) } else { -1 });
        if ((t2i >= 0) &&
            ((cm & al_wrap((1 << (t2i & 63)))) == 0) &&
            al_truthy(xa_air_ra_lx_fits_p(al_vec_ref(active, t2i), rs, s))) {
            xa_air_ra_lx_assign(iv, rs, t2i, al_vec_ref(names, t2i), st)
        } else {
            xa_air_ra_lx_step_rest(iv, s, e, rs, cm, cands, cmask, cx, st)
        }
    }
}

/// Hint tiers after the ties: an edge-copy partner's register, the entry-parameter preference, then a free candidate,
/// else density eviction or a spill.
pub fn xa_air_ra_lx_step_rest(iv: Val, s: Val, e: Val, rs: Val, cm: Val, cands: Val, cmask: Val, cx: Val, st: Val) -> Val {
    let active = st[1];
    let names = cx[4];
    let idx_m = cx[5];
    let pp = xa_air_ra_lx_partner(iv, cmask, active, rs, s, cm, st[0], idx_m);
    if (pp >= 0) {
        xa_air_ra_lx_assign(iv, rs, pp, al_vec_ref(names, pp), st)
    } else {
        let pf = xa_air_ra_lx_cand_idx(iv[10], idx_m, cmask);
        if ((pf >= 0) &&
            ((cm & al_wrap((1 << (pf & 63)))) == 0) &&
            al_truthy(xa_air_ra_lx_fits_p(al_vec_ref(active, pf), rs, s))) {
            xa_air_ra_lx_assign(iv, rs, pf, al_vec_ref(names, pf), st)
        } else {
            let r = xa_air_ra_lx_pick_free(cands, active, rs, s, cm, cx[11], iv[0]);
            if (r >= 0) {
                xa_air_ra_lx_assign(iv, rs, r, al_vec_ref(names, r), st)
            } else {
                let wm = xa_air_ra_lx_weights(st);
                let st1 = xa_air_ra_lx_with_weights(st, wm);
                let iv_w = xa_air_ra_iv_density(iv, wm);
                let ev = xa_air_ra_lx_find_evict(cands, active, rs, s, cm, e, iv_w, wm, -1, 0, -1);
                xa_air_ra_lx_evict_or_spill(iv, rs, ev, cx, st1)
            }
        }
    }
}

/// Drives the linear-scan allocator across all intervals sorted by start position.
pub fn xa_air_ra_ls_loop(sorted_ivs: Val, cx: Val, st: Val) -> Val {
    if sorted_ivs.is_none() {
        st
    } else {
        xa_air_ra_ls_loop(tail(sorted_ivs), cx, xa_air_ra_ls_step(head(sorted_ivs), cx, st))
    }
}

/// Initial linear-scan state for `target` (one empty occupancy list per numbered register) with weight slot `wst`.
pub fn xa_air_ra_lx_init_st(target: Val, wst: Val) -> Val {
    vec![
        HashMap::new(),
        xa_air_list_to_vec(xa_air_ra_lx_nils(xa_air_ra_tgt_reg_names(target).len(), None)),
        None,
        wst,
        0
    ]
}

/// A list of `n` nils.
pub fn xa_air_ra_lx_nils(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_air_ra_lx_nils(al_wrap((n - 1)), cons(None, acc))
    }
}

/// Collects the set of all physical registers actually assigned to at least one vreg.
pub fn xa_air_ra_collect_used_regs_map(vregs: Vec<Val>, i: i64, n: i64, loc_map: HashMap<Val, Val>, used_m: XaAirRaStrSet) -> XaAirRaStrSet {
    if (i >= n) {
        used_m
    } else {
        let vid = (al_vec_ref(vregs, i))[0];
        let loc = loc_map.get(vid);
        if stringp(loc) {
            xa_air_ra_collect_used_regs_map(vregs, al_wrap((i + 1)), n, loc_map, map_put(used_m, loc, true))
        } else {
            xa_air_ra_collect_used_regs_map(vregs, al_wrap((i + 1)), n, loc_map, used_m)
        }
    }
}

/// Filters a target callee-saved register list down to registers used by the allocation, preserving canonical ABI order.
pub fn xa_air_ra_filter_ordered_used(regs: XaAirRaRegList, used_m: XaAirRaStrSet, acc: XaAirRaRegList) -> XaAirRaRegList {
    if regs.is_none() {
        reverse(acc)
    } else {
        let r = head(regs);
        if used_m.contains_key(r) {
            xa_air_ra_filter_ordered_used(tail(regs), used_m, cons(r, acc))
        } else {
            xa_air_ra_filter_ordered_used(tail(regs), used_m, acc)
        }
    }
}

/// Shifts spilled `(gc-slot i)` indices up by `k` to reserve low GC slots `0..k-1` for callee-saved root registers.
pub fn xa_air_ra_offset_gc_loc_map(vregs: Val, i: Val, n: Val, k: Val, loc_map: Val, acc_m: Val, acc_list: Val) -> Val {
    if (i >= n) {
        cons(acc_m, xa_air_list_to_vec(reverse(acc_list)))
    } else {
        let vid = (al_vec_ref(vregs, i))[0];
        let loc = loc_map.get(vid);
        let nloc = if ((k > 0) && al_truthy(xa_air_ra_gc_slot_p(loc))) {
            vec![sym("gc-slot"), al_wrap((k + nth(1, loc)))]
        } else {
            loc
        };
        xa_air_ra_offset_gc_loc_map(vregs, al_wrap((i + 1)), n, k, loc_map, map_put(acc_m, vid, nloc), cons(nloc, acc_list))
    }
}

/// Post-allocation constraint-lowering pass over every minst (shared by BOTH allocate and allocate-fast!):
/// - Pre-inst: (use vid (fixed preg)) where loc != preg -> (ipos, vid, 'fixup-in, preg, loc, in-fl-pre, 'mov-noflags)
/// - Pre-inst: (use vid any/...) where loc is a slot -> (ipos, vid, 'reload, 'scratch-tmp, loc, in-fl-pre, 'mov-noflags)
/// - Pre-inst: (def dvid (tied use-idx)) where loc(dvid) != loc(uvid) -> (ipos, dvid, 'tied-copy, loc(dvid), loc(uvid), in-fl-pre, 'mov-noflags)
/// - Post-inst: (def dvid (fixed preg)) where loc != preg -> (dpos, dvid, 'fixup-out, loc, preg, in-fl-post, 'mov-noflags)
/// - Post-inst: (def dvid non-fixed) where loc is a slot -> (dpos, dvid, 'spill, loc, 'scratch-tmp, in-fl-post, 'mov-noflags)
pub fn xa_air_ra_lower_uses(uses: Val, ipos: Val, loc_map: Val, in_fl_pre: Val, acc: Val) -> Val {
    if uses.is_none() {
        acc
    } else {
        let u = head(uses);
        let vid = u[1];
        let con = u[2];
        let loc = loc_map.get(vid);
        if (pairp(con) && al_eq(head(con), sym("fixed"))) {
            let preg = nth(1, con);
            if (loc == preg) {
                xa_air_ra_lower_uses(tail(uses), ipos, loc_map, in_fl_pre, acc)
            } else {
                xa_air_ra_lower_uses(tail(uses), ipos, loc_map, in_fl_pre, cons(vec![ipos, vid, sym("fixup-in"), preg, loc, in_fl_pre, sym("mov-noflags")], acc))
            }
        } else if al_truthy(xa_air_ra_any_slot_p(loc)) {
            xa_air_ra_lower_uses(tail(uses), ipos, loc_map, in_fl_pre, cons(vec![ipos, vid, sym("reload"), sym("scratch-tmp"), loc, in_fl_pre, sym("mov-noflags")], acc))
        } else {
            xa_air_ra_lower_uses(tail(uses), ipos, loc_map, in_fl_pre, acc)
        }
    }
}

/// Emits pre-inst `tied-copy` moves and post-inst `fixup-out`/`spill` moves for each instruction's def operands.
pub fn xa_air_ra_lower_defs(defs: Val, uses: Val, ipos: Val, loc_map: Val, fr_cur: Val, in_fl_pre: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        let dvid = d[1];
        let con = d[2];
        let dpos = (if al_eq(con, sym("early")) { ipos } else { al_wrap((ipos + 1)) });
        let dloc = loc_map.get(dvid);
        let in_fl_post = xa_air_ra_in_flag_post_sorted_p(dpos, fr_cur);
        let acc1 = if (pairp(con) && al_eq(head(con), sym("tied")) && pairp(tail(con))) {
            {
                let uidx = nth(1, con);
                if (numberp(uidx) && (uidx >= 0) && (uidx < xa_list_len(uses))) {
                    let uvid = (nth(uidx, uses))[1];
                    let uloc = loc_map.get(uvid);
                    if (dloc == uloc) {
                        acc
                    } else {
                        cons(vec![ipos, dvid, sym("tied-copy"), dloc, uloc, in_fl_pre, sym("mov-noflags")], acc)
                    }
                } else {
                    acc
                }
            }
        } else {
            acc
        };
        let acc2 = (if (pairp(con) && al_eq(head(con), sym("fixed"))) { {
            let preg = nth(1, con);
            if (dloc == preg) {
                acc1
            } else {
                cons(vec![dpos, dvid, sym("fixup-out"), dloc, preg, in_fl_post, sym("mov-noflags")], acc1)
            }
        } } else { (if al_truthy(xa_air_ra_any_slot_p(dloc)) { cons(vec![dpos, dvid, sym("spill"), dloc, sym("scratch-tmp"), in_fl_post, sym("mov-noflags")], acc1) } else { acc1 }) });
        xa_air_ra_lower_defs(tail(defs), uses, ipos, loc_map, fr_cur, in_fl_pre, acc2)
    }
}

/// Walks one block's instructions in order to lower use and def operand constraints while tracking flag liveness.
pub fn xa_air_ra_lower_insts(minsts: Val, i: Val, n: Val, bstart: Val, loc_map: Val, fr_cur: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(acc, fr_cur)
    } else {
        let ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))));
        let fr_cur1 = xa_air_ra_advance_fr(ipos, fr_cur);
        let mi = al_vec_ref(minsts, i);
        let uses = mi[1];
        let defs = mi[2];
        let in_fl_pre = xa_air_ra_in_flag_pre_sorted_p(ipos, fr_cur1);
        let __th_1 = acc;
        let __th_2 = xa_air_ra_lower_uses(uses, ipos, loc_map, in_fl_pre, __th_1);
        let __th_3 = xa_air_ra_lower_defs(defs, uses, ipos, loc_map, fr_cur1, in_fl_pre, __th_2);
        xa_air_ra_lower_insts(minsts, al_wrap((i + 1)), n, bstart, loc_map, fr_cur1, __th_3)
    }
}

/// Runs the post-allocation constraint-lowering pass across all blocks in RPO order.
pub fn xa_air_ra_lower_constraints_blks(blks: Val, ord: Val, blk_spans: Val, loc_map: Val, fr_cur: Val, acc: Val) -> Val {
    if ord.is_none() {
        reverse(acc)
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let bstart = head(blk_spans.get(bid));
        let minsts = blk[4];
        let ir = xa_air_ra_lower_insts(minsts, 0, minsts.len(), bstart, loc_map, fr_cur, acc);
        xa_air_ra_lower_constraints_blks(blks, tail(ord), blk_spans, loc_map, tail(ir), head(ir))
    }
}

/// Segregate 16-byte SIMD slots on 16-byte boundaries before 8-byte scalar slots
pub fn xa_air_ra_raw_layout_stats(i: Val, raw_next: Val, raw_sizes: Val, n16: Val, n8: Val) -> Val {
    if (i >= raw_next) {
        cons(n16, n8)
    } else {
        let sz0 = raw_sizes.get(i);
        let sz = (if sz0.is_none() { 8 } else { sz0 });
        if (sz > 8) {
            xa_air_ra_raw_layout_stats(al_wrap((i + 1)), raw_next, raw_sizes, al_wrap((n16 + 1)), n8)
        } else {
            xa_air_ra_raw_layout_stats(al_wrap((i + 1)), raw_next, raw_sizes, n16, al_wrap((n8 + 1)))
        }
    }
}

/// Pairs each saved GC root register with its dedicated low GC slot index `0..k-1`.
pub fn xa_air_ra_mk_saved_root_slots(roots: Val, idx: Val, acc: Val) -> Val {
    if roots.is_none() {
        reverse(acc)
    } else {
        xa_air_ra_mk_saved_root_slots(tail(roots), al_wrap((idx + 1)), cons(cons(idx, head(roots)), acc))
    }
}

/// Region-based arena-exit scrub plan:
/// - live-locs: ONLY locations of vregs truly live ACROSS ae-pos (inside one of their live ranges) (NEVER res-vids!)
/// - scrub-locs: locations of ALL val vregs born in closing-rid (regardless of linear position!)
///               not live across ae-pos.
pub fn xa_air_ra_live_across_ae_locs(ivs: Val, ae_pos: Val, loc_map: Val, acc_m: Val) -> Val {
    if ivs.is_none() {
        acc_m
    } else {
        let iv = head(ivs);
        let vid = iv[0];
        let rk = xa_air_ra_rep_kind(iv[1]);
        let s = iv[2];
        let live_p = if (s >= 0) {
            (if (s < ae_pos) { xa_air_ra_ranges_across_p(xa_air_ra_iv_ranges(iv), ae_pos) } else { None })
        } else {
            None
        };
        if (al_truthy(live_p) && al_eq(rk, sym("val"))) {
            let loc = loc_map.get(vid);
            if (!loc.is_none()) {
                xa_air_ra_live_across_ae_locs(tail(ivs), ae_pos, loc_map, map_put(acc_m, loc, true))
            } else {
                xa_air_ra_live_across_ae_locs(tail(ivs), ae_pos, loc_map, acc_m)
            }
        } else {
            xa_air_ra_live_across_ae_locs(tail(ivs), ae_pos, loc_map, acc_m)
        }
    }
}

/// Collects GC slots and root registers holding dead `val` vregs born in `closing-rid` that must be zeroed at arena exit.
pub fn xa_air_ra_scrub_locs_for_ae(ivs: Val, closing_rid: Val, res_vids: Val, live_locs: Val, loc_map: Val, target: Val, seen: Val, acc: Val) -> Val {
    if ivs.is_none() {
        reverse(acc)
    } else {
        let iv = head(ivs);
        let vid = iv[0];
        let rk = xa_air_ra_rep_kind(iv[1]);
        let ab_rid = iv[8];
        let matches_region = ((!ab_rid.is_none()) && (closing_rid.is_none() || (ab_rid == closing_rid)));
        if (al_truthy(matches_region) &&
            al_eq(rk, sym("val")) &&
            (!(al_truthy(xa_air_ra_in_list_p(vid, res_vids))))) {
            let loc = loc_map.get(vid);
            if loc.is_none() {
                xa_air_ra_scrub_locs_for_ae(tail(ivs), closing_rid, res_vids, live_locs, loc_map, target, seen, acc)
            } else {
                let scrubbable = al_or(
                    xa_air_ra_gc_slot_p(loc),
                    || (if stringp(loc) { xa_air_ra_tgt_is_root_p(target, loc) } else { None })
                );
                if (al_truthy(scrubbable) && (!live_locs.contains_key(loc)) && (!seen.contains_key(loc))) {
                    xa_air_ra_scrub_locs_for_ae(tail(ivs), closing_rid, res_vids, live_locs, loc_map, target, map_put(seen, loc, true), cons(loc, acc))
                } else {
                    xa_air_ra_scrub_locs_for_ae(tail(ivs), closing_rid, res_vids, live_locs, loc_map, target, seen, acc)
                }
            }
        } else {
            xa_air_ra_scrub_locs_for_ae(tail(ivs), closing_rid, res_vids, live_locs, loc_map, target, seen, acc)
        }
    }
}

/// Builds the `(ae-pos scrub-locs)` scrub plan for every `h.arena.exit` instruction in the function.
pub fn xa_air_ra_build_scrub_plan(ae_list: Val, ivs: Val, loc_map: Val, target: Val, acc: Val) -> Val {
    if ae_list.is_none() {
        reverse(acc)
    } else {
        let ae = head(ae_list);
        let ae_pos = nth(0, ae);
        let res_vids = nth(1, ae);
        let closing_rid = nth(2, ae);
        let live_locs = xa_air_ra_live_across_ae_locs(ivs, ae_pos, loc_map, HashMap::new());
        let scrub_locs = xa_air_ra_scrub_locs_for_ae(ivs, closing_rid, res_vids, live_locs, loc_map, target, HashMap::new(), None);
        xa_air_ra_build_scrub_plan(tail(ae_list), ivs, loc_map, target, cons(vec![ae_pos, scrub_locs], acc))
    }
}

/// Returns the suffix of `ord` whose first block's linear span `[lo, hi)` contains `pos` (nil when none does).
/// Arena exits are visited in ascending position order, so each lookup resumes from the previous suffix (O(B + E)).
pub fn xa_air_ra_find_pos_blk_rest(ord: Val, blk_spans: Val, pos: Val) -> Val {
    if ord.is_none() {
        None
    } else {
        let sp = blk_spans.get(head(ord));
        if ((!sp.is_none()) && (pos >= head(sp)) && (pos < tail(sp))) {
            ord
        } else {
            xa_air_ra_find_pos_blk_rest(tail(ord), blk_spans, pos)
        }
    }
}

/// Moves the pending arena-exit candidates read by `opnds` from `pend` into `live`; returns `(vec pend live)`.
pub fn xa_air_ra_ae_mark_uses(opnds: Val, pend: Val, live: Val) -> Val {
    if opnds.is_none() {
        vec![pend, live]
    } else {
        let v = head(opnds)[1];
        if pend.contains_key(v) {
            xa_air_ra_ae_mark_uses(tail(opnds), map_del(pend, v), map_put(live, v, true))
        } else {
            xa_air_ra_ae_mark_uses(tail(opnds), pend, live)
        }
    }
}

/// Drops the pending candidates redefined by `opnds` (block params or defs): they are dead on this path.
pub fn xa_air_ra_ae_kill_vids(vids: Val, pend: Val) -> Val {
    if vids.is_none() {
        pend
    } else if pend.contains_key(head(vids)) {
        xa_air_ra_ae_kill_vids(tail(vids), map_del(pend, head(vids)))
    } else {
        xa_air_ra_ae_kill_vids(tail(vids), pend)
    }
}

/// Scans `minsts[i..n-1]` once for every pending candidate (uses before defs, like the exact checker), stopping early
/// when nothing is pending; returns `(vec pend live steps)`.
pub fn xa_air_ra_ae_mscan(minsts: Val, i: Val, n: Val, pend: Val, live: Val, steps: Val) -> Val {
    if ((i >= n) || (pend.len() == 0)) {
        vec![pend, live, steps]
    } else {
        let mi = al_vec_ref(minsts, i);
        let ul = xa_air_ra_ae_mark_uses(mi[1], pend, live);
        let p1 = xa_air_ra_ae_kill_vids(xa_air_ra_liv_opnds_vids(mi[2], None), ul[0]);
        xa_air_ra_ae_mscan(minsts, al_wrap((i + 1)), n, p1, ul[1], al_wrap((steps + 1)))
    }
}

/// Moves pending candidates read as sources by the outgoing edge-copy pairs `pairs` into `live`; returns `(vec pend live)`.
pub fn xa_air_ra_ae_mark_ec_pairs(pairs: Val, pend: Val, live: Val) -> Val {
    if pairs.is_none() {
        vec![pend, live]
    } else {
        let v = tail(head(pairs));
        if pend.contains_key(v) {
            xa_air_ra_ae_mark_ec_pairs(tail(pairs), map_del(pend, v), map_put(live, v, true))
        } else {
            xa_air_ra_ae_mark_ec_pairs(tail(pairs), pend, live)
        }
    }
}

/// Applies every outgoing edge-copy list of a block (they read at block end) to the pending set; returns `(vec pend live)`.
pub fn xa_air_ra_ae_mark_ecs(ecs: Val, pend: Val, live: Val) -> Val {
    if ecs.is_none() {
        vec![pend, live]
    } else {
        let r = xa_air_ra_ae_mark_ec_pairs(nth(1, head(ecs)), pend, live);
        xa_air_ra_ae_mark_ecs(tail(ecs), r[0], r[1])
    }
}

/// Pushes `(succ . pend)` worklist entries for every successor of a block that still has pending candidates.
pub fn xa_air_ra_ae_push_succs(succs: Val, pend: Val, wl: Val) -> Val {
    if succs.is_none() {
        wl
    } else {
        xa_air_ra_ae_push_succs(tail(succs), pend, cons(cons(head(succs), pend), wl))
    }
}

/// Returns the keys `ks` of a pending set that were not yet propagated through a block entry (`seen-b` may be nil).
pub fn xa_air_ra_ae_unseen(ks: Val, seen_b: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else if ((!seen_b.is_none()) && seen_b.contains_key(head(ks))) {
        xa_air_ra_ae_unseen(tail(ks), seen_b, acc)
    } else {
        xa_air_ra_ae_unseen(tail(ks), seen_b, map_put(acc, head(ks), true))
    }
}

/// Adds the keys `ks` to the per-block seen set `seen-b` (nil when empty).
pub fn xa_air_ra_ae_seen_add(ks: Val, seen_b: Val) -> Val {
    if ks.is_none() {
        seen_b
    } else {
        xa_air_ra_ae_seen_add(tail(ks), map_put((if seen_b.is_none() { HashMap::new() } else { seen_b }), head(ks), true))
    }
}

/// Forward worklist of one arena exit's liveness pass: each `(bid . pend)` entry only propagates candidates not yet seen
/// at that block entry, so every (block, candidate) pair is scanned at most once. Returns `(vec live steps)`, or nil once
/// `steps` exceeds `budget` (the caller then falls back to the linear-span check).
pub fn xa_air_ra_ae_pass_loop(blks: Val, wl: Val, seen: Val, live: Val, ncand: Val, steps: Val, budget: Val) -> Val {
    if (wl.is_none() || (live.len() >= ncand)) {
        vec![live, steps]
    } else if (steps > budget) {
        None
    } else {
        let ent = head(wl);
        let b = head(ent);
        let seen_b = seen.get(b);
        let new = xa_air_ra_ae_unseen(map_keys(tail(ent)), seen_b, HashMap::new());
        if (new.len() == 0) {
            xa_air_ra_ae_pass_loop(blks, tail(wl), seen, live, ncand, al_wrap((steps + 1)), budget)
        } else {
            let blk = al_vec_ref(blks, b);
            let seen1 = map_put(seen, b, xa_air_ra_ae_seen_add(map_keys(new), seen_b));
            let p0 = xa_air_ra_ae_kill_vids(blk[3], new);
            let minsts = blk[4];
            let sc = xa_air_ra_ae_mscan(minsts, 0, minsts.len(), p0, live, al_wrap((steps + 1)));
            let ec = xa_air_ra_ae_mark_ecs(blk[6], sc[0], sc[1]);
            let pend = ec[0];
            xa_air_ra_ae_pass_loop(blks, (if (pend.len() == 0) { tail(wl) } else { xa_air_ra_ae_push_succs(blk[5], pend, tail(wl)) }), seen1, ec[1], ncand, sc[2], budget)
        }
    }
}

/// Steps the active catch stack through `minsts[i..lim-1]` (before an arena exit) and returns `(cstk . ce-rem)`.
pub fn xa_air_ra_ae_post_cstk_pre(minsts: Val, i: Val, lim: Val, cstk: Val, ce_rem: Val) -> Val {
    if (i >= lim) {
        cons(cstk, ce_rem)
    } else {
        let fl = xa_air_ra_minst_flags(al_vec_ref(minsts, i));
        let ce_hit = (pairp(ce_rem) && (head(head(ce_rem)) == i));
        let ce_next = (if al_truthy(ce_hit) { tail(ce_rem) } else { ce_rem });
        let cstk1 = (if al_truthy(ce_hit) { cons(tail(head(ce_rem)), cstk) } else { (if (!((fl & 128) == 0)) { (if pairp(cstk) { tail(cstk) } else { None }) } else { cstk }) });
        xa_air_ra_ae_post_cstk_pre(minsts, al_wrap((i + 1)), lim, cstk1, ce_next)
    }
}

/// Collects abnormal handler targets reachable from `minsts[i..n-1]` (strictly after an arena exit).
pub fn xa_air_ra_ae_post_abn_suf(minsts: Val, i: Val, n: Val, cstk: Val, ce_rem: Val, abn_acc: Val) -> Val {
    if (i >= n) {
        abn_acc
    } else {
        let mi = al_vec_ref(minsts, i);
        let fl = xa_air_ra_minst_flags(mi);
        let ce_hit = (pairp(ce_rem) && (head(head(ce_rem)) == i));
        let ce_next = (if al_truthy(ce_hit) { tail(ce_rem) } else { ce_rem });
        if al_truthy(ce_hit) {
            let hid = tail(head(ce_rem));
            xa_air_ra_ae_post_abn_suf(minsts, al_wrap((i + 1)), n, cons(hid, cstk), ce_next, cons(hid, abn_acc))
        } else if (!((fl & 128) == 0)) {
            xa_air_ra_ae_post_abn_suf(minsts, al_wrap((i + 1)), n, (if pairp(cstk) { tail(cstk) } else { None }), ce_next, abn_acc)
        } else if (pairp(cstk) && ((!((fl & 2) == 0)) || (mi[0] == "h.catch-ret"))) {
            xa_air_ra_ae_post_abn_suf(minsts, al_wrap((i + 1)), n, cstk, ce_next, xa_append_fast(cstk, abn_acc))
        } else {
            xa_air_ra_ae_post_abn_suf(minsts, al_wrap((i + 1)), n, cstk, ce_next, abn_acc)
        }
    }
}

/// Exact successor list reachable strictly after instruction index `i0 - 1` (`h.arena.exit`) in a block carrying
/// abnormal catch edges: all normal successors plus handlers active at calls or catches in `minsts[i0..n-1]`.
pub fn xa_air_ra_ae_post_succs(blk: Val, in_cstk: Val, i0: Val) -> Val {
    let minsts = xa_air_ra_mblk_minsts(blk);
    let n = minsts.len();
    let i_lim = (if (i0 < 0) { 0 } else { (if (i0 > n) { n } else { i0 }) });
    let pre = xa_air_ra_ae_post_cstk_pre(minsts, 0, i_lim, in_cstk, xa_air_ra_mblk_catch_enters(blk));
    let abn = xa_air_ra_ae_post_abn_suf(minsts, i_lim, n, head(pre), tail(pre), None);
    let ns = xa_air_ra_mblk_norm_succs(blk);
    if abn.is_none() {
        ns
    } else {
        xa_air_ra_iset_union(ns, xa_air_ra_iset_from_list(abn))
    }
}

/// Adds every vreg in `vids` not in `excl` to live map `m`.
pub fn xa_air_ra_ae_add_live_vids(vids: Val, excl: Val, m: Val) -> Val {
    if vids.is_none() {
        m
    } else if excl.contains_key(head(vids)) {
        xa_air_ra_ae_add_live_vids(tail(vids), excl, m)
    } else {
        xa_air_ra_ae_add_live_vids(tail(vids), excl, map_put(m, head(vids), true))
    }
}

/// Adds edge-copy source vregs from `pairs` into live map `m`.
pub fn xa_air_ra_ae_add_ec_pairs(pairs: Val, m: Val) -> Val {
    if pairs.is_none() {
        m
    } else {
        xa_air_ra_ae_add_ec_pairs(tail(pairs), map_put(m, tail(head(pairs)), true))
    }
}

/// Adds outgoing edge-copy sources for edges targeting any block in `ps-m` into live map `m`.
pub fn xa_air_ra_ae_add_ecs(ecs: Val, ps_m: Val, m: Val) -> Val {
    if ecs.is_none() {
        m
    } else {
        let e = head(ecs);
        xa_air_ra_ae_add_ecs(tail(ecs), ps_m, (if ps_m.contains_key(nth(0, e)) { xa_air_ra_ae_add_ec_pairs(nth(1, e), m) } else { m }))
    }
}

/// Builds the exact live-out map for successors `succs` (excluding each successor's formal block parameters).
pub fn xa_air_ra_ae_succs_live_out(succs: Val, blks: Val, nblks: Val, live_in: Val, m: Val) -> Val {
    if succs.is_none() {
        m
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < nblks) && (s < live_in.len())) {
            let lin = al_vec_ref(live_in, s);
            let pm = xa_air_ra_wl_set_loop((al_vec_ref(blks, s))[3], HashMap::new());
            xa_air_ra_ae_succs_live_out(tail(succs), blks, nblks, live_in, xa_air_ra_ae_add_live_vids(lin, pm, m))
        } else {
            xa_air_ra_ae_succs_live_out(tail(succs), blks, nblks, live_in, m)
        }
    }
}

/// Backward live-set scan over `minsts[i..stop]` (from block end down to `stop = i_ae + 1`).
pub fn xa_air_ra_ae_bwd_scan(minsts: Val, i: Val, stop: Val, live: Val) -> Val {
    if (i < stop) {
        live
    } else {
        let mi = al_vec_ref(minsts, i);
        let __th_1 = live;
        let __th_2 = xa_air_ra_chk_live_kill(mi[2], __th_1);
        let __th_3 = xa_air_ra_chk_live_gen(mi[1], __th_2);
        xa_air_ra_ae_bwd_scan(minsts, al_wrap((i - 1)), stop, __th_3)
    }
}

/// Exact locations of `val` vregs truly live across `h.arena.exit` at index `i-ae` in a block carrying abnormal catch
/// edges, excluding handlers that are no longer reachable from the block suffix `minsts[i-ae+1..n-1]`.
pub fn xa_air_ra_ae_exact_live_locs(blks: Val, bid: Val, i_ae: Val, live_in: Val, cstk_in: Val, loc_map: Val, vrep_m: Val) -> Val {
    let blk = al_vec_ref(blks, bid);
    let minsts = blk[4];
    let n = minsts.len();
    let i0 = al_wrap((i_ae + 1));
    let ps = xa_air_ra_ae_post_succs(blk, cstk_in.get(bid), i0);
    let ps_m = xa_air_ra_wl_set_loop(ps, HashMap::new());
    let lo0 = xa_air_ra_ae_succs_live_out(ps, blks, blks.len(), live_in, HashMap::new());
    let lo1 = xa_air_ra_ae_add_ecs(blk[6], ps_m, lo0);
    let live_after = xa_air_ra_ae_bwd_scan(minsts, al_wrap((n - 1)), i0, lo1);
    let dset = if ((i_ae >= 0) && (i_ae < n)) {
        xa_air_ra_chk_live_gen((al_vec_ref(minsts, i_ae))[2], HashMap::new())
    } else {
        HashMap::new()
    };
    xa_air_ra_chk_ae_live_locs(map_keys(live_after), dset, loc_map, vrep_m, HashMap::new())
}

/// True when any `h.arena.exit` in `ae-list` resides in a block carrying abnormal catch edges (slot 9 present).
pub fn xa_air_ra_ae_any_abn_p(ae_list: Val, blks: Val, ord_rem: Val, blk_spans: Val) -> Val {
    if ae_list.is_none() {
        None
    } else {
        let ord1 = xa_air_ra_find_pos_blk_rest(ord_rem, blk_spans, nth(0, head(ae_list)));
        if ord1.is_none() {
            xa_air_ra_ae_any_abn_p(tail(ae_list), blks, ord_rem, blk_spans)
        } else if al_truthy(xa_air_ra_mblk_has_norm_succs_p(al_vec_ref(blks, head(ord1)))) {
            true
        } else {
            xa_air_ra_ae_any_abn_p(tail(ae_list), blks, ord1, blk_spans)
        }
    }
}

/// Builds the full-allocator scrub plan when at least one `h.arena.exit` shares a block with abnormal catch edges,
/// using exact post-exit suffix liveness there so dead arena-born roots are scrubbed after an earlier `h.catch.exit`.
pub fn xa_air_ra_build_scrub_plan_abn(ae_list: Val, blks: Val, ord_rem: Val, blk_spans: Val, ivs: Val, loc_map: Val, target: Val, live_in: Val, cstk_in: Val, vrep_m: Val, acc: Val) -> Val {
    if ae_list.is_none() {
        reverse(acc)
    } else {
        let ae = head(ae_list);
        let ae_pos = nth(0, ae);
        let res_vids = nth(1, ae);
        let closing_rid = nth(2, ae);
        let ord1 = xa_air_ra_find_pos_blk_rest(ord_rem, blk_spans, ae_pos);
        let ae_bid = (if ord1.is_none() { None } else { head(ord1) });
        let live_locs = if ((!ae_bid.is_none()) && al_truthy(xa_air_ra_mblk_has_norm_succs_p(al_vec_ref(blks, ae_bid)))) {
            xa_air_ra_ae_exact_live_locs(blks, ae_bid, al_wrap((al_wrap(al_div(al_wrap((ae_pos - head(blk_spans.get(ae_bid)))), 2)) - 1)), live_in, cstk_in, loc_map, vrep_m)
        } else {
            xa_air_ra_live_across_ae_locs(ivs, ae_pos, loc_map, HashMap::new())
        };
        let scrub_locs = xa_air_ra_scrub_locs_for_ae(ivs, closing_rid, res_vids, live_locs, loc_map, target, HashMap::new(), None);
        xa_air_ra_build_scrub_plan_abn(tail(ae_list), blks, (if ord1.is_none() { ord_rem } else { ord1 }), blk_spans, ivs, loc_map, target, live_in, cstk_in, vrep_m, cons(vec![ae_pos, scrub_locs], acc))
    }
}

/// One exact forward liveness pass for ALL candidates `cands` (vid -> t) of the arena exit at `ae-pos` in block `ae-bid`:
/// scans the rest of the exit block from the instruction after the exit, then the reachable CFG (filtering abnormal
/// catch edges that are no longer reachable from the block suffix). Returns `(vec live steps)`, or nil on budget exhaust.
pub fn xa_air_ra_ae_live_pass(blks: Val, ae_bid: Val, ae_bs: Val, ae_pos: Val, cands: Val, cstk_in: Val, steps: Val, budget: Val) -> Val {
    let blk = al_vec_ref(blks, ae_bid);
    let minsts = blk[4];
    let n = minsts.len();
    let i0 = al_wrap(al_div(al_wrap((ae_pos - ae_bs)), 2));
    let sc = xa_air_ra_ae_mscan(minsts, (if (i0 < 0) { 0 } else { i0 }), n, cands, HashMap::new(), al_wrap((steps + 1)));
    let ec = xa_air_ra_ae_mark_ecs(blk[6], sc[0], sc[1]);
    let pend = ec[0];
    if (pend.len() == 0) {
        vec![ec[1], sc[2]]
    } else {
        let ps = if al_truthy(xa_air_ra_mblk_has_norm_succs_p(blk)) {
            xa_air_ra_ae_post_succs(blk, cstk_in.get(ae_bid), i0)
        } else {
            blk[5]
        };
        if ps.is_none() {
            vec![ec[1], sc[2]]
        } else {
            xa_air_ra_ae_pass_loop(blks, xa_air_ra_ae_push_succs(ps, pend, None), HashMap::new(), ec[1], cands.len(), sc[2], budget)
        }
    }
}

/// Collects the `val` vregs whose linear span crosses `ae-pos` as `(vec cands vid->loc)` liveness candidates.
pub fn xa_air_ra_ae_span_cands(ivs: Val, ae_pos: Val, loc_map: Val, cands: Val, locs: Val) -> Val {
    if ivs.is_none() {
        vec![cands, locs]
    } else {
        let iv = head(ivs);
        let vid = iv[0];
        let s = iv[2];
        let loc = loc_map.get(vid);
        if ((s >= 0) &&
            (s < ae_pos) &&
            al_eq(xa_air_ra_rep_kind(iv[1]), sym("val")) &&
            (!loc.is_none()) &&
            al_truthy(xa_air_ra_ranges_across_p(xa_air_ra_iv_ranges(iv), ae_pos))) {
            xa_air_ra_ae_span_cands(tail(ivs), ae_pos, loc_map, map_put(cands, vid, true), map_put(locs, vid, loc))
        } else {
            xa_air_ra_ae_span_cands(tail(ivs), ae_pos, loc_map, cands, locs)
        }
    }
}

/// Maps the live candidate vids `ks` to the set of their locations.
pub fn xa_air_ra_ae_live_locs(ks: Val, locs: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_air_ra_ae_live_locs(tail(ks), locs, map_put(acc, locs.get(head(ks)), true))
    }
}

/// Total MIR instruction count of `blks[i..n-1]`, sizing the fast scrub-plan step budget.
pub fn xa_air_ra_ae_count_insts(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_ra_ae_count_insts(blks, al_wrap((i + 1)), n, al_wrap((acc + al_wrap((1 + ((al_vec_ref(blks, i))[4]).len())))))
    }
}

/// Builds the `(ae-pos scrub-locs)` scrub plan for the fast allocator with exact forward liveness and catch-stack-aware
/// abnormal edge filtering (`cstk-in`), sharing one O(N) step budget across all exits.
pub fn xa_air_ra_build_scrub_plan_fast_cs(ae_list: Val, blks: Val, ord_rem: Val, blk_spans: Val, ivs: Val, loc_map: Val, target: Val, cstk_in: Val, steps: Val, budget: Val, acc: Val) -> Val {
    if ae_list.is_none() {
        reverse(acc)
    } else {
        let ae = head(ae_list);
        let ae_pos = nth(0, ae);
        let res_vids = nth(1, ae);
        let closing_rid = nth(2, ae);
        let ord1 = xa_air_ra_find_pos_blk_rest(ord_rem, blk_spans, ae_pos);
        let ae_bid = (if ord1.is_none() { None } else { head(ord1) });
        let cl = xa_air_ra_ae_span_cands(ivs, ae_pos, loc_map, HashMap::new(), HashMap::new());
        let cands = cl[0];
        let pass = if (ae_bid.is_none() || (steps > budget) || (cands.len() == 0)) {
            None
        } else {
            xa_air_ra_ae_live_pass(blks, ae_bid, head(blk_spans.get(ae_bid)), ae_pos, cands, cstk_in, steps, budget)
        };
        let live_locs = (if (!pass.is_none()) { xa_air_ra_ae_live_locs(map_keys(pass[0]), cl[1], HashMap::new()) } else { (if (cands.len() == 0) { HashMap::new() } else { xa_air_ra_live_across_ae_locs(ivs, ae_pos, loc_map, HashMap::new()) }) });
        let steps1 = (if (!pass.is_none()) { pass[1] } else { (if (ae_bid.is_none() || (cands.len() == 0)) { steps } else { al_wrap((budget + 1)) }) });
        let scrub_locs = xa_air_ra_scrub_locs_for_ae(ivs, closing_rid, res_vids, live_locs, loc_map, target, HashMap::new(), None);
        xa_air_ra_build_scrub_plan_fast_cs(tail(ae_list), blks, (if ord1.is_none() { ord_rem } else { ord1 }), blk_spans, ivs, loc_map, target, cstk_in, steps1, budget, cons(vec![ae_pos, scrub_locs], acc))
    }
}

/// Builds the `(ae-pos scrub-locs)` scrub plan for the fast allocator with one exact forward liveness pass per arena exit,
/// so cold/catch siblings laid out after an exit never suppress its scrubs. All passes share one step budget linear in the
/// function size (keeping the fallback allocator strictly O(N)); exits left once it runs out use the linear-span check.
pub fn xa_air_ra_build_scrub_plan_fast(ae_list: Val, blks: Val, ord_rem: Val, blk_spans: Val, ivs: Val, loc_map: Val, target: Val, steps: Val, budget: Val, acc: Val) -> Val {
    xa_air_ra_build_scrub_plan_fast_cs(ae_list, blks, ord_rem, blk_spans, ivs, loc_map, target, HashMap::new(), steps, budget, acc)
}

/// Resolve edge-copies on all blocks using loc-map, tagging SIMD slots for class-safe cycle breaking
/// Re-tags raw stack slots belonging to `simd` vregs as `simd-slot` so parallel-copy resolution uses 16-byte temps.
pub fn xa_air_ra_parcopy_tag_loc(vid: Val, loc: Val, vrep_m: Val) -> Val {
    if (al_truthy(xa_air_ra_raw_slot_p(loc)) && (!vrep_m.is_none())) {
        let rep = xa_air_ra_vrep_get(vrep_m, vid);
        if ((!rep.is_none()) && (rep == "simd")) {
            vec![sym("simd-slot"), nth(1, loc)]
        } else {
            loc
        }
    } else {
        loc
    }
}

/// Maps `(dst-vid . src-vid)` edge-copy pairs into allocated physical locations with SIMD slot tagging.
pub fn xa_air_ra_map_ec_pairs(pairs: Val, loc_map: Val, vrep_m: Val, acc: Val) -> Val {
    if pairs.is_none() {
        reverse(acc)
    } else {
        let p = head(pairs);
        let dvid = head(p);
        let svid = tail(p);
        let dloc = loc_map.get(dvid);
        let sloc = loc_map.get(svid);
        if ((!dloc.is_none()) && (!sloc.is_none())) {
            xa_air_ra_map_ec_pairs(tail(pairs), loc_map, vrep_m, cons(
                cons(xa_air_ra_parcopy_tag_loc(dvid, dloc, vrep_m), xa_air_ra_parcopy_tag_loc(svid, sloc, vrep_m)),
                acc
            ))
        } else {
            xa_air_ra_map_ec_pairs(tail(pairs), loc_map, vrep_m, acc)
        }
    }
}

/// Resolves every outgoing SSA edge-copy list of one block into sequentialized move lists.
pub fn xa_air_ra_resolve_blk_ecs(ecs: Val, bid: Val, loc_map: Val, vrep_m: Val, tmp_reg: Val, acc: Val) -> Val {
    if ecs.is_none() {
        acc
    } else {
        let e = head(ecs);
        let sbid = nth(0, e);
        let loc_pairs = xa_air_ra_map_ec_pairs(nth(1, e), loc_map, vrep_m, None);
        let movs = xa_air_ra_resolve_parcopy(loc_pairs, tmp_reg);
        xa_air_ra_resolve_blk_ecs(tail(ecs), bid, loc_map, vrep_m, tmp_reg, cons(vec![bid, sbid, movs], acc))
    }
}

/// Resolves all CFG edge-copies across the function in RPO order using the target's reserved temp register.
pub fn xa_air_ra_resolve_all_parcopies(ord: Val, blks: Val, loc_map: Val, vrep_m: Val, tmp_reg: Val, acc: Val) -> Val {
    if ord.is_none() {
        reverse(acc)
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let acc1 = xa_air_ra_resolve_blk_ecs(blk[6], bid, loc_map, vrep_m, tmp_reg, acc);
        xa_air_ra_resolve_all_parcopies(tail(ord), blks, loc_map, vrep_m, tmp_reg, acc1)
    }
}

/// Shifts every `gc-slot` index in `loc-map` up by `k` to make room for saved-root GC slots.
pub fn xa_air_ra_offset_gc_loc_only(vregs: Val, i: Val, n: Val, k: Val, loc_map: Val) -> Val {
    if (i >= n) {
        loc_map
    } else {
        let vid = (al_vec_ref(vregs, i))[0];
        let loc = loc_map.get(vid);
        if al_truthy(xa_air_ra_gc_slot_p(loc)) {
            xa_air_ra_offset_gc_loc_only(vregs, al_wrap((i + 1)), n, k, map_put(loc_map, vid, vec![sym("gc-slot"), al_wrap((k + nth(1, loc)))]))
        } else {
            xa_air_ra_offset_gc_loc_only(vregs, al_wrap((i + 1)), n, k, loc_map)
        }
    }
}

/// Builds a sparse vreg-ID map containing only `"simd"` entries for fast edge-copy slot tagging.
pub fn xa_air_ra_build_simd_vrep_map(vregs: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let vr = al_vec_ref(vregs, i);
        let rep = vr[2];
        if (rep == "simd") {
            xa_air_ra_build_simd_vrep_map(vregs, al_wrap((i + 1)), n, map_put(m, vr[0], rep))
        } else {
            xa_air_ra_build_simd_vrep_map(vregs, al_wrap((i + 1)), n, m)
        }
    }
}

/// Returns true if any block in `ord` carries parallel edge copies requiring resolution.
pub fn xa_air_ra_has_any_ecs_p(ord: Val, blks: Val) -> Val {
    if ord.is_none() {
        None
    } else if (!((al_vec_ref(blks, head(ord)))[6]).is_none()) {
        true
    } else {
        xa_air_ra_has_any_ecs_p(tail(ord), blks)
    }
}

/// Indexes each vreg ID to its normalized rep string for SIMD slot tagging during edge-copy resolution.
pub fn xa_air_ra_build_vrep_map(vregs: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let vr = al_vec_ref(vregs, i);
        xa_air_ra_build_vrep_map(vregs, al_wrap((i + 1)), n, map_put(m, vr[0], vr[2]))
    }
}

/// Cold-safepoint positions strictly inside the linear span (s, e), for span-only (fast allocator) intervals.
pub fn xa_air_ra_span_csps_loop(v: Val, k: Val, e: Val, acc: Val) -> Val {
    if ((k >= v.len()) || (al_vec_ref(v, k) >= e)) {
        reverse(acc)
    } else {
        xa_air_ra_span_csps_loop(v, al_wrap((k + 1)), e, cons(al_vec_ref(v, k), acc))
    }
}

/// Cold-safepoint positions an interval with only a linear span (s, e) may be live across.
pub fn xa_air_ra_span_csps(csp_v: Val, s: Val, e: Val) -> Val {
    if (s < 0) {
        None
    } else {
        xa_air_ra_span_csps_loop(csp_v, xa_air_ra_vec_first_gt(csp_v, s, 0, csp_v.len()), e, None)
    }
}

/// Adds save entry `ent` under every cold-safepoint position of `ps` (`csp-m`: the cold-safepoint position set, or nil
/// when every position of `ps` is known to be one).
pub fn xa_air_ra_save_add(ps: Val, csp_m: Val, ent: Val, m: Val) -> Val {
    if ps.is_none() {
        m
    } else if (csp_m.is_none() || csp_m.contains_key(head(ps))) {
        xa_air_ra_save_add(tail(ps), csp_m, ent, map_put(m, head(ps), cons(ent, m.get(head(ps)))))
    } else {
        xa_air_ra_save_add(tail(ps), csp_m, ent, m)
    }
}

/// Groups the intervals held in caller-saved registers (scratch or FP class) by the cold-safepoint positions they are
/// live across (hole-aware crossed positions, else the linear span, kept only inside a live range so a register shared
/// through lifetime holes is saved for the one vreg it holds there): `pos -> ((vid loc rk) ...)`. Span and compact
/// (`csp`) records draw their positions from `csp-v` itself; only an explicit crossed-position list needs the position
/// set `csp-m` of `csps`, built on first use (nil until then).
pub fn xa_air_ra_save_group(ivs: Val, csps: Val, csp_m: Val, csp_v: Val, loc_map: Val, target: Val, m: Val) -> Val {
    if ivs.is_none() {
        m
    } else {
        let iv = head(ivs);
        let xp0 = xa_air_ra_iv_xp(iv);
        let xp = (if al_eq(xp0, sym("crossed")) { None } else { xp0 });
        let vid = iv[0];
        let loc = (if xp.is_none() { None } else { loc_map.get(vid) });
        if (stringp(loc) &&
            (al_truthy(xa_air_ra_tgt_is_scratch_p(target, loc)) ||
                al_truthy(xa_air_ra_tgt_is_fp_p(target, loc)))) {
            let list_p = ((!(al_eq(xp, sym("span")))) && (!(al_eq(xp, sym("csp")))));
            let cm = if (al_truthy(list_p) && csp_m.is_none()) {
                xa_air_ra_wl_set_loop(csps, HashMap::new())
            } else {
                csp_m
            };
            xa_air_ra_save_group(tail(ivs), csps, cm, csp_v, loc_map, target, xa_air_ra_save_add(xa_air_ra_ranges_keep_across((if al_eq(xp, sym("span")) { xa_air_ra_span_csps(csp_v, iv[2], iv[3]) } else { (if al_eq(xp, sym("csp")) { xa_air_ra_xq_csps(xa_air_ra_iv_ranges(iv), csp_v, None) } else { xp }) }), xa_air_ra_iv_ranges(iv), None), (if al_truthy(list_p) { cm } else { None }), vec![vid, loc, xa_air_ra_rep_kind(iv[1])], m))
        } else {
            xa_air_ra_save_group(tail(ivs), csps, csp_m, csp_v, loc_map, target, m)
        }
    }
}

/// The positions of ascending `ps` lying strictly inside some range of `rs`, in order.
pub fn xa_air_ra_ranges_keep_across(ps: Val, rs: Val, acc: Val) -> Val {
    if (ps.is_none() || rs.is_none()) {
        reverse(acc)
    } else if (tail(head(rs)) <= head(ps)) {
        xa_air_ra_ranges_keep_across(ps, tail(rs), acc)
    } else if (head(head(rs)) >= head(ps)) {
        xa_air_ra_ranges_keep_across(tail(ps), rs, acc)
    } else {
        xa_air_ra_ranges_keep_across(tail(ps), rs, cons(head(ps), acc))
    }
}

/// Assigns one position's save slots: `val` entries take GC save slots gc-base.., other scalars raw save slots
/// raw-base..; returns `(pairs kv kr)` with pairs `((loc save-loc rk) ...)`. A SIMD entry fails closed (SIMD values
/// never stay in registers across a cold safepoint).
pub fn xa_air_ra_save_assign(ents: Val, gc_base: Val, raw_base: Val, kv: Val, kr: Val, acc: Val) -> Val {
    if ents.is_none() {
        vec![reverse(acc), kv, kr]
    } else {
        let ent = head(ents);
        let loc = nth(1, ent);
        let rk = nth(2, ent);
        if al_eq(rk, sym("val")) {
            xa_air_ra_save_assign(tail(ents), gc_base, raw_base, al_wrap((kv + 1)), kr, cons(vec![loc, vec![sym("gc-slot"), al_wrap((gc_base + kv))], rk], acc))
        } else if al_eq(rk, sym("simd")) {
            panic!("{}", concat("air-ra: SIMD register live across a cold safepoint: ", loc));
        } else {
            xa_air_ra_save_assign(tail(ents), gc_base, raw_base, kv, al_wrap((kr + 1)), cons(vec![loc, vec![sym("raw-slot"), al_wrap((raw_base + kr))], rk], acc))
        }
    }
}

/// Builds the save plan over ascending cold-safepoint positions: `(plan k-gc k-raw)` with plan
/// `((pos (loc save-loc rk) ...) ...)` and the save slot counts (maximum over positions; slots are shared).
pub fn xa_air_ra_save_plan_loop(poss: Val, grp: Val, gc_base: Val, raw_base: Val, kg: Val, kr: Val, acc: Val) -> Val {
    if poss.is_none() {
        vec![reverse(acc), kg, kr]
    } else {
        let ents = grp.get(head(poss));
        if ents.is_none() {
            xa_air_ra_save_plan_loop(tail(poss), grp, gc_base, raw_base, kg, kr, acc)
        } else {
            let r = xa_air_ra_save_assign(reverse(ents), gc_base, raw_base, 0, 0, None);
            xa_air_ra_save_plan_loop(tail(poss), grp, gc_base, raw_base, xa_air_ra_max2(kg, nth(1, r)), xa_air_ra_max2(kr, nth(2, r)), cons(cons(head(poss), nth(0, r)), acc))
        }
    }
}

/// Save plan of a finished allocation (`(plan k-gc k-raw)`, all empty without cold safepoints); `gc-base` is the
/// first free final GC slot index (after saved roots and GC spill slots), `raw-base` the first free raw slot.
pub fn xa_air_ra_build_save_plan(csps: Val, ivs: Val, loc_map: Val, target: Val, gc_base: Val, raw_base: Val) -> Val {
    if csps.is_none() {
        vec![None, 0, 0]
    } else {
        let grp = xa_air_ra_save_group(ivs, csps, None, xa_air_list_to_vec(csps), loc_map, target, HashMap::new());
        if (grp.len() == 0) {
            vec![None, 0, 0]
        } else {
            xa_air_ra_save_plan_loop(csps, grp, gc_base, raw_base, 0, 0, None)
        }
    }
}

/// Callee-saved registers of `regs` (canonical order kept) set in the linear scan's used-register mask.
pub fn xa_air_ra_filter_mask_used(regs: Val, idx_m: Val, mask: Val, acc: Val) -> Val {
    if regs.is_none() {
        reverse(acc)
    } else {
        let i = idx_m.get(head(regs));
        xa_air_ra_filter_mask_used(tail(regs), idx_m, mask, if ((!i.is_none()) && (!((mask & al_wrap((1 << (i & 63)))) == 0))) {
            cons(head(regs), acc)
        } else {
            acc
        })
    }
}

/// Computes final GC/raw frame layout, shifts GC slots past saved roots, lowers constraints, and builds scrub/parcopy plans.
pub fn xa_air_ra_finalize_frame_and_res_opts(mode: Val, mfn: Val, target: Val, order: Val, ivinfo: Val, ivs: Val, loc_map: Val, gc_next: Val, raw_next: Val, raw_sizes: Val, skip_parcopy_p: Val, need_moves_p: Val) -> Val {
    xa_air_ra_finalize_frame_and_res_used(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p, need_moves_p, None)
}

/// xa-air-ra-finalize-frame-and-res-opts with the linear scan's used-register mask `used-mask` (nil: derive the used
/// registers from `loc-map`).
pub fn xa_air_ra_finalize_frame_and_res_used(mode: Val, mfn: Val, target: Val, order: Val, ivinfo: Val, ivs: Val, loc_map: Val, gc_next: Val, raw_next: Val, raw_sizes: Val, skip_parcopy_p: Val, need_moves_p: Val, used_mask: Val) -> Val {
    xa_air_ra_finalize_frame_and_res_live(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p, need_moves_p, used_mask, None)
}

/// Frame finalizer with optional `live-in` table for exact post-`h.arena.exit` scrubbing in catch-bearing blocks.
pub fn xa_air_ra_finalize_frame_and_res_live(mode: Val, mfn: Val, target: Val, order: Val, ivinfo: Val, ivs: Val, loc_map: Val, gc_next: Val, raw_next: Val, raw_sizes: Val, skip_parcopy_p: Val, need_moves_p: Val, used_mask: Val, live_in: Val) -> Val {
    let vregs = mfn[2];
    let nv = vregs.len();
    let blks = mfn[3];
    let has_catch = (!mfn[5].is_none());
    let has_sp = if (!mfn[4].is_none()) {
        true
    } else {
        if (!xa_air_ra_ivinfo_safepoints(ivinfo).is_none()) {
            true
        } else {
            if (!xa_air_ra_ivinfo_csps(ivinfo).is_none()) {
                true
            } else {
                (if al_truthy(has_catch) { has_catch } else { (gc_next > 0) })
            }
        }
    };
    let used_m = if (al_truthy(has_catch) || numberp(used_mask)) {
        None
    } else {
        xa_air_ra_collect_used_regs_map(vregs, 0, nv, loc_map, HashMap::new())
    };
    let idx_m = xa_air_ra_tgt_reg_idx_map(target);
    let saved_root_names = (if al_truthy(has_catch) { xa_air_ra_tgt_root(target) } else { (if numberp(used_mask) { xa_air_ra_filter_mask_used(xa_air_ra_tgt_root(target), idx_m, used_mask, None) } else { xa_air_ra_filter_ordered_used(xa_air_ra_tgt_root(target), used_m, None) }) });
    let saved_rawsave = (if al_truthy(has_catch) { xa_air_ra_tgt_rawsave(target) } else { (if numberp(used_mask) { xa_air_ra_filter_mask_used(xa_air_ra_tgt_rawsave(target), idx_m, used_mask, None) } else { xa_air_ra_filter_ordered_used(xa_air_ra_tgt_rawsave(target), used_m, None) }) });
    let saved_fpsave = (if al_truthy(has_catch) { xa_air_ra_tgt_fpsave(target) } else { (if numberp(used_mask) { xa_air_ra_filter_mask_used(xa_air_ra_tgt_fpsave(target), idx_m, used_mask, None) } else { xa_air_ra_filter_ordered_used(xa_air_ra_tgt_fpsave(target), used_m, None) }) });
    let k_roots = xa_list_len(saved_root_names);
    let counted_p = (!has_sp.is_none());
    let k_shift = (if al_truthy(counted_p) { k_roots } else { 0 });
    let splan = xa_air_ra_build_save_plan(xa_air_ra_ivinfo_csps(ivinfo), ivs, loc_map, target, al_wrap((k_shift + gc_next)), raw_next);
    let _splan_ok = if ((!al_truthy(counted_p)) && (nth(1, splan) > 0)) {
        panic!("{}", "air-ra: cold-safepoint GC save slots need a counted frame")
    } else {
        None
    };
    let gc_next_s = al_wrap((gc_next + nth(1, splan)));
    let raw_next_s = al_wrap((raw_next + nth(2, splan)));
    let loc_pair = if al_truthy(need_moves_p) {
        xa_air_ra_offset_gc_loc_map(vregs, 0, nv, k_shift, loc_map, HashMap::new(), None)
    } else {
        cons(
            if ((k_shift > 0) && (gc_next > 0)) {
                xa_air_ra_offset_gc_loc_only(vregs, 0, nv, k_shift, loc_map)
            } else {
                loc_map
            },
            None
        )
    };
    let final_loc_map = head(loc_pair);
    let final_loc_vec = tail(loc_pair);
    let align = xa_air_ra_tgt_stack_align(target);
    let n_gc_raw = (if al_truthy(counted_p) { al_wrap((k_roots + gc_next_s)) } else { 0 });
    let n_gc_slots = if (al_truthy(counted_p) && (align == 16) && (al_mod(al_wrap((1 + n_gc_raw)), 2) == 1)) {
        al_wrap((n_gc_raw + 1))
    } else {
        n_gc_raw
    };
    let saved_roots = if al_truthy(counted_p) {
        xa_air_ra_mk_saved_root_slots(saved_root_names, 0, None)
    } else {
        saved_root_names
    };
    let rlay = xa_air_ra_raw_layout_stats(0, raw_next_s, raw_sizes, 0, 0);
    let n16 = head(rlay);
    let n8 = tail(rlay);
    let eff_align = (if (n16 > 0) { xa_air_ra_max2(16, align) } else { align });
    let spill_raw_bytes = al_wrap((al_wrap((16 * n16)) + al_wrap((8 * n8))));
    let save_raw_bytes = al_wrap((8 * al_wrap(((if al_truthy(counted_p) { 0 } else { k_roots }) + al_wrap((xa_list_len(saved_rawsave) + xa_list_len(saved_fpsave)))))));
    let raw_bytes = xa_air_ra_align_up(al_wrap((spill_raw_bytes + save_raw_bytes)), eff_align);
    let hdr_gc_bytes = (if al_truthy(counted_p) { al_wrap((8 * al_wrap((1 + n_gc_slots)))) } else { 0 });
    let total_frame_bytes = xa_air_ra_align_up(al_wrap((hdr_gc_bytes + raw_bytes)), eff_align);
    let flag_ranges = xa_air_ra_ivinfo_flag_ranges(ivinfo);
    let blk_spans = xa_air_ra_ivinfo_blk_spans(ivinfo);
    let moves = if al_truthy(need_moves_p) {
        xa_air_ra_lower_constraints_blks(blks, order, blk_spans, final_loc_map, flag_ranges, None)
    } else {
        None
    };
    let ae_list = xa_air_ra_ivinfo_arena_exits(ivinfo);
    let scrub_plan = (if ae_list.is_none() { None } else { (if al_eq(mode, sym("fast")) { {
        let cstk_in = if al_truthy(xa_air_ra_ae_any_abn_p(ae_list, blks, order, blk_spans)) {
            nth(3, xa_air_ra_arena_cfg_probe(blks))
        } else {
            HashMap::new()
        };
        xa_air_ra_build_scrub_plan_fast_cs(ae_list, blks, order, blk_spans, ivs, final_loc_map, target, cstk_in, 0, al_wrap((4096 + al_wrap((64 * xa_air_ra_ae_count_insts(blks, 0, blks.len(), 0))))), None)
    } } else { (if ((!live_in.is_none()) && al_truthy(xa_air_ra_ae_any_abn_p(ae_list, blks, order, blk_spans))) { xa_air_ra_build_scrub_plan_abn(ae_list, blks, order, blk_spans, ivs, final_loc_map, target, live_in, nth(3, xa_air_ra_arena_cfg_probe(blks)), xa_air_ra_build_vrep_map(vregs, 0, nv, HashMap::new()), None) } else { xa_air_ra_build_scrub_plan(ae_list, ivs, final_loc_map, target, None) }) }) });
    let parcopies = if (al_truthy(skip_parcopy_p) || (!(al_truthy(xa_air_ra_has_any_ecs_p(order, blks))))) {
        None
    } else {
        {
            let resv = xa_air_ra_tgt_reserved(target);
            let tmp_reg = (if resv.is_none() { "r11" } else { head(resv) });
            let vrep_m = xa_air_ra_build_simd_vrep_map(vregs, 0, nv, HashMap::new());
            xa_air_ra_resolve_all_parcopies(order, blks, final_loc_map, vrep_m, tmp_reg, None)
        }
    };
    vec![
        sym("ra-result"),
        mode,
        xa_air_ra_tgt_name(target),
        final_loc_map,
        final_loc_vec,
        counted_p,
        n_gc_slots,
        saved_roots,
        saved_rawsave,
        saved_fpsave,
        raw_bytes,
        total_frame_bytes,
        scrub_plan,
        parcopies,
        moves,
        order,
        ivinfo,
        nth(0, splan)
    ]
}

/// Finalizes frame layout and RA result with optional parcopy skipping while always building move lists.
pub fn xa_air_ra_finalize_frame_and_res_opt(mode: Val, mfn: Val, target: Val, order: Val, ivinfo: Val, ivs: Val, loc_map: Val, gc_next: Val, raw_next: Val, raw_sizes: Val, skip_parcopy_p: Val) -> Val {
    xa_air_ra_finalize_frame_and_res_opts(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p, true)
}

/// Standard frame-finalization entry point with full edge-copy resolution enabled.
pub fn xa_air_ra_finalize_frame_and_res(mode: Val, mfn: Val, target: Val, order: Val, ivinfo: Val, ivs: Val, loc_map: Val, gc_next: Val, raw_next: Val, raw_sizes: Val) -> Val {
    xa_air_ra_finalize_frame_and_res_opts(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, None, true)
}

/// Accumulates 16-byte-aligned stack offsets for constant-sized `l.alloca` instructions in one AIR block.
pub fn xa_air_ra_scan_allocas_insts(insts: Val, i: Val, n: Val, tot: Val, offs_m: Val) -> Val {
    if (i >= n) {
        cons(tot, offs_m)
    } else {
        let inst = xa_air_v_inst_at(insts, i);
        let opstr = xa_air_inst_op(inst).to_string();
        if (opstr == "l.alloca") {
            let dsts = xa_air_inst_dsts(inst);
            let args = xa_air_inst_args(inst);
            let d0 = (if pairp(dsts) { xa_air_v_dst_name(head(dsts)) } else { None });
            let a0 = (if pairp(args) { head(args) } else { None });
            let sz = if ((!a0.is_none()) && al_eq(xa_air_v_op_tag(a0), sym("imm-i"))) {
                xa_air_v_op_arg1(a0)
            } else {
                0
            };
            let asz = (if (sz > 0) { xa_air_ra_align_up(sz, 16) } else { 0 });
            if ((!d0.is_none()) && (asz > 0)) {
                xa_air_ra_scan_allocas_insts(insts, al_wrap((i + 1)), n, al_wrap((tot + asz)), map_put(offs_m, d0, tot))
            } else {
                xa_air_ra_scan_allocas_insts(insts, al_wrap((i + 1)), n, tot, offs_m)
            }
        } else {
            xa_air_ra_scan_allocas_insts(insts, al_wrap((i + 1)), n, tot, offs_m)
        }
    }
}

/// Scans all AIR blocks to compute total static `l.alloca` bytes and per-destination stack offsets.
pub fn xa_air_ra_scan_allocas_blks(blocks: Val, b: Val, nb: Val, tot: Val, offs_m: Val) -> Val {
    if (b >= nb) {
        cons(tot, offs_m)
    } else {
        let blk = xa_air_v_blk_at(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let res = xa_air_ra_scan_allocas_insts(insts, 0, xa_air_v_ninsts(insts), tot, offs_m);
        xa_air_ra_scan_allocas_blks(blocks, al_wrap((b + 1)), nb, head(res), tail(res))
    }
}

/// Entry point computing `(total-bytes . dst-offset-map)` for fixed-size `l.alloca` buffers in an AIR function.
pub fn xa_air_ra_scan_allocas(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    xa_air_ra_scan_allocas_blks(blocks, 0, xa_air_v_nblks(blocks), 0, HashMap::new())
}

/// Detects trivial single-block functions (no edges, edge copies, or catch) that can bypass RPO and liveness.
pub fn xa_air_ra_single_blk_p(mfn: Val) -> Val {
    let blks = mfn[3];
    if (!(blks.len() == 1)) {
        None
    } else {
        let blk0 = blks[0];
        (blk0[5].is_none() && (blk0[6].is_none() && (mfn[5].is_none() && (!al_truthy(blk0[7])))))
    }
}

/// Returns true if a call has any overflow/unfixed use operand requiring backend staging slots.
pub fn xa_air_ra_uses_has_unfixed_p(uses: Val) -> Val {
    if uses.is_none() {
        None
    } else {
        let con = head(uses)[2];
        if (pairp(con) && al_eq(head(con), sym("fixed"))) {
            xa_air_ra_uses_has_unfixed_p(tail(uses))
        } else {
            true
        }
    }
}

/// Checks whether any instruction in a block may need backend staging slots (which prevents unlocking root regs for raw ints).
pub fn xa_air_ra_insts_may_stage_p(minsts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let mi = al_vec_ref(minsts, i);
        let op = mi[0];
        let fl = mi[4];
        if ((op == "tailcall.clo") ||
            ((op == "tailcall.rt") &&
                ((!((fl & 1) == 0)) || al_truthy(xa_air_ra_uses_has_unfixed_p(mi[1])))) ||
            ((op == "trap") && (!((fl & 1) == 0))) ||
            (op == "call.clo") ||
            ((op == "call.rt") && al_truthy(xa_air_ra_uses_has_unfixed_p(mi[1]))) ||
            (op == "h.mv.call") ||
            (op == "h.arena.exit") ||
            (op == "h.clo.new") ||
            (op == "l.alloc") ||
            (op == "l.alloc.fill")) {
            true
        } else {
            xa_air_ra_insts_may_stage_p(minsts, al_wrap((i + 1)), n)
        }
    }
}

/// Scans all MIR blocks to detect whether any instruction requires backend argument/call staging.
pub fn xa_air_ra_blks_may_stage_p(blks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let minsts = (al_vec_ref(blks, i))[4];
        if al_truthy(xa_air_ra_insts_may_stage_p(minsts, 0, minsts.len())) {
            true
        } else {
            xa_air_ra_blks_may_stage_p(blks, al_wrap((i + 1)), n)
        }
    }
}

/// Returns true if the MIR function contains ops that may stage through root-reserved areas.
pub fn xa_air_ra_mfn_may_stage_p(mfn: Val) -> Val {
    let blks = mfn[3];
    xa_air_ra_blks_may_stage_p(blks, 0, blks.len())
}

/// True when no vreg used by minsts[i..n) is live into the block (each use reads a value defined earlier in it).
pub fn xa_air_ra_minsts_no_live_in_p(minsts: Val, i: Val, n: Val, defs: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let mi = al_vec_ref(minsts, i);
        if al_truthy(xa_air_ra_opnds_defined_p(mi[1], defs)) {
            xa_air_ra_minsts_no_live_in_p(minsts, al_wrap((i + 1)), n, xa_air_ra_opnds_add_defs(mi[2], defs))
        } else {
            None
        }
    }
}

/// True when every operand's vreg is in the `defs` set.
pub fn xa_air_ra_opnds_defined_p(opnds: Val, defs: Val) -> Val {
    if opnds.is_none() {
        true
    } else if defs.contains_key(head(opnds)[1]) {
        xa_air_ra_opnds_defined_p(tail(opnds), defs)
    } else {
        None
    }
}

/// Adds every operand's vreg to the `defs` set.
pub fn xa_air_ra_opnds_add_defs(opnds: Val, defs: Val) -> Val {
    if opnds.is_none() {
        defs
    } else {
        xa_air_ra_opnds_add_defs(tail(opnds), map_put(defs, head(opnds)[1], true))
    }
}

/// A non-entry, non-handler cold block with no successors, parameters or live-in vregs (an error exit such as a
/// never-returning runtime call then `ret nil`, or a bare `trap`): moving it to the end lengthens no live interval.
pub fn xa_air_ra_sinkable_exit_p(blk: Val, bid: Val, cold_v: Val) -> Val {
    if (!(bid == 0)) {
        if blk[5].is_none() {
            if blk[3].is_none() {
                if (!al_truthy(blk[7])) {
                    if al_truthy(al_vec_ref(cold_v, bid)) {
                        {
                            let minsts = blk[4];
                            xa_air_ra_minsts_no_live_in_p(minsts, 0, minsts.len(), HashMap::new())
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Stable partition of a block order into the kept blocks followed by the sinkable exit blocks.
pub fn xa_air_ra_sink_exits_loop(ord: Val, blks: Val, cold_v: Val, keep: Val, sink: Val) -> Val {
    if ord.is_none() {
        if sink.is_none() {
            reverse(keep)
        } else {
            xa_append_fast(reverse(keep), reverse(sink))
        }
    } else {
        let bid = head(ord);
        if al_truthy(xa_air_ra_sinkable_exit_p(al_vec_ref(blks, bid), bid, cold_v)) {
            xa_air_ra_sink_exits_loop(tail(ord), blks, cold_v, keep, cons(bid, sink))
        } else {
            xa_air_ra_sink_exits_loop(tail(ord), blks, cold_v, cons(bid, keep), sink)
        }
    }
}

/// RA/emission block order: reverse postorder with use-free cold exits last (their calls leave hot intervals) and cold
/// traps reading live values right after their only predecessor (e.g. a failed parameter guard ends its live range).
pub fn xa_air_ra_lin_order(mfn: Val) -> Val {
    let blks = mfn[3];
    let cold_v = xa_air_ra_rpo_cold_vec_loop(blks, 0, blks.len(), None);
    let ord0 = xa_air_ra_sink_exits_loop(xa_air_ra_rpo_order_cv(mfn, cold_v), blks, cold_v, None, None);
    let cands = xa_air_ra_trap_cands(ord0, blks, cold_v, None);
    if cands.is_none() {
        ord0
    } else {
        let nb = blks.len();
        let want = xa_air_ra_liv_wl_init(cands, nb);
        let preds = xa_air_ra_unique_preds_loop(blks, 0, nb, want, HashMap::new());
        let e0 = xa_air_ra_bset_new(nb);
        let hm = xa_air_ra_trap_hoist_map(ord0, blks, want, preds, cold_v, e0, e0, HashMap::new(), 0);
        if (hm[0] == 0) {
            ord0
        } else {
            xa_air_ra_hoist_traps_loop(ord0, hm[1], hm[2], hm[3], None)
        }
    }
}

/// Maps each block id of the block set `want` (xa-air-ra-bset-new) to its only predecessor, or -1 when it has several
/// (from every block's successor list).
pub fn xa_air_ra_unique_preds_loop(blks: Val, i: Val, n: Val, want: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_air_ra_unique_preds_loop(blks, al_wrap((i + 1)), n, want, xa_air_ra_unique_preds_succs((al_vec_ref(blks, i))[5], i, n, want, m))
    }
}

/// Records predecessor `p` for each successor in `succs` that is a block id below `n` in the block set `want` (a second
/// distinct predecessor turns the entry into -1).
pub fn xa_air_ra_unique_preds_succs(succs: Val, p: Val, n: Val, want: Val, m: Val) -> Val {
    if succs.is_none() {
        m
    } else {
        let s = head(succs);
        if (!((s >= 0) && (s < n) && al_truthy(xa_air_ra_bset_has(want, s)))) {
            xa_air_ra_unique_preds_succs(tail(succs), p, n, want, m)
        } else {
            let cur = m.get(s);
            xa_air_ra_unique_preds_succs(tail(succs), p, n, want, (if cur.is_none() { map_put(m, s, p) } else { (if (cur == p) { m } else { map_put(m, s, -1) }) }))
        }
    }
}

/// The blocks of `ord` passing the predecessor-independent tests of xa-air-ra-hoistable-trap-p (cold `trap` exits
/// without successors, parameters or handler role), consed onto `acc`.
pub fn xa_air_ra_trap_cands(ord: Val, blks: Val, cold_v: Val, acc: Val) -> Val {
    if ord.is_none() {
        acc
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let minsts = blk[4];
        let nm = minsts.len();
        xa_air_ra_trap_cands(tail(ord), blks, cold_v, if ((!(bid == 0)) &&
                (nm > 0) &&
                al_truthy(al_vec_ref(cold_v, bid)) &&
                blk[5].is_none() &&
                blk[3].is_none() &&
                (!al_truthy(blk[7])) &&
                ((al_vec_ref(minsts, al_wrap((nm - 1))))[0] == "trap")) {
            cons(bid, acc)
        } else {
            acc
        })
    }
}

/// A cold `trap` exit reading live-in values, with one predecessor, no successors, parameters or handler role, and
/// no call/safepoint/arena/catch op (flags 243): moving it after its predecessor makes no interval cross a call.
pub fn xa_air_ra_hoistable_trap_p(blk: Val, bid: Val, preds: Val, cold_v: Val) -> Val {
    let minsts = blk[4];
    let nm = minsts.len();
    let tm = (if (nm > 0) { al_vec_ref(minsts, al_wrap((nm - 1))) } else { None });
    let p = preds.get(bid);
    if (!(bid == 0)) {
        if (!tm.is_none()) {
            if (tm[0] == "trap") {
                if blk[5].is_none() {
                    if blk[3].is_none() {
                        if (!al_truthy(blk[7])) {
                            if al_truthy(al_vec_ref(cold_v, bid)) {
                                (
                                    numberp(p) &&
                                    (
                                        (p >= 0) &&
                                        (
                                            (!(al_truthy(xa_air_ra_minsts_flag_p(minsts, 0, nm, 243)))) &&
                                            (!(al_truthy(xa_air_ra_minsts_no_live_in_p(minsts, 0, nm, HashMap::new()))))
                                        )
                                    )
                                )
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// True when some MIR instruction in minsts[i..n) has a bit of `mask` set in its flags.
pub fn xa_air_ra_minsts_flag_p(minsts: Val, i: Val, n: Val, mask: Val) -> Val {
    if (i >= n) {
        None
    } else if (!(((al_vec_ref(minsts, i))[4] & mask) == 0)) {
        true
    } else {
        xa_air_ra_minsts_flag_p(minsts, al_wrap((i + 1)), n, mask)
    }
}

/// Hoisted trap blocks of `ord` as `(vec k hs ps pm)`: their count `k`, their block set `hs`, the block set `ps` of the
/// predecessors to place traps right after and, per such predecessor, the traps (`pm`); only the candidate blocks of the
/// block set `want` (xa-air-ra-trap-cands) can pass xa-air-ra-hoistable-trap-p.
pub fn xa_air_ra_trap_hoist_map(ord: Val, blks: Val, want: Val, preds: Val, cold_v: Val, hs: Val, ps: Val, pm: Val, k: Val) -> Val {
    if ord.is_none() {
        vec![k, hs, ps, pm]
    } else {
        let bid = head(ord);
        if (al_truthy(xa_air_ra_bset_has(want, bid)) &&
            al_truthy(xa_air_ra_hoistable_trap_p(al_vec_ref(blks, bid), bid, preds, cold_v))) {
            let p = preds.get(bid);
            xa_air_ra_trap_hoist_map(tail(ord), blks, want, preds, cold_v, xa_air_ra_bset_add(hs, bid), (if al_truthy(xa_air_ra_bset_has(ps, p)) { ps } else { xa_air_ra_bset_add(ps, p) }), map_put(pm, p, cons(bid, pm.get(p))), al_wrap((k + 1)))
        } else {
            xa_air_ra_trap_hoist_map(tail(ord), blks, want, preds, cold_v, hs, ps, pm, k)
        }
    }
}

/// Rebuilds the block order without the hoisted traps (block set `hs`), placing each predecessor's traps (`pm`, keyed
/// by the block set `ps`) right after it.
pub fn xa_air_ra_hoist_traps_loop(ord: Val, hs: Val, ps: Val, pm: Val, acc: Val) -> Val {
    if ord.is_none() {
        reverse(acc)
    } else {
        let bid = head(ord);
        if al_truthy(xa_air_ra_bset_has(hs, bid)) {
            xa_air_ra_hoist_traps_loop(tail(ord), hs, ps, pm, acc)
        } else {
            let hl = (if al_truthy(xa_air_ra_bset_has(ps, bid)) { pm.get(bid) } else { None });
            xa_air_ra_hoist_traps_loop(tail(ord), hs, ps, pm, (if hl.is_none() { cons(bid, acc) } else { xa_append_fast(hl, cons(bid, acc)) }))
        }
    }
}

/// Main full linear-scan register allocator: runs RPO, liveness (with fast-mode DoS fallback), intervals, allocation, and frame finalization.
pub fn xa_air_ra_allocate_opts(mfn: Val, target: Val, need_moves_p: Val) -> Val {
    if al_truthy(xa_air_ra_single_blk_p(mfn)) {
        let order = vec![0];
        let empty_v = xa_air_list_to_vec(vec![None]);
        let ivinfo = xa_air_ra_build_intervals_tgt(mfn, order, empty_v, empty_v, true, target);
        let ivs = xa_air_ra_prefer_entry_params(xa_air_ra_ivinfo_ivs(ivinfo), mfn, target);
        let sorted_ivs = xa_air_ra_sort(ivs, sym("iv-start"));
        let clob_map = xa_air_ra_clob_map_with_soft(xa_air_ra_ivinfo_clob_map(ivinfo), xa_air_ra_ivinfo_soft(ivinfo));
        let allow_gc_p = (
            (!mfn[4].is_none()) ||
            ((!xa_air_ra_ivinfo_safepoints(ivinfo).is_none()) || (!xa_air_ra_ivinfo_csps(ivinfo).is_none()))
        );
        let allow_raw_root_p = ((!al_truthy(allow_gc_p)) && (!al_truthy(xa_air_ra_mfn_may_stage_p(mfn))));
        let st = xa_air_ra_ls_loop(sorted_ivs, xa_air_ra_lx_context(target, clob_map, allow_gc_p, allow_raw_root_p, true), xa_air_ra_lx_init_st(target, None));
        let homes = xa_air_ra_lx_spill_homes(st, allow_gc_p);
        xa_air_ra_finalize_frame_and_res_used(sym("full"), mfn, target, order, ivinfo, ivs, homes[0], homes[1], homes[2], homes[3], true, need_moves_p, st[4])
    } else {
        let order = xa_air_ra_lin_order(mfn);
        let liv = xa_air_ra_liveness(mfn, order, 0);
        if (!(nth(3, liv)).is_none()) {
            xa_air_ra_allocate_fast_opts(mfn, target, need_moves_p)
        } else {
            let live_in = nth(0, liv);
            let live_out = nth(1, liv);
            let has_arena_p = (if (xa_list_len(liv) > 4) { nth(4, liv) } else { true });
            let ivinfo = xa_air_ra_build_intervals_tgt_opt(mfn, order, live_in, live_out, None, target, has_arena_p);
            let ivs = xa_air_ra_prefer_entry_params(xa_air_ra_ivinfo_ivs(ivinfo), mfn, target);
            let sorted_ivs = xa_air_ra_sort(ivs, sym("iv-start"));
            let clob_map = xa_air_ra_clob_map_with_soft(xa_air_ra_ivinfo_clob_map(ivinfo), xa_air_ra_ivinfo_soft(ivinfo));
            let allow_gc_p = (
                (!mfn[4].is_none()) ||
                (
                    (!mfn[5].is_none()) ||
                    ((!xa_air_ra_ivinfo_safepoints(ivinfo).is_none()) || (!xa_air_ra_ivinfo_csps(ivinfo).is_none()))
                )
            );
            let allow_raw_root_p = ((!al_truthy(allow_gc_p)) && (!al_truthy(xa_air_ra_mfn_may_stage_p(mfn))));
            let st = xa_air_ra_ls_loop(sorted_ivs, xa_air_ra_lx_context(target, clob_map, allow_gc_p, allow_raw_root_p, true), xa_air_ra_lx_init_st(target, vec![sym("lazy"), order, mfn[3], mfn[2]]));
            let homes = xa_air_ra_lx_spill_homes(st, allow_gc_p);
            xa_air_ra_finalize_frame_and_res_live(sym("full"), mfn, target, order, ivinfo, ivs, homes[0], homes[1], homes[2], homes[3], None, need_moves_p, st[4], live_in)
        }
    }
}

/// Full linear-scan register allocator entry point with move-list generation enabled.
pub fn xa_air_ra_allocate(mfn: Val, target: Val) -> Val {
    xa_air_ra_allocate_opts(mfn, target, true)
}

/// Marks all vregs participating in a block's edge copies as cross-block so the fast allocator assigns them slots.
pub fn xa_air_ra_fast_mark_ecs(ecs: Val, cross_m: Val) -> Val {
    if ecs.is_none() {
        cross_m
    } else {
        let pairs = nth(1, head(ecs));
        xa_air_ra_fast_mark_ecs(tail(ecs), xa_air_ra_fast_mark_ec_pairs(pairs, cross_m))
    }
}

/// Adds both destination and source vregs of edge-copy pairs into the cross-block spill map.
pub fn xa_air_ra_fast_mark_ec_pairs(pairs: Val, cross_m: Val) -> Val {
    if pairs.is_none() {
        cross_m
    } else {
        let p = head(pairs);
        let cm1 = map_put(map_put(cross_m, tail(p), true), head(p), true);
        xa_air_ra_fast_mark_ec_pairs(tail(pairs), cm1)
    }
}

/// Single-pass O(N) use scanner detecting cross-block, safepoint-crossing, and call-crossing vregs without liveness fixpoint.
pub fn xa_air_ra_fast_scan_uses(uses: Val, ipos: Val, bid: Val, sp_cnt: Val, call_cnt: Val, def_blk: Val, cross_m: Val, sp_cross_m: Val, call_cross_m: Val, def_sp_m: Val, def_call_m: Val, fixed_m: Val, spans: Val) -> Val {
    if uses.is_none() {
        vec![cross_m, sp_cross_m, call_cross_m, fixed_m, spans]
    } else {
        let u = head(uses);
        let vid = u[1];
        let con = u[2];
        let db = def_blk.get(vid);
        let cross_p = (db.is_none() || (!(db == bid)));
        let cm1 = (if al_truthy(cross_p) { map_put(cross_m, vid, true) } else { cross_m });
        let dsp = def_sp_m.get(vid);
        let dc = def_call_m.get(vid);
        let spm1 = (if ((!dsp.is_none()) && (sp_cnt > dsp)) { map_put(sp_cross_m, vid, true) } else { sp_cross_m });
        let clm1 = if ((!dc.is_none()) && (call_cnt > dc)) {
            map_put(call_cross_m, vid, true)
        } else {
            call_cross_m
        };
        let fm1 = if (pairp(con) && al_eq(head(con), sym("fixed")) && (!fixed_m.contains_key(vid))) {
            map_put(fixed_m, vid, nth(1, con))
        } else {
            fixed_m
        };
        let sp1 = xa_air_ra_iv_extend_span(vid, ipos, spans);
        xa_air_ra_fast_scan_uses(tail(uses), ipos, bid, sp_cnt, call_cnt, def_blk, cm1, spm1, clm1, def_sp_m, def_call_m, fm1, sp1)
    }
}

/// Single-pass O(N) def scanner recording defining block, safepoint/call counters, arena region, and non-SSA redefinitions.
pub fn xa_air_ra_fast_scan_defs(defs: Val, ipos: Val, bid: Val, sp_cnt: Val, call_cnt: Val, cur_rid: Val, def_blk: Val, cross_m: Val, def_sp_m: Val, def_call_m: Val, arena_m: Val, fixed_m: Val, spans: Val) -> Val {
    if defs.is_none() {
        vec![def_blk, cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans]
    } else {
        let d = head(defs);
        let vid = d[1];
        let con = d[2];
        let dpos = (if al_eq(con, sym("early")) { ipos } else { al_wrap((ipos + 1)) });
        let cm1 = (if def_blk.contains_key(vid) { map_put(cross_m, vid, true) } else { cross_m });
        let db1 = map_put(def_blk, vid, bid);
        let dsp1 = map_put(def_sp_m, vid, sp_cnt);
        let dc1 = map_put(def_call_m, vid, call_cnt);
        let am1 = (if (!cur_rid.is_none()) { map_put(arena_m, vid, cur_rid) } else { arena_m });
        let fm1 = if (pairp(con) && al_eq(head(con), sym("fixed")) && (!fixed_m.contains_key(vid))) {
            map_put(fixed_m, vid, nth(1, con))
        } else {
            fixed_m
        };
        let sp1 = xa_air_ra_iv_extend_span(vid, dpos, spans);
        xa_air_ra_fast_scan_defs(tail(defs), ipos, bid, sp_cnt, call_cnt, cur_rid, db1, cm1, dsp1, dc1, am1, fm1, sp1)
    }
}

/// Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits.
pub fn xa_air_ra_fast_scan_insts(minsts: Val, i: Val, n: Val, blk_start: Val, bid: Val, id_map: Val, sp_cnt: Val, call_cnt: Val, astk: Val, flag_open: Val, def_blk: Val, cross_m: Val, sp_cross_m: Val, call_cross_m: Val, def_sp_m: Val, def_call_m: Val, arena_m: Val, fixed_m: Val, spans: Val, fr_acc: Val, sp_acc: Val, call_acc: Val, clob_acc: Val, ae_acc: Val, fclob_acc: Val) -> Val {
    if (i >= n) {
        let blk_end = al_wrap((blk_start + al_wrap((2 * al_wrap((n + 1))))));
        let fr_acc1 = (if flag_open.is_none() { fr_acc } else { cons(cons(flag_open, blk_end), fr_acc) });
        vec![
            blk_end,
            def_blk,
            cross_m,
            sp_cross_m,
            call_cross_m,
            def_sp_m,
            def_call_m,
            arena_m,
            fixed_m,
            spans,
            fr_acc1,
            sp_acc,
            call_acc,
            clob_acc,
            ae_acc,
            fclob_acc
        ]
    } else {
        let ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))));
        let mi = al_vec_ref(minsts, i);
        let uses = mi[1];
        let defs = mi[2];
        let clobs = mi[3];
        let fl = mi[4];
        let tcall_p = (if ((fl & 3) == 0) { None } else { xa_air_v_tailcall_op_p(mi[0]) });
        let sp_p = ((!al_truthy(tcall_p)) && (!((fl & 1) == 0)));
        let call_p = ((!al_truthy(tcall_p)) && (!((fl & 2) == 0)));
        let fdef_p = (!((fl & 4) == 0));
        let fuse_p = (!((fl & 8) == 0));
        let aenter_p = (!((fl & 16) == 0));
        let aexit_p = (!((fl & 32) == 0));
        let fclob_acc1 = if ((!flag_open.is_none()) &&
                (!al_truthy(fuse_p)) &&
                (al_truthy(fdef_p) || al_truthy(call_p) || al_truthy(xa_air_ra_in_list_p("flags", clobs)))) {
            cons(ipos, fclob_acc)
        } else {
            fclob_acc
        };
        let fr_acc1 = if (al_truthy(fuse_p) && (!flag_open.is_none())) {
            cons(cons(flag_open, ipos), fr_acc)
        } else {
            fr_acc
        };
        let flag_open1 = (if al_truthy(fdef_p) { ipos } else { (if al_truthy(fuse_p) { None } else { flag_open }) });
        let ur = xa_air_ra_fast_scan_uses(uses, ipos, bid, sp_cnt, call_cnt, def_blk, cross_m, sp_cross_m, call_cross_m, def_sp_m, def_call_m, fixed_m, spans);
        let cross1 = nth(0, ur);
        let sp_cross1 = nth(1, ur);
        let call_cross1 = nth(2, ur);
        let fixed1 = nth(3, ur);
        let spans1 = nth(4, ur);
        let sp_cnt1 = (if al_truthy(sp_p) { al_wrap((sp_cnt + 1)) } else { sp_cnt });
        let call_cnt1 = (if al_truthy(call_p) { al_wrap((call_cnt + 1)) } else { call_cnt });
        let closing_rid = (if (al_truthy(aexit_p) && pairp(astk)) { head(astk) } else { None });
        let astk_after_exit = (if (al_truthy(aexit_p) && pairp(astk)) { tail(astk) } else { astk });
        let def_rid = (if pairp(astk_after_exit) { head(astk_after_exit) } else { None });
        let dr = xa_air_ra_fast_scan_defs(defs, ipos, bid, sp_cnt1, call_cnt1, def_rid, def_blk, cross1, def_sp_m, def_call_m, arena_m, fixed1, spans1);
        let def_blk1 = nth(0, dr);
        let cross2 = nth(1, dr);
        let def_sp1 = nth(2, dr);
        let def_call1 = nth(3, dr);
        let arena1 = nth(4, dr);
        let fixed2 = nth(5, dr);
        let spans2 = nth(6, dr);
        let astk_next = if al_truthy(aenter_p) {
            {
                let rid0 = id_map.get(xa_air_ra_arena_id_key(bid, i));
                let rid = (if rid0.is_none() { 1 } else { rid0 });
                cons(rid, astk_after_exit)
            }
        } else {
            astk_after_exit
        };
        let sp_acc1 = (if al_truthy(sp_p) { cons(ipos, sp_acc) } else { sp_acc });
        let call_acc1 = (if al_truthy(call_p) { cons(ipos, call_acc) } else { call_acc });
        let clob_acc1 = (if clobs.is_none() { clob_acc } else { cons(cons(ipos, clobs), clob_acc) });
        let ae_acc1 = if al_truthy(aexit_p) {
            cons(vec![ipos, xa_air_ra_liv_opnds_vids(defs, None), closing_rid], ae_acc)
        } else {
            ae_acc
        };
        xa_air_ra_fast_scan_insts(minsts, al_wrap((i + 1)), n, blk_start, bid, id_map, sp_cnt1, call_cnt1, astk_next, flag_open1, def_blk1, cross2, sp_cross1, call_cross1, def_sp1, def_call1, arena1, fixed2, spans2, fr_acc1, sp_acc1, call_acc1, clob_acc1, ae_acc1, fclob_acc1)
    }
}

/// Marks block parameters as cross-block (forcing dedicated slots) and records their entry spans and arena region.
pub fn xa_air_ra_fast_scan_params(params: Val, bid: Val, sp_cnt: Val, call_cnt: Val, blk_start: Val, in_rid: Val, def_blk: Val, cross_m: Val, def_sp_m: Val, def_call_m: Val, arena_m: Val, spans: Val) -> Val {
    if params.is_none() {
        vec![def_blk, cross_m, def_sp_m, def_call_m, arena_m, spans]
    } else {
        let vid = head(params);
        let sp1 = xa_air_ra_iv_extend_span(vid, blk_start, xa_air_ra_iv_extend_span(vid, al_wrap((blk_start + 1)), spans));
        xa_air_ra_fast_scan_params(tail(params), bid, sp_cnt, call_cnt, blk_start, in_rid, map_put(def_blk, vid, bid), map_put(cross_m, vid, true), map_put(def_sp_m, vid, sp_cnt), map_put(def_call_m, vid, call_cnt), (if (!in_rid.is_none()) { map_put(arena_m, vid, in_rid) } else { arena_m }), sp1)
    }
}

/// Walks blocks in RPO order to collect all single-pass metadata needed by the O(N) fast allocator.
pub fn xa_air_ra_fast_scan_blks(blks: Val, ord: Val, id_map: Val, arena_in: Val, cur_pos: Val, def_blk: Val, cross_m: Val, sp_cross_m: Val, call_cross_m: Val, def_sp_m: Val, def_call_m: Val, arena_m: Val, fixed_m: Val, spans: Val, fr_acc: Val, sp_acc: Val, call_acc: Val, clob_acc: Val, ae_acc: Val, fclob_acc: Val, blk_spans: Val) -> Val {
    if ord.is_none() {
        vec![
            def_blk,
            cross_m,
            sp_cross_m,
            call_cross_m,
            arena_m,
            fixed_m,
            spans,
            reverse(fr_acc),
            reverse(sp_acc),
            reverse(call_acc),
            reverse(clob_acc),
            reverse(ae_acc),
            reverse(fclob_acc),
            blk_spans
        ]
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let blk_start = cur_pos;
        let astk = arena_in.get(bid);
        let in_rid = (if pairp(astk) { head(astk) } else { None });
        let pr = xa_air_ra_fast_scan_params(blk[3], bid, 0, 0, blk_start, in_rid, def_blk, cross_m, def_sp_m, def_call_m, arena_m, spans);
        let cm1 = xa_air_ra_fast_mark_ecs(blk[6], nth(1, pr));
        let minsts = blk[4];
        let ir = xa_air_ra_fast_scan_insts(minsts, 0, minsts.len(), blk_start, bid, id_map, 0, 0, astk, None, nth(0, pr), cm1, sp_cross_m, call_cross_m, nth(2, pr), nth(3, pr), nth(4, pr), fixed_m, nth(5, pr), fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc);
        let blk_end = nth(0, ir);
        let bs1 = map_put(blk_spans, bid, cons(blk_start, blk_end));
        xa_air_ra_fast_scan_blks(blks, tail(ord), id_map, arena_in, blk_end, nth(1, ir), nth(2, ir), nth(3, ir), nth(4, ir), nth(5, ir), nth(6, ir), nth(7, ir), nth(8, ir), nth(9, ir), nth(10, ir), nth(11, ir), nth(12, ir), nth(13, ir), nth(14, ir), nth(15, ir), bs1)
    }
}

/// Pops the next unclobbered local scratch/FP register from a block's per-block register pool.
pub fn xa_air_ra_fast_pick_local(pool: Val, s: Val, e: Val, clob_map: Val) -> Val {
    if pool.is_none() {
        None
    } else {
        let r = head(pool);
        if al_truthy(xa_air_ra_reg_clobbered_p(r, s, e, clob_map)) {
            xa_air_ra_fast_pick_local(tail(pool), s, e, clob_map)
        } else {
            cons(r, tail(pool))
        }
    }
}

/// Assigns dedicated spill slots to cross-block/safepoint/call vregs and unique per-block scratch/FP regs to block-local vregs.
pub fn xa_air_ra_fast_assign_safe(vregs: Val, i: Val, n: Val, target: Val, cross_m: Val, sp_cross_m: Val, call_cross_m: Val, arena_m: Val, fixed_m: Val, spans: Val, def_blk: Val, clob_map: Val, allow_gc_p: Val, loc_map: Val, gc_next: Val, raw_next: Val, raw_sizes: Val, iv_acc: Val, blk_pools: Val) -> Val {
    if (i >= n) {
        vec![loc_map, gc_next, raw_next, raw_sizes, reverse(iv_acc)]
    } else {
        let vr = al_vec_ref(vregs, i);
        let vid = vr[0];
        let rep = vr[2];
        let rk = xa_air_ra_rep_kind(rep);
        let sph = spans.get(vid);
        let s = (if sph.is_none() { -1 } else { head(sph) });
        let e = (if sph.is_none() { -1 } else { tail(sph) });
        let cross_blk_p = cross_m.contains_key(vid);
        let cross_sp_p = (if al_truthy(cross_blk_p) { cross_blk_p } else { sp_cross_m.contains_key(vid) });
        let cross_call_p = (if al_truthy(cross_blk_p) { cross_blk_p } else { call_cross_m.contains_key(vid) });
        let ab_rid = arena_m.get(vid);
        let fixed = fixed_m.get(vid);
        let iv = vec![vid, rep, s, e, cross_sp_p, cross_call_p, fixed, None, ab_rid, cross_blk_p, None, sym("span")];
        let my_blk0 = def_blk.get(vid);
        let my_blk = (if my_blk0.is_none() { -1 } else { my_blk0 });
        let ph = blk_pools.get(my_blk);
        let lscr = (if ph.is_none() { xa_air_ra_tgt_scratch(target) } else { head(ph) });
        let lfp = (if ph.is_none() { xa_air_ra_tgt_fp(target) } else { tail(ph) });
        if (al_truthy(cross_blk_p) || al_truthy(cross_sp_p) || al_truthy(cross_call_p) || (s < 0)) {
            if (al_truthy(allow_gc_p) && al_eq(rk, sym("val"))) {
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, vec![sym("gc-slot"), gc_next]), al_wrap((gc_next + 1)), raw_next, raw_sizes, cons(iv, iv_acc), blk_pools)
            } else {
                let sz = (if al_eq(rk, sym("simd")) { 16 } else { 8 });
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, vec![sym("raw-slot"), raw_next]), gc_next, al_wrap((raw_next + 1)), map_put(raw_sizes, raw_next, sz), cons(iv, iv_acc), blk_pools)
            }
        } else if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            let pick = xa_air_ra_fast_pick_local(lfp, s, e, clob_map);
            if (!pick.is_none()) {
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, head(pick)), gc_next, raw_next, raw_sizes, cons(iv, iv_acc), map_put(blk_pools, my_blk, cons(lscr, tail(pick))))
            } else {
                let sz = (if al_eq(rk, sym("simd")) { 16 } else { 8 });
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, vec![sym("raw-slot"), raw_next]), gc_next, al_wrap((raw_next + 1)), map_put(raw_sizes, raw_next, sz), cons(iv, iv_acc), blk_pools)
            }
        } else {
            let pick = xa_air_ra_fast_pick_local(lscr, s, e, clob_map);
            if (!pick.is_none()) {
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, head(pick)), gc_next, raw_next, raw_sizes, cons(iv, iv_acc), map_put(blk_pools, my_blk, cons(tail(pick), lfp)))
            } else if (al_truthy(allow_gc_p) && al_eq(rk, sym("val"))) {
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, vec![sym("gc-slot"), gc_next]), al_wrap((gc_next + 1)), raw_next, raw_sizes, cons(iv, iv_acc), blk_pools)
            } else {
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, vec![sym("raw-slot"), raw_next]), gc_next, al_wrap((raw_next + 1)), map_put(raw_sizes, raw_next, 8), cons(iv, iv_acc), blk_pools)
            }
        }
    }
}

/// Strict O(N) fallback/sandbox register allocator requiring no backward liveness iteration while preserving all GC/ABI invariants.
pub fn xa_air_ra_allocate_fast_opts(mfn: Val, target: Val, need_moves_p: Val) -> Val {
    let blks = mfn[3];
    let vregs = mfn[2];
    let order = xa_air_ra_lin_order(mfn);
    let acfg = xa_air_ra_compute_arena_cfg(blks, order);
    let id_map = head(acfg);
    let arena_in = tail(acfg);
    let scan = xa_air_ra_fast_scan_blks(blks, order, id_map, arena_in, 0, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None, None, None, None, None, None, HashMap::new());
    let def_blk = nth(0, scan);
    let cross_m = nth(1, scan);
    let sp_cross_m = nth(2, scan);
    let call_cross_m = nth(3, scan);
    let arena_m = nth(4, scan);
    let fixed_m = nth(5, scan);
    let spans = nth(6, scan);
    let fr_list = nth(7, scan);
    let sp_list = nth(8, scan);
    let call_list = nth(9, scan);
    let clob_list = nth(10, scan);
    let ae_list = nth(11, scan);
    let fclob_list = nth(12, scan);
    let blk_spans = nth(13, scan);
    let clob_map = xa_air_ra_build_clob_map(target, sp_list, call_list, clob_list);
    let csps = xa_air_ra_csp_positions(order, blks, blk_spans, None);
    let allow_gc_p = ((!mfn[4].is_none()) || ((!mfn[5].is_none()) || ((!sp_list.is_none()) || (!csps.is_none()))));
    let ares = xa_air_ra_fast_assign_safe(vregs, 0, vregs.len(), target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, HashMap::new(), 0, 0, HashMap::new(), None, HashMap::new());
    let ivs = nth(4, ares);
    let ivinfo = vec![
        sym("ra-ivinfo"),
        ivs,
        fr_list,
        sp_list,
        call_list,
        clob_list,
        ae_list,
        blk_spans,
        HashMap::new(),
        fclob_list,
        csps
    ];
    xa_air_ra_finalize_frame_and_res_opts(sym("fast"), mfn, target, order, ivinfo, ivs, nth(0, ares), nth(1, ares), nth(2, ares), nth(3, ares), None, need_moves_p)
}

/// Fast O(N) sandbox register allocator entry point with move-list generation enabled.
pub fn xa_air_ra_allocate_fast(mfn: Val, target: Val) -> Val {
    xa_air_ra_allocate_fast_opts(mfn, target, true)
}

/// Note: val in raw-slot is ONLY permitted when (not counted-p) (leaf/noalloc with zero safepoints & zero catch)
/// Raw values (raw-int/fp/simd) crossing EITHER safepoint OR call may NEVER use scratch or fp!
pub fn xa_air_ra_chk_loc_allowed_p(rk: Val, cross_sp: Val, cross_call: Val, counted_p: Val, loc: Val, target: Val) -> Val {
    if al_eq(rk, sym("val")) {
        if al_truthy(xa_air_ra_gc_slot_p(loc)) {
            counted_p
        } else if al_truthy(xa_air_ra_raw_slot_p(loc)) {
            (!al_truthy(counted_p))
        } else if stringp(loc) {
            let cls = xa_air_ra_tgt_reg_class(target, loc);
            if al_eq(cls, sym("root")) {
                true
            } else if al_eq(cls, sym("scratch")) {
                ((!al_truthy(cross_sp)) && (!al_truthy(cross_call)))
            } else {
                None
            }
        } else {
            None
        }
    } else if al_eq(rk, sym("raw-int")) {
        if al_truthy(xa_air_ra_raw_slot_p(loc)) {
            true
        } else if al_truthy(xa_air_ra_gc_slot_p(loc)) {
            None
        } else if stringp(loc) {
            let cls = xa_air_ra_tgt_reg_class(target, loc);
            if al_eq(cls, sym("rawsave")) {
                true
            } else if al_eq(cls, sym("root")) {
                (!al_truthy(counted_p))
            } else if al_eq(cls, sym("scratch")) {
                ((!al_truthy(cross_sp)) && (!al_truthy(cross_call)))
            } else {
                None
            }
        } else {
            None
        }
    } else if al_eq(rk, sym("fp")) {
        if al_truthy(xa_air_ra_raw_slot_p(loc)) {
            true
        } else if al_truthy(xa_air_ra_gc_slot_p(loc)) {
            None
        } else if stringp(loc) {
            let cls = xa_air_ra_tgt_reg_class(target, loc);
            if al_eq(cls, sym("fpsave")) {
                true
            } else if al_eq(cls, sym("fp")) {
                ((!al_truthy(cross_sp)) && (!al_truthy(cross_call)))
            } else {
                None
            }
        } else {
            None
        }
    } else if al_eq(rk, sym("simd")) {
        if al_truthy(xa_air_ra_raw_slot_p(loc)) {
            true
        } else if al_truthy(xa_air_ra_gc_slot_p(loc)) {
            None
        } else if stringp(loc) {
            let cls = xa_air_ra_tgt_reg_class(target, loc);
            (al_eq(cls, sym("fp")) && ((!al_truthy(cross_sp)) && (!al_truthy(cross_call))))
        } else {
            None
        }
    } else {
        None
    }
}

/// Builds a set map of physical register names listed in `saved-roots` (unwrapping `(slot . reg)` pairs when counted).
pub fn xa_air_ra_chk_saved_roots_set(saved_roots: Val, counted_p: Val, m: Val) -> Val {
    if saved_roots.is_none() {
        m
    } else {
        let it = head(saved_roots);
        let r = (if (al_truthy(counted_p) && pairp(it)) { tail(it) } else { it });
        xa_air_ra_chk_saved_roots_set(tail(saved_roots), counted_p, map_put(m, r, true))
    }
}

/// Verifies that every required callee-saved register (e.g. under `has-catch`) is present in the result's saved set.
pub fn xa_air_ra_chk_all_present(regs: Val, saved_m: Val, label: Val, errs: Val) -> Val {
    if regs.is_none() {
        errs
    } else {
        let r = head(regs);
        if (!saved_m.contains_key(r)) {
            xa_air_ra_chk_all_present(tail(regs), saved_m, label, cons(concat(label, concat(": missing saved reg ", r)), errs))
        } else {
            xa_air_ra_chk_all_present(tail(regs), saved_m, label, errs)
        }
    }
}

/// Verifies exact element-by-element agreement between the result's `loc-vec` and `loc-map`.
pub fn xa_air_ra_chk_loc_vec(vregs: Val, i: Val, n: Val, loc_vec: Val, loc_map: Val, errs: Val) -> Val {
    if (i >= n) {
        errs
    } else {
        let vid = (al_vec_ref(vregs, i))[0];
        let mloc = loc_map.get(vid);
        let vloc = al_vec_ref(loc_vec, i);
        if (mloc == vloc) {
            xa_air_ra_chk_loc_vec(vregs, al_wrap((i + 1)), n, loc_vec, loc_map, errs)
        } else {
            xa_air_ra_chk_loc_vec(vregs, al_wrap((i + 1)), n, loc_vec, loc_map, cons(concat("loc-vec mismatch at index ", i.to_string()), errs))
        }
    }
}

/// Audits every interval for completeness, R1/R2 legality, must-spill, R4 callee-save/GC-slot bounds, clobbers, and overlap buckets.
pub fn xa_air_ra_chk_ivs_loop(ivs: Val, loc_map: Val, target: Val, counted_p: Val, k_roots: Val, n_gc_slots: Val, saved_root_m: Val, saved_raw_m: Val, saved_fp_m: Val, clob_map: Val, buckets: Val, raw_sizes: Val, errs: Val) -> Val {
    if ivs.is_none() {
        vec![buckets, raw_sizes, errs]
    } else {
        let iv = head(ivs);
        let vid = iv[0];
        let rk = xa_air_ra_rep_kind(iv[1]);
        let s = iv[2];
        let e = iv[3];
        let cross_sp = iv[4];
        let cross_call = iv[5];
        let must_spill = iv[9];
        let loc = loc_map.get(vid);
        if loc.is_none() {
            xa_air_ra_chk_ivs_loop(tail(ivs), loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, buckets, raw_sizes, cons(concat("missing allocation for vreg ", vid.to_string()), errs))
        } else {
            let errs1 = if (stringp(loc) &&
                    (al_truthy(xa_air_ra_tgt_is_pinned_p(target, loc)) ||
                        al_truthy(xa_air_ra_tgt_is_reserved_p(target, loc)))) {
                cons(
                    concat("pinned/reserved reg assigned to vreg ", concat(vid.to_string(), concat(": ", loc))),
                    errs
                )
            } else {
                errs
            };
            let errs2 = if (!(al_truthy(xa_air_ra_chk_loc_allowed_p(rk, cross_sp, cross_call, counted_p, loc, target)))) {
                cons(
                    concat("R1/R2 violation on vreg ", concat(vid.to_string(), concat(" loc=", format_sexp(loc)))),
                    errs1
                )
            } else {
                errs1
            };
            let errs3 = if (al_truthy(must_spill) && (!al_truthy(xa_air_ra_any_slot_p(loc)))) {
                cons(concat("catch handler live-in not spilled for vreg ", vid.to_string()), errs2)
            } else {
                errs2
            };
            let errs4 = if stringp(loc) {
                (if (al_truthy(xa_air_ra_tgt_is_root_p(target, loc)) && (!saved_root_m.contains_key(loc))) { cons(concat("R4 violation: used root reg not in saved-roots: ", loc), errs3) } else { (if (al_truthy(xa_air_ra_tgt_is_rawsave_p(target, loc)) && (!saved_raw_m.contains_key(loc))) { cons(concat("used rawsave reg not in saved-rawsave: ", loc), errs3) } else { (if (al_truthy(xa_air_ra_tgt_is_fpsave_p(target, loc)) && (!saved_fp_m.contains_key(loc))) { cons(concat("used fpsave reg not in saved-fpsave: ", loc), errs3) } else { errs3 }) }) })
            } else {
                errs3
            };
            let errs5 = if (al_truthy(xa_air_ra_gc_slot_p(loc)) &&
                    ((!al_truthy(counted_p)) || (nth(1, loc) < k_roots) || (nth(1, loc) >= n_gc_slots))) {
                cons(
                    concat("R4 violation: gc-slot out of range or collides with saved-roots: ", format_sexp(loc)),
                    errs4
                )
            } else {
                errs4
            };
            let errs6 = if (stringp(loc) && (s >= 0) && al_truthy(xa_air_ra_iv_clobbered_p(loc, iv, clob_map))) {
                cons(concat("clobber violation on vreg ", concat(vid.to_string(), concat(" reg=", loc))), errs5)
            } else {
                errs5
            };
            let raw_sizes1 = if al_truthy(xa_air_ra_raw_slot_p(loc)) {
                {
                    let slot = nth(1, loc);
                    let sz = (if al_eq(rk, sym("simd")) { 16 } else { 8 });
                    let prev_sz0 = raw_sizes.get(slot);
                    let prev_sz = (if prev_sz0.is_none() { 0 } else { prev_sz0 });
                    if (sz > prev_sz) {
                        map_put(raw_sizes, slot, sz)
                    } else {
                        raw_sizes
                    }
                }
            } else {
                raw_sizes
            };
            let buckets1 = if ((s >= 0) && (!stringp(loc))) {
                {
                    let cur = buckets.get(loc);
                    map_put(buckets, loc, cons(iv, cur))
                }
            } else {
                buckets
            };
            xa_air_ra_chk_ivs_loop(tail(ivs), loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, buckets1, raw_sizes1, errs6)
        }
    }
}

/// Checks a location's start-sorted interval list for any overlapping live intervals assigned to the same register or
/// slot. The one tolerated touch: a block parameter starting exactly where an edge-copy source of it ends (`adj-m` holds
/// `(param . source)` pairs), which shares the register by making that edge copy a self-move.
pub fn xa_air_ra_chk_bucket_sorted(sorted_ivs: Val, prev_iv: Val, loc: Val, adj_m: Val, errs: Val) -> Val {
    if sorted_ivs.is_none() {
        errs
    } else {
        let cur = head(sorted_ivs);
        if ((!prev_iv.is_none()) &&
            (cur[2] <= prev_iv[3]) &&
            (!((cur[2] == prev_iv[3]) && adj_m.contains_key(cons(cur[0], prev_iv[0]))))) {
            xa_air_ra_chk_bucket_sorted(tail(sorted_ivs), (if (cur[3] >= prev_iv[3]) { cur } else { prev_iv }), loc, adj_m, cons(
                concat("overlap at loc ", concat(format_sexp(loc), concat(" between vregs ", concat(prev_iv[0].to_string(), concat(" and ", cur[0].to_string()))))),
                errs
            ))
        } else {
            xa_air_ra_chk_bucket_sorted(tail(sorted_ivs), (if (prev_iv.is_none() || (cur[3] >= prev_iv[3])) { cur } else { prev_iv }), loc, adj_m, errs)
        }
    }
}

/// Collects `(param . source)` pairs of every block's edge copies (self-copies skipped).
pub fn xa_air_ra_chk_adj_pairs(pairs: Val, m: Val) -> Val {
    if pairs.is_none() {
        m
    } else if (head(head(pairs)) == tail(head(pairs))) {
        xa_air_ra_chk_adj_pairs(tail(pairs), m)
    } else {
        xa_air_ra_chk_adj_pairs(tail(pairs), map_put(m, cons(head(head(pairs)), tail(head(pairs))), true))
    }
}

/// Builds the `(param . source)` edge-copy pair set over all blocks.
pub fn xa_air_ra_chk_adj_blks(blks: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_air_ra_chk_adj_blks(blks, al_wrap((i + 1)), n, xa_air_ra_chk_adj_ecs((al_vec_ref(blks, i))[6], m))
    }
}

/// Adds one block's edge-copy lists to the pair set.
pub fn xa_air_ra_chk_adj_ecs(ecs: Val, m: Val) -> Val {
    if ecs.is_none() {
        m
    } else {
        xa_air_ra_chk_adj_ecs(tail(ecs), xa_air_ra_chk_adj_pairs(nth(1, head(ecs)), m))
    }
}

/// Runs non-overlap verification across every physical register and stack slot bucket.
pub fn xa_air_ra_chk_all_buckets(keys: Val, buckets: Val, adj_m: Val, errs: Val) -> Val {
    if keys.is_none() {
        errs
    } else {
        let loc = head(keys);
        let ivs = buckets.get(loc);
        let sorted = xa_air_ra_sort(ivs, sym("iv-start"));
        let errs1 = xa_air_ra_chk_bucket_sorted(sorted, None, loc, adj_m, errs);
        xa_air_ra_chk_all_buckets(tail(keys), buckets, adj_m, errs1)
    }
}

/// Verifies that counted-frame `saved-roots` occupy contiguous GC slot indices `0..k-1` in order.
pub fn xa_air_ra_chk_saved_root_slots_order(saved_roots: Val, idx: Val, errs: Val) -> Val {
    if saved_roots.is_none() {
        errs
    } else {
        let it = head(saved_roots);
        if (pairp(it) && (head(it) == idx)) {
            xa_air_ra_chk_saved_root_slots_order(tail(saved_roots), al_wrap((idx + 1)), errs)
        } else {
            xa_air_ra_chk_saved_root_slots_order(tail(saved_roots), al_wrap((idx + 1)), cons(concat("R4 violation: saved-root slot mismatch at index ", idx.to_string()), errs))
        }
    }
}

/// Verifies that every pre/post move emitted inside a live hardware condition-flag range is marked `mov-noflags`.
pub fn xa_air_ra_chk_moves_flags(moves: Val, flag_ranges: Val, errs: Val) -> Val {
    if moves.is_none() {
        errs
    } else {
        let mv = head(moves);
        let pos = nth(0, mv);
        let kind = nth(2, mv);
        let in_fl_flag = nth(5, mv);
        let flav = nth(6, mv);
        let is_pre = (al_eq(kind, sym("reload")) || (al_eq(kind, sym("fixup-in")) || al_eq(kind, sym("tied-copy"))));
        let need_noflags = if al_truthy(is_pre) {
            xa_air_ra_in_flag_pre_p(pos, flag_ranges)
        } else {
            xa_air_ra_in_flag_post_p(pos, flag_ranges)
        };
        if (al_truthy(need_noflags) && ((!al_truthy(in_fl_flag)) || (!(al_eq(flav, sym("mov-noflags")))))) {
            xa_air_ra_chk_moves_flags(tail(moves), flag_ranges, cons(concat("flag-liveness violation at pos ", pos.to_string()), errs))
        } else {
            xa_air_ra_chk_moves_flags(tail(moves), flag_ranges, errs)
        }
    }
}

/// Reports any MIR instruction recorded as illegally clobbering hardware flags inside an open flag-live range.
pub fn xa_air_ra_chk_flag_clobs(fclobs: Val, errs: Val) -> Val {
    if fclobs.is_none() {
        errs
    } else {
        xa_air_ra_chk_flag_clobs(tail(fclobs), cons(
            concat("flag-clobbering MIR op inside flag-live range at pos ", head(fclobs).to_string()),
            errs
        ))
    }
}

/// Index moves by (list pos vid kind) for O(1) lookup of fixup-in / fixup-out / tied-copy
pub fn xa_air_ra_chk_index_moves(moves: Val, m: Val) -> Val {
    if moves.is_none() {
        m
    } else {
        let mv = head(moves);
        let k = vec![nth(0, mv), nth(1, mv), nth(2, mv)];
        xa_air_ra_chk_index_moves(tail(moves), map_put(m, k, mv))
    }
}

/// Verifies that every fixed-register use constraint is either directly satisfied or backed by a matching `fixup-in` move.
pub fn xa_air_ra_chk_inst_uses_con(uses: Val, ipos: Val, loc_map: Val, mv_map: Val, errs: Val) -> Val {
    if uses.is_none() {
        errs
    } else {
        let u = head(uses);
        let vid = u[1];
        let con = u[2];
        if (pairp(con) && al_eq(head(con), sym("fixed"))) {
            let preg = nth(1, con);
            let loc = loc_map.get(vid);
            if (loc == preg) {
                xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, errs)
            } else {
                let mv = mv_map.get(vec![ipos, vid, sym("fixup-in")]);
                if ((!mv.is_none()) && (nth(3, mv) == preg) && (nth(4, mv) == loc)) {
                    xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, errs)
                } else {
                    xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, cons(
                        concat("fixed use constraint unlowered for vreg ", concat(vid.to_string(), concat(" at pos ", ipos.to_string()))),
                        errs
                    ))
                }
            }
        } else {
            xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, errs)
        }
    }
}

/// Verifies that every fixed or tied def constraint is either directly satisfied or backed by a matching `fixup-out`/`tied-copy` move.
pub fn xa_air_ra_chk_inst_defs_con(defs: Val, uses: Val, ipos: Val, loc_map: Val, mv_map: Val, errs: Val) -> Val {
    if defs.is_none() {
        errs
    } else {
        let d = head(defs);
        let dvid = d[1];
        let con = d[2];
        let dpos = (if al_eq(con, sym("early")) { ipos } else { al_wrap((ipos + 1)) });
        let dloc = loc_map.get(dvid);
        if (pairp(con) && al_eq(head(con), sym("fixed"))) {
            let preg = nth(1, con);
            if (dloc == preg) {
                xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
            } else {
                let mv = mv_map.get(vec![dpos, dvid, sym("fixup-out")]);
                if ((!mv.is_none()) && (nth(3, mv) == dloc) && (nth(4, mv) == preg)) {
                    xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
                } else {
                    xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, cons(
                        concat("fixed def constraint unlowered for vreg ", concat(dvid.to_string(), concat(" at pos ", dpos.to_string()))),
                        errs
                    ))
                }
            }
        } else if (pairp(con) && al_eq(head(con), sym("tied")) && pairp(tail(con))) {
            let uidx = nth(1, con);
            if (numberp(uidx) && (uidx >= 0) && (uidx < xa_list_len(uses))) {
                let uvid = (nth(uidx, uses))[1];
                let uloc = loc_map.get(uvid);
                if (dloc == uloc) {
                    xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
                } else {
                    let mv = mv_map.get(vec![ipos, dvid, sym("tied-copy")]);
                    if ((!mv.is_none()) && (nth(3, mv) == dloc) && (nth(4, mv) == uloc)) {
                        xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
                    } else {
                        xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, cons(
                            concat("tied def constraint unlowered for vreg ", concat(dvid.to_string(), concat(" at pos ", ipos.to_string()))),
                            errs
                        ))
                    }
                }
            } else {
                xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
            }
        } else {
            xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
        }
    }
}

/// Audits operand constraint satisfaction across every instruction in one basic block.
pub fn xa_air_ra_chk_constraints_insts(minsts: Val, i: Val, n: Val, bstart: Val, loc_map: Val, mv_map: Val, errs: Val) -> Val {
    if (i >= n) {
        errs
    } else {
        let ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))));
        let mi = al_vec_ref(minsts, i);
        let uses = mi[1];
        let defs = mi[2];
        let __th_1 = errs;
        let __th_2 = xa_air_ra_chk_inst_uses_con(uses, ipos, loc_map, mv_map, __th_1);
        let __th_3 = xa_air_ra_chk_inst_defs_con(defs, uses, ipos, loc_map, mv_map, __th_2);
        xa_air_ra_chk_constraints_insts(minsts, al_wrap((i + 1)), n, bstart, loc_map, mv_map, __th_3)
    }
}

/// Audits operand constraint lowering across all blocks in RPO order.
pub fn xa_air_ra_chk_constraints_blks(blks: Val, ord: Val, blk_spans: Val, loc_map: Val, mv_map: Val, errs: Val) -> Val {
    if ord.is_none() {
        errs
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let bh = blk_spans.get(bid);
        let bstart = (if bh.is_none() { 0 } else { head(bh) });
        let minsts = blk[4];
        xa_air_ra_chk_constraints_blks(blks, tail(ord), blk_spans, loc_map, mv_map, xa_air_ra_chk_constraints_insts(minsts, 0, minsts.len(), bstart, loc_map, mv_map, errs))
    }
}

/// Looks up the scrub-plan entry corresponding to an `h.arena.exit` linear position.
pub fn xa_air_ra_chk_ae_find(ae_pos: Val, scrub_plan: Val) -> Val {
    if scrub_plan.is_none() {
        None
    } else if (nth(0, head(scrub_plan)) == ae_pos) {
        head(scrub_plan)
    } else {
        xa_air_ra_chk_ae_find(ae_pos, tail(scrub_plan))
    }
}

/// Reports any dead arena-born root location omitted from an `h.arena.exit` scrub list.
pub fn xa_air_ra_chk_ae_missing(expected: Val, scrub_m: Val, ae_pos: Val, errs: Val) -> Val {
    if expected.is_none() {
        errs
    } else {
        let loc = head(expected);
        if (!scrub_m.contains_key(loc)) {
            xa_air_ra_chk_ae_missing(tail(expected), scrub_m, ae_pos, cons(
                concat("arena-exit scrub missing loc ", concat(format_sexp(loc), concat(" at pos ", ae_pos.to_string()))),
                errs
            ))
        } else {
            xa_air_ra_chk_ae_missing(tail(expected), scrub_m, ae_pos, errs)
        }
    }
}

/// Reports any `h.arena.exit` scrub entry that would erroneously overwrite a value still live across the exit.
pub fn xa_air_ra_chk_ae_live(scrub_locs: Val, live_locs: Val, ae_pos: Val, errs: Val) -> Val {
    if scrub_locs.is_none() {
        errs
    } else {
        let loc = head(scrub_locs);
        if live_locs.contains_key(loc) {
            xa_air_ra_chk_ae_live(tail(scrub_locs), live_locs, ae_pos, cons(
                concat("arena-exit scrub overwrites live loc ", concat(format_sexp(loc), concat(" at pos ", ae_pos.to_string()))),
                errs
            ))
        } else {
            xa_air_ra_chk_ae_live(tail(scrub_locs), live_locs, ae_pos, errs)
        }
    }
}

/// Verifies each `h.catch.enter` handler edge from `bid` agrees with the handler block's entry arena stack.
pub fn xa_air_ra_chk_arena_h_edges(h_edges: Val, bid: Val, nblks: Val, arena_in: Val, errs: Val) -> Val {
    if h_edges.is_none() {
        errs
    } else {
        let he = head(h_edges);
        let hid = nth(0, he);
        let h_stk = nth(1, he);
        if ((hid >= 0) &&
            (hid < nblks) &&
            ((!arena_in.contains_key(hid)) || (!(arena_in.get(hid) == h_stk)))) {
            xa_air_ra_chk_arena_h_edges(tail(h_edges), bid, nblks, arena_in, cons(
                concat("arena-cfg handler stack mismatch from block ", concat(bid.to_string(), concat(" to ", hid.to_string()))),
                errs
            ))
        } else {
            xa_air_ra_chk_arena_h_edges(tail(h_edges), bid, nblks, arena_in, errs)
        }
    }
}

/// Verifies every normal successor edge from `bid` (xa-air-ra-mblk-norm-succs) agrees with `out-stk` on its target's
/// entry arena stack, a jump into a handler included; abnormal catch edges are left to xa-air-ra-chk-arena-h-edges.
pub fn xa_air_ra_chk_arena_succ_edges(succs: Val, bid: Val, out_stk: Val, nblks: Val, arena_in: Val, errs: Val) -> Val {
    if succs.is_none() {
        errs
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < nblks) && ((!arena_in.contains_key(s)) || (!(arena_in.get(s) == out_stk)))) {
            xa_air_ra_chk_arena_succ_edges(tail(succs), bid, out_stk, nblks, arena_in, cons(
                concat("arena-cfg edge stack mismatch from block ", concat(bid.to_string(), concat(" to ", s.to_string()))),
                errs
            ))
        } else {
            xa_air_ra_chk_arena_succ_edges(tail(succs), bid, out_stk, nblks, arena_in, errs)
        }
    }
}

/// Walks reachable blocks in `ord` to confirm every normal and `h.catch.enter` edge agrees on arena-region stacks.
pub fn xa_air_ra_chk_arena_cfg_blks(ord: Val, blks: Val, nblks: Val, id_map: Val, arena_in: Val, cstk_in: Val, errs: Val) -> Val {
    if ord.is_none() {
        errs
    } else {
        let bid = head(ord);
        if (!arena_in.contains_key(bid)) {
            xa_air_ra_chk_arena_cfg_blks(tail(ord), blks, nblks, id_map, arena_in, cstk_in, errs)
        } else {
            let blk = al_vec_ref(blks, bid);
            let minsts = xa_air_ra_mblk_minsts(blk);
            let step = xa_air_ra_arena_blk_step(minsts, 0, minsts.len(), bid, id_map, arena_in.get(bid), cstk_in.get(bid), xa_air_ra_mblk_catch_enters(blk), None);
            let __th_1 = errs;
            let __th_2 = xa_air_ra_chk_arena_h_edges(step[2], bid, nblks, arena_in, __th_1);
            let __th_3 = xa_air_ra_chk_arena_succ_edges(xa_air_ra_mblk_norm_succs(blk), bid, step[0], nblks, arena_in, __th_2);
            xa_air_ra_chk_arena_cfg_blks(tail(ord), blks, nblks, id_map, arena_in, cstk_in, __th_3)
        }
    }
}

/// Independent region-based scrub verification
/// Recomputes expected arena-exit scrub sets from the checker's precise live locations (`ae-m`: ae-pos -> locations of
/// val vregs live across it) and checks every exit for missing scrubs and live-value clobbers.
pub fn xa_air_ra_chk_arena_exits(ae_list: Val, scrub_plan: Val, ivs: Val, loc_map: Val, target: Val, ae_m: Val, errs: Val) -> Val {
    if ae_list.is_none() {
        errs
    } else {
        let ae = head(ae_list);
        let ae_pos = nth(0, ae);
        let res_vids = nth(1, ae);
        let closing_rid = nth(2, ae);
        let lm0 = ae_m.get(ae_pos);
        let live_locs = (if lm0.is_none() { HashMap::new() } else { lm0 });
        let expected = xa_air_ra_scrub_locs_for_ae(ivs, closing_rid, res_vids, live_locs, loc_map, target, HashMap::new(), None);
        let entry = xa_air_ra_chk_ae_find(ae_pos, scrub_plan);
        if entry.is_none() {
            xa_air_ra_chk_arena_exits(tail(ae_list), scrub_plan, ivs, loc_map, target, ae_m, cons(concat("missing scrub-plan entry for arena-exit at pos ", ae_pos.to_string()), errs))
        } else {
            let slocs = nth(1, entry);
            let sm = xa_air_ra_wl_set_loop(slocs, HashMap::new());
            let __th_1 = errs;
            let __th_2 = xa_air_ra_chk_ae_missing(expected, sm, ae_pos, __th_1);
            let __th_3 = xa_air_ra_chk_ae_live(slocs, live_locs, ae_pos, __th_2);
            xa_air_ra_chk_arena_exits(tail(ae_list), scrub_plan, ivs, loc_map, target, ae_m, __th_3)
        }
    }
}

/// Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves.
pub fn xa_air_ra_chk_parcopy_movs(movs: Val, errs: Val) -> Val {
    if movs.is_none() {
        errs
    } else {
        let m = head(movs);
        if (pairp(m) &&
            al_eq(head(m), sym("mov")) &&
            al_truthy(xa_air_ra_parcopy_slot_p(nth(1, m))) &&
            al_truthy(xa_air_ra_parcopy_slot_p(nth(2, m)))) {
            xa_air_ra_chk_parcopy_movs(tail(movs), cons("parcopy emitted illegal mem-to-mem mov", errs))
        } else {
            xa_air_ra_chk_parcopy_movs(tail(movs), errs)
        }
    }
}

/// Audits all resolved edge parallel copies for resolver errors and forbidden memory-to-memory moves.
pub fn xa_air_ra_chk_parcopies(pcs: Val, errs: Val) -> Val {
    if pcs.is_none() {
        errs
    } else {
        let movs = nth(2, head(pcs));
        if (pairp(movs) && al_eq(head(movs), sym("err"))) {
            xa_air_ra_chk_parcopies(tail(pcs), cons(concat("parcopy error: ", nth(1, movs)), errs))
        } else {
            xa_air_ra_chk_parcopies(tail(pcs), xa_air_ra_chk_parcopy_movs(movs, errs))
        }
    }
}

/// Tallies 16-byte SIMD vs 8-byte scalar raw slots observed by the checker to independently validate `raw-bytes`.
pub fn xa_air_ra_chk_sum_raw_sizes(keys: XaAirRaIset, raw_sizes: XaAirRaIntMap, n16: i64, n8: i64) -> XaAirRaIntPair {
    if keys.is_none() {
        cons(n16, n8)
    } else {
        let sz = raw_sizes.get(head(keys));
        if (sz > 8) {
            xa_air_ra_chk_sum_raw_sizes(tail(keys), raw_sizes, al_wrap((n16 + 1)), n8)
        } else {
            xa_air_ra_chk_sum_raw_sizes(tail(keys), raw_sizes, n16, al_wrap((n8 + 1)))
        }
    }
}

/// True when save-plan entries `ents` hold a `(loc save-loc rk)` pair saving register `loc` with kind `rk`.
pub fn xa_air_ra_chk_plan_has_p(ents: Val, loc: Val, rk: Val) -> Val {
    if ents.is_none() {
        None
    } else if ((nth(0, head(ents)) == loc) && al_eq(nth(2, head(ents)), rk)) {
        true
    } else {
        xa_air_ra_chk_plan_has_p(tail(ents), loc, rk)
    }
}

/// Checks the vregs live across one checker-visited instruction (independent of the interval builder): across a call
/// or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a cold safepoint a
/// caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register may hold them.
pub fn xa_air_ra_chk_precise_vids(vids: Val, defs: Val, sp_p: Val, call_p: Val, csp_p: Val, clobs: Val, ents: Val, loc_map: Val, vrep_m: Val, target: Val, counted_p: Val, ipos: Val, errs: Val) -> Val {
    if vids.is_none() {
        errs
    } else {
        let vid = head(vids);
        let loc = loc_map.get(vid);
        let rk = xa_air_ra_rep_kind(vrep_m.get(vid));
        let csave_p = if al_truthy(csp_p) {
            if stringp(loc) {
                al_or(xa_air_ra_tgt_is_scratch_p(target, loc), || xa_air_ra_tgt_is_fp_p(target, loc))
            } else {
                None
            }
        } else {
            None
        };
        let errs1 = (if (loc.is_none() || defs.contains_key(vid)) { errs } else { (if ((al_truthy(sp_p) || al_truthy(call_p) || (al_truthy(csp_p) && (!al_truthy(csave_p)))) &&
            (!(al_truthy(xa_air_ra_chk_loc_allowed_p(rk, (if al_truthy(sp_p) { sp_p } else { csp_p }), call_p, counted_p, loc, target))))) { cons(
            concat("live-across violation on vreg ", concat(vid.to_string(), concat(" loc=", concat(format_sexp(loc), concat(" at pos ", ipos.to_string()))))),
            errs
        ) } else { (if (stringp(loc) && al_truthy(xa_air_ra_in_list_p(loc, clobs))) { cons(
            concat("live-across clobber of vreg ", concat(vid.to_string(), concat(" reg=", concat(loc, concat(" at pos ", ipos.to_string()))))),
            errs
        ) } else { (if (al_truthy(csave_p) &&
            (al_eq(rk, sym("simd")) || (!(al_truthy(xa_air_ra_chk_plan_has_p(ents, loc, rk)))))) { cons(
            concat("cold-safepoint save missing for vreg ", concat(vid.to_string(), concat(" reg=", concat(loc, concat(" at pos ", ipos.to_string()))))),
            errs
        ) } else { errs }) }) }) });
        xa_air_ra_chk_precise_vids(tail(vids), defs, sp_p, call_p, csp_p, clobs, ents, loc_map, vrep_m, target, counted_p, ipos, errs1)
    }
}

/// Removes the vregs of `opnds` from the live set map.
pub fn xa_air_ra_chk_live_kill(opnds: Val, live: Val) -> Val {
    if opnds.is_none() {
        live
    } else {
        xa_air_ra_chk_live_kill(tail(opnds), map_del(live, head(opnds)[1]))
    }
}

/// Adds the vregs of `opnds` to the live set map.
pub fn xa_air_ra_chk_live_gen(opnds: Val, live: Val) -> Val {
    if opnds.is_none() {
        live
    } else {
        xa_air_ra_chk_live_gen(tail(opnds), map_put(live, head(opnds)[1], true))
    }
}

/// Checker definition counts: adds one definition to the count of every operand vreg in `opnds`.
pub fn xa_air_ra_chk_cc_count_opnds(opnds: Val, m: Val) -> Val {
    if opnds.is_none() {
        m
    } else {
        let v = head(opnds)[1];
        let c = m.get(v);
        xa_air_ra_chk_cc_count_opnds(tail(opnds), map_put(m, v, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
    }
}

/// Adds one definition to the count of every vreg in `vids` (block parameters).
pub fn xa_air_ra_chk_cc_count_vids(vids: Val, m: Val) -> Val {
    if vids.is_none() {
        m
    } else {
        let c = m.get(head(vids));
        xa_air_ra_chk_cc_count_vids(tail(vids), map_put(m, head(vids), (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
    }
}

/// Definition counts of minsts[i..n).
pub fn xa_air_ra_chk_cc_count_insts(minsts: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_air_ra_chk_cc_count_insts(minsts, al_wrap((i + 1)), n, xa_air_ra_chk_cc_count_opnds((al_vec_ref(minsts, i))[2], m))
    }
}

/// Checker copy classes, computed independently of the allocator: definition counts over the blocks of the linear
/// order `ord` (the blocks the allocator numbers).
pub fn xa_air_ra_chk_cc_count(ord: Val, blks: Val, m: Val) -> Val {
    if ord.is_none() {
        m
    } else {
        let blk = al_vec_ref(blks, head(ord));
        xa_air_ra_chk_cc_count(tail(ord), blks, xa_air_ra_chk_cc_count_insts(blk[4], 0, blk[4].len(), xa_air_ra_chk_cc_count_vids(blk[3], m)))
    }
}

/// Direct sources `d -> u` of the pure copies (one def, one use, both vregs defined exactly once) in minsts[i..n).
pub fn xa_air_ra_chk_cc_src_insts(minsts: Val, i: Val, n: Val, cnt: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let mi = al_vec_ref(minsts, i);
        let defs = mi[2];
        let uses = mi[1];
        let d = (if (pairp(defs) && tail(defs).is_none()) { head(defs)[1] } else { None });
        let u = (if (pairp(uses) && tail(uses).is_none()) { head(uses)[1] } else { None });
        xa_air_ra_chk_cc_src_insts(minsts, al_wrap((i + 1)), n, cnt, if ((!d.is_none()) &&
                (!u.is_none()) &&
                (!(d == u)) &&
                (cnt.get(d) == 1) &&
                (cnt.get(u) == 1) &&
                al_truthy(xa_air_ra_copy_op_p(mi[0]))) {
            map_put(m, d, u)
        } else {
            m
        })
    }
}

/// Direct copy sources over the blocks of `ord`.
pub fn xa_air_ra_chk_cc_src(ord: Val, blks: Val, cnt: Val, m: Val) -> Val {
    if ord.is_none() {
        m
    } else {
        let minsts = (al_vec_ref(blks, head(ord)))[4];
        xa_air_ra_chk_cc_src(tail(ord), blks, cnt, xa_air_ra_chk_cc_src_insts(minsts, 0, minsts.len(), cnt, m))
    }
}

/// Follows copy sources from `v` to the class root (at most `k` hops; past that the copy `v0` is its own class).
pub fn xa_air_ra_chk_cc_follow(v0: Val, v: Val, src: Val, k: Val) -> Val {
    let u = src.get(v);
    if u.is_none() {
        v
    } else if (k <= 0) {
        v0
    } else {
        xa_air_ra_chk_cc_follow(v0, u, src, al_wrap((k - 1)))
    }
}

/// Root map `vid -> root` for every copy in `ds`.
pub fn xa_air_ra_chk_cc_roots_loop(ds: Val, src: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        xa_air_ra_chk_cc_roots_loop(tail(ds), src, map_put(m, head(ds), xa_air_ra_chk_cc_follow(head(ds), head(ds), src, 64)))
    }
}

/// The checker's copy-class root map of `mfn` over its linear block order `ord`.
pub fn xa_air_ra_chk_cc_roots(mfn: Val, ord: Val) -> Val {
    let blks = mfn[3];
    let src = xa_air_ra_chk_cc_src(ord, blks, xa_air_ra_chk_cc_count(ord, blks, HashMap::new()), HashMap::new());
    xa_air_ra_chk_cc_roots_loop(map_keys(src), src, HashMap::new())
}

/// Copy class of `v` (its root, or itself).
pub fn xa_air_ra_chk_cls(v: Val, ccm: Val) -> Val {
    let r = ccm.get(v);
    if r.is_none() {
        v
    } else {
        r
    }
}

/// A vreg among `ws` other than `v` that is live, not defined by the instruction and of another copy class, or nil.
pub fn xa_air_ra_chk_occ_foe(ws: Val, v: Val, cls: Val, live: Val, dset: Val, ccm: Val) -> Val {
    if ws.is_none() {
        None
    } else if ((!(head(ws) == v)) &&
        live.contains_key(head(ws)) &&
        (!dset.contains_key(head(ws))) &&
        (!(xa_air_ra_chk_cls(head(ws), ccm) == cls))) {
        head(ws)
    } else {
        xa_air_ra_chk_occ_foe(tail(ws), v, cls, live, dset, ccm)
    }
}

/// Number of live vregs among `ws`.
pub fn xa_air_ra_chk_live_count(ws: Val, live: Val, k: Val) -> Val {
    if ws.is_none() {
        k
    } else if live.contains_key(head(ws)) {
        xa_air_ra_chk_live_count(tail(ws), live, al_wrap((k + 1)))
    } else {
        xa_air_ra_chk_live_count(tail(ws), live, k)
    }
}

/// Reports defs whose location holds another vreg (of another copy class) live after the instruction, or another def's
/// location.
pub fn xa_air_ra_chk_def_interf(defs: Val, dset: Val, live: Val, occ: Val, loc_map: Val, ccm: Val, seen: Val, ipos: Val, errs: Val) -> Val {
    if defs.is_none() {
        errs
    } else {
        let d = head(defs)[1];
        let loc = loc_map.get(d);
        let w = if loc.is_none() {
            None
        } else {
            xa_air_ra_chk_occ_foe(occ.get(loc), d, xa_air_ra_chk_cls(d, ccm), live, dset, ccm)
        };
        let errs1 = (if loc.is_none() { errs } else { (if seen.contains_key(loc) { cons(
            concat("interference: two defs share ", concat(format_sexp(loc), concat(" at pos ", ipos.to_string()))),
            errs
        ) } else { (if (!w.is_none()) { cons(
            concat("interference: def of vreg ", concat(d.to_string(), concat(" overwrites live vreg ", concat(w.to_string(), concat(" in ", concat(format_sexp(loc), concat(" at pos ", ipos.to_string()))))))),
            errs
        ) } else { errs }) }) });
        xa_air_ra_chk_def_interf(tail(defs), dset, live, occ, loc_map, ccm, (if loc.is_none() { seen } else { map_put(seen, loc, true) }), ipos, errs1)
    }
}

/// Reports an early-clobber def sharing the location of another vreg the same instruction reads.
pub fn xa_air_ra_chk_early_uses(d: Val, dloc: Val, uses: Val, loc_map: Val, ipos: Val, errs: Val) -> Val {
    if uses.is_none() {
        errs
    } else if ((!(head(uses)[1] == d)) && (loc_map.get(head(uses)[1]) == dloc)) {
        xa_air_ra_chk_early_uses(d, dloc, tail(uses), loc_map, ipos, cons(
            concat("interference: early-clobber def of vreg ", concat(d.to_string(), concat(" shares a use location at pos ", ipos.to_string()))),
            errs
        ))
    } else {
        xa_air_ra_chk_early_uses(d, dloc, tail(uses), loc_map, ipos, errs)
    }
}

/// Applies xa-air-ra-chk-early-uses to every early-clobber def.
pub fn xa_air_ra_chk_early_interf(defs: Val, uses: Val, loc_map: Val, ipos: Val, errs: Val) -> Val {
    if defs.is_none() {
        errs
    } else {
        xa_air_ra_chk_early_interf(tail(defs), uses, loc_map, ipos, if (al_eq(head(defs)[2], sym("early")) && (!loc_map.get(head(defs)[1]).is_none())) {
            xa_air_ra_chk_early_uses(head(defs)[1], loc_map.get(head(defs)[1]), uses, loc_map, ipos, errs)
        } else {
            errs
        })
    }
}

/// List `ws` without `v`.
pub fn xa_air_ra_chk_list_drop(ws: Val, v: Val, acc: Val) -> Val {
    if ws.is_none() {
        acc
    } else if (head(ws) == v) {
        xa_air_ra_chk_list_drop(tail(ws), v, acc)
    } else {
        xa_air_ra_chk_list_drop(tail(ws), v, cons(head(ws), acc))
    }
}

/// Removes defs from the location occupancy map (going backward a def ends its vreg's liveness).
pub fn xa_air_ra_chk_occ_kill(defs: Val, occ: Val, loc_map: Val) -> Val {
    if defs.is_none() {
        occ
    } else {
        let d = head(defs)[1];
        let loc = loc_map.get(d);
        let ws = (if loc.is_none() { None } else { occ.get(loc) });
        xa_air_ra_chk_occ_kill(tail(defs), if ws.is_none() {
            occ
        } else {
            {
                let ws1 = xa_air_ra_chk_list_drop(ws, d, None);
                if ws1.is_none() {
                    map_del(occ, loc)
                } else {
                    map_put(occ, loc, ws1)
                }
            }
        }, loc_map)
    }
}

/// Adds the vregs of `vids` (now live) to the occupancy map, reporting a location already held by a live vreg of another
/// copy class; returns `(occ . errs)`.
pub fn xa_air_ra_chk_occ_gen(vids: Val, live: Val, occ: Val, loc_map: Val, ccm: Val, ipos: Val, errs: Val) -> Val {
    if vids.is_none() {
        cons(occ, errs)
    } else {
        let v = head(vids);
        let loc = loc_map.get(v);
        if loc.is_none() {
            xa_air_ra_chk_occ_gen(tail(vids), live, occ, loc_map, ccm, ipos, errs)
        } else {
            let ws = occ.get(loc);
            let w = xa_air_ra_chk_occ_foe(ws, v, xa_air_ra_chk_cls(v, ccm), live, HashMap::new(), ccm);
            let occ1 = (if al_truthy(xa_air_ra_in_list_p(v, ws)) { occ } else { map_put(occ, loc, cons(v, ws)) });
            xa_air_ra_chk_occ_gen(tail(vids), live, occ1, loc_map, ccm, ipos, if w.is_none() {
                errs
            } else {
                cons(
                    concat("interference: live vregs ", concat(w.to_string(), concat(" and ", concat(v.to_string(), concat(" share ", concat(format_sexp(loc), concat(" at pos ", ipos.to_string()))))))),
                    errs
                )
            })
        }
    }
}

/// Use-operand vreg IDs of `opnds`.
pub fn xa_air_ra_chk_opnd_vids(opnds: Val, acc: Val) -> Val {
    if opnds.is_none() {
        acc
    } else {
        xa_air_ra_chk_opnd_vids(tail(opnds), cons(head(opnds)[1], acc))
    }
}

/// Reports block parameters sharing a location with each other or with another vreg live at the block start.
pub fn xa_air_ra_chk_param_interf(params: Val, live: Val, occ: Val, loc_map: Val, ccm: Val, seen: Val, bstart: Val, errs: Val) -> Val {
    if params.is_none() {
        errs
    } else {
        let p = head(params);
        let loc = loc_map.get(p);
        let w = if loc.is_none() {
            None
        } else {
            xa_air_ra_chk_occ_foe(occ.get(loc), p, -1, live, HashMap::new(), ccm)
        };
        let errs1 = (if loc.is_none() { errs } else { (if seen.contains_key(loc) { cons(
            concat("interference: two block parameters share ", concat(format_sexp(loc), concat(" at pos ", bstart.to_string()))),
            errs
        ) } else { (if (!w.is_none()) { cons(
            concat("interference: block parameter ", concat(p.to_string(), concat(" overwrites live vreg ", concat(w.to_string(), concat(" in ", concat(format_sexp(loc), concat(" at pos ", bstart.to_string()))))))),
            errs
        ) } else { errs }) }) });
        xa_air_ra_chk_param_interf(tail(params), live, occ, loc_map, ccm, (if loc.is_none() { seen } else { map_put(seen, loc, true) }), bstart, errs1)
    }
}

/// Reports locations holding two live vregs (pure copies of one value) across a call, safepoint, cold safepoint or
/// clobbering instruction, where save plans, scrubs and GC root updates assume one vreg per location.
pub fn xa_air_ra_chk_coloc(vids: Val, live: Val, occ: Val, loc_map: Val, ipos: Val, errs: Val) -> Val {
    if vids.is_none() {
        errs
    } else {
        let loc = loc_map.get(head(vids));
        xa_air_ra_chk_coloc(tail(vids), live, occ, loc_map, ipos, if ((!loc.is_none()) && (xa_air_ra_chk_live_count(occ.get(loc), live, 0) > 1)) {
            cons(
                concat("interference: co-located copies live across pos ", concat(ipos.to_string(), concat(" in ", format_sexp(loc)))),
                errs
            )
        } else {
            errs
        })
    }
}

/// Checks one cold safepoint's save entries `((reg save-loc rk) ...)`: each register saved once and holding exactly one
/// vreg live across the instruction (live after, not defined by it), of kind `rk`, so no save slot gets a stale value.
pub fn xa_air_ra_chk_plan_ents(ents: Val, dset: Val, live: Val, occ: Val, vrep_m: Val, seen: Val, ipos: Val, errs: Val) -> Val {
    if ents.is_none() {
        errs
    } else {
        let reg = nth(0, head(ents));
        let rk = nth(2, head(ents));
        let ws = occ.get(reg);
        let w = (if pairp(ws) { head(ws) } else { None });
        let bad = (if seen.contains_key(reg) { "register saved twice" } else { (if (w.is_none() || (!tail(ws).is_none()) || (!live.contains_key(w)) || dset.contains_key(w)) { "saved register holds no single live-across vreg" } else { (if (!(al_eq(xa_air_ra_rep_kind(vrep_m.get(w)), rk))) { "save kind differs from the live vreg's" } else { None }) }) });
        xa_air_ra_chk_plan_ents(tail(ents), dset, live, occ, vrep_m, map_put(seen, reg, true), ipos, if bad.is_none() {
            errs
        } else {
            cons(
                concat("cold-safepoint plan: ", concat(bad, concat(" (", concat(reg.to_string(), concat(") at pos ", ipos.to_string()))))),
                errs
            )
        })
    }
}

/// Locations of the `val` vregs among `vids` that are not defined by the instruction (live across an arena exit).
pub fn xa_air_ra_chk_ae_live_locs(vids: Val, dset: Val, loc_map: Val, vrep_m: Val, m: Val) -> Val {
    if vids.is_none() {
        m
    } else {
        let v = head(vids);
        let loc = loc_map.get(v);
        xa_air_ra_chk_ae_live_locs(tail(vids), dset, loc_map, vrep_m, if ((!loc.is_none()) &&
                (!dset.contains_key(v)) &&
                al_eq(xa_air_ra_rep_kind(vrep_m.get(v)), sym("val"))) {
            map_put(m, loc, true)
        } else {
            m
        })
    }
}

/// Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
/// non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
/// caller-saved register; `plan-m` maps cold-safepoint positions to their save entries), precise interference, the
/// save entries, and recording `ae-pos -> live val locations` at arena exits (using `abn-ctx` for exact suffix
/// liveness when the block carries abnormal catch edges). Returns `(vec errs live occ ae-m)`.
pub fn xa_air_ra_chk_precise_insts(minsts: Val, i: Val, blk_start: Val, live: Val, occ: Val, loc_map: Val, vrep_m: Val, target: Val, counted_p: Val, all_caller: Val, plan_m: Val, ccm: Val, ae_m: Val, abn_ctx: Val, errs: Val) -> Val {
    if (i < 0) {
        vec![errs, live, occ, ae_m]
    } else {
        let mi = al_vec_ref(minsts, i);
        let ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))));
        let fl = mi[4];
        let tcall_p = (if ((fl & 3) == 0) { None } else { xa_air_v_tailcall_op_p(mi[0]) });
        let csp_p = (!((fl & 256) == 0));
        let sp_p = ((!al_truthy(tcall_p)) && ((!al_truthy(csp_p)) && (!((fl & 1) == 0))));
        let call_p = ((!al_truthy(tcall_p)) && (!((fl & 2) == 0)));
        let clobs0 = mi[3];
        let clobs = (if (al_truthy(call_p) || (al_truthy(sp_p) && clobs0.is_none())) { all_caller } else { clobs0 });
        let defs = mi[2];
        let uses = mi[1];
        let dset = xa_air_ra_chk_live_gen(defs, HashMap::new());
        let special_p = if (!clobs.is_none()) {
            true
        } else {
            if al_truthy(sp_p) {
                sp_p
            } else {
                if al_truthy(call_p) {
                    call_p
                } else {
                    (if al_truthy(csp_p) { csp_p } else { (!((fl & 32) == 0)) })
                }
            }
        };
        let errs1 = if (!al_truthy(special_p)) {
            errs
        } else {
            {
                let __th_1 = errs;
                let __th_2 = xa_air_ra_chk_precise_vids(map_keys(live), dset, sp_p, call_p, csp_p, clobs, (if al_truthy(csp_p) { plan_m.get(ipos) } else { None }), loc_map, vrep_m, target, counted_p, ipos, __th_1);
                xa_air_ra_chk_coloc(map_keys(live), xa_air_ra_chk_live_kill(defs, live), occ, loc_map, ipos, __th_2)
            }
        };
        let errs2 = {
            let __th_1 = errs1;
            let __th_2 = xa_air_ra_chk_def_interf(defs, dset, live, occ, loc_map, ccm, HashMap::new(), ipos, __th_1);
            xa_air_ra_chk_early_interf(defs, uses, loc_map, ipos, __th_2)
        };
        let errs3 = if al_truthy(csp_p) {
            xa_air_ra_chk_plan_ents(plan_m.get(ipos), dset, live, occ, vrep_m, HashMap::new(), ipos, errs2)
        } else {
            errs2
        };
        let ae_m1 = if ((fl & 32) == 0) {
            ae_m
        } else {
            map_put(ae_m, ipos, if (!abn_ctx.is_none()) {
                xa_air_ra_ae_exact_live_locs(nth(0, abn_ctx), nth(1, abn_ctx), i, nth(2, abn_ctx), nth(3, abn_ctx), loc_map, vrep_m)
            } else {
                xa_air_ra_chk_ae_live_locs(map_keys(live), dset, loc_map, vrep_m, HashMap::new())
            })
        };
        let live1 = xa_air_ra_chk_live_kill(defs, live);
        let live2 = xa_air_ra_chk_live_gen(uses, live1);
        let og = xa_air_ra_chk_occ_gen(xa_air_ra_chk_opnd_vids(uses, None), live2, xa_air_ra_chk_occ_kill(defs, occ, loc_map), loc_map, ccm, ipos, errs3);
        xa_air_ra_chk_precise_insts(minsts, al_wrap((i - 1)), blk_start, live2, head(og), loc_map, vrep_m, target, counted_p, all_caller, plan_m, ccm, ae_m1, abn_ctx, tail(og))
    }
}

/// Independent hole-aware crossing and interference check over every block (live-in/live-out sets from the shared
/// liveness solver and `cstk-in` for exact post-arena-exit suffix liveness); returns `(errs . ae-m)`.
pub fn xa_air_ra_chk_precise_blks(ord: Val, blks: Val, blk_spans: Val, live_in: Val, live_out: Val, cstk_in: Val, loc_map: Val, vrep_m: Val, target: Val, counted_p: Val, plan_m: Val, ccm: Val, ae_m: Val, errs: Val) -> Val {
    if ord.is_none() {
        cons(errs, ae_m)
    } else {
        let bid = head(ord);
        let bs = blk_spans.get(bid);
        let blk = al_vec_ref(blks, bid);
        let minsts = blk[4];
        let lo = (if (bid < live_out.len()) { al_vec_ref(live_out, bid) } else { None });
        if bs.is_none() {
            xa_air_ra_chk_precise_blks(tail(ord), blks, blk_spans, live_in, live_out, cstk_in, loc_map, vrep_m, target, counted_p, plan_m, ccm, ae_m, errs)
        } else {
            let live0 = xa_air_ra_wl_set_loop(lo, HashMap::new());
            let og = xa_air_ra_chk_occ_gen(lo, live0, HashMap::new(), loc_map, ccm, tail(bs), errs);
            let abn_ctx = if al_truthy(xa_air_ra_mblk_has_norm_succs_p(blk)) {
                vec![blks, bid, live_in, cstk_in]
            } else {
                None
            };
            let r = xa_air_ra_chk_precise_insts(minsts, al_wrap((minsts.len() - 1)), head(bs), live0, head(og), loc_map, vrep_m, target, counted_p, xa_air_ra_tgt_all_caller(target), plan_m, ccm, ae_m, abn_ctx, tail(og));
            let errs1 = xa_air_ra_chk_param_interf(blk[3], r[1], r[2], loc_map, ccm, HashMap::new(), head(bs), r[0]);
            xa_air_ra_chk_precise_blks(tail(ord), blks, blk_spans, live_in, live_out, cstk_in, loc_map, vrep_m, target, counted_p, plan_m, ccm, r[3], errs1)
        }
    }
}

/// Save plan sanity: positions ascending, unique and cold safepoints (`csp-m`), every save slot a dedicated location
/// (a GC slot at or above `gc-floor` and below `n-gc-slots`, or a non-negative raw slot no vreg owns) never shared by
/// two saves of one position, every saved register caller-saved.
pub fn xa_air_ra_chk_save_plan(plan: Val, prev: Val, csp_m: Val, gc_floor: Val, n_gc_slots: Val, owned_m: Val, target: Val, errs: Val) -> Val {
    if plan.is_none() {
        errs
    } else {
        let ent = head(plan);
        let pos = head(ent);
        let __th_1 = (if (pos <= prev) { cons(concat("save plan position out of order: ", pos.to_string()), errs) } else { (if (!csp_m.contains_key(pos)) { cons(concat("save plan position is no cold safepoint: ", pos.to_string()), errs) } else { errs }) });
        let __th_2 = xa_air_ra_chk_save_slots(tail(ent), gc_floor, n_gc_slots, owned_m, target, HashMap::new(), pos, __th_1);
        xa_air_ra_chk_save_plan(tail(plan), pos, csp_m, gc_floor, n_gc_slots, owned_m, target, __th_2)
    }
}

/// Checks one position's `(reg save-loc rk)` pairs (see xa-air-ra-chk-save-plan).
pub fn xa_air_ra_chk_save_slots(pairs: Val, gc_floor: Val, n_gc_slots: Val, owned_m: Val, target: Val, seen: Val, pos: Val, errs: Val) -> Val {
    if pairs.is_none() {
        errs
    } else {
        let reg = nth(0, head(pairs));
        let sl = nth(1, head(pairs));
        let rk = nth(2, head(pairs));
        let bad = (if (!(stringp(reg) &&
            (al_truthy(xa_air_ra_tgt_is_scratch_p(target, reg)) ||
                al_truthy(xa_air_ra_tgt_is_fp_p(target, reg))))) { "saved register not caller-saved" } else { (if seen.contains_key(sl) { "shared save slot" } else { (if owned_m.contains_key(sl) { "save slot owned by a vreg" } else { (if al_eq(rk, sym("val")) { if (al_truthy(xa_air_ra_gc_slot_p(sl)) && (nth(1, sl) >= gc_floor) && (nth(1, sl) < n_gc_slots)) {
            None
        } else {
            "val save outside the GC save area"
        } } else { (if (al_truthy(xa_air_ra_raw_slot_p(sl)) && (nth(1, sl) >= 0)) { None } else { "raw save not in a raw slot" }) }) }) }) });
        xa_air_ra_chk_save_slots(tail(pairs), gc_floor, n_gc_slots, owned_m, target, map_put(seen, sl, true), pos, if bad.is_none() {
            errs
        } else {
            cons(concat(bad, concat(" at pos ", pos.to_string())), errs)
        })
    }
}

/// Adds the raw save slots of a save plan (8 bytes each) to the checker's raw slot size map so the raw area must
/// cover them too.
pub fn xa_air_ra_chk_plan_raw_sizes(plan: Val, m: Val) -> Val {
    if plan.is_none() {
        m
    } else {
        xa_air_ra_chk_plan_raw_sizes(tail(plan), xa_air_ra_chk_pairs_raw_sizes(tail(head(plan)), m))
    }
}

/// Adds one position's raw save slots to the raw slot size map (see xa-air-ra-chk-plan-raw-sizes).
pub fn xa_air_ra_chk_pairs_raw_sizes(pairs: Val, m: Val) -> Val {
    if pairs.is_none() {
        m
    } else if (al_truthy(xa_air_ra_raw_slot_p(nth(1, head(pairs)))) &&
        (!(m.contains_key(nth(1, nth(1, head(pairs))))))) {
        xa_air_ra_chk_pairs_raw_sizes(tail(pairs), map_put(m, nth(1, nth(1, head(pairs))), 8))
    } else {
        xa_air_ra_chk_pairs_raw_sizes(tail(pairs), m)
    }
}

/// Collects every stack slot location assigned to a vreg.
pub fn xa_air_ra_chk_owned_slots(vregs: Val, i: Val, n: Val, loc_map: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let loc = loc_map.get((al_vec_ref(vregs, i))[0]);
        xa_air_ra_chk_owned_slots(vregs, al_wrap((i + 1)), n, loc_map, (if al_truthy(xa_air_ra_any_slot_p(loc)) { map_put(m, loc, true) } else { m }))
    }
}

/// One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index).
pub fn xa_air_ra_chk_gc_floor(vregs: Val, i: Val, n: Val, loc_map: Val, floor: Val) -> Val {
    if (i >= n) {
        floor
    } else {
        let loc = loc_map.get((al_vec_ref(vregs, i))[0]);
        xa_air_ra_chk_gc_floor(vregs, al_wrap((i + 1)), n, loc_map, if (al_truthy(xa_air_ra_gc_slot_p(loc)) && (nth(1, loc) >= floor)) {
            al_wrap((nth(1, loc) + 1))
        } else {
            floor
        })
    }
}

/// Indexes a save plan by position.
pub fn xa_air_ra_chk_plan_map(plan: Val, m: Val) -> Val {
    if plan.is_none() {
        m
    } else {
        xa_air_ra_chk_plan_map(tail(plan), map_put(m, head(head(plan)), tail(head(plan))))
    }
}

/// Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs.
/// Post-RA soundness checker entry point. The arena region pass refuses an ambiguous function by raising, which
/// must not escape a verifier whose contract is `(ok-p errs)`, so that case is reported here as an ordinary error.
pub fn xa_air_ra_check_result(mfn: Val, target: Val, res: Val) -> Val {
    let pr = xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(mfn));
    let bid = nth(2, pr);
    if bid.is_none() {
        xa_air_ra_check_result_core(mfn, target, res, pr)
    } else {
        vec![None, vec![concat("arena-cfg ambiguous region stack at block ", bid.to_string())]]
    }
}

/// Full post-RA soundness check of one allocation, reached once the arena region CFG probe `pr` is unambiguous.
pub fn xa_air_ra_check_result_core(mfn: Val, target: Val, res: Val, pr: Val) -> Val {
    let order = xa_air_ra_lin_order(mfn);
    let liv = xa_air_ra_liveness(mfn, order, 0);
    let errs0 = if (!(nth(3, liv)).is_none()) {
        vec!["liveness worklist truncated before fixpoint"]
    } else {
        None
    };
    let ivinfo = xa_air_ra_build_intervals(mfn, order, nth(0, liv), nth(1, liv));
    let ivs = xa_air_ra_ivinfo_ivs(ivinfo);
    let clob_map = xa_air_ra_build_clob_map(target, xa_air_ra_ivinfo_safepoints(ivinfo), xa_air_ra_ivinfo_calls(ivinfo), xa_air_ra_ivinfo_clobbers(ivinfo));
    let vregs = mfn[2];
    let nv = vregs.len();
    let loc_map = xa_air_ra_res_loc_map(res);
    let loc_vec = xa_air_ra_res_loc_vec(res);
    let counted_p = xa_air_ra_res_counted_p(res);
    let n_gc_slots = xa_air_ra_res_n_gc_slots(res);
    let saved_roots = xa_air_ra_res_saved_roots(res);
    let saved_rawsave = xa_air_ra_res_saved_rawsave(res);
    let saved_fpsave = xa_air_ra_res_saved_fpsave(res);
    let k_roots = xa_list_len(saved_roots);
    let saved_root_m = xa_air_ra_chk_saved_roots_set(saved_roots, counted_p, HashMap::new());
    let saved_raw_m = xa_air_ra_wl_set_loop(saved_rawsave, HashMap::new());
    let saved_fp_m = xa_air_ra_wl_set_loop(saved_fpsave, HashMap::new());
    let raw_bytes = xa_air_ra_res_raw_bytes(res);
    let tot_bytes = xa_air_ra_res_total_frame_bytes(res);
    let align = xa_air_ra_tgt_stack_align(target);
    let has_catch = (!mfn[5].is_none());
    let has_sp = if (!mfn[4].is_none()) {
        true
    } else {
        if (!xa_air_ra_ivinfo_safepoints(ivinfo).is_none()) {
            true
        } else {
            (if (!xa_air_ra_ivinfo_csps(ivinfo).is_none()) { true } else { has_catch })
        }
    };
    let errs1 = (if al_truthy(counted_p) { xa_air_ra_chk_saved_root_slots_order(saved_roots, 0, errs0) } else { (if (!(n_gc_slots == 0)) { cons("uncounted frame must have n-gc-slots = 0", errs0) } else { errs0 }) });
    let errs2 = if (al_truthy(has_sp) && (!al_truthy(counted_p))) {
        cons("safepointing/catch function must have counted frame", errs1)
    } else {
        errs1
    };
    let errs3 = if al_truthy(has_catch) {
        {
            let __th_1 = errs2;
            let __th_2 = xa_air_ra_chk_all_present(xa_air_ra_tgt_root(target), saved_root_m, "has-catch root", __th_1);
            let __th_3 = xa_air_ra_chk_all_present(xa_air_ra_tgt_rawsave(target), saved_raw_m, "has-catch rawsave", __th_2);
            xa_air_ra_chk_all_present(xa_air_ra_tgt_fpsave(target), saved_fp_m, "has-catch fpsave", __th_3)
        }
    } else {
        errs2
    };
    let errs4 = if ((!vecp(loc_vec)) || (!(loc_vec.len() == nv))) {
        cons("loc-vec length mismatch", errs3)
    } else {
        xa_air_ra_chk_loc_vec(vregs, 0, nv, loc_vec, loc_map, errs3)
    };
    let chk = xa_air_ra_chk_ivs_loop(ivs, loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, HashMap::new(), HashMap::new(), errs4);
    let buckets = nth(0, chk);
    let raw_sizes = xa_air_ra_chk_plan_raw_sizes(xa_air_ra_res_save_plan(res), nth(1, chk));
    let errs5 = nth(2, chk);
    let rstats = xa_air_ra_chk_sum_raw_sizes(map_keys(raw_sizes), raw_sizes, 0, 0);
    let n16 = head(rstats);
    let n8 = tail(rstats);
    let eff_align = (if (n16 > 0) { xa_air_ra_max2(16, align) } else { align });
    let save_raw_bytes = al_wrap((8 * al_wrap(((if al_truthy(counted_p) { 0 } else { k_roots }) + al_wrap((xa_list_len(saved_rawsave) + xa_list_len(saved_fpsave)))))));
    let req_raw = xa_air_ra_align_up(al_wrap((al_wrap((16 * n16)) + al_wrap((al_wrap((8 * n8)) + save_raw_bytes)))), eff_align);
    let hdr_gc_bytes = (if al_truthy(counted_p) { al_wrap((8 * al_wrap((1 + n_gc_slots)))) } else { 0 });
    let errs6 = if (!(al_mod(raw_bytes, eff_align) == 0)) {
        cons(concat("raw-bytes not aligned to ", eff_align.to_string()), errs5)
    } else {
        errs5
    };
    let errs7 = if (raw_bytes < req_raw) {
        cons(
            concat("raw-bytes too small: ", concat(raw_bytes.to_string(), concat(" < ", req_raw.to_string()))),
            errs6
        )
    } else {
        errs6
    };
    let errs8 = if (tot_bytes < al_wrap((hdr_gc_bytes + raw_bytes))) {
        cons("total-frame-bytes smaller than hdr+gc+raw", errs7)
    } else {
        errs7
    };
    let errs9 = if ((align == 16) && (!(al_mod(tot_bytes, 16) == 0))) {
        cons("A64 total frame bytes not 16-byte aligned", errs8)
    } else {
        errs8
    };
    let errs10 = if ((align == 16) && al_truthy(counted_p) && (!(al_mod(hdr_gc_bytes, 16) == 0))) {
        cons("A64 counted GC area not 16-byte aligned", errs9)
    } else {
        errs9
    };
    let errs11 = xa_air_ra_chk_all_buckets(map_keys(buckets), buckets, xa_air_ra_chk_adj_blks(mfn[3], 0, mfn[3].len(), HashMap::new()), errs10);
    let errs12 = xa_air_ra_chk_moves_flags(xa_air_ra_res_moves(res), xa_air_ra_ivinfo_flag_ranges(ivinfo), errs11);
    let errs13 = xa_air_ra_chk_flag_clobs(xa_air_ra_ivinfo_flag_clobs(ivinfo), errs12);
    let mv_map = xa_air_ra_chk_index_moves(xa_air_ra_res_moves(res), HashMap::new());
    let errs14 = xa_air_ra_chk_constraints_blks(mfn[3], order, xa_air_ra_ivinfo_blk_spans(ivinfo), loc_map, mv_map, errs13);
    let errs15 = xa_air_ra_chk_parcopies(xa_air_ra_res_parcopies(res), errs14);
    let plan = xa_air_ra_res_save_plan(res);
    let owned_m = xa_air_ra_chk_owned_slots(vregs, 0, nv, loc_map, HashMap::new());
    let gc_floor = xa_air_ra_chk_gc_floor(vregs, 0, nv, loc_map, k_roots);
    let acfg_id_map = nth(0, pr);
    let acfg_arena_in = nth(1, pr);
    let acfg_cstk_in = nth(3, pr);
    let prec = xa_air_ra_chk_precise_blks(order, mfn[3], xa_air_ra_ivinfo_blk_spans(ivinfo), nth(0, liv), nth(1, liv), acfg_cstk_in, loc_map, xa_air_ra_build_vrep_map(vregs, 0, nv, HashMap::new()), target, counted_p, xa_air_ra_chk_plan_map(plan, HashMap::new()), xa_air_ra_chk_cc_roots(mfn, order), HashMap::new(), errs15);
    let errs16a = xa_air_ra_chk_arena_exits(xa_air_ra_ivinfo_arena_exits(ivinfo), xa_air_ra_res_scrub_plan(res), ivs, loc_map, target, tail(prec), head(prec));
    let errs16 = if (acfg_id_map.len() == 0) {
        errs16a
    } else {
        xa_air_ra_chk_arena_cfg_blks(order, xa_air_ra_mfn_blks(mfn), xa_air_ra_mfn_blks(mfn).len(), acfg_id_map, acfg_arena_in, acfg_cstk_in, errs16a)
    };
    let errs18 = xa_air_ra_chk_save_plan(plan, -1, xa_air_ra_wl_set_loop(xa_air_ra_csp_positions(order, mfn[3], xa_air_ra_ivinfo_blk_spans(ivinfo), None), HashMap::new()), gc_floor, n_gc_slots, owned_m, target, errs16);
    let final_errs = reverse(errs18);
    vec![final_errs.is_none(), final_errs]
}

/// Deterministic 50% `val` / 30% `i64` / 10% `f64` / 10% `simd` rep selector for synthetic stress benchmarks.
pub fn xa_air_ra_gen_rep_for(idx: Val) -> Val {
    let m = al_mod(idx, 10);
    if (m < 5) {
        "val"
    } else if (m < 8) {
        "i64"
    } else if (m == 8) {
        "f64"
    } else {
        "simd"
    }
}

/// Synthesizes a block's batch of typed virtual register descriptors for stress testing.
pub fn xa_air_ra_gen_blk_vregs(vid: Val, count: Val, base_idx: Val, acc: Val) -> Val {
    if (count <= 0) {
        reverse(acc)
    } else {
        let rep = xa_air_ra_gen_rep_for(al_wrap((base_idx + count)));
        let vr = xa_air_ra_mk_vreg(vid, concat("v", vid.to_string()), rep);
        xa_air_ra_gen_blk_vregs(al_wrap((vid + 1)), al_wrap((count - 1)), base_idx, cons(vr, acc))
    }
}

/// Synthesizes mixed GC, call, arithmetic, flag-def, FP, SIMD, and arena enter/exit instructions for one stress block.
pub fn xa_air_ra_gen_blk_insts(vids: Val, live_val: Val, live_i64: Val, live_f64: Val, live_simd: Val, bid: Val, in_arena: Val, acc: Val) -> Val {
    if vids.is_none() {
        reverse(acc)
    } else {
        let vid = head(vids);
        let rest = tail(vids);
        let idx = al_wrap((bid + vid));
        let rep = xa_air_ra_gen_rep_for(vid);
        let is_last = rest.is_none();
        if (al_truthy(in_arena) && al_truthy(is_last) && (al_mod(bid, 10) == 7)) {
            xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, None, cons(
                xa_air_ra_mk_minst("h.arena.exit", vec![xa_air_ra_mk_use(live_val, sym("any"))], vec![xa_air_ra_mk_def(vid, sym("any"))], None, 33),
                acc
            ))
        } else if ((!al_truthy(in_arena)) && acc.is_none() && (al_mod(bid, 10) == 4)) {
            xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, true, cons(
                xa_air_ra_mk_minst("h.cons", vec![xa_air_ra_mk_use(live_val, sym("any"))], vec![xa_air_ra_mk_def(vid, sym("any"))], None, 1),
                cons(xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16), acc)
            ))
        } else if (rep == "val") {
            let is_call = (al_mod(idx, 5) == 0);
            let is_sp = (al_mod(idx, 3) == 0);
            xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, in_arena, cons(
                xa_air_ra_mk_minst((if al_truthy(is_call) { "call" } else { (if al_truthy(is_sp) { "h.cons" } else { "h.car" }) }), vec![xa_air_ra_mk_use(live_val, sym("any"))], vec![xa_air_ra_mk_def(vid, sym("any"))], None, (if al_truthy(is_call) { 3 } else { (if al_truthy(is_sp) { 1 } else { 0 }) })),
                acc
            ))
        } else if (rep == "i64") {
            let is_fdef = (if al_truthy(is_last) { (al_mod(bid, 10) == 4) } else { None });
            xa_air_ra_gen_blk_insts(rest, live_val, vid, live_f64, live_simd, bid, in_arena, cons(
                xa_air_ra_mk_minst((if al_truthy(is_fdef) { "l.add.ovf" } else { "l.add" }), vec![xa_air_ra_mk_use(live_i64, sym("any"))], vec![xa_air_ra_mk_def(vid, sym("any"))], None, (if al_truthy(is_fdef) { 4 } else { 0 })),
                acc
            ))
        } else if (rep == "f64") {
            xa_air_ra_gen_blk_insts(rest, live_val, live_i64, vid, live_simd, bid, in_arena, cons(
                xa_air_ra_mk_minst("l.fadd", vec![xa_air_ra_mk_use(live_f64, sym("fp"))], vec![xa_air_ra_mk_def(vid, sym("fp"))], None, 0),
                acc
            ))
        } else {
            xa_air_ra_gen_blk_insts(rest, live_val, live_i64, live_f64, vid, bid, in_arena, cons(
                xa_air_ra_mk_minst("v.add", vec![xa_air_ra_mk_use(live_simd, sym("fp"))], vec![xa_air_ra_mk_def(vid, sym("fp"))], None, 0),
                acc
            ))
        }
    }
}

/// Generates a contiguous list of sequential vreg IDs for stress-block parameters or body defs.
pub fn xa_air_ra_gen_vid_list(start: i64, cnt: i64, acc: XaAirRaIset) -> XaAirRaIset {
    if (cnt <= 0) {
        reverse(acc)
    } else {
        xa_air_ra_gen_vid_list(al_wrap((start + 1)), al_wrap((cnt - 1)), cons(start, acc))
    }
}

/// Constructs a cyclic CFG with loops, diamonds, cold blocks, arena regions, and swapping edge copies for stress testing.
pub fn xa_air_ra_gen_stress_loop(bid: Val, n_blks: Val, vpb: Val, next_vid: Val, live_val: Val, live_i64: Val, live_f64: Val, live_simd: Val, vreg_acc: Val, blk_acc: Val) -> Val {
    if (bid >= n_blks) {
        xa_air_ra_mk_mfn("stress_fn", xa_air_list_to_vec(reverse(vreg_acc)), xa_air_list_to_vec(reverse(blk_acc)), true, None, None)
    } else {
        let is_entry = (bid == 0);
        let rem_blks = al_wrap((n_blks - bid));
        let mod10 = al_mod(bid, 10);
        let is_loop_hdr = ((!al_truthy(is_entry)) && ((mod10 == 2) && (rem_blks >= 3)));
        let is_loop_body = ((!al_truthy(is_entry)) && ((mod10 == 3) && (bid >= 3)));
        let is_diamond_split = ((!al_truthy(is_entry)) && ((mod10 == 4) && (rem_blks >= 4)));
        let is_diamond_join = ((!al_truthy(is_entry)) && (mod10 == 7));
        let is_cold = ((!al_truthy(is_entry)) && ((mod10 == 9) && (al_wrap((bid + 1)) < n_blks)));
        let n_params = (if al_truthy(is_entry) { 4 } else { (if (al_truthy(is_loop_hdr) || al_truthy(is_diamond_join)) { 2 } else { 0 }) });
        let n_body = xa_air_ra_max2(2, al_wrap((vpb - n_params)));
        let pvids = xa_air_ra_gen_vid_list(next_vid, n_params, None);
        let bvids = xa_air_ra_gen_vid_list(al_wrap((next_vid + n_params)), n_body, None);
        let p_vregs = (if al_truthy(is_entry) { vec![
            xa_air_ra_mk_vreg(nth(0, pvids), "p_val", "val"),
            xa_air_ra_mk_vreg(nth(1, pvids), "p_i64", "i64"),
            xa_air_ra_mk_vreg(nth(2, pvids), "p_f64", "f64"),
            xa_air_ra_mk_vreg(nth(3, pvids), "p_simd", "simd")
        ] } else { (if (n_params == 2) { vec![
            xa_air_ra_mk_vreg(nth(0, pvids), concat("p", (nth(0, pvids)).to_string()), "val"),
            xa_air_ra_mk_vreg(nth(1, pvids), concat("p", (nth(1, pvids)).to_string()), "val")
        ] } else { None }) });
        let b_vregs = xa_air_ra_gen_blk_vregs(al_wrap((next_vid + n_params)), n_body, bid, None);
        let lv0 = (if al_truthy(is_entry) { nth(0, pvids) } else { (if (n_params == 2) { nth(0, pvids) } else { live_val }) });
        let li0 = (if al_truthy(is_entry) { nth(1, pvids) } else { live_i64 });
        let lf0 = (if al_truthy(is_entry) { nth(2, pvids) } else { live_f64 });
        let ls0 = (if al_truthy(is_entry) { nth(3, pvids) } else { live_simd });
        let in_arena0 = (mod10 == 7);
        let body_insts = xa_air_ra_gen_blk_insts(bvids, lv0, li0, lf0, ls0, bid, in_arena0, None);
        let last_bvid = nth(al_wrap((n_body - 1)), bvids);
        let ret_inst = if (al_wrap((bid + 1)) == n_blks) {
            vec![xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(lv0, sym("any"))], None, None, 0)]
        } else {
            vec![xa_air_ra_mk_minst((if al_truthy(is_diamond_split) { "br" } else { "jump" }), vec![xa_air_ra_mk_use(last_bvid, sym("any"))], None, None, (if al_truthy(is_diamond_split) { 8 } else { 0 }))]
        };
        let minsts = xa_append_fast(body_insts, ret_inst);
        let next_bid = al_wrap((bid + 1));
        let succs = (if (next_bid == n_blks) { None } else { (if al_truthy(is_loop_body) { vec![al_wrap((bid - 1)), next_bid] } else { (if al_truthy(is_diamond_split) { vec![next_bid, al_wrap((bid + 2))] } else { (if ((mod10 == 5) && (al_wrap((bid + 2)) < n_blks)) { vec![al_wrap((bid + 2))] } else { vec![next_bid] }) }) }) });
        let ecs = (if al_truthy(is_loop_body) { {
            let hdr_p0 = al_wrap((next_vid - vpb));
            let hdr_p1 = al_wrap((hdr_p0 + 1));
            vec![vec![al_wrap((bid - 1)), vec![cons(hdr_p0, hdr_p1), cons(hdr_p1, hdr_p0)]]]
        } } else { (if ((al_mod(next_bid, 10) == 2) && (al_wrap((next_bid + 3)) <= n_blks)) { {
            let np0 = al_wrap((next_vid + al_wrap((n_params + n_body))));
            let np1 = al_wrap((np0 + 1));
            vec![vec![next_bid, vec![cons(np0, lv0), cons(np1, lv0)]]]
        } } else { (if ((al_mod(next_bid, 10) == 7) && (next_bid < n_blks)) { {
            let np0 = al_wrap((next_vid + al_wrap((n_params + n_body))));
            let np1 = al_wrap((np0 + 1));
            vec![vec![next_bid, vec![cons(np0, lv0), cons(np1, lv0)]]]
        } } else { (if ((mod10 == 5) && (al_wrap((bid + 2)) < n_blks) && (al_mod(al_wrap((bid + 2)), 10) == 7)) { {
            let np0 = al_wrap((next_vid + al_wrap((n_params + al_wrap((n_body + vpb))))));
            let np1 = al_wrap((np0 + 1));
            vec![vec![al_wrap((bid + 2)), vec![cons(np0, lv0), cons(np1, lv0)]]]
        } } else { None }) }) }) });
        let blk = xa_air_ra_mk_mblk(bid, concat("b", bid.to_string()), is_cold, pvids, minsts, succs, ecs);
        let vreg_acc1 = xa_rev_prepend(b_vregs, xa_rev_prepend(p_vregs, vreg_acc));
        xa_air_ra_gen_stress_loop(al_wrap((bid + 1)), n_blks, vpb, al_wrap((next_vid + al_wrap((n_params + n_body)))), lv0, li0, lf0, ls0, vreg_acc1, cons(blk, blk_acc))
    }
}

/// Builds a parameterized synthetic MIR stress function (minimum 6 blocks, 4 vregs/block) for benchmarking and verification.
pub fn xa_air_ra_gen_stress_mfn(n_blks: Val, vregs_per_blk: Val) -> Val {
    let nb = xa_air_ra_max2(6, n_blks);
    let vpb = xa_air_ra_max2(4, vregs_per_blk);
    xa_air_ra_gen_stress_loop(0, nb, vpb, 0, 0, 1, 2, 3, None, None)
}

/// Pure benchmark runner & self-test suite (covers all 12 audit fixes!)
/// Sums the total sequentialized moves emitted across all resolved CFG edge parallel copies for benchmark stats.
pub fn xa_air_ra_count_parcopy_movs(pcs: Val, acc: Val) -> Val {
    if pcs.is_none() {
        acc
    } else {
        xa_air_ra_count_parcopy_movs(tail(pcs), al_wrap((acc + xa_list_len(nth(2, head(pcs))))))
    }
}

/// `v[i] = l.val.bits v[i-1]` for i in [i, n] (the copy chain of xa-air-ra-cc-chain-mfn), in order.
pub fn xa_air_ra_cc_chain_insts(i: Val, n: Val, acc: Val) -> Val {
    if (i > n) {
        reverse(acc)
    } else {
        xa_air_ra_cc_chain_insts(al_wrap((i + 1)), n, cons(
            xa_air_ra_mk_minst("l.val.bits", vec![xa_air_ra_mk_use(al_wrap((i - 1)), sym("any"))], vec![xa_air_ra_mk_def(i, sym("any"))], None, 0),
            acc
        ))
    }
}

/// Vregs `0..n` of the copy-chain test function.
pub fn xa_air_ra_cc_chain_vregs(i: Val, n: Val, acc: Val) -> Val {
    if (i > n) {
        reverse(acc)
    } else {
        xa_air_ra_cc_chain_vregs(al_wrap((i + 1)), n, cons(xa_air_ra_mk_vreg(i, concat("c", number_to_string(i)), "i64"), acc))
    }
}

/// Two-block function whose entry chains `n` pure copies off parameter 0 (each copy's class root lies one hop further
/// away), the exit returning the last copy and the parameter: copy classes deeper than 64 hops must fall back to
/// singletons in both the allocator and the checker.
pub fn xa_air_ra_cc_chain_mfn(n: Val) -> Val {
    xa_air_ra_mk_mfn("cc_chain", xa_air_list_to_vec(xa_air_ra_cc_chain_vregs(0, n, None)), xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_mblk(0, "entry", None, vec![0], xa_air_list_to_vec(
                xa_append_fast(
                    xa_air_ra_cc_chain_insts(1, n, None),
                    vec![xa_air_ra_mk_minst("jump", None, None, None, 0)]
                )
            ), vec![1], None),
            xa_air_ra_mk_mblk(1, "exit", None, None, xa_air_list_to_vec(vec![xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(n, sym("any")), xa_air_ra_mk_use(0, sym("any"))], None, None, 0)]), None, None)
        ]
    ), None, None, None)
}

/// True when the full allocation of the `n`-copy chain passes the checker on `target`.
pub fn xa_air_ra_cc_chain_ok_p(n: Val, target: Val) -> Val {
    let mfn = xa_air_ra_cc_chain_mfn(n);
    (!(nth(0, xa_air_ra_check_result(mfn, target, xa_air_ra_allocate(mfn, target)))).is_none())
}

/// Compare both root walkers directly so the test cannot take the sparse dispatch in both arms.
// local
fn xa_air_ra_ccd_parity_p(cand: Val, ds: Val, defs: Val, n: Val, expected: Val) -> Val {
    let cnt = xa_air_ra_ccd_count(defs, n, xa_air_ra_ccd_want(ds, cand, vec![-1; (n) as usize]));
    let links = xa_air_ra_ccd_links(ds, cand, cnt, vec![-1; (n) as usize]);
    let dense = xa_air_ra_sort_car(xa_air_ra_ccd_roots(ds, links, None));
    let sparse_cnt = xa_air_ra_cc_count_list(defs, xa_air_ra_cc_want(ds, cand, HashMap::new()));
    let sparse = xa_air_ra_sort_car(xa_air_ra_cc_roots_loop(ds, cand, sparse_cnt, None));
    ((dense == sparse) && (dense == expected))
}

/// Build a chain rooted at 0. The 64th copy qualifies and the 65th must not get a root event.
// local
fn xa_air_ra_ccd_test_chain(d: i64, cand: Val, ds: Val, expected: Val) -> Val {
    if (d == 0) {
        xa_air_ra_ccd_parity_p(cand, ds, cons(0, ds), 66, expected)
    } else {
        xa_air_ra_ccd_test_chain(al_wrap((d - 1)), map_put(cand, d, al_wrap((d - 1))), cons(d, ds), (if (d <= 64) { cons(cons(d, 0), expected) } else { expected }))
    }
}

/// Exercise the hop boundary, a cycle, and links with redefined or missing sources.
// local
fn xa_air_ra_ccd_test_p() -> Val {
    if al_truthy(xa_air_ra_ccd_test_chain(65, HashMap::new(), None, None)) {
        xa_air_ra_ccd_parity_p(HashMap::from([(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (6, 7), (7, 6), (8, 9)]), vec![0, 1, 2, 3, 4, 6, 7, 8], vec![0, 1, 2, 3, 4, 5, 5, 6, 7, 8], 10, vec![cons(0, 4), cons(1, 4), cons(2, 4), cons(3, 4)])
    } else {
        None
    }
}

/// Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics.
pub fn xa_air_ra_bench_run(mfn: Val, target: Val) -> Val {
    let r_full = xa_air_ra_allocate(mfn, target);
    let c_full = xa_air_ra_check_result(mfn, target, r_full);
    let r_fast = xa_air_ra_allocate_fast(mfn, target);
    let c_fast = xa_air_ra_check_result(mfn, target, r_fast);
    vec![
        nth(0, c_full),
        nth(0, c_fast),
        mfn[2].len(),
        mfn[3].len(),
        xa_air_ra_res_n_gc_slots(r_full),
        xa_air_ra_res_n_gc_slots(r_fast),
        xa_air_ra_res_raw_bytes(r_full),
        xa_air_ra_count_parcopy_movs(xa_air_ra_res_parcopies(r_full), 0),
        nth(1, c_full),
        nth(1, c_fast)
    ]
}

/// Executes a resolved sequential move list against a symbolic register/slot environment for parallel-copy testing.
pub fn xa_air_ra_sim_parcopy_apply(movs: Val, env: Val) -> Val {
    if movs.is_none() {
        env
    } else {
        let m = head(movs);
        let dst = nth(1, m);
        let src = nth(2, m);
        let val = (if env.contains_key(src) { env.get(src) } else { src });
        xa_air_ra_sim_parcopy_apply(tail(movs), map_put(env, dst, val))
    }
}

/// Populates distinct symbolic initial values for every location referenced by a parallel-copy test case.
pub fn xa_air_ra_sim_init_env(copies: Val, env: Val) -> Val {
    if copies.is_none() {
        env
    } else {
        let p = head(copies);
        let d = head(p);
        let s = tail(p);
        let e1 = (if env.contains_key(d) { env } else { map_put(env, d, concat("V_", format_sexp(d))) });
        let e2 = (if e1.contains_key(s) { e1 } else { map_put(e1, s, concat("V_", format_sexp(s))) });
        xa_air_ra_sim_init_env(tail(copies), e2)
    }
}

/// Checks that each parallel-copy destination ends up holding the exact initial symbolic value of its source.
pub fn xa_air_ra_sim_verify_copies(copies: Val, init_env: Val, end_env: Val) -> Val {
    if copies.is_none() {
        true
    } else {
        let p = head(copies);
        let d = head(p);
        let s = tail(p);
        let want = init_env.get(s);
        let got = end_env.get(d);
        if (want == got) {
            xa_air_ra_sim_verify_copies(tail(copies), init_env, end_env)
        } else {
            None
        }
    }
}

/// Predicate asserting that a simulated parallel-copy move sequence contains no direct slot-to-slot moves.
pub fn xa_air_ra_sim_no_mem2mem(movs: Val) -> Val {
    if movs.is_none() {
        true
    } else if (pairp(head(movs)) &&
        al_eq(head(head(movs)), sym("mov")) &&
        al_truthy(xa_air_ra_parcopy_slot_p(nth(1, head(movs)))) &&
        al_truthy(xa_air_ra_parcopy_slot_p(nth(2, head(movs))))) {
        None
    } else {
        xa_air_ra_sim_no_mem2mem(tail(movs))
    }
}

/// End-to-end oracle testing `xa-air-ra-resolve-parcopy` for error-free, mem-to-mem-free semantic equivalence.
pub fn xa_air_ra_sim_parcopy_check_p(copies: Val, tmp_reg: Val) -> Val {
    let movs = xa_air_ra_resolve_parcopy(copies, tmp_reg);
    if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        None
    } else {
        let init_env = xa_air_ra_sim_init_env(copies, HashMap::new());
        let end_env = xa_air_ra_sim_parcopy_apply(movs, init_env);
        if al_truthy(xa_air_ra_sim_no_mem2mem(movs)) {
            xa_air_ra_sim_verify_copies(copies, init_env, end_env)
        } else {
            None
        }
    }
}

/// Test helper retrieving the scrub-location list at a given `h.arena.exit` position from a scrub plan.
pub fn xa_air_ra_find_scrub_entry(ae_pos: Val, plan: Val) -> Val {
    if plan.is_none() {
        None
    } else if (nth(0, head(plan)) == ae_pos) {
        nth(1, head(plan))
    } else {
        xa_air_ra_find_scrub_entry(ae_pos, tail(plan))
    }
}

/// Test helper checking whether an allocation's move list contains at least one move of a given kind.
pub fn xa_air_ra_has_move_kind_p(moves: Val, kind: Val) -> Val {
    if moves.is_none() {
        None
    } else if al_eq(nth(2, head(moves)), kind) {
        true
    } else {
        xa_air_ra_has_move_kind_p(tail(moves), kind)
    }
}

/// Self-test: the chain links c1..cN (l.i64.to.ptr / l.ptr.to.i64 alternately, each copying the previous) from `i`.
pub fn xa_air_ra_chain_insts(i: Val, n: Val, acc: Val) -> Val {
    if (i > n) {
        acc
    } else {
        xa_air_ra_chain_insts(al_wrap((i + 1)), n, concat(acc, concat("(= (c", concat(i.to_string(), concat((if ((i & 1) == 1) { " ptr) (l.i64.to.ptr " } else { " i64) (l.ptr.to.i64 " }), concat((if (i == 1) { "x" } else { concat("c", (al_wrap((i - 1))).to_string()) }), ")) "))))))
    }
}

/// Self-test: AIR source of a function chaining `n` pure re-typing copies of its parameter `x`, with `x` and the last
/// link both live at the end (every link overlaps `x`, so copy classes decide whether a link may share its register).
pub fn xa_air_ra_chain_src(n: Val) -> Val {
    concat("(func copy_chain ((x i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((x i64)) ", concat(xa_air_ra_chain_insts(1, n, ""), concat(if ((n & 1) == 0) {
        concat("(= (s i64) (l.add x c", concat(n.to_string(), ")) "))
    } else {
        concat("(= (r i64) (l.load (type i64) c", concat(n.to_string(), " (i 0))) (= (s i64) (l.add x r)) "))
    }, "(ret s)))")))
}

/// Self-test: true when every interval's copy class (allocator) equals the checker's class of its vreg.
pub fn xa_air_ra_chain_cls_agree_p(ivs: Val, ccm: Val) -> Val {
    if ivs.is_none() {
        true
    } else if (xa_air_ra_iv_class(head(ivs)) == xa_air_ra_chk_cls(head(ivs)[0], ccm)) {
        xa_air_ra_chain_cls_agree_p(tail(ivs), ccm)
    } else {
        None
    }
}

/// Self-test: a copy chain of `n` links allocates and passes the post-RA check on `target` (full and fast allocators),
/// and the allocator's copy classes equal the checker's (both stop a chain at 64 hops).
pub fn xa_air_ra_chain_check(n: Val, target: Val) -> Val {
    let fn_ = tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_air_ra_chain_src(n)))));
    let mfn = xa_air_ra_from_air_fn(fn_, target);
    let res = xa_air_ra_allocate(mfn, target);
    let fast = xa_air_ra_allocate_fast(mfn, target);
    if al_truthy(nth(0, xa_air_ra_check_result(mfn, target, res))) {
        if al_truthy(nth(0, xa_air_ra_check_result(mfn, target, fast))) {
            xa_air_ra_chain_cls_agree_p(xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(res)), xa_air_ra_chk_cc_roots(mfn, xa_air_ra_res_order(res)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Reuses a spill home for disjoint intervals but not for a touching interval; traced and raw homes never alias.
pub fn xa_air_ra_spill_homes_test() -> Val {
    let gc0 = vec![0, "val", 0, 2];
    let raw0 = vec![1, "i64", 1, 2];
    let gc1 = vec![2, "val", 2, 4];
    let gc2 = vec![3, "val", 3, 4];
    let simd0 = vec![4, "simd", 3, 4];
    let st = vec![HashMap::new(), None, vec![gc1, simd0, gc2, raw0, gc0], None, 0];
    let homes = xa_air_ra_lx_spill_homes(st, true);
    let locs = homes[0];
    (
        (homes[1] == 2) &&
        (
            (homes[2] == 1) &&
            (
                (homes[3].get(0) == 16) &&
                (
                    (locs.get(0) == locs.get(3)) &&
                    (
                        (!(locs.get(0) == locs.get(2))) &&
                        ((locs.get(1) == locs.get(4)) && (!(locs.get(0) == locs.get(1))))
                    )
                )
            )
        )
    )
}

/// Builds a synthetic `nv`-vreg 3-block diamond/loop MIR function to verify multi-word bitmask liveness equals general.
pub fn xa_air_ra_mk_liv_test_vregs(i: Val, nv: Val, acc: Val) -> Val {
    if (i >= nv) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_ra_mk_liv_test_vregs(al_wrap((i + 1)), nv, cons(xa_air_ra_mk_vreg(i, concat("v", i.to_string()), "i64"), acc))
    }
}

/// Verifies `xa-air-ra-liveness` matches `xa-air-ra-liveness-general` identically for `nv` vregs (covering 120- and 240-bit paths).
pub fn xa_air_ra_liv_multi_ok_p(nv: Val) -> Val {
    let hi = al_wrap((nv - 1));
    let mid = al_wrap(al_div(nv, 2));
    let b0 = xa_air_ra_mk_mblk(0, "entry", None, vec![0], xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_minst("l.add", vec![xa_air_ra_mk_use(0, sym("any"))], vec![xa_air_ra_mk_def(mid, sym("any"))], None, 0),
            xa_air_ra_mk_minst("br", vec![xa_air_ra_mk_use(mid, sym("any"))], None, None, 0)
        ]
    ), vec![1, 2], None);
    let b1 = xa_air_ra_mk_mblk(1, "loop", None, vec![1], xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_minst("l.add", vec![xa_air_ra_mk_use(1, sym("any")), xa_air_ra_mk_use(mid, sym("any"))], vec![xa_air_ra_mk_def(hi, sym("any"))], None, 0),
            xa_air_ra_mk_minst("br", vec![xa_air_ra_mk_use(hi, sym("any"))], None, None, 0)
        ]
    ), vec![1, 2], vec![vec![1, vec![cons(1, hi)]]]);
    let b2 = xa_air_ra_mk_mblk(2, "done", None, None, xa_air_list_to_vec(vec![xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(hi, sym("any"))], None, None, 0)]), None, None);
    let mfn = xa_air_ra_mk_mfn("liv_multi", xa_air_ra_mk_liv_test_vregs(0, nv, None), vec![b0, b1, b2], None, None, None);
    let ord = vec![0, 1, 2];
    let lbm = xa_air_ra_liveness(mfn, ord, 0);
    let lgn = xa_air_ra_liveness_general(mfn, ord, 0);
    ((nth(0, lbm) == nth(0, lgn)) && (nth(1, lbm) == nth(1, lgn)))
}

/// A clobber-only point inside a range is still interesting even when it clobbers only a reserved register.
pub fn xa_air_ra_compact_crossing_test(target: Val) -> Val {
    let clobs = vec![cons(2, xa_air_ra_tgt_reserved(target))];
    let xpc = xa_air_ra_xp_context(None, None, clobs, None);
    let xq = xa_air_ra_xq_context(xpc, xa_air_ra_build_clob_map(target, None, None, clobs), target, 4);
    let next = xq[5];
    let kinds = xq[2];
    let masks = xq[3];
    (
        (xa_air_ra_xq_ranges(vec![cons(0, 4)], next, kinds, masks, 0, 0) == cons(8, 0)) &&
        (xa_air_ra_xq_ranges(vec![cons(2, 4)], next, kinds, masks, 0, 0)).is_none()
    )
}

/// The `(ae-pos res-vids closing-rid)` descriptor of the arena exit that closes region `rid`, for self-tests.
pub fn xa_air_ra_ae_with_rid(aes: Val, rid: Val) -> Val {
    if aes.is_none() {
        None
    } else if (nth(2, head(aes)) == rid) {
        head(aes)
    } else {
        xa_air_ra_ae_with_rid(tail(aes), rid)
    }
}

/// True when the scrub plan of arena exit `ae` covers the allocated location of every vreg id in `vids`, which is
/// how a self-test asserts that a dead arena-born root is actually zeroed before the region is rewound.
pub fn xa_air_ra_ae_scrubs_p(res: Val, ae: Val, vids: Val) -> Val {
    let entry = xa_air_ra_chk_ae_find(nth(0, ae), xa_air_ra_res_scrub_plan(res));
    if entry.is_none() {
        None
    } else {
        xa_air_ra_ae_scrubs_locs_p(xa_air_ra_res_loc_map(res), nth(1, entry), vids)
    }
}

/// Tail-recursive membership half of the arena-exit scrub assertion over a vreg id list.
pub fn xa_air_ra_ae_scrubs_locs_p(loc_map: Val, locs: Val, vids: Val) -> Val {
    if vids.is_none() {
        true
    } else if loc_map.get(head(vids)).is_none() {
        None
    } else if (!(al_truthy(xa_air_ra_in_list_p(loc_map.get(head(vids)), locs)))) {
        None
    } else {
        xa_air_ra_ae_scrubs_locs_p(loc_map, locs, tail(vids))
    }
}

/// The cold handler block `hnd` (id `bid`) of the arena-edge fixtures, jumping to block `succ`.
pub fn xa_air_ra_arena_edge_hnd(bid: Val, succ: Val) -> Val {
    xa_air_ra_mk_mblk_h(bid, "hnd", true, true, None, vec![xa_air_ra_mk_minst("jump", None, None, None, 0)], vec![succ], None)
}

/// The returning exit block (id `bid`) of the arena-edge fixtures.
pub fn xa_air_ra_arena_edge_ret(bid: Val) -> Val {
    xa_air_ra_mk_mblk(bid, "exit", None, None, vec![xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None)
}

/// An arena-edge fixture `(mfn . blamed-block)` over `blocks`, with two spare val vregs.
pub fn xa_air_ra_arena_edge_mfn(nm: Val, blocks: Val, blame: Val) -> Val {
    cons(
        xa_air_ra_mk_mfn(nm, xa_air_list_to_vec(vec![xa_air_ra_mk_vreg(0, "ev0", "val"), xa_air_ra_mk_vreg(1, "ev1", "val")]), xa_air_list_to_vec(blocks), true, true, None),
        blame
    )
}

/// Hand-built MIR functions probing which edges into a snapshot-seeded handler `hnd` the region checks compare, as
/// `(mfn . blamed-block)` (nil: accepted); each block lists its normal successors, the rest of its successors being
/// abnormal catch edges. `"diamond"` and `"loop"` jump into `hnd` normally (one arm, one back edge) after its frame
/// closed, `"open"` jumps in from inside the frame from a block with no call, `"reenter"` unwinds to `hnd` and then
/// jumps there after closing the frame and opening a region, `"unreached"` merges two stacks into a handler only an
/// unreachable `h.catch.enter` names, and `"m3"` / `"m4"` jump into `hnd` from inside its own open frame after
/// opening a region (with and without a call). Accepted: `"closed"` unwinds from a block that closes the frame with
/// the handler's stack restored, `"m1"` opens a region around the whole frame in one block, and `"m2"` opens a region
/// after closing the frame, so each unwind edge's block exit stack differs from the handler's snapshot.
pub fn xa_air_ra_arena_edge_fixture(which: Val) -> Val {
    let ce = xa_air_ra_mk_minst("h.catch.enter", None, None, None, 65);
    let cx = xa_air_ra_mk_minst("h.catch.exit", None, None, None, 129);
    let ae = xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16);
    let ax = xa_air_ra_mk_minst("h.arena.exit", None, None, None, 33);
    let call = xa_air_ra_mk_minst("call", None, None, None, 3);
    let jmp = xa_air_ra_mk_minst("jump", None, None, None, 0);
    let br = xa_air_ra_mk_minst("br", None, None, None, 0);
    if (which == "diamond") {
        xa_air_ra_arena_edge_mfn("arena_edge_diamond", vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, vec![ce, call, cx, br], vec![1, 2, 3], vec![1, 2], None, vec![cons(0, 3)]),
            xa_air_ra_mk_mblk(1, "left", None, None, vec![ae, jmp], vec![3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, vec![jmp], vec![4], None),
            xa_air_ra_arena_edge_hnd(3, 4),
            xa_air_ra_arena_edge_ret(4)
        ], 3)
    } else if (which == "loop") {
        xa_air_ra_arena_edge_mfn("arena_edge_loop", vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, vec![ce, call, cx, jmp], vec![1, 2], vec![2], None, vec![cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_mk_mblk(2, "body", None, None, vec![ae, call, br], vec![1, 3], None),
            xa_air_ra_arena_edge_ret(3)
        ], 1)
    } else if (which == "open") {
        xa_air_ra_arena_edge_mfn("arena_edge_open", vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, vec![ce, br], vec![1, 2, 3], vec![1, 2], None, vec![cons(0, 3)]),
            xa_air_ra_mk_mblk(1, "left", None, None, vec![ae, jmp], vec![3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, vec![cx, jmp], vec![4], None),
            xa_air_ra_arena_edge_hnd(3, 4),
            xa_air_ra_arena_edge_ret(4)
        ], 3)
    } else if (which == "reenter") {
        xa_air_ra_arena_edge_mfn("arena_edge_reenter", vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, vec![ce, call, cx, ae, jmp], vec![1], vec![1], None, vec![cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_arena_edge_ret(2)
        ], 1)
    } else if (which == "unreached") {
        xa_air_ra_arena_edge_mfn("arena_edge_unreached", vec![
            xa_air_ra_mk_mblk(0, "entry", None, None, vec![br], vec![1, 2], None),
            xa_air_ra_mk_mblk(1, "left", None, None, vec![ae, jmp], vec![3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, vec![jmp], vec![3], None),
            xa_air_ra_mk_mblk_h(3, "hnd", true, true, None, vec![xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None),
            xa_air_ra_mk_mblk_hn(4, "dead", None, None, None, vec![ce, jmp], vec![3], vec![3], None, vec![cons(0, 3)])
        ], 3)
    } else if (which == "m3") {
        xa_air_ra_arena_edge_mfn("arena_edge_m3", vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, vec![ce, ae, call, jmp], vec![1], vec![1], None, vec![cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_arena_edge_ret(2)
        ], 1)
    } else if (which == "m4") {
        xa_air_ra_arena_edge_mfn("arena_edge_m4", vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, vec![ce, ae, jmp], vec![1], vec![1], None, vec![cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_arena_edge_ret(2)
        ], 1)
    } else if (which == "m1") {
        xa_air_ra_arena_edge_mfn("arena_edge_m1", vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, vec![ae, ce, call, cx, ax, jmp], vec![1, 2], vec![2], None, vec![cons(1, 1)]),
            xa_air_ra_mk_mblk_h(1, "hnd", true, true, None, vec![ax, jmp], vec![2], None),
            xa_air_ra_arena_edge_ret(2)
        ], None)
    } else if (which == "m2") {
        xa_air_ra_arena_edge_mfn("arena_edge_m2", vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, vec![ce, call, cx, ae, jmp], vec![1, 2], vec![2], None, vec![cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 3),
            xa_air_ra_mk_mblk(2, "b1", None, None, vec![ax, jmp], vec![3], None),
            xa_air_ra_arena_edge_ret(3)
        ], None)
    } else {
        xa_air_ra_arena_edge_mfn("arena_edge_closed", vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, vec![
                ce,
                ae,
                xa_air_ra_mk_minst("call", None, vec![xa_air_ra_mk_def(0, sym("any"))], None, 3),
                xa_air_ra_mk_minst("h.arena.exit", vec![xa_air_ra_mk_use(0, sym("any"))], vec![xa_air_ra_mk_def(1, sym("any"))], None, 33),
                cx,
                jmp
            ], vec![1, 2], vec![2], None, vec![cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_mk_mblk(2, "join", None, None, vec![xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None)
        ], None)
    }
}

/// AIR source of arena-edge shape `which` (`"m1"` .. `"m4"` of xa-air-ra-arena-edge-fixture, and `"m5"`: a block
/// inside the handler's open frame, with no catch edge of its own, opening a region and jumping into the handler) for
/// the AIR-to-MIR bridge and the backend MIR builders, which derive each block's exact normal successors themselves.
pub fn xa_air_ra_arena_edge_air(which: Val) -> Val {
    let hd = "(func f ((x val)) -> (val) (attrs (effects alloc move hp trap) (caps)) (block entry ((x val)) ";
    let tl = " (block hnd () (attrs handler) (jump join)) (block join () (ret x)))";
    if (which == "m1") {
        concat(hd, "(h.arena.enter) (h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit)", " (= (z val) (h.arena.exit y)) (jump join))", " (block hnd () (attrs handler) (= (w val) (h.arena.exit x)) (jump join)) (block join () (ret x)))")
    } else if (which == "m2") {
        concat(hd, "(h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit) (h.arena.enter) (jump b1))", " (block b1 () (= (z val) (h.arena.exit x)) (jump join))", tl)
    } else if (which == "m3") {
        concat(hd, "(h.catch.enter (blk hnd)) (h.arena.enter) (= (y val) (call.clo x)) (jump hnd))", tl)
    } else if (which == "m5") {
        concat(hd, "(h.catch.enter (blk hnd)) (jump b1)) (block b1 () (h.arena.enter) (jump hnd))", tl)
    } else {
        concat(hd, "(h.catch.enter (blk hnd)) (h.arena.enter) (jump hnd))", tl)
    }
}

/// Allocates fixture `which` of xa-air-ra-arena-edge-fixture (prefix `fast-`: the fast allocator, `a64-`: AArch64,
/// `air-`: the AIR form of xa-air-ra-arena-edge-air through the AIR-to-MIR bridge, else linear scan for x86-64) and
/// returns the post-RA checker's `(ok-p errs)`; a fixture whose regions disagree raises the allocator's ambiguous
/// arena-CFG refusal instead, which a regression test observes through `--call`.
pub fn xa_air_ra_arena_edge_refusal(which: Val) -> Val {
    let fast_p = (if (which.len() > 5) { string_eq_at(which, 0, "fast-") } else { None });
    let a64_p = (if (which.len() > 4) { string_eq_at(which, 0, "a64-") } else { None });
    let n0 = (if al_truthy(fast_p) { (&which[5..which.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { (if al_truthy(a64_p) { (&which[4..which.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { which }) });
    let air_p = (if (n0.len() > 4) { string_eq_at(n0, 0, "air-") } else { None });
    let name = if al_truthy(air_p) {
        (&n0[4..n0.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        n0
    };
    let tgt = (if al_truthy(a64_p) { xa_air_ra_target_a64() } else { xa_air_ra_target_x64() });
    let mfn = if al_truthy(air_p) {
        xa_air_ra_from_air_fn(tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_air_ra_arena_edge_air(name))))), tgt)
    } else {
        head(xa_air_ra_arena_edge_fixture(name))
    };
    let res = if al_truthy(fast_p) {
        xa_air_ra_allocate_fast(mfn, tgt)
    } else {
        xa_air_ra_allocate(mfn, tgt)
    };
    xa_air_ra_check_result(mfn, tgt, res)
}

/// The block the region probe blames for AIR arena-edge shape `which` (xa-air-ra-arena-edge-air) built by the
/// AIR-to-MIR bridge for `target`, or nil when every edge agrees on its target's region stack.
pub fn xa_air_ra_arena_edge_air_blame(which: Val, target: Val) -> Val {
    nth(
        2,
        xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(xa_air_ra_from_air_fn(tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_air_ra_arena_edge_air(which))))), target)))
    )
}

/// True when the region probe blames fixture `which`'s handler and the post-RA checker reports that ambiguity as an
/// ordinary error; the allocator raises on the probe's verdict (xa-air-ra-compute-arena-cfg).
pub fn xa_air_ra_arena_edge_refused_p(which: Val, target: Val) -> Val {
    let fx = xa_air_ra_arena_edge_fixture(which);
    let chk = xa_air_ra_check_result(head(fx), target, None);
    (
        (!tail(fx).is_none()) &&
        (
            (nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(head(fx)))) == tail(fx)) &&
            (
                (nth(0, chk)).is_none() &&
                (nth(1, chk) == vec![concat("arena-cfg ambiguous region stack at block ", tail(fx).to_string())])
            )
        )
    )
}

/// Self-test suite verifying arena-CFG conflict detection (unreachable catch-enter, normal edge to snapshotted
/// handler in both BFS orders, same-block catch+branch into handler, exact target block reporting) and post-`h.catch.exit`
/// arena-exit root scrubbing across x86-64 and AArch64 (both full and fast allocators).
pub fn xa_air_ra_arena_audit_tests(tx64: Val, ta64: Val) -> Val {
    let vregs = xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_vreg(0, "av0", "val"),
            xa_air_ra_mk_vreg(1, "av1", "val"),
            xa_air_ra_mk_vreg(2, "av2", "val"),
            xa_air_ra_mk_vreg(3, "av3", "val")
        ]
    );
    let m_dead_ce = xa_air_ra_mk_mfn("audit_dead_ce", vregs, xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_mblk(0, "entry", None, None, vec![xa_air_ra_mk_minst("br", None, None, None, 0)], vec![1, 2], None),
            xa_air_ra_mk_mblk(1, "left", None, None, vec![
                xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                xa_air_ra_mk_minst("jump", None, None, None, 0)
            ], vec![3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, vec![
                xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                xa_air_ra_mk_minst("jump", None, None, None, 0)
            ], vec![3], None),
            xa_air_ra_mk_mblk_h(3, "hjoin", None, true, None, vec![
                xa_air_ra_mk_minst("h.arena.exit", vec![xa_air_ra_mk_use(0, sym("any"))], vec![xa_air_ra_mk_def(1, sym("any"))], None, 33),
                xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(1, sym("any"))], None, None, 0)
            ], None, None),
            xa_air_ra_mk_mblk_hn(4, "dead_ce", None, None, None, vec![
                xa_air_ra_mk_minst("h.catch.enter", None, None, None, 64),
                xa_air_ra_mk_minst("ret", None, None, None, 0)
            ], vec![3], None, None, vec![cons(0, 3)])
        ]
    ), true, true, None);
    let dead_ce_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_dead_ce)));
    let b_ce = xa_air_ra_mk_mblk_hn(1, "ce_blk", None, None, None, vec![
        xa_air_ra_mk_minst("h.catch.enter", None, None, None, 64),
        xa_air_ra_mk_minst("call", None, vec![xa_air_ra_mk_def(0, sym("any"))], None, 3),
        xa_air_ra_mk_minst("h.catch.exit", None, None, None, 128),
        xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(0, sym("any"))], None, None, 0)
    ], vec![3], None, None, vec![cons(0, 3)]);
    let b_bad = xa_air_ra_mk_mblk(2, "bad_norm", None, None, vec![
        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
        xa_air_ra_mk_minst("jump", None, None, None, 0)
    ], vec![3], None);
    let b_hnd = xa_air_ra_mk_mblk_h(3, "hblk", None, true, None, vec![xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None);
    let m_ord12 = xa_air_ra_mk_mfn("audit_ord12", vregs, xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_mblk(0, "entry", None, None, vec![xa_air_ra_mk_minst("br", None, None, None, 0)], vec![1, 2], None),
            b_ce,
            b_bad,
            b_hnd
        ]
    ), true, true, None);
    let m_ord21 = xa_air_ra_mk_mfn("audit_ord21", vregs, xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_mblk(0, "entry", None, None, vec![xa_air_ra_mk_minst("br", None, None, None, 0)], vec![2, 1], None),
            b_ce,
            b_bad,
            b_hnd
        ]
    ), true, true, None);
    let ord12_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_ord12)));
    let ord21_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_ord21)));
    let air_norm = "(func audit_inner_norm ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (h.catch.enter (blk hblk))\n                        (h.arena.enter)\n                        (br c nout hblk))\n                      (block nout ()\n                        (= x (h.const (i 1)))\n                        (= ev (h.arena.exit x))\n                        (h.catch.exit)\n                        (ret ev))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 2)))\n                        (ret r)))";
    let air_jump = "(func audit_jump_to_h ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (br c ce_blk bad_jmp))\n                      (block ce_blk ()\n                        (h.catch.enter (blk hblk))\n                        (= x (h.const (i 1)))\n                        (h.catch.exit)\n                        (ret x))\n                      (block bad_jmp ()\n                        (h.arena.enter)\n                        (= y (h.const (i 2)))\n                        (jump hblk))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 3)))\n                        (ret r)))";
    let m_norm = xa_air_ra_from_air_fn(tail(xa_air_parse_func(head(xa_std_parse_lisp(air_norm)))), tx64);
    let m_jump = xa_air_ra_from_air_fn(tail(xa_air_parse_func(head(xa_std_parse_lisp(air_jump)))), tx64);
    let norm_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_norm)));
    let jump_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_jump)));
    let chk_norm = xa_air_ra_check_result(m_norm, tx64, None);
    let chk_jump = xa_air_ra_check_result(m_jump, tx64, None);
    let air_ce_ae = "(func audit_ce_then_ae ((x val)) -> (val)\n                       (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                       (block entry ((x val))\n                         (h.arena.enter)\n                         (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p0 (i 8) x)\n                         (l.store (type val) p0 (i 16) x)\n                         (= (v0 val) (l.tag p0 (i 1)))\n                         (h.catch.enter (blk hblk))\n                         (= (v1 val) (call.clo x v0))\n                         (h.catch.exit)\n                         (= (v2 val) (h.arena.exit v1))\n                         (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p3 (i 8) v2)\n                         (l.store (type val) p3 (i 16) v2)\n                         (= (v3 val) (l.tag p3 (i 1)))\n                         (ret v3))\n                       (block hblk () (attrs handler)\n                         (= (pr ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) pr (i 8) v0)\n                         (l.store (type val) pr (i 16) v0)\n                         (= (r0 val) (l.tag pr (i 1)))\n                         (= (r1 val) (h.arena.exit r0))\n                         (ret r1)))";
    let af_ca = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_ce_ae))));
    let mx_ca = xa_air_ra_from_air_fn(af_ca, tx64);
    let ma_ca = xa_air_ra_from_air_fn(af_ca, ta64);
    let rx_f = xa_air_ra_allocate(mx_ca, tx64);
    let rx_q = xa_air_ra_allocate_fast(mx_ca, tx64);
    let ra_f = xa_air_ra_allocate(ma_ca, ta64);
    let ra_q = xa_air_ra_allocate_fast(ma_ca, ta64);
    let aex_f = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(rx_f)));
    let aex_q = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(rx_q)));
    let aea_f = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(ra_f)));
    let aea_q = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(ra_q)));
    let sp0 = xa_air_ra_res_scrub_plan(rx_f);
    let bad_sp = cons(vec![nth(0, head(sp0)), None], tail(sp0));
    let bad_rx = vec![
        sym("ra-result"),
        sym("full"),
        "x86-64",
        xa_air_ra_res_loc_map(rx_f),
        xa_air_ra_res_loc_vec(rx_f),
        xa_air_ra_res_counted_p(rx_f),
        xa_air_ra_res_n_gc_slots(rx_f),
        xa_air_ra_res_saved_roots(rx_f),
        xa_air_ra_res_saved_rawsave(rx_f),
        xa_air_ra_res_saved_fpsave(rx_f),
        xa_air_ra_res_raw_bytes(rx_f),
        xa_air_ra_res_total_frame_bytes(rx_f),
        bad_sp,
        xa_air_ra_res_parcopies(rx_f),
        xa_air_ra_res_moves(rx_f),
        xa_air_ra_res_order(rx_f),
        xa_air_ra_res_ivinfo(rx_f),
        xa_air_ra_res_save_plan(rx_f)
    ];
    if (dead_ce_bid == 3) {
        if (ord12_bid == 3) {
            if (ord21_bid == 3) {
                if (norm_bid == 2) {
                    if (jump_bid == 3) {
                        if (nth(0, chk_norm)).is_none() {
                            if (nth(0, chk_jump)).is_none() {
                                if al_truthy(head(xa_air_verify_fn(af_ca, None, HashMap::new()))) {
                                    if al_truthy(nth(0, xa_air_ra_check_result(mx_ca, tx64, rx_f))) {
                                        if al_truthy(nth(0, xa_air_ra_check_result(mx_ca, tx64, rx_q))) {
                                            if al_truthy(nth(0, xa_air_ra_check_result(ma_ca, ta64, ra_f))) {
                                                if al_truthy(nth(0, xa_air_ra_check_result(ma_ca, ta64, ra_q))) {
                                                    if (nth(0, xa_air_ra_check_result(mx_ca, tx64, bad_rx))).is_none() {
                                                        if al_truthy(xa_air_ra_ae_scrubs_p(rx_f, aex_f, vec![2, 3])) {
                                                            if al_truthy(xa_air_ra_ae_scrubs_p(rx_q, aex_q, vec![2, 3])) {
                                                                if al_truthy(xa_air_ra_ae_scrubs_p(ra_f, aea_f, vec![2, 3])) {
                                                                    xa_air_ra_ae_scrubs_p(ra_q, aea_q, vec![2, 3])
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, copy chains, and 100-block stress.
pub fn xa_air_ra_bench_suite() -> Val {
    let tx64 = xa_air_ra_target_x64();
    let ta64 = xa_air_ra_target_a64();
    let pc1 = xa_air_ra_sim_parcopy_check_p(vec![cons("rax", "rbx"), cons("rbx", "rax"), cons("rcx", "rax"), cons("rdx", "rdx")], "r11");
    let pc2 = xa_air_ra_sim_parcopy_check_p(vec![
        cons("x0", "x1"),
        cons("x1", "x2"),
        cons("x2", "x0"),
        cons(vec![sym("gc-slot"), 0], vec![sym("gc-slot"), 1]),
        cons(vec![sym("gc-slot"), 1], vec![sym("gc-slot"), 0])
    ], "x16");
    let pc3 = xa_air_ra_sim_parcopy_check_p(vec![
        cons(vec![sym("gc-slot"), 0], vec![sym("gc-slot"), 1]),
        cons(vec![sym("gc-slot"), 1], vec![sym("gc-slot"), 0]),
        cons("xmm0", "xmm1"),
        cons("xmm1", "xmm0"),
        cons(vec![sym("simd-slot"), 0], vec![sym("simd-slot"), 1]),
        cons(vec![sym("simd-slot"), 1], vec![sym("simd-slot"), 0])
    ], "r11");
    let pc_a64_simd_fp_movs = xa_air_ra_resolve_parcopy(vec![cons(vec![sym("simd-slot"), 0], "d0"), cons("d0", "d1")], "x16");
    let pc_a64_simd_fp_ok = if (pc_a64_simd_fp_movs == vec![vec![sym("mov"), vec![sym("simd-slot"), 0], "d0"], vec![sym("mov"), "d0", "d1"]]) {
        if al_truthy(xa_air_ra_sim_parcopy_check_p(vec![cons(vec![sym("simd-slot"), 0], "d0"), cons("d0", "d1"), cons("d1", "d0")], "x16")) {
            if al_truthy(xa_air_ra_sim_parcopy_check_p(vec![cons("d0", vec![sym("raw-slot"), 0]), cons(vec![sym("raw-slot"), 0], vec![sym("raw-slot"), 1])], "x16")) {
                (xa_air_ra_resolve_parcopy(vec![cons(vec![sym("simd-slot"), 0], "xmm0"), cons("xmm0", "xmm1")], "r11") == vec![vec![sym("mov"), vec![sym("simd-slot"), 0], "xmm0"], vec![sym("mov"), "xmm0", "xmm1"]])
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let pc_err_tmp = al_eq(head(xa_air_ra_resolve_parcopy(vec![cons("rax", "r11")], "r11")), sym("err"));
    let pc_err_dup = al_eq(head(xa_air_ra_resolve_parcopy(vec![cons("rax", "rbx"), cons("rax", "rcx")], "r11")), sym("err"));
    let air_src = "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))";
    let air_fn = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_src))));
    let mfn_x64 = xa_air_ra_from_air_fn(air_fn, tx64);
    let mfn_a64 = xa_air_ra_from_air_fn(air_fn, ta64);
    let b_air_x64 = xa_air_ra_bench_run(mfn_x64, tx64);
    let b_air_a64 = xa_air_ra_bench_run(mfn_a64, ta64);
    let avregs = xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_vreg(0, "v_outer", "val"),
            xa_air_ra_mk_vreg(1, "v_a1", "val"),
            xa_air_ra_mk_vreg(2, "v_a2_cold", "val"),
            xa_air_ra_mk_vreg(3, "v_res2", "val"),
            xa_air_ra_mk_vreg(4, "v_res1", "val")
        ]
    );
    let ab0 = xa_air_ra_mk_mblk(0, "entry", None, vec![0], vec![
        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
        xa_air_ra_mk_minst("h.cons", vec![xa_air_ra_mk_use(0, sym("any"))], vec![xa_air_ra_mk_def(1, sym("any"))], None, 1),
        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
        xa_air_ra_mk_minst("br", vec![xa_air_ra_mk_use(1, sym("any"))], None, None, 0)
    ], vec![2, 1], None);
    let ab1 = xa_air_ra_mk_mblk(1, "inner_cold", true, None, vec![
        xa_air_ra_mk_minst("h.cons", vec![xa_air_ra_mk_use(1, sym("any"))], vec![xa_air_ra_mk_def(2, sym("any"))], None, 1),
        xa_air_ra_mk_minst("call", None, None, None, 3),
        xa_air_ra_mk_minst("h.car", vec![xa_air_ra_mk_use(2, sym("any"))], None, None, 0),
        xa_air_ra_mk_minst("jump", None, None, None, 0)
    ], vec![2], None);
    let ab2 = xa_air_ra_mk_mblk(2, "exits", None, None, vec![
        xa_air_ra_mk_minst("h.arena.exit", vec![xa_air_ra_mk_use(1, sym("any"))], vec![xa_air_ra_mk_def(3, sym("any"))], None, 33),
        xa_air_ra_mk_minst("h.arena.exit", vec![xa_air_ra_mk_use(3, sym("any"))], vec![xa_air_ra_mk_def(4, sym("any"))], None, 33),
        xa_air_ra_mk_minst("h.cons", vec![xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(4, sym("any"))], vec![xa_air_ra_mk_def(4, sym("any"))], None, 1),
        xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(4, sym("any"))], None, None, 0)
    ], None, None);
    let amfn = xa_air_ra_mk_mfn("nested_arena_cold", avregs, xa_air_list_to_vec(vec![ab0, ab1, ab2]), true, None, None);
    let ar_x64 = xa_air_ra_allocate(amfn, tx64);
    let ac_x64 = xa_air_ra_check_result(amfn, tx64, ar_x64);
    let ar_fast = xa_air_ra_allocate_fast(amfn, tx64);
    let ac_fast = xa_air_ra_check_result(amfn, tx64, ar_fast);
    let v2_loc = xa_air_ra_res_loc_map(ar_x64).get(2);
    let v0_loc = xa_air_ra_res_loc_map(ar_x64).get(0);
    let v1_loc = xa_air_ra_res_loc_map(ar_x64).get(1);
    let ae0_scrubs = nth(1, nth(0, xa_air_ra_res_scrub_plan(ar_x64)));
    let arena_nested_ok = if al_truthy(nth(0, ac_x64)) {
        if al_truthy(nth(0, ac_fast)) {
            if al_truthy(xa_air_ra_in_list_p(v2_loc, ae0_scrubs)) {
                (
                    (!(al_truthy(xa_air_ra_in_list_p(v0_loc, ae0_scrubs)))) &&
                    (!(al_truthy(xa_air_ra_in_list_p(v1_loc, ae0_scrubs))))
                )
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let hvregs = xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_vreg(0, "hv0", "val"),
            xa_air_ra_mk_vreg(1, "hv_in", "val"),
            xa_air_ra_mk_vreg(2, "hvd", "val"),
            xa_air_ra_mk_vreg(3, "hv_t", "val"),
            xa_air_ra_mk_vreg(4, "hv_h", "val"),
            xa_air_ra_mk_vreg(5, "hv_c", "val"),
            xa_air_ra_mk_vreg(6, "hv_e", "val")
        ]
    );
    let hb0_insts = vec![
        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
        xa_air_ra_mk_minst("call", None, vec![xa_air_ra_mk_def(0, sym("any"))], None, 3),
        xa_air_ra_mk_minst("h.catch.enter", None, None, None, 64),
        xa_air_ra_mk_minst("call", None, vec![xa_air_ra_mk_def(5, sym("any"))], None, 3),
        xa_air_ra_mk_minst("call", vec![xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(5, sym("any"))], vec![xa_air_ra_mk_def(1, sym("any"))], None, 3),
        xa_air_ra_mk_minst("br", vec![xa_air_ra_mk_use(1, sym("any"))], None, None, 0)
    ];
    let hb1 = xa_air_ra_mk_mblk_h(1, "hblk", None, true, vec![4], vec![
        xa_air_ra_mk_minst("call", None, vec![xa_air_ra_mk_def(2, sym("any"))], None, 3),
        xa_air_ra_mk_minst("call", vec![xa_air_ra_mk_use(4, sym("any"))], vec![xa_air_ra_mk_def(3, sym("any"))], None, 3),
        xa_air_ra_mk_minst("call", vec![xa_air_ra_mk_use(2, sym("any")), xa_air_ra_mk_use(3, sym("any"))], vec![xa_air_ra_mk_def(1, sym("any"))], None, 3),
        xa_air_ra_mk_minst("jump", vec![xa_air_ra_mk_use(1, sym("any"))], None, None, 0)
    ], vec![2], None);
    let hb2 = xa_air_ra_mk_mblk(2, "join", None, vec![1], vec![
        xa_air_ra_mk_minst("h.arena.exit", vec![xa_air_ra_mk_use(1, sym("any"))], vec![xa_air_ra_mk_def(6, sym("any"))], None, 33),
        xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(6, sym("any"))], None, None, 0)
    ], None, None);
    let hmfn_ce = xa_air_ra_mk_mfn("arena_handler_def_ce", hvregs, xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, hb0_insts, vec![1, 2], vec![2], None, vec![cons(2, 1)]),
            hb1,
            hb2
        ]
    ), true, true, None);
    let hmfn_no = xa_air_ra_mk_mfn("arena_handler_def_no_ce", hvregs, xa_air_list_to_vec(vec![xa_air_ra_mk_mblk_h(0, "entry", None, None, None, hb0_insts, vec![1, 2], None), hb1, hb2]), true, true, None);
    let hr_ce = xa_air_ra_allocate(hmfn_ce, tx64);
    let hr_no = xa_air_ra_allocate(hmfn_no, tx64);
    let hae_ce = xa_air_ra_ae_with_rid(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(hr_ce)), 1);
    let hae_no = xa_air_ra_ae_with_rid(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(hr_no)), 1);
    let arena_handler_ok = if al_truthy(nth(0, xa_air_ra_check_result(hmfn_ce, tx64, hr_ce))) {
        if al_truthy(nth(0, xa_air_ra_check_result(hmfn_no, tx64, hr_no))) {
            if (!hae_ce.is_none()) {
                if (!hae_no.is_none()) {
                    if al_truthy(xa_air_ra_ae_scrubs_p(hr_ce, hae_ce, vec![0, 2])) {
                        if al_truthy(xa_air_ra_ae_scrubs_p(hr_no, hae_no, vec![0, 2])) {
                            if (nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(hmfn_ce)))).is_none() {
                                if (nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(hmfn_no)))).is_none() {
                                    if (nth(
                                            2,
                                            xa_air_ra_arena_cfg_probe(xa_air_list_to_vec(
                                                vec![
                                                    xa_air_ra_mk_mblk(0, "entry", None, None, vec![xa_air_ra_mk_minst("br", None, None, None, 0)], vec![1, 2], None),
                                                    xa_air_ra_mk_mblk(1, "left", None, None, vec![
                                                        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                                                        xa_air_ra_mk_minst("jump", None, None, None, 0)
                                                    ], vec![3], None),
                                                    xa_air_ra_mk_mblk(2, "right", None, None, vec![
                                                        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                                                        xa_air_ra_mk_minst("jump", None, None, None, 0)
                                                    ], vec![3], None),
                                                    xa_air_ra_mk_mblk(3, "join", None, vec![1], vec![
                                                        xa_air_ra_mk_minst("h.arena.exit", vec![xa_air_ra_mk_use(1, sym("any"))], vec![xa_air_ra_mk_def(6, sym("any"))], None, 33),
                                                        xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(6, sym("any"))], None, None, 0)
                                                    ], None, None)
                                                ]
                                            ))
                                        ) == 3) {
                                        xa_air_ra_arena_audit_tests(tx64, ta64)
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let arena_edge_ok = if al_truthy(xa_air_ra_arena_edge_refused_p("diamond", tx64)) {
        if al_truthy(xa_air_ra_arena_edge_refused_p("loop", tx64)) {
            if al_truthy(xa_air_ra_arena_edge_refused_p("open", ta64)) {
                if al_truthy(xa_air_ra_arena_edge_refused_p("reenter", tx64)) {
                    if al_truthy(xa_air_ra_arena_edge_refused_p("unreached", ta64)) {
                        if al_truthy(xa_air_ra_arena_edge_refused_p("m3", tx64)) {
                            if al_truthy(xa_air_ra_arena_edge_refused_p("m4", ta64)) {
                                (
                                    (xa_air_ra_arena_edge_air_blame("m5", tx64) == 2) &&
                                    (
                                        (xa_air_ra_arena_edge_air_blame("m5", ta64) == 2) &&
                                        (
                                            (xa_air_ra_arena_edge_air_blame("m2", tx64)).is_none() &&
                                            (
                                                (xa_air_ra_arena_edge_refusal("closed") == vec![true, None]) &&
                                                (
                                                    (xa_air_ra_arena_edge_refusal("fast-closed") == vec![true, None]) &&
                                                    (
                                                        (xa_air_ra_arena_edge_refusal("a64-closed") == vec![true, None]) &&
                                                        (
                                                            (xa_air_ra_arena_edge_refusal("m1") == vec![true, None]) &&
                                                            (
                                                                (xa_air_ra_arena_edge_refusal("fast-m2") == vec![true, None]) &&
                                                                (
                                                                    (xa_air_ra_arena_edge_refusal("air-m1") == vec![true, None]) &&
                                                                    (xa_air_ra_arena_edge_refusal("a64-air-m2") == vec![true, None])
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let air_catch = "(func catch_test ((x val) (n i64)) -> (val)\n                       (attrs (effects alloc trap) (caps))\n                       (block entry ((x val) (n i64))\n                         (h.catch.enter (blk hblk))\n                         (= (sh i64) (l.shl (i 1) n))\n                         (= y (call.clo x sh))\n                         (h.catch.exit)\n                         (ret y))\n                       (block hblk () (attrs handler)\n                         (= r (h.cons x x))\n                         (ret r)))";
    let af_catch = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_catch))));
    let mc_x64 = xa_air_ra_from_air_fn(af_catch, tx64);
    let mc_a64 = xa_air_ra_from_air_fn(af_catch, ta64);
    let rc_x64 = xa_air_ra_allocate(mc_x64, tx64);
    let rc_a64 = xa_air_ra_allocate(mc_a64, ta64);
    let rc_fast = xa_air_ra_allocate_fast(mc_x64, tx64);
    let cc_x64 = xa_air_ra_check_result(mc_x64, tx64, rc_x64);
    let cc_a64 = xa_air_ra_check_result(mc_a64, ta64, rc_a64);
    let cc_fast = xa_air_ra_check_result(mc_x64, tx64, rc_fast);
    let catch_ok = if al_truthy(nth(0, cc_x64)) {
        if al_truthy(nth(0, cc_a64)) {
            if al_truthy(nth(0, cc_fast)) {
                if al_truthy(xa_air_ra_res_counted_p(rc_x64)) {
                    if (xa_list_len(xa_air_ra_res_saved_roots(rc_a64)) == 4) {
                        if (xa_list_len(xa_air_ra_res_saved_rawsave(rc_a64)) == 3) {
                            if (xa_list_len(xa_air_ra_res_saved_fpsave(rc_a64)) == 8) {
                                xa_air_ra_gc_slot_p(xa_air_ra_res_loc_map(rc_x64).get(0))
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let lvregs = xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_vreg(0, "a", "val"),
            xa_air_ra_mk_vreg(1, "b", "i64"),
            xa_air_ra_mk_vreg(2, "c", "f64")
        ]
    );
    let linsts = xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_minst("h.cons", vec![xa_air_ra_mk_use(0, sym("any"))], vec![xa_air_ra_mk_def(0, sym("any"))], None, 1),
            xa_air_ra_mk_minst("ret", vec![
                xa_air_ra_mk_use(0, sym("any")),
                xa_air_ra_mk_use(1, sym("any")),
                xa_air_ra_mk_use(2, sym("fp"))
            ], None, None, 0)
        ]
    );
    let raw_sp_mfn = xa_air_ra_mk_mfn("raw_across_sp", lvregs, xa_air_list_to_vec(vec![xa_air_ra_mk_mblk(0, "entry", None, vec![0, 1, 2], linsts, None, None)]), true, None, None);
    let rsp_x64 = xa_air_ra_allocate(raw_sp_mfn, tx64);
    let rsp_a64 = xa_air_ra_allocate(raw_sp_mfn, ta64);
    let raw_sp_ok = if al_truthy(nth(0, xa_air_ra_check_result(raw_sp_mfn, tx64, rsp_x64))) {
        if al_truthy(nth(0, xa_air_ra_check_result(raw_sp_mfn, ta64, rsp_a64))) {
            if al_truthy(xa_air_ra_raw_slot_p(xa_air_ra_res_loc_map(rsp_x64).get(1))) {
                xa_air_ra_raw_slot_p(xa_air_ra_res_loc_map(rsp_x64).get(2))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let unr_mfn = xa_air_ra_mk_mfn("unreach", xa_air_list_to_vec(vec![xa_air_ra_mk_vreg(0, "v0", "val")]), xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_mblk(0, "entry", None, vec![0], vec![xa_air_ra_mk_minst("jump", None, None, None, 0)], vec![2], None),
            xa_air_ra_mk_mblk(1, "dead", None, None, vec![xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None),
            xa_air_ra_mk_mblk(2, "exit", None, None, vec![xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(0, sym("any"))], None, None, 0)], None, None)
        ]
    ), None, None, None);
    let unr_ord = xa_air_ra_rpo_order(unr_mfn);
    let rpo_ok = (unr_ord == vec![0, 2, 1]);
    let r_x64 = xa_air_ra_allocate(mfn_x64, tx64);
    let bad_lm = map_put(xa_air_ra_res_loc_map(r_x64), 1, "rax");
    let bad_res = vec![
        sym("ra-result"),
        sym("full"),
        "x86-64",
        bad_lm,
        xa_air_ra_res_loc_vec(r_x64),
        true,
        xa_air_ra_res_n_gc_slots(r_x64),
        xa_air_ra_res_saved_roots(r_x64),
        None,
        None,
        xa_air_ra_res_raw_bytes(r_x64),
        xa_air_ra_res_total_frame_bytes(r_x64),
        xa_air_ra_res_scrub_plan(r_x64),
        xa_air_ra_res_parcopies(r_x64),
        xa_air_ra_res_moves(r_x64),
        xa_air_ra_res_order(r_x64),
        xa_air_ra_res_ivinfo(r_x64)
    ];
    let neg_chk = xa_air_ra_check_result(mfn_x64, tx64, bad_res);
    let air_alloca = "(func alloca_test ((n i64)) -> (i64)\n                        (attrs (effects sync) (caps))\n                        (block entry ((n i64))\n                          (= (b0 ptr) (l.alloca (i 24)))\n                          (= (b1 ptr) (l.alloca (i 8)))\n                          (= (a0 i64) (l.ptr.to.i64 b0))\n                          (l.icache.flush a0 n)\n                          (ret a0)))";
    let af_alloca = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_alloca))));
    let al_scan = xa_air_ra_scan_allocas(af_alloca);
    let al_tot = head(al_scan);
    let al_m = tail(al_scan);
    let ma_x64 = xa_air_ra_from_air_fn(af_alloca, tx64);
    let ma_a64 = xa_air_ra_from_air_fn(af_alloca, ta64);
    let ba_x64 = xa_air_ra_bench_run(ma_x64, tx64);
    let ba_a64 = xa_air_ra_bench_run(ma_a64, ta64);
    let alloca_ok = if (al_tot == 48) {
        if al_m.contains_key("b0") {
            if (al_m.get("b0") == 0) {
                if al_m.contains_key("b1") {
                    if (al_m.get("b1") == 32) {
                        if al_truthy(nth(0, ba_x64)) {
                            if al_truthy(nth(1, ba_x64)) {
                                (if al_truthy(nth(0, ba_a64)) { nth(1, ba_a64) } else { None })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let stress = xa_air_ra_gen_stress_mfn(100, 10);
    let b_stress_x64 = xa_air_ra_bench_run(stress, tx64);
    let b_stress_a64 = xa_air_ra_bench_run(stress, ta64);
    let air_tcall = "(func tcall_fast ((x i64) (y i64) (cond b1)) -> (i64)\n                       (attrs (effects) (caps))\n                       (block entry ((x i64) (y i64) (cond b1))\n                         (br cond slow fast))\n                       (block slow ()\n                         (tailcall \"rt_slow\" x))\n                       (block fast ()\n                         (= (s i64) (l.add x y))\n                         (ret s)))";
    let af_tc = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_tcall))));
    let mtc_x64 = xa_air_ra_from_air_fn(af_tc, tx64);
    let rtc_x64 = xa_air_ra_allocate(mtc_x64, tx64);
    let ctc_x64 = xa_air_ra_check_result(mtc_x64, tx64, rtc_x64);
    let tc_ord = xa_air_ra_res_order(rtc_x64);
    let tc_ivs = xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(rtc_x64));
    let tc_ok = if al_truthy(nth(0, ctc_x64)) {
        (
            (tc_ord == vec![0, 2, 1]) &&
            (
                xa_air_ra_ivinfo_calls(xa_air_ra_res_ivinfo(rtc_x64)).is_none() &&
                ((nth(1, tc_ivs))[5]).is_none()
            )
        )
    } else {
        None
    };
    let ng_vregs = xa_air_list_to_vec(vec![xa_air_ra_mk_vreg(0, "a", "i64"), xa_air_ra_mk_vreg(1, "b", "i64")]);
    let ng_insts = xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_minst("call.rt", vec![xa_air_ra_mk_use(0, vec![sym("fixed"), "rdi"])], vec![xa_air_ra_mk_def(0, vec![sym("fixed"), "rax"])], xa_air_ra_tgt_all_caller(tx64), 2),
            xa_air_ra_mk_minst("l.add", vec![xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("any"))], vec![xa_air_ra_mk_def(0, sym("any"))], None, 0),
            xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(0, vec![sym("fixed"), "rax"])], None, None, 0)
        ]
    );
    let ng_mfn = xa_air_ra_mk_mfn("nogc_raw_root", ng_vregs, xa_air_list_to_vec(vec![xa_air_ra_mk_mblk(0, "entry", None, vec![0, 1], ng_insts, None, None)]), None, None, None);
    let rng_x64 = xa_air_ra_allocate(ng_mfn, tx64);
    let cng_x64 = xa_air_ra_check_result(ng_mfn, tx64, rng_x64);
    let loc_b = xa_air_ra_res_loc_map(rng_x64).get(1);
    let bad_ng_res = vec![
        sym("ra-result"),
        sym("full"),
        "x86-64",
        xa_air_ra_res_loc_map(rng_x64),
        xa_air_ra_res_loc_vec(rng_x64),
        true,
        1,
        vec![cons(0, loc_b)],
        None,
        None,
        0,
        16,
        None,
        None,
        None,
        xa_air_ra_res_order(rng_x64),
        xa_air_ra_res_ivinfo(rng_x64)
    ];
    let neg_raw_root = xa_air_ra_check_result(ng_mfn, tx64, bad_ng_res);
    let raw_root_ok = if al_truthy(nth(0, cng_x64)) {
        if (!al_truthy(xa_air_ra_res_counted_p(rng_x64))) {
            if stringp(loc_b) {
                if al_truthy(xa_air_ra_tgt_is_root_p(tx64, loc_b)) {
                    if al_truthy(xa_air_ra_in_list_p(loc_b, xa_air_ra_res_saved_roots(rng_x64))) {
                        (nth(0, neg_raw_root)).is_none()
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let liv_bm = xa_air_ra_liveness(mtc_x64, tc_ord, 0);
    let liv_gen = xa_air_ra_liveness_general(mtc_x64, tc_ord, 0);
    let liv_eq_ok = if (nth(0, liv_bm) == nth(0, liv_gen)) {
        if (nth(1, liv_bm) == nth(1, liv_gen)) {
            (if al_truthy(xa_air_ra_liv_multi_ok_p(90)) { xa_air_ra_liv_multi_ok_p(180) } else { None })
        } else {
            None
        }
    } else {
        None
    };
    let cs_mfn = xa_air_ra_mk_mfn("csp_neg", xa_air_list_to_vec(vec![xa_air_ra_mk_vreg(0, "x", "i64"), xa_air_ra_mk_vreg(1, "p", "ptr")]), xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_mblk(0, "entry", None, vec![0], xa_air_list_to_vec(
                vec![
                    xa_air_ra_mk_minst("l.alloc", None, vec![xa_air_ra_mk_def(1, sym("any"))], vec!["rax", "rcx"], 257),
                    xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(0, sym("any"))], None, None, 0)
                ]
            ), None, None)
        ]
    ), true, None, None);
    let cs_res = xa_air_ra_allocate(cs_mfn, tx64);
    let cs_reg = xa_air_ra_res_loc_map(cs_res).get(0);
    let cs_bad = vec![
        sym("ra-result"),
        sym("full"),
        "x86-64",
        xa_air_ra_res_loc_map(cs_res),
        xa_air_ra_res_loc_vec(cs_res),
        xa_air_ra_res_counted_p(cs_res),
        xa_air_ra_res_n_gc_slots(cs_res),
        xa_air_ra_res_saved_roots(cs_res),
        None,
        None,
        0,
        xa_air_ra_res_total_frame_bytes(cs_res),
        xa_air_ra_res_scrub_plan(cs_res),
        xa_air_ra_res_parcopies(cs_res),
        xa_air_ra_res_moves(cs_res),
        xa_air_ra_res_order(cs_res),
        xa_air_ra_res_ivinfo(cs_res),
        vec![cons(2, vec![vec![cs_reg, vec![sym("raw-slot"), -5], sym("raw-int")]])]
    ];
    let bs_mfn = xa_air_ra_mk_mfn("csp_bare", xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_vreg(0, "v", "val"),
            xa_air_ra_mk_vreg(1, "n", "i64"),
            xa_air_ra_mk_vreg(2, "p", "ptr")
        ]
    ), xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_mblk(0, "entry", None, vec![0, 1], xa_air_list_to_vec(
                vec![
                    xa_air_ra_mk_minst("l.alloc", None, vec![xa_air_ra_mk_def(2, sym("any"))], vec!["rax", "rcx"], 256),
                    xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("any"))], None, None, 0)
                ]
            ), None, None)
        ]
    ), None, None, None);
    let bs_res = xa_air_ra_allocate(bs_mfn, tx64);
    let bs_bad = vec![
        sym("ra-result"),
        sym("full"),
        "x86-64",
        map_put(map_put(map_put(HashMap::new(), 0, vec![sym("raw-slot"), 0]), 1, "rbx"), 2, "rax"),
        vec![vec![sym("raw-slot"), 0], "rbx", "rax"],
        None,
        0,
        vec!["rbx"],
        None,
        None,
        16,
        16,
        None,
        None,
        None,
        vec![0],
        xa_air_ra_build_intervals_core(bs_mfn, vec![0], vec![None], vec![None], true),
        None
    ];
    let csp_ok = if al_truthy(nth(0, xa_air_ra_check_result(cs_mfn, tx64, cs_res))) {
        if stringp(cs_reg) {
            if (nth(0, xa_air_ra_check_result(cs_mfn, tx64, cs_bad))).is_none() {
                if al_truthy(nth(0, xa_air_ra_check_result(bs_mfn, tx64, bs_res))) {
                    if al_truthy(xa_air_ra_res_counted_p(bs_res)) {
                        (nth(0, xa_air_ra_check_result(bs_mfn, tx64, bs_bad))).is_none()
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let cc_chain_ok = if al_truthy(xa_air_ra_ccd_test_p()) {
        if al_truthy(xa_air_ra_cc_chain_ok_p(64, tx64)) {
            if al_truthy(xa_air_ra_cc_chain_ok_p(65, tx64)) {
                if al_truthy(xa_air_ra_cc_chain_ok_p(64, ta64)) {
                    xa_air_ra_cc_chain_ok_p(65, ta64)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let fast_ae_mfn = xa_air_ra_mk_mfn("fast_ae_cold", xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_vreg(0, "a", "val"),
            xa_air_ra_mk_vreg(1, "b", "val"),
            xa_air_ra_mk_vreg(2, "r", "val")
        ]
    ), xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_mblk(0, "entry", None, None, xa_air_list_to_vec(
                vec![
                    xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                    xa_air_ra_mk_minst("l.alloc", None, vec![xa_air_ra_mk_def(0, sym("any"))], None, 257),
                    xa_air_ra_mk_minst("l.alloc", None, vec![xa_air_ra_mk_def(1, sym("any"))], None, 257),
                    xa_air_ra_mk_minst("br", vec![xa_air_ra_mk_use(0, sym("any"))], None, None, 0)
                ]
            ), vec![1, 2], None),
            xa_air_ra_mk_mblk(1, "mid", None, None, xa_air_list_to_vec(
                vec![
                    xa_air_ra_mk_minst("h.arena.exit", vec![xa_air_ra_mk_use(0, sym("any"))], vec![xa_air_ra_mk_def(2, sym("any"))], None, 33),
                    xa_air_ra_mk_minst("jmp", None, None, None, 0)
                ]
            ), vec![3], None),
            xa_air_ra_mk_mblk(2, "cold", true, None, xa_air_list_to_vec(vec![xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(1, sym("any"))], None, None, 0)]), None, None),
            xa_air_ra_mk_mblk(3, "exit", None, None, xa_air_list_to_vec(vec![xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(2, sym("any"))], None, None, 0)]), None, None)
        ]
    ), true, None, None);
    let fast_ae_x64 = xa_air_ra_allocate_fast(fast_ae_mfn, tx64);
    let fast_ae_a64 = xa_air_ra_allocate_fast(fast_ae_mfn, ta64);
    let fast_ae_chk_x64 = xa_air_ra_check_result(fast_ae_mfn, tx64, fast_ae_x64);
    let fast_ae_chk_a64 = xa_air_ra_check_result(fast_ae_mfn, ta64, fast_ae_a64);
    let fast_ae_iv = xa_air_ra_res_ivinfo(fast_ae_x64);
    let fast_ae_lin_plan = xa_air_ra_build_scrub_plan(xa_air_ra_ivinfo_arena_exits(fast_ae_iv), xa_air_ra_ivinfo_ivs(fast_ae_iv), xa_air_ra_res_loc_map(fast_ae_x64), tx64, None);
    let fast_ae_b0_plan = xa_air_ra_build_scrub_plan_fast(xa_air_ra_ivinfo_arena_exits(fast_ae_iv), fast_ae_mfn[3], xa_air_ra_res_order(fast_ae_x64), xa_air_ra_ivinfo_blk_spans(fast_ae_iv), xa_air_ra_ivinfo_ivs(fast_ae_iv), xa_air_ra_res_loc_map(fast_ae_x64), tx64, 0, 0, None);
    let fast_ae_ok = if (xa_air_ra_res_order(fast_ae_x64) == vec![0, 1, 3, 2]) {
        if (xa_air_ra_res_order(fast_ae_a64) == vec![0, 1, 3, 2]) {
            if al_truthy(nth(0, fast_ae_chk_x64)) {
                if al_truthy(nth(0, fast_ae_chk_a64)) {
                    (
                        (fast_ae_b0_plan == fast_ae_lin_plan) &&
                        (!(xa_air_ra_res_scrub_plan(fast_ae_x64) == fast_ae_lin_plan))
                    )
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let ce_ar_mfn = xa_air_ra_mk_mfn("catch_arena_snap", xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_vreg(0, "d0", "val"),
            xa_air_ra_mk_vreg(1, "in_r", "val"),
            xa_air_ra_mk_vreg(2, "out_r", "val")
        ]
    ), xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, vec![
                xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                xa_air_ra_mk_minst("l.alloc", None, vec![xa_air_ra_mk_def(0, sym("any"))], None, 257),
                xa_air_ra_mk_minst("h.catch.enter", None, None, None, 65),
                xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                xa_air_ra_mk_minst("jump", None, None, None, 0)
            ], vec![1, 4], vec![1], None, vec![cons(2, 4)]),
            xa_air_ra_mk_mblk_hn(1, "inner_a", None, None, None, vec![
                xa_air_ra_mk_minst("call", None, None, None, 3),
                xa_air_ra_mk_minst("jump", None, None, None, 0)
            ], vec![2, 4], vec![2], None, None),
            xa_air_ra_mk_mblk_hn(2, "inner_b", None, None, None, vec![
                xa_air_ra_mk_minst("h.arena.exit", vec![xa_air_ra_mk_use(0, sym("any"))], vec![xa_air_ra_mk_def(1, sym("any"))], None, 33),
                xa_air_ra_mk_minst("h.catch.exit", None, None, None, 129),
                xa_air_ra_mk_minst("jump", None, None, None, 0)
            ], vec![3], vec![3], None, None),
            xa_air_ra_mk_mblk_hn(3, "join_exit", None, None, None, vec![
                xa_air_ra_mk_minst("h.arena.exit", vec![xa_air_ra_mk_use(1, sym("any"))], vec![xa_air_ra_mk_def(2, sym("any"))], None, 33),
                xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(2, sym("any"))], None, None, 0)
            ], None, None, None, None),
            xa_air_ra_mk_mblk_hn(4, "catch_h", true, true, None, vec![xa_air_ra_mk_minst("jump", None, None, None, 0)], vec![3], vec![3], None, None)
        ]
    ), true, true, None);
    let ce_ar_cfg = xa_air_ra_compute_arena_cfg(xa_air_ra_mfn_blks(ce_ar_mfn), xa_air_ra_lin_order(ce_ar_mfn));
    let ce_ar_x64 = xa_air_ra_allocate(ce_ar_mfn, tx64);
    let ce_ar_a64 = xa_air_ra_allocate(ce_ar_mfn, ta64);
    let ce_ar_fx64 = xa_air_ra_allocate_fast(ce_ar_mfn, tx64);
    let ce_ar_fa64 = xa_air_ra_allocate_fast(ce_ar_mfn, ta64);
    let ce_ar_ok = if (tail(ce_ar_cfg).get(4) == vec![1]) {
        if (tail(ce_ar_cfg).get(3) == vec![1]) {
            if al_truthy(nth(0, xa_air_ra_check_result(ce_ar_mfn, tx64, ce_ar_x64))) {
                if al_truthy(nth(0, xa_air_ra_check_result(ce_ar_mfn, ta64, ce_ar_a64))) {
                    if al_truthy(nth(0, xa_air_ra_check_result(ce_ar_mfn, tx64, ce_ar_fx64))) {
                        if al_truthy(nth(0, xa_air_ra_check_result(ce_ar_mfn, ta64, ce_ar_fa64))) {
                            if al_truthy(xa_air_ra_in_list_p(xa_air_ra_res_loc_map(ce_ar_x64).get(0), nth(1, nth(1, xa_air_ra_res_scrub_plan(ce_ar_x64))))) {
                                xa_air_ra_in_list_p(xa_air_ra_res_loc_map(ce_ar_a64).get(0), nth(1, nth(1, xa_air_ra_res_scrub_plan(ce_ar_a64))))
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    vec![
        if al_truthy(pc1) {
            if al_truthy(pc2) {
                if al_truthy(pc3) {
                    if al_truthy(pc_a64_simd_fp_ok) {
                        if al_truthy(pc_err_tmp) {
                            if al_truthy(pc_err_dup) {
                                if al_truthy(nth(0, b_air_x64)) {
                                    if al_truthy(nth(1, b_air_x64)) {
                                        if al_truthy(nth(0, b_air_a64)) {
                                            if al_truthy(nth(1, b_air_a64)) {
                                                if al_truthy(arena_nested_ok) {
                                                    if al_truthy(arena_handler_ok) {
                                                        if al_truthy(arena_edge_ok) {
                                                            if al_truthy(catch_ok) {
                                                                if al_truthy(raw_sp_ok) {
                                                                    if al_truthy(rpo_ok) {
                                                                        if al_truthy(alloca_ok) {
                                                                            if al_truthy(tc_ok) {
                                                                                if al_truthy(raw_root_ok) {
                                                                                    if al_truthy(liv_eq_ok) {
                                                                                        if al_truthy(csp_ok) {
                                                                                            if al_truthy(cc_chain_ok) {
                                                                                                if al_truthy(fast_ae_ok) {
                                                                                                    if al_truthy(ce_ar_ok) {
                                                                                                        if al_truthy(xa_air_ra_spill_homes_test()) {
                                                                                                            if al_truthy(xa_air_ra_compact_crossing_test(tx64)) {
                                                                                                                if al_truthy(xa_air_ra_compact_crossing_test(ta64)) {
                                                                                                                    if (nth(0, neg_chk)).is_none() {
                                                                                                                        if al_truthy(nth(0, b_stress_x64)) {
                                                                                                                            if al_truthy(nth(1, b_stress_x64)) {
                                                                                                                                (if al_truthy(nth(0, b_stress_a64)) { nth(1, b_stress_a64) } else { None })
                                                                                                                            } else {
                                                                                                                                None
                                                                                                                            }
                                                                                                                        } else {
                                                                                                                            None
                                                                                                                        }
                                                                                                                    } else {
                                                                                                                        None
                                                                                                                    }
                                                                                                                } else {
                                                                                                                    None
                                                                                                                }
                                                                                                            } else {
                                                                                                                None
                                                                                                            }
                                                                                                        } else {
                                                                                                            None
                                                                                                        }
                                                                                                    } else {
                                                                                                        None
                                                                                                    }
                                                                                                } else {
                                                                                                    None
                                                                                                }
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        },
        vec![sym("parcopy"), pc1, pc2, pc3, pc_a64_simd_fp_ok, pc_err_tmp, pc_err_dup],
        vec![sym("air-x64"), nth(0, b_air_x64), nth(1, b_air_x64), nth(4, b_air_x64)],
        vec![sym("air-a64"), nth(0, b_air_a64), nth(1, b_air_a64), nth(4, b_air_a64)],
        vec![sym("nested-arena"), arena_nested_ok],
        vec![sym("arena-handler"), arena_handler_ok],
        vec![sym("arena-edge"), arena_edge_ok],
        vec![sym("catch"), catch_ok],
        vec![sym("raw-sp"), raw_sp_ok],
        vec![sym("rpo"), rpo_ok],
        vec![sym("alloca"), alloca_ok],
        vec![sym("tailcall-rpo"), tc_ok],
        vec![sym("raw-root"), raw_root_ok],
        vec![sym("liv-bm-eq"), liv_eq_ok],
        vec![sym("cc-chain"), cc_chain_ok],
        vec![sym("fast-ae"), fast_ae_ok, fast_ae_chk_x64, fast_ae_chk_a64],
        vec![sym("catch-arena-snap"), ce_ar_ok],
        vec![sym("neg-caught"), (nth(0, neg_chk)).is_none()],
        vec![sym("stress-x64"), b_stress_x64],
        vec![sym("stress-a64"), b_stress_a64]
    ]
}

