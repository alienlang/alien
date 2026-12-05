// [Alien pure view (rust) | 748 fns, 0 structs | 200 effectful]
// effects: sys-exec=37, spawn=8, pmap=2
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub type XalStrList = Vec<String>;

pub type XalIntList = Vec<i64>;

pub type XalVecList = Vec<Vec<Val>>;

pub type XalIntMap = HashMap<String, i64>;

pub type XalStrSet = HashMap<String, bool>;

pub type XalVecMap = HashMap<String, Vec<Val>>;

pub type XalIdxIntMap = HashMap<i64, i64>;

pub type XalIdxSet = HashMap<i64, bool>;

pub type XalIdxStrMap = HashMap<i64, String>;

pub type XalIdxVecMap = HashMap<i64, Vec<Val>>;

pub type XalUniqStrSet = HashMap<String, bool>;

pub type XalUniqIntMap = HashMap<String, i64>;

pub type XalUniqVecMap = HashMap<String, Vec<Val>>;

pub type XalUniqAnyMap = HashMap<String, Val>;

pub type XalOwnerMaskMap = HashMap<String, (i64, i64)>;

pub type XalUniqOwnerMaskMap = HashMap<String, (i64, i64)>;

pub type XalStrPair = (String, String);

pub type XalStrIntPair = (String, i64);

pub type XalIntStrPair = (i64, String);

pub type XalIntPair = (i64, i64);

pub type XalIdxObjPair = (i64, Vec<Val>);

pub type XalStrAnyPair = (String, Val);

pub type XalStrV256 = Vec<Vec<String>>;

/// Return the smaller of two fixnum integers.
pub fn xal_min2(a: i64, b: i64) -> i64 {
    if (a < b) {
        a
    } else {
        b
    }
}

/// Return the larger of two fixnum integers.
pub fn xal_max2(a: i64, b: i64) -> i64 {
    if (a > b) {
        a
    } else {
        b
    }
}

/// Tail-recursive accumulator helper counting elements in a list.
pub fn xal_list_len_acc<A>(xs: Vec<A>, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else {
        xal_list_len_acc(tail(xs), al_wrap((acc + 1)))
    }
}

/// Compute list length in O(1) stack space.
pub fn xal_list_len<A>(xs: Vec<A>) -> i64 {
    xal_list_len_acc(xs, 0)
}

/// Reverse-append a list onto an accumulator in O(n) tail-recursive steps.
pub fn xal_rev_append<A>(xs: Vec<A>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        acc
    } else {
        xal_rev_append(tail(xs), cons(head(xs), acc))
    }
}

/// Compute the byte padding needed to round offset n up to a multiple of align.
pub fn xal_align_pad(n: i64, align: i64) -> i64 {
    let rem = al_mod(n, align);
    if (rem == 0) {
        0
    } else {
        al_wrap((align - rem))
    }
}

/// Round a byte offset or size up to the next 4 KiB ELF page boundary.
pub fn xal_page_align_4096(n: i64) -> i64 {
    (al_wrap((n + 4095)) & -4096)
}

/// Slice bytes [p0, p1) from a binary string, returning empty string when p0 >= p1.
pub fn xal_slice_opt(s: String, p0: i64, p1: i64) -> String {
    if (p0 >= p1) {
        ""
    } else {
        (&s[p0..p1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Repeat a byte chunk cnt times via exponentiation-by-squaring for fast padding generation.
pub fn xal_repeat_chunk(chunk: String, cnt: i64, acc: XalStrList) -> String {
    if (cnt <= 0) {
        bytes_concat(acc)
    } else {
        let nacc = (if ((cnt & 1) == 1) { cons(chunk, acc) } else { acc });
        let nh = (cnt >> 1);
        if (nh <= 0) {
            bytes_concat(nacc)
        } else {
            xal_repeat_chunk(concat(chunk, chunk), nh, nacc)
        }
    }
}

/// Allocate a zero-filled binary string of n bytes using 8-byte word chunks plus tail bytes.
pub fn xal_zeros(n: i64) -> String {
    if (n <= 0) {
        ""
    } else {
        let q = (n >> 3);
        let r = (n & 7);
        let qstr = (if (q > 0) { xal_repeat_chunk(bytes_u64(0), q, None) } else { "" });
        let rstr = (if (r > 0) { xal_repeat_chunk(bytes_byte(0), r, None) } else { "" });
        if (q == 0) {
            rstr
        } else if (r == 0) {
            qstr
        } else {
            concat(qstr, rstr)
        }
    }
}

/// Generate n bytes of x86-64 single-byte NOP (0x90) instructions for .text alignment padding.
pub fn xal_nops(n: i64) -> String {
    if (n <= 0) {
        ""
    } else {
        xal_repeat_chunk(bytes_byte(144), n, None)
    }
}

/// Generate n bytes of 4-byte AArch64 NOP (0xD503201F) instructions for .text alignment padding.
pub fn xal_a64_nops(n: i64) -> String {
    if (n <= 0) {
        ""
    } else if (!((n & 3) == 0)) {
        panic!("{}", "AArch64 NOP padding must be a multiple of 4");
    } else {
        xal_repeat_chunk(bytes_u32(3573751839), (n >> 2), None)
    }
}

/// Tail-recursively convert a list of byte values into a binary string.
pub fn xal_bytes_of_loop(bs: XalIntList, acc: XalStrList) -> String {
    if bs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_bytes_of_loop(tail(bs), cons(bytes_byte(head(bs)), acc))
    }
}

/// Pack a list of unsigned byte integers into a binary string.
pub fn xal_bytes_of(bs: XalIntList) -> String {
    xal_bytes_of_loop(bs, None)
}

/// Sign-extend a 32-bit unsigned integer into a signed fixnum.
pub fn xal_u32_to_i32(u: i64) -> i64 {
    if (u >= 2147483648) {
        al_wrap((u - 4294967296))
    } else {
        u
    }
}

/// Bounds-check a binary slice [pos, pos+rlen) against buffer length and the 256 MiB section cap.
pub fn xal_check_range(buf: String, pos: i64, rlen: i64, what: String) -> Val {
    let n = buf.len();
    if ((pos < 0) || (pos > n) || (rlen < 0) || (rlen > 268435456) || (rlen > al_wrap((n - pos)))) {
        panic!("{}", concat("Truncated or malformed binary ", what));
    } else {
        None
    }
}

/// Validate that a decoded XAO7 section length is non-negative and within the 256 MiB cap.
pub fn xal_check_sec_len(v: i64, what: String) -> i64 {
    if ((v < 0) || (v > 268435456)) {
        panic!("{}", concat("Invalid or oversized section length: ", what));
    } else {
        v
    }
}

/// Bounds-check and read a little-endian u32 from a binary buffer at pos.
pub fn xal_read_u32_at(buf: String, pos: i64) -> i64 {
    xal_check_range(buf, pos, 4, "u32");
    bytes_u32_at(buf, pos)
}

/// Bounds-check and read a little-endian u64 from a binary buffer at pos (returns BigInt for values >= 2^60).
pub fn xal_read_u64_at(buf: String, pos: i64) -> Val {
    xal_check_range(buf, pos, 8, "u64");
    bytes_u64_at(buf, pos)
}

/// Bounds-check and extract a binary slice of length rlen starting at pos.
pub fn xal_read_slice_at(buf: String, pos: i64, rlen: i64, what: String) -> String {
    xal_check_range(buf, pos, rlen, what);
    xal_slice_opt(buf, pos, al_wrap((pos + rlen)))
}

/// Decode a length-prefixed string and its next offset, checking both fields against one buffer length.
// local
fn xal_read_str_at(buf: String, pos: i64) -> Val {
    let n = buf.len();
    if ((pos < 0) || (pos > al_wrap((n - 4)))) {
        panic!("{}", "Truncated or malformed binary u32");
    } else {
        let slen = bytes_u32_at(buf, pos);
        let s0 = al_wrap((pos + 4));
        if ((slen > 268435456) || (slen > al_wrap((n - s0)))) {
            panic!("{}", "Truncated or malformed binary string");
        } else {
            let s1 = al_wrap((s0 + slen));
            (if (slen == 0) {
                ""
            } else {
                (&buf[s0..s1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            }, s1)
        }
    }
}

/// 2-level 256-way vector (O(1) lookup, <= 2KB stack for any size!)
/// Split up to remaining elements off the front of a list for 256-way vector chunking.
pub fn xal_split_prefix<A>(xs: Vec<A>, remaining: i64, acc: Vec<A>) -> Val {
    if (xs.is_none() || (remaining <= 0)) {
        (reverse(acc), xs)
    } else {
        xal_split_prefix(tail(xs), al_wrap((remaining - 1)), cons(head(xs), acc))
    }
}

/// Partition a flat list into 256-element vector blocks to build a bounded-stack 2-level vector.
pub fn xal_v256_chunks<A>(xs: Vec<A>, acc: Vec<Vec<A>>) -> Vec<Vec<A>> {
    if xs.is_none() {
        apply(vec, reverse(acc))
    } else {
        let (blk, rem) = xal_split_prefix(xs, 256, None);
        xal_v256_chunks(rem, cons(apply(vec, blk), acc))
    }
}

/// Convert a list into a 2-level 256-way vector for O(1) indexed relocation lookup.
pub fn xal_list_to_v256<A>(xs: Vec<A>) -> Vec<Vec<A>> {
    if xs.is_none() {
        vec![]
    } else {
        xal_v256_chunks(xs, None)
    }
}

/// Bounds-checked O(1) lookup into a 2-level 256-way vector by flat index.
pub fn xal_v256_ref<A>(v: Vec<Vec<A>>, idx: i64) -> A {
    let hi = (idx >> 8);
    let lo = (idx & 255);
    if ((idx < 0) || (hi >= v.len())) {
        panic!("{}", "Relocation symbol index out of bounds");
    } else {
        let blk = al_at(v, hi);
        if (lo >= blk.len()) {
            panic!("{}", "Relocation symbol index out of bounds");
        } else {
            al_at(blk, lo)
        }
    }
}

/// String comparison & 100% tail-recursive natural bottom-up merge sort
/// Compare bytes from the first nonmatching word or the remaining short suffix.
pub fn xal_str_cmp_byte_loop(a: String, b: String, i: i64, lim: i64) -> i64 {
    if (i >= lim) {
        0
    } else {
        let ca = al_at(a, i);
        let cb = al_at(b, i);
        if (ca == cb) {
            xal_str_cmp_byte_loop(a, b, al_wrap((i + 1)), lim)
        } else if (ca < cb) {
            -1
        } else {
            1
        }
    }
}

/// Skip equal four-byte chunks of shared prefixes without changing byte order on a mismatch.
pub fn xal_str_cmp_loop(a: String, b: String, i: i64, lim: i64) -> i64 {
    if ((al_wrap((i + 4)) <= lim) && (bytes_u32_at(a, i) == bytes_u32_at(b, i))) {
        xal_str_cmp_loop(a, b, al_wrap((i + 4)), lim)
    } else {
        xal_str_cmp_byte_loop(a, b, i, lim)
    }
}

/// Return true if string a is lexicographically less than string b.
pub fn xal_str_lt_(a: String, b: String) -> bool {
    let la = a.len();
    let lb = b.len();
    let lim = (if (la < lb) { la } else { lb });
    let c = xal_str_cmp_loop(a, b, 0, lim);
    if (c == 0) {
        (la < lb)
    } else {
        (c < 0)
    }
}

/// Merge two sorted lists of (string . value) pairs in ascending car order.
pub fn xal_merge_str_car<V>(a: Vec<(String, V)>, b: Vec<(String, V)>, acc: Vec<(String, V)>) -> Vec<(String, V)> {
    if a.is_none() {
        xal_rev_append(acc, b)
    } else if b.is_none() {
        xal_rev_append(acc, a)
    } else if al_truthy(xal_str_lt_(caar(b), caar(a))) {
        xal_merge_str_car(a, tail(b), cons(head(b), acc))
    } else {
        xal_merge_str_car(tail(a), b, cons(head(a), acc))
    }
}

/// Pairwise-merge adjacent sorted runs of (string . value) pairs.
pub fn xal_merge_str_pass<V>(runs: Vec<Vec<(String, V)>>, acc: Vec<Vec<(String, V)>>) -> Vec<Vec<(String, V)>> {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xal_merge_str_pass(tail(tail(runs)), cons(xal_merge_str_car(head(runs), head(tail(runs)), None), acc))
    }
}

/// Extract ascending natural runs from a list of (string . value) pairs for bottom-up merge sort.
pub fn xal_runs_str_car<V>(xs: Vec<(String, V)>, cur_rev: Vec<(String, V)>, runs: Vec<Vec<(String, V)>>) -> Vec<Vec<(String, V)>> {
    if xs.is_none() {
        reverse((if cur_rev.is_none() { runs } else { cons(reverse(cur_rev), runs) }))
    } else {
        let x = head(xs);
        if (cur_rev.is_none() || (!(al_truthy(xal_str_lt_(head(x), caar(cur_rev)))))) {
            xal_runs_str_car(tail(xs), cons(x, cur_rev), runs)
        } else {
            xal_runs_str_car(tail(xs), vec![x], cons(reverse(cur_rev), runs))
        }
    }
}

/// Repeatedly merge sorted (string . value) runs until a single sorted list remains.
pub fn xal_msort_str_runs<V>(runs: Vec<Vec<(String, V)>>) -> Vec<(String, V)> {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xal_msort_str_runs(xal_merge_str_pass(runs, None))
    }
}

/// Tail-recursively sort an association list by ascending string key for deterministic output.
pub fn xal_sort_by_car_str<V>(xs: Vec<(String, V)>) -> Vec<(String, V)> {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xal_msort_str_runs(xal_runs_str_car(xs, None, None))
    }
}

/// Merge two sorted lists of strings in ascending lexicographical order.
pub fn xal_merge_str_list(a: XalStrList, b: XalStrList, acc: XalStrList) -> XalStrList {
    if a.is_none() {
        xal_rev_append(acc, b)
    } else if b.is_none() {
        xal_rev_append(acc, a)
    } else if al_truthy(xal_str_lt_(head(b), head(a))) {
        xal_merge_str_list(a, tail(b), cons(head(b), acc))
    } else {
        xal_merge_str_list(tail(a), b, cons(head(a), acc))
    }
}

/// Pairwise-merge adjacent sorted runs of strings.
pub fn xal_merge_str_list_pass(runs: Vec<XalStrList>, acc: Vec<XalStrList>) -> Vec<XalStrList> {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xal_merge_str_list_pass(tail(tail(runs)), cons(xal_merge_str_list(head(runs), head(tail(runs)), None), acc))
    }
}

/// Extract ascending natural runs from a string list for bottom-up merge sort.
pub fn xal_runs_str_list(xs: XalStrList, cur_rev: XalStrList, runs: Vec<XalStrList>) -> Vec<XalStrList> {
    if xs.is_none() {
        reverse((if cur_rev.is_none() { runs } else { cons(reverse(cur_rev), runs) }))
    } else {
        let x = head(xs);
        if (cur_rev.is_none() || (!(al_truthy(xal_str_lt_(x, head(cur_rev)))))) {
            xal_runs_str_list(tail(xs), cons(x, cur_rev), runs)
        } else {
            xal_runs_str_list(tail(xs), vec![x], cons(reverse(cur_rev), runs))
        }
    }
}

/// Repeatedly merge sorted string runs until one sorted list remains.
pub fn xal_msort_str_list_runs(runs: Vec<XalStrList>) -> XalStrList {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xal_msort_str_list_runs(xal_merge_str_list_pass(runs, None))
    }
}

/// Tail-recursively sort a list of strings lexicographically for canonical cache/table hashing.
pub fn xal_sort_str_list(xs: XalStrList) -> XalStrList {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xal_msort_str_list_runs(xal_runs_str_list(xs, None, None))
    }
}

/// Merge two sorted lists of (fixnum . value) pairs in ascending car order.
pub fn xal_merge_fx_car<V>(a: Vec<(i64, V)>, b: Vec<(i64, V)>, acc: Vec<(i64, V)>) -> Vec<(i64, V)> {
    if a.is_none() {
        xal_rev_append(acc, b)
    } else if b.is_none() {
        xal_rev_append(acc, a)
    } else if (caar(b) < caar(a)) {
        xal_merge_fx_car(a, tail(b), cons(head(b), acc))
    } else {
        xal_merge_fx_car(tail(a), b, cons(head(a), acc))
    }
}

/// Pairwise-merge adjacent sorted runs of (fixnum . value) pairs.
pub fn xal_merge_fx_pass<V>(runs: Vec<Vec<(i64, V)>>, acc: Vec<Vec<(i64, V)>>) -> Vec<Vec<(i64, V)>> {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xal_merge_fx_pass(tail(tail(runs)), cons(xal_merge_fx_car(head(runs), head(tail(runs)), None), acc))
    }
}

/// Extract ascending natural runs from a list of (fixnum . value) pairs.
pub fn xal_runs_fx_car<V>(xs: Vec<(i64, V)>, cur_rev: Vec<(i64, V)>, runs: Vec<Vec<(i64, V)>>) -> Vec<Vec<(i64, V)>> {
    if xs.is_none() {
        reverse((if cur_rev.is_none() { runs } else { cons(reverse(cur_rev), runs) }))
    } else {
        let x = head(xs);
        if (cur_rev.is_none() || (head(x) >= caar(cur_rev))) {
            xal_runs_fx_car(tail(xs), cons(x, cur_rev), runs)
        } else {
            xal_runs_fx_car(tail(xs), vec![x], cons(reverse(cur_rev), runs))
        }
    }
}

/// Repeatedly merge sorted (fixnum . value) runs until one sorted list remains.
pub fn xal_msort_fx_runs<V>(runs: Vec<Vec<(i64, V)>>) -> Vec<(i64, V)> {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xal_msort_fx_runs(xal_merge_fx_pass(runs, None))
    }
}

/// Sort relocation or offset pairs in ascending fixnum order for single-pass binary patching.
pub fn xal_sort_by_car_fx<V>(xs: Vec<(i64, V)>) -> Vec<(i64, V)> {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xal_msort_fx_runs(xal_runs_fx_car(xs, None, None))
    }
}

/// Sort job vectors descending by slot `slot` (for LPT scheduling)
/// Merge two descending-sorted lists of vectors keyed by fixnum element at slot.
pub fn xal_merge_vdesc(a: XalVecList, b: XalVecList, slot: i64, acc: XalVecList) -> XalVecList {
    if a.is_none() {
        xal_rev_append(acc, b)
    } else if b.is_none() {
        xal_rev_append(acc, a)
    } else if (al_at(head(b), slot) > al_at(head(a), slot)) {
        xal_merge_vdesc(a, tail(b), slot, cons(head(b), acc))
    } else {
        xal_merge_vdesc(tail(a), b, slot, cons(head(a), acc))
    }
}

/// Pairwise-merge adjacent descending-sorted vector runs by slot.
pub fn xal_merge_vdesc_pass(runs: Vec<XalVecList>, slot: i64, acc: Vec<XalVecList>) -> Vec<XalVecList> {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xal_merge_vdesc_pass(tail(tail(runs)), slot, cons(xal_merge_vdesc(head(runs), head(tail(runs)), slot, None), acc))
    }
}

/// Extract descending natural runs of job vectors by slot for Longest-Processing-Time scheduling.
pub fn xal_runs_vdesc(xs: XalVecList, slot: i64, cur_rev: XalVecList, runs: Vec<XalVecList>) -> Vec<XalVecList> {
    if xs.is_none() {
        reverse((if cur_rev.is_none() { runs } else { cons(reverse(cur_rev), runs) }))
    } else {
        let x = head(xs);
        if (cur_rev.is_none() || (al_at(x, slot) <= al_at(head(cur_rev), slot))) {
            xal_runs_vdesc(tail(xs), slot, cons(x, cur_rev), runs)
        } else {
            xal_runs_vdesc(tail(xs), slot, vec![x], cons(reverse(cur_rev), runs))
        }
    }
}

/// Repeatedly merge descending vector runs until a single sorted list remains.
pub fn xal_msort_vdesc_runs(runs: Vec<XalVecList>, slot: i64) -> XalVecList {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xal_msort_vdesc_runs(xal_merge_vdesc_pass(runs, slot, None), slot)
    }
}

/// Sort parallel compile job vectors descending by estimated cost (size) for LPT load balancing.
pub fn xal_sort_vdesc(xs: XalVecList, slot: i64) -> XalVecList {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xal_msort_vdesc_runs(xal_runs_vdesc(xs, slot, None, None), slot)
    }
}

/// Path Helpers
/// Scan backward from index i to find the last occurrence of byte b, or -1 if absent.
pub fn xal_rfind_byte(s: String, b: i64, i: i64) -> i64 {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == b) {
        i
    } else {
        xal_rfind_byte(s, b, al_wrap((i - 1)))
    }
}

/// Return the parent directory portion of a POSIX path.
pub fn xal_path_dirname(p: String) -> String {
    let n = p.len();
    let idx = xal_rfind_byte(p, 47, al_wrap((n - 1)));
    if (idx < 0) {
        "."
    } else if (idx == 0) {
        "/"
    } else {
        (&p[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Return the final filename component of a POSIX path.
pub fn xal_path_basename(p: String) -> String {
    let n = p.len();
    let idx = xal_rfind_byte(p, 47, al_wrap((n - 1)));
    if (idx < 0) {
        p
    } else {
        (&p[al_wrap((idx + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Join two path components with a single slash, omitting empty or '.' prefixes.
pub fn xal_path_join(a: String, b: String) -> String {
    let la = a.len();
    if ((la == 0) || (a == ".")) {
        b
    } else if (al_at(a, al_wrap((la - 1))) == 47) {
        concat(a, b)
    } else {
        concat(a, "/", b)
    }
}

/// Strip the trailing '.ext' suffix from a filename when a dot appears after index 0.
pub fn xal_strip_ext(name: String) -> String {
    let n = name.len();
    let idx = xal_rfind_byte(name, 46, al_wrap((n - 1)));
    if (idx > 0) {
        (&name[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        name
    }
}

/// Check whether a byte is safe for sanitized cache filenames (alphanumeric, '_', '-', '.').
pub fn xal_is_stem_ok(c: i64) -> bool {
    (
        ((c >= 48) && (c <= 57)) ||
        (
            ((c >= 65) && (c <= 90)) ||
            (((c >= 97) && (c <= 122)) || ((c == 95) || ((c == 45) || (c == 46))))
        )
    )
}

/// Collapse runs of unsafe path characters into single underscores to form a safe cache stem.
pub fn xal_safe_stem_loop(s: String, i: i64, n: i64, in_bad: bool, acc: XalStrList) -> String {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let c = al_at(s, i);
        if al_truthy(xal_is_stem_ok(c)) {
            xal_safe_stem_loop(s, al_wrap((i + 1)), n, None, cons(bytes_byte(c), acc))
        } else if al_truthy(in_bad) {
            xal_safe_stem_loop(s, al_wrap((i + 1)), n, true, acc)
        } else {
            xal_safe_stem_loop(s, al_wrap((i + 1)), n, true, cons("_", acc))
        }
    }
}

/// Sanitize a source filename stem for cache artifact naming, using fallback if empty.
pub fn xal_safe_stem(raw: String, fallback: String) -> String {
    let res = xal_safe_stem_loop(raw, 0, raw.len(), None, None);
    if (res.len() == 0) {
        fallback
    } else {
        res
    }
}

/// Create each missing directory prefix along dir using sys-mkdir.
// !caps: !fs-rw
pub fn xal_mkdir_p_loop(dir: String, pos: i64, n: i64) -> bool {
    if (pos >= n) {
        sys_mkdir(dir)
    } else {
        let sl = string_find(dir, "/", pos);
        if (sl < 0) {
            sys_mkdir(dir)
        } else {
            if (sl > 0) {
                sys_mkdir((&dir[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            }
            xal_mkdir_p_loop(dir, al_wrap((sl + 1)), n)
        }
    }
}

/// Ensure a directory and all its parents exist on disk.
// !caps: !fs
pub fn xal_mkdir_p(dir: String) -> bool {
    if ((dir == "") || (dir == ".") || (dir == "/")) {
        true
    } else {
        let st = sys_stat(dir);
        if (al_truthy(st) && al_truthy(nth(3, st))) {
            true
        } else {
            xal_mkdir_p_loop(dir, 1, dir.len())
        }
    }
}

/// Write bytes to a timestamped temp file beside path and atomically rename into place.
// !caps: (!io !fs)
pub fn xal_atomic_write_ts(data: String, path: String, mode: i64, tag: String, ts: String) -> bool {
    let dir = xal_path_dirname(path);
    let base = xal_path_basename(path);
    let tmp = xal_path_join(dir, concat(".tmp_", tag, "_", ts, "_", base));
    xal_mkdir_p(dir);
    bytes_write_file(data, tmp, mode);
    if al_truthy(sys_rename(tmp, path)) {
        true
    } else {
        sys_unlink(tmp);
        None
    }
}

/// Atomically write a file using the current nanosecond clock to disambiguate temp names.
// !caps: (!io !fs)
pub fn xal_atomic_write(data: String, path: String, mode: i64, tag: String) -> bool {
    xal_atomic_write_ts(data, path, mode, tag, sys_time_ns().to_string())
}

/// Construct the domain-separated HMAC-SHA256 input binding an artifact's basename and exact bytes.
pub fn xal_mac_msg(path: String, data: String) -> String {
    let base = xal_path_basename(path);
    bytes_concat(vec!["alien-xao-cache-v1\n", base.len().to_string(), ":", base, "\n", data])
}

/// Derive the sidecar HMAC-SHA256 tag path ('<path>.mac') for a cached artifact.
pub fn xal_mac_path(path: String) -> String {
    concat(path, ".mac")
}

/// sys-lstat under xa-try: the stat record, nil when the path is missing, or 'err when the probe itself traps
/// (EACCES, ENOTDIR, ELOOP, ENAMETOOLONG), so native path walkers fail closed instead of dying with a raw LispError.
// !caps: (!fs-ro !try)
pub fn xal_lstat_or_err(p: String) -> Val {
    let r = xa_try(
        (|| {
            sys_lstat(p)
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        al_at(r, 1)
    } else {
        sym("err")
    }
}

/// sys-stat under xa-try that reports an inaccessible path (EACCES, ENOTDIR, ELOOP) like a missing one (nil).
// !caps: (!fs-ro !try)
pub fn xal_stat_quiet(p: String) -> Val {
    let r = xa_try(
        (|| {
            sys_stat(p)
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        al_at(r, 1)
    } else {
        None
    }
}

/// sys-lstat under xa-try that reports an inaccessible path like a missing one (nil).
// !caps: (!fs-ro !try)
pub fn xal_lstat_quiet(p: String) -> Val {
    let r = xal_lstat_or_err(p);
    if al_eq(r, sym("err")) {
        None
    } else {
        r
    }
}

/// sys-readlink under xa-try, returning nil when the link cannot be read.
// !caps: (!fs-ro !try)
pub fn xal_readlink_quiet(p: String) -> Val {
    let r = xa_try(
        (|| {
            sys_readlink(p)
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        al_at(r, 1)
    } else {
        None
    }
}

/// Read a non-directory file under xa-try, returning nil if missing or unreadable.
// !caps: (!fs-ro !try)
pub fn xal_read_regular(path: String) -> Val {
    let st = xal_stat_quiet(path);
    if (st.is_none() || al_truthy(nth(3, st))) {
        None
    } else {
        xal_read_input(path)
    }
}

/// Returns the file bytes only if a valid tag for exactly these bytes exists; else nil.
// !caps: (!fs-ro !try)
pub fn xal_read_authentic(key: String, path: String) -> Val {
    let data = xal_read_regular(path);
    let mac = xal_read_regular(xal_mac_path(path));
    if ((!data.is_none()) &&
        (!mac.is_none()) &&
        (mac.len() == 32) &&
        (mac == hmac_sha256(key, xal_mac_msg(path, data)))) {
        data
    } else {
        None
    }
}

/// Verify an artifact's 32-byte HMAC-SHA256 sidecar without !try, returning its bytes or nil on mismatch.
// !caps: !fs-ro
pub fn xal_read_authentic_notry(key: String, path: String) -> Val {
    let data = xal_read_input_notry(path);
    let mac = xal_read_input_notry(xal_mac_path(path));
    if ((!data.is_none()) &&
        (!mac.is_none()) &&
        (mac.len() == 32) &&
        (mac == hmac_sha256(key, xal_mac_msg(path, data)))) {
        data
    } else {
        None
    }
}

/// Return true if a cached file exists and passes HMAC-SHA256 authentication under key.
// !caps: (!fs-ro !try)
pub fn xal_authentic_p(key: String, path: String) -> bool {
    (!(xal_read_authentic(key, path)).is_none())
}

/// Keep the authenticated object bytes for decoding after the entire plan has passed validation.
// !caps: (!fs-ro !try)
pub fn xal_read_plan_objects(key: String, paths: XalStrList, acc: XalStrList) -> Val {
    if paths.is_none() {
        (reverse(acc), true)
    } else {
        let raw = xal_read_authentic(key, head(paths));
        if raw.is_none() {
            (None, None)
        } else {
            xal_read_plan_objects(key, tail(paths), cons(raw, acc))
        }
    }
}

/// Actor worker authenticating plan .xao2 object files in parallel until receiving nil shutdown (catching I/O traps cleanly).
// !caps: (!fs-ro !actors !try)
pub fn xal_plan_obj_worker(parent: Val, key: Val) -> Val {
    let cont = {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            None => {
                None
            }
            job => {
                let r = xa_try(
                    (|| {
                        xal_read_authentic_notry(key, tail(job))
                    })
                );
                let raw = (if al_eq(al_at(r, 0), sym("ok")) { al_at(r, 1) } else { None });
                send(parent, vec![sym("ok"), self_(), head(job), raw]);
                true
            }
        }
    };
    if al_truthy(cont) {
        xal_plan_obj_worker(parent, key)
    } else {
        None
    }
}

/// Spawn n actor workers for parallel plan-object HMAC authentication.
// !caps: (!fs-ro !actors !try)
pub fn xal_spawn_plan_workers(parent: Val, key: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xal_spawn_plan_workers(parent, key, al_wrap((n - 1)), cons(spawn(xal_plan_obj_worker, vec![parent, key]), acc))
    }
}

/// Coordinator loop feeding indexed plan object paths to workers and collecting authenticated byte buffers.
// !caps: !actors
pub fn xal_plan_pool_loop(rem_jobs: Val, pending: Val, res_map: Val) -> Val {
    if (pending <= 0) {
        res_map
    } else {
        let msg = {
            let __xar_msg = recv(); // recv-match
            if (is_vec(__xar_msg) && __xar_msg.len() == 4 && (__xar_msg[0] == sym("ok"))) {
                let wpid = __xar_msg[1];
                let idx = __xar_msg[2];
                let raw = __xar_msg[3];
                vec![wpid, idx, raw]
            } else {
                None
            }
        };
        let wpid = al_at(msg, 0);
        let idx = al_at(msg, 1);
        let raw = al_at(msg, 2);
        let nmap = map_put(res_map, idx, raw);
        if rem_jobs.is_none() {
            send(wpid, None);
            xal_plan_pool_loop(None, al_wrap((pending - 1)), nmap)
        } else {
            send(wpid, head(rem_jobs));
            xal_plan_pool_loop(tail(rem_jobs), pending, nmap)
        }
    }
}

/// Build indexed `(idx . path)` jobs for parallel plan-object authentication.
pub fn xal_mk_idx_path_jobs(paths: Val, idx: Val, acc: Val) -> Val {
    if paths.is_none() {
        reverse(acc)
    } else {
        xal_mk_idx_path_jobs(tail(paths), al_wrap((idx + 1)), cons(cons(idx, head(paths)), acc))
    }
}

/// Reassemble indexed plan-object byte buffers in exact order, returning `(values nil nil)` if any failed auth.
pub fn xal_collect_plan_raws(res_map: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        (reverse(acc), true)
    } else {
        let raw = res_map.get(i);
        if raw.is_none() {
            (None, None)
        } else {
            xal_collect_plan_raws(res_map, al_wrap((i + 1)), n, cons(raw, acc))
        }
    }
}

/// Authenticate every plan object. Only dispatch actors when count and byte volume justify copying results.
// local
// !caps: (!fs-ro !actors !try)
fn xal_read_plan_objects_par(key: String, paths: XalStrList, workers: i64, parallel_work: bool) -> Val {
    let n = xal_list_len(paths);
    if ((!al_truthy(parallel_work)) || (workers <= 1) || (n < 16)) {
        xal_read_plan_objects(key, paths, None)
    } else {
        let jobs = xal_mk_idx_path_jobs(paths, 0, None);
        let nw = xal_min2(workers, n);
        let pids = xal_spawn_plan_workers(self_(), key, nw, None);
        let (rem, pend) = xal_dispatch_init(pids, jobs, 0);
        let res_map = xal_plan_pool_loop(rem, pend, HashMap::new());
        xal_collect_plan_raws(res_map, 0, n, None)
    }
}

/// Atomically write a cached artifact and its mode-0600 HMAC-SHA256 sidecar tag.
// !caps: (!io !fs)
pub fn xal_atomic_write_auth_ts(key: String, data: String, path: String, mode: i64, tag: String, ts: String) -> bool {
    if al_truthy(xal_atomic_write_ts(data, path, mode, tag, ts)) {
        xal_atomic_write_ts(hmac_sha256(key, xal_mac_msg(path, data)), xal_mac_path(path), 384, concat(tag, "m"), ts)
    } else {
        None
    }
}

/// Atomically write an authenticated cache artifact and sidecar tag using a fresh timestamp.
// !caps: (!io !fs)
pub fn xal_atomic_write_auth(key: String, data: String, path: String, mode: i64, tag: String) -> bool {
    xal_atomic_write_auth_ts(key, data, path, mode, tag, sys_time_ns().to_string())
}

/// Return a POSIX shell snippet setting $me to effective UID via /proc/self/status with /usr/bin/id fallback.
pub fn xal_sh_me_script() -> String {
    "me=; if [ -r /proc/self/status ]; then while IFS= read -r _sl; do case $_sl in Uid:*) set -- $_sl; me=$3; break;; esac; done < /proc/self/status; fi; [ -n \"$me\" ] || me=$(/usr/bin/id -u); "
}

/// Return the POSIX shell definitions of pgdecide() and pgsafe() (single source of truth audited by xat-pg-fixtures-script).
pub fn xal_pgsafe_defs_script() -> String {
    concat("pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; ", "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; ", "")
}

/// Return the POSIX shell guard validating ancestor ownership and non-world/group-writable permissions (with UPG check) using one batched stat call.
pub fn xal_check_ancestors_script() -> Val {
    concat(xal_pgsafe_defs_script(), "set --; parent=$directory; while :; do ", "if [ -e \"$parent\" ]; then set -- \"$@\" \"$parent\"; fi; ", "[ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; ", "if [ $# -gt 0 ]; then _st=$(/usr/bin/stat -c '%u %a' -- \"$@\"); _nl=$(printf '\\n_'); _nl=${_nl%_}; ", "for _p do _ln=${_st%%\"$_nl\"*}; _st=${_st#*\"$_nl\"}; owner=${_ln%% *}; mode=${_ln#* }; ", "[ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; ", "[ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pgsafe \"$_p\" \"$mode\"; done; fi; ")
}

/// Return the shell script that verifies/generates the per-user 0600 XAO HMAC key outside the cache directory.
pub fn xal_cache_secret_script() -> String {
    concat("set -eu; PATH=/usr/bin:/bin; umask 077; ", xal_sh_me_script(), "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; kd=${kf%/*}; kd=${kd:-/}; ", "else kd=${XDG_CONFIG_HOME:-${HOME:?HOME not set}/.config}/alien; kf=$kd/xao-cache.key; fi; ", "case $kf in /*) ;; *) exit 1;; esac; while [ \"${kd%/}\" != \"$kd\" ] && [ \"$kd\" != / ]; do kd=${kd%/}; done; [ ! -L \"$kd\" ]; directory=$(/usr/bin/realpath -m -- \"$kd\"); ", xal_check_ancestors_script(), "if [ -z \"${ALIEN_XAO_KEY_FILE:-}\" ] && [ ! -d \"$directory\" ]; then /usr/bin/mkdir -p -- \"$directory\"; fi; kd=$directory; kf=$kd/${kf##*/}; ", "[ -d \"$kd\" ] && [ ! -L \"$kd\" ]; ", "if [ ! -e \"$kf\" ] && [ ! -L \"$kf\" ]; then t=$(/usr/bin/mktemp -- \"$kd/.key.XXXXXX\"); ", "head -c 32 /dev/urandom | od -An -v -tx1 | tr -d ' \\n' > \"$t\"; { mv -n -- \"$t\" \"$kf\" || true; }; rm -f -- \"$t\"; fi; ", "[ -f \"$kf\" ] && [ ! -L \"$kf\" ]; ", "_ks=$(/usr/bin/stat -c '%u %a %h' -- \"$kd\" \"$kf\"); _nl=$(printf '\\n_'); _nl=${_nl%_}; ", "_l1=${_ks%%\"$_nl\"*}; _l2=${_ks#*\"$_nl\"}; ", "set -- $_l1; [ \"$1\" = \"$me\" ]; [ $((0$2 & 022)) -eq 0 ]; ", "set -- $_l2; [ \"$1\" = \"$me\" ]; [ $((0$2 & 077)) -eq 0 ]; [ \"$3\" = 1 ]; ", "k=$(/usr/bin/cat -- \"$kf\"); [ ${#k} -ge 32 ]; printf '%s\\0%s' \"$kf\" \"$k\"")
}

/// Returns (values secret-or-nil key-path-or-nil err-or-nil)
/// Establish or load the private per-user HMAC cache key and return both the secret and its file path.
// !caps: !exec
pub fn xal_resolve_cache_secret_with_path() -> Val {
    let res = sys_exec(vec!["/bin/sh", "-c", xal_cache_secret_script()], "");
    let out = head(tail(res));
    let nul = (if (head(res) == 0) { bytes_find_byte(out, 0, 0) } else { -1 });
    if ((head(res) == 0) && (nul > 0) && (al_wrap((out.len() - al_wrap((nul + 1)))) >= 32)) {
        ((&out[al_wrap((nul + 1))..out.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&out[0..nul] /* approximate: byte-string sub, panics off a UTF-8 boundary */), None)
    } else {
        (None, None, concat("Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory): ", xal_tail_str(nth(2, res), 300)))
    }
}

/// Returns (values secret-or-nil err-or-nil)
/// Establish or load the private per-user HMAC cache key, discarding its file path.
// !caps: !exec
pub fn xal_resolve_cache_secret() -> Val {
    let (secret, _kp, err) = xal_resolve_cache_secret_with_path();
    (secret, err)
}

/// Verify output ancestor permissions and create a private 0700 staging directory beside the final ELF path.
// !caps: (!fs !exec)
pub fn xal_output_staging(path: String) -> Val {
    let dir = xal_path_dirname(path);
    let check = concat("set -eu; umask 077; directory=$(/usr/bin/realpath -m -- \"$1\"); ", xal_sh_me_script(), xal_check_ancestors_script(), "[ -d \"$directory\" ] || /usr/bin/mkdir -p -- \"$directory\"; ", "exec /usr/bin/mktemp -d -- \"$directory/.alien-xao.XXXXXXXX\"");
    let res = sys_exec(vec!["/bin/sh", "-c", check, "_", dir], "");
    let out = head(tail(res));
    if ((!(head(res) == 0)) || (out.len() < 2)) {
        (None, "Cannot stage XAO output under an untrusted or inaccessible directory")
    } else {
        ((&out[0..al_wrap((out.len() - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), None)
    }
}

/// Remove an empty staging directory via /bin/rmdir (falling back to /bin/rm -rf if files remain).
// !caps: !exec
pub fn xal_rm_empty_stage(dir: Val) -> Val {
    if (al_truthy(dir) && (dir.len() > 0)) {
        let r = sys_exec(vec!["/bin/rmdir", "--", dir], "");
        if (head(r) == 0) {
            None
        } else {
            xal_rm_temp_dir(dir)
        }
    } else {
        None
    }
}

/// Write the linked ELF64 executable (mode 0755) into a trusted staging dir and atomically rename it into place.
// !caps: (!fs !exec !try)
pub fn xal_publish_elf(data: String, path: String) -> bool {
    let (staging, err) = xal_output_staging(path);
    if al_truthy(err) {
        None
    } else {
        let file = xal_path_join(staging, "elf");
        let destination = xal_path_join(xal_path_dirname(staging), xal_path_basename(path));
        let written = xa_try(
            (|| {
                bytes_write_file(data, file, 493)
            })
        );
        let published = (if al_eq(al_at(written, 0), sym("ok")) { sys_rename(file, destination) } else { None });
        xal_rm_empty_stage(staging);
        published
    }
}

/// Publish a linked ELF64 binary using preflight-verified private dir (zero forks) or pre-created staging dir.
// !caps: (!fs !exec !try)
pub fn xal_publish_elf_with_stage(data: Val, path: Val, stage_info: Val) -> Val {
    if stage_info.is_none() {
        xal_publish_elf(data, path)
    } else if al_eq(al_at(stage_info, 0), sym("priv")) {
        let odir = al_at(stage_info, 1);
        let ts = al_at(stage_info, 2);
        let base = xal_path_basename(path);
        let dest = xal_path_join(odir, base);
        let tmp = xal_path_join(odir, concat(".tmp_elf_", ts, "_", (&xal_hash16(base)[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */)));
        let written = xa_try(
            (|| {
                bytes_write_file(data, tmp, 493)
            })
        );
        if (al_eq(al_at(written, 0), sym("ok")) && al_truthy(sys_rename(tmp, dest))) {
            true
        } else {
            sys_unlink(tmp);
            None
        }
    } else {
        let staging = al_at(stage_info, 1);
        let file = xal_path_join(staging, "elf");
        let destination = xal_path_join(xal_path_dirname(staging), xal_path_basename(path));
        let written = xa_try(
            (|| {
                bytes_write_file(data, file, 493)
            })
        );
        let published = (if al_eq(al_at(written, 0), sym("ok")) { sys_rename(file, destination) } else { None });
        xal_rm_empty_stage(staging);
        published
    }
}

/// Map a 4-bit nibble (0..15) to its lowercase hexadecimal digit string.
pub fn xal_hex_ch(n: i64) -> String {
    match n {
        0 => {
            "0"
        }
        1 => {
            "1"
        }
        2 => {
            "2"
        }
        3 => {
            "3"
        }
        4 => {
            "4"
        }
        5 => {
            "5"
        }
        6 => {
            "6"
        }
        7 => {
            "7"
        }
        8 => {
            "8"
        }
        9 => {
            "9"
        }
        10 => {
            "a"
        }
        11 => {
            "b"
        }
        12 => {
            "c"
        }
        13 => {
            "d"
        }
        14 => {
            "e"
        }
        _ => {
            "f"
        }
    }
}

/// Format a 32-bit unsigned integer as an 8-character lowercase hexadecimal string.
pub fn xal_u32_hex8(u: i64) -> String {
    bytes_concat(
        vec![
            xal_hex_ch(((u >> 28) & 15)),
            xal_hex_ch(((u >> 24) & 15)),
            xal_hex_ch(((u >> 20) & 15)),
            xal_hex_ch(((u >> 16) & 15)),
            xal_hex_ch(((u >> 12) & 15)),
            xal_hex_ch(((u >> 8) & 15)),
            xal_hex_ch(((u >> 4) & 15)),
            xal_hex_ch((u & 15))
        ]
    )
}

/// Pack one byte's two lowercase hex digits into a little-endian 16-bit word.
// local
fn xal_hex_pair_word(b: i64) -> i64 {
    let digits = "0123456789abcdef";
    let hi = al_at(digits, (b >> 4));
    let lo = al_at(digits, (b & 15));
    (hi | al_wrap((lo << 8)))
}

/// Encode pairs of digest bytes with a single string allocation per four hex digits.
// local
fn xal_digest_hex_loop(d: String, i: i64, n: i64, acc: XalStrList) -> String {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let a = xal_hex_pair_word(al_at(d, i));
        let b = xal_hex_pair_word(al_at(d, al_wrap((i + 1))));
        let four = bytes_u32((a | al_wrap((b << 16))));
        xal_digest_hex_loop(d, al_wrap((i + 2)), n, cons(four, acc))
    }
}

/// Compute the full 64-character lowercase SHA-256 hex digest of a byte string.
pub fn xal_hash16(s: String) -> String {
    xal_digest_hex_loop(sha256(s), 0, 32, None)
}

/// Return the 8-hex-char prefix of a string's SHA-256 digest for compact artifact naming.
pub fn xal_hash8(s: String) -> String {
    xal_digest_hex_loop(sha256(s), 0, 4, None)
}

/// SHA-256 over an unambiguous (u64 length-prefixed) encoding of the parts.
pub fn xal_hash16_multi_loop(xs: XalStrList, acc: XalStrList) -> String {
    if xs.is_none() {
        xal_hash16(bytes_concat(reverse(acc)))
    } else {
        xal_hash16_multi_loop(tail(xs), cons(head(xs), cons(bytes_u64(head(xs).len()), acc)))
    }
}

/// Compute a length-prefixed SHA-256 content identity over a list of byte strings.
pub fn xal_hash16_multi(xs: XalStrList) -> String {
    xal_hash16_multi_loop(xs, None)
}

/// Hash a string with SHA-256 and return its lowercase hex digest.
pub fn xal_sha256_hex(s: String) -> String {
    xal_hash16(s)
}

/// Encode a list of strings with '<len>:<bytes>\n' framing for unambiguous multi-part hashing.
pub fn xal_frame_parts_loop(xs: XalStrList, acc: XalStrList) -> String {
    if xs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let x = head(xs);
        xal_frame_parts_loop(tail(xs), cons("\n", cons(x, cons(":", cons(x.len().to_string(), acc)))))
    }
}

/// Compute an unambiguous SHA-256 hex digest over framed multi-part inputs.
pub fn xal_sha256_multi_hex(xs: XalStrList) -> String {
    xal_sha256_hex(xal_frame_parts_loop(xs, None))
}

/// Decode one ASCII hex digit byte to 0..15, or -1 if invalid.
pub fn xal_hex_nib(c: i64) -> i64 {
    if ((c >= 48) && (c <= 57)) {
        al_wrap((c - 48))
    } else if ((c >= 97) && (c <= 102)) {
        al_wrap((c - 87))
    } else if ((c >= 65) && (c <= 70)) {
        al_wrap((c - 55))
    } else {
        -1
    }
}

/// Decode the remaining (<8 hex chars) byte pairs at the end of a hex-encoded XAO1 section.
pub fn xal_hex_dec_tail(s: String, i: i64, end: i64, acc: XalStrList) -> Val {
    if (i >= end) {
        (bytes_concat(reverse(acc)), None)
    } else {
        let hi = xal_hex_nib(al_at(s, i));
        let lo = xal_hex_nib(al_at(s, al_wrap((i + 1))));
        if ((hi < 0) || (lo < 0)) {
            (None, "Invalid hex digit")
        } else {
            xal_hex_dec_tail(s, al_wrap((i + 2)), end, cons(bytes_byte((al_wrap((hi << 4)) | lo)), acc))
        }
    }
}

/// Fast-path decode 8 hex digits (4 bytes) per iteration into little-endian u32 chunks.
pub fn xal_hex_dec_u32(s: String, i: i64, lim: i64, end: i64, acc: XalStrList) -> Val {
    if (i > lim) {
        xal_hex_dec_tail(s, i, end, acc)
    } else {
        let n0 = xal_hex_nib(al_at(s, i));
        let n1 = xal_hex_nib(al_at(s, al_wrap((i + 1))));
        let n2 = xal_hex_nib(al_at(s, al_wrap((i + 2))));
        let n3 = xal_hex_nib(al_at(s, al_wrap((i + 3))));
        let n4 = xal_hex_nib(al_at(s, al_wrap((i + 4))));
        let n5 = xal_hex_nib(al_at(s, al_wrap((i + 5))));
        let n6 = xal_hex_nib(al_at(s, al_wrap((i + 6))));
        let n7 = xal_hex_nib(al_at(s, al_wrap((i + 7))));
        if ((((n0 | n1) | (n2 | n3)) | ((n4 | n5) | (n6 | n7))) < 0) {
            (None, "Invalid hex digit")
        } else {
            let b0 = (al_wrap((n0 << 4)) | n1);
            let b1 = (al_wrap((n2 << 4)) | n3);
            let b2 = (al_wrap((n4 << 4)) | n5);
            let b3 = (al_wrap((n6 << 4)) | n7);
            let w = (b0 | (al_wrap((b1 << 8)) | (al_wrap((b2 << 16)) | al_wrap((b3 << 24)))));
            xal_hex_dec_u32(s, al_wrap((i + 8)), lim, end, cons(bytes_u32(w), acc))
        }
    }
}

/// Decode an even-length hex slice [start, end) into raw section bytes.
pub fn xal_hex_decode(s: String, start: i64, end: i64) -> Val {
    let len_2 = al_wrap((end - start));
    if (len_2 == 0) {
        ("", None)
    } else if (!((len_2 & 1) == 0)) {
        (None, "Odd-length hex string")
    } else {
        xal_hex_dec_u32(s, start, al_wrap((end - 8)), end, None)
    }
}

/// Tail-recursively encode raw section bytes into lowercase hexadecimal.
pub fn xal_hex_enc_loop(s: String, i: i64, n: i64, acc: XalStrList) -> String {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let b = al_at(s, i);
        xal_hex_enc_loop(s, al_wrap((i + 1)), n, cons(xal_hex_ch((b & 15)), cons(xal_hex_ch((b >> 4)), acc)))
    }
}

/// Encode a binary string into lowercase hexadecimal for XAO1 ASCII serialization.
pub fn xal_hex_encode(s: String) -> String {
    xal_hex_enc_loop(s, 0, s.len(), None)
}

/// Parse unsigned decimal digits within a slice, guarding against fixnum overflow.
pub fn xal_parse_int_digits(s: String, i: i64, end: i64, acc: i64) -> Val {
    if (i >= end) {
        (acc, true)
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            if (acc > 100000000000000) {
                (0, None)
            } else {
                xal_parse_int_digits(s, al_wrap((i + 1)), end, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
            }
        } else {
            (0, None)
        }
    }
}

/// Parse an optional-sign decimal integer directly from a string slice without allocating substrings.
pub fn xal_parse_int_slice(s: String, start: i64, end: i64) -> Val {
    if (start >= end) {
        (0, None)
    } else if (al_at(s, start) == 45) {
        if (al_wrap((start + 1)) == end) {
            (0, None)
        } else {
            let (v, ok) = xal_parse_int_digits(s, al_wrap((start + 1)), end, 0);
            if al_truthy(ok) {
                (al_wrap((0 - v)), true)
            } else {
                (0, None)
            }
        }
    } else {
        xal_parse_int_digits(s, start, end, 0)
    }
}

/// Check that every byte in [i, end) is an ASCII decimal digit.
pub fn xal_all_digits_slice(s: String, i: i64, end: i64) -> bool {
    if (i >= end) {
        true
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xal_all_digits_slice(s, al_wrap((i + 1)), end)
        } else {
            None
        }
    }
}

/// Test whether slice [start, end) syntactically represents an optional-sign decimal integer.
pub fn xal_is_int_slice(s: String, start: i64, end: i64) -> bool {
    if (start >= end) {
        None
    } else if (al_at(s, start) == 45) {
        if (al_wrap((start + 1)) < end) {
            xal_all_digits_slice(s, al_wrap((start + 1)), end)
        } else {
            None
        }
    } else {
        xal_all_digits_slice(s, start, end)
    }
}

/// Parse unsigned decimal digits up to the signed 61-bit fixnum maximum for capability/uniqueness masks.
pub fn xal_parse_u60_digits(s: String, i: i64, end: i64, acc: i64) -> Val {
    if (i >= end) {
        (acc, true)
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            let d = al_wrap((c - 48));
            if ((acc > 115292150460684697) || ((acc == 115292150460684697) && (d > 5))) {
                (0, None)
            } else {
                xal_parse_u60_digits(s, al_wrap((i + 1)), end, al_wrap((al_wrap((acc * 10)) + d)))
            }
        } else {
            (0, None)
        }
    }
}

/// Parse a non-negative 60-bit mask integer directly from a string slice.
pub fn xal_parse_u60_slice(s: String, start: i64, end: i64) -> Val {
    if (start >= end) {
        (0, None)
    } else {
        xal_parse_u60_digits(s, start, end, 0)
    }
}

/// Detect whether obj-id uses the per-unit local symbol prefix ('o..._') separating private symbols from globals.
pub fn xal_obj_has_local_pfx(obj_id: String) -> bool {
    let n = obj_id.len();
    (
        (n >= 3) &&
        (
            (!(obj_id == "_runtime")) &&
            ((al_at(obj_id, 0) == 111) && (al_at(obj_id, al_wrap((n - 1))) == 95))
        )
    )
}

/// Check whether a symbol name ends with '_body' (used to identify internal tail-entry labels).
pub fn xal_body_suffix_p(sym_2: String) -> bool {
    let n = sym_2.len();
    (if (n >= 5) { string_eq_at(sym_2, al_wrap((n - 5)), "_body") } else { None })
}

/// Every compiler-emitted public function has a corresponding closure.
/// Older XAO1 compilers also emitted tail entries under xfn:*_body.
pub fn xal_body_name_closures(defs: Vec<XalStrIntPair>, acc: XalStrSet) -> XalStrSet {
    if defs.is_none() {
        acc
    } else {
        let sym_2 = head(head(defs));
        xal_body_name_closures(tail(defs), if (al_truthy(string_eq_at(sym_2, 0, "xclo:")) && al_truthy(xal_body_suffix_p(sym_2))) {
            map_put(acc, sym_2, true)
        } else {
            acc
        })
    }
}

/// Test whether a symbol belongs exclusively to this object unit via its obj-id prefix.
pub fn xal_is_private_sym(sym_2: String, obj_id: String, has_pfx: bool) -> bool {
    (if al_truthy(has_pfx) { string_eq_at(sym_2, 0, obj_id) } else { None })
}

/// Identify unit-private .text labels (xbody:* and unexported xfn:*_body tail entries).
pub fn xal_is_private_text_sym(sym_2: String, body_closures: XalStrSet) -> bool {
    al_or(
        string_eq_at(sym_2, 0, "xbody:"),
        || if al_truthy(string_eq_at(sym_2, 0, "xfn:")) {
            if al_truthy(xal_body_suffix_p(sym_2)) {
                (!(body_closures.contains_key(concat("xclo:", xal_slice_opt(sym_2, 4, sym_2.len())))))
            } else {
                None
            }
        } else {
            None
        }
    )
}

/// Split defs into (global-defs-bin, updated-loc-map) where loc-map[sym] = 0x80000000 | (sec<<29) | off
pub fn xal_split_defs_loop(defs: Vec<XalStrIntPair>, obj_id: String, has_pfx: bool, sec: i64, sec_len: i64, loc_map: XalIntMap, body_closures: Val, gacc: XalStrList) -> Vec<Val> {
    if defs.is_none() {
        vec![(if gacc.is_none() { "" } else { bytes_concat(reverse(gacc)) }), loc_map]
    } else {
        let d = head(defs);
        let sym_2 = head(d);
        let off = tail(d);
        if ((off < 0) ||
            (off > sec_len) ||
            (off >= 536870912) ||
            (((sec == 1) || (sec == 2)) && (sec_len == 0))) {
            panic!("{}", concat("Object ", obj_id, ": def ", sym_2, " offset ", off.to_string(), " out of range"));
        } else if (al_truthy(xal_is_private_sym(sym_2, obj_id, has_pfx)) ||
            ((sec == 0) && al_truthy(xal_is_private_text_sym(sym_2, body_closures)))) {
            let code = (2147483648 | (al_wrap((sec << 29)) | off));
            xal_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, map_put(loc_map, sym_2, code), body_closures, gacc)
        } else {
            xal_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, loc_map, body_closures, cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(off), gacc))))
        }
    }
}

/// Partition section definitions into packed global defs binary and a local target-code map.
pub fn xal_split_defs(defs: Vec<XalStrIntPair>, obj_id: String, has_pfx: bool, sec: i64, sec_len: i64, loc_map: XalIntMap, body_closures: Val) -> Val {
    let r = xal_split_defs_loop(defs, obj_id, has_pfx, sec, sec_len, loc_map, body_closures, None);
    (al_at(r, 0), al_at(r, 1))
}

/// Split cdata defs into (other-global-defs-bin, xclo-defs-bin, updated-loc-map, local-xclo-map)
pub fn xal_split_cdata_defs_loop(defs: Vec<XalStrIntPair>, obj_id: String, has_pfx: bool, clen: i64, loc_map: XalIntMap, xclo_map: XalIntMap, gacc: XalStrList, xacc: XalStrList) -> Vec<Val> {
    if defs.is_none() {
        vec![
            (if gacc.is_none() { "" } else { bytes_concat(reverse(gacc)) }),
            (if xacc.is_none() { "" } else { bytes_concat(reverse(xacc)) }),
            loc_map,
            xclo_map
        ]
    } else {
        let d = head(defs);
        let sym_2 = head(d);
        let off = tail(d);
        if ((off < 0) || (off > clen) || (off >= 536870912) || (clen == 0)) {
            panic!("{}", concat("Object ", obj_id, ": CDATA_DEF ", sym_2, " offset ", off.to_string(), " out of range"));
        } else if al_truthy(xal_is_private_sym(sym_2, obj_id, has_pfx)) {
            let code = (2147483648 | (1610612736 | off));
            xal_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, map_put(loc_map, sym_2, code), xclo_map, gacc, xacc)
        } else if ((sym_2.len() >= 5) && al_truthy(string_eq_at(sym_2, 0, "xclo:"))) {
            xal_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, map_put(xclo_map, sym_2, off), gacc, cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(off), xacc))))
        } else {
            xal_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, xclo_map, cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(off), gacc))), xacc)
        }
    }
}

/// Partition .cdata defs into global defs, deferred xclo:* closure defs, and unit-local offset maps.
pub fn xal_split_cdata_defs(defs: Vec<XalStrIntPair>, meta: Vec<Val>, loc_map: XalIntMap) -> Val {
    let r = xal_split_cdata_defs_loop(defs, al_at(meta, 0), al_at(meta, 1), al_at(meta, 2), loc_map, HashMap::new(), None, None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
}

/// Resolve relocations against local target codes or intern external symbol names into dense indices.
pub fn xal_intern_rels_loop(rels: Vec<XalIntStrPair>, loc_map: XalIntMap, smap: XalIntMap, srev: XalStrList, cnt: i64, out: Vec<XalIntPair>) -> Vec<Val> {
    if rels.is_none() {
        vec![reverse(out), smap, srev, cnt]
    } else {
        let r = head(rels);
        let off = head(r);
        let sym_2 = tail(r);
        let lv = loc_map.get(sym_2);
        if al_truthy(lv) {
            xal_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, lv), out))
        } else {
            let sv = smap.get(sym_2);
            if al_truthy(sv) {
                xal_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, sv), out))
            } else {
                xal_intern_rels_loop(tail(rels), loc_map, map_put(smap, sym_2, cnt), cons(sym_2, srev), al_wrap((cnt + 1)), cons(cons(off, cnt), out))
            }
        }
    }
}

/// Intern a section's relocations into local target codes and external symbol table indices.
pub fn xal_intern_rels(rels: Vec<XalIntStrPair>, loc_map: XalIntMap, smap: XalIntMap, srev: XalStrList, cnt: i64) -> Val {
    let r = xal_intern_rels_loop(rels, loc_map, smap, srev, cnt, None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
}

/// Serialize sorted (offset . target_code) relocation pairs into packed 8-byte binary records.
pub fn xal_pack_rel_pairs_loop(rps: Vec<XalIntPair>, acc: XalStrList) -> String {
    if rps.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let p = head(rps);
        xal_pack_rel_pairs_loop(tail(rps), cons(bytes_u32(tail(p)), cons(bytes_u32(head(p)), acc)))
    }
}

/// Sort x86-64 relocations by offset and pack them into the XAO7 binary relocation table.
pub fn xal_pack_rel_pairs(rps: Vec<XalIntPair>) -> String {
    if rps.is_none() {
        ""
    } else {
        xal_pack_rel_pairs_loop(xal_sort_by_car_fx(rps), None)
    }
}

/// Pair each AArch64 relocation with its low 29-bit byte offset so sorting ignores the 3-bit kind tag.
pub fn xal_tag_off29<V>(rps: Vec<(i64, V)>, acc: Vec<(i64, (i64, V))>) -> Vec<(i64, (i64, V))> {
    if rps.is_none() {
        reverse(acc)
    } else {
        let p = head(rps);
        xal_tag_off29(tail(rps), cons(cons((head(p) & 536870911), p), acc))
    }
}

/// Strip temporary 29-bit sort keys after ordering AArch64 relocations by byte offset.
pub fn xal_untag_rel_pairs<V>(tagged: Vec<(i64, V)>, acc: Vec<V>) -> Vec<V> {
    if tagged.is_none() {
        reverse(acc)
    } else {
        xal_untag_rel_pairs(tail(tagged), cons(tail(head(tagged)), acc))
    }
}

/// Sort AArch64 relocations by low-29-bit offset and pack them into the XAO7 relocation table.
pub fn xal_pack_rel_pairs_a64(rps: Vec<XalIntPair>) -> String {
    if rps.is_none() {
        ""
    } else {
        xal_pack_rel_pairs_loop(xal_untag_rel_pairs(xal_sort_by_car_fx(xal_tag_off29(rps, None)), None), None)
    }
}

/// Serialize interned external symbol names into u32-length-prefixed binary records.
pub fn xal_pack_syms_loop(syms: XalStrList, acc: XalStrList) -> String {
    if syms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = head(syms);
        xal_pack_syms_loop(tail(syms), cons(s, cons(bytes_u32(s.len()), acc)))
    }
}

/// Parse an '@cdata+<off>' reference into a validated .cdata byte offset (or nil if sym is not an @cdata+ token).
pub fn xal_parse_cdata_ref(sym_2: String, clen: i64, need: i64) -> Val {
    if ((sym_2.len() >= 7) && al_truthy(string_eq_at(sym_2, 0, "@cdata+"))) {
        let (off, ok) = xal_parse_int_slice(sym_2, 7, sym_2.len());
        if (al_truthy(ok) && (off >= 0) && (al_wrap((off + need)) <= clen)) {
            off
        } else {
            panic!("{}", concat("Malformed @cdata offset: ", sym_2));
        }
    } else {
        None
    }
}

/// Pack EXPORT entries, replacing local xclo/cstr symbols (and @cdata+<off> refs) with validated direct .cdata offsets.
pub fn xal_pack_exports_loop(exps: XalVecList, loc_map: XalIntMap, xclo_map: XalIntMap, clen: i64, acc: XalStrList) -> String {
    if exps.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let e = head(exps);
        let fn_ = al_at(e, 0);
        let clo = al_at(e, 1);
        let cstr = al_at(e, 2);
        let ar = al_at(e, 3);
        let a0 = cons(fn_, cons(bytes_u32(fn_.len()), acc));
        let xoff0 = xal_parse_cdata_ref(clo, clen, 16);
        let xoff = (if xoff0.is_none() { xclo_map.get(clo) } else { xoff0 });
        let a1 = (if xoff.is_none() { cons(clo, cons(bytes_u32(clo.len()), cons(bytes_u32(4294967295), a0))) } else { (if ((xoff >= 0) && (al_wrap((xoff + 16)) <= clen)) { cons(bytes_u32(xoff), a0) } else { panic!("{}", concat("Malformed EXPORT local closure offset: ", clo)) }) });
        let coff0 = xal_parse_cdata_ref(cstr, clen, 8);
        let lv = (if coff0.is_none() { loc_map.get(cstr) } else { None });
        if (!coff0.is_none()) {
            xal_pack_exports_loop(tail(exps), loc_map, xclo_map, clen, cons(bytes_u32(ar), cons(bytes_u32(coff0), a1)))
        } else if (al_truthy(lv) && (((lv >> 29) & 3) == 3)) {
            let coff = (lv & 536870911);
            if ((coff >= 0) && (al_wrap((coff + 8)) <= clen)) {
                xal_pack_exports_loop(tail(exps), loc_map, xclo_map, clen, cons(bytes_u32(ar), cons(bytes_u32(coff), a1)))
            } else {
                panic!("{}", concat("Malformed EXPORT local cstring offset: ", cstr));
            }
        } else {
            xal_pack_exports_loop(tail(exps), loc_map, xclo_map, clen, cons(bytes_u32(ar), cons(cstr, cons(bytes_u32(cstr.len()), cons(bytes_u32(4294967295), a1)))))
        }
    }
}

/// Check whether a .text definition list defines '_start', identifying the runtime object.
pub fn xal_has_start_def(defs: Vec<XalStrIntPair>) -> bool {
    if defs.is_none() {
        None
    } else if (caar(defs) == "_start") {
        true
    } else {
        xal_has_start_def(tail(defs))
    }
}

/// Serialize a sorted string->u64 map into packed binary [u32 slen, name, u64 val] entries.
pub fn xal_pack_u64_map_loop(keys: XalStrList, mp: XalIntMap, acc: XalStrList) -> String {
    if keys.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let k = head(keys);
        xal_pack_u64_map_loop(tail(keys), mp, cons(bytes_u64(al_map_get_or(mp, k, 0)), cons(k, cons(bytes_u32(k.len()), acc))))
    }
}

/// Deterministically pack a uniqueness or capability bitmask map into canonical XAO7 binary form.
pub fn xal_pack_u64_map(mp: XalIntMap) -> String {
    let keys = map_keys(mp);
    if keys.is_none() {
        ""
    } else {
        xal_pack_u64_map_loop(xal_sort_str_list(keys), mp, None)
    }
}

/// Tail-recursively unpack [u32 slen, name, u64 val] entries into a HAMT map.
pub fn xal_unpack_u64_map_loop(bin: String, pos: i64, n: i64, mp: XalIntMap) -> XalIntMap {
    if (pos >= n) {
        mp
    } else {
        let (nm, p1) = xal_read_str_at(bin, pos);
        let val = xal_read_u64_at(bin, p1);
        xal_unpack_u64_map_loop(bin, al_wrap((p1 + 8)), n, map_put(mp, nm, val))
    }
}

/// Unpack a binary uniqueness or capability bitmask table from an XAO7 object.
pub fn xal_unpack_u64_map(bin: String) -> XalIntMap {
    if (bin.len() == 0) {
        HashMap::new()
    } else {
        xal_unpack_u64_map_loop(bin, 0, bin.len(), HashMap::new())
    }
}

/// Build a lookup map from every .cdata label to its local byte offset for compact XAO7 BTBL packing.
pub fn xal_build_cdata_off_map(defs: Vec<XalStrIntPair>, mp: XalIntMap) -> XalIntMap {
    if defs.is_none() {
        mp
    } else {
        let d = head(defs);
        xal_build_cdata_off_map(tail(defs), map_put(mp, head(d), tail(d)))
    }
}

/// Pack one BTBL closure or cstring field as a direct .cdata u32 offset (rejecting out-of-bounds local defs) or external symbol name.
pub fn xal_pack_btbl_field(sym_2: String, cmap: XalIntMap, clen: i64, need: i64, acc: XalStrList) -> XalStrList {
    if ((sym_2.len() >= 7) && al_truthy(string_eq_at(sym_2, 0, "@cdata+"))) {
        let (off, ok) = xal_parse_int_slice(sym_2, 7, sym_2.len());
        if (al_truthy(ok) && (off >= 0) && (al_wrap((off + need)) <= clen)) {
            cons(bytes_u32(off), acc)
        } else {
            panic!("{}", concat("Malformed BTBL @cdata offset: ", sym_2));
        }
    } else {
        let off = cmap.get(sym_2);
        if (!off.is_none()) {
            if ((off >= 0) && (al_wrap((off + need)) <= clen)) {
                cons(bytes_u32(off), acc)
            } else {
                panic!("{}", concat("Malformed BTBL local .cdata offset: ", sym_2));
            }
        } else {
            cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(4294967295), acc)))
        }
    }
}

/// Pack BTBL (clo . cstr) pairs into compact XAO7 binary records.
pub fn xal_pack_btbl_loop(btbl: Vec<XalStrPair>, cmap: XalIntMap, clen: i64, acc: XalStrList) -> String {
    if btbl.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let e = head(btbl);
        let __th_1 = acc;
        let __th_2 = xal_pack_btbl_field(head(e), cmap, clen, 16, __th_1);
        let __th_3 = xal_pack_btbl_field(tail(e), cmap, clen, 1, __th_2);
        xal_pack_btbl_loop(tail(btbl), cmap, clen, __th_3)
    }
}

/// Assemble the 25-slot packed XaoObject vector from raw parsed sections, pre-resolving local relocs, exports, and BTBL.
pub fn xal_build_obj_full(obj_id: String, init_sym: Val, is_rt: bool, text_b: String, text_defs: Vec<XalStrIntPair>, text_rel32: Vec<XalIntStrPair>, gdata_b: String, gdata_defs: Vec<XalStrIntPair>, mdata_b: String, mdata_defs: Vec<XalStrIntPair>, cdata_b: String, cdata_defs: Vec<XalStrIntPair>, cdata_rel64: Vec<XalIntStrPair>, exports: XalVecList, is_a64: bool, btbl: Vec<XalStrPair>, user_text_end: Val) -> Vec<Val> {
    let rt = if al_truthy(is_rt) {
        is_rt
    } else {
        if (obj_id == "_runtime") {
            true
        } else {
            if (obj_id == "rt") {
                true
            } else {
                (if (obj_id == "runtime") { true } else { xal_has_start_def(text_defs) })
            }
        }
    };
    let has_pfx = (if (!al_truthy(rt)) { xal_obj_has_local_pfx(obj_id) } else { None });
    let clen = cdata_b.len();
    let cmap = if btbl.is_none() {
        HashMap::new()
    } else {
        xal_build_cdata_off_map(cdata_defs, HashMap::new())
    };
    let (td_bin, lm1) = xal_split_defs(text_defs, obj_id, has_pfx, 0, text_b.len(), HashMap::new(), xal_body_name_closures(cdata_defs, HashMap::new()));
    let (gd_bin, lm2) = xal_split_defs(gdata_defs, obj_id, has_pfx, 1, gdata_b.len(), lm1, None);
    let (md_bin, lm3) = xal_split_defs(mdata_defs, obj_id, has_pfx, 2, mdata_b.len(), lm2, None);
    let (cd_bin, xc_bin, lm4, xclo_map) = xal_split_cdata_defs(cdata_defs, vec![obj_id, has_pfx, clen], lm3);
    let (tr_idx, smap1, srev1, cnt1) = xal_intern_rels(text_rel32, lm4, HashMap::new(), None, 0);
    let (cr_idx, _smap2, srev2, _cnt2) = xal_intern_rels(cdata_rel64, lm4, smap1, srev1, cnt1);
    vec![
        obj_id,
        init_sym,
        rt,
        text_b,
        gdata_b,
        mdata_b,
        cdata_b,
        td_bin,
        gd_bin,
        md_bin,
        cd_bin,
        (if al_truthy(is_a64) { xal_pack_rel_pairs_a64(tr_idx) } else { xal_pack_rel_pairs(tr_idx) }),
        xal_pack_rel_pairs(cr_idx),
        (if srev2.is_none() { "" } else { xal_pack_syms_loop(reverse(srev2), None) }),
        (if exports.is_none() { "" } else { xal_pack_exports_loop(exports, lm4, xclo_map, clen, None) }),
        xc_bin,
        "",
        "",
        "",
        "",
        None,
        None,
        (if al_truthy(is_a64) { true } else { None }),
        (if btbl.is_none() { "" } else { xal_pack_btbl_loop(btbl, cmap, clen, None) }),
        user_text_end
    ]
}

/// Assemble a 25-slot packed XaoObject vector with no BTBL or user-text-end metadata.
pub fn xal_build_obj_arch(obj_id: String, init_sym: Val, is_rt: bool, text_b: String, text_defs: Vec<XalStrIntPair>, text_rel32: Vec<XalIntStrPair>, gdata_b: String, gdata_defs: Vec<XalStrIntPair>, mdata_b: String, mdata_defs: Vec<XalStrIntPair>, cdata_b: String, cdata_defs: Vec<XalStrIntPair>, cdata_rel64: Vec<XalIntStrPair>, exports: XalVecList, is_a64: bool) -> Vec<Val> {
    xal_build_obj_full(obj_id, init_sym, is_rt, text_b, text_defs, text_rel32, gdata_b, gdata_defs, mdata_b, mdata_defs, cdata_b, cdata_defs, cdata_rel64, exports, is_a64, None, None)
}

/// Assemble an x86-64 XaoObject vector from raw parsed XAO1 sections.
pub fn xal_build_obj(obj_id: String, init_sym: Val, is_rt: bool, text_b: String, text_defs: Vec<XalStrIntPair>, text_rel32: Vec<XalIntStrPair>, gdata_b: String, gdata_defs: Vec<XalStrIntPair>, mdata_b: String, mdata_defs: Vec<XalStrIntPair>, cdata_b: String, cdata_defs: Vec<XalStrIntPair>, cdata_rel64: Vec<XalIntStrPair>, exports: XalVecList) -> Vec<Val> {
    xal_build_obj_full(obj_id, init_sym, is_rt, text_b, text_defs, text_rel32, gdata_b, gdata_defs, mdata_b, mdata_defs, cdata_b, cdata_defs, cdata_rel64, exports, None, None, None)
}

/// XAO2 (wire magic "XAO7" with pre-resolved local relocs, local export clo/cstr offsets, lazy xclo defs, !unique & effect cap tables, arch flag, BTBL & user_text_end)
pub fn xal_encode_xao2(obj: Vec<Val>) -> String {
    let obj_id = al_at(obj, 0);
    let init_sym = al_at(obj, 1);
    let init_s = (if al_truthy(init_sym) { init_sym } else { "" });
    let is_a64 = al_vec_get_or(obj, 22, None);
    let flags = ((if al_truthy(al_at(obj, 2)) { 1 } else { 0 }) | ((if al_truthy(init_sym) { 2 } else { 0 }) | ((if al_truthy(al_at(obj, 20)) { 4 } else { 0 }) | ((if al_truthy(al_at(obj, 21)) { 8 } else { 0 }) | (if al_truthy(is_a64) { 16 } else { 0 })))));
    let tb = al_at(obj, 3);
    let gb = al_at(obj, 4);
    let mb = al_at(obj, 5);
    let cb = al_at(obj, 6);
    let td = al_at(obj, 7);
    let gd = al_at(obj, 8);
    let md = al_at(obj, 9);
    let cd = al_at(obj, 10);
    let tr = al_at(obj, 11);
    let cr = al_at(obj, 12);
    let rs = al_at(obj, 13);
    let ex = al_at(obj, 14);
    let xc = al_at(obj, 15);
    let ue = al_at(obj, 16);
    let uc = al_at(obj, 17);
    let ce = al_at(obj, 18);
    let cc = al_at(obj, 19);
    let bt = (if (obj.len() > 23) { al_at(obj, 23) } else { "" });
    let ute = (if (obj.len() > 24) { al_at(obj, 24) } else { None });
    let ute_u32 = (if ute.is_none() { 4294967295 } else { ute });
    bytes_concat(
        vec![
            "XAO7",
            bytes_u32(flags),
            bytes_u32(obj_id.len()),
            bytes_u32(init_s.len()),
            bytes_u32(tb.len()),
            bytes_u32(gb.len()),
            bytes_u32(mb.len()),
            bytes_u32(cb.len()),
            bytes_u32(td.len()),
            bytes_u32(gd.len()),
            bytes_u32(md.len()),
            bytes_u32(cd.len()),
            bytes_u32(tr.len()),
            bytes_u32(cr.len()),
            bytes_u32(rs.len()),
            bytes_u32(ex.len()),
            bytes_u32(xc.len()),
            bytes_u32(ue.len()),
            bytes_u32(uc.len()),
            bytes_u32(ce.len()),
            bytes_u32(cc.len()),
            bytes_u32(bt.len()),
            bytes_u32(ute_u32),
            obj_id,
            init_s,
            tb,
            gb,
            mb,
            cb,
            td,
            gd,
            md,
            cd,
            tr,
            cr,
            rs,
            ex,
            xc,
            ue,
            uc,
            ce,
            cc,
            bt
        ]
    )
}

/// Return the next packed BTBL field offset, or -1 for truncated or out-of-bounds data.
pub fn xal_btbl_field_end(bin: String, pos: i64, n: i64, clen: i64, need: i64) -> i64 {
    let p1 = al_wrap((pos + 4));
    if (p1 > n) {
        -1
    } else {
        let off = bytes_u32_at(bin, pos);
        if (off == 4294967295) {
            let p2 = al_wrap((p1 + 4));
            if (p2 > n) {
                -1
            } else {
                let end = al_wrap((p2 + bytes_u32_at(bin, p1)));
                if (end <= n) {
                    end
                } else {
                    -1
                }
            }
        } else if (al_wrap((off + need)) <= clen) {
            p1
        } else {
            -1
        }
    }
}

/// Validate packed BTBL framing and local .cdata bounds before exposing an XAO7 payload.
pub fn xal_validate_btbl_bin(bin: String, pos: i64, n: i64, clen: i64) -> bool {
    if (pos == n) {
        true
    } else if (al_wrap((pos + 8)) > n) {
        None
    } else {
        let clo = bytes_u32_at(bin, pos);
        let name = bytes_u32_at(bin, al_wrap((pos + 4)));
        if ((!(clo == 4294967295)) && (!(name == 4294967295))) {
            if (al_wrap((clo + 16)) <= clen) {
                (if (name < clen) { xal_validate_btbl_bin(bin, al_wrap((pos + 8)), n, clen) } else { None })
            } else {
                None
            }
        } else {
            let p1 = xal_btbl_field_end(bin, pos, n, clen, 16);
            if (p1 < 0) {
                None
            } else {
                let p2 = xal_btbl_field_end(bin, p1, n, clen, 1);
                (if (p2 >= 0) { xal_validate_btbl_bin(bin, p2, n, clen) } else { None })
            }
        }
    }
}

/// Accept only CAP_CHECKED masks built from defined capability bits (0..9 = 1023) plus optional verified
/// effect-poly closure bit 16, which is meaningless without a non-zero capability mask. BigInt-safe range
/// guards run first so a forged 64-bit word can never reach `fxand`.
pub fn xal_cchk_mask_valid_p(v: Val) -> bool {
    (
        (v >= 0) &&
        ((v <= 131071) && (((v & 66559) == v) && (((v & 65536) == 0) || ((v & 1023) > 0))))
    )
}

/// Walk a packed CAP_CHECKED section ([u32 slen, name, u64 cmask]*) rejecting bad framing, a non-zero mask
/// high word, and any mask bit the linker never validated, so a stale or forged .xao2 cannot smuggle one in.
pub fn xal_validate_cchk_bin(bin: String, pos: i64, end: i64) -> bool {
    if (pos >= end) {
        (pos == end)
    } else if (al_wrap((pos + 4)) > end) {
        None
    } else {
        let slen = bytes_u32_at(bin, pos);
        if ((slen > 268435456) || (slen > al_wrap((end - al_wrap((pos + 4)))))) {
            None
        } else {
            let vpos = al_wrap((al_wrap((pos + 4)) + slen));
            let npos = al_wrap((vpos + 8));
            if (npos > end) {
                None
            } else {
                if (bytes_u32_at(bin, al_wrap((vpos + 4))) == 0) {
                    if al_truthy(xal_cchk_mask_valid_p(bytes_u32_at(bin, vpos))) {
                        xal_validate_cchk_bin(bin, npos, end)
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    }
}

/// Validate XAO7 magic, section lengths, user_text_end, and alignment, and slice a cached binary into a 25-slot XaoObject.
pub fn xal_decode_xao2(raw: String) -> Val {
    let n = raw.len();
    if ((n < 92) || (!(al_truthy(string_eq_at(raw, 0, "XAO7"))))) {
        panic!("{}", "Invalid XAO7 magic or truncated header");
    } else {
        let flags = bytes_u32_at(raw, 4);
        let is_a64 = (!((flags & 16) == 0));
        let l_id = xal_check_sec_len(bytes_u32_at(raw, 8), "obj_id");
        let l_in = xal_check_sec_len(bytes_u32_at(raw, 12), "init_sym");
        let l_tb = xal_check_sec_len(bytes_u32_at(raw, 16), "text");
        let l_gb = xal_check_sec_len(bytes_u32_at(raw, 20), "gdata");
        let l_mb = xal_check_sec_len(bytes_u32_at(raw, 24), "mdata");
        let l_cb = xal_check_sec_len(bytes_u32_at(raw, 28), "cdata");
        let l_td = xal_check_sec_len(bytes_u32_at(raw, 32), "text_defs");
        let l_gd = xal_check_sec_len(bytes_u32_at(raw, 36), "gdata_defs");
        let l_md = xal_check_sec_len(bytes_u32_at(raw, 40), "mdata_defs");
        let l_cd = xal_check_sec_len(bytes_u32_at(raw, 44), "cdata_defs");
        let l_tr = xal_check_sec_len(bytes_u32_at(raw, 48), "text_rel32");
        let l_cr = xal_check_sec_len(bytes_u32_at(raw, 52), "cdata_rel64");
        let l_rs = xal_check_sec_len(bytes_u32_at(raw, 56), "rel_syms");
        let l_ex = xal_check_sec_len(bytes_u32_at(raw, 60), "exports");
        let l_xc = xal_check_sec_len(bytes_u32_at(raw, 64), "xclo_defs");
        let l_ue = xal_check_sec_len(bytes_u32_at(raw, 68), "uexp");
        let l_uc = xal_check_sec_len(bytes_u32_at(raw, 72), "uchk");
        let l_ce = xal_check_sec_len(bytes_u32_at(raw, 76), "cexp");
        let l_cc = xal_check_sec_len(bytes_u32_at(raw, 80), "cchk");
        let l_bt = xal_check_sec_len(bytes_u32_at(raw, 84), "btbl");
        let ute_raw = bytes_u32_at(raw, 88);
        let ute = (if (ute_raw == 4294967295) { None } else { ute_raw });
        let p0 = 92;
        let p1 = al_wrap((p0 + l_id));
        let p2 = al_wrap((p1 + l_in));
        let p3 = al_wrap((p2 + l_tb));
        let p4 = al_wrap((p3 + l_gb));
        let p5 = al_wrap((p4 + l_mb));
        let p6 = al_wrap((p5 + l_cb));
        let p7 = al_wrap((p6 + l_td));
        let p8 = al_wrap((p7 + l_gd));
        let p9 = al_wrap((p8 + l_md));
        let p10 = al_wrap((p9 + l_cd));
        let p11 = al_wrap((p10 + l_tr));
        let p12 = al_wrap((p11 + l_cr));
        let p13 = al_wrap((p12 + l_rs));
        let p14 = al_wrap((p13 + l_ex));
        let p15 = al_wrap((p14 + l_xc));
        let p16 = al_wrap((p15 + l_ue));
        let p17 = al_wrap((p16 + l_uc));
        let p18 = al_wrap((p17 + l_ce));
        let p19 = al_wrap((p18 + l_cc));
        let p20 = al_wrap((p19 + l_bt));
        if (!((flags & -32) == 0)) {
            panic!("{}", "Malformed XAO7 flags");
        } else if (l_id == 0) {
            panic!("{}", "Malformed XAO7 empty obj_id");
        } else if (al_truthy(is_a64) && (!((l_tb & 3) == 0))) {
            panic!("{}", "Malformed XAO7 AArch64 .text length (not a multiple of 4)");
        } else if ((!((l_tr & 7) == 0)) || (!((l_cr & 7) == 0))) {
            panic!("{}", "Malformed XAO7 relocation table length");
        } else if (!(p20 == n)) {
            panic!("{}", "Corrupted XAO7 payload length mismatch");
        } else if ((!ute.is_none()) && ((ute < 0) || (ute > l_tb) || (al_truthy(is_a64) && (!((ute & 3) == 0))))) {
            panic!("{}", "Malformed XAO7 user_text_end");
        } else if (!(al_truthy(xal_validate_cchk_bin(raw, p18, p19)))) {
            panic!("{}", "Malformed XAO7 cchk section");
        } else if (!(al_truthy(xal_validate_btbl_bin(raw, p19, p20, l_cb)))) {
            panic!("{}", "Malformed XAO7 btbl section");
        } else {
            (vec![
                xal_slice_opt(raw, p0, p1),
                (if ((flags & 2) == 0) { None } else { xal_slice_opt(raw, p1, p2) }),
                (!((flags & 1) == 0)),
                xal_slice_opt(raw, p2, p3),
                xal_slice_opt(raw, p3, p4),
                xal_slice_opt(raw, p4, p5),
                xal_slice_opt(raw, p5, p6),
                xal_slice_opt(raw, p6, p7),
                xal_slice_opt(raw, p7, p8),
                xal_slice_opt(raw, p8, p9),
                xal_slice_opt(raw, p9, p10),
                xal_slice_opt(raw, p10, p11),
                xal_slice_opt(raw, p11, p12),
                xal_slice_opt(raw, p12, p13),
                xal_slice_opt(raw, p13, p14),
                xal_slice_opt(raw, p14, p15),
                xal_slice_opt(raw, p15, p16),
                xal_slice_opt(raw, p16, p17),
                xal_slice_opt(raw, p17, p18),
                xal_slice_opt(raw, p18, p19),
                (!((flags & 4) == 0)),
                (!((flags & 8) == 0)),
                is_a64,
                xal_slice_opt(raw, p19, p20),
                ute
            ], None)
        }
    }
}

/// Decode an XAO7 binary payload, converting decoder errors into `(values nil err)` instead of raising.
// !caps: !try
pub fn xal_decode_xao2_safe(raw: String) -> Val {
    let r = xa_try(
        (|| {
            let (o, e) = xal_decode_xao2(raw);
            cons(o, e)
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        (head(al_at(r, 1)), tail(al_at(r, 1)))
    } else {
        (None, (al_at(r, 1)).to_string())
    }
}

/// Authenticate a cached .xao2 file via HMAC-SHA256 and decode its XAO7 payload.
// !caps: (!fs-ro !try)
pub fn xal_load_xao2_file(key: String, path: String) -> Val {
    let raw = xal_read_authentic(key, path);
    if raw.is_none() {
        (None, concat("Missing or unauthenticated XAO2 cache file: ", path))
    } else {
        xal_decode_xao2_safe(raw)
    }
}

/// XAO1 ASCII Serializer (canonical format matching xa_xao_builder)
/// Unpack length-prefixed external relocation symbol strings into a 2-level 256-way vector.
pub fn xal_unpack_syms_v256_loop(bin: String, pos: i64, n: i64, acc: XalStrList) -> XalStrV256 {
    if (pos >= n) {
        xal_list_to_v256(reverse(acc))
    } else {
        let (s, npos) = xal_read_str_at(bin, pos);
        xal_unpack_syms_v256_loop(bin, npos, n, cons(s, acc))
    }
}

/// Build an O(1) 256-way symbol lookup vector from an XAO7 object's rel-syms binary.
pub fn xal_unpack_syms_v256(bin: String) -> XalStrV256 {
    xal_unpack_syms_v256_loop(bin, 0, bin.len(), None)
}

/// XAO1 name escaping (see xa-xao-esc in src/xa_comp_mod.aln): \\ \s \t \n \r for backslash/space/TAB/LF/CR, \e for "".
/// Map a special byte (backslash, space, tab, LF, CR) to its XAO1 ASCII escape sequence.
pub fn xal_esc_rep(c: i64) -> Val {
    if (c == 92) {
        "\\\\"
    } else if (c == 32) {
        "\\s"
    } else if (c == 9) {
        "\\t"
    } else if (c == 10) {
        "\\n"
    } else if (c == 13) {
        "\\r"
    } else {
        None
    }
}

/// Tail-recursively escape special characters in a symbol name for XAO1 ASCII serialization.
pub fn xal_esc_loop(s: String, i: i64, n: i64, start: i64, acc: XalStrList) -> String {
    if (i >= n) {
        bytes_concat(reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    } else {
        let r = xal_esc_rep(al_at(s, i));
        if r.is_none() {
            xal_esc_loop(s, al_wrap((i + 1)), n, start, acc)
        } else {
            xal_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(r, cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    }
}

/// Escape an arbitrary symbol name into a single whitespace-free XAO1 ASCII token (empty -> \e).
pub fn xal_esc(s: String) -> String {
    if (s.len() == 0) {
        "\\e"
    } else {
        xal_esc_loop(s, 0, s.len(), 0, None)
    }
}

/// Reverse of xal-esc on text[a,b): returns the name, or nil when the token holds a malformed escape.
pub fn xal_unesc_loop(s: String, i: i64, b: i64, start: i64, acc: XalStrList) -> Val {
    if (i >= b) {
        bytes_concat(reverse(cons((&s[start..b] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    } else if (!(al_at(s, i) == 92)) {
        xal_unesc_loop(s, al_wrap((i + 1)), b, start, acc)
    } else if (al_wrap((i + 1)) >= b) {
        None
    } else {
        let c = al_at(s, al_wrap((i + 1)));
        let rep = (if (c == 92) { "\\" } else { (if (c == 115) { " " } else { (if (c == 116) { "\t" } else { (if (c == 110) { "\n" } else { (if (c == 114) { "\r" } else { None }) }) }) }) });
        if rep.is_none() {
            None
        } else {
            xal_unesc_loop(s, al_wrap((i + 2)), b, al_wrap((i + 2)), cons(rep, cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    }
}

/// Unescape an XAO1 symbol token slice (decoding \e to empty string), returning nil on malformed escapes.
pub fn xal_unesc_slice(s: String, a: i64, b: i64) -> Val {
    if ((al_wrap((b - a)) == 2) && (al_at(s, a) == 92) && (al_at(s, al_wrap((a + 1))) == 101)) {
        ""
    } else {
        xal_unesc_loop(s, a, b, a, None)
    }
}

/// Serialize packed binary section definitions into XAO1 '<TAG> <sym> <off>' lines.
pub fn xal_ser_defs_loop(tag: String, bin: String, pos: i64, n: i64, acc: XalStrList) -> XalStrList {
    if (pos >= n) {
        acc
    } else {
        let off = xal_read_u32_at(bin, pos);
        let slen = xal_read_u32_at(bin, al_wrap((pos + 4)));
        let s0 = al_wrap((pos + 8));
        let sym_2 = xal_read_slice_at(bin, s0, slen, "def sym");
        let s1 = al_wrap((s0 + slen));
        let ln = bytes_concat(vec![tag, " ", xal_esc(sym_2), " ", off.to_string(), "\n"]);
        xal_ser_defs_loop(tag, bin, s1, n, cons(ln, acc))
    }
}

/// Serialize packed x86-64 relocations into XAO1 '<TAG> <off> <sym>' lines.
pub fn xal_ser_rels_loop(tag: String, bin: String, pos: i64, n: i64, sv256: XalStrV256, acc: XalStrList) -> XalStrList {
    if (pos >= n) {
        acc
    } else {
        let off = xal_read_u32_at(bin, pos);
        let idx = xal_read_u32_at(bin, al_wrap((pos + 4)));
        let sym_2 = xal_v256_ref(sv256, idx);
        let ln = bytes_concat(vec![tag, " ", off.to_string(), " ", xal_esc(sym_2), "\n"]);
        xal_ser_rels_loop(tag, bin, al_wrap((pos + 8)), n, sv256, cons(ln, acc))
    }
}

/// Read an EXPORT closure/cstring field as either an external symbol name or '@cdata+<off>'.
pub fn xal_read_exp_field_str(bin: String, pos: i64) -> Val {
    let off = xal_read_u32_at(bin, pos);
    if (off == 4294967295) {
        xal_read_str_at(bin, al_wrap((pos + 4)))
    } else {
        (concat("@cdata+", off.to_string()), al_wrap((pos + 4)))
    }
}

/// Serialize packed binary EXPORT records into XAO1 ASCII lines.
pub fn xal_ser_exports_loop(bin: String, pos: i64, n: i64, acc: XalStrList) -> XalStrList {
    if (pos >= n) {
        acc
    } else {
        let (fn_, p1) = xal_read_str_at(bin, pos);
        let (clo, p2) = xal_read_exp_field_str(bin, p1);
        let (cstr, p3) = xal_read_exp_field_str(bin, p2);
        let ar = xal_u32_to_i32(xal_read_u32_at(bin, p3));
        let ln = bytes_concat(vec!["EXPORT ", xal_esc(fn_), " ", xal_esc(clo), " ", xal_esc(cstr), " ", ar.to_string(), "\n"]);
        xal_ser_exports_loop(bin, al_wrap((p3 + 4)), n, cons(ln, acc))
    }
}

/// Serialize packed binary BTBL records into XAO1 'BTBL <clo> <cstr>' lines.
pub fn xal_ser_btbl_loop(bin: String, pos: i64, n: i64, acc: XalStrList) -> XalStrList {
    if (pos >= n) {
        acc
    } else {
        let (clo, p1) = xal_read_exp_field_str(bin, pos);
        let (cstr, p2) = xal_read_exp_field_str(bin, p1);
        let ln = bytes_concat(vec!["BTBL ", xal_esc(clo), " ", xal_esc(cstr), "\n"]);
        xal_ser_btbl_loop(bin, p2, n, cons(ln, acc))
    }
}

/// Serialize packed uniqueness/capability u64 mask tables into XAO1 ASCII lines.
pub fn xal_ser_uniq_lines_loop(tag: String, bin: String, pos: i64, n: i64, acc: XalStrList) -> XalStrList {
    if (pos >= n) {
        acc
    } else {
        let (nm, p1) = xal_read_str_at(bin, pos);
        let um = xal_read_u64_at(bin, p1);
        let ln = bytes_concat(vec![tag, " ", xal_esc(nm), " ", um.to_string(), "\n"]);
        xal_ser_uniq_lines_loop(tag, bin, al_wrap((p1 + 8)), n, cons(ln, acc))
    }
}

/// Map an AArch64 3-bit relocation kind (0..3) to its XAO1 directive name.
pub fn xal_a64_rel_tag(kind: i64) -> String {
    match kind {
        0 => {
            "TEXT_REL_A64_CALL26"
        }
        1 => {
            "TEXT_REL_A64_JUMP26"
        }
        2 => {
            "TEXT_REL_A64_ADR21"
        }
        3 => {
            "TEXT_REL_A64_ABS64"
        }
        _ => {
            panic!("{}", "Invalid AArch64 relocation kind");
        }
    }
}

/// Serialize packed AArch64 relocations (unpacking kind and 29-bit offset) into XAO1 ASCII lines.
pub fn xal_ser_a64_rels_loop(bin: String, pos: i64, n: i64, sv256: XalStrV256, acc: XalStrList) -> XalStrList {
    if (pos >= n) {
        acc
    } else {
        let raw_off = xal_read_u32_at(bin, pos);
        let kind = ((raw_off >> 29) & 7);
        let off = (raw_off & 536870911);
        let idx = xal_read_u32_at(bin, al_wrap((pos + 4)));
        let sym_2 = xal_v256_ref(sv256, idx);
        let tag = xal_a64_rel_tag(kind);
        let ln = bytes_concat(vec![tag, " ", off.to_string(), " ", xal_esc(sym_2), "\n"]);
        xal_ser_a64_rels_loop(bin, al_wrap((pos + 8)), n, sv256, cons(ln, acc))
    }
}

/// Serialize an in-memory XaoObject back into canonical XAO1 ASCII format.
pub fn xal_serialize_xao1(obj: Vec<Val>) -> String {
    let obj_id = al_at(obj, 0);
    let init_sym = al_at(obj, 1);
    let tb = al_at(obj, 3);
    let gb = al_at(obj, 4);
    let mb = al_at(obj, 5);
    let cb = al_at(obj, 6);
    let td = al_at(obj, 7);
    let gd = al_at(obj, 8);
    let md = al_at(obj, 9);
    let cd = al_at(obj, 10);
    let tr = al_at(obj, 11);
    let cr = al_at(obj, 12);
    let sv = xal_unpack_syms_v256(al_at(obj, 13));
    let ex = al_at(obj, 14);
    let xc = al_at(obj, 15);
    let ue = al_at(obj, 16);
    let uc = al_at(obj, 17);
    let ce = al_at(obj, 18);
    let cc = al_at(obj, 19);
    let ee = al_at(obj, 20);
    let pi = al_at(obj, 21);
    let is_a64 = al_vec_get_or(obj, 22, None);
    let bt = (if (obj.len() > 23) { al_at(obj, 23) } else { "" });
    let ute = (if (obj.len() > 24) { al_at(obj, 24) } else { None });
    let a0 = vec![concat("XAO1 ", obj_id, "\n")];
    let a0a = (if al_truthy(is_a64) { cons("ARCH aarch64\n", a0) } else { a0 });
    let a1 = cons(concat("INIT ", (if al_truthy(init_sym) { init_sym } else { "NONE" }), "\n"), a0a);
    let a2 = cons(concat("TEXT_LEN ", tb.len().to_string(), "\n"), a1);
    let a3 = cons(concat("TEXT_HEX ", xal_hex_encode(tb), "\n"), a2);
    let a4 = xal_ser_defs_loop("TEXT_DEF", td, 0, td.len(), a3);
    let a5 = if al_truthy(is_a64) {
        xal_ser_a64_rels_loop(tr, 0, tr.len(), sv, a4)
    } else {
        xal_ser_rels_loop("TEXT_REL32", tr, 0, tr.len(), sv, a4)
    };
    let a6 = cons(concat("GDATA_LEN ", gb.len().to_string(), "\n"), a5);
    let a7 = cons(concat("GDATA_HEX ", xal_hex_encode(gb), "\n"), a6);
    let a8 = xal_ser_defs_loop("GDATA_DEF", gd, 0, gd.len(), a7);
    let a9 = if ((mb.len() > 0) || (md.len() > 0)) {
        {
            let __th_1 = a8;
            let __th_2 = cons(concat("MDATA_LEN ", mb.len().to_string(), "\n"), __th_1);
            let __th_3 = cons(concat("MDATA_HEX ", xal_hex_encode(mb), "\n"), __th_2);
            xal_ser_defs_loop("MDATA_DEF", md, 0, md.len(), __th_3)
        }
    } else {
        a8
    };
    let a10 = cons(concat("CDATA_LEN ", cb.len().to_string(), "\n"), a9);
    let a11 = cons(concat("CDATA_HEX ", xal_hex_encode(cb), "\n"), a10);
    let a12 = xal_ser_defs_loop("CDATA_DEF", cd, 0, cd.len(), a11);
    let a12b = xal_ser_defs_loop("CDATA_DEF", xc, 0, xc.len(), a12);
    let a13 = xal_ser_rels_loop("CDATA_REL64", cr, 0, cr.len(), sv, a12b);
    let a14 = xal_ser_exports_loop(ex, 0, ex.len(), a13);
    let a14b = xal_ser_btbl_loop(bt, 0, bt.len(), a14);
    let a14t = (if ute.is_none() { a14b } else { cons(concat("USER_TEXT_END ", ute.to_string(), "\n"), a14b) });
    let a14u = xal_ser_uniq_lines_loop("UNIQ_EXPORT", ue, 0, ue.len(), a14t);
    let a14c = xal_ser_uniq_lines_loop("UNIQ_CHECKED", uc, 0, uc.len(), a14u);
    let a14ce = xal_ser_uniq_lines_loop("CAP_EXPORT", ce, 0, ce.len(), a14c);
    let a14cc = xal_ser_uniq_lines_loop("CAP_CHECKED", cc, 0, cc.len(), a14ce);
    let a14ee = (if al_truthy(ee) { cons("EFF_ESCAPE 1\n", a14cc) } else { a14cc });
    let __th_1 = (if al_truthy(pi) { cons("PURE_IND_CALL 1\n", a14ee) } else { a14ee });
    let __th_2 = cons("END\n", __th_1);
    let __th_3 = reverse(__th_2);
    bytes_concat(__th_3)
}

/// XAO1 ASCII Parser (zero-line-copy fast path using string-find)
/// Check whether a byte is horizontal/CR line whitespace inside an XAO1 line (space, tab, CR).
pub fn xal_is_line_ws(c: i64) -> bool {
    ((c == 32) || ((c == 9) || (c == 13)))
}

/// Advance past leading horizontal whitespace within an XAO1 line slice.
pub fn xal_skip_ws_l(s: String, i: i64, end: i64) -> i64 {
    if ((i < end) && al_truthy(xal_is_line_ws(al_at(s, i)))) {
        xal_skip_ws_l(s, al_wrap((i + 1)), end)
    } else {
        i
    }
}

/// Retreat past trailing horizontal whitespace within an XAO1 line slice.
pub fn xal_trim_ws_r(s: String, start: i64, i: i64) -> i64 {
    if ((i > start) && al_truthy(xal_is_line_ws(al_at(s, al_wrap((i - 1)))))) {
        xal_trim_ws_r(s, start, al_wrap((i - 1)))
    } else {
        i
    }
}

/// Scan forward to the next whitespace byte or line end to delimit an XAO1 token.
pub fn xal_scan_nonws(s: String, i: i64, end: i64) -> i64 {
    if ((i < end) && (!(al_truthy(xal_is_line_ws(al_at(s, i)))))) {
        xal_scan_nonws(s, al_wrap((i + 1)), end)
    } else {
        i
    }
}

/// Return the [start, end) bounds of the next whitespace-separated token in an XAO1 line.
pub fn xal_next_tok(s: String, i: i64, end: i64) -> Val {
    let t0 = xal_skip_ws_l(s, i, end);
    if (t0 >= end) {
        (-1, -1)
    } else {
        (t0, xal_scan_nonws(s, t0, end))
    }
}

/// Parse '<sym> <offset>' arguments from an XAO1 *_DEF directive.
pub fn xal_parse_def_args(s: String, p0: i64, end: i64) -> Val {
    let (a0, a1) = xal_next_tok(s, p0, end);
    if (a0 < 0) {
        (None, 0, None)
    } else {
        let (b0, b1) = xal_next_tok(s, a1, end);
        if (b0 < 0) {
            (None, 0, None)
        } else {
            let (c0, _c1) = xal_next_tok(s, b1, end);
            if (c0 >= 0) {
                (None, 0, None)
            } else {
                let (off, ok) = xal_parse_int_slice(s, b0, b1);
                let nm = xal_unesc_slice(s, a0, a1);
                if (al_truthy(ok) && (!nm.is_none())) {
                    (nm, off, true)
                } else {
                    (None, 0, None)
                }
            }
        }
    }
}

/// Parse '<offset> <sym>' arguments from an XAO1 *_REL* directive.
pub fn xal_parse_rel_args(s: String, p0: i64, end: i64) -> Val {
    let (a0, a1) = xal_next_tok(s, p0, end);
    if (a0 < 0) {
        (0, None, None)
    } else {
        let (b0, b1) = xal_next_tok(s, a1, end);
        if (b0 < 0) {
            (0, None, None)
        } else {
            let (c0, _c1) = xal_next_tok(s, b1, end);
            if (c0 >= 0) {
                (0, None, None)
            } else {
                let (off, ok) = xal_parse_int_slice(s, a0, a1);
                let nm = xal_unesc_slice(s, b0, b1);
                if (al_truthy(ok) && (!nm.is_none())) {
                    (off, nm, true)
                } else {
                    (0, None, None)
                }
            }
        }
    }
}

/// Parse '<fn> <clo> <cstr> <arity>' arguments from an XAO1 EXPORT directive.
pub fn xal_parse_exp_args(s: String, p0: i64, end: i64) -> Val {
    let (a0, a1) = xal_next_tok(s, p0, end);
    if (a0 < 0) {
        (None, None)
    } else {
        let (b0, b1) = xal_next_tok(s, a1, end);
        if (b0 < 0) {
            (None, None)
        } else {
            let (c0, c1) = xal_next_tok(s, b1, end);
            if (c0 < 0) {
                (None, None)
            } else {
                let (d0, d1) = xal_next_tok(s, c1, end);
                if (d0 < 0) {
                    (None, None)
                } else {
                    let (e0, _e1) = xal_next_tok(s, d1, end);
                    if (e0 >= 0) {
                        (None, None)
                    } else {
                        let (ar, ok) = xal_parse_int_slice(s, d0, d1);
                        let n1 = xal_unesc_slice(s, a0, a1);
                        let n2 = xal_unesc_slice(s, b0, b1);
                        let n3 = xal_unesc_slice(s, c0, c1);
                        if (al_truthy(ok) && (ar >= 0) && (!n1.is_none()) && (!n2.is_none()) && (!n3.is_none())) {
                            (vec![n1, n2, n3, ar], true)
                        } else {
                            (None, None)
                        }
                    }
                }
            }
        }
    }
}

/// Parse '<clo> <cstr>' arguments from an XAO1 BTBL directive.
pub fn xal_parse_btbl_args(s: String, p0: i64, end: i64) -> Val {
    let (a0, a1) = xal_next_tok(s, p0, end);
    if (a0 < 0) {
        (None, None)
    } else {
        let (b0, b1) = xal_next_tok(s, a1, end);
        if (b0 < 0) {
            (None, None)
        } else {
            let (c0, _c1) = xal_next_tok(s, b1, end);
            if (c0 >= 0) {
                (None, None)
            } else {
                let n1 = xal_unesc_slice(s, a0, a1);
                let n2 = xal_unesc_slice(s, b0, b1);
                if ((!n1.is_none()) && (!n2.is_none())) {
                    (cons(n1, n2), true)
                } else {
                    (None, None)
                }
            }
        }
    }
}

/// Validate '@cdata+<off>' and local CDATA_DEF symbol refs in parsed XAO1 EXPORT or BTBL entries against .cdata length.
pub fn xal_check_btbl_field_bounds(sym_2: String, cmap: XalIntMap, clen: i64, need: i64, obj_id: String, tag: String) -> Val {
    if ((sym_2.len() >= 7) && al_truthy(string_eq_at(sym_2, 0, "@cdata+"))) {
        let (off, ok) = xal_parse_int_slice(sym_2, 7, sym_2.len());
        if (al_truthy(ok) && (off >= 0) && (al_wrap((off + need)) <= clen)) {
            None
        } else {
            concat("Object ", concat(obj_id, concat(": ", concat(tag, concat(" @cdata offset out of range: ", sym_2)))))
        }
    } else {
        let off = cmap.get(sym_2);
        if ((!off.is_none()) && ((off < 0) || (al_wrap((off + need)) > clen))) {
            concat("Object ", concat(obj_id, concat(": ", concat(tag, concat(" local symbol offset out of range: ", sym_2)))))
        } else {
            None
        }
    }
}

/// Validate all parsed XAO1 EXPORT entries for in-bounds '@cdata+<off>' and local CDATA_DEF offsets before packing.
pub fn xal_check_exports_bounds(exps: XalVecList, cmap: XalIntMap, clen: i64, obj_id: String) -> Val {
    if exps.is_none() {
        None
    } else {
        let e = head(exps);
        let e1 = xal_check_btbl_field_bounds(al_at(e, 1), cmap, clen, 16, obj_id, "EXPORT");
        if al_truthy(e1) {
            e1
        } else {
            let e2 = xal_check_btbl_field_bounds(al_at(e, 2), cmap, clen, 8, obj_id, "EXPORT");
            if al_truthy(e2) {
                e2
            } else {
                xal_check_exports_bounds(tail(exps), cmap, clen, obj_id)
            }
        }
    }
}

/// Validate all parsed XAO1 BTBL entries for in-bounds '@cdata+<off>' and local CDATA_DEF offsets before packing.
pub fn xal_check_btbl_bounds(btbl: Vec<XalStrPair>, cmap: XalIntMap, clen: i64, obj_id: String) -> Val {
    if btbl.is_none() {
        None
    } else {
        let e = head(btbl);
        let e1 = xal_check_btbl_field_bounds(head(e), cmap, clen, 16, obj_id, "BTBL");
        if al_truthy(e1) {
            e1
        } else {
            let e2 = xal_check_btbl_field_bounds(tail(e), cmap, clen, 1, obj_id, "BTBL");
            if al_truthy(e2) {
                e2
            } else {
                xal_check_btbl_bounds(tail(btbl), cmap, clen, obj_id)
            }
        }
    }
}

/// Parse '<name> <u60-mask>' arguments from XAO1 UNIQ_* or CAP_* directives.
pub fn xal_parse_uniq_args(s: String, p0: i64, end: i64) -> Val {
    let (a0, a1) = xal_next_tok(s, p0, end);
    if (a0 < 0) {
        (None, 0, None)
    } else {
        let (b0, b1) = xal_next_tok(s, a1, end);
        if (b0 < 0) {
            (None, 0, None)
        } else {
            let (c0, _c1) = xal_next_tok(s, b1, end);
            if (c0 >= 0) {
                (None, 0, None)
            } else {
                let (um, ok) = xal_parse_u60_slice(s, b0, b1);
                let nm = xal_unesc_slice(s, a0, a1);
                if (al_truthy(ok) && (!nm.is_none())) {
                    (nm, um, true)
                } else {
                    (None, 0, None)
                }
            }
        }
    }
}

/// Parse a strict 0/1 boolean flag argument from EFF_ESCAPE or PURE_IND_CALL directives.
pub fn xal_parse_flag_arg(s: String, p0: i64, end: i64) -> Val {
    let (a0, a1) = xal_next_tok(s, p0, end);
    if (a0 < 0) {
        (None, None)
    } else {
        let (b0, _b1) = xal_next_tok(s, a1, end);
        if (b0 >= 0) {
            (None, None)
        } else {
            let (v, ok) = xal_parse_int_slice(s, a0, a1);
            if (al_truthy(ok) && ((v == 0) || (v == 1))) {
                ((v == 1), true)
            } else {
                (None, None)
            }
        }
    }
}

/// Parse state vec (30 slots):
///  0:obj-id 1:init-sym 2:tlen 3:tb 4:tdefs 5:trels
///  6:glen 7:gb 8:gdefs 9:mlen 10:mb 11:mdefs
/// 12:clen 13:cb 14:cdefs 15:crels 16:exps 17:uexp-map 18:uchk-map
/// 19:cexp-map 20:cchk-map 21:eff-escape 22:pure-ind-call
/// 23:is-a64 24:saw-a64-rel 25:saw-x64-rel 26:seen-arch
/// 27:btbl 28:user-text-end 29:seen-ute
/// Verify every section definition offset is within [0, sec-len] and below the 29-bit local-reloc limit.
pub fn xal_check_defs_bounds(defs: Vec<XalStrIntPair>, sec_len: i64, disallow_empty: bool, kind: String, obj_id: String) -> Val {
    if defs.is_none() {
        None
    } else {
        let d = head(defs);
        let sym_2 = head(d);
        let off = tail(d);
        if ((off < 0) ||
            (off > sec_len) ||
            (off >= 536870912) ||
            (al_truthy(disallow_empty) && (sec_len == 0))) {
            concat("Object ", obj_id, ": ", kind, " ", sym_2, " offset ", off.to_string(), " out of range")
        } else {
            xal_check_defs_bounds(tail(defs), sec_len, disallow_empty, kind, obj_id)
        }
    }
}

/// Verify every parsed XAO1 text/cdata relocation offset lies within the section bounds (preventing 32-bit wraparound).
pub fn xal_check_rels_bounds(rels: Vec<XalIntStrPair>, sec_len: i64, is_a64: bool, is_cdata: bool, obj_id: String) -> Val {
    if rels.is_none() {
        None
    } else {
        let r = head(rels);
        let raw = head(r);
        let kind = (if (al_truthy(is_a64) && (!al_truthy(is_cdata))) { (raw >> 29) } else { 0 });
        let off = (if (al_truthy(is_a64) && (!al_truthy(is_cdata))) { (raw & 536870911) } else { raw });
        let need = (if al_truthy(is_cdata) { 8 } else { (if (al_truthy(is_a64) && (kind == 3)) { 8 } else { 4 }) });
        let tag = (if al_truthy(is_cdata) { "CDATA_REL64" } else { (if al_truthy(is_a64) { "TEXT_REL_A64" } else { "TEXT_REL32" }) });
        if ((off < 0) || (al_wrap((off + need)) > sec_len)) {
            concat("Object ", obj_id, ": ", tag, " offset out of range")
        } else {
            xal_check_rels_bounds(tail(rels), sec_len, is_a64, is_cdata, obj_id)
        }
    }
}

/// Validate section sizes, arch/reloc consistency, and def/reloc bounds, then build the packed XaoObject.
pub fn xal_xao1_finish(st: Vec<Val>, saw_end: bool) -> Val {
    let obj_id = al_at(st, 0);
    let init_sym = al_at(st, 1);
    let tlen = al_at(st, 2);
    let tb = al_at(st, 3);
    let glen = al_at(st, 6);
    let gb = al_at(st, 7);
    let mlen = al_at(st, 9);
    let mb = al_at(st, 10);
    let clen = al_at(st, 12);
    let cb = al_at(st, 13);
    let is_a64 = al_at(st, 23);
    let saw_a64_rel = al_at(st, 24);
    let saw_x64_rel = al_at(st, 25);
    let tdefs = reverse(al_at(st, 4));
    let trels = reverse(al_at(st, 5));
    let gdefs = reverse(al_at(st, 8));
    let mdefs = reverse(al_at(st, 11));
    let cdefs = reverse(al_at(st, 14));
    let crels = reverse(al_at(st, 15));
    let exps = reverse(al_at(st, 16));
    let btbl = reverse(al_at(st, 27));
    let ute = al_at(st, 28);
    let def_err = (if obj_id.is_none() { None } else { {
        let e1 = xal_check_defs_bounds(tdefs, tb.len(), None, "TEXT_DEF", obj_id);
        if al_truthy(e1) {
            e1
        } else {
            let e2 = xal_check_defs_bounds(gdefs, gb.len(), true, "GDATA_DEF", obj_id);
            if al_truthy(e2) {
                e2
            } else {
                let e3 = xal_check_defs_bounds(mdefs, mb.len(), true, "MDATA_DEF", obj_id);
                if al_truthy(e3) {
                    e3
                } else {
                    let e4 = xal_check_defs_bounds(cdefs, cb.len(), true, "CDATA_DEF", obj_id);
                    if al_truthy(e4) {
                        e4
                    } else {
                        let cmap = if (exps.is_none() && btbl.is_none()) {
                            HashMap::new()
                        } else {
                            xal_build_cdata_off_map(cdefs, HashMap::new())
                        };
                        let e5 = xal_check_exports_bounds(exps, cmap, cb.len(), obj_id);
                        if al_truthy(e5) {
                            e5
                        } else {
                            let e6 = xal_check_btbl_bounds(btbl, cmap, cb.len(), obj_id);
                            if al_truthy(e6) {
                                e6
                            } else {
                                let e7 = xal_check_rels_bounds(trels, tb.len(), is_a64, None, obj_id);
                                if al_truthy(e7) {
                                    e7
                                } else {
                                    xal_check_rels_bounds(crels, cb.len(), is_a64, true, obj_id)
                                }
                            }
                        }
                    }
                }
            }
        }
    } });
    if obj_id.is_none() {
        (None, "Missing XAO1 header")
    } else if saw_end.is_none() {
        (None, concat("Object ", obj_id, ": missing END directive"))
    } else if ((tb.len() > 268435456) ||
        (gb.len() > 268435456) ||
        (mb.len() > 268435456) ||
        (cb.len() > 268435456)) {
        (None, concat("Object ", obj_id, ": section exceeds 256 MiB limit"))
    } else if ((tlen >= 0) && (!(tb.len() == tlen))) {
        (None, concat("Object ", obj_id, ": TEXT_LEN mismatch"))
    } else if (al_truthy(is_a64) && (!((tb.len() & 3) == 0))) {
        (None, concat("Object ", obj_id, ": malformed AArch64 .text length (not a multiple of 4)"))
    } else if ((!ute.is_none()) &&
        ((ute < 0) || (ute > tb.len()) || (al_truthy(is_a64) && (!((ute & 3) == 0))))) {
        (None, concat("Object ", obj_id, ": malformed USER_TEXT_END"))
    } else if (al_truthy(is_a64) && al_truthy(saw_x64_rel)) {
        (None, concat("Object ", obj_id, ": TEXT_REL32 not valid in ARCH aarch64 object"))
    } else if ((!al_truthy(is_a64)) && al_truthy(saw_a64_rel)) {
        (None, concat("Object ", obj_id, ": AArch64 text relocations require ARCH aarch64"))
    } else if ((glen >= 0) && (!(gb.len() == glen))) {
        (None, concat("Object ", obj_id, ": GDATA_LEN mismatch"))
    } else if ((mlen >= 0) && (!(mb.len() == mlen))) {
        (None, concat("Object ", obj_id, ": MDATA_LEN mismatch"))
    } else if ((clen >= 0) && (!(cb.len() == clen))) {
        (None, concat("Object ", obj_id, ": CDATA_LEN mismatch"))
    } else if al_truthy(def_err) {
        (None, def_err)
    } else {
        let obj0 = xal_build_obj_full(obj_id, init_sym, None, tb, tdefs, trels, gb, gdefs, mb, mdefs, cb, cdefs, crels, exps, is_a64, btbl, ute);
        let obj1 = map_put(map_put(map_put(map_put(map_put(map_put(obj0, 16, xal_pack_u64_map(al_at(st, 17))), 17, xal_pack_u64_map(al_at(st, 18))), 18, xal_pack_u64_map(al_at(st, 19))), 19, xal_pack_u64_map(al_at(st, 20))), 20, al_at(st, 21)), 21, al_at(st, 22));
        (obj1, None)
    }
}

/// Check that a parsed XAO1 *_LEN value succeeded and lies within [0, 256 MiB].
pub fn xal_xao1_sec_len_ok(v: i64, ok: bool) -> bool {
    (if al_truthy(ok) { ((v >= 0) && (v <= 268435456)) } else { None })
}

/// Parse and alignment-check an AArch64 relocation line, packing (kind<<29 | off) into parse state.
pub fn xal_parse_a64_rel_line(text: String, r0: i64, l1: i64, lineno: i64, st: Vec<Val>, kind: i64, tag: String) -> Val {
    let (off, sym_2, ok) = xal_parse_rel_args(text, r0, l1);
    if (al_truthy(ok) && (off >= 0) && (off < 536870912) && ((kind == 3) || ((off & 3) == 0))) {
        let packed = (al_wrap((kind << 29)) | off);
        let st1 = map_put(st, 5, cons(cons(packed, sym_2), al_at(st, 5)));
        (map_put(st1, 24, true), None, None)
    } else {
        (None, None, concat("Line ", lineno.to_string(), ": malformed ", tag))
    }
}

/// Dispatch and parse a single non-empty XAO1 directive line into the 30-slot parser state vector.
pub fn xal_xao1_line(text: String, l0: i64, l1: i64, lineno: i64, st: Vec<Val>) -> Val {
    let (k0, k1) = xal_next_tok(text, l0, l1);
    let tag = (&text[k0..k1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    let r0 = xal_skip_ws_l(text, k1, l1);
    if (tag == "TEXT_REL32") {
        let (off, sym_2, ok) = xal_parse_rel_args(text, r0, l1);
        if (al_truthy(ok) && (off >= 0) && (off <= 268435456)) {
            (map_put(map_put(st, 5, cons(cons(off, sym_2), al_at(st, 5))), 25, true), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed TEXT_REL32"))
        }
    } else if (tag == "TEXT_REL_A64_CALL26") {
        xal_parse_a64_rel_line(text, r0, l1, lineno, st, 0, tag)
    } else if (tag == "TEXT_REL_A64_JUMP26") {
        xal_parse_a64_rel_line(text, r0, l1, lineno, st, 1, tag)
    } else if (tag == "TEXT_REL_A64_ADR21") {
        xal_parse_a64_rel_line(text, r0, l1, lineno, st, 2, tag)
    } else if (tag == "TEXT_REL_A64_ABS64") {
        xal_parse_a64_rel_line(text, r0, l1, lineno, st, 3, tag)
    } else if (tag == "ARCH") {
        if al_truthy(al_at(st, 26)) {
            (None, None, concat("Line ", lineno.to_string(), ": Duplicate ARCH directive in XAO1"))
        } else {
            let (a0, a1) = xal_next_tok(text, r0, l1);
            if (a0 < 0) {
                (None, None, concat("Line ", lineno.to_string(), ": missing ARCH value"))
            } else {
                let (b0, _b1) = xal_next_tok(text, a1, l1);
                if (b0 >= 0) {
                    (None, None, concat("Line ", lineno.to_string(), ": malformed ARCH"))
                } else {
                    let arch = (&text[a0..a1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    let st1 = map_put(st, 26, true);
                    if (arch == "aarch64") {
                        (map_put(st1, 23, true), None, None)
                    } else if (arch == "x86_64") {
                        (map_put(st1, 23, None), None, None)
                    } else {
                        (None, None, concat("Line ", lineno.to_string(), ": unknown ARCH ", arch))
                    }
                }
            }
        }
    } else if (tag == "TEXT_DEF") {
        let (sym_2, off, ok) = xal_parse_def_args(text, r0, l1);
        if al_truthy(ok) {
            (map_put(st, 4, cons(cons(sym_2, off), al_at(st, 4))), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed TEXT_DEF"))
        }
    } else if (tag == "CDATA_DEF") {
        let (sym_2, off, ok) = xal_parse_def_args(text, r0, l1);
        if al_truthy(ok) {
            (map_put(st, 14, cons(cons(sym_2, off), al_at(st, 14))), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed CDATA_DEF"))
        }
    } else if (tag == "CDATA_REL64") {
        let (off, sym_2, ok) = xal_parse_rel_args(text, r0, l1);
        if (al_truthy(ok) && (off >= 0) && (off <= 268435456)) {
            (map_put(st, 15, cons(cons(off, sym_2), al_at(st, 15))), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed CDATA_REL64"))
        }
    } else if (tag == "GDATA_DEF") {
        let (sym_2, off, ok) = xal_parse_def_args(text, r0, l1);
        if al_truthy(ok) {
            (map_put(st, 8, cons(cons(sym_2, off), al_at(st, 8))), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed GDATA_DEF"))
        }
    } else if (tag == "MDATA_DEF") {
        let (sym_2, off, ok) = xal_parse_def_args(text, r0, l1);
        if al_truthy(ok) {
            (map_put(st, 11, cons(cons(sym_2, off), al_at(st, 11))), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed MDATA_DEF"))
        }
    } else if (tag == "EXPORT") {
        let (exp, ok) = xal_parse_exp_args(text, r0, l1);
        if al_truthy(ok) {
            (map_put(st, 16, cons(exp, al_at(st, 16))), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed EXPORT"))
        }
    } else if (tag == "BTBL") {
        let (bt, ok) = xal_parse_btbl_args(text, r0, l1);
        if al_truthy(ok) {
            (map_put(st, 27, cons(bt, al_at(st, 27))), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed BTBL"))
        }
    } else if (tag == "USER_TEXT_END") {
        if al_truthy(al_at(st, 29)) {
            (None, None, concat("Line ", lineno.to_string(), ": Duplicate USER_TEXT_END directive in XAO1"))
        } else {
            let (a0, a1) = xal_next_tok(text, r0, l1);
            if (a0 < 0) {
                (None, None, concat("Line ", lineno.to_string(), ": missing USER_TEXT_END value"))
            } else {
                let (b0, _b1) = xal_next_tok(text, a1, l1);
                if (b0 >= 0) {
                    (None, None, concat("Line ", lineno.to_string(), ": malformed USER_TEXT_END"))
                } else {
                    let (v, ok) = xal_parse_int_slice(text, a0, a1);
                    if al_truthy(xal_xao1_sec_len_ok(v, ok)) {
                        (map_put(map_put(st, 28, v), 29, true), None, None)
                    } else {
                        (None, None, concat("Line ", lineno.to_string(), ": bad USER_TEXT_END"))
                    }
                }
            }
        }
    } else if (tag == "UNIQ_EXPORT") {
        let (nm, um, ok) = xal_parse_uniq_args(text, r0, l1);
        if al_truthy(ok) {
            ((if (um > 0) { map_put(st, 17, map_put(al_at(st, 17), string_downcase(nm), um)) } else { st }), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed UNIQ_EXPORT"))
        }
    } else if (tag == "UNIQ_CHECKED") {
        let (nm, um, ok) = xal_parse_uniq_args(text, r0, l1);
        if al_truthy(ok) {
            (map_put(st, 18, map_put(al_at(st, 18), string_downcase(nm), um)), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed UNIQ_CHECKED"))
        }
    } else if (tag == "CAP_EXPORT") {
        let (nm, cm, ok) = xal_parse_uniq_args(text, r0, l1);
        if al_truthy(ok) {
            ((if (cm > 0) { map_put(st, 19, map_put(al_at(st, 19), string_downcase(nm), cm)) } else { st }), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed CAP_EXPORT"))
        }
    } else if (tag == "CAP_CHECKED") {
        let (nm, cm, ok) = xal_parse_uniq_args(text, r0, l1);
        if (al_truthy(ok) && al_truthy(xal_cchk_mask_valid_p(cm))) {
            (map_put(st, 20, map_put(al_at(st, 20), string_downcase(nm), cm)), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed CAP_CHECKED"))
        }
    } else if (tag == "EFF_ESCAPE") {
        let (flg, ok) = xal_parse_flag_arg(text, r0, l1);
        if al_truthy(ok) {
            (map_put(st, 21, flg), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed EFF_ESCAPE"))
        }
    } else if (tag == "PURE_IND_CALL") {
        let (flg, ok) = xal_parse_flag_arg(text, r0, l1);
        if al_truthy(ok) {
            (map_put(st, 22, flg), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": malformed PURE_IND_CALL"))
        }
    } else if (tag == "END") {
        (st, true, None)
    } else if (tag == "XAO1") {
        if (!(al_at(st, 0)).is_none()) {
            (None, None, concat("Line ", lineno.to_string(), ": Duplicate XAO1 directive"))
        } else if (r0 >= l1) {
            (None, None, concat("Line ", lineno.to_string(), ": XAO1 missing obj_id"))
        } else {
            (map_put(st, 0, (&text[r0..l1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), None, None)
        }
    } else if (tag == "INIT") {
        let v = if (r0 >= l1) {
            ""
        } else {
            (&text[r0..l1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        (map_put(st, 1, (if ((v == "") || (v == "NONE")) { None } else { v })), None, None)
    } else if (tag == "TEXT_LEN") {
        let (v, ok) = xal_parse_int_slice(text, r0, l1);
        if al_truthy(xal_xao1_sec_len_ok(v, ok)) {
            (map_put(st, 2, v), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": bad TEXT_LEN"))
        }
    } else if (tag == "TEXT_HEX") {
        if (al_wrap((l1 - r0)) > 536870912) {
            (None, None, concat("Line ", lineno.to_string(), ": TEXT_HEX exceeds 256 MiB limit"))
        } else {
            let (b, err) = xal_hex_decode(text, r0, l1);
            if al_truthy(err) {
                (None, None, concat("Line ", lineno.to_string(), ": ", err))
            } else {
                (map_put(st, 3, b), None, None)
            }
        }
    } else if (tag == "GDATA_LEN") {
        let (v, ok) = xal_parse_int_slice(text, r0, l1);
        if al_truthy(xal_xao1_sec_len_ok(v, ok)) {
            (map_put(st, 6, v), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": bad GDATA_LEN"))
        }
    } else if (tag == "GDATA_HEX") {
        if (al_wrap((l1 - r0)) > 536870912) {
            (None, None, concat("Line ", lineno.to_string(), ": GDATA_HEX exceeds 256 MiB limit"))
        } else {
            let (b, err) = xal_hex_decode(text, r0, l1);
            if al_truthy(err) {
                (None, None, concat("Line ", lineno.to_string(), ": ", err))
            } else {
                (map_put(st, 7, b), None, None)
            }
        }
    } else if (tag == "MDATA_LEN") {
        let (v, ok) = xal_parse_int_slice(text, r0, l1);
        if al_truthy(xal_xao1_sec_len_ok(v, ok)) {
            (map_put(st, 9, v), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": bad MDATA_LEN"))
        }
    } else if (tag == "MDATA_HEX") {
        if (al_wrap((l1 - r0)) > 536870912) {
            (None, None, concat("Line ", lineno.to_string(), ": MDATA_HEX exceeds 256 MiB limit"))
        } else {
            let (b, err) = xal_hex_decode(text, r0, l1);
            if al_truthy(err) {
                (None, None, concat("Line ", lineno.to_string(), ": ", err))
            } else {
                (map_put(st, 10, b), None, None)
            }
        }
    } else if (tag == "CDATA_LEN") {
        let (v, ok) = xal_parse_int_slice(text, r0, l1);
        if al_truthy(xal_xao1_sec_len_ok(v, ok)) {
            (map_put(st, 12, v), None, None)
        } else {
            (None, None, concat("Line ", lineno.to_string(), ": bad CDATA_LEN"))
        }
    } else if (tag == "CDATA_HEX") {
        if (al_wrap((l1 - r0)) > 536870912) {
            (None, None, concat("Line ", lineno.to_string(), ": CDATA_HEX exceeds 256 MiB limit"))
        } else {
            let (b, err) = xal_hex_decode(text, r0, l1);
            if al_truthy(err) {
                (None, None, concat("Line ", lineno.to_string(), ": ", err))
            } else {
                (map_put(st, 13, b), None, None)
            }
        }
    } else {
        (None, None, concat("Line ", lineno.to_string(), ": unknown XAO1 directive ", tag))
    }
}

/// Stream through XAO1 text line by line without copying lines until END or EOF.
pub fn xal_parse_xao1_loop(text: String, pos: i64, n: i64, lineno: i64, st: Vec<Val>) -> Val {
    if (pos >= n) {
        xal_xao1_finish(st, None)
    } else {
        let nl = bytes_find_byte(text, pos, 10);
        let raw_end = (if (nl < 0) { n } else { nl });
        let nxt = (if (nl < 0) { n } else { al_wrap((nl + 1)) });
        let l0 = xal_skip_ws_l(text, pos, raw_end);
        let l1 = xal_trim_ws_r(text, l0, raw_end);
        if (l0 >= l1) {
            xal_parse_xao1_loop(text, nxt, n, al_wrap((lineno + 1)), st)
        } else {
            let (st2, done, err) = xal_xao1_line(text, l0, l1, lineno, st);
            if al_truthy(err) {
                (None, err)
            } else if al_truthy(done) {
                xal_xao1_finish(st2, true)
            } else {
                xal_parse_xao1_loop(text, nxt, n, al_wrap((lineno + 1)), st2)
            }
        }
    }
}

/// Parse XAO1 ASCII compiler output inside a temporary arena into a packed XaoObject.
pub fn xal_parse_xao1(text: String) -> Val {
    let r = {
        let (obj, err) = xal_parse_xao1_loop(text, 0, text.len(), 1, vec![
        None,
        None,
        -1,
        "",
        None,
        None,
        -1,
        "",
        None,
        -1,
        "",
        None,
        -1,
        "",
        None,
        None,
        None,
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        None
    ]);
        vec![obj, err]
    };
    (al_at(r, 0), al_at(r, 1))
}

/// Check whether a byte is Lisp whitespace recognized by the signature scanner (matches parse-lisp).
pub fn xal_is_lisp_ws(c: i64) -> bool {
    ((c == 32) || ((c == 10) || ((c == 9) || (c == 13))))
}

/// Check whether a byte delimits a Lisp atom token in the signature scanner.
pub fn xal_is_lisp_delim(c: i64) -> bool {
    al_or(
        xal_is_lisp_ws(c),
        || (
            (c == 40) ||
            ((c == 41) || ((c == 34) || ((c == 39) || ((c == 59) || ((c == 44) || (c == 96))))))
        )
    )
}

/// Skip a double-quoted Lisp string literal while respecting backslash escapes.
pub fn xal_skip_lisp_str(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else {
        let c = al_at(s, i);
        if (c == 34) {
            al_wrap((i + 1))
        } else if (c == 92) {
            xal_skip_lisp_str(s, al_wrap((i + 2)), n)
        } else {
            xal_skip_lisp_str(s, al_wrap((i + 1)), n)
        }
    }
}

/// |...| symbol token (only at a token start, like the compiler's reader): runs to the matching unescaped `|`
/// (backslash escapes the next byte); an unterminated one runs to the end of the text.
pub fn xal_skip_bar_sym(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else {
        let c = al_at(s, i);
        if (c == 124) {
            al_wrap((i + 1))
        } else if (c == 92) {
            xal_skip_bar_sym(s, al_wrap((i + 2)), n)
        } else {
            xal_skip_bar_sym(s, al_wrap((i + 1)), n)
        }
    }
}

/// Symbol name of a |...| token, decoded by the compiler's own reader (case folding and escapes included).
/// An unreadable token (unterminated) keeps its raw text.
pub fn xal_bar_name(raw: String) -> String {
    let r = try_parse_lisp(raw);
    if (al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1)) && symbolp(head(al_at(r, 1)))) {
        (head(al_at(r, 1))).to_string()
    } else {
        raw
    }
}

/// Scan to the end of a Lisp atom and track whether any uppercase ASCII letter requires downcasing.
pub fn xal_scan_lisp_atom(s: String, i: i64, n: i64, has_up: bool) -> Val {
    if (i >= n) {
        (i, has_up)
    } else {
        let c = al_at(s, i);
        if al_truthy(xal_is_lisp_delim(c)) {
            (i, has_up)
        } else {
            xal_scan_lisp_atom(s, al_wrap((i + 1)), n, (if al_truthy(has_up) { has_up } else { ((c >= 65) && (c <= 90)) }))
        }
    }
}

/// Map a capability name string (io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, dyn, ffi) to its bitmask.
pub fn xal_cap_name_mask(c: String) -> i64 {
    if (c == "io") {
        1
    } else if (c == "fs-ro") {
        2
    } else if (c == "fs-rw") {
        4
    } else if (c == "fs") {
        6
    } else if (c == "net") {
        8
    } else if (c == "exec") {
        16
    } else if (c == "actors") {
        32
    } else if (c == "jit") {
        64
    } else if (c == "try") {
        128
    } else if (c == "dyn") {
        256
    } else if (c == "ffi") {
        512
    } else {
        0
    }
}

/// Convert a '!cap' token into its capability bitmask, or 0 if not a capability annotation.
pub fn xal_cap_tok_mask(tok: String) -> i64 {
    let n = tok.len();
    if ((n >= 2) && (al_at(tok, 0) == 33)) {
        xal_cap_name_mask((&tok[1..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        0
    }
}

/// Store a positive uniqueness/capability bitmask for name, deleting any stale zero entry.
pub fn xal_put_nonzero_mask(mp: XalIntMap, nm: String, mask: i64) -> XalIntMap {
    if (mask > 0) {
        map_put(mp, nm, mask)
    } else if mp.contains_key(nm) {
        map_del(mp, nm)
    } else {
        mp
    }
}

/// Record a top-level public or private defun signature and its uniqueness/capability masks.
pub fn xal_rec_defun(meta: Vec<Val>, umask: i64, cmask: i64, defuns: XalIntMap, ldefuns: XalIntMap, top_ord: Vec<XalStrIntPair>, mst: Vec<Val>) -> Val {
    let kind = al_at(meta, 0);
    let name = al_at(meta, 1);
    let pc = al_at(meta, 2);
    if (kind == 1) {
        let uq1 = xal_put_nonzero_mask(al_at(mst, 9), name, umask);
        let cp1 = xal_put_nonzero_mask(al_at(mst, 11), name, cmask);
        (map_put(defuns, name, pc), ldefuns, cons(cons(name, pc), top_ord), map_put(map_put(mst, 9, uq1), 11, cp1))
    } else {
        (defuns, map_put(ldefuns, name, pc), top_ord, mst)
    }
}

/// Qualify module-local definitions as '<mod>/<name>' and promote exported defs to public signatures.
pub fn xal_finalize_mod_defs_loop(cur_mod: String, mexp: XalStrSet, mdefs: XalVecList, defuns: XalIntMap, ldefuns: XalIntMap, top_ord: Vec<XalStrIntPair>, uniqs: XalIntMap, caps: XalIntMap) -> Val {
    if mdefs.is_none() {
        (defuns, ldefuns, top_ord, uniqs, caps)
    } else {
        let ent = head(mdefs);
        let kind = al_at(ent, 0);
        let raw = al_at(ent, 1);
        let ar = al_at(ent, 2);
        let umask = al_at(ent, 3);
        let cmask = al_at(ent, 4);
        let mangled = concat(cur_mod, "/", raw);
        let is_exp = (mexp.contains_key(raw) || (mexp.contains_key("*") || mexp.contains_key(":all")));
        if ((kind == 1) && al_truthy(is_exp)) {
            xal_finalize_mod_defs_loop(cur_mod, mexp, tail(mdefs), map_put(defuns, mangled, ar), ldefuns, cons(cons(mangled, ar), top_ord), xal_put_nonzero_mask(uniqs, mangled, umask), xal_put_nonzero_mask(caps, mangled, cmask))
        } else {
            xal_finalize_mod_defs_loop(cur_mod, mexp, tail(mdefs), defuns, map_put(ldefuns, mangled, ar), top_ord, uniqs, caps)
        }
    }
}

/// Build a set of raw unqualified function names defined inside the current (module ...) block.
pub fn xal_mdefs_raw_map(mdefs: XalVecList, acc: XalUniqStrSet) -> XalUniqStrSet {
    if mdefs.is_none() {
        acc
    } else {
        xal_mdefs_raw_map(tail(mdefs), map_put(acc, al_at(head(mdefs), 1), true))
    }
}

/// Propagate unresolved module-body symbol references to top-level refs after excluding module-local defs.
pub fn xal_flush_mod_refs_loop(ks: XalStrList, mraw: XalStrSet, tr: XalStrSet) -> XalStrSet {
    if ks.is_none() {
        tr
    } else {
        let k = head(ks);
        xal_flush_mod_refs_loop(tail(ks), mraw, (if mraw.contains_key(k) { tr } else { map_put(tr, k, true) }))
    }
}

/// Flush deferred symbol references recorded inside a closed (module ...) block into unit-level references.
pub fn xal_flush_mod_refs(mst: Vec<Val>) -> XalStrSet {
    let mrefs = al_at(mst, 13);
    if (mrefs.len() == 0) {
        al_at(mst, 12)
    } else {
        xal_flush_mod_refs_loop(map_keys(mrefs), xal_mdefs_raw_map(al_at(mst, 2), HashMap::new()), al_at(mst, 12))
    }
}

/// Record a parsed defun signature either at file scope or inside the active (module ...) accumulator.
pub fn xal_rec_form_def(kind: i64, name: String, pc: i64, umask: i64, cmask: i64, mst: Vec<Val>, defuns: XalIntMap, ldefuns: XalIntMap, top_ord: Vec<XalStrIntPair>) -> Val {
    let cur_mod = al_at(mst, 0);
    let mst0 = map_put(map_put(map_put(mst, 7, 0), 8, 0), 10, 0);
    if (cur_mod.len() == 0) {
        xal_rec_defun(vec![kind, name, pc], umask, cmask, defuns, ldefuns, top_ord, mst0)
    } else {
        let nm2 = map_put(map_put(mst0, 2, cons(vec![kind, name, pc, umask, cmask], al_at(mst0, 2))), 3, map_put(al_at(mst0, 3), name, true));
        (defuns, ldefuns, top_ord, nm2)
    }
}

/// Append a length-prefixed token to the structural declaration fingerprint stream for cache invalidation.
pub fn xal_push_decl_tok(mst: Vec<Val>, tok: String) -> Vec<Val> {
    let acc = al_at(mst, 6);
    map_put(mst, 6, cons(tok, cons(bytes_u32(tok.len()), acc)))
}

/// Append sorted '<pfx><name>:<mask>' tokens into the declaration hash stream so mask changes invalidate caches.
pub fn xal_push_mask_decls_loop(pfx: String, keys: XalStrList, mp: XalIntMap, acc: XalStrList) -> XalStrList {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        let tok = concat(pfx, k, ":", (al_map_get_or(mp, k, 0)).to_string());
        xal_push_mask_decls_loop(pfx, tail(keys), mp, cons(tok, cons(bytes_u32(tok.len()), acc)))
    }
}

/// Mark the start of a structural top-level declaration (macro/struct/data/import/export) in the fingerprint stream.
pub fn xal_decl_start(mst: Vec<Val>, kind: String) -> Vec<Val> {
    let cur_mod = al_at(mst, 0);
    xal_push_decl_tok(xal_push_decl_tok(mst, concat("@", cur_mod)), concat("(", kind))
}

/// Append sorted uniqueness and capability mask tokens to the declaration stream and return its SHA-256 hash.
pub fn xal_finish_scan_decls(u2: XalIntMap, c2: XalIntMap, mst: Vec<Val>) -> String {
    let ukeys = map_keys(u2);
    let drev1 = if ukeys.is_none() {
        al_at(mst, 6)
    } else {
        xal_push_mask_decls_loop("!u:", xal_sort_str_list(ukeys), u2, al_at(mst, 6))
    };
    let ckeys = map_keys(c2);
    let drev2 = if ckeys.is_none() {
        drev1
    } else {
        xal_push_mask_decls_loop("!c:", xal_sort_str_list(ckeys), c2, drev1)
    };
    if drev2.is_none() {
        ""
    } else {
        xal_hash16(bytes_concat(reverse(drev2)))
    }
}

/// Check whether the signature scanner state is currently inspecting a defun's return-type or capability header.
pub fn xal_scan_in_hdr_p(hst: i64) -> bool {
    ((hst == 9) || ((hst == 10) || ((hst == 12) || ((hst == 13) || ((hst == 14) || (hst == 17))))))
}

/// Single-pass tail-recursive Lisp scanner collecting defun arities, module exports, imports, refs, decl hashes, and !unique/cap masks.
pub fn xal_scan_loop(s: String, i: i64, n: i64, depth: i64, tq: bool, hst: i64, hkind: i64, hname: String, pc: i64, defuns: XalIntMap, ldefuns: XalIntMap, top_ord: Vec<XalStrIntPair>, refs: XalUniqStrSet, mst: Vec<Val>) -> Vec<Val> {
    let cur_mod = al_at(mst, 0);
    let in_mod = (!(cur_mod.len() == 0));
    let bdepth = (if al_truthy(in_mod) { 1 } else { 0 });
    if (i >= n) {
        if al_truthy(in_mod) {
            let (d2, ld2, to2, u2, c2) = xal_finalize_mod_defs_loop(cur_mod, al_at(mst, 1), reverse(al_at(mst, 2)), defuns, ldefuns, top_ord, al_at(mst, 9), al_at(mst, 11));
            let dh16 = xal_finish_scan_decls(u2, c2, mst);
            let tr2 = xal_flush_mod_refs(mst);
            vec![d2, ld2, reverse(to2), refs, al_at(mst, 4), al_at(mst, 5), al_at(mst, 3), dh16, u2, c2, tr2]
        } else {
            let u2 = al_at(mst, 9);
            let c2 = al_at(mst, 11);
            let dh16 = xal_finish_scan_decls(u2, c2, mst);
            vec![
                defuns,
                ldefuns,
                reverse(top_ord),
                refs,
                al_at(mst, 4),
                al_at(mst, 5),
                al_at(mst, 3),
                dh16,
                u2,
                c2,
                al_at(mst, 12)
            ]
        }
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
            xal_scan_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, tq, hst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, mst)
        } else if (c == 59) {
            let nl = bytes_find_byte(s, al_wrap((i + 1)), 10);
            let ni = (if (nl < 0) { n } else { al_wrap((nl + 1)) });
            xal_scan_loop(s, ni, n, depth, tq, hst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, mst)
        } else if (c == 34) {
            let ni = xal_skip_lisp_str(s, al_wrap((i + 1)), n);
            if (depth == bdepth) {
                xal_scan_loop(s, ni, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, refs, mst)
            } else if (hst == 10) {
                xal_scan_loop(s, ni, n, depth, None, 12, hkind, hname, pc, defuns, ldefuns, top_ord, refs, mst)
            } else if al_truthy(xal_scan_in_hdr_p(hst)) {
                let (d2, ld2, to2, nmst) = xal_rec_form_def(hkind, hname, pc, al_at(mst, 7), (if ((hst == 14) || (hst == 17)) { al_at(mst, 10) } else { 0 }), mst, defuns, ldefuns, top_ord);
                xal_scan_loop(s, ni, n, depth, None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            } else {
                let nmst0 = if ((hst == 8) || (hst == 7)) {
                    xal_push_decl_tok(mst, (&s[i..ni] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                } else {
                    mst
                };
                let nmst = if ((hst == 4) && (depth == al_wrap((bdepth + 3)))) {
                    {
                        let ptok = al_at(nmst0, 8);
                        let k = al_wrap((pc - 1));
                        let is_bang = (
                            (ptok == 1) &&
                            ((al_wrap((ni - i)) >= 4) && ((al_at(s, al_wrap((i + 1))) == 33) && ((k >= 0) && (k < 60))))
                        );
                        let um0 = al_at(nmst0, 7);
                        let um1 = if (al_truthy(is_bang) && ((um0 & al_wrap((1 << (k & 63)))) == 0)) {
                            (um0 | al_wrap((1 << (k & 63))))
                        } else {
                            um0
                        };
                        map_put(map_put(nmst0, 7, um1), 8, al_wrap((ptok + 1)))
                    }
                } else {
                    nmst0
                };
                let nhst = (if ((hst == 4) || (hst == 7) || (hst == 8) || (hst == 11)) { hst } else { 0 });
                xal_scan_loop(s, ni, n, depth, None, nhst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, nmst)
            }
        } else if ((c == 39) || (c == 96) || (c == 44)) {
            let is_spl = ((c == 44) && ((al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 64)));
            let ni = (if al_truthy(is_spl) { al_wrap((i + 2)) } else { al_wrap((i + 1)) });
            let nrefs: XalUniqStrSet = (if al_truthy(is_spl) { map_put(refs, "xa-std-proper-list-p", true) } else { refs });
            let mst_s = if al_truthy(is_spl) {
                if al_truthy(in_mod) {
                    map_put(mst, 13, map_put(al_at(mst, 13), "xa-std-proper-list-p", true))
                } else {
                    map_put(mst, 12, map_put(al_at(mst, 12), "xa-std-proper-list-p", true))
                }
            } else {
                mst
            };
            if (depth == bdepth) {
                xal_scan_loop(s, ni, n, depth, ((c == 39) || (c == 96)), 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_s)
            } else if al_truthy(xal_scan_in_hdr_p(hst)) {
                let (d2, ld2, to2, nmst) = xal_rec_form_def(hkind, hname, pc, al_at(mst_s, 7), (if ((hst == 14) || (hst == 17)) { al_at(mst_s, 10) } else { 0 }), mst_s, defuns, ldefuns, top_ord);
                xal_scan_loop(s, ni, n, depth, None, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
            } else {
                let nmst0 = if ((hst == 8) || (hst == 7)) {
                    xal_push_decl_tok(mst_s, (&s[i..ni] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                } else {
                    mst_s
                };
                let nmst = if ((hst == 4) && (depth == al_wrap((bdepth + 3)))) {
                    map_put(nmst0, 8, al_wrap((al_at(nmst0, 8) + 1)))
                } else {
                    nmst0
                };
                let nhst = (if ((hst == 4) || (hst == 7) || (hst == 8) || (hst == 11)) { hst } else { 0 });
                xal_scan_loop(s, ni, n, depth, None, nhst, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, nmst)
            }
        } else if ((c == 35) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 40)) {
            if (depth == bdepth) {
                xal_scan_loop(s, al_wrap((i + 2)), n, al_wrap((depth + 1)), None, 0, 0, "", 0, defuns, ldefuns, top_ord, refs, mst)
            } else if al_truthy(xal_scan_in_hdr_p(hst)) {
                let (d2, ld2, to2, nmst) = xal_rec_form_def(hkind, hname, pc, al_at(mst, 7), (if (hst == 17) { al_at(mst, 10) } else { 0 }), mst, defuns, ldefuns, top_ord);
                xal_scan_loop(s, al_wrap((i + 2)), n, al_wrap((depth + 1)), None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            } else {
                let nmst0 = (if ((hst == 7) || (hst == 8)) { xal_push_decl_tok(mst, "#(") } else { mst });
                let nmst = if ((hst == 4) && (depth == al_wrap((bdepth + 3)))) {
                    map_put(nmst0, 8, al_wrap((al_at(nmst0, 8) + 1)))
                } else {
                    nmst0
                };
                let nhst = (if ((hst == 4) || (hst == 7) || (hst == 8) || (hst == 11)) { hst } else { 0 });
                xal_scan_loop(s, al_wrap((i + 2)), n, al_wrap((depth + 1)), None, nhst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, nmst)
            }
        } else if (c == 40) {
            if (depth == bdepth) {
                if al_truthy(tq) {
                    xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 0, 0, "", 0, defuns, ldefuns, top_ord, refs, mst)
                } else {
                    xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 1, 0, "", 0, defuns, ldefuns, top_ord, refs, mst)
                }
            } else if ((depth == al_wrap((bdepth + 1))) && (hst == 2)) {
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 15, hkind, "", 0, defuns, ldefuns, top_ord, refs, map_put(map_put(map_put(mst, 7, 0), 8, 0), 10, 0))
            } else if ((depth == al_wrap((bdepth + 2))) && (hst == 16)) {
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 18, hkind, hname, 0, defuns, ldefuns, top_ord, refs, mst)
            } else if ((depth == al_wrap((bdepth + 1))) && (hst == 3)) {
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 4, hkind, hname, 0, defuns, ldefuns, top_ord, refs, map_put(map_put(map_put(mst, 7, 0), 8, 0), 10, 0))
            } else if ((depth == al_wrap((bdepth + 2))) && (hst == 4)) {
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 4, hkind, hname, al_wrap((pc + 1)), defuns, ldefuns, top_ord, refs, map_put(mst, 8, 0))
            } else if ((depth == al_wrap((bdepth + 1))) && ((hst == 9) || (hst == 12))) {
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 13, hkind, hname, pc, defuns, ldefuns, top_ord, refs, map_put(mst, 10, 0))
            } else if ((depth == al_wrap((bdepth + 1))) && (hst == 10)) {
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 11, hkind, hname, pc, defuns, ldefuns, top_ord, refs, mst)
            } else if ((hst == 13) || (hst == 14) || (hst == 17)) {
                let (d2, ld2, to2, nmst) = xal_rec_form_def(hkind, hname, pc, al_at(mst, 7), (if (hst == 17) { al_at(mst, 10) } else { 0 }), mst, defuns, ldefuns, top_ord);
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            } else {
                let nmst0 = (if ((hst == 7) || (hst == 8)) { xal_push_decl_tok(mst, "(") } else { mst });
                let nmst = if ((hst == 4) && (depth == al_wrap((bdepth + 3)))) {
                    map_put(nmst0, 8, al_wrap((al_at(nmst0, 8) + 1)))
                } else {
                    nmst0
                };
                let nhst = (if ((hst == 4) || (hst == 7) || (hst == 8) || (hst == 11)) { hst } else { 0 });
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, nhst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, nmst)
            }
        } else if (c == 41) {
            if (depth == 0) {
                xal_scan_loop(s, al_wrap((i + 1)), n, 0, None, 0, 0, "", 0, defuns, ldefuns, top_ord, refs, mst)
            } else if ((depth == 1) && al_truthy(in_mod)) {
                let (d2, ld2, to2, u2, c2) = xal_finalize_mod_defs_loop(cur_mod, al_at(mst, 1), reverse(al_at(mst, 2)), defuns, ldefuns, top_ord, al_at(mst, 9), al_at(mst, 11));
                let tr2 = xal_flush_mod_refs(mst);
                let nmst = map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(mst, 0, ""), 1, HashMap::new()), 2, None), 7, 0), 8, 0), 9, u2), 10, 0), 11, c2), 12, tr2), 13, HashMap::new());
                xal_scan_loop(s, al_wrap((i + 1)), n, 0, None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            } else if ((depth == al_wrap((bdepth + 2))) && (hst == 16)) {
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 3, hkind, hname, 0, defuns, ldefuns, top_ord, refs, map_put(map_put(map_put(mst, 7, 0), 8, 0), 10, 0))
            } else if ((depth == al_wrap((bdepth + 3))) && (hst == 18)) {
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 16, hkind, hname, 0, defuns, ldefuns, top_ord, refs, mst)
            } else if ((depth == al_wrap((bdepth + 2))) && (hst == 4)) {
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 9, hkind, hname, pc, defuns, ldefuns, top_ord, refs, map_put(mst, 10, 0))
            } else if ((depth == al_wrap((bdepth + 1))) && ((hst == 9) || (hst == 10) || (hst == 12) || (hst == 17))) {
                let (d2, ld2, to2, nmst) = xal_rec_form_def(hkind, hname, pc, al_at(mst, 7), 0, mst, defuns, ldefuns, top_ord);
                xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            } else if ((depth == al_wrap((bdepth + 2))) && ((hst == 13) || (hst == 14))) {
                let cm = (if (hst == 14) { al_at(mst, 10) } else { 0 });
                if (cm > 0) {
                    xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 17, hkind, hname, pc, defuns, ldefuns, top_ord, refs, map_put(mst, 10, cm))
                } else {
                    let (d2, ld2, to2, nmst) = xal_rec_form_def(hkind, hname, pc, al_at(mst, 7), 0, mst, defuns, ldefuns, top_ord);
                    xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
                }
            } else {
                let nd = al_wrap((depth - 1));
                let in_decl = ((hst == 6) || ((hst == 7) || (hst == 8)));
                let nmst = (if al_truthy(in_decl) { xal_push_decl_tok(mst, ")") } else { mst });
                let nhst = (if ((hst == 4) && (nd >= al_wrap((bdepth + 2)))) { 4 } else { (if (hst == 11) { (if (nd >= al_wrap((bdepth + 2))) { 11 } else { 12 }) } else { (if ((hst == 7) && (nd >= al_wrap((bdepth + 1)))) { 7 } else { (if ((hst == 8) && (nd >= al_wrap((bdepth + 1)))) { 8 } else { 0 }) }) }) });
                xal_scan_loop(s, al_wrap((i + 1)), n, nd, None, nhst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, nmst)
            }
        } else {
            let (e, has_up) = if (c == 124) {
    (xal_skip_bar_sym(s, al_wrap((i + 1)), n), None)
} else {
    xal_scan_lisp_atom(s, al_wrap((i + 1)), n, ((c >= 65) && (c <= 90)))
};
            let is_dot = ((al_wrap((e - i)) == 1) && (c == 46));
            let is_int = if (!al_truthy(is_dot)) {
                (if ((c == 45) || ((c >= 48) && (c <= 57))) { xal_is_int_slice(s, i, e) } else { None })
            } else {
                None
            };
            let is_sym = ((!al_truthy(is_dot)) && (!al_truthy(is_int)));
            let raw_tok = if (al_truthy(is_sym) || (!(hst == 0))) {
                if (c == 124) {
                    xal_bar_name((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                } else {
                    (&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                }
            } else {
                ""
            };
            let tok = (if al_truthy(has_up) { string_downcase(raw_tok) } else { raw_tok });
            let is_uspl = (if al_truthy(is_sym) { (tok == "unquote-splicing") } else { None });
            let nrefs0: XalUniqStrSet = (if al_truthy(is_sym) { map_put(refs, tok, true) } else { refs });
            let nrefs: XalUniqStrSet = (if al_truthy(is_uspl) { map_put(nrefs0, "xa-std-proper-list-p", true) } else { nrefs0 });
            let mst_tr0 = if al_truthy(is_sym) {
                if al_truthy(in_mod) {
                    map_put(mst, 13, map_put(al_at(mst, 13), tok, true))
                } else {
                    map_put(mst, 12, map_put(al_at(mst, 12), tok, true))
                }
            } else {
                mst
            };
            let mst_tr = if al_truthy(is_uspl) {
                if al_truthy(in_mod) {
                    map_put(mst_tr0, 13, map_put(al_at(mst_tr0, 13), "xa-std-proper-list-p", true))
                } else {
                    map_put(mst_tr0, 12, map_put(al_at(mst_tr0, 12), "xa-std-proper-list-p", true))
                }
            } else {
                mst_tr0
            };
            if (depth == bdepth) {
                xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
            } else if (hst == 1) {
                if ((tok == "defun") || (tok == "def")) {
                    xal_scan_loop(s, e, n, depth, None, 2, 1, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                } else if ((tok == "defun-local") || (tok == "def-")) {
                    xal_scan_loop(s, e, n, depth, None, 2, 2, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                } else if ((!al_truthy(in_mod)) && (tok == "module")) {
                    xal_scan_loop(s, e, n, depth, None, 5, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                } else if (tok == "import") {
                    xal_scan_loop(s, e, n, depth, None, 6, 0, "", 0, defuns, ldefuns, top_ord, nrefs, xal_decl_start(mst_tr, "import"))
                } else if (al_truthy(in_mod) && (tok == "export")) {
                    xal_scan_loop(s, e, n, depth, None, 7, 0, "", 0, defuns, ldefuns, top_ord, nrefs, xal_decl_start(mst_tr, "export"))
                } else if ((tok == "struct") ||
                    (tok == "defstruct") ||
                    (tok == "data") ||
                    (tok == "type") ||
                    (tok == "trait") ||
                    (tok == "impl") ||
                    (tok == "defmacro") ||
                    (tok == "extern-c") ||
                    (tok == "export-c")) {
                    xal_scan_loop(s, e, n, depth, None, 8, 0, "", 0, defuns, ldefuns, top_ord, nrefs, xal_decl_start(mst_tr, tok))
                } else {
                    xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                }
            } else if (hst == 2) {
                if al_truthy(is_int) {
                    xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                } else {
                    xal_scan_loop(s, e, n, depth, None, 3, hkind, tok, 0, defuns, ldefuns, top_ord, nrefs, map_put(map_put(map_put(mst_tr, 7, 0), 8, 0), 10, 0))
                }
            } else if (hst == 3) {
                if ((!(c == 124)) && (tok == "nil")) {
                    xal_scan_loop(s, e, n, depth, None, 9, hkind, hname, 0, defuns, ldefuns, top_ord, nrefs, map_put(map_put(map_put(mst_tr, 7, 0), 8, 0), 10, 0))
                } else {
                    xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                }
            } else if (hst == 4) {
                if (depth == al_wrap((bdepth + 2))) {
                    let npc = (if (al_truthy(is_sym) && (!(tok == "&rest"))) { al_wrap((pc + 1)) } else { pc });
                    xal_scan_loop(s, e, n, depth, None, 4, hkind, hname, npc, defuns, ldefuns, top_ord, nrefs, mst_tr)
                } else {
                    let nmst = (if (depth == al_wrap((bdepth + 3))) { {
                        let ptok = al_at(mst_tr, 8);
                        let k = al_wrap((pc - 1));
                        let is_bang = if (ptok == 1) {
                            if al_truthy(is_sym) {
                                ((tok.len() >= 2) && ((al_at(tok, 0) == 33) && ((k >= 0) && (k < 60))))
                            } else {
                                None
                            }
                        } else {
                            None
                        };
                        let um0 = al_at(mst_tr, 7);
                        let um1 = if (al_truthy(is_bang) && ((um0 & al_wrap((1 << (k & 63)))) == 0)) {
                            (um0 | al_wrap((1 << (k & 63))))
                        } else {
                            um0
                        };
                        map_put(map_put(mst_tr, 7, um1), 8, al_wrap((ptok + 1)))
                    } } else { (if ((depth == al_wrap((bdepth + 4))) &&
                        al_truthy(is_sym) &&
                        ((tok == "!unique") ||
                            (tok == "!vec") ||
                            (tok == "!map") ||
                            (tok == "!i64-vec") ||
                            (tok == "!f64-vec") ||
                            (tok == "!f32-vec") ||
                            (tok == "!i32-vec") ||
                            (tok == "!u8-vec")) &&
                        (al_at(mst_tr, 8) == 2)) { {
                        let k = al_wrap((pc - 1));
                        let um0 = al_at(mst_tr, 7);
                        let um1 = if ((k >= 0) && (k < 60) && ((um0 & al_wrap((1 << (k & 63)))) == 0)) {
                            (um0 | al_wrap((1 << (k & 63))))
                        } else {
                            um0
                        };
                        map_put(mst_tr, 7, um1)
                    } } else { mst_tr }) });
                    xal_scan_loop(s, e, n, depth, None, 4, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, nmst)
                }
            } else if (hst == 5) {
                if (al_truthy(is_sym) && (!(tok == "nil")) && (!(tok == "t"))) {
                    let nmst = map_put(map_put(map_put(map_put(map_put(mst_tr, 0, tok), 1, HashMap::new()), 2, None), 5, map_put(al_at(mst_tr, 5), tok, true)), 13, HashMap::new());
                    xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, nmst)
                } else {
                    xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                }
            } else if (hst == 6) {
                let nmst0 = xal_push_decl_tok(mst_tr, tok);
                let nmst = if (al_truthy(is_sym) && (!(tok == "nil")) && (!(tok == "t"))) {
                    map_put(nmst0, 4, map_put(al_at(nmst0, 4), tok, true))
                } else {
                    nmst0
                };
                xal_scan_loop(s, e, n, depth, None, 8, 0, "", 0, defuns, ldefuns, top_ord, nrefs, nmst)
            } else if (hst == 7) {
                let nmst0 = xal_push_decl_tok(mst_tr, tok);
                let nmst = if (al_truthy(is_sym) && (depth == al_wrap((bdepth + 1))) && (!(tok == "nil")) && (!(tok == "t"))) {
                    map_put(nmst0, 1, map_put(al_at(nmst0, 1), tok, true))
                } else {
                    nmst0
                };
                xal_scan_loop(s, e, n, depth, None, 7, 0, "", 0, defuns, ldefuns, top_ord, nrefs, nmst)
            } else if (hst == 8) {
                xal_scan_loop(s, e, n, depth, None, 8, 0, "", 0, defuns, ldefuns, top_ord, nrefs, xal_push_decl_tok(mst_tr, tok))
            } else if (hst == 9) {
                if (al_truthy(is_sym) && (tok == "->")) {
                    xal_scan_loop(s, e, n, depth, None, 10, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, mst_tr)
                } else {
                    let cm = (if al_truthy(is_sym) { xal_cap_tok_mask(tok) } else { 0 });
                    if (cm > 0) {
                        xal_scan_loop(s, e, n, depth, None, 17, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, map_put(mst_tr, 10, cm))
                    } else {
                        let (d2, ld2, to2, nmst) = xal_rec_form_def(hkind, hname, pc, al_at(mst_tr, 7), 0, mst_tr, defuns, ldefuns, top_ord);
                        xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
                    }
                }
            } else if (hst == 10) {
                xal_scan_loop(s, e, n, depth, None, 12, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, mst_tr)
            } else if (hst == 11) {
                xal_scan_loop(s, e, n, depth, None, 11, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, mst_tr)
            } else if (hst == 12) {
                let cm = (if al_truthy(is_sym) { xal_cap_tok_mask(tok) } else { 0 });
                if (cm > 0) {
                    xal_scan_loop(s, e, n, depth, None, 17, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, map_put(mst_tr, 10, cm))
                } else {
                    let (d2, ld2, to2, nmst) = xal_rec_form_def(hkind, hname, pc, al_at(mst_tr, 7), 0, mst_tr, defuns, ldefuns, top_ord);
                    xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
                }
            } else if (hst == 13) {
                let cm = if (al_truthy(is_sym) && (tok.len() >= 2) && (al_at(tok, 0) == 33)) {
                    xal_cap_tok_mask(tok)
                } else {
                    -1
                };
                if (cm >= 0) {
                    xal_scan_loop(s, e, n, depth, None, 14, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, map_put(mst_tr, 10, cm))
                } else {
                    let (d2, ld2, to2, nmst) = xal_rec_form_def(hkind, hname, pc, al_at(mst_tr, 7), 0, mst_tr, defuns, ldefuns, top_ord);
                    xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
                }
            } else if (hst == 14) {
                let cm = if al_truthy(is_sym) {
                    (al_at(mst_tr, 10) | xal_cap_tok_mask(tok))
                } else {
                    al_at(mst_tr, 10)
                };
                xal_scan_loop(s, e, n, depth, None, 14, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, map_put(mst_tr, 10, cm))
            } else if (hst == 15) {
                if (!al_truthy(is_sym)) {
                    xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                } else {
                    xal_scan_loop(s, e, n, depth, None, 16, hkind, tok, 0, defuns, ldefuns, top_ord, nrefs, map_put(map_put(map_put(mst_tr, 7, 0), 8, 0), 10, 0))
                }
            } else if (hst == 16) {
                if al_truthy(is_sym) {
                    xal_scan_loop(s, e, n, depth, None, 16, hkind, hname, 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                } else {
                    xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                }
            } else if (hst == 18) {
                if al_truthy(is_sym) {
                    xal_scan_loop(s, e, n, depth, None, 18, hkind, hname, 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                } else {
                    xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                }
            } else if (hst == 17) {
                let (d2, ld2, to2, nmst) = xal_rec_form_def(hkind, hname, pc, al_at(mst_tr, 7), al_at(mst_tr, 10), mst_tr, defuns, ldefuns, top_ord);
                xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
            } else {
                xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
            }
        }
    }
}

/// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
pub fn xal_skip_shebang(s: String, n: i64) -> i64 {
    if ((n >= 2) && (al_at(s, 0) == 35) && (al_at(s, 1) == 33)) {
        let nl = bytes_find_byte(s, 2, 10);
        if (nl < 0) {
            n
        } else {
            al_wrap((nl + 1))
        }
    } else {
        0
    }
}

/// Run the single-pass signature scanner over a source string to produce module/signature metadata.
pub fn xal_scan_sigs(src: String) -> Vec<Val> {
    let n = src.len();
    xal_scan_loop(src, xal_skip_shebang(src, n), n, 0, None, 0, 0, "", 0, HashMap::new(), HashMap::new(), None, HashMap::new(), vec![
        "",
        HashMap::new(),
        None,
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        None,
        0,
        0,
        HashMap::new(),
        0,
        HashMap::new(),
        HashMap::new(),
        HashMap::new()
    ])
}

/// Pack ordered (name . arity) public definitions into binary [u32 slen, name, u32 arity] records.
pub fn xal_pack_top_ord_loop(xs: Vec<XalStrIntPair>, acc: XalStrList) -> String {
    if xs.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let p = head(xs);
        let nm = head(p);
        let ar = tail(p);
        xal_pack_top_ord_loop(tail(xs), cons(bytes_u32(ar), cons(nm, cons(bytes_u32(nm.len()), acc))))
    }
}

/// Pack candidate external symbol references (excluding locally defined functions) for dependency resolution.
pub fn xal_pack_ext_cands_loop(keys: XalStrList, defuns: XalIntMap, ldefuns: XalIntMap, mod_raw: XalStrSet, top_refs: XalStrSet, acc: XalStrList) -> String {
    if keys.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let k = head(keys);
        if (defuns.contains_key(k) ||
            ldefuns.contains_key(k) ||
            (mod_raw.contains_key(k) && (!top_refs.contains_key(k)))) {
            xal_pack_ext_cands_loop(tail(keys), defuns, ldefuns, mod_raw, top_refs, acc)
        } else {
            xal_pack_ext_cands_loop(tail(keys), defuns, ldefuns, mod_raw, top_refs, cons(k, cons(bytes_u32(k.len()), acc)))
        }
    }
}

/// Pack referenced symbols pruned by local defuns/module-locals so XIF meta lookup still sees sibling type names.
pub fn xal_pack_pruned_refs_loop(keys: XalStrList, defuns: XalIntMap, ldefuns: XalIntMap, mod_raw: XalStrSet, top_refs: XalStrSet, acc: XalStrList) -> String {
    if keys.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let k = head(keys);
        if (defuns.contains_key(k) ||
            ldefuns.contains_key(k) ||
            (mod_raw.contains_key(k) && (!top_refs.contains_key(k)))) {
            xal_pack_pruned_refs_loop(tail(keys), defuns, ldefuns, mod_raw, top_refs, cons(k, cons(bytes_u32(k.len()), acc)))
        } else {
            xal_pack_pruned_refs_loop(tail(keys), defuns, ldefuns, mod_raw, top_refs, acc)
        }
    }
}

/// Pack external module import names (excluding inline-defined modules) into binary records.
pub fn xal_pack_imports_loop(keys: XalStrList, self_mods: XalStrSet, acc: XalStrList) -> String {
    if keys.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let k = head(keys);
        if self_mods.contains_key(k) {
            xal_pack_imports_loop(tail(keys), self_mods, acc)
        } else {
            xal_pack_imports_loop(tail(keys), self_mods, cons(k, cons(bytes_u32(k.len()), acc)))
        }
    }
}

/// Compact cached signature summary vec (11 slots: top-ord, ext-cands, imports, decls-h16, uniq-bin, cap-bin, pruned-refs):
/// 0:size 1:mtime 2:sig-entry-hash 3:has-std-parse 4:top-ord-bin 5:ext-cands-bin 6:imports-bin 7:decls-h16 8:uniq-bin 9:cap-bin 10:pruned-refs-bin
/// Scanner-semantics version mixed into XSG8 entry hashes and XPL2 plan keys; bump whenever xal-scan-sigs changes.
pub fn xal_sig_scanner_ver() -> String {
    "xsg8-scan-v5"
}

/// Mix the active signature scanner version with a source file's SHA-256 so scanner upgrades invalidate stale _sigs_v8.bin entries.
pub fn xal_sig_entry_hash(src_hash16: String) -> String {
    xal_hash16_multi(vec![xal_sig_scanner_ver(), src_hash16])
}

/// Scan a source file inside a temporary arena and pack its 11-slot XSG8 cached signature summary vector.
pub fn xal_scan_summary(src: String, sz: Val, mt: Val, hash16: String) -> Vec<Val> {
    {
        // with-arena
        let sig = xal_scan_sigs(src);
        let defuns = al_at(sig, 0);
        let ldefuns = al_at(sig, 1);
        let top_ord = al_at(sig, 2);
        let refs = al_at(sig, 3);
        let imports = al_at(sig, 4);
        let self_mods = al_at(sig, 5);
        let mod_raw = al_at(sig, 6);
        let dbin = al_at(sig, 7);
        let ubin = xal_pack_u64_map(al_at(sig, 8));
        let cbin_caps = xal_pack_u64_map(al_at(sig, 9));
        let has_std = (defuns.contains_key("xa-std-parse-lisp") || ldefuns.contains_key("xa-std-parse-lisp"));
        let tbin = xal_pack_top_ord_loop(top_ord, None);
        let ref_keys = xal_sort_str_list(map_keys(refs));
        let cbin = xal_pack_ext_cands_loop(ref_keys, defuns, ldefuns, mod_raw, al_at(sig, 10), None);
        let pbin = xal_pack_pruned_refs_loop(ref_keys, defuns, ldefuns, mod_raw, al_at(sig, 10), None);
        let ibin = xal_pack_imports_loop(xal_sort_str_list(map_keys(imports)), self_mods, None);
        vec![sz, mt, xal_sig_entry_hash(hash16), has_std, tbin, cbin, ibin, dbin, ubin, cbin_caps, pbin]
    }
}

/// Binary Sig Cache (_sigs_v8.bin, magic "XSG8": zero-decode-loop O(1) entry slicing!)
/// Serialize sorted signature cache map entries into the XSG8 binary blob.
pub fn xal_enc_sig_entries(keys: XalStrList, cmap: XalVecMap, acc: XalStrList) -> String {
    if keys.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let p = head(keys);
        let ent = cmap.get(p);
        let sz = al_at(ent, 0);
        let mt = al_at(ent, 1);
        let h16 = al_at(ent, 2);
        let hstd = (if al_truthy(al_at(ent, 3)) { 1 } else { 0 });
        let tbin = al_at(ent, 4);
        let cbin = al_at(ent, 5);
        let ibin = al_at(ent, 6);
        let dbin = al_at(ent, 7);
        let ubin = al_at(ent, 8);
        let cpbin = al_at(ent, 9);
        let pbin = al_at(ent, 10);
        let a1 = cons(p, cons(bytes_u32(p.len()), acc));
        let __th_1 = cons(bytes_u32(hstd), cons(h16, cons(bytes_u64(mt), cons(bytes_u64(sz), a1))));
        let __th_2 = cons(bytes_u32(tbin.len()), __th_1);
        let __th_3 = cons(tbin, __th_2);
        let __th_4 = cons(bytes_u32(cbin.len()), __th_3);
        let __th_5 = cons(cbin, __th_4);
        let __th_6 = cons(bytes_u32(ibin.len()), __th_5);
        let __th_7 = cons(ibin, __th_6);
        let __th_8 = cons(bytes_u32(dbin.len()), __th_7);
        let __th_9 = cons(dbin, __th_8);
        let __th_10 = cons(bytes_u32(ubin.len()), __th_9);
        let __th_11 = cons(ubin, __th_10);
        let __th_12 = cons(bytes_u32(cpbin.len()), __th_11);
        let __th_13 = cons(cpbin, __th_12);
        let __th_14 = cons(bytes_u32(pbin.len()), __th_13);
        let __th_15 = cons(pbin, __th_14);
        xal_enc_sig_entries(tail(keys), cmap, __th_15)
    }
}

/// Atomically write and HMAC-sign the _sigs_v8.bin (XSG8) signature cache file.
// !caps: (!io !fs)
pub fn xal_save_sig_cache(key: String, cache_path: String, cmap: XalVecMap) -> bool {
    let keys = xal_sort_str_list(map_keys(cmap));
    let hdr = vec![bytes_u32(xal_list_len(keys)), "XSG8"];
    let blob = xal_enc_sig_entries(keys, cmap, hdr);
    xal_atomic_write_auth(key, blob, cache_path, 420, "sigs")
}

/// Decode XSG8 binary signature cache entries into a path->summary-vector map with strict bounds checking.
pub fn xal_dec_sig_entries(buf: String, pos: i64, n: i64, rem: i64, cmap: XalUniqVecMap) -> XalUniqVecMap {
    if (rem <= 0) {
        if (pos == n) {
            cmap
        } else {
            panic!("{}", "Trailing bytes in XSG8 sig cache");
        }
    } else if (pos >= n) {
        panic!("{}", "Truncated XSG8 sig cache");
    } else {
        let (p, p1) = xal_read_str_at(buf, pos);
        let sz = xal_read_u64_at(buf, p1);
        let mt = xal_read_u64_at(buf, al_wrap((p1 + 8)));
        let h16 = xal_read_slice_at(buf, al_wrap((p1 + 16)), 64, "XSG8 hash16");
        let hstd = (!(xal_read_u32_at(buf, al_wrap((p1 + 80))) == 0));
        let tl = xal_read_u32_at(buf, al_wrap((p1 + 84)));
        let t0 = al_wrap((p1 + 88));
        let tbin = xal_read_slice_at(buf, t0, tl, "XSG8 top-ord");
        let t1 = al_wrap((t0 + tl));
        let cl = xal_read_u32_at(buf, t1);
        let c0 = al_wrap((t1 + 4));
        let cbin = xal_read_slice_at(buf, c0, cl, "XSG8 ext-cands");
        let c1 = al_wrap((c0 + cl));
        let il = xal_read_u32_at(buf, c1);
        let i0 = al_wrap((c1 + 4));
        let ibin = xal_read_slice_at(buf, i0, il, "XSG8 imports");
        let i1 = al_wrap((i0 + il));
        let dl = xal_read_u32_at(buf, i1);
        let d0 = al_wrap((i1 + 4));
        let dbin = xal_read_slice_at(buf, d0, dl, "XSG8 decls");
        let d1 = al_wrap((d0 + dl));
        let ul = xal_read_u32_at(buf, d1);
        let u0 = al_wrap((d1 + 4));
        let ubin = xal_read_slice_at(buf, u0, ul, "XSG8 uniqs");
        let u1 = al_wrap((u0 + ul));
        let cpl = xal_read_u32_at(buf, u1);
        let cp0 = al_wrap((u1 + 4));
        let cpbin = xal_read_slice_at(buf, cp0, cpl, "XSG8 caps");
        let cp1 = al_wrap((cp0 + cpl));
        let pl = xal_read_u32_at(buf, cp1);
        let p0 = al_wrap((cp1 + 4));
        let pbin = xal_read_slice_at(buf, p0, pl, "XSG8 pruned-refs");
        let p2 = al_wrap((p0 + pl));
        xal_dec_sig_entries(buf, p2, n, al_wrap((rem - 1)), map_put(cmap, p, vec![sz, mt, h16, hstd, tbin, cbin, ibin, dbin, ubin, cpbin, pbin]))
    }
}

/// Authenticate via HMAC-SHA256 and decode the XSG8 signature cache, returning an empty map on miss.
// !caps: (!fs-ro !try)
pub fn xal_load_sig_cache(key: String, cache_path: String) -> XalVecMap {
    let buf = xal_read_authentic(key, cache_path);
    if buf.is_none() {
        HashMap::new()
    } else if (buf.len() < 8) {
        panic!("{}", "Truncated XSG8 sig cache header");
    } else if (!(al_truthy(string_eq_at(buf, 0, "XSG8")))) {
        panic!("{}", "Invalid XSG8 sig cache header");
    } else {
        let cnt = xal_read_u32_at(buf, 4);
        if ((cnt < 0) || (cnt > 1000000)) {
            panic!("{}", "Invalid XSG8 sig cache entry count");
        } else {
            xal_dec_sig_entries(buf, 8, buf.len(), cnt, HashMap::new())
        }
    }
}

/// Format externs alist
/// Format extern signature alist entries (arity plus optional uniqueness and capability masks) as safely quoted S-expression strings.
pub fn xal_fmt_extern_items(xs: Vec<XalStrAnyPair>, acc: XalStrList) -> XalStrList {
    if xs.is_none() {
        reverse(acc)
    } else {
        let e = head(xs);
        let nm = format_sexp(head(e));
        let v = tail(e);
        let item = if pairp(v) {
            {
                let ar = head(v);
                let rest = tail(v);
                if pairp(rest) {
                    bytes_concat(vec!["(", nm, " ", ar.to_string(), " ", head(rest).to_string(), " . ", tail(rest).to_string(), ")"])
                } else {
                    bytes_concat(vec!["(", nm, " ", ar.to_string(), " . ", rest.to_string(), ")"])
                }
            }
        } else {
            bytes_concat(vec!["(", nm, " . ", v.to_string(), ")"])
        };
        xal_fmt_extern_items(tail(xs), cons(item, acc))
    }
}

/// Render the externs signature list written to temporary compiler externs files.
pub fn xal_format_externs(externs: Vec<XalStrAnyPair>) -> String {
    if externs.is_none() {
        "()\n"
    } else {
        bytes_concat(vec!["(", string_join(xal_fmt_extern_items(externs, None), " "), ")\n"])
    }
}

/// Parse non-comment manifest lines, resolving each entry relative to CWD or the manifest directory.
// !caps: (!fs-ro !try)
pub fn xal_read_manifest_loop(text: String, pos: i64, n: i64, man_dir: String, acc: XalStrList) -> Val {
    if (pos >= n) {
        (reverse(acc), None)
    } else {
        let nl = bytes_find_byte(text, pos, 10);
        let raw_end = (if (nl < 0) { n } else { nl });
        let nxt = (if (nl < 0) { n } else { al_wrap((nl + 1)) });
        let l0 = xal_skip_ws_l(text, pos, raw_end);
        let l1 = xal_trim_ws_r(text, l0, raw_end);
        if ((l0 >= l1) || (al_at(text, l0) == 35)) {
            xal_read_manifest_loop(text, nxt, n, man_dir, acc)
        } else {
            let line = (&text[l0..l1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if al_truthy(xal_stat_quiet(line)) {
                xal_read_manifest_loop(text, nxt, n, man_dir, cons(line, acc))
            } else {
                let rel = xal_path_join(man_dir, line);
                if al_truthy(xal_stat_quiet(rel)) {
                    xal_read_manifest_loop(text, nxt, n, man_dir, cons(rel, acc))
                } else {
                    (None, concat("Manifest entry not found: ", line))
                }
            }
        }
    }
}

/// Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
/// `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
/// their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
/// The linker gives each file its own scope for `def-`/`defun-local` helpers (a private helper may shadow a public name of
/// another file inside its own unit), so only two PUBLIC definitions of one name in different files are an error here
/// (the whole-program CLI path rejects private collisions too, since it has one flat scope).
/// Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil otherwise.
pub fn xal_dup_def_name(f: Val) -> Val {
    if (pairp(f) &&
        pairp(tail(f)) &&
        symbolp(head(f)) &&
        ((head(f).to_string() == "def") ||
            (head(f).to_string() == "defun") ||
            (head(f).to_string() == "def-") ||
            (head(f).to_string() == "defun-local"))) {
        let hdr = nth(1, f);
        let nm = (if symbolp(hdr) { hdr } else { (if (pairp(hdr) && symbolp(head(hdr))) { head(hdr) } else { None }) });
        if al_truthy(nm) {
            cons(nm.to_string(), ((head(f).to_string() == "def") || (head(f).to_string() == "defun")))
        } else {
            None
        }
    } else {
        None
    }
}

/// Scan one parsed file's top-level forms for cross-file duplicate definitions under strict or public-only rules.
pub fn xal_dup_scan_forms(forms: Vec<Val>, path: String, seen: HashMap<String, (String, Val)>, strict: bool) -> Val {
    if forms.is_none() {
        seen
    } else {
        let d = xal_dup_def_name(head(forms));
        let nm = (if al_truthy(d) { head(d) } else { None });
        let prev = (if al_truthy(nm) { seen.get(nm) } else { None });
        let pub_path = (if al_truthy(prev) { tail(prev) } else { None });
        if nm.is_none() {
            xal_dup_scan_forms(tail(forms), path, seen, strict)
        } else if (string_find(string_downcase(nm), "__xat_", 0) >= 0) {
            concat("Link error: forbidden internal compiler name ", string_downcase(nm), " in ", path, ": the __xat_ prefix is reserved for trait lowering")
        } else if (al_truthy(strict) && al_truthy(prev) && (!(head(prev) == path))) {
            concat("Duplicate definition of ", nm, " (in ", head(prev), " and ", path, ")")
        } else if (al_truthy(tail(d)) && al_truthy(pub_path) && (!(pub_path == path))) {
            concat("Duplicate definition of ", nm, " (in ", pub_path, " and ", path, ")")
        } else {
            xal_dup_scan_forms(tail(forms), path, map_put(seen, nm, cons(
                (if al_truthy(prev) { head(prev) } else { path }),
                if al_truthy(tail(d)) {
                    (if al_truthy(pub_path) { pub_path } else { path })
                } else {
                    pub_path
                }
            )), strict)
        }
    }
}

/// Parse and check a list of manifest source files for cross-file duplicate definitions.
// !caps: !fs-ro
pub fn xal_dup_scan_files(paths: XalStrList, seen: HashMap<String, (String, Val)>, strict: bool) -> Val {
    if paths.is_none() {
        None
    } else {
        let pr = xal_dup_parse(read_file(head(paths)));
        let r = if al_truthy(head(pr)) {
            xal_dup_scan_forms(tail(pr), head(paths), seen, strict)
        } else {
            seen
        };
        if stringp(r) {
            r
        } else {
            xal_dup_scan_files(tail(paths), r, strict)
        }
    }
}

/// Parse Alien source via pure try-parse-lisp for duplicate-definition checking, returning (nil . nil) on parse error.
pub fn xal_dup_parse(src: String) -> (bool, Vec<Val>) {
    let r = try_parse_lisp(src);
    if al_eq(al_at(r, 0), sym("ok")) {
        cons(true, al_at(r, 1))
    } else {
        cons(None, None)
    }
}

/// Extract `(name . is-pub)` top-level definition entries from parsed forms in source order.
pub fn xal_dup_extract_defs(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let d = xal_dup_def_name(head(forms));
        xal_dup_extract_defs(tail(forms), (if al_truthy(d) { cons(d, acc) } else { acc }))
    }
}

/// Skip a double-quoted string returning the index after its closing quote, or -1 if unterminated.
pub fn xal_dup_skip_str(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        -1
    } else {
        let c = al_at(s, i);
        if (c == 34) {
            al_wrap((i + 1))
        } else if (c == 92) {
            if (al_wrap((i + 1)) >= n) {
                -1
            } else {
                xal_dup_skip_str(s, al_wrap((i + 2)), n)
            }
        } else {
            xal_dup_skip_str(s, al_wrap((i + 1)), n)
        }
    }
}

/// Skip a '|...|' escaped symbol returning the index after its closing bar, or -1 if unterminated.
pub fn xal_dup_skip_bar(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        -1
    } else {
        let c = al_at(s, i);
        if (c == 124) {
            al_wrap((i + 1))
        } else if (c == 92) {
            if (al_wrap((i + 1)) >= n) {
                -1
            } else {
                xal_dup_skip_bar(s, al_wrap((i + 2)), n)
            }
        } else {
            xal_dup_skip_bar(s, al_wrap((i + 1)), n)
        }
    }
}

/// Fast zero-AST depth-0 scanner extracting top-level `(def|defun|def-|defun-local name ...)` entries,
/// returning `(t . defs)` or `(nil . nil)` when rare escapes, `#(`, dotted pairs, dangling quotes, or syntax require full `parse-lisp` fallback.
pub fn xal_dup_fast_loop(s: Val, i: Val, n: Val, depth: Val, st: Val, is_pub: Val, qp: Val, acc: Val) -> Val {
    if (i >= n) {
        if ((depth == 0) && (!al_truthy(qp))) {
            cons(true, reverse(acc))
        } else {
            cons(None, None)
        }
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
            xal_dup_fast_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, st, is_pub, qp, acc)
        } else if (c < 32) {
            cons(None, None)
        } else if (c == 59) {
            let nl = bytes_find_byte(s, al_wrap((i + 1)), 10);
            xal_dup_fast_loop(s, (if (nl < 0) { n } else { al_wrap((nl + 1)) }), n, depth, st, is_pub, qp, acc)
        } else if (c == 34) {
            let ni = xal_dup_skip_str(s, al_wrap((i + 1)), n);
            if (ni < 0) {
                cons(None, None)
            } else {
                xal_dup_fast_loop(s, ni, n, depth, (if ((st == 1) || (st == 2)) { 0 } else { st }), (if ((st == 1) || (st == 2)) { None } else { is_pub }), None, acc)
            }
        } else if (c == 124) {
            if ((st == 1) || (st == 2)) {
                cons(None, None)
            } else {
                let ni = xal_dup_skip_bar(s, al_wrap((i + 1)), n);
                if (ni < 0) {
                    cons(None, None)
                } else {
                    xal_dup_fast_loop(s, ni, n, depth, st, is_pub, None, acc)
                }
            }
        } else if ((c == 39) || (c == 96)) {
            if ((st == 1) || (st == 2) || (depth == 0)) {
                cons(None, None)
            } else {
                xal_dup_fast_loop(s, al_wrap((i + 1)), n, depth, st, is_pub, true, acc)
            }
        } else if (c == 44) {
            if ((st == 1) || (st == 2) || (depth == 0)) {
                cons(None, None)
            } else {
                let ni = if ((al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 64)) {
                    al_wrap((i + 2))
                } else {
                    al_wrap((i + 1))
                };
                xal_dup_fast_loop(s, ni, n, depth, st, is_pub, true, acc)
            }
        } else if ((c == 35) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 40)) {
            cons(None, None)
        } else if (c == 40) {
            if (depth == 0) {
                xal_dup_fast_loop(s, al_wrap((i + 1)), n, 1, 1, None, None, acc)
            } else if (st == 2) {
                cons(None, None)
            } else {
                xal_dup_fast_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 0, None, None, acc)
            }
        } else if (c == 41) {
            if ((depth <= 0) || al_truthy(qp)) {
                cons(None, None)
            } else {
                xal_dup_fast_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), 0, None, None, acc)
            }
        } else {
            let e = bytes_scan_atom(s, al_wrap((i + 1)));
            if ((al_wrap((e - i)) == 1) && (c == 46)) {
                cons(None, None)
            } else if (st == 1) {
                let tok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if ((tok == "def") || (tok == "defun")) {
                    xal_dup_fast_loop(s, e, n, depth, 2, true, None, acc)
                } else if ((tok == "def-") || (tok == "defun-local")) {
                    xal_dup_fast_loop(s, e, n, depth, 2, None, None, acc)
                } else {
                    xal_dup_fast_loop(s, e, n, depth, 0, None, None, acc)
                }
            } else if (st == 2) {
                let nm = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if ((nm.len() == 0) ||
                    (c == 35) ||
                    (nm == ".") ||
                    (nm == "nil") ||
                    ((c >= 48) && (c <= 57)) ||
                    (((c == 45) || (c == 43)) &&
                        (nm.len() > 1) &&
                        ((al_at(s, al_wrap((i + 1))) == 46) ||
                            ((al_at(s, al_wrap((i + 1))) >= 48) && (al_at(s, al_wrap((i + 1))) <= 57))))) {
                    cons(None, None)
                } else {
                    xal_dup_fast_loop(s, e, n, depth, 0, None, None, cons(cons(nm, is_pub), acc))
                }
            } else {
                xal_dup_fast_loop(s, e, n, depth, 0, None, None, acc)
            }
        }
    }
}

/// Extract top-level def entries using the zero-AST fast scanner, falling back to full `parse-lisp` on rare syntax.
// !caps: !try
pub fn xal_dup_defs_for_src(src: Val) -> Val {
    let n = src.len();
    let start = xal_skip_shebang(src, n);
    let fr = xal_dup_fast_loop(src, start, n, 0, 0, None, None, None);
    if al_truthy(head(fr)) {
        tail(fr)
    } else {
        let pr = xal_dup_parse(src);
        if al_truthy(head(pr)) {
            xal_dup_extract_defs(tail(pr), None)
        } else {
            None
        }
    }
}

/// Actor worker scanning manifest source files in parallel to extract top-level definition lists (catching I/O errors cleanly).
// !caps: (!fs-ro !actors !try)
pub fn xal_dup_worker_loop(parent: Val) -> Val {
    let cont = {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            None => {
                None
            }
            job => {
                let src = xal_read_input(tail(job));
                if src.is_none() {
                    send(parent, vec![sym("err"), self_(), head(job), concat("Cannot read ", tail(job))]);
                } else {
                    send(parent, vec![sym("ok"), self_(), head(job), xal_dup_defs_for_src(src)]);
                }
                true
            }
        }
    };
    if al_truthy(cont) {
        xal_dup_worker_loop(parent)
    } else {
        None
    }
}

/// Spawn n actor workers for parallel duplicate-definition parsing.
// !caps: (!fs-ro !actors !try)
pub fn xal_spawn_dup_workers(parent: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xal_spawn_dup_workers(parent, al_wrap((n - 1)), cons(spawn(xal_dup_worker_loop, vec![parent]), acc))
    }
}

/// Coordinator loop feeding indexed file paths to duplicate-scan workers, draining cleanly on worker errors.
// !caps: !actors
pub fn xal_dup_pool_loop(rem_jobs: Val, pending: Val, res_map: Val, first_err: Val) -> Val {
    if (pending <= 0) {
        (res_map, first_err)
    } else {
        let msg = {
            let __xar_msg = recv(); // recv-match
            if (is_vec(__xar_msg) && __xar_msg.len() == 4 && (__xar_msg[0] == sym("ok"))) {
                let wpid = __xar_msg[1];
                let idx = __xar_msg[2];
                let defs = __xar_msg[3];
                vec![sym("ok"), wpid, idx, defs]
            } else if (is_vec(__xar_msg) && __xar_msg.len() == 4 && (__xar_msg[0] == sym("err"))) {
                let wpid = __xar_msg[1];
                let idx = __xar_msg[2];
                let err = __xar_msg[3];
                vec![sym("err"), wpid, idx, err]
            } else {
                None
            }
        };
        let tag = al_at(msg, 0);
        let wpid = al_at(msg, 1);
        let idx = al_at(msg, 2);
        let val = al_at(msg, 3);
        let nerr = if (first_err.is_none() && al_eq(tag, sym("err"))) {
            (if stringp(val) { val } else { format_sexp(val) })
        } else {
            first_err
        };
        let nmap = (if al_eq(tag, sym("ok")) { map_put(res_map, idx, val) } else { res_map });
        if (rem_jobs.is_none() || (!nerr.is_none())) {
            send(wpid, None);
            xal_dup_pool_loop(None, al_wrap((pending - 1)), nmap, nerr)
        } else {
            send(wpid, head(rem_jobs));
            xal_dup_pool_loop(tail(rem_jobs), pending, nmap, nerr)
        }
    }
}

/// Merge one file's extracted `(name . is-pub)` list into `seen`, returning an error string on collision. A source
/// definition taking the `__xat_` namespace the trait lowering owns is refused outright: it would stand in for an
/// impl helper or specialization another unit links against.
pub fn xal_dup_merge_one(defs: Val, path: Val, seen: Val, strict: Val) -> Val {
    if defs.is_none() {
        seen
    } else {
        let d = head(defs);
        let nm = head(d);
        let prev = seen.get(nm);
        let pub_path = (if al_truthy(prev) { tail(prev) } else { None });
        if (string_find(string_downcase(nm), "__xat_", 0) >= 0) {
            concat("Link error: forbidden internal compiler name ", string_downcase(nm), " in ", path, ": the __xat_ prefix is reserved for trait lowering")
        } else if (al_truthy(strict) && al_truthy(prev) && (!(head(prev) == path))) {
            concat("Duplicate definition of ", nm, " (in ", head(prev), " and ", path, ")")
        } else if (al_truthy(tail(d)) && al_truthy(pub_path) && (!(pub_path == path))) {
            concat("Duplicate definition of ", nm, " (in ", pub_path, " and ", path, ")")
        } else {
            xal_dup_merge_one(tail(defs), path, map_put(seen, nm, cons(
                (if al_truthy(prev) { head(prev) } else { path }),
                if al_truthy(tail(d)) {
                    (if al_truthy(pub_path) { pub_path } else { path })
                } else {
                    pub_path
                }
            )), strict)
        }
    }
}

/// Merge per-file extracted definition lists in deterministic manifest order to detect cross-file duplicates.
pub fn xal_dup_merge_all(paths: Val, idx: Val, res_map: Val, seen: Val, strict: Val) -> Val {
    if paths.is_none() {
        None
    } else {
        let r = xal_dup_merge_one(res_map.get(idx), head(paths), seen, strict);
        if stringp(r) {
            r
        } else {
            xal_dup_merge_all(tail(paths), al_wrap((idx + 1)), res_map, r, strict)
        }
    }
}

/// Check manifest source files for cross-file duplicate public definitions, reusing preloaded src-map and avoiding actor overhead on small manifests.
// !caps: (!fs-ro !try)
pub fn xal_dup_scan_srcs_seq(paths: Val, idx: Val, src_map: Val, seen: Val, strict: Val) -> Val {
    if paths.is_none() {
        None
    } else {
        let p = head(paths);
        let cached = (if al_truthy(src_map) { src_map.get(idx) } else { None });
        let src = (if al_truthy(cached) { cached } else { xal_read_input(p) });
        if src.is_none() {
            concat("Cannot read source during duplicate check: ", p)
        } else {
            let r = xal_dup_merge_one(xal_dup_defs_for_src(src), p, seen, strict);
            if stringp(r) {
                r
            } else {
                xal_dup_scan_srcs_seq(tail(paths), al_wrap((idx + 1)), src_map, r, strict)
            }
        }
    }
}

/// Check manifest source files for cross-file duplicate public definitions, fast-pathing in-memory src-map sequentially.
// !caps: (!fs-ro !actors !try)
pub fn xal_manifest_dup_err_with_srcs(paths: Val, workers: Val, src_map: Val) -> Val {
    if ((!src_map.is_none()) || (workers <= 1) || paths.is_none() || tail(paths).is_none()) {
        xal_dup_scan_srcs_seq(paths, 0, src_map, HashMap::new(), None)
    } else {
        xal_manifest_dup_err_par(paths, workers)
    }
}

/// Check manifest source files for cross-file duplicate public definitions in parallel when workers > 1.
// !caps: (!fs-ro !actors !try)
pub fn xal_manifest_dup_err_par(paths: Val, workers: Val) -> Val {
    if ((workers <= 1) || paths.is_none() || tail(paths).is_none()) {
        xal_dup_scan_files(paths, HashMap::new(), None)
    } else {
        let jobs = xal_mk_idx_path_jobs(paths, 0, None);
        let nw = xal_min2(workers, xal_list_len(jobs));
        let pids = xal_spawn_dup_workers(self_(), nw, None);
        let (rem, pend) = xal_dispatch_init(pids, jobs, 0);
        let (res_map, werr) = xal_dup_pool_loop(rem, pend, HashMap::new(), None);
        if (!werr.is_none()) {
            concat("Cannot read source during duplicate check: ", werr)
        } else {
            xal_dup_merge_all(paths, 0, res_map, HashMap::new(), None)
        }
    }
}

/// Check manifest source files for cross-file duplicate public definitions (private helpers are unit-scoped in XAO).
// !caps: !fs-ro
pub fn xal_manifest_dup_err(paths: XalStrList) -> Val {
    xal_dup_scan_files(paths, HashMap::new(), None)
}

/// Read and resolve all source file paths from an Alien manifest file.
// !caps: (!fs-ro !try)
pub fn xal_read_manifest(manifest_path: String) -> Val {
    let text = (if xal_stat_quiet(manifest_path).is_none() { None } else { xal_read_input(manifest_path) });
    if text.is_none() {
        (None, concat("Manifest file not found or unreadable: ", manifest_path))
    } else {
        xal_read_manifest_loop(text, 0, text.len(), xal_path_dirname(manifest_path), None)
    }
}

/// Construct the 64-byte ELF64 ET_EXEC header for x86-64 (EM_X86_64) or AArch64 (EM_AARCH64).
pub fn xal_pack_ehdr_arch(entry_va: i64, is_a64: bool) -> String {
    bytes_concat(
        vec![
            bytes_byte(127),
            "ELF",
            bytes_byte(2),
            bytes_byte(1),
            bytes_byte(1),
            bytes_byte(0),
            bytes_u64(0),
            bytes_u32((if al_truthy(is_a64) { 11993090 } else { 4063234 })),
            bytes_u32(1),
            bytes_u64(entry_va),
            bytes_u64(64),
            bytes_u64(0),
            bytes_u32(0),
            bytes_u32(3670080),
            bytes_u32(2),
            bytes_u32(0)
        ]
    )
}

/// Construct the default x86-64 64-byte ELF64 executable header.
pub fn xal_pack_ehdr(entry_va: i64) -> String {
    xal_pack_ehdr_arch(entry_va, None)
}

/// Construct a 56-byte PT_LOAD ELF64 program header with explicit alignment (4 KiB x86-64, 64 KiB AArch64).
pub fn xal_pack_phdr_align(flags: i64, off: i64, vaddr: i64, filesz: i64, memsz: i64, palign: i64) -> String {
    bytes_concat(
        vec![
            bytes_u32(1),
            bytes_u32(flags),
            bytes_u64(off),
            bytes_u64(vaddr),
            bytes_u64(vaddr),
            bytes_u64(filesz),
            bytes_u64(memsz),
            bytes_u64(palign)
        ]
    )
}

/// Construct a 4 KiB-aligned PT_LOAD ELF64 program header.
pub fn xal_pack_phdr(flags: i64, off: i64, vaddr: i64, filesz: i64, memsz: i64) -> String {
    xal_pack_phdr_align(flags, off, vaddr, filesz, memsz, 4096)
}

/// Register packed definitions into the symbol map, preserving wire order and offset diagnostics.
pub fn xal_reg_defs_loop(defs_bin: String, pos: i64, n: i64, base_va: i64, sec_len: i64, obj_id: String, kind: String, sym_va: XalIntMap) -> Vec<Val> {
    if (pos >= n) {
        vec![sym_va, None]
    } else if (al_wrap((pos + 8)) > n) {
        panic!("{}", "Truncated or malformed binary u32");
    } else {
        let def_off = bytes_u32_at(defs_bin, pos);
        let slen = bytes_u32_at(defs_bin, al_wrap((pos + 4)));
        let s0 = al_wrap((pos + 8));
        let s1 = al_wrap((s0 + slen));
        if ((s1 > n) || (slen > 268435456)) {
            panic!("{}", "Truncated or malformed binary def sym");
        } else {
            let sym_2 = (&defs_bin[s0..s1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if (def_off > sec_len) {
                vec![
                    None,
                    bytes_concat(vec!["Object ", obj_id, ": ", kind, " ", sym_2, " offset ", def_off.to_string(), " out of range"])
                ]
            } else {
                xal_reg_defs_loop(defs_bin, s1, n, base_va, sec_len, obj_id, kind, map_put(sym_va, sym_2, al_wrap((base_va + def_off))))
            }
        }
    }
}

/// Register a section's packed global definitions into the global symbol-to-VA map.
pub fn xal_reg_defs(defs_bin: String, base_va: i64, sec_len: i64, meta: Vec<Val>, sym_va: XalIntMap) -> Val {
    let r = xal_reg_defs_loop(defs_bin, 0, defs_bin.len(), base_va, sec_len, al_at(meta, 0), al_at(meta, 1), sym_va);
    (al_at(r, 0), al_at(r, 1))
}

/// Index objects as (idx . obj)
pub fn xal_idx_list<A>(xs: Vec<A>, idx: i64, acc: Vec<(i64, A)>) -> Vec<(i64, A)> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xal_idx_list(tail(xs), al_wrap((idx + 1)), cons(cons(idx, head(xs)), acc))
    }
}

/// Detect and validate homogeneous target architecture across input objects
pub fn xal_detect_arch_loop(objs: XalVecList, seen_x64: bool, seen_a64: bool) -> Val {
    if objs.is_none() {
        if (al_truthy(seen_x64) && al_truthy(seen_a64)) {
            (None, "Cannot link mixed x86-64 and aarch64 objects")
        } else {
            (seen_a64, None)
        }
    } else {
        let obj = head(objs);
        let a64 = al_vec_get_or(obj, 22, None);
        let nx64 = (if al_truthy(seen_x64) { seen_x64 } else { (!al_truthy(a64)) });
        let na64 = (if al_truthy(seen_a64) { seen_a64 } else { a64 });
        if (al_truthy(nx64) && al_truthy(na64)) {
            (None, "Cannot link mixed x86-64 and aarch64 objects")
        } else {
            xal_detect_arch_loop(tail(objs), nx64, na64)
        }
    }
}

/// Verify all input XaoObjects share one target architecture (x86-64 or aarch64), rejecting mixed links.
pub fn xal_detect_arch(objs: XalVecList) -> Val {
    xal_detect_arch_loop(objs, None, None)
}

/// Collect matching `xa_top_<suffix>` symbols present in `sym-va` for each `xa_init_<suffix>` entry in object order.
pub fn xal_collect_top_syms(init_syms: Val, sym_va: Val, acc: Val) -> Val {
    if init_syms.is_none() {
        reverse(acc)
    } else {
        let isym = head(init_syms);
        let n = isym.len();
        if ((n >= 8) && al_truthy(string_eq_at(isym, 0, "xa_init_"))) {
            let tsym = concat("xa_top_", (&isym[8..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            xal_collect_top_syms(tail(init_syms), sym_va, (if al_truthy(sym_va.get(tsym)) { cons(tsym, acc) } else { acc }))
        } else {
            xal_collect_top_syms(tail(init_syms), sym_va, acc)
        }
    }
}

/// Pass 1a: Lay out .text & register global text_defs, recording per-idx text-off
pub fn xal_p1_text(iobjs: Vec<XalIdxObjPair>, cur_off: i64, sym_va: XalIntMap, toffs_map: XalIdxIntMap, init_syms_rev: XalStrList, rt_rev: Vec<XalIdxObjPair>, nonrt_rev: Vec<XalIdxObjPair>, is_a64: bool, ven_counts: Val) -> Vec<Val> {
    if iobjs.is_none() {
        let pad = xal_align_pad(cur_off, 16);
        let init_off = al_wrap((cur_off + pad));
        let base_init_syms = reverse(init_syms_rev);
        let top_syms = xal_collect_top_syms(base_init_syms, sym_va, None);
        let init_syms = (if top_syms.is_none() { base_init_syms } else { (if al_truthy(sym_va.get("rt_freeze_const_globals")) { append(base_init_syms, cons("rt_freeze_const_globals", top_syms)) } else { append(base_init_syms, top_syms) }) });
        let n_init = xal_list_len(init_syms);
        let sym_va2 = map_put(sym_va, "xa_init_program", al_wrap((4194304 + init_off)));
        let init_end = if al_truthy(is_a64) {
            al_wrap((init_off + al_wrap((28 + al_wrap((n_init * 4))))))
        } else {
            al_wrap((init_off + al_wrap((10 + al_wrap((n_init * 5))))))
        };
        let n_init_ven = if (al_truthy(is_a64) && al_truthy(ven_counts)) {
            al_map_get_or(ven_counts, -1, 0)
        } else {
            0
        };
        let codeend = al_wrap((init_end + al_wrap((n_init_ven * 16))));
        if (al_truthy(is_a64) && (al_wrap((codeend - init_off)) > 134217724)) {
            vec![
                None,
                None,
                0,
                0,
                None,
                None,
                None,
                "xa_init_program: AArch64 .text + veneers exceeds 134217724 bytes",
                0
            ]
        } else {
            vec![
                toffs_map,
                init_syms,
                init_off,
                init_end,
                sym_va2,
                reverse(rt_rev),
                reverse(nonrt_rev),
                None,
                codeend
            ]
        }
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let obj_id = al_at(obj, 0);
        let init_sym = al_at(obj, 1);
        let is_rt = al_at(obj, 2);
        let tlen = (al_at(obj, 3)).len();
        let tdefs = al_at(obj, 7);
        let n_ven = if (al_truthy(is_a64) && al_truthy(ven_counts)) {
            al_map_get_or(ven_counts, idx, 0)
        } else {
            0
        };
        let vbytes = al_wrap((n_ven * 16));
        if (al_truthy(is_a64) && (!((tlen & 3) == 0))) {
            vec![
                None,
                None,
                0,
                0,
                None,
                None,
                None,
                concat("Object ", obj_id, ": malformed AArch64 .text length (not a multiple of 4)"),
                0
            ]
        } else if (al_truthy(is_a64) && (al_wrap((tlen + vbytes)) > 134217724)) {
            vec![
                None,
                None,
                0,
                0,
                None,
                None,
                None,
                concat("Object ", obj_id, ": AArch64 .text + veneers exceeds 134217724 bytes"),
                0
            ]
        } else {
            let pad = xal_align_pad(cur_off, 16);
            let obj_off = al_wrap((cur_off + pad));
            let (sym_va2, err) = xal_reg_defs(tdefs, al_wrap((4194304 + obj_off)), tlen, vec![obj_id, "TEXT_DEF"], sym_va);
            if al_truthy(err) {
                vec![None, None, 0, 0, None, None, None, err, 0]
            } else {
                let n_inits = if (al_truthy(init_sym) &&
                        (!(init_sym == "")) &&
                        (!(init_sym == "NONE")) &&
                        (!(init_sym == "_start"))) {
                    cons(init_sym, init_syms_rev)
                } else {
                    init_syms_rev
                };
                let n_rt = (if al_truthy(is_rt) { cons(pair, rt_rev) } else { rt_rev });
                let n_nrt = (if al_truthy(is_rt) { nonrt_rev } else { cons(pair, nonrt_rev) });
                xal_p1_text(tail(iobjs), al_wrap((obj_off + al_wrap((tlen + vbytes)))), sym_va2, map_put(toffs_map, idx, obj_off), n_inits, n_rt, n_nrt, is_a64, ven_counts)
            }
        }
    }
}

/// Start Pass 1a .text layout immediately after the 176-byte ELF64 header and two program headers.
pub fn xal_p1_text_start(iobjs: Vec<XalIdxObjPair>, is_a64: bool, ven_counts: Val) -> Vec<Val> {
    xal_p1_text(iobjs, 176, HashMap::new(), HashMap::new(), None, None, None, is_a64, ven_counts)
}

/// AArch64 per-object x16 veneer island planner (deduplicated by target VA per object)
/// Reserve a 16-byte deduplicated x16 branch veneer slot when an AArch64 branch target exceeds threshold distance.
pub fn xal_a64_add_veneer(tva: i64, vmap: XalIdxIntMap, vlist_rev: XalIntList, next_voff: i64) -> Val {
    if al_truthy(vmap.get(tva)) {
        (vmap, vlist_rev, next_voff)
    } else {
        let vva = al_wrap((4194304 + next_voff));
        (map_put(vmap, tva, vva), cons(tva, vlist_rev), al_wrap((next_voff + 16)))
    }
}

/// Test the inclusive veneer threshold in either direction without taking an absolute value.
pub fn xal_a64_outside_thresh(delta: i64, thresh: i64) -> bool {
    ((delta >= thresh) || (delta <= al_wrap((0 - thresh))))
}

/// Pack the current text addresses for an object's external symbols. Zero means unresolved at layout time.
pub fn xal_a64_text_vas_loop(bin: String, pos: i64, n: i64, sym_va: XalIntMap, chunks: XalStrList) -> String {
    if (pos >= n) {
        bytes_concat(reverse(chunks))
    } else {
        let (sym_2, next) = xal_read_str_at(bin, pos);
        let va = sym_va.get(sym_2);
        xal_a64_text_vas_loop(bin, next, n, sym_va, cons(bytes_u64((if al_truthy(va) { va } else { 0 })), chunks))
    }
}

/// Plan out-of-range CALL26/JUMP26 veneer slots using one packed text-address lookup per branch.
pub fn xal_a64_scan_obj_rels(tr: String, pos: i64, rlen: i64, text_va: i64, text_vas: String, thresh: i64, vmap: XalIdxIntMap, vlist_rev: XalIntList, next_voff: i64) -> Val {
    if (pos >= rlen) {
        (vmap, vlist_rev, next_voff)
    } else {
        let raw_off = bytes_u32_at(tr, pos);
        if (raw_off < 1073741824) {
            let tc = bytes_u32_at(tr, al_wrap((pos + 4)));
            let tva = (if (tc >= 2684354560) { 0 } else { (if (tc >= 2147483648) { al_wrap((text_va + (tc & 536870911))) } else { (if (tc < (text_vas.len() >> 3)) { bytes_u64_at(text_vas, al_wrap((tc << 3))) } else { panic!("{}", "Relocation symbol index out of bounds") }) }) });
            let pc = al_wrap((text_va + (raw_off & 536870911)));
            if ((!(tva == 0)) && al_truthy(xal_a64_outside_thresh(al_wrap((tva - pc)), thresh))) {
                let (vm2, vl2, nv2) = xal_a64_add_veneer(tva, vmap, vlist_rev, next_voff);
                xal_a64_scan_obj_rels(tr, al_wrap((pos + 8)), rlen, text_va, text_vas, thresh, vm2, vl2, nv2)
            } else {
                xal_a64_scan_obj_rels(tr, al_wrap((pos + 8)), rlen, text_va, text_vas, thresh, vmap, vlist_rev, next_voff)
            }
        } else {
            xal_a64_scan_obj_rels(tr, al_wrap((pos + 8)), rlen, text_va, text_vas, thresh, vmap, vlist_rev, next_voff)
        }
    }
}

/// Compute per-object AArch64 veneer tables and slot counts across all linked objects.
pub fn xal_a64_scan_objs(iobjs: Vec<XalIdxObjPair>, toffs_map: XalIdxIntMap, sym_va: XalIntMap, thresh: i64, obj_vmaps: HashMap<i64, XalIdxIntMap>, obj_vlists: HashMap<i64, XalIntList>, ven_counts: XalIdxIntMap) -> Val {
    if iobjs.is_none() {
        (obj_vmaps, obj_vlists, ven_counts)
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let tr = al_at(obj, 11);
        let rlen = tr.len();
        if (rlen == 0) {
            xal_a64_scan_objs(tail(iobjs), toffs_map, sym_va, thresh, obj_vmaps, obj_vlists, ven_counts)
        } else {
            let rs = al_at(obj, 13);
            let text_vas = xal_a64_text_vas_loop(rs, 0, rs.len(), sym_va, None);
            let obj_off = toffs_map.get(idx);
            let ven_start = al_wrap((obj_off + (al_at(obj, 3)).len()));
            let (vm2, vl_rev, _nv2) = xal_a64_scan_obj_rels(tr, 0, rlen, al_wrap((4194304 + obj_off)), text_vas, thresh, HashMap::new(), None, ven_start);
            if vl_rev.is_none() {
                xal_a64_scan_objs(tail(iobjs), toffs_map, sym_va, thresh, obj_vmaps, obj_vlists, ven_counts)
            } else {
                let vl = reverse(vl_rev);
                xal_a64_scan_objs(tail(iobjs), toffs_map, sym_va, thresh, map_put(obj_vmaps, idx, vm2), map_put(obj_vlists, idx, vl), map_put(ven_counts, idx, xal_list_len(vl)))
            }
        }
    }
}

/// Scan synthesized xa_init_program AArch64 BL calls and reserve veneer slots for out-of-range init targets.
pub fn xal_a64_scan_inits(init_syms: XalStrList, cur_off: i64, sym_va: XalIntMap, thresh: i64, vmap: XalIdxIntMap, vlist_rev: XalIntList, next_voff: i64) -> Val {
    if init_syms.is_none() {
        (vmap, vlist_rev, next_voff)
    } else {
        let tva = sym_va.get(head(init_syms));
        let pc = al_wrap((4194304 + cur_off));
        if (al_truthy(tva) && al_truthy(xal_a64_outside_thresh(al_wrap((tva - pc)), thresh))) {
            let (vm2, vl2, nv2) = xal_a64_add_veneer(tva, vmap, vlist_rev, next_voff);
            xal_a64_scan_inits(tail(init_syms), al_wrap((cur_off + 4)), sym_va, thresh, vm2, vl2, nv2)
        } else {
            xal_a64_scan_inits(tail(init_syms), al_wrap((cur_off + 4)), sym_va, thresh, vmap, vlist_rev, next_voff)
        }
    }
}

/// Plan all per-object and xa_init_program AArch64 veneers for the current .text layout iteration.
pub fn xal_collect_a64_veneers(iobjs: Vec<XalIdxObjPair>, toffs_map: XalIdxIntMap, sym_va: XalIntMap, init_off: i64, init_syms: XalStrList, init_end: i64, thresh: i64) -> Vec<Val> {
    let (obj_vmaps, obj_vlists, vc1) = xal_a64_scan_objs(iobjs, toffs_map, sym_va, thresh, HashMap::new(), HashMap::new(), HashMap::new());
    let (init_vmap, init_vl_rev, codeend) = xal_a64_scan_inits(init_syms, al_wrap((init_off + 16)), sym_va, thresh, HashMap::new(), None, init_end);
    let init_vl = reverse(init_vl_rev);
    let vc2 = (if init_vl.is_none() { vc1 } else { map_put(vc1, -1, xal_list_len(init_vl)) });
    vec![obj_vmaps, obj_vlists, init_vmap, init_vl, codeend, vc2]
}

/// Check whether two fixnum-keyed maps hold equal values for every listed key.
pub fn xal_map_fx_keys_eq(ks: XalIntList, m1: XalIdxIntMap, m2: XalIdxIntMap) -> bool {
    if ks.is_none() {
        true
    } else {
        let k = head(ks);
        if (m1.get(k) == m2.get(k)) {
            xal_map_fx_keys_eq(tail(ks), m1, m2)
        } else {
            None
        }
    }
}

/// Test structural equality of two per-object veneer-count maps for fixed-point convergence.
pub fn xal_map_fx_eq(m1: XalIdxIntMap, m2: XalIdxIntMap) -> bool {
    (if (m1.len() == m2.len()) { xal_map_fx_keys_eq(map_keys(m1), m1, m2) } else { None })
}

/// Iterate AArch64 .text layout and veneer planning (up to 64 rounds) until veneer counts reach a fixed point.
pub fn xal_p1_layout_a64_loop(iobjs: Vec<XalIdxObjPair>, thresh: i64, ven_counts: XalIdxIntMap, iter: i64) -> Vec<Val> {
    if (iter >= 64) {
        vec![
            None,
            None,
            0,
            0,
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            0,
            "AArch64 veneer layout failed to converge"
        ]
    } else {
        let r = xal_p1_text_start(iobjs, true, ven_counts);
        let err1 = al_at(r, 7);
        if al_truthy(err1) {
            vec![None, None, 0, 0, None, None, None, None, None, None, None, 0, err1]
        } else {
            let toffs_map = al_at(r, 0);
            let init_syms = al_at(r, 1);
            let init_off = al_at(r, 2);
            let init_end = al_at(r, 3);
            let sym_va1 = al_at(r, 4);
            let rt_iobjs = al_at(r, 5);
            let nonrt_iobjs = al_at(r, 6);
            let codeend0 = al_at(r, 8);
            let vres = xal_collect_a64_veneers(iobjs, toffs_map, sym_va1, init_off, init_syms, init_end, thresh);
            let new_vc = al_at(vres, 5);
            if al_truthy(xal_map_fx_eq(ven_counts, new_vc)) {
                vec![
                    toffs_map,
                    init_syms,
                    init_off,
                    init_end,
                    sym_va1,
                    rt_iobjs,
                    nonrt_iobjs,
                    al_at(vres, 0),
                    al_at(vres, 1),
                    al_at(vres, 2),
                    al_at(vres, 3),
                    codeend0,
                    None
                ]
            } else {
                xal_p1_layout_a64_loop(iobjs, thresh, new_vc, al_wrap((iter + 1)))
            }
        }
    }
}

/// Execute Pass 1a .text layout, running iterative veneer convergence on AArch64 or a single pass on x86-64.
pub fn xal_p1_layout_text(iobjs: Vec<XalIdxObjPair>, is_a64: bool, veneer_thresh: i64) -> Vec<Val> {
    if al_truthy(is_a64) {
        xal_p1_layout_a64_loop(iobjs, veneer_thresh, HashMap::new(), 0)
    } else {
        let r = xal_p1_text_start(iobjs, None, None);
        vec![
            al_at(r, 0),
            al_at(r, 1),
            al_at(r, 2),
            al_at(r, 3),
            al_at(r, 4),
            al_at(r, 5),
            al_at(r, 6),
            None,
            None,
            None,
            None,
            al_at(r, 8),
            al_at(r, 7)
        ]
    }
}

/// Pass 1b: Lay out cdata sections (registers ONLY non-xclo cdata defs; xclo defs resolve lazily!)
pub fn xal_p1_cdata_loop(iobjs: Vec<XalIdxObjPair>, cur_dlen: i64, datavaddr: i64, sym_va: XalIntMap, cva_map: XalIdxIntMap) -> Vec<Val> {
    if iobjs.is_none() {
        vec![cur_dlen, sym_va, cva_map, None]
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let obj_id = al_at(obj, 0);
        let clen = (al_at(obj, 6)).len();
        let cdefs = al_at(obj, 10);
        let crels = al_at(obj, 12);
        let xdefs = al_at(obj, 15);
        if ((clen == 0) && (cdefs.len() == 0) && (xdefs.len() == 0) && (crels.len() == 0)) {
            xal_p1_cdata_loop(tail(iobjs), cur_dlen, datavaddr, sym_va, map_put(cva_map, idx, 0))
        } else {
            let base = al_wrap((cur_dlen + xal_align_pad(cur_dlen, 8)));
            let cva = al_wrap((datavaddr + base));
            let (sym_va2, err) = xal_reg_defs(cdefs, cva, clen, vec![obj_id, "CDATA_DEF"], sym_va);
            if al_truthy(err) {
                vec![0, None, None, err]
            } else {
                xal_p1_cdata_loop(tail(iobjs), al_wrap((base + clen)), datavaddr, sym_va2, map_put(cva_map, idx, cva))
            }
        }
    }
}

/// Lay out a group of objects' .cdata sections (8-byte aligned) and register non-xclo global symbols.
pub fn xal_p1_cdata(iobjs: Vec<XalIdxObjPair>, cur_dlen: i64, datavaddr: i64, sym_va: XalIntMap, cva_map: XalIdxIntMap) -> Val {
    let r = xal_p1_cdata_loop(iobjs, cur_dlen, datavaddr, sym_va, cva_map);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
}

/// Pass 1c: Lay out GDATA or MDATA sections, recording base VA per idx
pub fn xal_p1_gmdata_loop(iobjs: Vec<XalIdxObjPair>, byte_slot: i64, def_slot: i64, kind: String, cur_dlen: i64, datavaddr: i64, sym_va: XalIntMap, va_map: XalIdxIntMap) -> Vec<Val> {
    if iobjs.is_none() {
        vec![cur_dlen, sym_va, va_map, None]
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let obj_id = al_at(obj, 0);
        let slen = (al_at(obj, byte_slot)).len();
        let defs = al_at(obj, def_slot);
        if ((slen == 0) && (defs.len() == 0)) {
            xal_p1_gmdata_loop(tail(iobjs), byte_slot, def_slot, kind, cur_dlen, datavaddr, sym_va, map_put(va_map, idx, 0))
        } else {
            let base = al_wrap((cur_dlen + xal_align_pad(cur_dlen, 8)));
            let bva = al_wrap((datavaddr + base));
            let (sym_va2, err) = xal_reg_defs(defs, bva, slen, vec![obj_id, kind], sym_va);
            if al_truthy(err) {
                vec![0, None, None, err]
            } else {
                xal_p1_gmdata_loop(tail(iobjs), byte_slot, def_slot, kind, al_wrap((base + slen)), datavaddr, sym_va2, map_put(va_map, idx, bva))
            }
        }
    }
}

/// Lay out contiguous .gdata or .mdata sections across all objects and register their global symbol VAs.
pub fn xal_p1_gmdata_start(iobjs: Vec<XalIdxObjPair>, spec: Vec<Val>, cur_dlen: i64, datavaddr: i64, sym_va: XalIntMap) -> Val {
    let r = xal_p1_gmdata_loop(iobjs, al_at(spec, 0), al_at(spec, 1), al_at(spec, 2), cur_dlen, datavaddr, sym_va, HashMap::new());
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
}

/// Pass 1d: Single-pass direct exports collector (ZERO exp-map HAMT & ZERO sym-va lookups on local exports!)
/// Decode an EXPORT closure/cstring field into a resolved .cdata VA (requiring at least need bytes) or an external symbol string.
pub fn xal_read_exp_va_or_sym(bin: String, pos: i64, cdata_va: i64, cdata_len: i64, need: i64) -> Val {
    let off = xal_read_u32_at(bin, pos);
    if (off == 4294967295) {
        xal_read_str_at(bin, al_wrap((pos + 4)))
    } else if ((off < 0) || (al_wrap((off + need)) > cdata_len)) {
        panic!("{}", "export cdata offset out of range");
    } else {
        (al_wrap((cdata_va + off)), al_wrap((pos + 4)))
    }
}

/// Scan one object's packed EXPORT table, emitting fast-path 24-byte entries unless duplicates or external refs appear.
pub fn xal_collect_exps_obj(bin: String, pos: i64, n: i64, cinfo: XalIntPair, seen: XalStrSet, dups: XalVecMap, has_ext: bool, n_exps: i64, chunks: XalStrList) -> Vec<Val> {
    if (pos >= n) {
        vec![seen, dups, has_ext, n_exps, chunks]
    } else {
        let cdata_va = head(cinfo);
        let cdata_len = tail(cinfo);
        let (fn_, p1) = xal_read_str_at(bin, pos);
        let (clo_v, p2) = xal_read_exp_va_or_sym(bin, p1, cdata_va, cdata_len, 16);
        let (cstr_v, p3) = xal_read_exp_va_or_sym(bin, p2, cdata_va, cdata_len, 8);
        let ar = xal_u32_to_i32(xal_read_u32_at(bin, p3));
        let np = al_wrap((p3 + 4));
        let ext_now = (if al_truthy(has_ext) { has_ext } else { (stringp(clo_v) || stringp(cstr_v)) });
        if al_truthy(seen.get(fn_)) {
            xal_collect_exps_obj(bin, np, n, cinfo, seen, map_put(dups, fn_, vec![clo_v, cstr_v, ar]), ext_now, n_exps, None)
        } else {
            let nseen = map_put(seen, fn_, true);
            let nch = if (al_truthy(ext_now) || (dups.len() > 0)) {
                None
            } else {
                cons(bytes_u64(ar), cons(bytes_u64(clo_v), cons(bytes_u64(cstr_v), chunks)))
            };
            xal_collect_exps_obj(bin, np, n, cinfo, nseen, dups, ext_now, al_wrap((n_exps + 1)), nch)
        }
    }
}

/// Build the 24-byte public xa_exports_table terminator (carrying BTBL magic 1112817986 when BTBL follows).
pub fn xal_exports_term_bytes(has_btbl: bool) -> String {
    if al_truthy(has_btbl) {
        bytes_concat(vec![bytes_u64(0), bytes_u64(1112817986), bytes_u64(0)])
    } else {
        xal_zeros(24)
    }
}

/// Collect all objects' exports in a single pass, producing finished xa_exports_table bytes on the fast path.
pub fn xal_collect_exps_all(iobjs: Vec<XalIdxObjPair>, cva_map: XalIdxIntMap, has_btbl: bool, seen: XalStrSet, dups: XalVecMap, has_ext: bool, n_exps: i64, chunks: XalStrList) -> Vec<Val> {
    if iobjs.is_none() {
        let fast_bytes = if (al_truthy(has_ext) || (dups.len() > 0)) {
            None
        } else {
            bytes_concat(reverse(cons(xal_exports_term_bytes(has_btbl), chunks)))
        };
        vec![n_exps, dups, has_ext, fast_bytes]
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let ebin = al_at(obj, 14);
        let elen = ebin.len();
        if (elen == 0) {
            xal_collect_exps_all(tail(iobjs), cva_map, has_btbl, seen, dups, has_ext, n_exps, chunks)
        } else {
            let r = xal_collect_exps_obj(ebin, 0, elen, cons(cva_map.get(idx), (al_at(obj, 6)).len()), seen, dups, has_ext, n_exps, chunks);
            xal_collect_exps_all(tail(iobjs), cva_map, has_btbl, al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))
        }
    }
}

/// Run the fast single-pass export collector and report duplicate/external flags for slow-path fallback.
pub fn xal_collect_exps_fast(iobjs: Vec<XalIdxObjPair>, cva_map: XalIdxIntMap, has_btbl: bool) -> Val {
    let r = xal_collect_exps_all(iobjs, cva_map, has_btbl, HashMap::new(), HashMap::new(), None, 0, None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
}

/// Decode a BTBL closure/cstring field into a resolved .cdata VA (requiring at least need bytes) or an external symbol string.
pub fn xal_read_btbl_va_or_sym(bin: String, pos: i64, cdata_va: i64, cdata_len: i64, need: i64) -> Val {
    let off = xal_read_u32_at(bin, pos);
    if (off == 4294967295) {
        xal_read_str_at(bin, al_wrap((pos + 4)))
    } else if ((off < 0) || (al_wrap((off + need)) > cdata_len)) {
        panic!("{}", "btbl cdata offset out of range");
    } else {
        (al_wrap((cdata_va + off)), al_wrap((pos + 4)))
    }
}

/// Compute the non-user code barrier VA for one object (covering runtime, init/top/hooks, and veneers), or nil if none.
pub fn xal_obj_barrier_va(obj: Vec<Val>, idx: i64, toffs_map: XalIdxIntMap, is_a64: bool, obj_vlists: Val) -> Val {
    let tlen = (al_at(obj, 3)).len();
    let vlist = (if (al_truthy(is_a64) && al_truthy(obj_vlists)) { obj_vlists.get(idx) } else { None });
    let vbytes = (if vlist.is_none() { 0 } else { al_wrap((xal_list_len(vlist) * 16)) });
    let tot_tlen = al_wrap((tlen + vbytes));
    let ute = (if (obj.len() > 24) { al_at(obj, 24) } else { None });
    let eff_ute = (if (!ute.is_none()) { ute } else { (if al_truthy(al_at(obj, 2)) { 0 } else { (if (vbytes > 0) { tlen } else { None }) }) });
    if ((!eff_ute.is_none()) && (eff_ute < tot_tlen)) {
        al_wrap((4194304 + al_wrap((toffs_map.get(idx) + eff_ute))))
    } else {
        None
    }
}

/// Emit fixed-width local BTBL rows directly and fall back to the symbolic decoder for external fields.
pub fn xal_collect_btbl_bin(bin: String, pos: i64, n: i64, cinfo: XalIntPair, has_ext: bool, n_bt: i64, chunks: XalStrList, zero: String) -> Vec<Val> {
    if (pos >= n) {
        vec![has_ext, n_bt, chunks]
    } else if (al_wrap((pos + 8)) > n) {
        panic!("{}", "Truncated or malformed binary u32");
    } else {
        let clo = bytes_u32_at(bin, pos);
        let name = bytes_u32_at(bin, al_wrap((pos + 4)));
        let cva = head(cinfo);
        let clen = tail(cinfo);
        if ((!(clo == 4294967295)) && (!(name == 4294967295))) {
            if ((al_wrap((clo + 16)) > clen) || (name >= clen)) {
                panic!("{}", "btbl cdata offset out of range");
            } else {
                let nch = if al_truthy(has_ext) {
                    None
                } else {
                    cons(zero, cons(bytes_u64(al_wrap((cva + clo))), cons(bytes_u64(al_wrap((cva + name))), chunks)))
                };
                xal_collect_btbl_bin(bin, al_wrap((pos + 8)), n, cinfo, has_ext, al_wrap((n_bt + 1)), nch, zero)
            }
        } else {
            let (_clo, p1) = xal_read_btbl_va_or_sym(bin, pos, cva, clen, 16);
            let (_name, p2) = xal_read_btbl_va_or_sym(bin, p1, cva, clen, 1);
            xal_collect_btbl_bin(bin, p2, n, cinfo, true, al_wrap((n_bt + 1)), None, zero)
        }
    }
}

/// Scan a legacy non-runtime object's EXPORT table as fallback BTBL entries when the object carries no BTBL section.
pub fn xal_collect_btbl_exp_fallback(bin: String, pos: i64, n: i64, cinfo: XalIntPair, has_ext: bool, n_bt: i64, chunks: XalStrList) -> Vec<Val> {
    if (pos >= n) {
        vec![has_ext, n_bt, chunks]
    } else {
        let cdata_va = head(cinfo);
        let cdata_len = tail(cinfo);
        let (_fn, p1) = xal_read_str_at(bin, pos);
        let (clo_v, p2) = xal_read_btbl_va_or_sym(bin, p1, cdata_va, cdata_len, 16);
        let (cstr_v, p3) = xal_read_btbl_va_or_sym(bin, p2, cdata_va, cdata_len, 1);
        let _chk = xal_check_range(bin, p3, 4, "btbl fallback arity");
        let ext_now = (if al_truthy(has_ext) { has_ext } else { (stringp(clo_v) || stringp(cstr_v)) });
        let nch = if al_truthy(ext_now) {
            None
        } else {
            cons(bytes_u64(0), cons(bytes_u64(clo_v), cons(bytes_u64(cstr_v), chunks)))
        };
        xal_collect_btbl_exp_fallback(bin, al_wrap((p3 + 4)), n, cinfo, ext_now, al_wrap((n_bt + 1)), nch)
    }
}

/// Collect all objects' BTBL entries and non-user code barriers in a single pass, building finished BTBL bytes on the fast path.
pub fn xal_collect_btbl_all(iobjs: Vec<XalIdxObjPair>, cva_map: XalIdxIntMap, toffs_map: XalIdxIntMap, is_a64: bool, obj_vlists: Val, has_ext: bool, n_bt: i64, chunks: XalStrList) -> Vec<Val> {
    if iobjs.is_none() {
        let fast_bytes = (if (n_bt == 0) { "" } else { (if al_truthy(has_ext) { None } else { bytes_concat(reverse(cons(xal_zeros(24), chunks))) }) });
        vec![n_bt, has_ext, fast_bytes]
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let cinfo = cons(cva_map.get(idx), (al_at(obj, 6)).len());
        let btbin = (if (obj.len() > 23) { al_at(obj, 23) } else { "" });
        let btlen = btbin.len();
        let ebin = al_at(obj, 14);
        let elen = ebin.len();
        let r = (if (btlen > 0) { xal_collect_btbl_bin(btbin, 0, btlen, cinfo, has_ext, n_bt, chunks, bytes_u64(0)) } else { (if ((!(al_truthy(al_at(obj, 2)))) && (elen > 0)) { xal_collect_btbl_exp_fallback(ebin, 0, elen, cinfo, has_ext, n_bt, chunks) } else { vec![has_ext, n_bt, chunks] }) });
        let ext1 = al_at(r, 0);
        let n1 = al_at(r, 1);
        let ch1 = al_at(r, 2);
        let bar_va = xal_obj_barrier_va(obj, idx, toffs_map, is_a64, obj_vlists);
        let n2 = (if al_truthy(bar_va) { al_wrap((n1 + 1)) } else { n1 });
        let ch2 = if (bar_va.is_none() || al_truthy(ext1)) {
            ch1
        } else {
            cons(bytes_u64(bar_va), cons(bytes_u64(0), cons(bytes_u64(1), ch1)))
        };
        xal_collect_btbl_all(tail(iobjs), cva_map, toffs_map, is_a64, obj_vlists, ext1, n2, ch2)
    }
}

/// Run the fast single-pass BTBL collector across all objects, returning entry count, external-ref flag, and optional finished bytes.
pub fn xal_collect_btbl_fast(iobjs: Vec<XalIdxObjPair>, cva_map: XalIdxIntMap, toffs_map: XalIdxIntMap, is_a64: bool, obj_vlists: Val) -> Val {
    let r = xal_collect_btbl_all(iobjs, cva_map, toffs_map, is_a64, obj_vlists, None, 0, None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2))
}

/// Pass 2a: Resolve external rel-syms-bin -> flat u64 VA string, with lazy xclo:* fallback!
/// Resolve one object's interned external symbols into a packed u64 VA table, recording any missing symbols.
pub fn xal_resolve_obj_syms_loop(bin: String, pos: i64, n: i64, sym_va: XalIntMap, miss_map: XalStrSet, miss_rev: XalStrList, vas_rev: XalStrList, had_miss: bool) -> Vec<Val> {
    if (pos >= n) {
        vec![
            (if vas_rev.is_none() { "" } else { bytes_concat(reverse(vas_rev)) }),
            miss_map,
            miss_rev,
            had_miss
        ]
    } else {
        let (sym_2, npos) = xal_read_str_at(bin, pos);
        let va = sym_va.get(sym_2);
        if al_truthy(va) {
            xal_resolve_obj_syms_loop(bin, npos, n, sym_va, miss_map, miss_rev, cons(bytes_u64(va), vas_rev), had_miss)
        } else if al_truthy(miss_map.get(sym_2)) {
            xal_resolve_obj_syms_loop(bin, npos, n, sym_va, miss_map, miss_rev, cons(bytes_u64(0), vas_rev), true)
        } else {
            xal_resolve_obj_syms_loop(bin, npos, n, sym_va, map_put(miss_map, sym_2, true), cons(sym_2, miss_rev), cons(bytes_u64(0), vas_rev), true)
        }
    }
}

/// Resolve an object's rel-syms binary against global sym-va and accumulate unresolved symbol names.
pub fn xal_resolve_obj(rbin: String, sym_va: XalIntMap, miss_map: XalStrSet, miss_rev: XalStrList) -> Val {
    let r = xal_resolve_obj_syms_loop(rbin, 0, rbin.len(), sym_va, miss_map, miss_rev, None, None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
}

/// Resolve external symbol VA tables for all objects, tracking which objects had unresolved symbols.
pub fn xal_resolve_all_objs_loop(iobjs: Vec<XalIdxObjPair>, sym_va: XalIntMap, miss_map: XalStrSet, miss_rev: XalStrList, vas_map: XalIdxStrMap, miss_iobjs: Vec<XalIdxObjPair>) -> Vec<Val> {
    if iobjs.is_none() {
        vec![vas_map, miss_map, miss_rev, reverse(miss_iobjs)]
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let rbin = al_at(tail(pair), 13);
        if (rbin.len() == 0) {
            xal_resolve_all_objs_loop(tail(iobjs), sym_va, miss_map, miss_rev, map_put(vas_map, idx, ""), miss_iobjs)
        } else {
            let (vbin, mm2, mr2, hmiss) = xal_resolve_obj(rbin, sym_va, miss_map, miss_rev);
            xal_resolve_all_objs_loop(tail(iobjs), sym_va, mm2, mr2, map_put(vas_map, idx, vbin), (if al_truthy(hmiss) { cons(pair, miss_iobjs) } else { miss_iobjs }))
        }
    }
}

/// Run Pass 2a symbol resolution across all objects to produce per-object VA tables and missing-symbol lists.
pub fn xal_resolve_all_objs(iobjs: Vec<XalIdxObjPair>, sym_va: XalIntMap) -> Val {
    let r = xal_resolve_all_objs_loop(iobjs, sym_va, HashMap::new(), None, HashMap::new(), None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
}

/// Check whether any unresolved symbol starts with 'xclo:', triggering lazy closure symbol registration.
pub fn xal_has_xclo_sym(syms: XalStrList) -> bool {
    if syms.is_none() {
        None
    } else {
        let s = head(syms);
        if ((s.len() >= 5) && al_truthy(string_eq_at(s, 0, "xclo:"))) {
            true
        } else {
            xal_has_xclo_sym(tail(syms))
        }
    }
}

/// Scan xclo-defs-bin in forward object order (last-defun-wins), inserting ONLY syms needed in need-map!
pub fn xal_scan_xclo_defs_loop(xbin: String, pos: i64, n: i64, cva: i64, cdata_len: i64, need_map: XalStrSet, sym_va: XalIntMap) -> XalIntMap {
    if (pos >= n) {
        sym_va
    } else {
        let off = xal_read_u32_at(xbin, pos);
        let slen = xal_read_u32_at(xbin, al_wrap((pos + 4)));
        let s0 = al_wrap((pos + 8));
        let sym_2 = xal_read_slice_at(xbin, s0, slen, "xclo def sym");
        let s1 = al_wrap((s0 + slen));
        if ((off < 0) || (al_wrap((off + 16)) > cdata_len)) {
            panic!("{}", "xclo def offset out of range");
        } else if al_truthy(need_map.get(sym_2)) {
            xal_scan_xclo_defs_loop(xbin, s1, n, cva, cdata_len, need_map, map_put(sym_va, sym_2, al_wrap((cva + off))))
        } else {
            xal_scan_xclo_defs_loop(xbin, s1, n, cva, cdata_len, need_map, sym_va)
        }
    }
}

/// Lazily register only the deferred xclo:* closure VAs actually referenced by relocations or exports.
pub fn xal_resolve_lazy_xclo(iobjs: Vec<XalIdxObjPair>, cva_map: XalIdxIntMap, need_map: XalStrSet, sym_va: XalIntMap) -> XalIntMap {
    if iobjs.is_none() {
        sym_va
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let xbin = al_at(obj, 15);
        let xlen = xbin.len();
        if (xlen == 0) {
            xal_resolve_lazy_xclo(tail(iobjs), cva_map, need_map, sym_va)
        } else {
            xal_resolve_lazy_xclo(tail(iobjs), cva_map, need_map, xal_scan_xclo_defs_loop(xbin, 0, xlen, cva_map.get(idx), (al_at(obj, 6)).len(), need_map, sym_va))
        }
    }
}

/// Re-resolve only objects that previously missed symbols after lazy xclo:* registration populates sym-va.
pub fn xal_reresolve_missed_objs(miss_iobjs: Vec<XalIdxObjPair>, sym_va: XalIntMap, vas_map: XalIdxStrMap, mm: XalStrSet, mr: XalStrList) -> Val {
    if miss_iobjs.is_none() {
        (vas_map, mm, mr)
    } else {
        let pair = head(miss_iobjs);
        let idx = head(pair);
        let rbin = al_at(tail(pair), 13);
        let (vbin, mm2, mr2, _hm) = xal_resolve_obj(rbin, sym_va, mm, mr);
        xal_reresolve_missed_objs(tail(miss_iobjs), sym_va, map_put(vas_map, idx, vbin), mm2, mr2)
    }
}

/// Verify every symbol in a list (such as init_syms) is defined in sym-va, recording any missing entries.
pub fn xal_check_sym_list(syms: XalStrList, sym_va: XalIntMap, miss_map: XalStrSet, miss_rev: XalStrList) -> Val {
    if syms.is_none() {
        (miss_map, miss_rev)
    } else {
        let s = head(syms);
        if (al_truthy(sym_va.get(s)) || al_truthy(miss_map.get(s))) {
            xal_check_sym_list(tail(syms), sym_va, miss_map, miss_rev)
        } else {
            xal_check_sym_list(tail(syms), sym_va, map_put(miss_map, s, true), cons(s, miss_rev))
        }
    }
}

/// Collect any external string symbols referenced by exports (only called when has-ext=t)
pub fn xal_collect_ext_exp_obj(bin: String, pos: i64, n: i64, cinfo: XalIntPair, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList) -> Vec<Val> {
    if (pos >= n) {
        vec![mm, mr]
    } else {
        let cdata_va = head(cinfo);
        let cdata_len = tail(cinfo);
        let (_fn, p1) = xal_read_str_at(bin, pos);
        let (clo_v, p2) = xal_read_exp_va_or_sym(bin, p1, cdata_va, cdata_len, 16);
        let (cstr_v, p3) = xal_read_exp_va_or_sym(bin, p2, cdata_va, cdata_len, 8);
        let _chk = xal_check_range(bin, p3, 4, "export arity");
        let mm1 = if (stringp(clo_v) && (!al_truthy(sym_va.get(clo_v))) && (!al_truthy(mm.get(clo_v)))) {
            map_put(mm, clo_v, true)
        } else {
            mm
        };
        let mr1 = if (stringp(clo_v) && (!al_truthy(sym_va.get(clo_v))) && (!al_truthy(mm.get(clo_v)))) {
            cons(clo_v, mr)
        } else {
            mr
        };
        let mm2 = if (stringp(cstr_v) && (!al_truthy(sym_va.get(cstr_v))) && (!al_truthy(mm1.get(cstr_v)))) {
            map_put(mm1, cstr_v, true)
        } else {
            mm1
        };
        let mr2 = if (stringp(cstr_v) && (!al_truthy(sym_va.get(cstr_v))) && (!al_truthy(mm1.get(cstr_v)))) {
            cons(cstr_v, mr1)
        } else {
            mr1
        };
        xal_collect_ext_exp_obj(bin, al_wrap((p3 + 4)), n, cinfo, sym_va, mm2, mr2)
    }
}

/// Collect unresolved external closure/cstring symbols referenced by EXPORT tables across all objects.
pub fn xal_collect_ext_exp_all(iobjs: Vec<XalIdxObjPair>, cva_map: XalIdxIntMap, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList) -> Val {
    if iobjs.is_none() {
        (mm, mr)
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let ebin = al_at(obj, 14);
        let elen = ebin.len();
        if (elen == 0) {
            xal_collect_ext_exp_all(tail(iobjs), cva_map, sym_va, mm, mr)
        } else {
            let r = xal_collect_ext_exp_obj(ebin, 0, elen, cons(cva_map.get(idx), (al_at(obj, 6)).len()), sym_va, mm, mr);
            xal_collect_ext_exp_all(tail(iobjs), cva_map, sym_va, al_at(r, 0), al_at(r, 1))
        }
    }
}

/// Slow-path export table builder (only used when duplicate exports OR external export syms exist!)
/// Preserves EXACT first-seen insertion order with last-defun-wins via tiny dups & dup-done maps!
pub fn xal_build_exps_slow_obj(bin: String, pos: i64, n: i64, cinfo: XalIntPair, dups: XalVecMap, dup_done: XalStrSet, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList, chunks: XalStrList) -> Vec<Val> {
    if (pos >= n) {
        vec![dup_done, mm, mr, chunks]
    } else {
        let cdata_va = head(cinfo);
        let cdata_len = tail(cinfo);
        let (fn_, p1) = xal_read_str_at(bin, pos);
        let (clo_v, p2) = xal_read_exp_va_or_sym(bin, p1, cdata_va, cdata_len, 16);
        let (cstr_v, p3) = xal_read_exp_va_or_sym(bin, p2, cdata_va, cdata_len, 8);
        let ar = xal_u32_to_i32(xal_read_u32_at(bin, p3));
        let np = al_wrap((p3 + 4));
        let drec = dups.get(fn_);
        if (al_truthy(drec) && al_truthy(dup_done.get(fn_))) {
            xal_build_exps_slow_obj(bin, np, n, cinfo, dups, dup_done, sym_va, mm, mr, chunks)
        } else {
            let ndone = (if al_truthy(drec) { map_put(dup_done, fn_, true) } else { dup_done });
            let cv = (if al_truthy(drec) { al_at(drec, 0) } else { clo_v });
            let sv = (if al_truthy(drec) { al_at(drec, 1) } else { cstr_v });
            let av = (if al_truthy(drec) { al_at(drec, 2) } else { ar });
            let clo_va = (if stringp(cv) { sym_va.get(cv) } else { cv });
            let cstr_va = (if stringp(sv) { sym_va.get(sv) } else { sv });
            if (al_truthy(clo_va) && al_truthy(cstr_va)) {
                xal_build_exps_slow_obj(bin, np, n, cinfo, dups, ndone, sym_va, mm, mr, if al_truthy(mr) {
                    chunks
                } else {
                    cons(bytes_u64(av), cons(bytes_u64(clo_va), cons(bytes_u64(cstr_va), chunks)))
                })
            } else {
                let mm1 = (if (al_truthy(cstr_va) || al_truthy(mm.get(sv))) { mm } else { map_put(mm, sv, true) });
                let mr1 = (if (al_truthy(cstr_va) || al_truthy(mm.get(sv))) { mr } else { cons(sv, mr) });
                let mm2 = (if (al_truthy(clo_va) || al_truthy(mm1.get(cv))) { mm1 } else { map_put(mm1, cv, true) });
                let mr2 = (if (al_truthy(clo_va) || al_truthy(mm1.get(cv))) { mr1 } else { cons(cv, mr1) });
                xal_build_exps_slow_obj(bin, np, n, cinfo, dups, ndone, sym_va, mm2, mr2, chunks)
            }
        }
    }
}

/// Build the null-terminated xa_exports_table on the slow path when duplicate exports or external refs exist.
pub fn xal_build_exps_slow_all(iobjs: Vec<XalIdxObjPair>, cva_map: XalIdxIntMap, has_btbl: bool, dups: XalVecMap, dup_done: XalStrSet, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList, chunks: XalStrList) -> Vec<Val> {
    if iobjs.is_none() {
        vec![
            if al_truthy(mr) {
                ""
            } else {
                bytes_concat(reverse(cons(xal_exports_term_bytes(has_btbl), chunks)))
            },
            mm,
            mr
        ]
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let ebin = al_at(obj, 14);
        let elen = ebin.len();
        if (elen == 0) {
            xal_build_exps_slow_all(tail(iobjs), cva_map, has_btbl, dups, dup_done, sym_va, mm, mr, chunks)
        } else {
            let r = xal_build_exps_slow_obj(ebin, 0, elen, cons(cva_map.get(idx), (al_at(obj, 6)).len()), dups, dup_done, sym_va, mm, mr, chunks);
            xal_build_exps_slow_all(tail(iobjs), cva_map, has_btbl, dups, al_at(r, 0), sym_va, al_at(r, 1), al_at(r, 2), al_at(r, 3))
        }
    }
}

/// Entrypoint for slow-path xa_exports_table construction preserving first-seen order with last-definition-wins.
pub fn xal_build_exps_slow(iobjs: Vec<XalIdxObjPair>, cfg: Vec<Val>, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList) -> Val {
    let r = xal_build_exps_slow_all(iobjs, al_at(cfg, 0), al_at(cfg, 2), al_at(cfg, 1), HashMap::new(), sym_va, mm, mr, None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2))
}

/// Collect unresolved external closure/cstring symbols from one object's packed BTBL section.
pub fn xal_collect_ext_btbl_bin(bin: String, pos: i64, n: i64, cinfo: XalIntPair, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList) -> Vec<Val> {
    if (pos >= n) {
        vec![mm, mr]
    } else {
        let cdata_va = head(cinfo);
        let cdata_len = tail(cinfo);
        let (clo_v, p1) = xal_read_btbl_va_or_sym(bin, pos, cdata_va, cdata_len, 16);
        let (cstr_v, p2) = xal_read_btbl_va_or_sym(bin, p1, cdata_va, cdata_len, 1);
        let mm1 = if (stringp(clo_v) && (!al_truthy(sym_va.get(clo_v))) && (!al_truthy(mm.get(clo_v)))) {
            map_put(mm, clo_v, true)
        } else {
            mm
        };
        let mr1 = if (stringp(clo_v) && (!al_truthy(sym_va.get(clo_v))) && (!al_truthy(mm.get(clo_v)))) {
            cons(clo_v, mr)
        } else {
            mr
        };
        let mm2 = if (stringp(cstr_v) && (!al_truthy(sym_va.get(cstr_v))) && (!al_truthy(mm1.get(cstr_v)))) {
            map_put(mm1, cstr_v, true)
        } else {
            mm1
        };
        let mr2 = if (stringp(cstr_v) && (!al_truthy(sym_va.get(cstr_v))) && (!al_truthy(mm1.get(cstr_v)))) {
            cons(cstr_v, mr1)
        } else {
            mr1
        };
        xal_collect_ext_btbl_bin(bin, p2, n, cinfo, sym_va, mm2, mr2)
    }
}

/// Collect unresolved external closure/cstring symbols referenced by BTBL entries across all objects.
pub fn xal_collect_ext_btbl_all(iobjs: Vec<XalIdxObjPair>, cva_map: XalIdxIntMap, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList) -> Val {
    if iobjs.is_none() {
        (mm, mr)
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let cinfo = cons(cva_map.get(idx), (al_at(obj, 6)).len());
        let btbin = (if (obj.len() > 23) { al_at(obj, 23) } else { "" });
        let btlen = btbin.len();
        let ebin = al_at(obj, 14);
        let elen = ebin.len();
        if (btlen > 0) {
            let r = xal_collect_ext_btbl_bin(btbin, 0, btlen, cinfo, sym_va, mm, mr);
            xal_collect_ext_btbl_all(tail(iobjs), cva_map, sym_va, al_at(r, 0), al_at(r, 1))
        } else if ((!(al_truthy(al_at(obj, 2)))) && (elen > 0)) {
            let r = xal_collect_ext_exp_obj(ebin, 0, elen, cinfo, sym_va, mm, mr);
            xal_collect_ext_btbl_all(tail(iobjs), cva_map, sym_va, al_at(r, 0), al_at(r, 1))
        } else {
            xal_collect_ext_btbl_all(tail(iobjs), cva_map, sym_va, mm, mr)
        }
    }
}

/// Resolve and emit one object's packed BTBL records on the slow path (when external symbol refs exist).
pub fn xal_build_btbl_slow_bin(bin: String, pos: i64, n: i64, cinfo: XalIntPair, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList, chunks: XalStrList) -> Vec<Val> {
    if (pos >= n) {
        vec![mm, mr, chunks]
    } else {
        let cdata_va = head(cinfo);
        let cdata_len = tail(cinfo);
        let (clo_v, p1) = xal_read_btbl_va_or_sym(bin, pos, cdata_va, cdata_len, 16);
        let (cstr_v, p2) = xal_read_btbl_va_or_sym(bin, p1, cdata_va, cdata_len, 1);
        let clo_va = (if stringp(clo_v) { sym_va.get(clo_v) } else { clo_v });
        let cstr_va = (if stringp(cstr_v) { sym_va.get(cstr_v) } else { cstr_v });
        if (al_truthy(clo_va) && al_truthy(cstr_va)) {
            xal_build_btbl_slow_bin(bin, p2, n, cinfo, sym_va, mm, mr, if al_truthy(mr) {
                chunks
            } else {
                cons(bytes_u64(0), cons(bytes_u64(clo_va), cons(bytes_u64(cstr_va), chunks)))
            })
        } else {
            let mm1 = (if (al_truthy(cstr_va) || al_truthy(mm.get(cstr_v))) { mm } else { map_put(mm, cstr_v, true) });
            let mr1 = (if (al_truthy(cstr_va) || al_truthy(mm.get(cstr_v))) { mr } else { cons(cstr_v, mr) });
            let mm2 = (if (al_truthy(clo_va) || al_truthy(mm1.get(clo_v))) { mm1 } else { map_put(mm1, clo_v, true) });
            let mr2 = (if (al_truthy(clo_va) || al_truthy(mm1.get(clo_v))) { mr1 } else { cons(clo_v, mr1) });
            xal_build_btbl_slow_bin(bin, p2, n, cinfo, sym_va, mm2, mr2, chunks)
        }
    }
}

/// Resolve and emit a legacy non-runtime object's EXPORT records as BTBL entries on the slow path.
pub fn xal_build_btbl_slow_exp(bin: String, pos: i64, n: i64, cinfo: XalIntPair, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList, chunks: XalStrList) -> Vec<Val> {
    if (pos >= n) {
        vec![mm, mr, chunks]
    } else {
        let cdata_va = head(cinfo);
        let cdata_len = tail(cinfo);
        let (_fn, p1) = xal_read_str_at(bin, pos);
        let (clo_v, p2) = xal_read_btbl_va_or_sym(bin, p1, cdata_va, cdata_len, 16);
        let (cstr_v, p3) = xal_read_btbl_va_or_sym(bin, p2, cdata_va, cdata_len, 1);
        let _chk = xal_check_range(bin, p3, 4, "btbl slow fallback arity");
        let np = al_wrap((p3 + 4));
        let clo_va = (if stringp(clo_v) { sym_va.get(clo_v) } else { clo_v });
        let cstr_va = (if stringp(cstr_v) { sym_va.get(cstr_v) } else { cstr_v });
        if (al_truthy(clo_va) && al_truthy(cstr_va)) {
            xal_build_btbl_slow_exp(bin, np, n, cinfo, sym_va, mm, mr, if al_truthy(mr) {
                chunks
            } else {
                cons(bytes_u64(0), cons(bytes_u64(clo_va), cons(bytes_u64(cstr_va), chunks)))
            })
        } else {
            let mm1 = (if (al_truthy(cstr_va) || al_truthy(mm.get(cstr_v))) { mm } else { map_put(mm, cstr_v, true) });
            let mr1 = (if (al_truthy(cstr_va) || al_truthy(mm.get(cstr_v))) { mr } else { cons(cstr_v, mr) });
            let mm2 = (if (al_truthy(clo_va) || al_truthy(mm1.get(clo_v))) { mm1 } else { map_put(mm1, clo_v, true) });
            let mr2 = (if (al_truthy(clo_va) || al_truthy(mm1.get(clo_v))) { mr1 } else { cons(clo_v, mr1) });
            xal_build_btbl_slow_exp(bin, np, n, cinfo, sym_va, mm2, mr2, chunks)
        }
    }
}

/// Build the null-terminated BTBL section across all objects on the slow path when external BTBL symbol refs exist.
pub fn xal_build_btbl_slow_all(iobjs: Vec<XalIdxObjPair>, cva_map: XalIdxIntMap, toffs_map: XalIdxIntMap, is_a64: bool, obj_vlists: Val, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList, chunks: XalStrList) -> Vec<Val> {
    if iobjs.is_none() {
        vec![(if al_truthy(mr) { "" } else { bytes_concat(reverse(cons(xal_zeros(24), chunks))) }), mm, mr]
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let cinfo = cons(cva_map.get(idx), (al_at(obj, 6)).len());
        let btbin = (if (obj.len() > 23) { al_at(obj, 23) } else { "" });
        let btlen = btbin.len();
        let ebin = al_at(obj, 14);
        let elen = ebin.len();
        let r = (if (btlen > 0) { xal_build_btbl_slow_bin(btbin, 0, btlen, cinfo, sym_va, mm, mr, chunks) } else { (if ((!(al_truthy(al_at(obj, 2)))) && (elen > 0)) { xal_build_btbl_slow_exp(ebin, 0, elen, cinfo, sym_va, mm, mr, chunks) } else { vec![mm, mr, chunks] }) });
        let mm1 = al_at(r, 0);
        let mr1 = al_at(r, 1);
        let ch1 = al_at(r, 2);
        let bar_va = xal_obj_barrier_va(obj, idx, toffs_map, is_a64, obj_vlists);
        let ch2 = if (bar_va.is_none() || al_truthy(mr1)) {
            ch1
        } else {
            cons(bytes_u64(bar_va), cons(bytes_u64(0), cons(bytes_u64(1), ch1)))
        };
        xal_build_btbl_slow_all(tail(iobjs), cva_map, toffs_map, is_a64, obj_vlists, sym_va, mm1, mr1, ch2)
    }
}

/// Entrypoint for slow-path BTBL construction resolving external symbol references and appending per-object barriers.
pub fn xal_build_btbl_slow(iobjs: Vec<XalIdxObjPair>, cfg: Vec<Val>, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList) -> Val {
    let r = xal_build_btbl_slow_all(iobjs, al_at(cfg, 0), al_at(cfg, 1), al_at(cfg, 2), al_at(cfg, 3), sym_va, mm, mr, None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2))
}

/// Take at most the first k elements from a list (used to bound missing-symbol diagnostics).
pub fn xal_take_n<A>(xs: Vec<A>, k: i64, acc: Vec<A>) -> Vec<A> {
    if (xs.is_none() || (k <= 0)) {
        reverse(acc)
    } else {
        xal_take_n(tail(xs), al_wrap((k - 1)), cons(head(xs), acc))
    }
}

/// Format up to 20 unresolved symbol names (plus remaining count) into a link error message.
pub fn xal_format_missing(miss_list: XalStrList) -> String {
    let tot = xal_list_len(miss_list);
    let prev = string_join(xal_take_n(miss_list, 20, None), ", ");
    let more = (if (tot > 20) { concat(" (+", (al_wrap((tot - 20))).to_string(), " more)") } else { "" });
    bytes_concat(vec!["Unresolved symbols (", tot.to_string(), "): ", prev, more])
}

/// Pass 2b: Per-object and split-slice relocation patching (local bit31 or packed external VA index)
/// Resolve a local relocation from its section VA, or index the packed external VA table directly.
pub fn xal_resolve_target(tc: i64, base_vas: Vec<i64>, vas_bin: String) -> Val {
    if (tc >= 2147483648) {
        let bva = al_at(base_vas, ((tc >> 29) & 3));
        if (bva == 0) {
            None
        } else {
            al_wrap((bva + (tc & 536870911)))
        }
    } else if (tc < (vas_bin.len() >> 3)) {
        bytes_u64_at(vas_bin, al_wrap((tc << 3)))
    } else {
        panic!("{}", "Relocation symbol index out of bounds");
    }
}

/// Apply sorted x86-64 PC-relative relocations. The bias translates object offsets into a job's text slice.
pub fn xal_patch_text_loop(tbytes: String, tlim: i64, pc_base: i64, rel_bin: String, pos: i64, rend: i64, base_vas: Vec<i64>, vas_bin: String, bias: i64, prev: i64, chunks: XalStrList, obj_id: String) -> Vec<Val> {
    if (pos >= rend) {
        let c2 = if (prev < tlim) {
            cons((&tbytes[prev..tlim] /* approximate: byte-string sub, panics off a UTF-8 boundary */), chunks)
        } else {
            chunks
        };
        vec![bytes_concat(reverse(c2)), None]
    } else {
        let rel_off = al_wrap((bytes_u32_at(rel_bin, pos) - bias));
        let end = al_wrap((rel_off + 4));
        if (end > tlim) {
            vec![None, concat("Object ", obj_id, ": TEXT_REL32 offset out of range")]
        } else if (rel_off < prev) {
            vec![None, concat("Object ", obj_id, ": overlapping or unsorted TEXT_REL32")]
        } else {
            let tc = bytes_u32_at(rel_bin, al_wrap((pos + 4)));
            let tva = xal_resolve_target(tc, base_vas, vas_bin);
            if tva.is_none() {
                vec![None, concat("Object ", obj_id, ": local relocation targets unallocated section")]
            } else {
                let rel = al_wrap((tva - al_wrap((pc_base + rel_off))));
                if ((rel < -2147483648) || (rel > 2147483647)) {
                    vec![None, concat("Object ", obj_id, ": TEXT_REL32 overflow")]
                } else {
                    let c1 = if (rel_off > prev) {
                        cons(
                            (&tbytes[prev..rel_off] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                            chunks
                        )
                    } else {
                        chunks
                    };
                    let c2 = cons(bytes_u32(rel), c1);
                    xal_patch_text_loop(tbytes, tlim, pc_base, rel_bin, al_wrap((pos + 8)), rend, base_vas, vas_bin, bias, end, c2, obj_id)
                }
            }
        }
    }
}

/// Apply sorted AArch64 relocations (CALL26/JUMP26 with veneers, ADRP+ADD ADR21, and ABS64) to a .text slice.
pub fn xal_patch_text_a64_loop(tbytes: String, tlim: i64, text_va: i64, rel_bin: String, pos: i64, rend: i64, base_vas: Vec<i64>, vas_bin: String, veneer_map: Val, thresh: i64, bias: i64, prev: i64, chunks: XalStrList, obj_id: String) -> Vec<Val> {
    if (pos >= rend) {
        let c2 = if (prev < tlim) {
            cons((&tbytes[prev..tlim] /* approximate: byte-string sub, panics off a UTF-8 boundary */), chunks)
        } else {
            chunks
        };
        vec![bytes_concat(reverse(c2)), None]
    } else {
        let raw_off = bytes_u32_at(rel_bin, pos);
        let kind = (raw_off >> 29);
        let rel_off = al_wrap(((raw_off & 536870911) - bias));
        let end = al_wrap((rel_off + (if (kind >= 2) { 8 } else { 4 })));
        if (kind > 3) {
            vec![None, concat("Object ", obj_id, ": unknown AArch64 relocation kind")]
        } else if ((kind < 3) && (!(((raw_off & 536870911) & 3) == 0))) {
            vec![None, concat("Object ", obj_id, ": unaligned AArch64 text relocation")]
        } else if (end > tlim) {
            vec![None, concat("Object ", obj_id, ": AArch64 text relocation offset out of range")]
        } else if (rel_off < prev) {
            vec![None, concat("Object ", obj_id, ": overlapping or unsorted AArch64 text relocation")]
        } else {
            let tc = bytes_u32_at(rel_bin, al_wrap((pos + 4)));
            let tva = xal_resolve_target(tc, base_vas, vas_bin);
            if tva.is_none() {
                vec![None, concat("Object ", obj_id, ": local relocation targets unallocated section")]
            } else {
                let pc = al_wrap((text_va + rel_off));
                let c1 = if (rel_off > prev) {
                    cons(
                        (&tbytes[prev..rel_off] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        chunks
                    )
                } else {
                    chunks
                };
                if (kind < 2) {
                    let raw_d = al_wrap((tva - pc));
                    let use_v = xal_a64_outside_thresh(raw_d, thresh);
                    let eff_tva = if al_truthy(use_v) {
                        (if al_truthy(veneer_map) { veneer_map.get(tva) } else { None })
                    } else {
                        tva
                    };
                    if eff_tva.is_none() {
                        vec![None, concat("Object ", obj_id, ": missing AArch64 veneer for target")]
                    } else {
                        let delta = (if al_truthy(use_v) { al_wrap((eff_tva - pc)) } else { raw_d });
                        if ((!((delta & 3) == 0)) || (delta < -134217728) || (delta > 134217724)) {
                            vec![None, concat("Object ", obj_id, ": AArch64 CALL26/JUMP26 overflow")]
                        } else {
                            let base_op = (if (kind == 0) { 2483027968 } else { 335544320 });
                            let word = (base_op | ((delta >> 2) & 67108863));
                            let c2 = cons(bytes_u32(word), c1);
                            xal_patch_text_a64_loop(tbytes, tlim, text_va, rel_bin, al_wrap((pos + 8)), rend, base_vas, vas_bin, veneer_map, thresh, bias, end, c2, obj_id)
                        }
                    }
                } else if (kind == 2) {
                    let w0 = bytes_u32_at(tbytes, rel_off);
                    let w1 = bytes_u32_at(tbytes, al_wrap((rel_off + 4)));
                    let rd = (w0 & 31);
                    if (!(((w0 & 2667577344) == 2415919104) &&
                        ((w1 & 4290772992) == 2432696320) &&
                        ((w1 & 31) == rd) &&
                        (((w1 >> 5) & 31) == rd) &&
                        (!(rd == 31)))) {
                        vec![None, concat("Object ", obj_id, ": invalid AArch64 ADR21 template or rd=31")]
                    } else {
                        let pdelta = al_wrap(((tva >> 12) - (pc >> 12)));
                        if ((pdelta < -1048576) || (pdelta > 1048575)) {
                            vec![None, concat("Object ", obj_id, ": AArch64 ADR21 overflow")]
                        } else {
                            let immlo = (pdelta & 3);
                            let immhi = ((pdelta >> 2) & 524287);
                            let adrp_w = (2415919104 | (al_wrap((immlo << 29)) | (al_wrap((immhi << 5)) | rd)));
                            let lo12 = (tva & 4095);
                            let add_w = (2432696320 | (al_wrap((lo12 << 10)) | (al_wrap((rd << 5)) | rd)));
                            let c2 = cons(concat(bytes_u32(adrp_w), bytes_u32(add_w)), c1);
                            xal_patch_text_a64_loop(tbytes, tlim, text_va, rel_bin, al_wrap((pos + 8)), rend, base_vas, vas_bin, veneer_map, thresh, bias, end, c2, obj_id)
                        }
                    }
                } else {
                    let c2 = cons(bytes_u64(tva), c1);
                    xal_patch_text_a64_loop(tbytes, tlim, text_va, rel_bin, al_wrap((pos + 8)), rend, base_vas, vas_bin, veneer_map, thresh, bias, end, c2, obj_id)
                }
            }
        }
    }
}

/// Apply sorted 64-bit absolute relocations (CDATA_REL64) to a .cdata buffer.
pub fn xal_patch_cdata_loop(cbytes: String, clen: i64, rel_bin: String, pos: i64, rlen: i64, base_vas: Vec<i64>, vas_bin: String, prev: i64, chunks: XalStrList, obj_id: String) -> Vec<Val> {
    if (pos >= rlen) {
        let c2 = if (prev < clen) {
            cons((&cbytes[prev..clen] /* approximate: byte-string sub, panics off a UTF-8 boundary */), chunks)
        } else {
            chunks
        };
        vec![bytes_concat(reverse(c2)), None]
    } else {
        let rel_off = bytes_u32_at(rel_bin, pos);
        let tc = bytes_u32_at(rel_bin, al_wrap((pos + 4)));
        if ((rel_off < 0) || (al_wrap((rel_off + 8)) > clen)) {
            vec![None, concat("Object ", obj_id, ": CDATA_REL64 offset out of range")]
        } else if (rel_off < prev) {
            vec![None, concat("Object ", obj_id, ": overlapping or unsorted CDATA_REL64")]
        } else {
            let tva = xal_resolve_target(tc, base_vas, vas_bin);
            if tva.is_none() {
                vec![None, concat("Object ", obj_id, ": local relocation targets unallocated section")]
            } else {
                let c1 = if (rel_off > prev) {
                    cons(
                        (&cbytes[prev..rel_off] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        chunks
                    )
                } else {
                    chunks
                };
                let c2 = cons(bytes_u64(tva), c1);
                xal_patch_cdata_loop(cbytes, clen, rel_bin, al_wrap((pos + 8)), rlen, base_vas, vas_bin, al_wrap((rel_off + 8)), c2, obj_id)
            }
        }
    }
}

/// Patch a job's private .text slice using object-relative relocation offsets and the original section bases.
pub fn xal_patch_job_text(tb: String, tr: String, rstart: i64, rend: i64, bias: i64, bvas: Vec<i64>, vas_bin: String, a64_cfg: Val, oid: String) -> Vec<Val> {
    if (rstart == rend) {
        vec![tb, None]
    } else {
        let text_va = al_wrap((al_at(bvas, 0) + bias));
        let tlim = tb.len();
        if al_truthy(a64_cfg) {
            xal_patch_text_a64_loop(tb, tlim, text_va, tr, rstart, rend, bvas, vas_bin, al_at(a64_cfg, 0), al_at(a64_cfg, 1), bias, 0, None, oid)
        } else {
            xal_patch_text_loop(tb, tlim, al_wrap((text_va + 4)), tr, rstart, rend, bvas, vas_bin, bias, 0, None, oid)
        }
    }
}

/// Patch job vec (11 slots):
/// kind=0 (whole obj): #(0 idx tb tr cb cr bvas vbin oid work-size a64-cfg)
/// kind=1 (text slice): #(1 key tb tr (vec text-bias r0 r1) nil bvas vbin oid work-size a64-cfg)
/// kind=2 (cdata only): #(2 key nil nil cb cr bvas vbin oid work-size a64-cfg)
/// Execute one relocation-patching job (whole object, split .text slice, or .cdata-only) inside a temporary arena.
pub fn xal_exec_patch_job(job: Vec<Val>) -> Vec<Val> {
    {
        // with-arena
        let kind = al_at(job, 0);
        let key = al_at(job, 1);
        let bvas = al_at(job, 6);
        let vas_bin = al_at(job, 7);
        let _vas_check = (if ((vas_bin.len() & 7) == 0) { None } else { panic!("{}", "Truncated u64 table") });
        let oid = al_at(job, 8);
        let a64_cfg = al_vec_get_or(job, 10, None);
        if (kind == 0) {
            let tb = al_at(job, 2);
            let tr = al_at(job, 3);
            let cb = al_at(job, 4);
            let cr = al_at(job, 5);
            let pt_res = xal_patch_job_text(tb, tr, 0, tr.len(), 0, bvas, vas_bin, a64_cfg, oid);
            if al_truthy(al_at(pt_res, 1)) {
                vec![sym("err"), key, al_at(pt_res, 1)]
            } else {
                let pc_res = if (cr.len() == 0) {
                    vec![cb, None]
                } else {
                    xal_patch_cdata_loop(cb, cb.len(), cr, 0, cr.len(), bvas, vas_bin, 0, None, oid)
                };
                if al_truthy(al_at(pc_res, 1)) {
                    vec![sym("err"), key, al_at(pc_res, 1)]
                } else {
                    vec![sym("ok"), key, cons(al_at(pt_res, 0), al_at(pc_res, 0))]
                }
            }
        } else if (kind == 1) {
            let tb = al_at(job, 2);
            let tr = al_at(job, 3);
            let rng = al_at(job, 4);
            let pt_res = xal_patch_job_text(tb, tr, al_at(rng, 1), al_at(rng, 2), al_at(rng, 0), bvas, vas_bin, a64_cfg, oid);
            if al_truthy(al_at(pt_res, 1)) {
                vec![sym("err"), key, al_at(pt_res, 1)]
            } else {
                vec![sym("ok"), key, al_at(pt_res, 0)]
            }
        } else {
            let cb = al_at(job, 4);
            let cr = al_at(job, 5);
            let pc_res = xal_patch_cdata_loop(cb, cb.len(), cr, 0, cr.len(), bvas, vas_bin, 0, None, oid);
            if al_truthy(al_at(pc_res, 1)) {
                vec![sym("err"), key, al_at(pc_res, 1)]
            } else {
                vec![sym("ok"), key, al_at(pc_res, 0)]
            }
        }
    }
}

/// Actor worker loop receiving relocation patch jobs and returning tagged patched byte chunks until nil shutdown.
// !caps: !actors
pub fn xal_patch_worker_loop(parent: Pid) -> Val {
    let cont = {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            None => {
                None
            }
            job => {
                send(parent, cons(self_(), xal_exec_patch_job(job)));
                true
            }
        }
    };
    if al_truthy(cont) {
        xal_patch_worker_loop(parent)
    } else {
        None
    }
}

/// Coordinator loop collecting parallel relocation patch results and draining workers cleanly on completion or error.
// !caps: !actors
pub fn xal_patch_pool_loop(rem_jobs: XalVecList, pending: i64, pmap: HashMap<i64, Val>, first_err: Val) -> Val {
    if (pending <= 0) {
        (pmap, first_err)
    } else {
        let wrap = recv();
        let wpid = head(wrap);
        let res = tail(wrap);
        let tag = al_at(res, 0);
        let key = al_at(res, 1);
        let npmap = (if al_eq(tag, sym("ok")) { map_put(pmap, key, al_at(res, 2)) } else { pmap });
        let nerr = (if (al_eq(tag, sym("err")) && first_err.is_none()) { al_at(res, 2) } else { first_err });
        if (rem_jobs.is_none() || al_truthy(nerr)) {
            send(wpid, None);
            xal_patch_pool_loop(rem_jobs, al_wrap((pending - 1)), npmap, nerr)
        } else {
            send(wpid, head(rem_jobs));
            xal_patch_pool_loop(tail(rem_jobs), pending, npmap, nerr)
        }
    }
}

/// Run relocation patch jobs sequentially when workers <= 1 or only one job exists.
pub fn xal_patch_seq_loop(jobs: XalVecList, pmap: HashMap<i64, Val>) -> Val {
    if jobs.is_none() {
        (pmap, None)
    } else {
        let res = xal_exec_patch_job(head(jobs));
        if al_eq(al_at(res, 0), sym("err")) {
            (None, al_at(res, 2))
        } else {
            xal_patch_seq_loop(tail(jobs), map_put(pmap, al_at(res, 1), al_at(res, 2)))
        }
    }
}

/// Spawn n actor workers for parallel relocation patching.
// !caps: !actors
pub fn xal_spawn_patch_workers(parent: Pid, n: i64, acc: Vec<Pid>) -> Vec<Pid> {
    if (n <= 0) {
        acc
    } else {
        xal_spawn_patch_workers(parent, al_wrap((n - 1)), cons(spawn(xal_patch_worker_loop, vec![parent]), acc))
    }
}

/// Sum relocation work bytes across patch jobs to avoid actor-spawn overhead on small links.
pub fn xal_sum_patch_work(jobs: XalVecList, acc: i64) -> i64 {
    if jobs.is_none() {
        acc
    } else {
        xal_sum_patch_work(tail(jobs), al_wrap((acc + al_at(head(jobs), 9))))
    }
}

/// Execute relocation patch jobs sequentially for small links (<256 KiB reloc work) or across a work-stealing LPT actor pool.
// !caps: !actors
pub fn xal_run_patch_jobs(jobs: XalVecList, workers: i64) -> Val {
    if jobs.is_none() {
        (HashMap::new(), None)
    } else if ((workers <= 1) || tail(jobs).is_none() || (xal_sum_patch_work(jobs, 0) < 262144)) {
        xal_patch_seq_loop(jobs, HashMap::new())
    } else {
        let sorted = xal_sort_vdesc(jobs, 9);
        let nw = xal_min2(workers, xal_list_len(sorted));
        let pids = xal_spawn_patch_workers(self_(), nw, None);
        let (rem, pend) = xal_dispatch_init(pids, sorted, 0);
        xal_patch_pool_loop(rem, pend, HashMap::new(), None)
    }
}

/// Split huge .text (>= 32KB rel32 = 4096 relocs) into 4 parallel slices across workers!
pub fn xal_build_patch_jobs(iobjs: Vec<XalIdxObjPair>, toffs_map: XalIdxIntMap, gva_map: XalIdxIntMap, mva_map: XalIdxIntMap, cva_map: XalIdxIntMap, vas_map: XalIdxStrMap, workers: i64, a64_cfg: Val, acc: XalVecList) -> XalVecList {
    if iobjs.is_none() {
        reverse(acc)
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let tr = al_at(obj, 11);
        let cr = al_at(obj, 12);
        let trlen = tr.len();
        let crlen = cr.len();
        let work = al_wrap((trlen + crlen));
        if (work == 0) {
            xal_build_patch_jobs(tail(iobjs), toffs_map, gva_map, mva_map, cva_map, vas_map, workers, a64_cfg, acc)
        } else {
            let bvas = vec![al_wrap((4194304 + toffs_map.get(idx))), gva_map.get(idx), mva_map.get(idx), cva_map.get(idx)];
            let tb = al_at(obj, 3);
            let cb = al_at(obj, 6);
            let vbin = vas_map.get(idx);
            let oid = al_at(obj, 0);
            let basek = al_wrap((idx << 3));
            let job_a64 = (if al_truthy(a64_cfg) { vec![(al_at(a64_cfg, 0)).get(idx), al_at(a64_cfg, 1)] } else { None });
            if ((workers > 1) && (trlen >= 32768)) {
                let tlen = tb.len();
                let q1 = ((trlen >> 2) & -8);
                let q2 = ((trlen >> 1) & -8);
                let q3 = (al_wrap((q2 + q1)) & -8);
                let r1 = xal_read_u32_at(tr, q1);
                let r2 = xal_read_u32_at(tr, q2);
                let r3 = xal_read_u32_at(tr, q3);
                let o1 = (if al_truthy(a64_cfg) { (r1 & 536870911) } else { r1 });
                let o2 = (if al_truthy(a64_cfg) { (r2 & 536870911) } else { r2 });
                let o3 = (if al_truthy(a64_cfg) { (r3 & 536870911) } else { r3 });
                if ((o1 <= o2) && (o2 <= o3) && (o3 <= tlen)) {
                    let j0 = vec![
                        1,
                        al_wrap((basek + 1)),
                        (&tb[0..o1] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        (&tr[0..q1] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        vec![0, 0, q1],
                        None,
                        bvas,
                        vbin,
                        oid,
                        q1,
                        job_a64
                    ];
                    let j1 = vec![
                        1,
                        al_wrap((basek + 2)),
                        (&tb[o1..o2] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        (&tr[q1..q2] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        vec![o1, 0, al_wrap((q2 - q1))],
                        None,
                        bvas,
                        vbin,
                        oid,
                        al_wrap((q2 - q1)),
                        job_a64
                    ];
                    let j2 = vec![
                        1,
                        al_wrap((basek + 3)),
                        (&tb[o2..o3] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        (&tr[q2..q3] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        vec![o2, 0, al_wrap((q3 - q2))],
                        None,
                        bvas,
                        vbin,
                        oid,
                        al_wrap((q3 - q2)),
                        job_a64
                    ];
                    let j3 = vec![
                        1,
                        al_wrap((basek + 4)),
                        (&tb[o3..tlen] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        (&tr[q3..trlen] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        vec![o3, 0, al_wrap((trlen - q3))],
                        None,
                        bvas,
                        vbin,
                        oid,
                        al_wrap((trlen - q3)),
                        job_a64
                    ];
                    let a1 = cons(j3, cons(j2, cons(j1, cons(j0, acc))));
                    let a2 = if (crlen > 0) {
                        cons(vec![2, al_wrap((basek + 5)), None, None, cb, cr, bvas, vbin, oid, crlen, job_a64], a1)
                    } else {
                        a1
                    };
                    xal_build_patch_jobs(tail(iobjs), toffs_map, gva_map, mva_map, cva_map, vas_map, workers, a64_cfg, a2)
                } else {
                    let job = vec![0, basek, tb, tr, cb, cr, bvas, vbin, oid, work, job_a64];
                    xal_build_patch_jobs(tail(iobjs), toffs_map, gva_map, mva_map, cva_map, vas_map, workers, a64_cfg, cons(job, acc))
                }
            } else {
                let job = vec![0, basek, tb, tr, cb, cr, bvas, vbin, oid, work, job_a64];
                xal_build_patch_jobs(tail(iobjs), toffs_map, gva_map, mva_map, cva_map, vas_map, workers, a64_cfg, cons(job, acc))
            }
        }
    }
}

/// Final chunk assembly helpers (only ~250 whole-section chunks!)
/// Assemble aligned patched .text buffers (reassembling 4-way split slices) and AArch64 veneer islands in order.
pub fn xal_emit_texts_patched(iobjs: Vec<XalIdxObjPair>, toffs_map: XalIdxIntMap, cur_off: i64, pmap: HashMap<i64, Val>, is_a64: bool, obj_vlists: Val, chunks: XalStrList) -> Val {
    if iobjs.is_none() {
        (cur_off, chunks)
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let obj_off = toffs_map.get(idx);
        let pad = al_wrap((obj_off - cur_off));
        let c0 = if (pad > 0) {
            cons((if al_truthy(is_a64) { xal_a64_nops(pad) } else { xal_nops(pad) }), chunks)
        } else {
            chunks
        };
        let basek = al_wrap((idx << 3));
        let s0 = pmap.get(al_wrap((basek + 1)));
        let tlen = (al_at(obj, 3)).len();
        let c1 = if al_truthy(s0) {
            {
                let s1 = pmap.get(al_wrap((basek + 2)));
                let s2 = pmap.get(al_wrap((basek + 3)));
                let s3 = pmap.get(al_wrap((basek + 4)));
                cons(s3, cons(s2, cons(s1, cons(s0, c0))))
            }
        } else {
            {
                let pr = pmap.get(basek);
                let tb = (if al_truthy(pr) { head(pr) } else { al_at(obj, 3) });
                if (tlen > 0) {
                    cons(tb, c0)
                } else {
                    c0
                }
            }
        };
        let end_off = al_wrap((obj_off + tlen));
        let vlist = if al_truthy(is_a64) {
            (if al_truthy(obj_vlists) { obj_vlists.get(idx) } else { None })
        } else {
            None
        };
        if al_truthy(vlist) {
            let (toff_v, c2) = xal_emit_a64_veneers(vlist, end_off, c1);
            xal_emit_texts_patched(tail(iobjs), toffs_map, toff_v, pmap, is_a64, obj_vlists, c2)
        } else {
            xal_emit_texts_patched(tail(iobjs), toffs_map, end_off, pmap, is_a64, obj_vlists, c1)
        }
    }
}

/// Emit x86-64 relative CALL instructions for each unit init routine followed by leave/ret in xa_init_program.
pub fn xal_emit_init_calls(init_syms: XalStrList, cur_off: i64, sym_va: XalIntMap, chunks: XalStrList) -> Val {
    if init_syms.is_none() {
        (al_wrap((cur_off + 2)), cons(xal_bytes_of(vec![201, 195]), chunks), None)
    } else {
        let isym = head(init_syms);
        let tva = sym_va.get(isym);
        let rel = al_wrap((tva - al_wrap((4194304 + al_wrap((cur_off + 5))))));
        if ((rel < -2147483648) || (rel > 2147483647)) {
            (0, None, concat("xa_init_program TEXT_REL32 overflow for ", isym))
        } else {
            xal_emit_init_calls(tail(init_syms), al_wrap((cur_off + 5)), sym_va, cons(bytes_u32(rel), cons(bytes_byte(232), chunks)))
        }
    }
}

/// Emit AArch64 BL calls (via veneers when out of range) for each unit init routine plus epilogue in xa_init_program.
pub fn xal_emit_init_calls_a64(init_syms: XalStrList, cur_off: i64, sym_va: XalIntMap, veneer_map: Val, veneer_thresh: i64, chunks: XalStrList) -> Val {
    if init_syms.is_none() {
        let c1 = cons(bytes_u32(3596551104), cons(bytes_u32(2831252477), cons(bytes_u32(2432697279), chunks)));
        (al_wrap((cur_off + 12)), c1, None)
    } else {
        let isym = head(init_syms);
        let tva = sym_va.get(isym);
        let pc = al_wrap((4194304 + cur_off));
        let raw_d = al_wrap((tva - pc));
        let abs_d = (if (raw_d < 0) { al_wrap((0 - raw_d)) } else { raw_d });
        let use_v = (abs_d >= veneer_thresh);
        let eff_tva = if al_truthy(use_v) {
            (if al_truthy(veneer_map) { veneer_map.get(tva) } else { None })
        } else {
            tva
        };
        if eff_tva.is_none() {
            (0, None, concat("xa_init_program AArch64 veneer missing for ", isym))
        } else {
            let delta = al_wrap((eff_tva - pc));
            if ((!((delta & 3) == 0)) || (delta < -134217728) || (delta > 134217724)) {
                (0, None, concat("xa_init_program AArch64 CALL26 overflow for ", isym))
            } else {
                let word = (2483027968 | ((delta >> 2) & 67108863));
                xal_emit_init_calls_a64(tail(init_syms), al_wrap((cur_off + 4)), sym_va, veneer_map, veneer_thresh, cons(bytes_u32(word), chunks))
            }
        }
    }
}

/// Emit 16-byte AArch64 x16 absolute-branch veneer trampolines (movz/movk/movk/br x16) for each target VA.
pub fn xal_emit_a64_veneers(tvas: XalIntList, cur_off: i64, chunks: XalStrList) -> Val {
    if tvas.is_none() {
        (cur_off, chunks)
    } else {
        let tva = head(tvas);
        let w0 = (3531603984 | al_wrap(((tva & 65535) << 5)));
        let w1 = (4070572048 | al_wrap((((tva >> 16) & 65535) << 5)));
        let w2 = (4072669200 | al_wrap((((tva >> 32) & 65535) << 5)));
        let w3 = 3592356352;
        let c1 = cons(bytes_u32(w3), cons(bytes_u32(w2), cons(bytes_u32(w1), cons(bytes_u32(w0), chunks))));
        xal_emit_a64_veneers(tail(tvas), al_wrap((cur_off + 16)), c1)
    }
}

/// Assemble 8-byte-aligned patched .cdata sections into the ELF data segment chunk list.
pub fn xal_emit_cdatas_patched(iobjs: Vec<XalIdxObjPair>, cur_dlen: i64, pmap: HashMap<i64, Val>, chunks: XalStrList) -> Val {
    if iobjs.is_none() {
        (cur_dlen, chunks)
    } else {
        let pair = head(iobjs);
        let idx = head(pair);
        let obj = tail(pair);
        let basek = al_wrap((idx << 3));
        let c_only = pmap.get(al_wrap((basek + 5)));
        let pr = (if al_truthy(c_only) { None } else { pmap.get(basek) });
        let cb = (if al_truthy(c_only) { c_only } else { (if al_truthy(pr) { tail(pr) } else { al_at(obj, 6) }) });
        let clen = cb.len();
        let cdefs = al_at(obj, 10);
        let crels = al_at(obj, 12);
        let xdefs = al_at(obj, 15);
        if ((clen == 0) && (cdefs.len() == 0) && (xdefs.len() == 0) && (crels.len() == 0)) {
            xal_emit_cdatas_patched(tail(iobjs), cur_dlen, pmap, chunks)
        } else {
            let pad = xal_align_pad(cur_dlen, 8);
            let c0 = (if (pad > 0) { cons(xal_zeros(pad), chunks) } else { chunks });
            let c1 = (if (clen > 0) { cons(cb, c0) } else { c0 });
            xal_emit_cdatas_patched(tail(iobjs), al_wrap((cur_dlen + al_wrap((pad + clen)))), pmap, c1)
        }
    }
}

/// Assemble 8-byte-aligned .gdata or .mdata sections into the ELF data segment chunk list.
pub fn xal_emit_gmdatas(iobjs: Vec<XalIdxObjPair>, byte_slot: i64, def_slot: i64, cur_dlen: i64, chunks: XalStrList) -> Val {
    if iobjs.is_none() {
        (cur_dlen, chunks)
    } else {
        let obj = tail(head(iobjs));
        let b = al_at(obj, byte_slot);
        let blen = b.len();
        let defs = al_at(obj, def_slot);
        if ((blen == 0) && (defs.len() == 0)) {
            xal_emit_gmdatas(tail(iobjs), byte_slot, def_slot, cur_dlen, chunks)
        } else {
            let pad = xal_align_pad(cur_dlen, 8);
            let c0 = (if (pad > 0) { cons(xal_zeros(pad), chunks) } else { chunks });
            let c1 = (if (blen > 0) { cons(b, c0) } else { c0 });
            xal_emit_gmdatas(tail(iobjs), byte_slot, def_slot, al_wrap((cur_dlen + al_wrap((pad + blen)))), c1)
        }
    }
}

/// Sum total packed 8-byte relocation entries across all objects for link statistics.
pub fn xal_count_rels_loop(objs: XalVecList, slot: i64, acc: i64) -> i64 {
    if objs.is_none() {
        acc
    } else {
        xal_count_rels_loop(tail(objs), slot, al_wrap((acc + ((al_at(head(objs), slot)).len() >> 3))))
    }
}

/// Unpack one object's UNIQ_EXPORT or CAP_EXPORT binary table into a global fn -> (owner-idx . mask) map.
pub fn xal_collect_all_uexp_bin(bin: String, pos: i64, n: i64, oi: i64, mp: XalUniqOwnerMaskMap) -> XalUniqOwnerMaskMap {
    if (pos >= n) {
        mp
    } else {
        let (nm, p1) = xal_read_str_at(bin, pos);
        let um = xal_read_u64_at(bin, p1);
        xal_collect_all_uexp_bin(bin, al_wrap((p1 + 8)), n, oi, map_put(mp, nm, cons(oi, um)))
    }
}

/// Collect all exported !unique parameter bitmasks across all linked objects.
pub fn xal_collect_all_uexp(iobjs: Vec<XalIdxObjPair>, mp: XalUniqOwnerMaskMap) -> XalUniqOwnerMaskMap {
    if iobjs.is_none() {
        mp
    } else {
        let pair = head(iobjs);
        let oi = head(pair);
        let ue = al_at(tail(pair), 16);
        let ulen = ue.len();
        xal_collect_all_uexp(tail(iobjs), (if (ulen == 0) { mp } else { xal_collect_all_uexp_bin(ue, 0, ulen, oi, mp) }))
    }
}

/// Return the base name without a trailing '$u' unchecked-entry suffix, or nil if absent.
pub fn xal_opt_strip_u(s: String) -> Val {
    let n = s.len();
    if ((n >= 3) && al_truthy(string_eq_at(s, al_wrap((n - 2)), "$u"))) {
        (&s[0..al_wrap((n - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        None
    }
}

/// Classify a relocation symbol as #(kind raw stripped-or-nil); closures never strip '$u' so '*$u' names cannot evade checks.
pub fn xal_parse_rel_sym(sym_2: String) -> Val {
    let n = sym_2.len();
    if ((n >= 5) && al_truthy(string_eq_at(sym_2, 0, "xfn:"))) {
        let raw = string_downcase((&sym_2[4..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        vec![sym("fn"), raw, xal_opt_strip_u(raw)]
    } else if ((n >= 7) && al_truthy(string_eq_at(sym_2, 0, "xa_fn_"))) {
        let raw = string_downcase((&sym_2[6..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        vec![sym("fn"), raw, xal_opt_strip_u(raw)]
    } else if ((n >= 6) && al_truthy(string_eq_at(sym_2, 0, "xclo:"))) {
        vec![
            sym("clo"),
            string_downcase((&sym_2[5..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
            None
        ]
    } else if ((n >= 8) && al_truthy(string_eq_at(sym_2, 0, "xa_clo_"))) {
        vec![
            sym("clo"),
            string_downcase((&sym_2[7..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
            None
        ]
    } else {
        None
    }
}

/// Verify one candidate function name against global UNIQ_EXPORT masks and the caller's UNIQ_CHECKED set.
pub fn xal_check_one_uniq(kind: Symbol, fn_: String, oi: i64, obj_uchk: XalIntMap, all_uexp: XalOwnerMaskMap) -> Val {
    let exp = all_uexp.get(fn_);
    if exp.is_none() {
        None
    } else if al_eq(kind, sym("clo")) {
        concat("Link error: !unique function ", fn_, " cannot escape as closure across .xao2")
    } else if (!(head(exp) == oi)) {
        let want = tail(exp);
        let got = obj_uchk.get(fn_);
        if (al_truthy(got) && (got == want)) {
            None
        } else {
            concat("Link error: cross-unit !unique contract mismatch for ", fn_)
        }
    } else {
        None
    }
}

/// Enforce that no !unique function escapes as a cross-unit closure and that every cross-unit caller matches UNIQ_EXPORT.
pub fn xal_check_obj_uniq_rels(rbin: String, pos: i64, n: i64, oi: i64, obj_uchk: XalIntMap, all_uexp: XalOwnerMaskMap) -> Val {
    if (pos >= n) {
        None
    } else {
        let (sym_2, npos) = xal_read_str_at(rbin, pos);
        let parsed = xal_parse_rel_sym(sym_2);
        if parsed.is_none() {
            xal_check_obj_uniq_rels(rbin, npos, n, oi, obj_uchk, all_uexp)
        } else {
            let kind = al_at(parsed, 0);
            let raw = al_at(parsed, 1);
            let alt = al_at(parsed, 2);
            let e1 = xal_check_one_uniq(kind, raw, oi, obj_uchk, all_uexp);
            if al_truthy(e1) {
                e1
            } else {
                let e2 = (if al_truthy(alt) { xal_check_one_uniq(kind, alt, oi, obj_uchk, all_uexp) } else { None });
                if al_truthy(e2) {
                    e2
                } else {
                    xal_check_obj_uniq_rels(rbin, npos, n, oi, obj_uchk, all_uexp)
                }
            }
        }
    }
}

/// Verify !unique contract consistency for every object's external relocations.
pub fn xal_verify_uniq_links_loop(iobjs: Vec<XalIdxObjPair>, all_uexp: XalOwnerMaskMap) -> Val {
    if iobjs.is_none() {
        None
    } else {
        let pair = head(iobjs);
        let oi = head(pair);
        let obj = tail(pair);
        let rbin = al_at(obj, 13);
        let rlen = rbin.len();
        if (rlen == 0) {
            xal_verify_uniq_links_loop(tail(iobjs), all_uexp)
        } else {
            let obj_uchk = xal_unpack_u64_map(al_at(obj, 17));
            let err = xal_check_obj_uniq_rels(rbin, 0, rlen, oi, obj_uchk, all_uexp);
            if al_truthy(err) {
                err
            } else {
                xal_verify_uniq_links_loop(tail(iobjs), all_uexp)
            }
        }
    }
}

/// Run cross-unit !unique contract and non-escaping closure verification across all linked XaoObjects.
pub fn xal_verify_uniq_links(iobjs: Vec<XalIdxObjPair>) -> Val {
    {
        // with-arena
        let all_uexp = xal_collect_all_uexp(iobjs, HashMap::new());
        if (all_uexp.len() == 0) {
            None
        } else {
            xal_verify_uniq_links_loop(iobjs, all_uexp)
        }
    }
}

/// Aggregate all CAP_EXPORT masks plus global EFF_ESCAPE and PURE_IND_CALL flags across all linked objects.
pub fn xal_collect_cap_info(iobjs: Vec<XalIdxObjPair>, all_cexp: XalUniqOwnerMaskMap, any_ee: bool, any_pic: bool) -> Vec<Val> {
    if iobjs.is_none() {
        vec![all_cexp, any_ee, any_pic]
    } else {
        let pair = head(iobjs);
        let oi = head(pair);
        let obj = tail(pair);
        let ce = al_at(obj, 18);
        let clen = ce.len();
        let nce: XalUniqOwnerMaskMap = (if (clen == 0) { all_cexp } else { xal_collect_all_uexp_bin(ce, 0, clen, oi, all_cexp) });
        let nee = (if al_truthy(any_ee) { any_ee } else { al_at(obj, 20) });
        let npic = (if al_truthy(any_pic) { any_pic } else { al_at(obj, 21) });
        xal_collect_cap_info(tail(iobjs), nce, nee, npic)
    }
}

/// Verify one external call or closure reference against the global CAP_EXPORT masks. A cross-unit reference must
/// carry the target's exact mask in CAP_CHECKED (the unit was compiled against it, so the effect was charged), and a
/// CAP_CHECKED word built from undefined bits fails closed before any ownership test. Whether a closure escapes is
/// the compiler's per-unit decision, exported as EFF_ESCAPE for the global EFF_ESCAPE/PURE_IND_CALL rule: a closure
/// passed to a typed-effect `(fn ... eff)` parameter or used as a `spawn` target is charged to its caller like a
/// direct call (the callee flags any escape of it), so it needs neither EFF_ESCAPE nor !dyn, exactly as in a
/// whole-program build. An effectful closure taken without a CAP_CHECKED entry or EFF_ESCAPE flag is an unaccounted
/// escape and fails closed.
pub fn xal_check_one_cap(kind: Symbol, fn_: String, oi: i64, obj_ee: bool, obj_cchk: XalIntMap, all_cexp: XalOwnerMaskMap) -> Val {
    let exp = all_cexp.get(fn_);
    let raw = obj_cchk.get(fn_);
    if ((!raw.is_none()) && (!al_truthy(xal_cchk_mask_valid_p(raw)))) {
        concat("Link error: invalid CAP_CHECKED mask for ", fn_)
    } else if (exp.is_none() || (head(exp) == oi)) {
        None
    } else {
        let cmask = tail(exp);
        let got = (if raw.is_none() { None } else { (raw & 65535) });
        if (got == cmask) {
            None
        } else if (al_eq(kind, sym("clo")) && got.is_none() && (!al_truthy(obj_ee)) && (cmask > 0)) {
            concat("Link error: effectful function ", fn_, " cannot escape as closure across .xao2 without !dyn")
        } else {
            concat("Link error: cross-unit capability mismatch for ", fn_)
        }
    }
}

/// Verify cross-unit capability masks and reject effectful closure escapes without !dyn.
pub fn xal_check_obj_cap_rels(rbin: String, pos: i64, n: i64, oi: i64, obj_ee: bool, obj_cchk: XalIntMap, all_cexp: XalOwnerMaskMap) -> Val {
    if (pos >= n) {
        None
    } else {
        let (sym_2, npos) = xal_read_str_at(rbin, pos);
        let parsed = xal_parse_rel_sym(sym_2);
        if parsed.is_none() {
            xal_check_obj_cap_rels(rbin, npos, n, oi, obj_ee, obj_cchk, all_cexp)
        } else {
            let kind = al_at(parsed, 0);
            let raw = al_at(parsed, 1);
            let alt = al_at(parsed, 2);
            let e1 = xal_check_one_cap(kind, raw, oi, obj_ee, obj_cchk, all_cexp);
            if al_truthy(e1) {
                e1
            } else {
                let e2 = if al_truthy(alt) {
                    xal_check_one_cap(kind, alt, oi, obj_ee, obj_cchk, all_cexp)
                } else {
                    None
                };
                if al_truthy(e2) {
                    e2
                } else {
                    xal_check_obj_cap_rels(rbin, npos, n, oi, obj_ee, obj_cchk, all_cexp)
                }
            }
        }
    }
}

/// Verify capability contract consistency for every object's external relocations.
pub fn xal_verify_cap_links_loop(iobjs: Vec<XalIdxObjPair>, all_cexp: XalOwnerMaskMap) -> Val {
    if iobjs.is_none() {
        None
    } else {
        let pair = head(iobjs);
        let oi = head(pair);
        let obj = tail(pair);
        let rbin = al_at(obj, 13);
        let rlen = rbin.len();
        if (rlen == 0) {
            xal_verify_cap_links_loop(tail(iobjs), all_cexp)
        } else {
            let obj_ee = al_at(obj, 20);
            let obj_cchk = xal_unpack_u64_map(al_at(obj, 19));
            let err = xal_check_obj_cap_rels(rbin, 0, rlen, oi, obj_ee, obj_cchk, all_cexp);
            if al_truthy(err) {
                err
            } else {
                xal_verify_cap_links_loop(tail(iobjs), all_cexp)
            }
        }
    }
}

/// Enforce cross-unit static capability safety, rejecting pure dynamic closure calls combined with escaping effectful closures.
pub fn xal_verify_cap_links(iobjs: Vec<XalIdxObjPair>) -> Val {
    {
        // with-arena
        let info = xal_collect_cap_info(iobjs, HashMap::new(), None, None);
        let all_cexp = al_at(info, 0);
        let any_ee = al_at(info, 1);
        let any_pic = al_at(info, 2);
        if (al_truthy(any_ee) && al_truthy(any_pic)) {
            "Link error: cannot link pure dynamic closure call with escaping effectful closure"
        } else if (all_cexp.len() == 0) {
            None
        } else {
            xal_verify_cap_links_loop(iobjs, all_cexp)
        }
    }
}

/// Main Linker Entry: returns (values stats-vec err-or-nil)
/// stats-vec: #(out-elf elf-bytes code-bytes data-bytes bss-bytes symbols exports rel32 rel64)
/// Link XaoObjects into an ELF64 executable using explicit veneer threshold and optional preflight output staging info.
// !caps: (!fs !exec !actors !try)
pub fn xal_link_xao_objects_with_thresh_staged(objs: XalVecList, out_elf: String, bss_size: i64, workers: i64, veneer_thresh: i64, stage_info: Val) -> Val {
    if objs.is_none() {
        (None, "Cannot link empty object list")
    } else if ((bss_size < 0) || (bss_size > 268435456)) {
        (None, "Invalid bss-size (must be 0..268435456)")
    } else if ((workers < 0) || (workers > 64)) {
        (None, "Invalid workers (must be 0..64)")
    } else {
        let (is_a64, arch_err) = xal_detect_arch(objs);
        if al_truthy(arch_err) {
            (None, arch_err)
        } else {
            let iobjs = xal_idx_list(objs, 0, None);
            let uerr = xal_verify_uniq_links(iobjs);
            let cerr = (if al_truthy(uerr) { uerr } else { xal_verify_cap_links(iobjs) });
            if al_truthy(cerr) {
                (None, cerr)
            } else {
                let tlay = xal_p1_layout_text(iobjs, is_a64, veneer_thresh);
                let err1 = al_at(tlay, 12);
                if al_truthy(err1) {
                    (None, err1)
                } else {
                    let toffs_map = al_at(tlay, 0);
                    let init_syms = al_at(tlay, 1);
                    let init_off = al_at(tlay, 2);
                    let sym_va1 = al_at(tlay, 4);
                    let rt_iobjs = al_at(tlay, 5);
                    let nonrt_iobjs = al_at(tlay, 6);
                    let obj_vmaps = al_at(tlay, 7);
                    let obj_vlists = al_at(tlay, 8);
                    let init_vmap = al_at(tlay, 9);
                    let init_vlist = al_at(tlay, 10);
                    let codeend = al_at(tlay, 11);
                    let dataoff = if al_truthy(is_a64) {
                        (al_wrap((codeend + 65535)) & -65536)
                    } else {
                        xal_page_align_4096(codeend)
                    };
                    let datavaddr = al_wrap((4194304 + dataoff));
                    let a64_cfg = (if al_truthy(is_a64) { vec![obj_vmaps, veneer_thresh] } else { None });
                    let (d1, sym_va2, cva_map1, err2) = xal_p1_cdata(rt_iobjs, 0, datavaddr, sym_va1, HashMap::new());
                    if al_truthy(err2) {
                        (None, err2)
                    } else {
                        let d1a = al_wrap((d1 + xal_align_pad(d1, 8)));
                        let const_start_va = al_wrap((datavaddr + d1a));
                        let sv2b = map_put(map_put(sym_va2, "xa_user_globals_start", const_start_va), "xa_const_globals_start", const_start_va);
                        let (d2, sym_va3, gva_map, err3) = xal_p1_gmdata_start(iobjs, vec![4, 8, "GDATA_DEF"], d1a, datavaddr, sv2b);
                        if al_truthy(err3) {
                            (None, err3)
                        } else {
                            let d2a = al_wrap((d2 + xal_align_pad(d2, 8)));
                            let const_end_va = al_wrap((datavaddr + d2a));
                            let sv3b = map_put(map_put(sym_va3, "xa_const_globals_end", const_end_va), "xa_mut_globals_start", const_end_va);
                            let (d3, sym_va4, mva_map, err4) = xal_p1_gmdata_start(iobjs, vec![5, 9, "MDATA_DEF"], d2a, datavaddr, sv3b);
                            if al_truthy(err4) {
                                (None, err4)
                            } else {
                                let d3a = al_wrap((d3 + xal_align_pad(d3, 8)));
                                let mut_end_va = al_wrap((datavaddr + d3a));
                                let sv4b = map_put(map_put(sym_va4, "xa_mut_globals_end", mut_end_va), "xa_user_globals_end", mut_end_va);
                                let (d4, sym_va5, cva_map, err5) = xal_p1_cdata(nonrt_iobjs, d3a, datavaddr, sv4b, cva_map1);
                                if al_truthy(err5) {
                                    (None, err5)
                                } else {
                                    let (n_btbl, has_bt_ext, fast_bt_bytes) = xal_collect_btbl_fast(iobjs, cva_map, toffs_map, is_a64, obj_vlists);
                                    let has_btbl = (n_btbl > 0);
                                    let (n_exps, dups, has_ext, fast_exp_bytes) = xal_collect_exps_fast(iobjs, cva_map, has_btbl);
                                    let d4a = al_wrap((d4 + xal_align_pad(d4, 8)));
                                    let sv5b = map_put(sym_va5, "xa_exports_table", al_wrap((datavaddr + d4a)));
                                    let exp_tbl_bytes = al_wrap((al_wrap((al_wrap((n_exps + 1)) * 24)) + (if al_truthy(has_btbl) { al_wrap((al_wrap((n_btbl + 1)) * 24)) } else { 0 })));
                                    let d5 = al_wrap((d4a + exp_tbl_bytes));
                                    let d5a = al_wrap((d5 + xal_align_pad(d5, 8)));
                                    let need_prof = (!al_truthy(sv5b.get("xa_prof_table")));
                                    let sv5c = if al_truthy(need_prof) {
                                        map_put(sv5b, "xa_prof_table", al_wrap((datavaddr + d5a)))
                                    } else {
                                        sv5b
                                    };
                                    let datasz = (if al_truthy(need_prof) { al_wrap((d5a + 8)) } else { d5a });
                                    let bsspad = xal_align_pad(datasz, 8);
                                    let sym_va0 = map_put(sv5c, "xa_bss_base", al_wrap((datavaddr + al_wrap((datasz + bsspad)))));
                                    let dmemsz = al_wrap((datasz + al_wrap((bsspad + bss_size))));
                                    let start_va = sym_va0.get("_start");
                                    if start_va.is_none() {
                                        (None, "Missing entry symbol '_start'")
                                    } else {
                                        let (vas_map0, mm1, mr1, miss_iobjs) = xal_resolve_all_objs(iobjs, sym_va0);
                                        let (mm1e0, mr1e0) = if al_truthy(has_ext) {
    xal_collect_ext_exp_all(iobjs, cva_map, sym_va0, mm1, mr1)
} else {
    (mm1, mr1)
};
                                        let (mm1e, mr1e) = if al_truthy(has_bt_ext) {
    xal_collect_ext_btbl_all(iobjs, cva_map, sym_va0, mm1e0, mr1e0)
} else {
    (mm1e0, mr1e0)
};
                                        let need_lazy = (if (!mr1e.is_none()) { xal_has_xclo_sym(mr1e) } else { None });
                                        let sym_va = if al_truthy(need_lazy) {
                                            xal_resolve_lazy_xclo(iobjs, cva_map, mm1e, sym_va0)
                                        } else {
                                            sym_va0
                                        };
                                        let (vas_map, mm2, mr2) = if al_truthy(need_lazy) {
    xal_reresolve_missed_objs(miss_iobjs, sym_va, vas_map0, HashMap::new(), None)
} else {
    (vas_map0, mm1, mr1)
};
                                        let (mm3, mr3) = xal_check_sym_list(init_syms, sym_va, mm2, mr2);
                                        let (pub_exp_bytes, mm4a, mr4a) = if al_truthy(fast_exp_bytes) {
    (fast_exp_bytes, mm3, mr3)
} else {
    xal_build_exps_slow(iobjs, vec![cva_map, dups, has_btbl], sym_va, mm3, mr3)
};
                                        let (bt_bytes, _mm4, mr4) = (if (!al_truthy(has_btbl)) { ("", mm4a, mr4a) } else { (if al_truthy(fast_bt_bytes) { (fast_bt_bytes, mm4a, mr4a) } else { xal_build_btbl_slow(iobjs, vec![cva_map, toffs_map, is_a64, obj_vlists], sym_va, mm4a, mr4a) }) });
                                        if al_truthy(mr4) {
                                            (None, xal_format_missing(reverse(mr4)))
                                        } else {
                                            let elf_tables = cons(pub_exp_bytes, bt_bytes);
                                            let pjobs = xal_build_patch_jobs(iobjs, toffs_map, gva_map, mva_map, cva_map, vas_map, workers, a64_cfg, None);
                                            let (pmap, perr) = xal_run_patch_jobs(pjobs, workers);
                                            if al_truthy(perr) {
                                                (None, perr)
                                            } else {
                                                xal_link_emit_elf64(vec![
                                                    start_va,
                                                    codeend,
                                                    dataoff,
                                                    datavaddr,
                                                    datasz,
                                                    dmemsz,
                                                    iobjs,
                                                    toffs_map,
                                                    pmap,
                                                    init_off,
                                                    init_syms,
                                                    sym_va,
                                                    rt_iobjs,
                                                    nonrt_iobjs,
                                                    elf_tables,
                                                    n_exps,
                                                    need_prof,
                                                    objs,
                                                    bss_size,
                                                    out_elf,
                                                    is_a64,
                                                    obj_vlists,
                                                    init_vmap,
                                                    init_vlist,
                                                    veneer_thresh,
                                                    stage_info
                                                ])
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Link XaoObjects into an ELF64 executable (verify arch/!unique/caps, Pass 1 layout, lazy xclo, Pass 2 parallel patch, emit).
// !caps: (!fs !exec !actors !try)
pub fn xal_link_xao_objects_with_thresh(objs: Val, out_elf: Val, bss_size: Val, workers: Val, veneer_thresh: Val) -> Val {
    xal_link_xao_objects_with_thresh_staged(objs, out_elf, bss_size, workers, veneer_thresh, None)
}

/// Link XaoObjects into an ELF64 executable using the default 128 MiB AArch64 veneer threshold and optional preflight staging.
// !caps: (!fs !exec !actors !try)
pub fn xal_link_xao_objects_staged(objs: Val, out_elf: Val, bss_size: Val, workers: Val, stage_info: Val) -> Val {
    xal_link_xao_objects_with_thresh_staged(objs, out_elf, bss_size, workers, 134217728, stage_info)
}

/// Link XaoObjects into an ELF64 executable using the default 128 MiB AArch64 veneer threshold.
// !caps: (!fs !exec !actors !try)
pub fn xal_link_xao_objects(objs: XalVecList, out_elf: String, bss_size: i64, workers: i64) -> Val {
    xal_link_xao_objects_with_thresh_staged(objs, out_elf, bss_size, workers, 134217728, None)
}

/// Concatenate ELF64 headers, patched .text, synthesized xa_init_program, .data segments, and atomically publish the binary.
// !caps: (!fs !exec !try)
pub fn xal_link_emit_elf64(st: Vec<Val>) -> Val {
    let start_va = al_at(st, 0);
    let codeend = al_at(st, 1);
    let dataoff = al_at(st, 2);
    let datavaddr = al_at(st, 3);
    let datasz = al_at(st, 4);
    let dmemsz = al_at(st, 5);
    let iobjs = al_at(st, 6);
    let toffs_map = al_at(st, 7);
    let pmap = al_at(st, 8);
    let init_off = al_at(st, 9);
    let init_syms = al_at(st, 10);
    let sym_va = al_at(st, 11);
    let rt_iobjs = al_at(st, 12);
    let nonrt_iobjs = al_at(st, 13);
    let tables = al_at(st, 14);
    let n_exps = al_at(st, 15);
    let need_prof = al_at(st, 16);
    let objs = al_at(st, 17);
    let bss_size = al_at(st, 18);
    let out_elf = al_at(st, 19);
    let is_a64 = al_at(st, 20);
    let obj_vlists = al_at(st, 21);
    let init_vmap = al_at(st, 22);
    let init_vlist = al_at(st, 23);
    let veneer_thresh = al_at(st, 24);
    let stage_info = (if (st.len() > 25) { al_at(st, 25) } else { None });
    let palign = (if al_truthy(is_a64) { 65536 } else { 4096 });
    let ehdr = xal_pack_ehdr_arch(start_va, is_a64);
    let pht = xal_pack_phdr_align(5, 0, 4194304, codeend, codeend, palign);
    let phd = xal_pack_phdr_align(6, dataoff, datavaddr, datasz, dmemsz, palign);
    let ch0 = vec![phd, pht, ehdr];
    let (toff1, ch1) = xal_emit_texts_patched(iobjs, toffs_map, 176, pmap, is_a64, obj_vlists, ch0);
    let ipad = al_wrap((init_off - toff1));
    let ch2 = if (ipad > 0) {
        cons((if al_truthy(is_a64) { xal_a64_nops(ipad) } else { xal_nops(ipad) }), ch1)
    } else {
        ch1
    };
    let ch3 = if al_truthy(is_a64) {
        cons(
            bytes_u32(2835382271),
            cons(bytes_u32(3506455551), cons(bytes_u32(2432697341), cons(bytes_u32(2847898621), ch2)))
        )
    } else {
        cons(xal_bytes_of(vec![85, 72, 137, 229, 106, 0, 106, 0]), ch2)
    };
    let (toff2a, ch4a, err_i) = if al_truthy(is_a64) {
    xal_emit_init_calls_a64(init_syms, al_wrap((init_off + 16)), sym_va, init_vmap, veneer_thresh, ch3)
} else {
    xal_emit_init_calls(init_syms, al_wrap((init_off + 8)), sym_va, ch3)
};
    if al_truthy(err_i) {
        (None, err_i)
    } else {
        let (toff2, ch4) = if (al_truthy(is_a64) && al_truthy(init_vlist)) {
    xal_emit_a64_veneers(init_vlist, toff2a, ch4a)
} else {
    (toff2a, ch4a)
};
        let ppad = al_wrap((dataoff - toff2));
        let ch5 = (if (ppad > 0) { cons(xal_zeros(ppad), ch4) } else { ch4 });
        let (dl1, ch6) = xal_emit_cdatas_patched(rt_iobjs, 0, pmap, ch5);
        let gp0 = xal_align_pad(dl1, 8);
        let ch6a = (if (gp0 > 0) { cons(xal_zeros(gp0), ch6) } else { ch6 });
        let (dl2, ch7) = xal_emit_gmdatas(iobjs, 4, 8, al_wrap((dl1 + gp0)), ch6a);
        let mp0 = xal_align_pad(dl2, 8);
        let ch7a = (if (mp0 > 0) { cons(xal_zeros(mp0), ch7) } else { ch7 });
        let (dl3, ch8) = xal_emit_gmdatas(iobjs, 5, 9, al_wrap((dl2 + mp0)), ch7a);
        let np0 = xal_align_pad(dl3, 8);
        let ch8a = (if (np0 > 0) { cons(xal_zeros(np0), ch8) } else { ch8 });
        let (dl4, ch9) = xal_emit_cdatas_patched(nonrt_iobjs, al_wrap((dl3 + np0)), pmap, ch8a);
        let ep0 = xal_align_pad(dl4, 8);
        let ch9a = (if (ep0 > 0) { cons(xal_zeros(ep0), ch9) } else { ch9 });
        let ch10 = cons(tail(tables), cons(head(tables), ch9a));
        let dl5 = al_wrap((dl4 + al_wrap((ep0 + al_wrap((head(tables).len() + tail(tables).len()))))));
        let pp1 = xal_align_pad(dl5, 8);
        let ch10a = (if (pp1 > 0) { cons(xal_zeros(pp1), ch10) } else { ch10 });
        let ch11 = (if al_truthy(need_prof) { cons(bytes_u64(0), ch10a) } else { ch10a });
        let elf_bytes = bytes_concat(reverse(ch11));
        let n_rel32 = al_wrap((xal_count_rels_loop(objs, 11, 0) + xal_list_len(init_syms)));
        let n_rel64 = al_wrap((xal_count_rels_loop(objs, 12, 0) + al_wrap((n_exps * 2))));
        if (!(elf_bytes.len() == al_wrap((dataoff + datasz)))) {
            (None, "Internal ELF64 size mismatch")
        } else if al_truthy(xal_publish_elf_with_stage(elf_bytes, out_elf, stage_info)) {
            (vec![
                out_elf,
                elf_bytes.len(),
                al_wrap((codeend - 176)),
                datasz,
                bss_size,
                sym_va.len(),
                n_exps,
                n_rel32,
                n_rel64
            ], None)
        } else {
            (None, concat("Failed to write ELF64 atomically to ", out_elf))
        }
    }
}

/// Send one initial job to each spawned actor worker and return remaining queued jobs plus active count.
// !caps: !actors
pub fn xal_dispatch_init<A>(pids: Vec<Pid>, jobs: Vec<A>, pending: i64) -> Val {
    if (pids.is_none() || jobs.is_none()) {
        (jobs, pending)
    } else {
        send(head(pids), head(jobs));
        xal_dispatch_init(tail(pids), tail(jobs), al_wrap((pending + 1)))
    }
}

/// 8a. Parallel Source Content Hashing (keeps 3.5MB+ source strings OFF main thread GC heap!)
/// Read a source file under xa-try, returning nil on I/O error.
// !caps: (!fs-ro !try)
pub fn xal_read_input(path: String) -> Val {
    let result = xa_try(
        (|| {
            read_file(path)
        })
    );
    if al_eq(al_at(result, 0), sym("ok")) {
        al_at(result, 1)
    } else {
        None
    }
}

/// Stat and read a non-directory file without !try for worker actor contexts.
// !caps: !fs-ro
pub fn xal_read_input_notry(path: String) -> Val {
    let st = sys_stat(path);
    if (st.is_none() || al_truthy(nth(3, st))) {
        None
    } else {
        read_file(path)
    }
}

/// Stat, read, and SHA-256 hash a worker's assigned batch of source files off the main heap.
// !caps: (!fs-ro !try)
pub fn xal_hash_batch_loop(items: Vec<XalIntStrPair>, acc: XalVecList) -> Vec<Val> {
    if items.is_none() {
        vec![sym("ok"), reverse(acc)]
    } else {
        let it = head(items);
        let idx = head(it);
        let p = tail(it);
        let st = xal_stat_quiet(p);
        if st.is_none() {
            vec![sym("err"), concat("Source file not found or inaccessible: ", p)]
        } else {
            let sz = head(st);
            let mt = head(tail(st));
            let src = xal_read_input(p);
            if src.is_none() {
                vec![sym("err"), concat("Cannot read source file: ", p)]
            } else {
                xal_hash_batch_loop(tail(items), cons(vec![idx, p, sz, mt, xal_hash16(src)], acc))
            }
        }
    }
}

/// Actor worker entrypoint that hashes a batch of source files and replies to the coordinator.
// !caps: (!fs-ro !actors !try)
pub fn xal_hash_worker_fn(parent: Pid, batch: Vec<XalIntStrPair>) -> Val {
    send(parent, xal_hash_batch_loop(batch, None))
}

/// Prepend an item into bucket bi of a round-robin worker batch vector.
pub fn xal_bucket_add<A>(bvec: Vec<Vec<A>>, bi: i64, item: A) -> Vec<Vec<A>> {
    map_put(bvec, bi, cons(item, al_at(bvec, bi)))
}

/// Partition manifest paths round-robin across nw worker buckets for parallel content hashing.
pub fn xal_split_batches_loop(paths: XalStrList, idx: i64, nw: i64, bvec: Vec<Vec<XalIntStrPair>>) -> Vec<Vec<XalIntStrPair>> {
    if paths.is_none() {
        bvec
    } else {
        let bi = al_mod(idx, nw);
        xal_split_batches_loop(tail(paths), al_wrap((idx + 1)), nw, xal_bucket_add(bvec, bi, cons(idx, head(paths))))
    }
}

/// Allocate a vector of n nil slots to hold worker job buckets.
pub fn xal_make_nil_vec_loop(n: i64, acc: Vec<Vec<XalIntStrPair>>) -> Vec<Vec<XalIntStrPair>> {
    if (n <= 0) {
        apply(vec, acc)
    } else {
        xal_make_nil_vec_loop(al_wrap((n - 1)), cons(None, acc))
    }
}

/// Spawn one content-hashing actor per populated bucket.
// !caps: (!fs-ro !actors !try)
pub fn xal_spawn_hash_batches(bvec: Vec<Vec<XalIntStrPair>>, i: i64, nw: i64, parent: Pid) -> Val {
    if (i >= nw) {
        None
    } else {
        spawn(xal_hash_worker_fn, vec![parent, reverse(al_at(bvec, i))]);
        xal_spawn_hash_batches(bvec, al_wrap((i + 1)), nw, parent)
    }
}

/// Merge a worker's returned (idx, path, size, mtime, hash16) records into the index map.
pub fn xal_insert_hash_batch(ents: XalVecList, hmap: XalIdxVecMap) -> XalIdxVecMap {
    if ents.is_none() {
        hmap
    } else {
        let e = head(ents);
        xal_insert_hash_batch(tail(ents), map_put(hmap, al_at(e, 0), e))
    }
}

/// Collect results from all spawned hashing workers, preserving the first I/O error if any.
// !caps: !actors
pub fn xal_recv_hash_batches(rem: i64, hmap: XalIdxVecMap, first_err: Val) -> Val {
    if (rem <= 0) {
        (hmap, first_err)
    } else {
        let res = {
            let __xar_msg = recv(); // recv-match
            if (is_vec(__xar_msg) && __xar_msg.len() == 2 && (__xar_msg[0] == sym("err"))) {
                let msg = __xar_msg[1];
                cons(None, msg)
            } else if (is_vec(__xar_msg) && __xar_msg.len() == 2 && (__xar_msg[0] == sym("ok"))) {
                let items = __xar_msg[1];
                cons(true, items)
            } else {
                None
            }
        };
        if al_truthy(head(res)) {
            xal_recv_hash_batches(al_wrap((rem - 1)), xal_insert_hash_batch(tail(res), hmap), first_err)
        } else {
            xal_recv_hash_batches(al_wrap((rem - 1)), hmap, (if al_truthy(first_err) { first_err } else { tail(res) }))
        }
    }
}

/// Reconstruct the manifest-ordered fstats list from the index-keyed hash result map.
pub fn xal_collect_ordered_fstats(hmap: XalIdxVecMap, i: i64, n: i64, acc: XalVecList) -> XalVecList {
    if (i >= n) {
        reverse(acc)
    } else {
        xal_collect_ordered_fstats(hmap, al_wrap((i + 1)), n, cons(hmap.get(i), acc))
    }
}

/// Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total.
// !caps: (!fs-ro !try)
pub fn xal_hash_seq_fstats_srcs(paths: XalStrList, idx: i64, acc: XalVecList, src_map: Val, tot_sz: i64) -> Val {
    if paths.is_none() {
        (reverse(acc), src_map, None)
    } else {
        let p = head(paths);
        let st = xal_stat_quiet(p);
        if st.is_none() {
            (None, None, concat("Source file not found or inaccessible: ", p))
        } else {
            let sz = head(st);
            let mt = head(tail(st));
            let src = xal_read_input(p);
            if src.is_none() {
                (None, None, concat("Cannot read source file: ", p))
            } else {
                let ntot = al_wrap((tot_sz + src.len()));
                let nsmap = (if ((!src_map.is_none()) && (ntot <= 4194304)) { map_put(src_map, idx, src) } else { None });
                xal_hash_seq_fstats_srcs(tail(paths), al_wrap((idx + 1)), cons(vec![idx, p, sz, mt, xal_hash16(src)], acc), nsmap, ntot)
            }
        }
    }
}

/// Stat, read, and SHA-256 hash manifest source files sequentially when workers <= 1 or < 16 files.
// !caps: (!fs-ro !try)
pub fn xal_hash_seq_fstats(paths: XalStrList, idx: i64, acc: XalVecList) -> Val {
    let (fstats, _sm, err) = xal_hash_seq_fstats_srcs(paths, idx, acc, None, 0);
    (fstats, err)
}

/// Estimate source work without reading bytes; an inconclusive stat keeps the existing parallel path.
// local
// !caps: (!fs-ro !try)
fn xal_source_work_at_least_p(paths: XalStrList, remaining: i64) -> bool {
    if paths.is_none() {
        None
    } else {
        let st = xal_stat_quiet(head(paths));
        if (st.is_none() || (head(st) >= remaining)) {
            true
        } else {
            xal_source_work_at_least_p(tail(paths), al_wrap((remaining - head(st))))
        }
    }
}

/// Keep low-volume sources in RAM to avoid reading and hashing them again after a plan miss.
// !caps: (!fs-ro !actors !try)
pub fn xal_hash_all_sources_with_srcs(paths: XalStrList, workers: i64) -> Val {
    let n = xal_list_len(paths);
    if ((workers <= 1) ||
        (n < 16) ||
        ((n <= 64) && (!(al_truthy(xal_source_work_at_least_p(paths, 1048576)))))) {
        xal_hash_seq_fstats_srcs(paths, 0, None, HashMap::new(), 0)
    } else {
        let nw = xal_min2(workers, n);
        let bvec = xal_split_batches_loop(paths, 0, nw, xal_make_nil_vec_loop(nw, None));
        xal_spawn_hash_batches(bvec, 0, nw, self_());
        let (hmap, err) = xal_recv_hash_batches(nw, HashMap::new(), None);
        if al_truthy(err) {
            (None, None, err)
        } else {
            (xal_collect_ordered_fstats(hmap, 0, n, None), None, None)
        }
    }
}

/// Content-hash all manifest source files (in parallel via actors for >= 16 files) to drive plan and sig caching.
// !caps: (!fs-ro !actors !try)
pub fn xal_hash_all_sources(paths: Val, workers: Val) -> Val {
    let (fstats, _sm, err) = xal_hash_all_sources_with_srcs(paths, workers);
    (fstats, err)
}

/// 8a2. Parallel Signature Scanning (workers read their own file path, zero main-heap src garbage!)
/// Re-read a source file under xa-try and verify its SHA-256 still matches the pre-hashed expected digest (TOCTOU guard).
// !caps: (!fs-ro !try)
pub fn xal_read_matching_source(path: String, expected: String) -> Val {
    let source = xal_read_input(path);
    if (al_truthy(source) && (xal_hash16(source) == expected)) {
        source
    } else {
        None
    }
}

/// Re-read a source file without !try and verify its SHA-256 matches the expected digest (TOCTOU guard).
// !caps: !fs-ro
pub fn xal_read_matching_source_notry(path: String, expected: String) -> Val {
    let source = xal_read_input_notry(path);
    if (al_truthy(source) && (xal_hash16(source) == expected)) {
        source
    } else {
        None
    }
}

/// Verify a job's source file has not changed (or reuse pre-verified src-map entry) and run the signature scanner.
// !caps: (!fs-ro !try)
pub fn xal_scan_matching_source_with(job: Val, src_map: Val) -> Val {
    let cached = (if al_truthy(src_map) { src_map.get(al_at(job, 0)) } else { None });
    let source = if al_truthy(cached) {
        cached
    } else {
        xal_read_matching_source(al_at(job, 1), al_at(job, 4))
    };
    if source.is_none() {
        None
    } else {
        xal_scan_summary(source, al_at(job, 2), al_at(job, 3), al_at(job, 4))
    }
}

/// Verify a job's source file has not changed and run the signature scanner to build its XSG8 summary.
// !caps: (!fs-ro !try)
pub fn xal_scan_matching_source(job: Vec<Val>) -> Val {
    xal_scan_matching_source_with(job, None)
}

/// Actor worker loop receiving signature-scan jobs and replying with scanned summaries until nil shutdown.
// !caps: (!fs-ro !actors !try)
pub fn xal_scan_worker_loop(parent: Pid) -> Val {
    let cont = {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            None => {
                None
            }
            job => {
                send(parent, vec![sym("ok"), self_(), al_at(job, 0), xal_scan_matching_source(job)]);
                true
            }
        }
    };
    if al_truthy(cont) {
        xal_scan_worker_loop(parent)
    } else {
        None
    }
}

/// Coordinator loop feeding signature-scan misses to workers and collecting indexed scan results.
// !caps: !actors
pub fn xal_scan_pool_loop(rem_jobs: XalVecList, pending: i64, res_map: HashMap<i64, Val>) -> HashMap<i64, Val> {
    if (pending <= 0) {
        res_map
    } else {
        let msg = {
            let __xar_msg = recv(); // recv-match
            if (is_vec(__xar_msg) && __xar_msg.len() == 4 && (__xar_msg[0] == sym("ok"))) {
                let wpid = __xar_msg[1];
                let idx = __xar_msg[2];
                let sum_2 = __xar_msg[3];
                vec![wpid, idx, sum_2]
            } else {
                None
            }
        };
        let wpid = al_at(msg, 0);
        let idx = al_at(msg, 1);
        let sum_2 = al_at(msg, 2);
        let nmap = map_put(res_map, idx, sum_2);
        if rem_jobs.is_none() {
            send(wpid, None);
            xal_scan_pool_loop(None, al_wrap((pending - 1)), nmap)
        } else {
            send(wpid, head(rem_jobs));
            xal_scan_pool_loop(tail(rem_jobs), pending, nmap)
        }
    }
}

/// Scan signature-cache misses sequentially, reusing in-memory src-map entries when available.
// !caps: (!fs-ro !try)
pub fn xal_run_scan_seq_with(misses: XalVecList, src_map: Val, acc: HashMap<i64, Val>) -> HashMap<i64, Val> {
    if misses.is_none() {
        acc
    } else {
        let job = head(misses);
        let sum_2 = xal_scan_matching_source_with(job, src_map);
        xal_run_scan_seq_with(tail(misses), src_map, map_put(acc, al_at(job, 0), sum_2))
    }
}

/// Scan signature-cache misses sequentially when workers <= 1 or only one miss exists.
// !caps: (!fs-ro !try)
pub fn xal_run_scan_seq(misses: Val, acc: Val) -> Val {
    xal_run_scan_seq_with(misses, None, acc)
}

/// Spawn n actor workers for parallel Lisp signature scanning.
// !caps: (!fs-ro !actors !try)
pub fn xal_spawn_scan_workers(parent: Pid, n: i64, acc: Vec<Pid>) -> Vec<Pid> {
    if (n <= 0) {
        acc
    } else {
        xal_spawn_scan_workers(parent, al_wrap((n - 1)), cons(spawn(xal_scan_worker_loop, vec![parent]), acc))
    }
}

/// Scan all signature-cache misses sequentially (when src-map is available or small) or via an LPT-sorted actor pool.
// !caps: (!fs-ro !actors !try)
pub fn xal_run_scan_misses_with(misses: XalVecList, workers: i64, src_map: Val) -> HashMap<i64, Val> {
    if misses.is_none() {
        HashMap::new()
    } else if ((!src_map.is_none()) || (workers <= 1) || tail(misses).is_none()) {
        xal_run_scan_seq_with(misses, src_map, HashMap::new())
    } else {
        let sorted = xal_sort_vdesc(misses, 2);
        let nw = xal_min2(workers, xal_list_len(sorted));
        let pids = xal_spawn_scan_workers(self_(), nw, None);
        let (rem, pend) = xal_dispatch_init(pids, sorted, 0);
        xal_scan_pool_loop(rem, pend, HashMap::new())
    }
}

/// Scan all signature-cache misses either sequentially or via an LPT-sorted actor pool.
// !caps: (!fs-ro !actors !try)
pub fn xal_run_scan_misses(misses: Val, workers: Val) -> Val {
    xal_run_scan_misses_with(misses, workers, None)
}

/// 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
/// Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
pub fn xal_tail_str(s: String, maxn: i64) -> String {
    let n = s.len();
    if (n <= maxn) {
        s
    } else {
        (&s[al_wrap((n - maxn))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Map an XAO1 text compiler entrypoint name to its direct binary XAO7 counterpart.
pub fn xal_xao6_entry_name(fn_: String) -> Val {
    if (fn_ == "xa-compile-xao-a64") {
        "xa-compile-xao7-a64"
    } else if (fn_ == "xa-compile-xao-air-x64") {
        "xa-compile-xao7-air-x64"
    } else if (fn_ == "xa-compile-stdlib-xao-a64") {
        "xa-compile-stdlib-xao7-a64"
    } else if (fn_ == "xa-compile-stdlib-xao-air-x64") {
        "xa-compile-stdlib-xao7-air-x64"
    } else if (fn_ == "xa-compile-rt-xao-a64") {
        "xa-compile-rt-xao7-a64"
    } else if (fn_ == "xa-compile-rt-xao-air-x64") {
        "xa-compile-rt-xao7-air-x64"
    } else {
        None
    }
}

/// Return whether a compiler argv token consumes the following argument as its value.
// local
fn xal_xao6_val_flag_p(a: String) -> bool {
    (
        (a == "--arg") ||
        (
            (a == "--args") ||
            (
                (a == "--int-arg") ||
                (
                    (a == "--file-arg") ||
                    (
                        (a == "--file-arg2") ||
                        (
                            (a == "--aln-file-arg") ||
                            (
                                (a == "--aln-manifest") ||
                                (
                                    (a == "--out") ||
                                    (
                                        (a == "--out-elf") ||
                                        (
                                            (a == "--out-elf-hex") ||
                                            (
                                                (a == "--out-elf-raw") ||
                                                (
                                                    (a == "--jit-aln") ||
                                                    ((a == "--gc-size") || ((a == "--gc-thresh") || ((a == "-s") || (a == "--bench"))))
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

/// Scan compiler argv tokens after argv[0] for `--call <fn>` and rewrite `<fn>` to its direct XAO7 entrypoint.
// local
fn xal_xao6_cmd_loop(args: XalStrList, rev_pfx: XalStrList) -> XalStrList {
    if args.is_none() {
        None
    } else {
        let a = head(args);
        let rest = tail(args);
        if (a == "--") {
            None
        } else if ((a == "--call") && pairp(rest)) {
            let x6 = xal_xao6_entry_name(head(rest));
            if al_truthy(x6) {
                append(reverse(rev_pfx), cons("--call", cons(x6, tail(rest))))
            } else {
                None
            }
        } else if (al_truthy(xal_xao6_val_flag_p(a)) && pairp(rest)) {
            xal_xao6_cmd_loop(tail(rest), cons(head(rest), cons(a, rev_pfx)))
        } else {
            xal_xao6_cmd_loop(rest, cons(a, rev_pfx))
        }
    }
}

/// Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available.
pub fn xal_xao6_cmd(cmd: XalStrList) -> XalStrList {
    if pairp(cmd).is_none() {
        None
    } else {
        let tail_2 = xal_xao6_cmd_loop(tail(cmd), None);
        if al_truthy(tail_2) {
            cons(head(cmd), tail_2)
        } else {
            None
        }
    }
}

/// Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints.
pub fn xal_xao6_missing_err_p(out_s: String, err_s: String) -> bool {
    (
        (string_find(err_s, "Unknown exported function", 0) >= 0) ||
        (
            (string_find(out_s, "Unknown exported function", 0) >= 0) ||
            (
                (string_find(err_s, "Unknown --call function", 0) >= 0) ||
                (string_find(out_s, "Unknown --call function", 0) >= 0)
            )
        )
    )
}

/// Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1.
// !caps: (!io !fs !exec)
pub fn xal_compile_one_xao_exec(cmd: XalStrList, tmp_xao1: String) -> Val {
    let x6_cmd = xal_xao6_cmd(cmd);
    if x6_cmd.is_none() {
        sys_exec(append(cmd, vec!["--raw", "--out", tmp_xao1]), "")
    } else {
        let r6 = sys_exec(append(x6_cmd, vec!["--raw", "--out", tmp_xao1]), "");
        let rc6 = head(r6);
        if (rc6 == 0) {
            r6
        } else if al_truthy(xal_xao6_missing_err_p(head(tail(r6)), nth(2, r6))) {
            sys_unlink(tmp_xao1);
            sys_exec(append(cmd, vec!["--raw", "--out", tmp_xao1]), "")
        } else {
            r6
        }
    }
}

/// Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2.
// !caps: (!io !fs !exec)
pub fn xal_compile_one_xao_nt(cmd: XalStrList, out_xao2: String, label: String, cache_dir: String, tag: String, key: String, ts: String) -> Val {
    let tmp_xao1 = xal_path_join(cache_dir, concat(".tmp_x1_", tag, "_", ts, ".xao"));
    let res = xal_compile_one_xao_exec(cmd, tmp_xao1);
    let rc = head(res);
    let out_s = head(tail(res));
    let err_s = nth(2, res);
    if (!(rc == 0)) {
        sys_unlink(tmp_xao1);
        bytes_concat(
            vec![
                "Compiler failed for ",
                label,
                " (rc=",
                rc.to_string(),
                "):\nstdout: ",
                xal_tail_str(out_s, 800),
                "\nstderr: ",
                xal_tail_str(err_s, 800)
            ]
        )
    } else {
        let st = sys_stat(tmp_xao1);
        if (st.is_none() || (head(st) <= 0)) {
            sys_unlink(tmp_xao1);
            concat("Compiler produced empty .xao for ", label)
        } else {
            let raw = read_file(tmp_xao1);
            if ((raw.len() >= 92) && al_truthy(string_eq_at(raw, 0, "XAO7"))) {
                xal_decode_xao2(raw);
                if (al_truthy(sys_rename(tmp_xao1, out_xao2)) &&
                    al_truthy(xal_atomic_write_ts(hmac_sha256(key, xal_mac_msg(out_xao2, raw)), xal_mac_path(out_xao2), 384, concat(tag, "m"), ts))) {
                    None
                } else {
                    sys_unlink(tmp_xao1);
                    concat("Failed writing XAO2 for ", label)
                }
            } else {
                sys_unlink(tmp_xao1);
                let (obj, perr) = xal_parse_xao1(raw);
                if al_truthy(perr) {
                    concat("Failed parsing XAO1 for ", label, ": ", perr)
                } else {
                    let x2 = xal_encode_xao2(obj);
                    if al_truthy(xal_atomic_write_auth_ts(key, x2, out_xao2, 420, tag, ts)) {
                        None
                    } else {
                        concat("Failed writing XAO2 for ", label)
                    }
                }
            }
        }
    }
}

/// Compile one XAO object with a fresh nanosecond timestamp tag.
// !caps: (!io !fs !exec)
pub fn xal_compile_one_xao(cmd: XalStrList, out_xao2: String, label: String, cache_dir: String, tag: String, key: String) -> Val {
    xal_compile_one_xao_nt(cmd, out_xao2, label, cache_dir, tag, key, sys_time_ns().to_string())
}

/// Compile job vec (7 slots): #(kind arg1 arg2 arg3 arg4 out-xao2 sort-size)
/// Execute an 'iface' job: TOCTOU-verify source, run xa-xao-iface (or, when slot 3 carries phase-2 sibling
/// `(xif-meta ...)` items, xa-xao-iface-with), and atomically write an HMAC-signed .xif file.
// !caps: (!io !fs !exec)
pub fn xal_exec_iface_job_nt(job: Vec<Val>, ts: String) -> Val {
    let comp = al_at(job, 1);
    let src_path = al_at(job, 2);
    let items = al_at(job, 3);
    let meta = al_at(job, 4);
    let out = al_at(job, 5);
    let cdir = al_at(meta, 0);
    let idx = al_at(meta, 1);
    let orig_path = al_vec_get_or(meta, 3, src_path);
    let source = xal_read_matching_source_notry(src_path, al_at(meta, 2));
    let suffix = concat("i", idx.to_string(), "_", ts, ".aln");
    let src_tmp = xal_path_join(cdir, concat(".tmp_isrc_", suffix));
    let itm_tmp = xal_path_join(cdir, concat(".tmp_iitm_", suffix));
    let out_tmp = xal_path_join(cdir, concat(".tmp_xif_", suffix));
    if source.is_none() {
        concat("Source changed during XAO build: ", orig_path)
    } else {
        bytes_write_file(source, src_tmp, 420);
        if al_truthy(items) {
            bytes_write_file(items, itm_tmp, 420);
        }
        let argv = if al_truthy(items) {
            vec![
                comp,
                "--call",
                "xa-xao-iface-with",
                "--aln-file-arg",
                src_tmp,
                "--aln-file-arg",
                itm_tmp,
                "--raw",
                "--out",
                out_tmp
            ]
        } else {
            vec![comp, "--call", "xa-xao-iface", "--aln-file-arg", src_tmp, "--raw", "--out", out_tmp]
        };
        let res = sys_exec(argv, "");
        let rc = head(res);
        sys_unlink(src_tmp);
        if al_truthy(items) {
            sys_unlink(itm_tmp);
        }
        if (!(rc == 0)) {
            sys_unlink(out_tmp);
            bytes_concat(
                vec![
                    "Compiler failed for ",
                    orig_path,
                    " (interface, rc=",
                    rc.to_string(),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            )
        } else {
            let st = sys_stat(out_tmp);
            if (st.is_none() || (head(st) <= 0)) {
                sys_unlink(out_tmp);
                concat("Compiler produced empty interface for ", orig_path)
            } else {
                let txt = read_file(out_tmp);
                sys_unlink(out_tmp);
                let (_rec, perr) = xal_xif_parse(txt);
                if al_truthy(perr) {
                    concat("Compiler produced malformed interface for ", orig_path, ": ", perr)
                } else if al_truthy(xal_atomic_write_auth_ts(al_at(job, 7), txt, out, 420, concat("xif", idx.to_string()), ts)) {
                    None
                } else {
                    concat("Failed writing interface for ", orig_path)
                }
            }
        }
    }
}

/// Execute an 'mexp' job: verify source and HMAC-authenticated macro prelude, run xa-xao-expand-unit, and cache .xme.
// !caps: (!io !fs !exec)
pub fn xal_exec_mexp_job_nt(job: Vec<Val>, ts: String) -> Val {
    let comp = al_at(job, 1);
    let src_path = al_at(job, 2);
    let pre_path = al_at(job, 3);
    let meta = al_at(job, 4);
    let out = al_at(job, 5);
    let secret = al_at(job, 7);
    let cdir = al_at(meta, 0);
    let idx = al_at(meta, 1);
    let src_h16 = al_at(meta, 2);
    let src_sha = al_at(meta, 3);
    let pre_sha = al_at(meta, 4);
    let comp_key = al_at(meta, 5);
    let source = xal_read_matching_source_notry(src_path, src_h16);
    let pre_src = xal_read_authentic_notry(secret, pre_path);
    let suffix = concat("m", idx.to_string(), "_", ts, ".aln");
    let src_tmp = xal_path_join(cdir, concat(".tmp_msrc_", suffix));
    let pre_tmp = xal_path_join(cdir, concat(".tmp_mpre_", suffix));
    let out_tmp = xal_path_join(cdir, concat(".tmp_xme_", suffix));
    if (source.is_none() || (!(xal_sha256_hex(source) == src_sha))) {
        concat("Source changed during XAO build: ", src_path)
    } else if (pre_src.is_none() || (!(xal_sha256_multi_hex(vec![comp_key, "xmac2", pre_src]) == pre_sha))) {
        concat("Macro prelude authentication failed: ", pre_path)
    } else {
        bytes_write_file(source, src_tmp, 420);
        bytes_write_file(pre_src, pre_tmp, 420);
        let res = sys_exec(
            vec![
                comp,
                "--call",
                "xa-xao-expand-unit-xme",
                "--aln-file-arg",
                src_tmp,
                "--aln-file-arg",
                pre_tmp,
                "--arg",
                idx.to_string(),
                "--raw",
                "--out",
                out_tmp
            ],
            ""
        );
        let rc = head(res);
        sys_unlink(src_tmp);
        sys_unlink(pre_tmp);
        if (!(rc == 0)) {
            sys_unlink(out_tmp);
            bytes_concat(
                vec![
                    "Compiler failed for ",
                    src_path,
                    " (macro expansion, rc=",
                    rc.to_string(),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            )
        } else {
            let st = sys_stat(out_tmp);
            if (st.is_none() || (head(st) < 0)) {
                sys_unlink(out_tmp);
                concat("Compiler produced no macro expansion output for ", src_path)
            } else {
                let txt = (if (head(st) == 0) { "" } else { read_file(out_tmp) });
                sys_unlink(out_tmp);
                if (xal_parse_xme_meta(txt).is_none() || (!(al_eq(al_at(try_parse_lisp(txt), 0), sym("ok"))))) {
                    concat("Compiler produced malformed macro expansion for ", src_path)
                } else if al_truthy(xal_atomic_write_auth_ts(secret, txt, out, 420, concat("xme", idx.to_string()), ts)) {
                    None
                } else {
                    concat("Failed writing macro expansion for ", src_path)
                }
            }
        }
    }
}

/// Execute a base (_runtime/_stdlib) or user-unit XAO compilation job with TOCTOU-checked temp inputs.
// !caps: (!io !fs !exec)
pub fn xal_exec_compile_job_xao_nt(job: Vec<Val>, ts: String) -> Val {
    let kind = al_at(job, 0);
    let comp = al_at(job, 1);
    let out_xao2 = al_at(job, 5);
    if al_eq(kind, sym("base")) {
        let call_fn = al_at(job, 2);
        let label = al_at(job, 3);
        let cdir = al_at(job, 4);
        xal_compile_one_xao_nt(vec![comp, "--call", call_fn], out_xao2, label, cdir, label, al_at(job, 7), ts)
    } else {
        let src_path = al_at(job, 2);
        let obj_id = al_at(job, 3);
        let meta = al_at(job, 4);
        let stem = al_at(meta, 0);
        let ext_b = al_at(meta, 1);
        let cdir = al_at(meta, 2);
        let idx = al_at(meta, 3);
        let orig_path = al_vec_get_or(meta, 5, src_path);
        let mode_tag = al_vec_get_or(meta, 6, None);
        let tc_mode = al_vec_get_or(meta, 7, "");
        let call_fn = (if (al_eq(mode_tag, true) || (mode_tag == "aarch64-linux")) { "xa-compile-xao-a64" } else { "xa-compile-xao-air-x64" });
        let source = xal_read_matching_source_notry(src_path, al_at(meta, 4));
        let tag = concat("u", idx.to_string());
        let suffix = concat(tag, "_", ts, "_", obj_id, stem, ".aln");
        let ext_tmp = xal_path_join(cdir, concat(".tmp_ext_", suffix));
        let src_tmp = xal_path_join(cdir, concat(".tmp_source_", suffix));
        let tc_argv = (if (tc_mode == "strict") { vec![
            comp,
            "--call",
            call_fn,
            "--strict-types",
            "--aln-file-arg",
            src_tmp,
            "--arg",
            obj_id,
            "--aln-file-arg",
            ext_tmp
        ] } else { (if (tc_mode == "notc") { vec![
            comp,
            "--call",
            call_fn,
            "--no-typecheck",
            "--aln-file-arg",
            src_tmp,
            "--arg",
            obj_id,
            "--aln-file-arg",
            ext_tmp
        ] } else { vec![comp, "--call", call_fn, "--aln-file-arg", src_tmp, "--arg", obj_id, "--aln-file-arg", ext_tmp] }) });
        if source.is_none() {
            concat("Source changed during XAO build: ", orig_path)
        } else {
            bytes_write_file(ext_b, ext_tmp, 420);
            bytes_write_file(source, src_tmp, 420);
            let err = xal_compile_one_xao_nt(tc_argv, out_xao2, concat(stem, " (", orig_path, ")"), cdir, tag, al_at(job, 7), ts);
            sys_unlink(ext_tmp);
            sys_unlink(src_tmp);
            err
        }
    }
}

/// Unlink any leftover temporary data or .mac sidecar files from an aborted atomic cache write.
// !caps: !fs
pub fn xal_cleanup_atomic_tmps(out_path: String, tag: String, ts: String) -> Val {
    let dir = xal_path_dirname(out_path);
    let base = xal_path_basename(out_path);
    let mpath = xal_mac_path(out_path);
    let mdir = xal_path_dirname(mpath);
    let mbase = xal_path_basename(mpath);
    sys_unlink(xal_path_join(dir, concat(".tmp_", tag, "_", ts, "_", base)));
    sys_unlink(xal_path_join(mdir, concat(".tmp_", tag, "m_", ts, "_", mbase)));
    None
}

/// Clean up all temporary input/output/atomic files created by a failed or aborted compile/iface/mexp job.
// !caps: !fs
pub fn xal_cleanup_job_tmps(job: Vec<Val>, ts: String) -> Val {
    let kind = al_at(job, 0);
    let out = al_at(job, 5);
    if al_eq(kind, sym("iface")) {
        let meta = al_at(job, 4);
        let cdir = al_at(meta, 0);
        let idx = al_at(meta, 1);
        let suffix = concat("i", idx.to_string(), "_", ts, ".aln");
        sys_unlink(xal_path_join(cdir, concat(".tmp_isrc_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_iitm_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_xif_", suffix)));
        xal_cleanup_atomic_tmps(out, concat("xif", idx.to_string()), ts)
    } else if al_eq(kind, sym("mexp")) {
        let meta = al_at(job, 4);
        let cdir = al_at(meta, 0);
        let idx = al_at(meta, 1);
        let suffix = concat("m", idx.to_string(), "_", ts, ".aln");
        sys_unlink(xal_path_join(cdir, concat(".tmp_msrc_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_mpre_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_xme_", suffix)));
        xal_cleanup_atomic_tmps(out, concat("xme", idx.to_string()), ts)
    } else if al_eq(kind, sym("base")) {
        let label = al_at(job, 3);
        let cdir = al_at(job, 4);
        sys_unlink(xal_path_join(cdir, concat(".tmp_x1_", label, "_", ts, ".xao")));
        xal_cleanup_atomic_tmps(out, label, ts)
    } else {
        let obj_id = al_at(job, 3);
        let meta = al_at(job, 4);
        let stem = al_at(meta, 0);
        let cdir = al_at(meta, 2);
        let idx = al_at(meta, 3);
        let tag = concat("u", idx.to_string());
        let suffix = concat(tag, "_", ts, "_", obj_id, stem, ".aln");
        sys_unlink(xal_path_join(cdir, concat(".tmp_ext_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_source_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_x1_", tag, "_", ts, ".xao")));
        xal_cleanup_atomic_tmps(out, tag, ts)
    }
}

/// Dispatch a tagged compile job ('iface, 'mexp, 'base, or 'user) without !try.
// !caps: (!io !fs !exec)
pub fn xal_exec_compile_job_nt(job: Vec<Val>, ts: String) -> Val {
    if al_eq(al_at(job, 0), sym("iface")) {
        xal_exec_iface_job_nt(job, ts)
    } else if al_eq(al_at(job, 0), sym("mexp")) {
        xal_exec_mexp_job_nt(job, ts)
    } else {
        xal_exec_compile_job_xao_nt(job, ts)
    }
}

/// Run a compile job under xa-try, cleaning up all temporary files if an exception occurs.
// !caps: (!io !fs !exec !try)
pub fn xal_exec_compile_job(job: Vec<Val>) -> Val {
    let ts = sys_time_ns().to_string();
    let tr = xa_try(
        (|| {
            xal_exec_compile_job_nt(job, ts)
        })
    );
    if al_eq(al_at(tr, 0), sym("ok")) {
        al_at(tr, 1)
    } else {
        xal_cleanup_job_tmps(job, ts);
        al_at(tr, 1)
    }
}

/// Actor worker loop executing compile/iface/mexp jobs under xa-try and reporting ok/err until nil shutdown.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_comp_worker_loop(parent: Pid) -> Val {
    let cont = {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            None => {
                None
            }
            job => {
                let ts = sys_time_ns().to_string();
                let tr = xa_try(
                    (|| {
                        xal_exec_compile_job_nt(job, ts)
                    })
                );
                let err = if al_eq(al_at(tr, 0), sym("ok")) {
                    al_at(tr, 1)
                } else {
                    {
                        xal_cleanup_job_tmps(job, ts);
                        al_at(tr, 1)
                    }
                };
                if al_truthy(err) {
                    send(parent, vec![sym("err"), self_(), err]);
                } else {
                    send(parent, vec![sym("ok"), self_(), None]);
                }
                true
            }
        }
    };
    if al_truthy(cont) {
        xal_comp_worker_loop(parent)
    } else {
        None
    }
}

/// Coordinator loop feeding compile jobs to workers and stopping dispatch on the first error while draining in-flight jobs.
// !caps: !actors
pub fn xal_comp_pool_loop(rem_jobs: XalVecList, pending: i64, first_err: Val) -> Val {
    if (pending <= 0) {
        first_err
    } else {
        let msg = {
            let __xar_msg = recv(); // recv-match
            if (is_vec(__xar_msg) && __xar_msg.len() == 3 && (__xar_msg[0] == sym("err"))) {
                let wpid = __xar_msg[1];
                let err = __xar_msg[2];
                cons(wpid, err)
            } else if (is_vec(__xar_msg) && __xar_msg.len() == 3 && (__xar_msg[0] == sym("ok"))) {
                let wpid = __xar_msg[1];
                let _ok = __xar_msg[2];
                cons(wpid, None)
            } else {
                None
            }
        };
        let wpid = head(msg);
        let nerr = (if (al_truthy(tail(msg)) && first_err.is_none()) { tail(msg) } else { first_err });
        if (rem_jobs.is_none() || al_truthy(nerr)) {
            send(wpid, None);
            xal_comp_pool_loop(rem_jobs, al_wrap((pending - 1)), nerr)
        } else {
            send(wpid, head(rem_jobs));
            xal_comp_pool_loop(tail(rem_jobs), pending, nerr)
        }
    }
}

/// Execute compile jobs sequentially, stopping on the first error.
// !caps: (!io !fs !exec !try)
pub fn xal_run_compile_seq(jobs: XalVecList) -> Val {
    if jobs.is_none() {
        None
    } else {
        let err = xal_exec_compile_job(head(jobs));
        if al_truthy(err) {
            err
        } else {
            xal_run_compile_seq(tail(jobs))
        }
    }
}

/// Spawn n actor workers for parallel XAO/interface/macro-expansion compilation.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_spawn_comp_workers(parent: Pid, n: i64, acc: Vec<Pid>) -> Vec<Pid> {
    if (n <= 0) {
        acc
    } else {
        xal_spawn_comp_workers(parent, al_wrap((n - 1)), cons(spawn(xal_comp_worker_loop, vec![parent]), acc))
    }
}

/// Run compile jobs sequentially or across an LPT-sorted multicore actor pool.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_compile_jobs(jobs: XalVecList, workers: i64) -> Val {
    if jobs.is_none() {
        None
    } else if ((workers <= 1) || tail(jobs).is_none()) {
        xal_run_compile_seq(jobs)
    } else {
        let sorted = xal_sort_vdesc(jobs, 6);
        let nw = xal_min2(workers, xal_list_len(sorted));
        let pids = xal_spawn_comp_workers(self_(), nw, None);
        let (rem, pend) = xal_dispatch_init(pids, sorted, 0);
        xal_comp_pool_loop(rem, pend, None)
    }
}

/// 8c. Fast Zero-Copy Direct XAO2 Loading (O(1) per file, zero actor msg copy overhead!)
/// Decode cached objects in manifest order, reusing authenticated bytes from a plan-hit list or an incremental path->bytes map.
// !caps: (!fs-ro !try)
pub fn xal_load_xao2_seq_map(key: String, paths: XalStrList, verified_raws: XalStrList, raws_map: Val, acc: XalVecList) -> Val {
    if paths.is_none() {
        (reverse(acc), None)
    } else {
        let p = head(paths);
        let raw = (if al_truthy(verified_raws) { head(verified_raws) } else { (if al_truthy(raws_map) { raws_map.get(p) } else { None }) });
        let (obj, err) = (if al_truthy(raw) { xal_decode_xao2_safe(raw) } else { xal_load_xao2_file(key, p) });
        if al_truthy(err) {
            (None, err)
        } else {
            xal_load_xao2_seq_map(key, tail(paths), (if al_truthy(verified_raws) { tail(verified_raws) } else { None }), raws_map, cons(obj, acc))
        }
    }
}

/// Decode cached objects in manifest order, reusing the authenticated bytes when a plan hit supplied them.
// !caps: (!fs-ro !try)
pub fn xal_load_xao2_seq(key: Val, paths: Val, verified_raws: Val, acc: Val) -> Val {
    xal_load_xao2_seq_map(key, paths, verified_raws, None, acc)
}

/// Manifest-level content-verified plan key: hashes comp-key + every (path, src-hash16)
/// Return the default x86-64 binary plan cache filename (_plan_v2.bin).
pub fn xal_plan_file_name() -> String {
    "_plan_v2.bin"
}

/// Return the default x86-64 binary signature cache filename (_sigs_v8.bin).
pub fn xal_sig_file_name() -> String {
    "_sigs_v8.bin"
}

/// Return the target-qualified binary plan cache filename so x86-64 and AArch64 caches stay isolated.
pub fn xal_plan_file_name_for(target: Val) -> String {
    if (target.is_none() || (target == "x86_64-linux")) {
        "_plan_v2.bin"
    } else {
        concat("_plan_v2_", target, ".bin")
    }
}

/// Return the target-qualified binary signature cache filename for the active target architecture.
pub fn xal_sig_file_name_for(target: Val) -> String {
    if (target.is_none() || (target == "x86_64-linux")) {
        "_sigs_v8.bin"
    } else {
        concat("_sigs_v8_", target, ".bin")
    }
}

/// Single source of truth for the .xao2 cache format version; bump whenever cached object metadata changes
/// meaning (CAP_CHECKED bit 9 !ffi and bit 16 did), so every pre-existing cached object and plan misses instead of being reused.
pub fn xal_cache_format_ver() -> String {
    "private-xao-v9"
}

/// Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy).
pub fn xal_compiler_cache_key(target: String, comp_bytes: String) -> String {
    xal_hash16_multi(vec![xal_cache_format_ver(), target, sha256(comp_bytes)])
}

/// Derive the compiler coherence key with optional typecheck mode isolation (`""`, `"strict"`, `"notc"`).
pub fn xal_compiler_cache_key_tc(target: String, tc_mode: String, comp_bytes: String) -> String {
    if (tc_mode.is_none() || (tc_mode == "")) {
        xal_compiler_cache_key(target, comp_bytes)
    } else {
        xal_hash16_multi(vec![xal_cache_format_ver(), target, concat("tc:", tc_mode), sha256(comp_bytes)])
    }
}

/// Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash.
pub fn xal_manifest_key_loop(fstats: XalVecList, acc: XalStrList) -> String {
    if fstats.is_none() {
        xal_hash16_multi(reverse(acc))
    } else {
        let fs = head(fstats);
        xal_manifest_key_loop(tail(fstats), cons(al_at(fs, 4), cons(al_at(fs, 1), acc)))
    }
}

/// Compute the XPL2 manifest-level cache key over the scanner version, compiler key, and every source path and content hash.
pub fn xal_manifest_key(comp_key: String, fstats: XalVecList) -> String {
    xal_manifest_key_loop(fstats, vec!["xpl2", xal_sig_scanner_ver(), comp_key])
}

/// Binary Plan Cache (_plan_v2.bin, magic "XPL2")
/// Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
pub fn xal_pack_str_list(xs: XalStrList, acc: XalStrList) -> String {
    if xs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = head(xs);
        xal_pack_str_list(tail(xs), cons(s, cons(bytes_u32(s.len()), acc)))
    }
}

/// Atomically write and HMAC-sign the XPL2 manifest plan cache (_plan_v2*.bin).
// !caps: (!io !fs)
pub fn xal_save_plan(key: String, plan_path: String, mkey: String, include_stdlib: bool, all_x2_paths: XalStrList) -> bool {
    let hdr = vec![
        bytes_u32(xal_list_len(all_x2_paths)),
        bytes_u32((if al_truthy(include_stdlib) { 1 } else { 0 })),
        mkey,
        "XPL2"
    ];
    let blob = xal_pack_str_list(all_x2_paths, hdr);
    xal_atomic_write_auth(key, blob, plan_path, 420, "plan")
}

/// Check whether a decoded cache path string contains an embedded NUL byte.
pub fn xal_has_nul_p(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else if (al_at(s, i) == 0) {
        true
    } else {
        xal_has_nul_p(s, al_wrap((i + 1)), n)
    }
}

/// Compare a segment by length and bytes so validation never copies the path.
// local
fn xal_bad_plan_segment_p(s: String, start: i64, end: i64) -> bool {
    let width = al_wrap((end - start));
    (
        (width == 0) ||
        (
            (width <= 2) &&
            ((al_at(s, start) == 46) && ((width == 1) || (al_at(s, al_wrap((start + 1))) == 46)))
        )
    )
}

/// Reject empty, '.', or '..' path segments by jumping from separator to separator.
// local
fn xal_bad_rel_segs_p(s: String, n: i64, start: i64) -> bool {
    let slash = bytes_find_byte(s, start, 47);
    if (slash < 0) {
        xal_bad_plan_segment_p(s, start, n)
    } else {
        al_or(
            xal_bad_plan_segment_p(s, start, slash),
            || xal_bad_rel_segs_p(s, n, al_wrap((slash + 1)))
        )
    }
}

/// Validate plan paths without building a prefix or copying the basename out of the packed path.
// local
fn xal_valid_plan_path_p(p: String, cache_dir: String) -> bool {
    let pn = p.len();
    let cn = cache_dir.len();
    if ((pn == 0) || (bytes_find_byte(p, 0, 0) >= 0)) {
        None
    } else if ((cn == 0) || (cache_dir == ".")) {
        (!(al_truthy(xal_bad_rel_segs_p(p, pn, 0))))
    } else {
        let start = (if (al_at(cache_dir, al_wrap((cn - 1))) == 47) { cn } else { al_wrap((cn + 1)) });
        if (start < pn) {
            if al_truthy(string_eq_at(p, 0, cache_dir)) {
                (
                    (al_at(p, al_wrap((start - 1))) == 47) &&
                    ((bytes_find_byte(p, start, 47) < 0) && (!(al_truthy(xal_bad_plan_segment_p(p, start, pn)))))
                )
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Decode and validate each object path, rejecting plans copied outside their original cache directory.
/// Stat only while estimating parallel work; the authenticated reader handles absence on either path.
// local
// !caps: (!fs-ro !try)
fn xal_dec_plan_paths(buf: String, pos: i64, n: i64, rem: i64, cache_dir: String, acc: XalStrList, bytes_left: i64) -> Val {
    if (rem <= 0) {
        if (pos == n) {
            (reverse(acc), true, (bytes_left == 0))
        } else {
            (None, None, None)
        }
    } else if (pos >= n) {
        (None, None, None)
    } else {
        let (p, np) = xal_read_str_at(buf, pos);
        if (!(al_truthy(xal_valid_plan_path_p(p, cache_dir)))) {
            (None, None, None)
        } else if (bytes_left == 0) {
            xal_dec_plan_paths(buf, np, n, al_wrap((rem - 1)), cache_dir, cons(p, acc), 0)
        } else {
            let st = xal_stat_quiet(p);
            if st.is_none() {
                (None, None, None)
            } else {
                let size = head(st);
                let left = (if (size >= bytes_left) { 0 } else { al_wrap((bytes_left - size)) });
                xal_dec_plan_paths(buf, np, n, al_wrap((rem - 1)), cache_dir, cons(p, acc), left)
            }
        }
    }
}

/// Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification in parallel.
// !caps: (!fs-ro !actors !try)
pub fn xal_try_load_plan_par(key: Val, plan_path: Val, mkey: Val, cache_dir: Val, workers: Val) -> Val {
    let buf = xal_read_authentic(key, plan_path);
    if buf.is_none() {
        (None, None, None, None)
    } else if (buf.len() < 76) {
        panic!("{}", "Truncated _plan_v2.bin header");
    } else {
        if ((buf.len() < 76) || (!(al_truthy(string_eq_at(buf, 0, "XPL2"))))) {
            panic!("{}", "Invalid _plan_v2.bin header");
        } else if (!(al_truthy(string_eq_at(buf, 4, mkey)))) {
            (None, None, None, None)
        } else {
            let inc_std = (!(xal_read_u32_at(buf, 68) == 0));
            let cnt = xal_read_u32_at(buf, 72);
            if ((cnt < 0) || (cnt > 1000000)) {
                panic!("{}", "Invalid _plan_v2.bin entry count");
            } else {
                let (paths, ok, parallel_work) = xal_dec_plan_paths(buf, 76, buf.len(), cnt, cache_dir, None, (if ((workers > 1) && (cnt >= 16)) { 4194304 } else { 0 }));
                if (!al_truthy(ok)) {
                    (None, None, None, None)
                } else {
                    let (raws, authentic) = xal_read_plan_objects_par(key, paths, workers, parallel_work);
                    if al_truthy(authentic) {
                        (true, inc_std, paths, raws)
                    } else {
                        (None, None, None, None)
                    }
                }
            }
        }
    }
}

/// Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification.
// !caps: (!fs-ro !try)
pub fn xal_try_load_plan(key: String, plan_path: String, mkey: String, cache_dir: String) -> Val {
    let buf = xal_read_authentic(key, plan_path);
    if buf.is_none() {
        (None, None, None, None)
    } else if (buf.len() < 76) {
        panic!("{}", "Truncated _plan_v2.bin header");
    } else {
        if ((buf.len() < 76) || (!(al_truthy(string_eq_at(buf, 0, "XPL2"))))) {
            panic!("{}", "Invalid _plan_v2.bin header");
        } else if (!(al_truthy(string_eq_at(buf, 4, mkey)))) {
            (None, None, None, None)
        } else {
            let inc_std = (!(xal_read_u32_at(buf, 68) == 0));
            let cnt = xal_read_u32_at(buf, 72);
            if ((cnt < 0) || (cnt > 1000000)) {
                panic!("{}", "Invalid _plan_v2.bin entry count");
            } else {
                let (paths, ok, _parallel_work) = xal_dec_plan_paths(buf, 76, buf.len(), cnt, cache_dir, None, 0);
                if (!al_truthy(ok)) {
                    (None, None, None, None)
                } else {
                    let (raws, authentic) = xal_read_plan_objects(key, paths, None);
                    if al_truthy(authentic) {
                        (true, inc_std, paths, raws)
                    } else {
                        (None, None, None, None)
                    }
                }
            }
        }
    }
}

/// Stage 1 helper: check precomputed (idx, read-path, sz, mt, h16) against sig cache keyed by orig-path
pub fn xal_prep_sources(orig_paths: XalStrList, fstats: XalVecList, sig_cache: XalVecMap, hashes_rev: XalStrList, sizes_rev: XalIntList, hits_map: XalIdxVecMap, misses_rev: XalVecList) -> Vec<Val> {
    if fstats.is_none() {
        vec![reverse(hashes_rev), reverse(sizes_rev), hits_map, reverse(misses_rev)]
    } else {
        let orig_p = head(orig_paths);
        let fs = head(fstats);
        let idx = al_at(fs, 0);
        let read_p = al_at(fs, 1);
        let sz = al_at(fs, 2);
        let mt = al_at(fs, 3);
        let h16 = al_at(fs, 4);
        let sig_h16 = xal_sig_entry_hash(h16);
        let ent = sig_cache.get(orig_p);
        if (al_truthy(ent) && (al_at(ent, 0) == sz) && (al_at(ent, 1) == mt) && (al_at(ent, 2) == sig_h16)) {
            xal_prep_sources(tail(orig_paths), tail(fstats), sig_cache, cons(h16, hashes_rev), cons(sz, sizes_rev), map_put(hits_map, idx, ent), misses_rev)
        } else {
            xal_prep_sources(tail(orig_paths), tail(fstats), sig_cache, cons(h16, hashes_rev), cons(sz, sizes_rev), hits_map, cons(vec![idx, read_p, sz, mt, h16, orig_p], misses_rev))
        }
    }
}

/// Split manifest sources into signature-cache hits and scan misses using size, mtime, and SHA-256 hash16.
pub fn xal_prep_all_sources(orig_paths: XalStrList, fstats: XalVecList, sig_cache: XalVecMap) -> Val {
    let r = xal_prep_sources(orig_paths, fstats, sig_cache, None, None, HashMap::new(), None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
}

/// Combine signature-cache hits and newly scanned summaries in manifest order, updating the sig cache and stdlib flag.
pub fn xal_merge_summaries(paths: XalStrList, idx: i64, hit_map: XalIdxVecMap, miss_map: HashMap<i64, Val>, sig_cache: XalVecMap, sums_rev: XalVecList, has_std: bool) -> Vec<Val> {
    if paths.is_none() {
        vec![reverse(sums_rev), sig_cache, has_std]
    } else {
        let p = head(paths);
        let h = hit_map.get(idx);
        let sum_2 = (if al_truthy(h) { h } else { miss_map.get(idx) });
        let ncache = (if al_truthy(h) { sig_cache } else { map_put(sig_cache, p, sum_2) });
        let nhstd = (if al_truthy(has_std) { has_std } else { al_at(sum_2, 3) });
        xal_merge_summaries(tail(paths), al_wrap((idx + 1)), hit_map, miss_map, ncache, cons(sum_2, sums_rev), nhstd)
    }
}

/// Merge all unit signature summaries and detect whether any user file defines xa-std-parse-lisp.
pub fn xal_merge_all_summaries(paths: XalStrList, hit_map: XalIdxVecMap, miss_map: HashMap<i64, Val>, sig_cache: XalVecMap) -> Val {
    let r = xal_merge_summaries(paths, 0, hit_map, miss_map, sig_cache, None, None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2))
}

/// Return the first source path whose parallel signature scan failed (e.g., source modified mid-build), or nil.
pub fn xal_first_missing_scan(jobs: XalVecList, scans: HashMap<i64, Val>) -> Val {
    if jobs.is_none() {
        None
    } else {
        let job = head(jobs);
        if al_truthy(scans.get(al_at(job, 0))) {
            xal_first_missing_scan(tail(jobs), scans)
        } else {
            al_vec_get_or(job, 5, al_at(job, 1))
        }
    }
}

/// Advance past one packed EXPORT closure or cstring field (either local u32 offset or length-prefixed symbol).
pub fn xal_skip_exp_field(ebin: String, pos: i64) -> i64 {
    let off = xal_read_u32_at(ebin, pos);
    if (off == 4294967295) {
        let slen = xal_read_u32_at(ebin, al_wrap((pos + 4)));
        xal_check_range(ebin, al_wrap((pos + 8)), slen, "export field");
        al_wrap((pos + al_wrap((8 + slen))))
    } else {
        al_wrap((pos + 4))
    }
}

/// Seed the global function-arity map from the compiled _stdlib .xao2 object's packed EXPORT table.
pub fn xal_seed_stdlib_sigs(ebin: String, pos: i64, n: i64, gmap: XalUniqIntMap) -> XalUniqIntMap {
    if (pos >= n) {
        gmap
    } else {
        let (fn_, p1) = xal_read_str_at(ebin, pos);
        let p2 = xal_skip_exp_field(ebin, p1);
        let p3 = xal_skip_exp_field(ebin, p2);
        let ar = xal_u32_to_i32(xal_read_u32_at(ebin, p3));
        xal_seed_stdlib_sigs(ebin, al_wrap((p3 + 4)), n, map_put(gmap, string_downcase(fn_), ar))
    }
}

/// Merge one unit's ordered public definitions into global arity, uniqueness, and capability maps (last-def-wins).
pub fn xal_merge_top_ord_bin(tbin: String, pos: i64, n: i64, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap) -> Val {
    if (pos >= n) {
        (gmap, umap, cmap)
    } else {
        let (nm, p1) = xal_read_str_at(tbin, pos);
        let ar = xal_u32_to_i32(xal_read_u32_at(tbin, p1));
        xal_merge_top_ord_bin(tbin, al_wrap((p1 + 4)), n, map_put(gmap, nm, ar), (if umap.contains_key(nm) { map_del(umap, nm) } else { umap }), (if cmap.contains_key(nm) { map_del(cmap, nm) } else { cmap }))
    }
}

/// Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps.
pub fn xal_merge_all_sigs_loop(sums: XalVecList, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap) -> Val {
    if sums.is_none() {
        (gmap, umap, cmap)
    } else {
        let sum_2 = head(sums);
        let tbin = al_at(sum_2, 4);
        let ubin = al_at(sum_2, 8);
        let cpbin = al_at(sum_2, 9);
        let (gm1, um1, cm1) = xal_merge_top_ord_bin(tbin, 0, tbin.len(), gmap, umap, cmap);
        let um2 = (if (ubin.len() == 0) { um1 } else { xal_unpack_u64_map_loop(ubin, 0, ubin.len(), um1) });
        let cm2 = (if (cpbin.len() == 0) { cm1 } else { xal_unpack_u64_map_loop(cpbin, 0, cpbin.len(), cm1) });
        xal_merge_all_sigs_loop(tail(sums), gm1, um2, cm2)
    }
}

/// Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries.
pub fn xal_merge_all_sigs(sums: XalVecList, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap) -> Val {
    xal_merge_all_sigs_loop(sums, gmap, umap, cmap)
}

/// Encode an extern signature entry as arity, (arity . umask), or (arity umask . cmask) depending on nonzero masks.
pub fn xal_ext_sig_val(sym_2: String, ar: i64, umap: XalIntMap, cmap: XalIntMap) -> Val {
    let um = {
        let u = al_map_get_or(umap, sym_2, 0);
        if (u > 0) {
            u
        } else {
            0
        }
    };
    let cm = {
        let c = al_map_get_or(cmap, sym_2, 0);
        if (c > 0) {
            c
        } else {
            0
        }
    };
    if (cm > 0) {
        cons(ar, cons(um, cm))
    } else if (um > 0) {
        cons(ar, um)
    } else {
        ar
    }
}

/// Resolve a unit's external candidate symbols against global signature maps into an externs alist.
pub fn xal_collect_externs_bin(cbin: String, pos: i64, n: i64, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap, acc: Vec<XalStrAnyPair>) -> Vec<XalStrAnyPair> {
    if (pos >= n) {
        acc
    } else {
        let (sym_2, npos) = xal_read_str_at(cbin, pos);
        let v = gmap.get(sym_2);
        if al_truthy(v) {
            xal_collect_externs_bin(cbin, npos, n, gmap, umap, cmap, cons(cons(sym_2, xal_ext_sig_val(sym_2, v, umap, cmap)), acc))
        } else {
            xal_collect_externs_bin(cbin, npos, n, gmap, umap, cmap, acc)
        }
    }
}

/// Check whether any manifest unit declares external (import ...) dependencies.
pub fn xal_any_imports_p(sums: XalVecList) -> bool {
    if sums.is_none() {
        None
    } else if ((al_at(head(sums), 6)).len() > 0) {
        true
    } else {
        xal_any_imports_p(tail(sums))
    }
}

/// Index '<module>/<fn>' global definitions by module prefix (supporting hierarchical modules a/b/fn) for fast import extern expansion.
pub fn xal_build_mod_sig_map_loop(keys: XalStrList, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap, msm: HashMap<String, Vec<XalStrAnyPair>>) -> HashMap<String, Vec<XalStrAnyPair>> {
    if keys.is_none() {
        msm
    } else {
        let k = head(keys);
        let sl = xal_xif_last_slash(k, 0, k.len(), -1);
        if (sl <= 0) {
            xal_build_mod_sig_map_loop(tail(keys), gmap, umap, cmap, msm)
        } else {
            let mname = (&k[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let ent = cons(k, xal_ext_sig_val(k, al_map_get_or(gmap, k, 0), umap, cmap));
            let cur = al_map_get_or(msm, mname, None);
            xal_build_mod_sig_map_loop(tail(keys), gmap, umap, cmap, map_put(msm, mname, cons(ent, cur)))
        }
    }
}

/// Build the module->signatures index when at least one unit uses (import ...).
pub fn xal_build_mod_sig_map(sums: XalVecList, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap) -> HashMap<String, Vec<XalStrAnyPair>> {
    if al_truthy(xal_any_imports_p(sums)) {
        xal_build_mod_sig_map_loop(map_keys(gmap), gmap, umap, cmap, HashMap::new())
    } else {
        HashMap::new()
    }
}

/// Build a set of a unit's own public definition names so imported module signatures never shadow self definitions.
pub fn xal_collect_tbin_set(tbin: String, pos: i64, n: i64, acc: XalUniqStrSet) -> XalUniqStrSet {
    if (pos >= n) {
        acc
    } else {
        let (nm, p1) = xal_read_str_at(tbin, pos);
        xal_collect_tbin_set(tbin, al_wrap((p1 + 4)), n, map_put(acc, nm, true))
    }
}

/// Resolve a unit's candidate symbol references into a deduplicated externs HAMT map.
pub fn xal_collect_externs_map(cbin: String, pos: i64, n: i64, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap, acc: XalUniqAnyMap) -> XalUniqAnyMap {
    if (pos >= n) {
        acc
    } else {
        let (sym_2, npos) = xal_read_str_at(cbin, pos);
        let v = gmap.get(sym_2);
        if al_truthy(v) {
            xal_collect_externs_map(cbin, npos, n, gmap, umap, cmap, map_put(acc, sym_2, xal_ext_sig_val(sym_2, v, umap, cmap)))
        } else {
            xal_collect_externs_map(cbin, npos, n, gmap, umap, cmap, acc)
        }
    }
}

/// Add an imported module's exported signatures to a unit's externs map, skipping names defined by the unit itself.
pub fn xal_add_mod_sigs(ents: Vec<XalStrAnyPair>, self_sigs: XalStrSet, acc: XalUniqAnyMap) -> XalUniqAnyMap {
    if ents.is_none() {
        acc
    } else {
        let e = head(ents);
        let k = head(e);
        if self_sigs.contains_key(k) {
            xal_add_mod_sigs(tail(ents), self_sigs, acc)
        } else {
            xal_add_mod_sigs(tail(ents), self_sigs, map_put(acc, k, tail(e)))
        }
    }
}

/// Expand all (import <mod>) declarations in a unit into its externs map.
pub fn xal_collect_import_externs(ibin: String, pos: i64, n: i64, mod_sig_map: HashMap<String, Vec<XalStrAnyPair>>, self_sigs: XalStrSet, acc: XalUniqAnyMap) -> XalUniqAnyMap {
    if (pos >= n) {
        acc
    } else {
        let (imp_mod, npos) = xal_read_str_at(ibin, pos);
        let ents = al_map_get_or(mod_sig_map, imp_mod, None);
        xal_collect_import_externs(ibin, npos, n, mod_sig_map, self_sigs, xal_add_mod_sigs(ents, self_sigs, acc))
    }
}

/// Convert a HAMT map into an association list over the given key list.
pub fn xal_map_to_alist<K, V>(keys: Vec<K>, mp: HashMap<K, V>, acc: Vec<(K, V)>) -> Vec<(K, V)> {
    if keys.is_none() {
        acc
    } else {
        let key = head(keys);
        xal_map_to_alist(tail(keys), mp, cons(cons(key, mp.get(key)), acc))
    }
}

/// The compiler itself derives each module's interface (`xa-xao-iface`, run once
/// per distinct source+compiler and cached as an authenticated xif_<key>.xif
/// file). Line protocol: "XIF1" / "T trig..." / "M <meta>" / "S <name> <ar> <stub>".
/// A dependent module receives (xif-meta ..)/(xif-sig ..) items for exactly the
/// sibling names it references; they are part of its object cache key, so a
/// changed interface recompiles precisely the dependents that use it.
/// Find the offset of the next LF byte or end-of-text in an XIF1 interface buffer.
pub fn xal_xif_line_end(text: String, pos: i64, n: i64) -> i64 {
    let nl = string_find(text, "\n", pos);
    if (nl < 0) {
        n
    } else {
        nl
    }
}

/// Split an XIF1 'T' trigger line on ASCII spaces and unescape each token, failing closed on malformed escapes.
pub fn xal_xif_split_sp(s: String, i: i64, n: i64, start: i64, acc: XalStrList) -> Val {
    if (i >= n) {
        if (start < n) {
            let u = xal_unesc_slice(s, start, n);
            if u.is_none() {
                (None, "Malformed interface trigger line")
            } else {
                (reverse(cons(u, acc)), None)
            }
        } else {
            (reverse(acc), None)
        }
    } else if (al_at(s, i) == 32) {
        if (start < i) {
            let u = xal_unesc_slice(s, start, i);
            if u.is_none() {
                (None, "Malformed interface trigger line")
            } else {
                xal_xif_split_sp(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(u, acc))
            }
        } else {
            xal_xif_split_sp(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc)
        }
    } else {
        xal_xif_split_sp(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Reverse single-line XIF1 payload escapes (\\, \n, \r) on s[a,b), returning nil on malformed escapes or raw CR/LF.
pub fn xal_xif_unesc_line_loop(s: String, i: i64, b: i64, start: i64, acc: XalStrList) -> Val {
    if (i >= b) {
        bytes_concat(reverse(cons((&s[start..b] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    } else if ((al_at(s, i) == 10) || (al_at(s, i) == 13)) {
        None
    } else if (!(al_at(s, i) == 92)) {
        xal_xif_unesc_line_loop(s, al_wrap((i + 1)), b, start, acc)
    } else if (al_wrap((i + 1)) >= b) {
        None
    } else {
        let c = al_at(s, al_wrap((i + 1)));
        let rep = (if (c == 92) { "\\" } else { (if (c == 110) { "\n" } else { (if (c == 114) { "\r" } else { None }) }) });
        if rep.is_none() {
            None
        } else {
            xal_xif_unesc_line_loop(s, al_wrap((i + 2)), b, al_wrap((i + 2)), cons(rep, cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    }
}

/// Decode an escaped XIF1 'M' or 'S' payload slice, returning nil if framing escapes are malformed.
pub fn xal_xif_unesc_line(s: String, a: i64, b: i64) -> Val {
    if (a >= b) {
        None
    } else {
        xal_xif_unesc_line_loop(s, a, b, a, None)
    }
}

/// Check that xs is a proper list of non-empty strings (for validating __xa_mod_meta export/nullary/macro lists).
pub fn xal_xif_str_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && stringp(head(xs)) && (head(xs).len() > 0)) {
        xal_xif_str_list_p(tail(xs))
    } else {
        None
    }
}

/// Check that xs is a proper list of (non-empty-string . non-neg-int) pairs (for validating __xa_mod_meta type lists).
pub fn xal_xif_typ_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        let e = head(xs);
        if (pairp(e) && stringp(head(e)) && (head(e).len() > 0) && numberp(tail(e)) && (tail(e) >= 0)) {
            xal_xif_typ_list_p(tail(xs))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the parameter list of one Wave-T9C trait method: `(("<param>" <type>) ...)`, never dotted pairs, so a
/// record stays readable by the one reader every tool shares.
pub fn xal_xif_trait_params_p(ps: Val) -> bool {
    if ps.is_none() {
        true
    } else if pairp(ps) {
        let p = head(ps);
        if (pairp(p) &&
            al_truthy(xal_xif_proper_list_p(p)) &&
            (xal_list_len(p) == 2) &&
            stringp(head(p)) &&
            (head(p).len() > 0)) {
            xal_xif_trait_params_p(tail(ps))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the optional contract slot of a trait method: a non-empty proper list of `(requires e ...)` /
/// `(ensures e ...)` / `(decreases e ...)` clauses, mirroring the compiler's `xa-tr-valid-ctrs-p`.
pub fn xal_xif_trait_ctrs_p(cs: Val) -> bool {
    if cs.is_none() {
        true
    } else if pairp(cs) {
        let c = head(cs);
        if (pairp(c) &&
            al_truthy(xal_xif_proper_list_p(c)) &&
            symbolp(head(c)) &&
            (!head(c).is_none()) &&
            pairp(tail(c)) &&
            al_truthy({
                let h = string_downcase(head(c).to_string());
                ((h == "requires") || ((h == "ensures") || (h == "decreases")))
            })) {
            xal_xif_trait_ctrs_p(tail(cs))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the method list of a __xa_trait_meta record: each entry is
/// `("<Method>" (("<param>" <type>) ...) <ret> ("<eff>" ...) [((requires ...) (ensures ...) ...)])` with a declared
/// return type; the fifth slot carries the method's contracts to impls in sibling units.
pub fn xal_xif_trait_methods_p(ms: Val) -> bool {
    if ms.is_none() {
        true
    } else if pairp(ms) {
        let m = head(ms);
        if (pairp(m) &&
            al_truthy(xal_xif_proper_list_p(m)) &&
            ((xal_list_len(m) == 4) ||
                ((xal_list_len(m) == 5) && pairp(nth(4, m)) && al_truthy(xal_xif_trait_ctrs_p(nth(4, m))))) &&
            stringp(nth(0, m)) &&
            ((nth(0, m)).len() > 0) &&
            al_truthy(xal_xif_trait_params_p(nth(1, m))) &&
            (!(nth(2, m)).is_none()) &&
            al_truthy(xal_xif_str_list_p(nth(3, m)))) {
            xal_xif_trait_methods_p(tail(ms))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the method list of a __xa_impl_meta record: each entry is `("<method>" "<mangled>")`, pairing a trait
/// method with the impl helper name the shared mangling contract gives it.
pub fn xal_xif_impl_methods_p(ms: Val) -> bool {
    if ms.is_none() {
        true
    } else if pairp(ms) {
        let m = head(ms);
        if (pairp(m) &&
            al_truthy(xal_xif_proper_list_p(m)) &&
            (xal_list_len(m) == 2) &&
            stringp(nth(0, m)) &&
            ((nth(0, m)).len() > 0) &&
            stringp(nth(1, m)) &&
            ((nth(1, m)).len() > 0)) {
            xal_xif_impl_methods_p(tail(ms))
        } else {
            None
        }
    } else {
        None
    }
}

/// Validate that an unescaped XIF1 'M' payload parses as one well-formed __xa_struct_meta, __xa_data_meta, __xa_data_base, __xa_type_meta, or __xa_mod_meta form.
/// A __xa_type_meta record must carry its type-parameter list (effect parameters included, as "!e") in slot
/// 3 with exactly `arity` entries, so a record with tparams and target swapped is rejected here rather than
/// reaching the compiler's own interface validation.
pub fn xal_xif_valid_meta_p(m: String) -> bool {
    let r = try_parse_lisp(m);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        None
    } else {
        let fs = al_at(r, 1);
        if pairp(fs) {
            if tail(fs).is_none() {
                {
                    let f = head(fs);
                    if pairp(f) {
                        if al_truthy(xal_xif_proper_list_p(f)) {
                            if symbolp(head(f)) {
                                {
                                    let h = string_downcase(head(f).to_string());
                                    if (h == "__xa_struct_meta") {
                                        if (xal_list_len(f) >= 4) {
                                            if stringp(nth(1, f)) {
                                                if ((nth(1, f)).len() > 0) {
                                                    if numberp(nth(2, f)) {
                                                        if (!(f64p(nth(2, f)))) {
                                                            (if (nth(2, f) >= 0) { xal_xif_proper_list_p(nth(3, f)) } else { None })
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
                                    } else if (h == "__xa_data_meta") {
                                        if (xal_list_len(f) >= 4) {
                                            if stringp(nth(1, f)) {
                                                if ((nth(1, f)).len() > 0) {
                                                    if numberp(nth(2, f)) {
                                                        (if (!(f64p(nth(2, f)))) { xal_xif_proper_list_p(nth(3, f)) } else { None })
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
                                    } else if (h == "__xa_data_base") {
                                        (
                                            (xal_list_len(f) == 3) &&
                                            (
                                                stringp(nth(1, f)) &&
                                                (
                                                    ((nth(1, f)).len() > 0) &&
                                                    (
                                                        numberp(nth(2, f)) &&
                                                        (
                                                            (!(f64p(nth(2, f)))) &&
                                                            (
                                                                (nth(2, f) >= 1000) &&
                                                                ((nth(2, f) < 6401000) && (al_mod(al_wrap((nth(2, f) - 1000)), 64) == 0))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    } else if (h == "__xa_type_meta") {
                                        if (xal_list_len(f) == 5) {
                                            if stringp(nth(1, f)) {
                                                if ((nth(1, f)).len() > 0) {
                                                    if numberp(nth(2, f)) {
                                                        if (!(f64p(nth(2, f)))) {
                                                            if (nth(2, f) >= 0) {
                                                                if al_truthy(xal_xif_str_list_p(nth(3, f))) {
                                                                    (xal_list_len(nth(3, f)) == nth(2, f))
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
                                    } else if (h == "__xa_trait_meta") {
                                        if (xal_list_len(f) == 5) {
                                            if stringp(nth(1, f)) {
                                                if ((nth(1, f)).len() > 0) {
                                                    if stringp(nth(2, f)) {
                                                        if ((nth(2, f)).len() > 0) {
                                                            if stringp(nth(3, f)) {
                                                                if ((nth(3, f)).len() > 0) {
                                                                    if al_truthy(xal_xif_proper_list_p(nth(4, f))) {
                                                                        (if pairp(nth(4, f)) { xal_xif_trait_methods_p(nth(4, f)) } else { None })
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
                                    } else if (h == "__xa_impl_meta") {
                                        if (xal_list_len(f) == 4) {
                                            if stringp(nth(1, f)) {
                                                if ((nth(1, f)).len() > 0) {
                                                    if stringp(nth(2, f)) {
                                                        if ((nth(2, f)).len() > 0) {
                                                            if al_truthy(xal_xif_proper_list_p(nth(3, f))) {
                                                                (if pairp(nth(3, f)) { xal_xif_impl_methods_p(nth(3, f)) } else { None })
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
                                    } else if (h == "__xa_mod_meta") {
                                        if (xal_list_len(f) == 6) {
                                            if stringp(nth(1, f)) {
                                                if ((nth(1, f)).len() > 0) {
                                                    if al_truthy(xal_xif_str_list_p(nth(2, f))) {
                                                        if al_truthy(xal_xif_typ_list_p(nth(3, f))) {
                                                            (if al_truthy(xal_xif_str_list_p(nth(4, f))) { xal_xif_str_list_p(nth(5, f)) } else { None })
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
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Check that xs is a proper list of non-nil symbols (generic/effect-polymorphic def header params).
pub fn xal_xif_sym_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && symbolp(head(xs)) && (!head(xs).is_none())) {
        xal_xif_sym_list_p(tail(xs))
    } else {
        None
    }
}

/// Check one def header type-parameter entry: a bare `a`/`!e` symbol or a Wave-T9C `(a Trait ...)` constraint.
pub fn xal_xif_hdr_tparam_p(x: Val) -> bool {
    if (symbolp(x) && (!x.is_none())) {
        true
    } else {
        if pairp(x) {
            if al_truthy(xal_xif_proper_list_p(x)) {
                (if pairp(tail(x)) { xal_xif_sym_list_p(x) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Check a def header's type-parameter list, accepting trait-constrained entries beside plain tparams.
pub fn xal_xif_hdr_tparam_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(xal_xif_hdr_tparam_p(head(xs)))) {
        xal_xif_hdr_tparam_list_p(tail(xs))
    } else {
        None
    }
}

/// Check that xs is a proper nil-terminated list (rejecting dotted tails on XIF1 stubs).
pub fn xal_xif_proper_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xal_xif_proper_list_p(tail(xs))
    } else {
        None
    }
}

/// Count bound parameters in an XIF1 stub parameter list, excluding the `&rest` variadic marker.
pub fn xal_xif_param_count(ps: Val, acc: i64) -> i64 {
    if ps.is_none() {
        acc
    } else if (symbolp(head(ps)) &&
        (!head(ps).is_none()) &&
        (string_downcase(head(ps).to_string()) == "&rest")) {
        xal_xif_param_count(tail(ps), acc)
    } else {
        xal_xif_param_count(tail(ps), al_wrap((acc + 1)))
    }
}

/// Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name, with optional expected arity (`< 0` skips arity match).
pub fn xal_xif_valid_stub_ar_p(name: String, ar: i64, stub: String) -> bool {
    let r = try_parse_lisp(stub);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        None
    } else {
        let fs = al_at(r, 1);
        if pairp(fs) {
            if tail(fs).is_none() {
                {
                    let f = head(fs);
                    if pairp(f) {
                        if al_truthy(xal_xif_proper_list_p(f)) {
                            if symbolp(head(f)) {
                                if al_truthy({
                                        let h = string_downcase(head(f).to_string());
                                        ((h == "def") || (h == "defun"))
                                    }) {
                                    if pairp(tail(f)) {
                                        if pairp(tail(tail(f))) {
                                            if pairp(tail(tail(tail(f)))) {
                                                if al_truthy(xal_xif_proper_list_p(nth(2, f))) {
                                                    if ((ar < 0) || (xal_xif_param_count(nth(2, f), 0) == ar)) {
                                                        {
                                                            let hdr = nth(1, f);
                                                            if (symbolp(hdr) && (!hdr.is_none())) {
                                                                (string_downcase(hdr.to_string()) == string_downcase(name))
                                                            } else if (pairp(hdr) &&
                                                                symbolp(head(hdr)) &&
                                                                (!head(hdr).is_none()) &&
                                                                pairp(tail(hdr)) &&
                                                                al_truthy(xal_xif_hdr_tparam_list_p(tail(hdr)))) {
                                                                (string_downcase(head(hdr).to_string()) == string_downcase(name))
                                                            } else {
                                                                None
                                                            }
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
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name with proper parameter list.
pub fn xal_xif_valid_stub_p(name: String, stub: String) -> bool {
    xal_xif_valid_stub_ar_p(name, -1, stub)
}

/// S line body "name arity stub": returns (vec name arity stub-text) or nil
pub fn xal_xif_parse_sig(body: String) -> Val {
    let n = body.len();
    let s1 = string_find(body, " ", 0);
    if (s1 <= 0) {
        None
    } else {
        let s2 = string_find(body, " ", al_wrap((s1 + 1)));
        if (s2 <= al_wrap((s1 + 1))) {
            None
        } else if (!(al_truthy(xal_is_int_slice(body, al_wrap((s1 + 1)), s2)))) {
            None
        } else {
            let nm = xal_unesc_slice(body, 0, s1);
            let stub = xal_xif_unesc_line(body, al_wrap((s2 + 1)), n);
            if (nm.is_none() || stub.is_none()) {
                None
            } else {
                let (ar, ok) = xal_parse_int_slice(body, al_wrap((s1 + 1)), s2);
                if (al_truthy(ok) && (ar >= 0) && al_truthy(xal_xif_valid_stub_ar_p(nm, ar, stub))) {
                    vec![nm, ar, stub]
                } else {
                    None
                }
            }
        }
    }
}

/// Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order.
pub fn xal_xif_parse_loop(text: String, pos: i64, n: i64, seen_t: bool, trigs: XalStrList, metas: XalStrList, sigs: XalVecList) -> Val {
    if (pos >= n) {
        (vec![trigs, reverse(metas), reverse(sigs)], None)
    } else {
        let e = xal_xif_line_end(text, pos, n);
        let nxt = al_wrap((e + 1));
        if (e == pos) {
            xal_xif_parse_loop(text, nxt, n, seen_t, trigs, metas, sigs)
        } else {
            let c = al_at(text, pos);
            if ((al_wrap((e - pos)) > 1) && (al_at(text, al_wrap((pos + 1))) == 32)) {
                if (c == 84) {
                    if al_truthy(seen_t) {
                        (None, "Duplicate interface trigger line")
                    } else {
                        let (ts, terr) = xal_xif_split_sp(text, al_wrap((pos + 2)), e, al_wrap((pos + 2)), None);
                        if al_truthy(terr) {
                            (None, terr)
                        } else {
                            xal_xif_parse_loop(text, nxt, n, true, ts, metas, sigs)
                        }
                    }
                } else if (c == 77) {
                    let m = xal_xif_unesc_line(text, al_wrap((pos + 2)), e);
                    if (al_truthy(m) && al_truthy(xal_xif_valid_meta_p(m))) {
                        xal_xif_parse_loop(text, nxt, n, seen_t, trigs, cons(m, metas), sigs)
                    } else {
                        (None, "Malformed interface metadata line")
                    }
                } else if (c == 83) {
                    let sg = xal_xif_parse_sig((&text[al_wrap((pos + 2))..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                    if al_truthy(sg) {
                        xal_xif_parse_loop(text, nxt, n, seen_t, trigs, metas, cons(sg, sigs))
                    } else {
                        (None, "Malformed interface signature line")
                    }
                } else {
                    (None, "Unknown interface line")
                }
            } else if ((c == 84) && (al_wrap((e - pos)) == 1)) {
                if al_truthy(seen_t) {
                    (None, "Duplicate interface trigger line")
                } else {
                    xal_xif_parse_loop(text, nxt, n, true, None, metas, sigs)
                }
            } else {
                (None, "Unknown interface line")
            }
        }
    }
}

/// Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures.
pub fn xal_xif_parse(text: String) -> Val {
    if (!(al_truthy(string_eq_at(text, 0, "XIF1\n")))) {
        (None, "Invalid interface header")
    } else {
        xal_xif_parse_loop(text, 5, text.len(), None, None, None, None)
    }
}

/// Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file.
pub fn xal_xif_path(cache_dir: String, comp_key: String, h16: String) -> String {
    xal_path_join(cache_dir, concat("xif_", xal_hash16_multi(vec![comp_key, "xif5", h16]), ".xif"))
}

/// Check whether a byte is a true parse-lisp delimiter (whitespace 9/10/13/32 or syntax delimiters).
pub fn xal_prescan_delim_p(c: i64) -> bool {
    (
        (c == 32) ||
        (
            (c == 10) ||
            (
                (c == 9) ||
                (
                    (c == 13) ||
                    (
                        (c == 40) ||
                        ((c == 41) || ((c == 59) || ((c == 34) || ((c == 39) || ((c == 44) || (c == 96))))))
                    )
                )
            )
        )
    )
}

/// Scan end index of an unescaped Lisp atom token starting at i, stopping on true parse-lisp delimiters, escapes, or non-WS control bytes.
pub fn xal_prescan_atom_end(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        i
    } else {
        let c = al_at(s, i);
        if (al_truthy(xal_prescan_delim_p(c)) || (c < 32) || (c == 124) || (c == 92)) {
            i
        } else {
            xal_prescan_atom_end(s, al_wrap((i + 1)), n)
        }
    }
}

/// Test whether a top-level form head keyword requires XIF1 interface extraction.
pub fn xal_iface_head_kw_p(tok: String) -> bool {
    (
        (tok == "defmacro") ||
        (
            (tok == "module") ||
            (
                (tok == "struct") ||
                (
                    (tok == "defstruct") ||
                    (
                        (tok == "data") ||
                        (
                            (tok == "trait") ||
                            ((tok == "impl") || ((tok == "type") || ((tok == "extern-c") || (tok == "export-c"))))
                        )
                    )
                )
            )
        )
    )
}

/// Conservatively scan source text to test whether xa-xao-iface could emit any non-empty triggers, metas, or sigs.
pub fn xal_unit_may_have_iface_loop(s: String, i: i64, n: i64, depth: i64, hst: i64) -> bool {
    if (i >= n) {
        (!(depth == 0))
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
            xal_unit_may_have_iface_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, hst)
        } else if (c < 32) {
            true
        } else if (c == 59) {
            let nl = bytes_find_byte(s, al_wrap((i + 1)), 10);
            xal_unit_may_have_iface_loop(s, (if (nl < 0) { n } else { al_wrap((nl + 1)) }), n, depth, hst)
        } else if (c == 34) {
            if ((hst >= 1) && (hst <= 4)) {
                true
            } else {
                xal_unit_may_have_iface_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, depth, (if ((hst == 5) || (hst == 6)) { 0 } else { hst }))
            }
        } else if (c == 124) {
            if ((hst >= 1) && (hst <= 6)) {
                true
            } else {
                let res = xal_mac_scan_bar(s, al_wrap((i + 1)), n, 0, true);
                if al_truthy(head(res)) {
                    true
                } else {
                    xal_unit_may_have_iface_loop(s, tail(res), n, depth, 0)
                }
            }
        } else if (c == 92) {
            if ((hst >= 1) && (hst <= 6)) {
                true
            } else {
                xal_unit_may_have_iface_loop(s, bytes_scan_atom(s, al_wrap((i + 1))), n, depth, 0)
            }
        } else if ((c == 39) || (c == 96) || (c == 44)) {
            if ((hst >= 1) && (hst <= 4)) {
                true
            } else {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, depth, 0)
            }
        } else if ((c == 35) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 40)) {
            if ((hst >= 1) && (hst <= 4)) {
                true
            } else {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, depth, 0)
            }
        } else if (c == 40) {
            if (depth == 0) {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 1, 1)
            } else if (hst == 1) {
                true
            } else if (hst == 2) {
                true
            } else if (hst == 3) {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 4)
            } else if (hst == 4) {
                true
            } else if (hst == 5) {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 6)
            } else {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 0)
            }
        } else if (c == 41) {
            if (depth <= 0) {
                true
            } else if ((depth == 2) && (hst == 4)) {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 1, 5)
            } else if (depth == 1) {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 0, 0)
            } else {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), 0)
            }
        } else {
            let e = bytes_scan_atom(s, al_wrap((i + 1)));
            if (((c == 100) || (c == 68)) && al_truthy(xal_mac_match_at_p(s, i, n))) {
                true
            } else if ((al_wrap((e - i)) == 6) &&
                ((c == 118) || (c == 86)) &&
                (string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) == "values")) {
                true
            } else if (hst == 1) {
                let tok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if al_truthy(xal_iface_head_kw_p(tok)) {
                    true
                } else if ((tok == "def") || (tok == "defun")) {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 2)
                } else {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 0)
                }
            } else if (hst == 2) {
                xal_unit_may_have_iface_loop(s, e, n, depth, 3)
            } else if (hst == 3) {
                if (string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) == "nil") {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 5)
                } else {
                    true
                }
            } else if (hst == 4) {
                if (c == 33) {
                    true
                } else {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 4)
                }
            } else if (hst == 5) {
                if (((al_wrap((e - i)) == 2) && (c == 45) && (al_at(s, al_wrap((i + 1))) == 62)) ||
                    ((c == 33) && (al_wrap((e - i)) >= 2))) {
                    true
                } else {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 0)
                }
            } else if (hst == 6) {
                if ((c == 33) && (al_wrap((e - i)) >= 2)) {
                    true
                } else {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 0)
                }
            } else {
                xal_unit_may_have_iface_loop(s, e, n, depth, 0)
            }
        }
    }
}

/// Conservative fast check deciding whether a unit's source may have a non-empty XIF1 interface.
pub fn xal_unit_may_have_iface_p(src: Val) -> bool {
    if src.is_none() {
        true
    } else {
        let n = src.len();
        xal_unit_may_have_iface_loop(src, xal_skip_shebang(src, n), n, 0, 0)
    }
}

/// Append a length-prefixed token onto the XIF header fingerprint accumulator.
pub fn xal_xif_push_tok(acc: Val, tok: Val) -> Val {
    cons(tok, cons(bytes_u32(tok.len()), acc))
}

/// Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/type/module/export/import + def/defun headers & caps),
/// skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
/// A bare `&rest` parameter marker counts as interface, even with no typed parameter and no return type: the
/// marker is what tells a dependent unit to pack its call sites, so a unit that gains or loses one must
/// produce a different header key instead of being written off as interface-free.
/// Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def header start, 5=def params start,
/// 6=def params body, 7=after def params (expect -> or !cap or skip), 8=return-type start, 9=return-type list body,
/// 10=after return-type (expect !cap or skip), 11=tentative cap list start, 12=generic def header body, 13=cap list body.
pub fn xal_iface_hdr_loop(s: Val, i: Val, n: Val, depth: Val, bdepth: Val, mode: Val, may_if: Val, acc: Val) -> Val {
    if (i >= n) {
        if ((depth == 0) && (bdepth == 0)) {
            ((if al_truthy(may_if) { xal_hash16(bytes_concat(reverse(acc))) } else { "" }), may_if)
        } else {
            (None, true)
        }
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
            xal_iface_hdr_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, bdepth, mode, may_if, acc)
        } else if (c < 32) {
            (None, true)
        } else if (c == 59) {
            let nl = bytes_find_byte(s, al_wrap((i + 1)), 10);
            xal_iface_hdr_loop(s, (if (nl < 0) { n } else { al_wrap((nl + 1)) }), n, depth, bdepth, mode, may_if, acc)
        } else if ((c == 124) || (c == 92)) {
            (None, true)
        } else if (c == 34) {
            let ni = xal_mac_skip_str(s, al_wrap((i + 1)), n);
            if (depth == bdepth) {
                (None, true)
            } else if ((mode == 1) || (mode == 3) || (mode == 4) || (mode == 5) || (mode == 12) || (mode == 13)) {
                (None, true)
            } else if ((mode == 2) || (mode == 6) || (mode == 9)) {
                xal_iface_hdr_loop(s, ni, n, depth, bdepth, mode, may_if, xal_xif_push_tok(acc, (&s[i..ni] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
            } else if (mode == 8) {
                xal_iface_hdr_loop(s, ni, n, depth, bdepth, 10, true, xal_xif_push_tok(acc, (&s[i..ni] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
            } else {
                xal_iface_hdr_loop(s, ni, n, depth, bdepth, 0, may_if, acc)
            }
        } else if ((c == 39) || (c == 96) || (c == 44)) {
            if (depth == bdepth) {
                (None, true)
            } else if ((mode == 1) ||
                (mode == 3) ||
                (mode == 4) ||
                (mode == 5) ||
                (mode == 8) ||
                (mode == 12) ||
                (mode == 13)) {
                (None, true)
            } else if ((mode == 2) || (mode == 6) || (mode == 9)) {
                let ni = if ((c == 44) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 64)) {
                    al_wrap((i + 2))
                } else {
                    al_wrap((i + 1))
                };
                xal_iface_hdr_loop(s, ni, n, depth, bdepth, mode, may_if, xal_xif_push_tok(acc, (&s[i..ni] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
            } else {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, depth, bdepth, 0, may_if, acc)
            }
        } else if ((c == 35) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 40)) {
            if ((depth == bdepth) ||
                (mode == 1) ||
                (mode == 2) ||
                (mode == 3) ||
                (mode == 4) ||
                (mode == 5) ||
                (mode == 6) ||
                (mode == 8) ||
                (mode == 9) ||
                (mode == 12) ||
                (mode == 13)) {
                (None, true)
            } else {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, depth, bdepth, 0, may_if, acc)
            }
        } else if (c == 40) {
            if (depth == bdepth) {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 1, may_if, acc)
            } else if ((mode == 1) || (mode == 3) || (mode == 12) || (mode == 13)) {
                (None, true)
            } else if (mode == 4) {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 12, true, xal_xif_push_tok(acc, "("))
            } else if (mode == 2) {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 2, may_if, xal_xif_push_tok(acc, "("))
            } else if (mode == 5) {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 6, may_if, xal_xif_push_tok(acc, "("))
            } else if (mode == 6) {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 6, true, xal_xif_push_tok(acc, "("))
            } else if ((mode == 7) || (mode == 10)) {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 11, may_if, acc)
            } else if ((mode == 8) || (mode == 9)) {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 9, true, xal_xif_push_tok(acc, "("))
            } else {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 0, may_if, acc)
            }
        } else if (c == 41) {
            if (depth <= 0) {
                (None, true)
            } else if ((depth == 1) && (bdepth == 1)) {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, 0, 0, 0, may_if, xal_xif_push_tok(acc, ")mod"))
            } else if ((mode == 1) || (mode == 3) || (mode == 4) || (mode == 5) || (mode == 8)) {
                (None, true)
            } else if (mode == 12) {
                let nd = al_wrap((depth - 1));
                if (nd == al_wrap((bdepth + 1))) {
                    xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 5, true, xal_xif_push_tok(acc, ")"))
                } else {
                    (None, true)
                }
            } else if (mode == 13) {
                let nd = al_wrap((depth - 1));
                if (nd == al_wrap((bdepth + 1))) {
                    xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 0, true, xal_xif_push_tok(acc, ")!cap"))
                } else {
                    (None, true)
                }
            } else if (mode == 2) {
                let nd = al_wrap((depth - 1));
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, (if (nd == bdepth) { 0 } else { 2 }), may_if, xal_xif_push_tok(acc, ")"))
            } else if (mode == 6) {
                let nd = al_wrap((depth - 1));
                if (nd == al_wrap((bdepth + 1))) {
                    xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 7, may_if, xal_xif_push_tok(acc, ")"))
                } else {
                    xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 6, may_if, xal_xif_push_tok(acc, ")"))
                }
            } else if (mode == 9) {
                let nd = al_wrap((depth - 1));
                if (nd == al_wrap((bdepth + 1))) {
                    xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 10, may_if, xal_xif_push_tok(acc, ")"))
                } else {
                    xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 9, may_if, xal_xif_push_tok(acc, ")"))
                }
            } else {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), bdepth, 0, may_if, acc)
            }
        } else {
            let e = xal_prescan_atom_end(s, i, n);
            if ((e < n) &&
                ((al_at(s, e) == 124) ||
                    (al_at(s, e) == 92) ||
                    ((al_at(s, e) < 32) && (!((al_at(s, e) == 9) || (al_at(s, e) == 10) || (al_at(s, e) == 13)))))) {
                (None, true)
            } else if (((c == 100) || (c == 68)) && al_truthy(xal_mac_match_at_p(s, i, n))) {
                (None, true)
            } else if ((al_wrap((e - i)) == 6) &&
                ((c == 118) || (c == 86)) &&
                (string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) == "values")) {
                (None, true)
            } else if (depth == bdepth) {
                xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
            } else if (mode == 1) {
                let tok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if (tok == "defmacro") {
                    (None, true)
                } else if ((tok == "struct") ||
                    (tok == "defstruct") ||
                    (tok == "data") ||
                    (tok == "type") ||
                    (tok == "export") ||
                    (tok == "import") ||
                    (tok == "extern-c") ||
                    (tok == "export-c") ||
                    (tok == "trait") ||
                    (tok == "impl")) {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 2, true, xal_xif_push_tok(xal_xif_push_tok(acc, "("), tok))
                } else if (tok == "module") {
                    if (bdepth > 0) {
                        (None, true)
                    } else {
                        xal_iface_hdr_loop(s, e, n, depth, bdepth, 3, true, xal_xif_push_tok(xal_xif_push_tok(acc, "("), tok))
                    }
                } else if ((tok == "def") || (tok == "defun")) {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 4, may_if, xal_xif_push_tok(xal_xif_push_tok(acc, "("), "def"))
                } else {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
                }
            } else if (mode == 2) {
                xal_iface_hdr_loop(s, e, n, depth, bdepth, 2, may_if, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
            } else if (mode == 3) {
                xal_iface_hdr_loop(s, e, n, depth, 1, 0, true, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
            } else if (mode == 4) {
                xal_iface_hdr_loop(s, e, n, depth, bdepth, 5, may_if, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
            } else if (mode == 5) {
                let tok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if (tok == "nil") {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 7, may_if, xal_xif_push_tok(acc, "nil"))
                } else {
                    (None, true)
                }
            } else if (mode == 6) {
                let ptok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                xal_iface_hdr_loop(s, e, n, depth, bdepth, 6, (if al_truthy(may_if) { may_if } else { ((c == 33) || (ptok == "&rest")) }), xal_xif_push_tok(acc, ptok))
            } else if (mode == 7) {
                if ((al_wrap((e - i)) == 2) && (c == 45) && (al_at(s, al_wrap((i + 1))) == 62)) {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 8, true, xal_xif_push_tok(acc, "->"))
                } else if ((c == 33) && (al_wrap((e - i)) >= 2)) {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, true, xal_xif_push_tok(acc, concat("!cap:", string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))))
                } else {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
                }
            } else if (mode == 8) {
                xal_iface_hdr_loop(s, e, n, depth, bdepth, 10, true, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
            } else if (mode == 9) {
                xal_iface_hdr_loop(s, e, n, depth, bdepth, 9, true, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
            } else if (mode == 10) {
                if ((c == 33) && (al_wrap((e - i)) >= 2)) {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, true, xal_xif_push_tok(acc, concat("!cap:", string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))))
                } else {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
                }
            } else if (mode == 11) {
                if ((c == 33) && (al_wrap((e - i)) >= 2)) {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 13, true, xal_xif_push_tok(xal_xif_push_tok(acc, "(!cap"), string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
                } else {
                    xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
                }
            } else if (mode == 12) {
                xal_iface_hdr_loop(s, e, n, depth, bdepth, 12, true, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
            } else if (mode == 13) {
                xal_iface_hdr_loop(s, e, n, depth, bdepth, 13, true, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
            } else {
                xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
            }
        }
    }
}

/// Compute a conservative XIF1 header cache key (falling back to full-h16 on defmacro/escapes) plus may-have-iface flag.
pub fn xal_iface_header_key(src: Val, full_h16: Val) -> Val {
    if src.is_none() {
        (full_h16, true)
    } else {
        let n = src.len();
        let (hdr_h16, may_if) = xal_iface_hdr_loop(src, xal_skip_shebang(src, n), n, 0, 0, 0, None, None);
        if (!al_truthy(may_if)) {
            ("", None)
        } else if hdr_h16.is_none() {
            (full_h16, true)
        } else {
            (hdr_h16, true)
        }
    }
}

/// Probe HMAC-authenticated .xif interface files (using header-key to skip body-only edits and keeping hit bytes) and enqueue 'iface' jobs for misses.
// !caps: (!fs-ro !try)
pub fn xal_xif_collect_loop_with(orig_paths: Val, paths: Val, hashes: Val, sizes: Val, idx: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, src_map: Val, jobs_rev: Val, out_rev: Val) -> Val {
    if paths.is_none() {
        (reverse(jobs_rev), reverse(out_rev))
    } else {
        let p = head(paths);
        let h16 = head(hashes);
        let cached_src = (if al_truthy(src_map) { src_map.get(idx) } else { None });
        let src = (if al_truthy(cached_src) { cached_src } else { xal_read_matching_source(p, h16) });
        let (xif_key, may_if) = xal_iface_header_key(src, h16);
        if ((!src.is_none()) && (!al_truthy(may_if))) {
            xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, jobs_rev, cons(None, out_rev))
        } else {
            let xp = xal_xif_path(cache_dir, comp_key, xif_key);
            let txt = xal_read_authentic(secret, xp);
            if al_truthy(txt) {
                xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, jobs_rev, cons(cons(sym("hit"), txt), out_rev))
            } else {
                let job = vec![
                    sym("iface"),
                    compiler_bin,
                    p,
                    None,
                    vec![cache_dir, idx, h16, head(orig_paths)],
                    xp,
                    head(sizes),
                    secret
                ];
                xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, cons(job, jobs_rev), cons(cons(sym("miss"), xp), out_rev))
            }
        }
    }
}

/// Probe HMAC-authenticated .xif interface files (skipping provably empty interfaces) and enqueue 'iface' jobs for misses.
// !caps: (!fs-ro !try)
pub fn xal_xif_collect_loop(orig_paths: Val, paths: Val, hashes: Val, sizes: Val, idx: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, jobs_rev: Val, out_rev: Val) -> Val {
    xal_xif_collect_loop_with(orig_paths, paths, hashes, sizes, idx, comp_key, cache_dir, compiler_bin, secret, None, jobs_rev, out_rev)
}

/// Authenticate and parse every unit's .xif interface file (reusing already-authenticated hit bytes) into an index->interface map.
// !caps: (!fs-ro !try)
pub fn xal_xif_load_all(xps: Val, secret: Val, idx: Val, acc: Val) -> Val {
    if xps.is_none() {
        (acc, None)
    } else {
        let xp = head(xps);
        if xp.is_none() {
            xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, vec![None, None, None]))
        } else if (pairp(xp) && al_eq(head(xp), sym("hit"))) {
            let (rec, perr) = xal_xif_parse(tail(xp));
            if al_truthy(perr) {
                (None, concat(perr, ": cached interface"))
            } else {
                xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, rec))
            }
        } else {
            let path = (if pairp(xp) { tail(xp) } else { xp });
            let txt = xal_read_authentic(secret, path);
            if txt.is_none() {
                (None, concat("Cannot read module interface: ", path))
            } else {
                let (rec, perr) = xal_xif_parse(txt);
                if al_truthy(perr) {
                    (None, concat(perr, ": ", path))
                } else {
                    xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, rec))
                }
            }
        }
    }
}

/// Test whether `s` occurs in a list of strings (used to skip a generic struct/data's own type parameters).
pub fn xal_xif_str_in_list(s: String, xs: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if (stringp(head(xs)) && (s == head(xs))) {
        true
    } else {
        xal_xif_str_in_list(s, tail(xs))
    }
}

/// Test whether trigger owner list `idxs` includes any sibling unit index other than `self`.
pub fn xal_xif_has_sib_idx(idxs: XalIntList, self_: i64) -> bool {
    if idxs.is_none() {
        None
    } else if (!(head(idxs) == self_)) {
        true
    } else {
        xal_xif_has_sib_idx(tail(idxs), self_)
    }
}

/// Test whether any non-type-parameter symbol in `syms` triggers a sibling unit's metas in `tmap`.
pub fn xal_xif_syms_hit_sib(syms: XalStrList, tparams: Val, self_: i64, tmap: HashMap<String, XalIntList>) -> bool {
    if syms.is_none() {
        None
    } else {
        let tok = head(syms);
        if ((!(al_truthy(xal_xif_str_in_list(tok, tparams)))) &&
            al_truthy(xal_xif_has_sib_idx(xal_xif_trig_idxs(tok, tmap), self_))) {
            true
        } else {
            xal_xif_syms_hit_sib(tail(syms), tparams, self_, tmap)
        }
    }
}

/// Find the byte index of the last `/` in `s` (or -1 when absent) to derive generated constructor names.
pub fn xal_xif_last_slash(s: String, i: i64, n: i64, last: i64) -> i64 {
    if (i >= n) {
        last
    } else {
        xal_xif_last_slash(s, al_wrap((i + 1)), n, (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Derive the generated constructor name (`make-<s>` or `<mod>/make-<s>`) for struct name `nstr`.
pub fn xal_xif_struct_ctor_name(nstr: String) -> String {
    let sl = xal_xif_last_slash(nstr, 0, nstr.len(), -1);
    if (sl < 0) {
        concat("make-", nstr)
    } else {
        concat((&nstr[0..al_wrap((sl + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "make-", (&nstr[al_wrap((sl + 1))..nstr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Find the 2-arity constructor stub text for `ctor` in a unit's parsed XIF1 `S` records, or nil.
pub fn xal_xif_find_ctor2_stub(sigs: XalVecList, ctor: String) -> Val {
    if sigs.is_none() {
        None
    } else {
        let sg = head(sigs);
        if ((al_at(sg, 0) == ctor) && (al_at(sg, 1) == 2)) {
            al_at(sg, 2)
        } else {
            xal_xif_find_ctor2_stub(tail(sigs), ctor)
        }
    }
}

/// Detect a 1-field struct `(struct S (x T))` that phase 1 misparsed as 2 untyped fields because `T` is a sibling type:
/// its generated 2-arg constructor stub `(def make-s (x t) ...)` carries the candidate type name `t` as its 2nd param.
pub fn xal_xif_one_field_hit_sib(nstr: String, sigs: XalVecList, tparams: Val, self_: i64, tmap: HashMap<String, XalIntList>) -> bool {
    let stub = xal_xif_find_ctor2_stub(sigs, xal_xif_struct_ctor_name(nstr));
    if stub.is_none() {
        None
    } else {
        let r = try_parse_lisp(stub);
        if (!(al_eq(al_at(r, 0), sym("ok")))) {
            None
        } else {
            let fs = al_at(r, 1);
            let f = (if pairp(fs) { head(fs) } else { None });
            let ps = (if (pairp(f) && pairp(tail(f)) && pairp(tail(tail(f)))) { nth(2, f) } else { None });
            let p2 = (if (pairp(ps) && pairp(tail(ps))) { head(tail(ps)) } else { None });
            if (symbolp(p2) && (!p2.is_none())) {
                let tok = string_downcase(p2.to_string());
                if (!(al_truthy(xal_xif_str_in_list(tok, tparams)))) {
                    xal_xif_has_sib_idx(xal_xif_trig_idxs(tok, tmap), self_)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Test whether one `__xa_struct_meta` or `__xa_data_meta` string references any sibling meta trigger in `tmap`.
pub fn xal_xif_sd_meta_needs_p(m: String, sigs: XalVecList, self_: i64, tmap: HashMap<String, XalIntList>) -> bool {
    if al_truthy(string_eq_at(m, 0, "(__xa_struct_meta")) {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")))) {
            true
        } else {
            let fs = al_at(r, 1);
            let f = (if pairp(fs) { head(fs) } else { None });
            let nstr = (if (pairp(f) && pairp(tail(f)) && stringp(nth(1, f))) { nth(1, f) } else { "" });
            let nf = (if (pairp(f) && pairp(tail(tail(f))) && numberp(nth(2, f))) { nth(2, f) } else { 0 });
            let ftypes = (if (pairp(f) && pairp(tail(tail(tail(f))))) { nth(3, f) } else { None });
            let rawftypes = (if (pairp(f) && pairp(tail(tail(tail(tail(tail(f))))))) { nth(5, f) } else { None });
            let tparams = (if (pairp(f) && pairp(tail(tail(tail(tail(tail(tail(f)))))))) { nth(6, f) } else { None });
            if al_truthy(xal_xif_syms_hit_sib(xal_xif_syms_loop(vec![rawftypes], None), tparams, self_, tmap)) {
                true
            } else {
                if (nf == 2) {
                    if (ftypes == vec![0, 0]) {
                        if (rawftypes == vec![0, 0]) {
                            xal_xif_one_field_hit_sib(nstr, sigs, tparams, self_, tmap)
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
        }
    } else if al_truthy(string_eq_at(m, 0, "(__xa_data_meta")) {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")))) {
            true
        } else {
            let fs = al_at(r, 1);
            let f = (if pairp(fs) { head(fs) } else { None });
            let tparams = (if (pairp(f) && pairp(tail(tail(tail(tail(tail(f))))))) { nth(5, f) } else { None });
            let rawvars = (if (pairp(f) && pairp(tail(tail(tail(tail(tail(tail(f)))))))) { nth(6, f) } else { None });
            xal_xif_syms_hit_sib(xal_xif_syms_loop(vec![rawvars], None), tparams, self_, tmap)
        }
    } else {
        None
    }
}

/// Scan a unit's phase-1 metas to decide whether any own struct/data meta depends on a sibling meta trigger.
pub fn xal_xif_sd_needs_refine_loop(metas: XalStrList, sigs: XalVecList, self_: i64, tmap: HashMap<String, XalIntList>) -> bool {
    if metas.is_none() {
        None
    } else if al_truthy(xal_xif_sd_meta_needs_p(head(metas), sigs, self_, tmap)) {
        true
    } else {
        xal_xif_sd_needs_refine_loop(tail(metas), sigs, self_, tmap)
    }
}

/// Gate interface phase 2: true only when unit `self` defines a struct/data whose field types mention a sibling trigger.
pub fn xal_xif_sd_needs_refine_p(self_: i64, rec: Vec<Val>, ictx: Vec<Val>) -> bool {
    xal_xif_sd_needs_refine_loop(al_at(rec, 1), al_at(rec, 2), self_, al_at(ictx, 1))
}

/// Polynomial ADT name hash mod 100000 seeded with 7, mirroring the compiler's xa-data-str-hash over the name bytes.
pub fn xal_dbase_hash(s: String, i: i64, n: i64, acc: i64) -> i64 {
    if (i >= n) {
        acc
    } else {
        xal_dbase_hash(s, al_wrap((i + 1)), n, al_mod(al_wrap((al_wrap((acc * 31)) + al_at(s, i))), 100000))
    }
}

/// First free 64-tag slot base at or after hash slot `h` (wrapping), mirroring xa-data-alloc-base-loop; -1 if exhausted.
pub fn xal_dbase_alloc(h: i64, cnt: i64, taken: XalIdxSet) -> i64 {
    if (cnt >= 100000) {
        -1
    } else {
        let base = al_wrap((1000 + al_wrap((h * 64))));
        if taken.contains_key(base) {
            xal_dbase_alloc(al_mod(al_wrap((h + 1)), 100000), al_wrap((cnt + 1)), taken)
        } else {
            base
        }
    }
}

/// (name . base) of an XIF1 `__xa_data_meta` or private `__xa_data_base` metadata text, or nil for any other meta.
pub fn xal_dbase_meta_nb(m: String) -> Val {
    if (!(al_truthy(string_eq_at(m, 0, "(__xa_data_meta")) ||
        al_truthy(string_eq_at(m, 0, "(__xa_data_base")))) {
        None
    } else {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")))) {
            None
        } else {
            let fs = al_at(r, 1);
            let f = (if pairp(fs) { head(fs) } else { None });
            if (pairp(f) && pairp(tail(f)) && pairp(tail(tail(f))) && stringp(nth(1, f)) && numberp(nth(2, f))) {
                cons(nth(1, f), nth(2, f))
            } else {
                None
            }
        }
    }
}

/// Allocate one unit's data metas (declaration order) against the bases already taken; returns
/// (vec taken pin-items-rev mismatch) where mismatch is true when any allocated base differs from the interface's.
pub fn xal_dbase_unit(metas: XalStrList, taken: XalIdxSet, items: XalStrList, mismatch: bool) -> Vec<Val> {
    if metas.is_none() {
        vec![taken, items, mismatch]
    } else {
        let nb = xal_dbase_meta_nb(head(metas));
        if nb.is_none() {
            xal_dbase_unit(tail(metas), taken, items, mismatch)
        } else {
            let nm = string_downcase(head(nb));
            let cb = xal_dbase_alloc(xal_dbase_hash(nm, 0, nm.len(), 7), 0, taken);
            xal_dbase_unit(tail(metas), map_put(taken, cb, true), cons(concat("(xif-meta (__xa_data_base ", format_sexp(nm), " ", cb.to_string(), "))"), items), (if al_truthy(mismatch) { mismatch } else { (!(cb == tail(nb))) }))
        }
    }
}

/// Replay the whole-program tag-base allocation over units 0..n-1 in manifest order; a unit whose isolated interface
/// bases differ gets pins for ALL its data types.
pub fn xal_dbase_pins_loop(i: i64, n: i64, imap: XalIdxVecMap, taken: XalIdxSet, pins: XalIdxStrMap) -> XalIdxStrMap {
    if (i >= n) {
        pins
    } else {
        let rec = imap.get(i);
        let r = xal_dbase_unit((if rec.is_none() { None } else { al_at(rec, 1) }), taken, None, None);
        xal_dbase_pins_loop(al_wrap((i + 1)), n, imap, al_at(r, 0), if al_truthy(al_at(r, 2)) {
            map_put(pins, i, string_join(reverse(al_at(r, 1)), " "))
        } else {
            pins
        })
    }
}

/// Unit index -> space-joined `(xif-meta (__xa_data_base ...))` pin items for every unit whose phase-1 interface bases
/// are not the whole-program ones (empty map in the common no-collision case).
pub fn xal_dbase_pins(imap: XalIdxVecMap, n: i64) -> XalIdxStrMap {
    xal_dbase_pins_loop(0, n, imap, HashMap::new(), HashMap::new())
}

/// Splice pin items into a "(item ...)\n" interface item list (creating the list when it is empty).
pub fn xal_xif_items_with_pins(txt: String, pin: String) -> String {
    if (pin.len() == 0) {
        txt
    } else if (txt.len() == 0) {
        concat("(", pin, ")\n")
    } else {
        concat((&txt[0..al_wrap((txt.len() - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), " ", pin, ")\n")
    }
}

/// Interface context extended with the unit index -> pin items map (slot 5) for object compiles.
pub fn xal_xif_with_pins(ictx: Vec<Val>, pins: XalIdxStrMap) -> Vec<Val> {
    vec![al_at(ictx, 0), al_at(ictx, 1), al_at(ictx, 2), al_at(ictx, 3), al_at(ictx, 4), pins]
}

/// Pin items of unit `idx` from an interface context ("" when the context carries none).
pub fn xal_xif_pin_for(ictx: Vec<Val>, idx: i64) -> String {
    let pm = al_vec_get_or(ictx, 5, None);
    if pm.is_none() {
        ""
    } else {
        al_map_get_or(pm, idx, "")
    }
}

/// Plan one interface re-derivation round. Mode 'pin re-derives every pinned unit from its pins alone (its isolated
/// phase-1 interface with whole-program ADT tag bases, never sibling metas); mode 'rest re-derives every unit whose
/// struct/data metas reference a sibling trigger or that imports sibling modules and publishes an interface, skipping
/// units whose effective item string is unchanged from `prev-items`. Returns (values jobs plan next-prev-items).
// !caps: (!fs-ro !try)
pub fn xal_xif_refine_plan(idx: Val, mode: Val, pins: Val, imap: Val, ictx: Val, sums: Val, orig_paths: Val, paths: Val, hashes: Val, sizes: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, src_map: Val, prev_items: Val, jobs: Val, plan: Val) -> Val {
    if paths.is_none() {
        (reverse(jobs), reverse(plan), prev_items)
    } else {
        let rec = imap.get(idx);
        let sum_2 = head(sums);
        let pin = al_map_get_or(pins, idx, "");
        let has_iface = if al_truthy(rec) {
            ((!(al_at(rec, 1)).is_none()) || (!(al_at(rec, 2)).is_none()))
        } else {
            None
        };
        let needs_sib = if (!(al_eq(mode, sym("pin")))) {
            if al_truthy(rec) {
                al_or(
                    xal_xif_sd_needs_refine_p(idx, rec, ictx),
                    || (if al_truthy(has_iface) { ((al_at(sum_2, 6)).len() > 0) } else { None })
                )
            } else {
                None
            }
        } else {
            None
        };
        let sib = if al_truthy(needs_sib) {
            xal_xif_meta_text_for(idx, al_at(sum_2, 5), al_at(sum_2, 10), al_at(sum_2, 6), ictx)
        } else {
            ""
        };
        let items = (if al_eq(mode, sym("pin")) { xal_xif_items_with_pins("", pin) } else { (if (sib.len() == 0) { "" } else { xal_xif_items_with_pins(sib, pin) }) });
        let unchanged = (
            (!(al_eq(mode, sym("pin")))) &&
            ((items.len() > 0) && (al_map_get_or(prev_items, idx, "") == items))
        );
        if ((items.len() == 0) || al_truthy(unchanged)) {
            xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, jobs, plan)
        } else {
            let p = head(paths);
            let h16 = head(hashes);
            let cached_src = (if al_truthy(src_map) { src_map.get(idx) } else { None });
            let src = (if al_truthy(cached_src) { cached_src } else { xal_read_matching_source(p, h16) });
            let nprev = (if al_eq(mode, sym("pin")) { prev_items } else { map_put(prev_items, idx, items) });
            let (hkey, _may) = xal_iface_header_key(src, h16);
            let xp = xal_xif_path(cache_dir, comp_key, xal_hash16_multi(vec!["xifr3", hkey, items]));
            let txt = xal_read_authentic(secret, xp);
            if al_truthy(txt) {
                xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, nprev, jobs, cons(cons(idx, cons(sym("hit"), txt)), plan))
            } else {
                xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, nprev, cons(
                    vec![
                        sym("iface"),
                        compiler_bin,
                        p,
                        items,
                        vec![cache_dir, idx, h16, head(orig_paths)],
                        xp,
                        head(sizes),
                        secret
                    ],
                    jobs
                ), cons(cons(idx, cons(sym("miss"), xp)), plan))
            }
        }
    }
}

/// Parse every planned refined interface (authenticating misses just written) into the index->interface map,
/// tracking whether any unit's parsed interface changed.
// !caps: (!fs-ro !try)
pub fn xal_xif_refine_load(plan: Val, imap: Val, secret: Val, changed: Val) -> Val {
    if plan.is_none() {
        (imap, None, changed)
    } else {
        let idx = head(head(plan));
        let ent = tail(head(plan));
        let txt = (if al_eq(head(ent), sym("hit")) { tail(ent) } else { xal_read_authentic(secret, tail(ent)) });
        if txt.is_none() {
            (None, concat("Cannot read refined module interface: ", tail(ent)), None)
        } else {
            let (rec, perr) = xal_xif_parse(txt);
            if al_truthy(perr) {
                (None, concat(perr, ": refined interface"), None)
            } else {
                let old = imap.get(idx);
                xal_xif_refine_load(tail(plan), map_put(imap, idx, rec), secret, (if al_truthy(changed) { changed } else { (!(old == rec)) }))
            }
        }
    }
}

/// Run one planned interface re-derivation round (`mode` 'pin or 'rest) and load its interfaces into `imap`.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_xif_refine_round(mode: Val, pins: Val, imap: Val, ictx: Val, sums: Val, orig_paths: Val, paths: Val, hashes: Val, sizes: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, src_map: Val, prev_items: Val, nw: Val) -> Val {
    let (jobs, plan, nprev) = xal_xif_refine_plan(0, mode, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, None, None);
    if plan.is_none() {
        (imap, None, None, nprev)
    } else {
        let jerr = xal_run_compile_jobs(jobs, nw);
        if al_truthy(jerr) {
            (None, jerr, None, nprev)
        } else {
            let (imap2, lerr, changed) = xal_xif_refine_load(plan, imap, secret, None);
            (imap2, lerr, changed, nprev)
        }
    }
}

/// Fixed-point sibling-interface refinement loop converging multi-hop cross-unit imports and alias chains; fails closed if max-rounds is reached while still changing.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_xif_refine_fp(round: Val, max_rounds: Val, pins: Val, imap: Val, ictx: Val, sums: Val, orig_paths: Val, paths: Val, hashes: Val, sizes: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, src_map: Val, prev_items: Val, nw: Val) -> Val {
    if (round >= max_rounds) {
        (None, concat("Link error: XIF1 interface refinement did not converge within ", max_rounds.to_string(), " rounds"))
    } else {
        let (imap1, err, changed, nprev) = xal_xif_refine_round(sym("rest"), pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, nw);
        if al_truthy(err) {
            (None, err)
        } else if (!al_truthy(changed)) {
            (imap1, None)
        } else {
            xal_xif_refine_fp(al_wrap((round + 1)), max_rounds, pins, imap1, xal_xif_context(imap1, xal_list_len(paths), HashMap::new()), sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, nprev, nw)
        }
    }
}

/// Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields and sibling imports without
/// sibling `type` aliases, struct names, or module interfaces, while its compile sees them; re-derive such interfaces to
/// a fixed point with exactly the sibling metas the unit's compile receives so dependents get the same raw-f64/raw-i64
/// layout, single-field arity, and qualified imported types. When some unit's isolated ADT tag bases are not the
/// whole-program ones, a pins-only round first gives every unit its whole-program bases, so refinement never collides.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_xif_refine(imap: Val, ictx: Val, sums: Val, orig_paths: Val, paths: Val, hashes: Val, sizes: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, src_map: Val, nw: Val) -> Val {
    let n = xal_list_len(paths);
    let max_rounds = (if (n < 8) { 12 } else { al_wrap((n + 4)) });
    let pins = xal_dbase_pins(imap, n);
    if (pins.len() == 0) {
        xal_xif_refine_fp(0, max_rounds, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, HashMap::new(), nw)
    } else {
        let (imap1, perr, _ch, _np) = xal_xif_refine_round(sym("pin"), pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, HashMap::new(), nw);
        if al_truthy(perr) {
            (None, perr)
        } else {
            xal_xif_refine_fp(0, max_rounds, pins, imap1, xal_xif_context(imap1, n, HashMap::new()), sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, HashMap::new(), nw)
        }
    }
}

/// Ensure every module's interface exists (compile misses in parallel) and load them: (values imap err)
// !caps: (!io !fs !exec !actors !try)
pub fn xal_ensure_ifaces(orig_paths: XalStrList, paths: XalStrList, hashes: XalStrList, sizes: XalIntList, comp_key: String, cache_dir: String, compiler_bin: String, secret: String, workers: i64) -> Val {
    let (jobs, xps) = xal_xif_collect_loop(orig_paths, paths, hashes, sizes, 0, comp_key, cache_dir, compiler_bin, secret, None, None);
    let jerr = xal_run_compile_jobs(jobs, workers);
    if al_truthy(jerr) {
        (None, jerr)
    } else {
        let (imap, lerr) = xal_xif_load_all(xps, secret, 0, HashMap::new());
        if al_truthy(lerr) {
            (None, lerr)
        } else {
            let derr = xal_xif_dup_check(0, xps.len(), imap, orig_paths, HashMap::new());
            if al_truthy(derr) {
                (None, derr)
            } else {
                (imap, None)
            }
        }
    }
}

/// A struct/data type name may be defined by exactly one module: two modules
/// defining the same name with different layouts would silently share the type
/// tag and confuse every cross-module accessor. Modules that only USE a type
/// carry no meta for it, so they are unaffected.
/// Unescape the first double-quoted string literal in an XIF1 'M' metadata S-expression.
pub fn xal_xif_meta_name_loop(m: String, i: i64, n: i64, start: i64, acc: XalStrList) -> Val {
    if (i >= n) {
        None
    } else if (al_at(m, i) == 34) {
        bytes_concat(reverse(cons((&m[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    } else if (al_at(m, i) == 92) {
        if (al_wrap((i + 1)) >= n) {
            None
        } else {
            let c = al_at(m, al_wrap((i + 1)));
            let rep = (if (c == 110) { "\n" } else { (if (c == 116) { "\t" } else { (if (c == 114) { "\r" } else { (if (c == 34) { "\"" } else { (if (c == 92) { "\\" } else { (&m[al_wrap((i + 1))..al_wrap((i + 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }) }) }) }) });
            xal_xif_meta_name_loop(m, al_wrap((i + 2)), n, al_wrap((i + 2)), cons(rep, cons((&m[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    } else {
        xal_xif_meta_name_loop(m, al_wrap((i + 1)), n, start, acc)
    }
}

/// Extract the double-quoted struct/data type name from an XIF1 'M' metadata S-expression.
pub fn xal_xif_meta_name(m: String) -> Val {
    let q1 = string_find(m, "\"", 0);
    if (q1 >= 0) {
        xal_xif_meta_name_loop(m, al_wrap((q1 + 1)), m.len(), al_wrap((q1 + 1)), None)
    } else {
        None
    }
}

/// Duplicate-detection kind and display name of one XIF1 'M' metadata record: a module, a struct/data/trait type
/// name, or a (trait, type) impl pair, which two units must never both provide.
pub fn xal_xif_meta_dup_key(m: String) -> Val {
    if al_truthy(string_eq_at(m, 0, "(__xa_impl_meta")) {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")))) {
            None
        } else {
            let fs = al_at(r, 1);
            if (!pairp(fs)) {
                None
            } else {
                let f = head(fs);
                if (pairp(f) && (xal_list_len(f) >= 3) && stringp(nth(1, f)) && stringp(nth(2, f))) {
                    cons("impl", concat(nth(1, f), " for ", nth(2, f)))
                } else {
                    None
                }
            }
        }
    } else {
        let nm = xal_xif_meta_name(m);
        if nm.is_none() {
            None
        } else {
            cons((if al_truthy(string_eq_at(m, 0, "(__xa_mod_meta")) { "mod" } else { "typ" }), nm)
        }
    }
}

/// Message prefix naming what a cross-unit metadata collision duplicates.
pub fn xal_xif_dup_kind_msg(kind: String) -> String {
    if (kind == "mod") {
        "Link error: duplicate module "
    } else if (kind == "impl") {
        "Link error: duplicate impl of trait "
    } else {
        "Link error: duplicate struct/data type "
    }
}

/// Check one unit's module, struct/data/trait type, and impl metadata entries against previously seen owners to
/// reject cross-file module, type, or (trait, type) impl collisions.
pub fn xal_xif_dup_metas(ms: XalStrList, idx: i64, paths: XalStrList, seen: XalIntMap) -> (Val, XalIntMap) {
    if ms.is_none() {
        cons(None, seen)
    } else {
        let m = head(ms);
        let kn = xal_xif_meta_dup_key(m);
        if kn.is_none() {
            xal_xif_dup_metas(tail(ms), idx, paths, seen)
        } else {
            let key = concat(head(kn), ":", tail(kn));
            let prev = seen.get(key);
            if ((!prev.is_none()) && (!(prev == idx))) {
                cons(
                    concat(xal_xif_dup_kind_msg(head(kn)), tail(kn), " defined in both ", nth(prev, paths), " and ", nth(idx, paths)),
                    seen
                )
            } else {
                xal_xif_dup_metas(tail(ms), idx, paths, map_put(seen, key, idx))
            }
        }
    }
}

/// `((method . trait) ...)` of every method the `__xa_trait_meta` records of one unit declare.
pub fn xal_xif_trait_methods_of(ms: XalStrList, acc: Vec<Val>) -> Vec<Val> {
    if ms.is_none() {
        acc
    } else {
        let m = head(ms);
        let r = (if al_truthy(string_eq_at(m, 0, "(__xa_trait_meta")) { try_parse_lisp(m) } else { None });
        let f = if ((!r.is_none()) && al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1))) {
            head(al_at(r, 1))
        } else {
            None
        };
        xal_xif_trait_methods_of(tail(ms), if (pairp(f) && (xal_list_len(f) == 5) && stringp(nth(1, f))) {
            xal_xif_trait_meth_names(nth(4, f), nth(1, f), acc)
        } else {
            acc
        })
    }
}

/// Pairs each method name of one trait record's method list with the trait name.
pub fn xal_xif_trait_meth_names(ms: Val, tname: String, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(ms)) {
        acc
    } else {
        xal_xif_trait_meth_names(tail(ms), tname, if (pairp(head(ms)) && stringp(head(head(ms)))) {
            cons(cons(head(head(ms)), tname), acc)
        } else {
            acc
        })
    }
}

/// Names of a unit's packed public top-level definitions (an XSG8 summary's u32-length-prefixed name and u32 arity
/// pairs), untyped functions included.
pub fn xal_top_ord_names(tbin: String, pos: i64, n: i64, acc: XalStrList) -> XalStrList {
    if (pos >= n) {
        acc
    } else {
        let (nm, p1) = xal_read_str_at(tbin, pos);
        xal_top_ord_names(tbin, al_wrap((p1 + 4)), n, cons(nm, acc))
    }
}

/// Records unit `idx` as an owner of every name in `names`.
pub fn xal_xif_add_owners(names: XalStrList, idx: i64, owners: HashMap<String, XalIntList>) -> HashMap<String, XalIntList> {
    if names.is_none() {
        owners
    } else {
        xal_xif_add_owners(tail(names), idx, map_put(owners, head(names), cons(idx, al_map_get_or(owners, head(names), None))))
    }
}

/// Names of the XIF1 `S` signatures of one unit: its typed functions and the generated struct / ADT helpers
/// (`make-foo`, `foo-p`, `foo-x`, `foo-with-x`, constructors and accessors).
pub fn xal_xif_sig_names(sigs: XalVecList, acc: XalStrList) -> XalStrList {
    if sigs.is_none() {
        acc
    } else {
        xal_xif_sig_names(tail(sigs), cons(al_at(head(sigs), 0), acc))
    }
}

/// Owner map of every name some unit defines for its siblings: XIF1 `S` signatures and, from the XSG8 summaries,
/// every public top-level definition.
pub fn xal_xif_owner_map(i: i64, n: i64, imap: XalIdxVecMap, sums: XalVecList, owners: HashMap<String, XalIntList>) -> Val {
    if (i >= n) {
        owners
    } else {
        let o1 = xal_xif_add_owners(xal_xif_sig_names(al_at(imap.get(i), 2), None), i, owners);
        let tbin = (if pairp(sums) { al_at(head(sums), 4) } else { "" });
        let o2 = if (tbin.len() == 0) {
            o1
        } else {
            xal_xif_add_owners(xal_top_ord_names(tbin, 0, tbin.len(), None), i, o1)
        };
        xal_xif_owner_map(al_wrap((i + 1)), n, imap, (if pairp(sums) { tail(sums) } else { None }), o2)
    }
}

/// First owner of `nm` other than unit `self`, or -1.
pub fn xal_xif_other_owner(ixs: XalIntList, self_: i64) -> i64 {
    if ixs.is_none() {
        -1
    } else if (!(head(ixs) == self_)) {
        head(ixs)
    } else {
        xal_xif_other_owner(tail(ixs), self_)
    }
}

/// Checks the trait methods of unit `i` against every definition of the other units, every user macro (macros
/// expand across all units through the shared macro prelude and per-unit wave expansion), and every unqualified
/// top-level import (`iowners`, which binds a module member in unqualified call position and captures the method).
pub fn xal_xif_trait_collide_unit(ms: Vec<Val>, i: i64, owners: HashMap<String, XalIntList>, mowners: HashMap<String, i64>, iowners: HashMap<String, i64>, paths: XalStrList) -> Val {
    if ms.is_none() {
        None
    } else {
        let m = head(head(ms));
        let k = al_map_get_or(mowners, m, -1);
        let q = al_map_get_or(iowners, m, -1);
        let j = xal_xif_other_owner(al_map_get_or(owners, m, None), i);
        if (k >= 0) {
            concat("Link error: trait method ", m, " of trait ", tail(head(ms)), " (in ", nth(i, paths), ") collides with the definition of macro ", m, " in ", nth(k, paths))
        } else if (q >= 0) {
            concat("Link error: trait method ", m, " of trait ", tail(head(ms)), " (in ", nth(i, paths), ") collides with imported name ", m, " in ", nth(q, paths))
        } else if (j >= 0) {
            concat("Link error: trait method ", m, " of trait ", tail(head(ms)), " (in ", nth(i, paths), ") collides with the definition of ", m, " in ", nth(j, paths))
        } else {
            xal_xif_trait_collide_unit(tail(ms), i, owners, mowners, iowners, paths)
        }
    }
}

/// Trait methods resolve by head name in every unit that sees the trait, so a method named like a function another
/// unit defines (a struct or ADT helper, a typed or untyped public function), like a user macro of any wave in any
/// unit (`mowners`), or like an unqualified top-level import (`iowners`) would capture calls. Rejects every such pair
/// across the whole manifest, independent of which interfaces each unit pulls.
pub fn xal_xif_trait_collide_check_with(imap: XalIdxVecMap, sums: XalVecList, n: i64, paths: XalStrList, mowners: HashMap<String, i64>, iowners: HashMap<String, i64>) -> Val {
    let owners = xal_xif_owner_map(0, n, imap, sums, HashMap::new());
    xal_xif_trait_collide_loop(0, n, imap, owners, mowners, iowners, paths)
}

/// Wrapper for `xal-xif-trait-collide-check-with` with no unqualified import owners.
pub fn xal_xif_trait_collide_check(imap: XalIdxVecMap, sums: XalVecList, n: i64, paths: XalStrList, mowners: HashMap<String, i64>) -> Val {
    xal_xif_trait_collide_check_with(imap, sums, n, paths, mowners, HashMap::new())
}

/// Walks every unit's trait records for `xal-xif-trait-collide-check-with`.
pub fn xal_xif_trait_collide_loop(i: i64, n: i64, imap: XalIdxVecMap, owners: HashMap<String, XalIntList>, mowners: HashMap<String, i64>, iowners: HashMap<String, i64>, paths: XalStrList) -> Val {
    if (i >= n) {
        None
    } else {
        let e = xal_xif_trait_collide_unit(xal_xif_trait_methods_of(al_at(imap.get(i), 1), None), i, owners, mowners, iowners, paths);
        if al_truthy(e) {
            e
        } else {
            xal_xif_trait_collide_loop(al_wrap((i + 1)), n, imap, owners, mowners, iowners, paths)
        }
    }
}

/// Tests whether any unit's interface declares a trait.
pub fn xal_xif_any_trait_p(i: i64, n: i64, imap: XalIdxVecMap) -> bool {
    if (i >= n) {
        None
    } else if (!(xal_xif_trait_methods_of(al_at(imap.get(i), 1), None)).is_none()) {
        true
    } else {
        xal_xif_any_trait_p(al_wrap((i + 1)), n, imap)
    }
}

/// Lowercase names of the top-level `defmacro` forms of parsed source forms.
pub fn xal_macro_names_loop(forms: Vec<Val>, acc: XalStrList) -> XalStrList {
    if (!pairp(forms)) {
        acc
    } else if (pairp(head(forms)) &&
        symbolp(head(head(forms))) &&
        (!head(head(forms)).is_none()) &&
        (string_downcase(head(head(forms)).to_string()) == "defmacro") &&
        pairp(tail(head(forms))) &&
        symbolp(head(tail(head(forms)))) &&
        (!head(tail(head(forms))).is_none())) {
        xal_macro_names_loop(tail(forms), cons(string_downcase(head(tail(head(forms))).to_string()), acc))
    } else {
        xal_macro_names_loop(tail(forms), acc)
    }
}

/// Top-level `defmacro` names of one unit source (nil when it mentions none or does not parse: its compile reports
/// that), after any `#!` line; uses `xal-may-have-defmacro-p` so uppercase and `|...|`-escaped spellings are caught.
pub fn xal_src_macro_names(src: String) -> XalStrList {
    if (!al_truthy(xal_may_have_defmacro_p(src))) {
        None
    } else {
        let n = src.len();
        let r = try_parse_lisp((&src[xal_skip_shebang(src, n)..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if al_eq(al_at(r, 0), sym("ok")) {
            xal_macro_names_loop(al_at(r, 1), None)
        } else {
            None
        }
    }
}

/// Records unit `i` as the owner of every name in `names`.
pub fn xal_put_owner(names: XalStrList, i: i64, acc: HashMap<String, i64>) -> HashMap<String, i64> {
    if names.is_none() {
        acc
    } else {
        xal_put_owner(tail(names), i, map_put(acc, head(names), i))
    }
}

/// Copies `(name -> unit-idx)` entries for `ks` from `src` into `dst`.
pub fn xal_merge_owner_keys(ks: XalStrList, src: HashMap<String, i64>, dst: HashMap<String, i64>) -> HashMap<String, i64> {
    if ks.is_none() {
        dst
    } else {
        xal_merge_owner_keys(tail(ks), src, map_put(dst, head(ks), src.get(head(ks))))
    }
}

/// Merges all `(name -> unit-idx)` entries from `src` into `dst`.
pub fn xal_merge_owner_map(src: HashMap<String, i64>, dst: HashMap<String, i64>) -> HashMap<String, i64> {
    if (src.len() == 0) {
        dst
    } else {
        xal_merge_owner_keys(map_keys(src), src, dst)
    }
}

/// Parses the authenticated leading `;; xao-xme-meta: ((macs...) (imps...))` line of an `.xme` file, returning
/// `(macs . imps)` or `nil` when missing or malformed.
pub fn xal_parse_xme_meta(txt: String) -> Val {
    if (!(al_truthy(string_eq_at(txt, 0, ";; xao-xme-meta: ")))) {
        None
    } else {
        let nl = bytes_find_byte(txt, 17, 10);
        if (nl < 0) {
            None
        } else {
            let r = try_parse_lisp((&txt[17..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if (al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1)) && (tail(al_at(r, 1))).is_none()) {
                let hdr = head(al_at(r, 1));
                if (pairp(hdr) &&
                    pairp(tail(hdr)) &&
                    tail(tail(hdr)).is_none() &&
                    al_truthy(xal_xif_str_list_p(head(hdr))) &&
                    al_truthy(xal_xif_str_list_p(head(tail(hdr))))) {
                    cons(head(hdr), head(tail(hdr)))
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Records each `(xao-pre-item <uid> (defmacro <name> ...))` of a parsed macro prelude into `acc`.
pub fn xal_prelude_macro_owners_loop(items: Vec<Val>, n_units: i64, acc: HashMap<String, i64>) -> HashMap<String, i64> {
    if (!pairp(items)) {
        acc
    } else {
        let it = head(items);
        if (pairp(it) &&
            symbolp(head(it)) &&
            (!head(it).is_none()) &&
            (string_downcase(head(it).to_string()) == "xao-pre-item") &&
            pairp(tail(it)) &&
            numberp(head(tail(it))) &&
            (head(tail(it)) >= 0) &&
            (head(tail(it)) < n_units) &&
            pairp(tail(tail(it))) &&
            tail(tail(tail(it))).is_none()) {
            let form = nth(2, it);
            if (pairp(form) &&
                symbolp(head(form)) &&
                (!head(form).is_none()) &&
                (string_downcase(head(form).to_string()) == "defmacro") &&
                pairp(tail(form)) &&
                symbolp(nth(1, form)) &&
                (!(nth(1, form)).is_none())) {
                xal_prelude_macro_owners_loop(tail(items), n_units, map_put(acc, string_downcase((nth(1, form)).to_string()), head(tail(it))))
            } else {
                xal_prelude_macro_owners_loop(tail(items), n_units, acc)
            }
        } else {
            xal_prelude_macro_owners_loop(tail(items), n_units, acc)
        }
    }
}

/// Adds every macro from the extracted manifest prelude `pre-txt` (wave-generated macros included) to `acc`.
pub fn xal_prelude_macro_owners(pre_txt: String, n_units: i64, acc: HashMap<String, i64>) -> HashMap<String, i64> {
    if (pre_txt.len() == 0) {
        acc
    } else {
        let r = try_parse_lisp(pre_txt);
        if al_eq(al_at(r, 0), sym("ok")) {
            xal_prelude_macro_owners_loop(al_at(r, 1), n_units, acc)
        } else {
            acc
        }
    }
}

/// Macro owner map of the unit sources: each top-level `defmacro` name to the index of a unit defining it. Read only
/// when some unit declares a trait.
// !caps: !fs-ro
pub fn xal_macro_owner_map(paths: XalStrList, i: i64, acc: HashMap<String, i64>) -> Val {
    if paths.is_none() {
        acc
    } else {
        let src = read_file(head(paths));
        xal_macro_owner_map(tail(paths), al_wrap((i + 1)), (if stringp(src) { xal_put_owner(xal_src_macro_names(src), i, acc) } else { acc }))
    }
}

/// Records every `(__xa_mod_meta mname exps ...)` export list from one unit's XIF1 metas into `acc`.
pub fn xal_xif_mod_exps_of(ms: XalStrList, acc: HashMap<String, XalStrList>) -> HashMap<String, XalStrList> {
    if ms.is_none() {
        acc
    } else {
        let m = head(ms);
        let r = (if al_truthy(string_eq_at(m, 0, "(__xa_mod_meta")) { try_parse_lisp(m) } else { None });
        let f = if ((!r.is_none()) && al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1))) {
            head(al_at(r, 1))
        } else {
            None
        };
        xal_xif_mod_exps_of(tail(ms), if (pairp(f) &&
                (xal_list_len(f) == 6) &&
                stringp(nth(1, f)) &&
                al_truthy(xal_xif_str_list_p(nth(2, f)))) {
            map_put(acc, string_downcase(nth(1, f)), nth(2, f))
        } else {
            acc
        })
    }
}

/// Collects `module-name -> exported-names` from all units' XIF1 metas in `imap`.
pub fn xal_imap_mod_exports(i: i64, n: i64, imap: XalIdxVecMap, acc: HashMap<String, XalStrList>) -> HashMap<String, XalStrList> {
    if (i >= n) {
        acc
    } else {
        xal_imap_mod_exports(al_wrap((i + 1)), n, imap, xal_xif_mod_exps_of(al_at(imap.get(i), 1), acc))
    }
}

/// Records every `(mname exps ...)` entry of `(xao-pre-mods (...))` into `acc`.
pub fn xal_pre_mod_entries(ents: Vec<Val>, acc: HashMap<String, XalStrList>) -> HashMap<String, XalStrList> {
    if (!pairp(ents)) {
        acc
    } else {
        let e = head(ents);
        xal_pre_mod_entries(tail(ents), if (pairp(e) &&
                (xal_list_len(e) == 5) &&
                stringp(nth(0, e)) &&
                al_truthy(xal_xif_str_list_p(nth(1, e)))) {
            map_put(acc, string_downcase(nth(0, e)), nth(1, e))
        } else {
            acc
        })
    }
}

/// Adds module export lists carried in `(xao-pre-mods ...)` of a parsed macro prelude into `acc`.
pub fn xal_prelude_mod_exports_loop(items: Vec<Val>, acc: HashMap<String, XalStrList>) -> HashMap<String, XalStrList> {
    if (!pairp(items)) {
        acc
    } else {
        let it = head(items);
        if (pairp(it) &&
            symbolp(head(it)) &&
            (!head(it).is_none()) &&
            (string_downcase(head(it).to_string()) == "xao-pre-mods") &&
            pairp(tail(it)) &&
            tail(tail(it)).is_none() &&
            pairp(head(tail(it)))) {
            xal_prelude_mod_exports_loop(tail(items), xal_pre_mod_entries(head(tail(it)), acc))
        } else {
            xal_prelude_mod_exports_loop(tail(items), acc)
        }
    }
}

/// Collects module export lists from `pre-txt` (covering macro-only modules omitted from `.xme` XIFs).
pub fn xal_prelude_mod_exports(pre_txt: String, acc: HashMap<String, XalStrList>) -> HashMap<String, XalStrList> {
    if (pre_txt.len() == 0) {
        acc
    } else {
        let r = try_parse_lisp(pre_txt);
        if al_eq(al_at(r, 0), sym("ok")) {
            xal_prelude_mod_exports_loop(al_at(r, 1), acc)
        } else {
            acc
        }
    }
}

/// Lowercases symbol elements of an `(import m :only (...))` list onto `acc`.
pub fn xal_sym_names_lower(xs: Vec<Val>, acc: XalStrList) -> XalStrList {
    if (!pairp(xs)) {
        acc
    } else if (symbolp(head(xs)) && (!head(xs).is_none())) {
        xal_sym_names_lower(tail(xs), cons(string_downcase(head(xs).to_string()), acc))
    } else {
        xal_sym_names_lower(tail(xs), acc)
    }
}

/// Prepends all elements of `xs` onto `acc`.
pub fn xal_str_prepend(xs: XalStrList, acc: XalStrList) -> XalStrList {
    if xs.is_none() {
        acc
    } else {
        xal_str_prepend(tail(xs), cons(head(xs), acc))
    }
}

/// Scans `(import <mod> ...)` options, returning `(has-as has-only . only-syms)`.
pub fn xal_import_opts(opts: Vec<Val>, has_as: bool, has_only: bool, only_syms: Vec<Val>) -> Val {
    if (!pairp(opts)) {
        cons(has_as, cons(has_only, only_syms))
    } else if (symbolp(head(opts)) && (!head(opts).is_none()) && pairp(tail(opts))) {
        let k = string_downcase(head(opts).to_string());
        if (k == ":as") {
            xal_import_opts(tail(tail(opts)), true, has_only, only_syms)
        } else if (k == ":only") {
            xal_import_opts(tail(tail(opts)), has_as, true, head(tail(opts)))
        } else {
            xal_import_opts(tail(opts), has_as, has_only, only_syms)
        }
    } else {
        xal_import_opts(tail(opts), has_as, has_only, only_syms)
    }
}

/// Collects unqualified names bound by top-level `(import ...)` forms using `mod-exps`.
pub fn xal_import_names_loop(forms: Vec<Val>, mod_exps: HashMap<String, XalStrList>, acc: XalStrList) -> XalStrList {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (!head(f).is_none()) &&
            (string_downcase(head(f).to_string()) == "import") &&
            pairp(tail(f)) &&
            symbolp(head(tail(f))) &&
            (!head(tail(f)).is_none())) {
            let tname = string_downcase(head(tail(f)).to_string());
            let op = xal_import_opts(tail(tail(f)), None, None, None);
            let has_as = head(op);
            let has_only = head(tail(op));
            let only_syms = tail(tail(op));
            if al_truthy(has_as) {
                xal_import_names_loop(tail(forms), mod_exps, acc)
            } else if al_truthy(has_only) {
                xal_import_names_loop(tail(forms), mod_exps, xal_sym_names_lower(only_syms, acc))
            } else {
                xal_import_names_loop(tail(forms), mod_exps, xal_str_prepend(al_map_get_or(mod_exps, tname, None), acc))
            }
        } else {
            xal_import_names_loop(tail(forms), mod_exps, acc)
        }
    }
}

/// Unqualified imported names of one unit source (handles uppercase `IMPORT` and `|...|`-escaped spellings).
pub fn xal_src_unqual_import_names(src: String, mod_exps: HashMap<String, XalStrList>) -> XalStrList {
    if (!((bytes_find_byte(src, 0, 124) >= 0) || (string_find(string_downcase(src), "import", 0) >= 0))) {
        None
    } else {
        let n = src.len();
        let r = try_parse_lisp((&src[xal_skip_shebang(src, n)..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if al_eq(al_at(r, 0), sym("ok")) {
            xal_import_names_loop(al_at(r, 1), mod_exps, None)
        } else {
            None
        }
    }
}

/// Owner map of unqualified top-level imported names across all unit sources. Read only when some unit declares a trait.
// !caps: !fs-ro
pub fn xal_import_owner_map(paths: XalStrList, mod_exps: HashMap<String, XalStrList>, i: i64, acc: HashMap<String, i64>) -> Val {
    if paths.is_none() {
        acc
    } else {
        let src = read_file(head(paths));
        xal_import_owner_map(tail(paths), mod_exps, al_wrap((i + 1)), if stringp(src) {
            xal_put_owner(xal_src_unqual_import_names(src, mod_exps), i, acc)
        } else {
            acc
        })
    }
}

/// Enforce that every module and struct/data/type name across the manifest is defined by at most one unit.
pub fn xal_xif_dup_check(i: i64, n: i64, imap: XalIdxVecMap, paths: XalStrList, seen: XalIntMap) -> Val {
    if (i >= n) {
        None
    } else {
        let r = xal_xif_dup_metas(al_at(imap.get(i), 1), i, paths, seen);
        if al_truthy(head(r)) {
            head(r)
        } else {
            xal_xif_dup_check(al_wrap((i + 1)), n, imap, paths, tail(r))
        }
    }
}

/// Index XIF1 trigger tokens to the list of unit indices that provide matching struct/data metadata.
pub fn xal_xif_index_trigs(trigs: XalStrList, idx: i64, tmap: HashMap<String, XalIntList>) -> HashMap<String, XalIntList> {
    if trigs.is_none() {
        tmap
    } else {
        xal_xif_index_trigs(tail(trigs), idx, map_put(tmap, head(trigs), cons(idx, al_map_get_or(tmap, head(trigs), None))))
    }
}

/// Index XIF1 typed/unique function signatures by full name and by module prefix (supporting hierarchical modules a/b/fn).
pub fn xal_xif_index_sigs(sigs: XalVecList, idx: i64, smap: XalVecMap, msmap: HashMap<String, XalStrList>) -> Vec<Val> {
    if sigs.is_none() {
        vec![smap, msmap]
    } else {
        let sg = head(sigs);
        let nm = al_at(sg, 0);
        let sl = xal_xif_last_slash(nm, 0, nm.len(), -1);
        let nms = if (sl > 0) {
            map_put(msmap, (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), cons(
                nm,
                al_map_get_or(msmap, (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), None)
            ))
        } else {
            msmap
        };
        xal_xif_index_sigs(tail(sigs), idx, map_put(smap, nm, vec![idx, al_at(sg, 1), al_at(sg, 2)]), nms)
    }
}

/// Build the cross-module trigger, signature, and module-prefix maps across all loaded XIF1 interfaces.
pub fn xal_xif_index_loop(i: i64, n: i64, imap: XalIdxVecMap, tmap: HashMap<String, XalIntList>, smap: XalVecMap, msmap: HashMap<String, XalStrList>) -> Vec<Val> {
    if (i >= n) {
        vec![tmap, smap, msmap]
    } else {
        let rec = imap.get(i);
        let tm2 = xal_xif_index_trigs(al_at(rec, 0), i, tmap);
        let sm = xal_xif_index_sigs(al_at(rec, 2), i, smap, msmap);
        xal_xif_index_loop(al_wrap((i + 1)), n, imap, tm2, al_at(sm, 0), al_at(sm, 1))
    }
}

/// Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set
pub fn xal_xif_context(imap: XalIdxVecMap, n: i64, ovr: XalStrSet) -> Vec<Val> {
    let ix = xal_xif_index_loop(0, n, imap, HashMap::new(), HashMap::new(), HashMap::new());
    vec![imap, al_at(ix, 0), al_at(ix, 1), al_at(ix, 2), ovr]
}

/// Lowercased user top-level definition names that shadow a stdlib export (`std` = gmap0 keys), so callers in
/// other units stop treating them as the read-only builtin borrows (`xif-ustd` items, U4).
pub fn xal_stdlib_overrides(sums: XalVecList, std: XalIntMap, acc: XalStrSet) -> XalStrSet {
    if sums.is_none() {
        acc
    } else {
        let tbin = al_at(head(sums), 4);
        xal_stdlib_overrides(tail(sums), std, xal_stdlib_overrides_bin(tbin, 0, tbin.len(), std, acc))
    }
}

/// Add every name of one packed `top-ord` table (u32-length name + u32 arity) that is also a stdlib export.
pub fn xal_stdlib_overrides_bin(tbin: String, pos: i64, n: i64, std: XalIntMap, acc: XalStrSet) -> XalStrSet {
    if (pos >= n) {
        acc
    } else {
        let (nm, p1) = xal_read_str_at(tbin, pos);
        let low = string_downcase(nm);
        xal_stdlib_overrides_bin(tbin, al_wrap((p1 + 4)), n, std, (if std.contains_key(low) { map_put(acc, low, true) } else { acc }))
    }
}

/// Arity map of generated/typed names so unqualified siblings resolve as externs
pub fn xal_xif_seed_gmap(names: XalStrList, smap: XalVecMap, gmap: XalIntMap) -> XalIntMap {
    if names.is_none() {
        gmap
    } else {
        let nm = head(names);
        xal_xif_seed_gmap(tail(names), smap, (if gmap.contains_key(nm) { gmap } else { map_put(gmap, nm, al_at(smap.get(nm), 1)) }))
    }
}

/// Collect the set of signature names defined by the current unit so it never imports its own XIF stubs.
pub fn xal_xif_self_names(sigs: XalVecList, acc: XalStrSet) -> XalStrSet {
    if sigs.is_none() {
        acc
    } else {
        xal_xif_self_names(tail(sigs), map_put(acc, al_at(head(sigs), 0), true))
    }
}

/// Record all sibling unit indices (excluding self) triggered by a referenced symbol.
pub fn xal_xif_add_idxs(idxs: XalIntList, self_: i64, mods: XalIdxSet) -> XalIdxSet {
    if idxs.is_none() {
        mods
    } else {
        xal_xif_add_idxs(tail(idxs), self_, (if (head(idxs) == self_) { mods } else { map_put(mods, head(idxs), true) }))
    }
}

/// Record a referenced sibling XIF1 signature name when owned by a different unit.
pub fn xal_xif_add_sig(nm: String, self_: i64, smap: XalVecMap, sigs: XalStrSet) -> XalStrSet {
    let rec = smap.get(nm);
    if (al_truthy(rec) && (!(al_at(rec, 0) == self_))) {
        map_put(sigs, nm, true)
    } else {
        sigs
    }
}

/// Record all sibling XIF1 signature names exported by an imported module.
pub fn xal_xif_add_sig_names(names: XalStrList, self_: i64, smap: XalVecMap, sigs: XalStrSet) -> XalStrSet {
    if names.is_none() {
        sigs
    } else {
        xal_xif_add_sig_names(tail(names), self_, smap, xal_xif_add_sig(head(names), self_, smap, sigs))
    }
}

/// Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` uniqueness prefix).
pub fn xal_xif_trig_idxs(tok: String, tmap: HashMap<String, XalIntList>) -> XalIntList {
    let hit = al_map_get_or(tmap, tok, None);
    if (hit.is_none() && (tok.len() > 1) && (al_at(tok, 0) == 33)) {
        al_map_get_or(tmap, (&tok[1..tok.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), None)
    } else {
        hit
    }
}

/// Scan a unit's external candidate tokens to find which sibling XIF1 metas and typed signatures it depends on.
pub fn xal_xif_scan_cands(cbin: String, pos: i64, n: i64, self_: i64, ictx: Vec<Val>, mods: XalIdxSet, sigs: XalStrSet) -> Vec<Val> {
    if (pos >= n) {
        vec![mods, sigs]
    } else {
        let (tok, np) = xal_read_str_at(cbin, pos);
        xal_xif_scan_cands(cbin, np, n, self_, ictx, xal_xif_add_idxs(xal_xif_trig_idxs(tok, al_at(ictx, 1)), self_, mods), xal_xif_add_sig(tok, self_, al_at(ictx, 2), sigs))
    }
}

/// Scan locally-defined symbol tokens against the XIF1 trigger map only so sibling type/struct/data metas stay visible.
pub fn xal_xif_scan_meta_trigs(pbin: String, pos: i64, n: i64, self_: i64, tmap: HashMap<String, XalIntList>, mods: XalIdxSet) -> XalIdxSet {
    if (pos >= n) {
        mods
    } else {
        let (tok, np) = xal_read_str_at(pbin, pos);
        xal_xif_scan_meta_trigs(pbin, np, n, self_, tmap, xal_xif_add_idxs(xal_xif_trig_idxs(tok, tmap), self_, mods))
    }
}

/// Scan a unit's imported module names to include their 'mod:<m>' metadata triggers and exported XIF1 signatures.
pub fn xal_xif_scan_imports(ibin: String, pos: i64, n: i64, self_: i64, ictx: Vec<Val>, mods: XalIdxSet, sigs: XalStrSet) -> Vec<Val> {
    if (pos >= n) {
        vec![mods, sigs]
    } else {
        let (m, np) = xal_read_str_at(ibin, pos);
        xal_xif_scan_imports(ibin, np, n, self_, ictx, xal_xif_add_idxs(al_map_get_or(al_at(ictx, 1), concat("mod:", m), None), self_, mods), xal_xif_add_sig_names(al_map_get_or(al_at(ictx, 3), m, None), self_, al_at(ictx, 2), sigs))
    }
}

/// Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries.
pub fn xal_xif_meta_items(idxs: XalIntList, imap: XalIdxVecMap, acc: XalStrList) -> XalStrList {
    if idxs.is_none() {
        acc
    } else {
        xal_xif_meta_items(tail(idxs), imap, xal_xif_meta_items_one(al_at(imap.get(head(idxs)), 1), acc))
    }
}

/// Wrap each public raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form, skipping linker-only private __xa_data_base reservations.
pub fn xal_xif_meta_items_one(metas: XalStrList, acc: XalStrList) -> XalStrList {
    if metas.is_none() {
        acc
    } else if al_truthy(string_eq_at(head(metas), 0, "(__xa_data_base")) {
        xal_xif_meta_items_one(tail(metas), acc)
    } else {
        xal_xif_meta_items_one(tail(metas), cons(concat("(xif-meta ", head(metas), ")\n"), acc))
    }
}

/// Format sorted referenced sibling signatures into '(xif-sig "<name>" <arity> <stub>)' entries with escaped string literals.
pub fn xal_xif_sig_items(names: XalStrList, smap: XalVecMap, acc: XalStrList) -> XalStrList {
    if names.is_none() {
        acc
    } else {
        let r = smap.get(head(names));
        xal_xif_sig_items(tail(names), smap, cons(
            bytes_concat(vec!["(xif-sig ", format_sexp(head(names)), " ", (al_at(r, 1)).to_string(), " ", al_at(r, 2), ")\n"]),
            acc
        ))
    }
}

/// Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices.
pub fn xal_xif_pairs(xs: XalIntList, acc: Vec<XalIntPair>) -> Vec<XalIntPair> {
    if xs.is_none() {
        acc
    } else {
        xal_xif_pairs(tail(xs), cons(cons(head(xs), 0), acc))
    }
}

/// Extract the sorted fixnum unit indices back out of dummy-paired tuples.
pub fn xal_xif_cars<A, B>(xs: Vec<(A, B)>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xal_xif_cars(tail(xs), cons(head(head(xs)), acc))
    }
}

/// Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys.
pub fn xal_xif_sort_fx(xs: XalIntList) -> XalIntList {
    xal_xif_cars(xal_sort_by_car_fx(xal_xif_pairs(xs, None)), None)
}

/// Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression.
pub fn xal_xif_syms_loop(stk: Val, acc: XalStrList) -> XalStrList {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        if pairp(x) {
            xal_xif_syms_loop(cons(head(x), cons(tail(x), tail(stk))), acc)
        } else if (symbolp(x) && (!x.is_none())) {
            xal_xif_syms_loop(tail(stk), cons(string_downcase(x.to_string()), acc))
        } else {
            xal_xif_syms_loop(tail(stk), acc)
        }
    }
}

/// The same walk, also taking string atoms as names. A Wave-T9C trait or impl record spells its trait, its
/// target type and its methods as strings, and they are exactly the triggers of every unit that declares or
/// implements that trait, so pulling one of those records must pull all of them: a unit that sees only some
/// of the program's impls would dispatch differently depending on manifest order.
pub fn xal_xif_syms_str_loop(stk: Val, acc: XalStrList) -> XalStrList {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        if pairp(x) {
            xal_xif_syms_str_loop(cons(head(x), cons(tail(x), tail(stk))), acc)
        } else if (symbolp(x) && (!x.is_none())) {
            xal_xif_syms_str_loop(tail(stk), cons(string_downcase(x.to_string()), acc))
        } else if (stringp(x) && (x.len() > 0)) {
            xal_xif_syms_str_loop(tail(stk), cons(string_downcase(x), acc))
        } else {
            xal_xif_syms_str_loop(tail(stk), acc)
        }
    }
}

/// Trigger tokens of one pulled metadata or stub text: symbols everywhere, and the string-spelled names of a
/// Wave-T9C trait or impl record as well.
pub fn xal_xif_meta_trig_syms(txt: String) -> XalStrList {
    let r = try_parse_lisp(txt);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        None
    } else if (al_truthy(string_eq_at(txt, 0, "(__xa_trait_meta")) ||
        al_truthy(string_eq_at(txt, 0, "(__xa_impl_meta"))) {
        xal_xif_syms_str_loop(vec![al_at(r, 1)], None)
    } else {
        xal_xif_syms_loop(vec![al_at(r, 1)], None)
    }
}

/// Seed the transitive meta closure with the stub text of every pulled sibling signature and the metas of
/// every sibling unit a direct trigger already pulled.
pub fn xal_xif_closure_seed(snames: XalStrList, smap: XalVecMap, idxs: XalIntList, imap: XalIdxVecMap, acc: XalStrList) -> XalStrList {
    if (!snames.is_none()) {
        xal_xif_closure_seed(tail(snames), smap, idxs, imap, cons(al_at(smap.get(head(snames)), 2), acc))
    } else if (!idxs.is_none()) {
        xal_xif_closure_seed(None, smap, tail(idxs), imap, append(al_at(imap.get(head(idxs)), 1), acc))
    } else {
        acc
    }
}

/// Pull each not-yet-pulled sibling unit (never self) providing a trigger, queueing its metas; returns (mods . texts).
pub fn xal_xif_closure_idxs(idxs: XalIntList, self_: i64, imap: XalIdxVecMap, mods: XalIdxSet, texts: XalStrList) -> Val {
    if idxs.is_none() {
        cons(mods, texts)
    } else if ((head(idxs) == self_) || mods.contains_key(head(idxs))) {
        xal_xif_closure_idxs(tail(idxs), self_, imap, mods, texts)
    } else {
        xal_xif_closure_idxs(tail(idxs), self_, imap, map_put(mods, head(idxs), true), append(al_at(imap.get(head(idxs)), 1), texts))
    }
}

/// Resolve every symbol token against the trigger map, pulling the units that define them; returns (mods . texts).
pub fn xal_xif_closure_add(toks: XalStrList, self_: i64, ictx: Vec<Val>, mods: XalIdxSet, texts: XalStrList) -> Val {
    if toks.is_none() {
        cons(mods, texts)
    } else {
        let r = xal_xif_closure_idxs(xal_xif_trig_idxs(head(toks), al_at(ictx, 1)), self_, al_at(ictx, 0), mods, texts);
        xal_xif_closure_add(tail(toks), self_, ictx, head(r), tail(r))
    }
}

/// Worklist closure: a type alias, struct, or data name mentioned by a pulled stub or meta pulls its defining
/// unit's metas too, so a `!T` alias defined in a third unit still expands in the caller's stubs (U7).
pub fn xal_xif_meta_closure(texts: XalStrList, self_: i64, ictx: Vec<Val>, mods: XalIdxSet) -> XalIdxSet {
    if texts.is_none() {
        mods
    } else {
        let r = xal_xif_closure_add(xal_xif_meta_trig_syms(head(texts)), self_, ictx, mods, tail(texts));
        xal_xif_meta_closure(tail(r), self_, ictx, head(r))
    }
}

/// Collect the caller's external references that some user unit defines over a stdlib export (U4).
pub fn xal_xif_ustd_scan(cbin: String, pos: i64, n: i64, ovr: XalStrSet, acc: XalStrSet) -> XalStrSet {
    if (pos >= n) {
        acc
    } else {
        let (tok, np) = xal_read_str_at(cbin, pos);
        xal_xif_ustd_scan(cbin, np, n, ovr, (if ovr.contains_key(string_downcase(tok)) { map_put(acc, tok, true) } else { acc }))
    }
}

/// Format `(xif-ustd "<name>")` items: the named stdlib function is a sibling unit's user definition.
pub fn xal_xif_ustd_items(names: XalStrList, acc: XalStrList) -> XalStrList {
    if names.is_none() {
        acc
    } else {
        xal_xif_ustd_items(tail(names), cons(bytes_concat(vec!["(xif-ustd ", format_sexp(head(names)), ")\n"]), acc))
    }
}

/// Metadata texts of a set of pulled sibling units, in index order.
pub fn xal_xif_mods_metas(idxs: XalIntList, imap: XalIdxVecMap, acc: XalStrList) -> XalStrList {
    if idxs.is_none() {
        acc
    } else {
        xal_xif_mods_metas(tail(idxs), imap, append(al_at(imap.get(head(idxs)), 1), acc))
    }
}

/// Add the mangled impl-helper names of one `__xa_impl_meta` text that some sibling unit actually defines.
pub fn xal_xif_impl_names_of(m: String, smap: XalVecMap, acc: XalStrSet) -> XalStrSet {
    let r = try_parse_lisp(m);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        acc
    } else {
        let fs = al_at(r, 1);
        let f = (if pairp(fs) { head(fs) } else { None });
        if (pairp(f) && (xal_list_len(f) >= 4)) {
            xal_xif_impl_names_loop(nth(3, f), smap, acc)
        } else {
            acc
        }
    }
}

/// Collect each `("<method>" "<mangled>")` pair's mangled name that the manifest's signature map knows.
pub fn xal_xif_impl_names_loop(ps: Val, smap: XalVecMap, acc: XalStrSet) -> XalStrSet {
    if (!pairp(ps)) {
        acc
    } else {
        let p = head(ps);
        let nm = (if (pairp(p) && pairp(tail(p)) && stringp(nth(1, p))) { nth(1, p) } else { None });
        xal_xif_impl_names_loop(tail(ps), smap, (if (al_truthy(nm) && smap.contains_key(nm)) { map_put(acc, nm, true) } else { acc }))
    }
}

/// Fold every `__xa_impl_meta` of the pulled sibling units into the set of mangled impl-helper names.
pub fn xal_xif_impl_names(metas: XalStrList, smap: XalVecMap, acc: XalStrSet) -> XalStrSet {
    if metas.is_none() {
        acc
    } else {
        xal_xif_impl_names(tail(metas), smap, if al_truthy(string_eq_at(head(metas), 0, "(__xa_impl_meta")) {
            xal_xif_impl_names_of(head(metas), smap, acc)
        } else {
            acc
        })
    }
}

/// Encode a sorted name list the way a unit's candidate-reference binary does (u32 length, then bytes).
pub fn xal_xif_names_bin(names: XalStrList, acc: XalStrList) -> String {
    if names.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_xif_names_bin(tail(names), cons(concat(bytes_u32(head(names).len()), head(names)), acc))
    }
}

/// Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
/// the transitive meta closure), the sorted sibling signature names it references, and the mangled Wave-T9C impl-helper
/// names those units publish: `(vec mods snames impl-bin)`. A unit that calls a trait method never spells an impl
/// helper, because Pass B rewrites the call to one only after the linker has fixed the unit's externs and stubs, so
/// those names are added here or the direct dispatch would reach an undeclared symbol.
pub fn xal_xif_mods_for(self_: i64, cbin: String, pbin: String, ibin: String, ictx: Vec<Val>) -> Vec<Val> {
    let r1 = xal_xif_scan_cands(cbin, 0, cbin.len(), self_, ictx, HashMap::new(), HashMap::new());
    let m1 = if (pbin.len() == 0) {
        al_at(r1, 0)
    } else {
        xal_xif_scan_meta_trigs(pbin, 0, pbin.len(), self_, al_at(ictx, 1), al_at(r1, 0))
    };
    let r2 = if (ibin.len() == 0) {
        vec![m1, al_at(r1, 1)]
    } else {
        xal_xif_scan_imports(ibin, 0, ibin.len(), self_, ictx, m1, al_at(r1, 1))
    };
    let snames = xal_sort_str_list(map_keys(al_at(r2, 1)));
    let seed = xal_xif_closure_seed(snames, al_at(ictx, 2), map_keys(al_at(r2, 0)), al_at(ictx, 0), None);
    let mods = xal_xif_meta_closure(seed, self_, ictx, al_at(r2, 0));
    let impls = xal_sort_str_list(map_keys(xal_xif_impl_names(xal_xif_mods_metas(xal_xif_sort_fx(map_keys(mods)), al_at(ictx, 0), None), al_at(ictx, 2), HashMap::new())));
    vec![
        mods,
        (if impls.is_none() { snames } else { xal_sort_str_list(append(impls, snames)) }),
        (if impls.is_none() { "" } else { xal_xif_names_bin(impls, None) })
    ]
}

/// Only the `(xif-meta ...)` items module `self`'s compile receives (or "" when none), the input of interface phase 2.
pub fn xal_xif_meta_text_for(self_: i64, cbin: String, pbin: String, ibin: String, ictx: Vec<Val>) -> String {
    let mods = al_at(xal_xif_mods_for(self_, cbin, pbin, ibin, ictx), 0);
    let m_items = if (xal_list_len(map_keys(mods)) == 0) {
        None
    } else {
        xal_xif_meta_items(xal_xif_sort_fx(map_keys(mods)), al_at(ictx, 0), None)
    };
    if m_items.is_none() {
        ""
    } else {
        bytes_concat(cons("(", append(reverse(m_items), vec![")\n"])))
    }
}

/// Interface item text for module `self` (or "" when it references no sibling interface names)
pub fn xal_xif_text_for(self_: i64, cbin: String, pbin: String, ibin: String, ictx: Vec<Val>) -> String {
    xal_xif_text_of(xal_xif_mods_for(self_, cbin, pbin, ibin, ictx), cbin, ictx)
}

/// Interface item text from an already computed `xal-xif-mods-for` result, so a caller that also needs its
/// impl-helper names pays for the closure once.
pub fn xal_xif_text_of(ms: Vec<Val>, cbin: String, ictx: Vec<Val>) -> String {
    let mods = al_at(ms, 0);
    let snames = al_at(ms, 1);
    let ustd = xal_xif_ustd_scan(cbin, 0, cbin.len(), al_at(ictx, 4), HashMap::new());
    if ((xal_list_len(map_keys(mods)) == 0) && snames.is_none() && (xal_list_len(map_keys(ustd)) == 0)) {
        ""
    } else {
        let midx = xal_xif_sort_fx(map_keys(mods));
        let m_items = xal_xif_meta_items(midx, al_at(ictx, 0), None);
        let s_items = xal_xif_sig_items(snames, al_at(ictx, 2), None);
        let u_items = xal_xif_ustd_items(xal_sort_str_list(map_keys(ustd)), None);
        if (m_items.is_none() && s_items.is_none() && u_items.is_none()) {
            ""
        } else {
            bytes_concat(cons("(", append(reverse(m_items), append(reverse(s_items), append(reverse(u_items), vec![")\n"])))))
        }
    }
}

/// Drop extern entries shadowed by a unit's own XIF1-declared generated or typed definitions.
pub fn xal_xif_drop_self<V>(exts: Vec<(String, V)>, self_names: XalStrSet, acc: Vec<(String, V)>) -> Vec<(String, V)> {
    if exts.is_none() {
        reverse(acc)
    } else {
        xal_xif_drop_self(tail(exts), self_names, (if self_names.contains_key(head(head(exts))) { acc } else { cons(head(exts), acc) }))
    }
}

/// Combine per-unit structural declaration hashes into one manifest-wide hash for cache coherence.
pub fn xal_collect_global_decls_h16(sums: XalVecList, has_any: bool, acc: XalStrList) -> String {
    if sums.is_none() {
        if al_truthy(has_any) {
            xal_hash16_multi(reverse(acc))
        } else {
            ""
        }
    } else {
        let dbin = al_at(head(sums), 7);
        xal_collect_global_decls_h16(tail(sums), (if al_truthy(has_any) { has_any } else { (dbin.len() > 0) }), cons(dbin, acc))
    }
}

/// Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning.
pub fn xal_mac_tolower(c: i64) -> i64 {
    if ((c >= 65) && (c <= 90)) {
        al_wrap((c + 32))
    } else {
        c
    }
}

/// Check whether a byte terminates a Lisp symbol token during defmacro prescanning.
pub fn xal_mac_delim_p(c: i64) -> bool {
    (
        (c <= 32) ||
        (
            (c == 40) ||
            ((c == 41) || ((c == 59) || ((c == 34) || ((c == 39) || ((c == 44) || (c == 96))))))
        )
    )
}

/// Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search.
pub fn xal_mac_skip_cmt(s: String, i: i64, n: i64) -> i64 {
    let nl = bytes_find_byte(s, i, 10);
    if (nl < 0) {
        n
    } else {
        nl
    }
}

/// Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning.
pub fn xal_mac_skip_str(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else {
        let c = al_at(s, i);
        if (c == 34) {
            al_wrap((i + 1))
        } else if ((c == 92) && (al_wrap((i + 1)) < n)) {
            xal_mac_skip_str(s, al_wrap((i + 2)), n)
        } else {
            xal_mac_skip_str(s, al_wrap((i + 1)), n)
        }
    }
}

/// Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword.
pub fn xal_mac_match_at_p(s: String, i: i64, n: i64) -> bool {
    if (al_wrap((i + 8)) <= n) {
        if (xal_mac_tolower(al_at(s, i)) == 100) {
            if (xal_mac_tolower(al_at(s, al_wrap((i + 1)))) == 101) {
                if (xal_mac_tolower(al_at(s, al_wrap((i + 2)))) == 102) {
                    if (xal_mac_tolower(al_at(s, al_wrap((i + 3)))) == 109) {
                        if (xal_mac_tolower(al_at(s, al_wrap((i + 4)))) == 97) {
                            if (xal_mac_tolower(al_at(s, al_wrap((i + 5)))) == 99) {
                                if (xal_mac_tolower(al_at(s, al_wrap((i + 6)))) == 114) {
                                    if (xal_mac_tolower(al_at(s, al_wrap((i + 7)))) == 111) {
                                        (if (al_wrap((i + 8)) == n) { true } else { xal_mac_delim_p(al_at(s, al_wrap((i + 8)))) })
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

/// Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning.
pub fn xal_mac_bar_unesc(c: i64) -> i64 {
    if (c == 110) {
        10
    } else if (c == 116) {
        9
    } else if (c == 114) {
        13
    } else if (c == 34) {
        34
    } else if (c == 92) {
        92
    } else {
        c
    }
}

/// Return the expected lowercase ASCII byte at offset pos of 'defmacro'.
pub fn xal_mac_defmacro_byte(pos: i64) -> i64 {
    if (pos == 0) {
        100
    } else if (pos == 1) {
        101
    } else if (pos == 2) {
        102
    } else if (pos == 3) {
        109
    } else if (pos == 4) {
        97
    } else if (pos == 5) {
        99
    } else if (pos == 6) {
        114
    } else if (pos == 7) {
        111
    } else {
        -1
    }
}

/// Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'.
pub fn xal_mac_scan_bar(s: String, idx: i64, n: i64, pos: i64, ok: bool) -> (bool, i64) {
    if (idx >= n) {
        cons(None, n)
    } else {
        let c = al_at(s, idx);
        if (c == 124) {
            cons((if al_truthy(ok) { (pos == 8) } else { None }), al_wrap((idx + 1)))
        } else if (c == 92) {
            if (al_wrap((idx + 1)) >= n) {
                cons(None, n)
            } else {
                let uc = xal_mac_bar_unesc(al_at(s, al_wrap((idx + 1))));
                let nok = if al_truthy(ok) {
                    ((pos < 8) && (xal_mac_tolower(uc) == xal_mac_defmacro_byte(pos)))
                } else {
                    None
                };
                xal_mac_scan_bar(s, al_wrap((idx + 2)), n, al_wrap((pos + 1)), nok)
            }
        } else {
            let nok = if al_truthy(ok) {
                ((pos < 8) && (xal_mac_tolower(c) == xal_mac_defmacro_byte(pos)))
            } else {
                None
            };
            xal_mac_scan_bar(s, al_wrap((idx + 1)), n, al_wrap((pos + 1)), nok)
        }
    }
}

/// Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro.
pub fn xal_may_have_defmacro_loop(s: String, i: i64, n: i64, prev_delim: bool) -> bool {
    if (i >= n) {
        None
    } else {
        let c = al_at(s, i);
        if (c == 59) {
            xal_may_have_defmacro_loop(s, xal_mac_skip_cmt(s, al_wrap((i + 1)), n), n, true)
        } else if (c == 34) {
            xal_may_have_defmacro_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, true)
        } else if (al_truthy(prev_delim) && (c == 124)) {
            let res = xal_mac_scan_bar(s, al_wrap((i + 1)), n, 0, true);
            if al_truthy(head(res)) {
                true
            } else {
                xal_may_have_defmacro_loop(s, tail(res), n, true)
            }
        } else if al_truthy(xal_mac_delim_p(c)) {
            xal_may_have_defmacro_loop(s, al_wrap((i + 1)), n, true)
        } else if (al_truthy(prev_delim) && al_truthy(xal_mac_match_at_p(s, i, n))) {
            true
        } else {
            xal_may_have_defmacro_loop(s, al_wrap((i + 1)), n, None)
        }
    }
}

/// Rule out ordinary macro-free units with native byte search before the exact lexical scan.
/// A vertical bar keeps the slow path: escapes can spell defmacro without that byte substring.
// local
fn xal_may_have_defmacro_p(s: Option<String>) -> bool {
    if al_truthy(s) {
        if ((bytes_find_byte(s, 0, 124) >= 0) || (string_find(string_downcase(s), "defmacro", 0) >= 0)) {
            {
                let n = s.len();
                xal_may_have_defmacro_loop(s, xal_skip_shebang(s, n), n, true)
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro.
// !caps: (!fs-ro !try)
pub fn xal_any_has_defmacro_loop_with(fstats: Val, src_map: Val) -> Val {
    if fstats.is_none() {
        (None, None)
    } else {
        let fs = head(fstats);
        let idx = al_at(fs, 0);
        let p = al_at(fs, 1);
        let h16 = al_at(fs, 4);
        let cached = (if al_truthy(src_map) { src_map.get(idx) } else { None });
        let src = (if al_truthy(cached) { cached } else { xal_read_matching_source(p, h16) });
        if src.is_none() {
            (None, concat("Source changed during XAO build: ", p))
        } else if al_truthy(xal_may_have_defmacro_p(src)) {
            (true, None)
        } else {
            xal_any_has_defmacro_loop_with(tail(fstats), src_map)
        }
    }
}

/// Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro.
// !caps: (!fs-ro !try)
pub fn xal_any_has_defmacro_loop(fstats: Val) -> Val {
    xal_any_has_defmacro_loop_with(fstats, None)
}

/// Read every manifest unit source (verified against its scan-time SHA-256), returning the digests and sources in order.
// !caps: (!fs-ro !try)
pub fn xal_package_unit_srcs_loop(fstats: XalVecList, shas_rev: XalStrList, srcs_rev: XalStrList) -> Val {
    if fstats.is_none() {
        (reverse(shas_rev), reverse(srcs_rev), None)
    } else {
        let fs = head(fstats);
        let p = al_at(fs, 1);
        let h16 = al_at(fs, 4);
        let src = xal_read_matching_source(p, h16);
        if src.is_none() {
            (None, None, concat("Source changed during XAO build: ", p))
        } else {
            xal_package_unit_srcs_loop(tail(fstats), cons(h16, shas_rev), cons(src, srcs_rev))
        }
    }
}

/// Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items.
pub fn xal_prelude_macro_names_loop(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if (pairp(it) && symbolp(head(it))) {
            let tag = string_downcase(head(it).to_string());
            if ((tag == "xao-pre-item") &&
                pairp(tail(it)) &&
                pairp(tail(tail(it))) &&
                tail(tail(tail(it))).is_none()) {
                let form = nth(2, it);
                if (pairp(form) &&
                    symbolp(head(form)) &&
                    (string_downcase(head(form).to_string()) == "defmacro") &&
                    pairp(tail(form)) &&
                    symbolp(nth(1, form))) {
                    xal_prelude_macro_names_loop(tail(items), map_put(acc, string_downcase((nth(1, form)).to_string()), true))
                } else {
                    xal_prelude_macro_names_loop(tail(items), acc)
                }
            } else if ((tag == "xao-pre-alias") ||
                ((tag == "xao-pre-types") && pairp(tail(it)) && tail(tail(it)).is_none())) {
                xal_prelude_macro_names_loop(tail(items), acc)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion.
// !caps: !try
pub fn xal_prelude_macro_names(pre_txt: Val) -> Val {
    let pr = xal_dup_parse(pre_txt);
    if al_truthy(head(pr)) {
        xal_prelude_macro_names_loop(tail(pr), HashMap::new())
    } else {
        None
    }
}

/// Conservatively scan a unit's source for defmacro/module/import/__xam_*/escapes/control bytes or any macro name in pmset.
pub fn xal_unit_needs_mexp_loop(s: Val, i: Val, n: Val, pmset: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
            xal_unit_needs_mexp_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, pmset)
        } else if (c < 32) {
            true
        } else if (c == 59) {
            xal_unit_needs_mexp_loop(s, xal_mac_skip_cmt(s, al_wrap((i + 1)), n), n, pmset)
        } else if (c == 34) {
            xal_unit_needs_mexp_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, pmset)
        } else if ((c == 124) || (c == 92)) {
            true
        } else if al_truthy(xal_prescan_delim_p(c)) {
            xal_unit_needs_mexp_loop(s, al_wrap((i + 1)), n, pmset)
        } else {
            let e = xal_prescan_atom_end(s, i, n);
            if ((e < n) &&
                ((al_at(s, e) == 124) ||
                    (al_at(s, e) == 92) ||
                    ((al_at(s, e) < 32) && (!((al_at(s, e) == 9) || (al_at(s, e) == 10) || (al_at(s, e) == 13)))))) {
                true
            } else {
                let tok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let tl = tok.len();
                if ((tok == "defmacro") || (tok == "module") || (tok == "import")) {
                    true
                } else if ((tl >= 6) && al_truthy(string_eq_at(tok, 0, "__xam_"))) {
                    true
                } else if pmset.contains_key(tok) {
                    true
                } else {
                    xal_unit_needs_mexp_loop(s, e, n, pmset)
                }
            }
        }
    }
}

/// Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true).
pub fn xal_unit_needs_mexp_p(src: Val, pmset: Val) -> Val {
    if (pmset.is_none() || src.is_none()) {
        true
    } else {
        let n = src.len();
        xal_unit_needs_mexp_loop(src, xal_skip_shebang(src, n), n, pmset)
    }
}

/// Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit.
pub fn xal_xme_path(cache_dir: String, comp_key: String, idx: i64, src_sha: String, pre_sha: String) -> String {
    xal_path_join(cache_dir, concat("xme_", xal_sha256_multi_hex(vec![comp_key, "xme3", idx.to_string(), src_sha, pre_sha]), ".xme"))
}

/// Probe HMAC-authenticated .xme expanded units (skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses.
// !caps: (!fs-ro !try)
pub fn xal_xme_collect_loop(fstats: XalVecList, src_shas: XalStrList, srcs: XalStrList, pmset: Val, pre_path: String, pre_sha: String, comp_key: String, cache_dir: String, compiler_bin: String, secret: String, queued: XalStrSet, jobs_rev: XalVecList, entries_rev: Vec<Val>) -> Val {
    if fstats.is_none() {
        (reverse(jobs_rev), reverse(entries_rev))
    } else {
        let fs = head(fstats);
        let idx = al_at(fs, 0);
        let p = al_at(fs, 1);
        let sz = al_at(fs, 2);
        let h16 = al_at(fs, 4);
        let src_sha = head(src_shas);
        let src = head(srcs);
        if (!(al_truthy(xal_unit_needs_mexp_p(src, pmset)))) {
            xal_xme_collect_loop(tail(fstats), tail(src_shas), tail(srcs), pmset, pre_path, pre_sha, comp_key, cache_dir, compiler_bin, secret, queued, jobs_rev, cons(cons(None, fs), entries_rev))
        } else {
            let xp = xal_xme_path(cache_dir, comp_key, idx, src_sha, pre_sha);
            let need = ((!queued.contains_key(xp)) && (!(al_truthy(xal_authentic_p(secret, xp)))));
            let queued2 = (if al_truthy(need) { map_put(queued, xp, true) } else { queued });
            let jobs2 = if al_truthy(need) {
                cons(
                    vec![
                        sym("mexp"),
                        compiler_bin,
                        p,
                        pre_path,
                        vec![cache_dir, idx, h16, src_sha, pre_sha, comp_key],
                        xp,
                        sz,
                        secret
                    ],
                    jobs_rev
                )
            } else {
                jobs_rev
            };
            xal_xme_collect_loop(tail(fstats), tail(src_shas), tail(srcs), pmset, pre_path, pre_sha, comp_key, cache_dir, compiler_bin, secret, queued2, jobs2, cons(cons(true, xp), entries_rev))
        }
    }
}

/// Authenticate and hash cached .xme expanded units while collecting per-unit wave-defined macro and unqualified
/// import owners from each authenticated `.xme` header and passing skipped no-op unit fstats through directly.
// !caps: (!fs-ro !try)
pub fn xal_xme_load_fstats(entries: Vec<Val>, secret: String, idx: i64, paths_rev: XalStrList, fstats_rev: XalVecList, mowners: HashMap<String, i64>, iowners: HashMap<String, i64>) -> Val {
    if entries.is_none() {
        (reverse(paths_rev), reverse(fstats_rev), mowners, iowners, None)
    } else {
        let ent = head(entries);
        if head(ent).is_none() {
            let fs = tail(ent);
            xal_xme_load_fstats(tail(entries), secret, al_wrap((idx + 1)), cons(al_at(fs, 1), paths_rev), cons(fs, fstats_rev), mowners, iowners)
        } else {
            let xp = tail(ent);
            let txt = xal_read_authentic(secret, xp);
            if txt.is_none() {
                (None, None, HashMap::new(), HashMap::new(), concat("Cannot read cached macro expansion: ", xp))
            } else {
                let meta = xal_parse_xme_meta(txt);
                if meta.is_none() {
                    (None, None, HashMap::new(), HashMap::new(), concat("Malformed cached macro expansion metadata: ", xp))
                } else {
                    xal_xme_load_fstats(tail(entries), secret, al_wrap((idx + 1)), cons(xp, paths_rev), cons(vec![idx, xp, txt.len(), 0, xal_hash16(txt)], fstats_rev), xal_put_owner(head(meta), idx, mowners), xal_put_owner(tail(meta), idx, iowners))
                }
            }
        }
    }
}

/// When any manifest file has a defmacro, extract and cache the shared macro prelude (.xmp) and expand only affected units in parallel (.xme), reusing src-map when no macros exist; returns (values eff-paths eff-fstats eff-src-map pre-txt xme-mowners xme-iowners err).
// !caps: (!io !fs !exec !actors !try)
pub fn xal_prepare_macro_fstats_with(user_paths: Val, fstats: Val, src_map: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, nw: Val) -> Val {
    let (has_mac, herr) = xal_any_has_defmacro_loop_with(fstats, src_map);
    if al_truthy(herr) {
        (None, None, None, "", HashMap::new(), HashMap::new(), herr)
    } else if has_mac.is_none() {
        (user_paths, fstats, src_map, "", HashMap::new(), HashMap::new(), None)
    } else {
        let (eff_p, eff_f, pre_txt, xme_m, xme_i, err) = xal_prepare_macro_fstats(user_paths, fstats, comp_key, cache_dir, compiler_bin, secret, nw);
        (eff_p, eff_f, None, pre_txt, xme_m, xme_i, err)
    }
}

/// Path of the authenticated memo of the macro prelude extracted from one exact ordered list of unit sources: the
/// extraction is a pure function of the compiler and those sources, so a plan miss over unchanged sources (warm objects)
/// skips re-parsing every unit in a compiler process.
pub fn xal_prelude_memo_path(cache_dir: String, comp_key: String, src_shas: XalStrList) -> String {
    xal_path_join(cache_dir, concat("xmq_", xal_sha256_multi_hex(cons(comp_key, cons("xmpq1", src_shas))), ".xmq"))
}

/// Package the unit sources (one quoted string per unit, in manifest order) as the macro-prelude extractor's input.
pub fn xal_package_all_src(srcs: XalStrList, acc: XalStrList) -> String {
    if srcs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_package_all_src(tail(srcs), cons("\n", cons(format_sexp(head(srcs)), acc)))
    }
}

/// Run the compiler's whole-manifest macro-prelude extraction over the packaged unit sources, returning
/// (values prelude-text nil) or (values nil error).
// !caps: (!fs !exec !try)
pub fn xal_extract_macro_prelude(srcs: XalStrList, compiler_bin: String, cache_dir: String, ts: String) -> Val {
    let all_tmp = xal_path_join(cache_dir, concat(".tmp_mall_", ts, ".aln"));
    let pre_tmp = xal_path_join(cache_dir, concat(".tmp_mpre_out_", ts, ".aln"));
    let wr = xa_try(
        (|| {
            bytes_write_file(xal_package_all_src(srcs, None), all_tmp, 420)
        })
    );
    if (!(al_eq(al_at(wr, 0), sym("ok")))) {
        sys_unlink(all_tmp);
        (None, concat("Failed writing macro prelude input: ", al_at(wr, 1)))
    } else {
        let res = sys_exec(
            vec![
                compiler_bin,
                "--call",
                "xa-xao-macro-prelude-srcs",
                "--aln-file-arg",
                all_tmp,
                "--format-program",
                "--out",
                pre_tmp
            ],
            ""
        );
        let rc = head(res);
        sys_unlink(all_tmp);
        if (!(rc == 0)) {
            sys_unlink(pre_tmp);
            (None, bytes_concat(
                vec![
                    "Compiler failed extracting manifest macro prelude (rc=",
                    rc.to_string(),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            ))
        } else {
            let st = sys_stat(pre_tmp);
            if (st.is_none() || (head(st) < 0)) {
                sys_unlink(pre_tmp);
                (None, "Compiler produced no macro prelude output")
            } else {
                let rd = if (head(st) == 0) {
                    vec![sym("ok"), ""]
                } else {
                    xa_try(
                        (|| {
                            read_file(pre_tmp)
                        })
                    )
                };
                sys_unlink(pre_tmp);
                if (!(al_eq(al_at(rd, 0), sym("ok")))) {
                    (None, concat("Failed reading macro prelude output: ", al_at(rd, 1)))
                } else if (!(al_eq(al_at(try_parse_lisp(al_at(rd, 1)), 0), sym("ok")))) {
                    (None, "Compiler produced malformed manifest macro prelude")
                } else {
                    (al_at(rd, 1), None)
                }
            }
        }
    }
}

/// Cache the extracted prelude (.xmp) and expand only the units that use its macros (.xme), in parallel.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_macro_fstats_from_prelude(pre_txt: String, user_paths: XalStrList, fstats: XalVecList, src_shas: XalStrList, srcs: XalStrList, comp_key: String, cache_dir: String, compiler_bin: String, secret: String, nw: i64, ts: String) -> Val {
    if (pre_txt.len() == 0) {
        (user_paths, fstats, "", HashMap::new(), HashMap::new(), None)
    } else {
        let pre_sha = xal_sha256_multi_hex(vec![comp_key, "xmac2", pre_txt]);
        let pre_path = xal_path_join(cache_dir, concat("xmp_", pre_sha, ".xmp"));
        let existing_pre = xal_read_authentic(secret, pre_path);
        let pre_res = if ((!existing_pre.is_none()) && (existing_pre == pre_txt)) {
            vec![sym("ok"), true]
        } else {
            xa_try(
                (|| {
                    xal_atomic_write_auth_ts(secret, pre_txt, pre_path, 420, "xmp", ts)
                })
            )
        };
        if (!(al_eq(al_at(pre_res, 0), sym("ok")))) {
            xal_cleanup_atomic_tmps(pre_path, "xmp", ts);
            (None, None, "", HashMap::new(), HashMap::new(), concat("Failed writing macro prelude cache: ", pre_path, " (", al_at(pre_res, 1), ")"))
        } else if (!(al_truthy(al_at(pre_res, 1)))) {
            (None, None, "", HashMap::new(), HashMap::new(), concat("Failed writing macro prelude cache: ", pre_path))
        } else {
            let pmset = xal_prelude_macro_names(pre_txt);
            let (jobs, entries) = xal_xme_collect_loop(fstats, src_shas, srcs, pmset, pre_path, pre_sha, comp_key, cache_dir, compiler_bin, secret, HashMap::new(), None, None);
            let jerr = xal_run_compile_jobs(jobs, nw);
            if al_truthy(jerr) {
                (None, None, "", HashMap::new(), HashMap::new(), jerr)
            } else {
                let (eff_paths, eff_fstats, xme_m, xme_i, lerr) = xal_xme_load_fstats(entries, secret, 0, None, None, HashMap::new(), HashMap::new());
                if al_truthy(lerr) {
                    (None, None, "", HashMap::new(), HashMap::new(), lerr)
                } else {
                    (eff_paths, eff_fstats, pre_txt, xme_m, xme_i, None)
                }
            }
        }
    }
}

/// When any manifest file has a defmacro, extract (or reuse the memoized) shared macro prelude (.xmp) and expand only
/// affected units in parallel (.xme).
// !caps: (!io !fs !exec !actors !try)
pub fn xal_prepare_macro_fstats(user_paths: XalStrList, fstats: XalVecList, comp_key: String, cache_dir: String, compiler_bin: String, secret: String, nw: i64) -> Val {
    let (has_mac, herr) = xal_any_has_defmacro_loop(fstats);
    if al_truthy(herr) {
        (None, None, "", HashMap::new(), HashMap::new(), herr)
    } else if has_mac.is_none() {
        (user_paths, fstats, "", HashMap::new(), HashMap::new(), None)
    } else {
        let (src_shas, srcs, cerr) = xal_package_unit_srcs_loop(fstats, None, None);
        if al_truthy(cerr) {
            (None, None, "", HashMap::new(), HashMap::new(), cerr)
        } else {
            let ts = sys_time_ns().to_string();
            let memo_path = xal_prelude_memo_path(cache_dir, comp_key, src_shas);
            let memo = xal_read_authentic(secret, memo_path);
            if (!memo.is_none()) {
                xal_macro_fstats_from_prelude(memo, user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)
            } else {
                let (pre_txt, perr) = xal_extract_macro_prelude(srcs, compiler_bin, cache_dir, ts);
                if al_truthy(perr) {
                    (None, None, "", HashMap::new(), HashMap::new(), perr)
                } else {
                    let mw = xa_try(
                        (|| {
                            xal_atomic_write_auth_ts(secret, pre_txt, memo_path, 420, "xmq", ts)
                        })
                    );
                    if (al_eq(al_at(mw, 0), sym("ok")) && al_truthy(al_at(mw, 1))) {
                        None;
                    } else {
                        xal_cleanup_atomic_tmps(memo_path, "xmq", ts);
                    }
                    xal_macro_fstats_from_prelude(pre_txt, user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)
                }
            }
        }
    }
}

/// Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses.
// !caps: (!fs-ro !try)
pub fn xal_plan_user_objs(orig_paths: Val, paths: Val, hashes: Val, sizes: Val, sums: Val, idx: Val, compiler_bin: Val, compiler_key: Val, cache_dir: Val, secret: Val, gmap: Val, umap: Val, cmap: Val, mod_sig_map: Val, global_decls_h16: Val, ictx: Val, tgt_tag: Val, used_ids: Val, x2paths_rev: Val, jobs_rev: Val, uhits: Val, umisses: Val, raws_map: Val) -> Val {
    if paths.is_none() {
        vec![reverse(x2paths_rev), reverse(jobs_rev), uhits, umisses, raws_map]
    } else {
        let orig_path = head(orig_paths);
        let src_path = head(paths);
        let src_h16 = head(hashes);
        let src_sz = head(sizes);
        let sum_2 = head(sums);
        let base_id = concat("o", xal_hash8(orig_path), "_");
        let obj_id = (if used_ids.contains_key(base_id) { concat(base_id, idx.to_string(), "_") } else { base_id });
        let nused = map_put(used_ids, obj_id, true);
        let cbin = al_at(sum_2, 5);
        let pbin = al_at(sum_2, 10);
        let ibin = al_at(sum_2, 6);
        let xms = xal_xif_mods_for(idx, cbin, pbin, ibin, ictx);
        let xcbin = (if ((al_at(xms, 2)).len() == 0) { cbin } else { concat(cbin, al_at(xms, 2)) });
        let exts_raw = if (ibin.len() == 0) {
            xal_collect_externs_bin(xcbin, 0, xcbin.len(), gmap, umap, cmap, None)
        } else {
            {
                let self_sigs = xal_collect_tbin_set(al_at(sum_2, 4), 0, (al_at(sum_2, 4)).len(), HashMap::new());
                let em0: XalUniqAnyMap = xal_collect_externs_map(xcbin, 0, xcbin.len(), gmap, umap, cmap, HashMap::new());
                let em1 = xal_collect_import_externs(ibin, 0, ibin.len(), mod_sig_map, self_sigs, em0);
                xal_map_to_alist(map_keys(em1), em1, None)
            }
        };
        let selfrec = (al_at(ictx, 0)).get(idx);
        let exts = xal_sort_by_car_str(xal_xif_drop_self(exts_raw, xal_xif_self_names(al_at(selfrec, 2), HashMap::new()), None));
        let ext_bytes = concat(xal_format_externs(exts), xal_xif_items_with_pins(xal_xif_text_of(xms, cbin, ictx), xal_xif_pin_for(ictx, idx)));
        let key_parts = if (global_decls_h16.len() == 0) {
            vec![compiler_key, "xif5", obj_id, src_h16, ext_bytes]
        } else {
            vec![compiler_key, "xif5", obj_id, src_h16, ext_bytes, global_decls_h16]
        };
        let key16 = xal_hash16_multi(key_parts);
        let raw_stem = xal_strip_ext(xal_path_basename(orig_path));
        let stem = xal_safe_stem(raw_stem, concat("eng", idx.to_string()));
        let x2path = xal_path_join(cache_dir, concat(stem, "_", key16, ".xao2"));
        let raw_hit = xal_read_authentic(secret, x2path);
        if al_truthy(raw_hit) {
            xal_plan_user_objs(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1)), compiler_bin, compiler_key, cache_dir, secret, gmap, umap, cmap, mod_sig_map, global_decls_h16, ictx, tgt_tag, nused, cons(x2path, x2paths_rev), jobs_rev, al_wrap((uhits + 1)), umisses, map_put(raws_map, x2path, raw_hit))
        } else {
            let tc_mode = (if pairp(tgt_tag) { tail(tgt_tag) } else { "" });
            let real_tgt = (if pairp(tgt_tag) { head(tgt_tag) } else { tgt_tag });
            let job = vec![
                sym("user"),
                compiler_bin,
                src_path,
                obj_id,
                vec![stem, ext_bytes, cache_dir, idx, src_h16, orig_path, real_tgt, tc_mode],
                x2path,
                src_sz,
                secret
            ];
            xal_plan_user_objs(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1)), compiler_bin, compiler_key, cache_dir, secret, gmap, umap, cmap, mod_sig_map, global_decls_h16, ictx, tgt_tag, nused, cons(x2path, x2paths_rev), cons(job, jobs_rev), uhits, al_wrap((umisses + 1)), raws_map)
        }
    }
}

/// Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map.
// !caps: (!fs-ro !try)
pub fn xal_plan_all_objs(orig_paths: Val, paths: Val, hashes: Val, sizes: Val, sums: Val, cfg: Val, raws_map: Val) -> Val {
    let gmap = al_at(cfg, 3);
    let umap = al_at(cfg, 4);
    let cmap = al_at(cfg, 5);
    let tgt_tag = al_vec_get_or(cfg, 8, None);
    let mod_sig_map = xal_build_mod_sig_map(sums, gmap, umap, cmap);
    let gdecls = xal_collect_global_decls_h16(sums, None, None);
    let r = xal_plan_user_objs(orig_paths, paths, hashes, sizes, sums, 0, al_at(cfg, 0), al_at(cfg, 1), al_at(cfg, 2), al_at(cfg, 6), gmap, umap, cmap, mod_sig_map, gdecls, al_at(cfg, 7), tgt_tag, HashMap::new(), None, None, 0, 0, raws_map);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))
}

/// Convert nanoseconds to rounded tenths of a millisecond for build timing summaries.
pub fn xal_ns_to_ms10(ns: i64) -> i64 {
    al_wrap(al_div(al_wrap((ns + 50000)), 100000))
}

/// Format tenths of a millisecond as '<whole>.<frac>'.
pub fn xal_fmt_ms10(ms10: i64) -> String {
    concat((al_wrap(al_div(ms10, 10))).to_string(), ".", (al_mod(ms10, 10)).to_string())
}

/// Clean up an unused preflight staging directory when a build aborts before ELF publication.
// !caps: !exec
pub fn xal_cleanup_stage_info(stage_info: Val) -> Val {
    if (al_truthy(stage_info) && al_eq(al_at(stage_info, 0), sym("stage"))) {
        xal_rm_empty_stage(al_at(stage_info, 1))
    } else {
        None
    }
}

/// Shared load+link tail for both plan-hit fast path and full incremental build path
// !caps: (!io !fs !exec !actors !try)
pub fn xal_finish_build_staged(all_x2s: Val, verified_raws: Val, raws_map: Val, meta: Val, t_tot0: Val, scan_ns: Val, comp_ns: Val, stage_info: Val) -> Val {
    let out_elf = al_at(meta, 0);
    let manifest_path = al_at(meta, 1);
    let compiler_bin = al_at(meta, 2);
    let cache_dir = al_at(meta, 3);
    let n_user = al_at(meta, 4);
    let include_stdlib = al_at(meta, 5);
    let hits = al_at(meta, 6);
    let misses_tot = al_at(meta, 7);
    let uhits = al_at(meta, 8);
    let umisses = al_at(meta, 9);
    let rt_hit = al_at(meta, 10);
    let std_hit = al_at(meta, 11);
    let nw = al_at(meta, 12);
    let bss_size = al_at(meta, 13);
    let t_load0 = sys_time_ns();
    let eff_stage = if (al_truthy(stage_info) && al_eq(al_at(stage_info, 0), sym("priv"))) {
        vec![sym("priv"), al_at(stage_info, 1), sys_time_ns().to_string()]
    } else {
        stage_info
    };
    let (loaded, lerr) = xal_load_xao2_seq_map(al_at(meta, 14), all_x2s, verified_raws, raws_map, None);
    if al_truthy(lerr) {
        xal_cleanup_stage_info(stage_info);
        (None, lerr)
    } else {
        let rt_obj = map_put(head(loaded), 2, true);
        let all_objs = cons(rt_obj, tail(loaded));
        let load_ns = al_wrap((sys_time_ns() - t_load0));
        let t_link0 = sys_time_ns();
        let (lstats, lkerr) = xal_link_xao_objects_staged(all_objs, out_elf, bss_size, nw, eff_stage);
        if al_truthy(lkerr) {
            xal_cleanup_stage_info(stage_info);
            (None, lkerr)
        } else {
            let link_ns = al_wrap((sys_time_ns() - t_link0));
            let tot_ns = al_wrap((sys_time_ns() - t_tot0));
            (vec![
                out_elf,
                manifest_path,
                compiler_bin,
                cache_dir,
                xal_list_len(all_objs),
                n_user,
                include_stdlib,
                hits,
                misses_tot,
                uhits,
                umisses,
                rt_hit,
                std_hit,
                xal_ns_to_ms10(scan_ns),
                xal_ns_to_ms10(comp_ns),
                xal_ns_to_ms10(load_ns),
                xal_ns_to_ms10(link_ns),
                xal_ns_to_ms10(tot_ns),
                al_at(lstats, 1),
                al_at(lstats, 2),
                al_at(lstats, 3),
                al_at(lstats, 5),
                al_at(lstats, 6),
                al_at(lstats, 7),
                al_at(lstats, 8)
            ], None)
        }
    }
}

/// Shared load+link tail without preflight staging info.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_finish_build(all_x2s: Val, verified_raws: Val, meta: Val, t_tot0: Val, scan_ns: Val, comp_ns: Val) -> Val {
    xal_finish_build_staged(all_x2s, verified_raws, None, meta, t_tot0, scan_ns, comp_ns, None)
}

/// Main incremental build entry: returns (values stats-vec err-or-nil)
/// Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
/// `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
/// (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
pub fn xal_reap_stale_tmps_script() -> String {
    concat("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; ", "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" ", "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; ")
}

/// Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
/// the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
/// key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
/// Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
/// old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
/// without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
/// Regular, user-owned, non-symlink files directly inside the validated cache dir only.
pub fn xal_reap_old_format_script() -> String {
    concat("/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" ", "-regextype posix-extended -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' ", "-exec /bin/sh -c 'for f; do case \"$f\" in ", "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; ", "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; ", "esac; done' _ {} + 2>/dev/null || true; ")
}

/// Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`.
pub fn xal_hex_run_p(s: Val, i: Val, rem: Val) -> Val {
    if (rem <= 0) {
        true
    } else {
        let b = al_at(s, i);
        if (((b >= 48) && (b <= 57)) || ((b >= 97) && (b <= 102))) {
            xal_hex_run_p(s, al_wrap((i + 1)), al_wrap((rem - 1)))
        } else {
            None
        }
    }
}

/// Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys).
pub fn xal_legacy_hex16_before_p(s: Val, end: Val) -> Val {
    if (end >= 18) {
        if (al_at(s, al_wrap((end - 17))) == 95) {
            xal_hex_run_p(s, al_wrap((end - 16)), 16)
        } else {
            None
        }
    } else {
        None
    }
}

/// Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]).
pub fn xal_may_be_legacy_entry_p(name: Val) -> Val {
    let n = name.len();
    if ((n >= 12) &&
        al_truthy(string_eq_at(name, 0, "_sigs_v")) &&
        (al_at(name, 7) >= 49) &&
        (al_at(name, 7) <= 53)) {
        true
    } else if ((n >= 12) && al_truthy(string_eq_at(name, 0, "_plan_v1.bin"))) {
        true
    } else if ((n >= 23) && al_truthy(string_eq_at(name, al_wrap((n - 5)), ".xao2"))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 5)))
    } else if ((n >= 27) && al_truthy(string_eq_at(name, al_wrap((n - 9)), ".xao2.mac"))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 9)))
    } else if ((n >= 22) && al_truthy(string_eq_at(name, al_wrap((n - 4)), ".xif"))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 4)))
    } else if ((n >= 26) && al_truthy(string_eq_at(name, al_wrap((n - 8)), ".xif.mac"))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 8)))
    } else if ((n >= 22) && al_truthy(string_eq_at(name, al_wrap((n - 4)), ".xme"))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 4)))
    } else if ((n >= 26) && al_truthy(string_eq_at(name, al_wrap((n - 8)), ".xme.mac"))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 8)))
    } else {
        None
    }
}

/// Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed.
pub fn xal_scan_reap_needs_loop(ents: Val, need_tmp: Val, need_old: Val) -> Val {
    if (ents.is_none() || (al_truthy(need_tmp) && al_truthy(need_old))) {
        (need_tmp, need_old)
    } else {
        let nm = head(ents);
        let nt = if al_truthy(need_tmp) {
            need_tmp
        } else {
            (if (nm.len() >= 5) { string_eq_at(nm, 0, ".tmp_") } else { None })
        };
        let no = (if al_truthy(need_old) { need_old } else { xal_may_be_legacy_entry_p(nm) });
        xal_scan_reap_needs_loop(tail(ents), nt, no)
    }
}

/// Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches.
// !caps: (!fs-ro !try)
pub fn xal_cache_reap_needs(dir: Val) -> Val {
    let rd = xa_try(
        (|| {
            sys_readdir(dir)
        })
    );
    if al_eq(al_at(rd, 0), sym("ok")) {
        xal_scan_reap_needs_loop(al_at(rd, 1), None, None)
    } else {
        (true, true)
    }
}

/// POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
/// using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
pub fn xal_check_cache_entries_script() -> Val {
    concat("_ce_find() { bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 ", "\\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; ", "set --; _cnt=0; _over=0; ", "for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do ", "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; ", "_cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; ", "set -- \"$@\" \"$_e\"; done; ", "if [ \"$_over\" -eq 1 ]; then _ce_find; ", "elif [ $# -gt 0 ]; then ", "if _cs=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null); then ", "_nl=$(printf '\\n_'); _nl=${_nl%_}; ", "set -f; IFS=$_nl; for _ln in $_cs; do ", "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; ", "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && ", "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; ", "done; unset IFS; set +f; else _ce_find; fi; fi; ")
}

/// Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL).
pub fn xal_has_bad_ctrl_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if ((al_at(s, i) < 32) || (al_at(s, i) == 127)) {
        true
    } else {
        xal_has_bad_ctrl_loop(s, al_wrap((i + 1)), n)
    }
}

/// Return true if a path contains unsafe ASCII control bytes.
pub fn xal_has_bad_ctrl_p(s: Val) -> Val {
    if s.is_none() {
        None
    } else {
        xal_has_bad_ctrl_loop(s, 0, s.len())
    }
}

/// Check whether a path is non-empty and begins with '/'.
pub fn xal_abs_path_p(p: Val) -> Val {
    ((!p.is_none()) && ((p.len() > 0) && (al_at(p, 0) == 47)))
}

/// Check whether a path segment list contains "." or ".." dot segments.
pub fn xal_has_dot_seg_p(segs: Val) -> Val {
    if segs.is_none() {
        None
    } else if ((head(segs) == ".") || (head(segs) == "..")) {
        true
    } else {
        xal_has_dot_seg_p(tail(segs))
    }
}

/// Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK); an entry that cannot be probed
/// (EACCES, ENOTDIR, ELOOP) counts as one, so prefix walks over user-supplied cache paths fail closed.
// !caps: (!fs-ro !try)
pub fn xal_lstat_symlink_p(p: Val) -> Val {
    let st = xal_lstat_or_err(p);
    (al_eq(st, sym("err")) || ((!st.is_none()) && ((nth(2, st) & 61440) == 40960)))
}

/// Check via sys-stat whether a path exists and resolves to a directory.
// !caps: (!fs-ro !try)
pub fn xal_dir_p(p: Val) -> Val {
    let st = xal_stat_quiet(p);
    ((!st.is_none()) && (!(nth(3, st)).is_none()))
}

/// Compare needle bytes against haystack starting at byte offset pos.
pub fn xal_match_at_loop(hay: Val, pos: Val, needle: Val, j: Val, nlen: Val) -> Val {
    if (j >= nlen) {
        true
    } else if (al_at(hay, al_wrap((pos + j))) == al_at(needle, j)) {
        xal_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    } else {
        None
    }
}

/// Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match.
pub fn xal_proc_env_find_loop(buf: Val, pos: Val, n: Val, name: Val, nlen: Val) -> Val {
    if (pos >= n) {
        None
    } else {
        let nul = bytes_find_byte(buf, pos, 0);
        let end = (if (nul < 0) { n } else { nul });
        let elen = al_wrap((end - pos));
        if ((elen > nlen) &&
            (al_at(buf, al_wrap((pos + nlen))) == 61) &&
            al_truthy(xal_match_at_loop(buf, pos, name, 0, nlen))) {
            cons(
                true,
                (&buf[al_wrap((pos + al_wrap((nlen + 1))))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else {
            xal_proc_env_find_loop(buf, al_wrap((end + 1)), n, name, nlen)
        }
    }
}

/// Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
// !caps: (!fs-ro !exec !try)
pub fn xal_getenv(name: Val) -> Val {
    let pr = xa_try(
        (|| {
            read_file("/proc/self/environ")
        })
    );
    if al_eq(al_at(pr, 0), sym("ok")) {
        let buf = al_at(pr, 1);
        let hit = xal_proc_env_find_loop(buf, 0, buf.len(), name, name.len());
        if hit.is_none() {
            None
        } else {
            tail(hit)
        }
    } else {
        let sh_cmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"";
        let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", name], "");
        if (nth(0, ex) == 0) {
            nth(1, ex)
        } else {
            None
        }
    }
}

/// Read physical current working directory via sys-getcwd under xa-try, returning nil on failure.
// !caps: (!fs-ro !try)
pub fn xal_current_dir() -> Val {
    let r = xa_try(
        (|| {
            sys_getcwd()
        })
    );
    if (al_eq(al_at(r, 0), sym("ok")) && al_truthy(xal_abs_path_p(al_at(r, 1)))) {
        al_at(r, 1)
    } else {
        None
    }
}

/// Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f);
/// a component that cannot be probed resolves to nil like a missing one.
// !caps: (!fs-ro !try)
pub fn xal_realpath_f_loop(cur: Val, segs: Val, hops: Val, want_dir: Val) -> Val {
    if (hops > 40) {
        None
    } else if segs.is_none() {
        if (al_truthy(want_dir) &&
            al_truthy({
                let st = xal_lstat_quiet(cur);
                (st.is_none() || (nth(3, st)).is_none())
            })) {
            None
        } else {
            cur
        }
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xal_realpath_f_loop(cur, rem, hops, want_dir)
        } else if (seg == "..") {
            let cst = xal_lstat_quiet(cur);
            if (cst.is_none() || (nth(3, cst)).is_none()) {
                None
            } else {
                xal_realpath_f_loop(xal_abs_parent(cur), rem, hops, want_dir)
            }
        } else {
            let next = (if (cur == "/") { concat("/", seg) } else { concat(cur, "/", seg) });
            let st = xal_lstat_quiet(next);
            if ((!st.is_none()) && ((nth(2, st) & 61440) == 40960)) {
                let tgt = xal_readlink_quiet(next);
                if (tgt.is_none() || (tgt.len() == 0) || al_truthy(xal_has_bad_ctrl_p(tgt))) {
                    None
                } else {
                    let ttrail = ((tgt.len() > 1) && (al_at(tgt, al_wrap((tgt.len() - 1))) == 47));
                    let nwant = (if rem.is_none() { (if al_truthy(want_dir) { want_dir } else { ttrail }) } else { want_dir });
                    let tsegs = xal_split_segs(tgt);
                    let base = (if al_truthy(xal_abs_path_p(tgt)) { "/" } else { cur });
                    xal_realpath_f_loop(base, append(tsegs, rem), al_wrap((hops + 1)), nwant)
                }
            } else if rem.is_none() {
                if (al_truthy(want_dir) && (st.is_none() || (nth(3, st)).is_none())) {
                    None
                } else {
                    next
                }
            } else if ((!st.is_none()) && (!(nth(3, st)).is_none())) {
                xal_realpath_f_loop(next, rem, hops, want_dir)
            } else {
                None
            }
        }
    }
}

/// Resolve canonical absolute path via native syscalls without forking, or return nil on failure.
// !caps: (!fs-ro !try)
pub fn xal_realpath_f(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0) || al_truthy(xal_has_bad_ctrl_p(path))) {
        None
    } else {
        let want_dir = ((path.len() > 1) && (al_at(path, al_wrap((path.len() - 1))) == 47));
        let abs_p = if al_truthy(xal_abs_path_p(path)) {
            path
        } else {
            {
                let cwd = xal_current_dir();
                if cwd.is_none() {
                    None
                } else {
                    xal_path_join(cwd, path)
                }
            }
        };
        if abs_p.is_none() {
            None
        } else {
            xal_realpath_f_loop("/", xal_split_segs(abs_p), 0, want_dir)
        }
    }
}

/// Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil.
// !caps: (!fs-ro !exec !try)
pub fn xal_logical_cwd() -> Val {
    let phys = xal_current_dir();
    if phys.is_none() {
        None
    } else {
        let pwd_raw = xal_getenv("PWD");
        if ((!pwd_raw.is_none()) &&
            al_truthy(xal_abs_path_p(pwd_raw)) &&
            (!al_truthy(xal_has_bad_ctrl_p(pwd_raw)))) {
            let pwd_clean = xal_strip_trail_slashes(pwd_raw);
            if ((!al_truthy(xal_has_dot_seg_p(xal_split_segs(pwd_clean)))) &&
                al_truthy(xal_dir_p(pwd_clean)) &&
                (xal_realpath_f(pwd_clean) == phys)) {
                pwd_clean
            } else {
                phys
            }
        } else {
            phys
        }
    }
}

/// Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
// !caps: (!fs-ro !try)
pub fn xal_walk_abs_symlink_stack(segs: Val, stk: Val) -> Val {
    if segs.is_none() {
        None
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xal_walk_abs_symlink_stack(rem, stk)
        } else if (seg == "..") {
            xal_walk_abs_symlink_stack(rem, (if stk.is_none() { None } else { tail(stk) }))
        } else {
            let next = (if stk.is_none() { concat("/", seg) } else { concat(head(stk), "/", seg) });
            if al_truthy(xal_lstat_symlink_p(next)) {
                next
            } else {
                xal_walk_abs_symlink_stack(rem, cons(next, stk))
            }
        }
    }
}

/// Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks.
// !caps: (!fs-ro !try)
pub fn xal_check_abs_symlink_hit(abs_path: Val) -> Val {
    xal_walk_abs_symlink_stack(xal_split_segs(abs_path), None)
}

/// Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found.
// !caps: (!fs-ro !exec !try)
pub fn xal_path_symlink_hit(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0)) {
        None
    } else if al_truthy(xal_has_bad_ctrl_p(path)) {
        path
    } else {
        let p = xal_strip_trail_slashes(path);
        if al_truthy(xal_abs_path_p(p)) {
            xal_check_abs_symlink_hit(p)
        } else {
            let lcwd = xal_logical_cwd();
            if lcwd.is_none() {
                path
            } else {
                xal_check_abs_symlink_hit(xal_path_join(lcwd, p))
            }
        }
    }
}

/// Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files.
// !caps: (!fs-ro !exec !try)
pub fn xal_prepare_cache_dir(path: Val) -> Val {
    if (path.is_none() ||
        (path.len() == 0) ||
        al_truthy(xal_has_bad_ctrl_p(path)) ||
        (!xal_path_symlink_hit(path).is_none())) {
        None
    } else {
        let cpath = xal_strip_trail_slashes(path);
        let lst = xal_lstat_or_err(cpath);
        if (al_eq(lst, sym("err")) || (al_truthy(lst) && ((nth(2, lst) & 61440) == 40960))) {
            None
        } else {
            let (need_tmp, need_old) = if (al_truthy(lst) && al_truthy(nth(3, lst))) {
    xal_cache_reap_needs(cpath)
} else {
    (None, None)
};
            let check = concat("set -eu; umask 077; LC_ALL=C; export LC_ALL; ", "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "[ ! -L \"$cur\" ] || return 1; done; return 0; }; ", "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(/usr/bin/realpath -m -- \"$1\"); chk_pfx \"$directory\"; ", xal_sh_me_script(), xal_check_ancestors_script(), "[ -d \"$directory\" ] || /usr/bin/mkdir -p -- \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; ", "_ds=$(/usr/bin/stat -c '%u %a' -- \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; { [ \"$2\" = 700 ] || [ \"$2\" = 2700 ]; }; ", xal_check_cache_entries_script(), (if al_truthy(need_tmp) { xal_reap_stale_tmps_script() } else { "" }), (if al_truthy(need_old) { xal_reap_old_format_script() } else { "" }), "printf %s \"$directory\"");
            let res = sys_exec(vec!["/bin/sh", "-c", check, "_", cpath], "");
            if (head(res) == 0) {
                head(tail(res))
            } else {
                None
            }
        }
    }
}

/// Strip trailing '/' bytes from a non-root path.
pub fn xal_strip_trail_slashes_loop(p: Val, hi: Val) -> Val {
    if ((hi > 1) && (al_at(p, al_wrap((hi - 1))) == 47)) {
        xal_strip_trail_slashes_loop(p, al_wrap((hi - 1)))
    } else {
        (&p[0..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Return path with redundant trailing '/' characters removed while preserving "/".
pub fn xal_strip_trail_slashes(p: Val) -> Val {
    let n = p.len();
    if (n <= 1) {
        p
    } else {
        xal_strip_trail_slashes_loop(p, n)
    }
}

/// Tail-recursively split a POSIX path string on '/' into non-empty segments.
pub fn xal_split_segs_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(
            if (i > start) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            }
        )
    } else if (al_at(s, i) == 47) {
        let acc2 = if (i > start) {
            cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        xal_split_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc2)
    } else {
        xal_split_segs_loop(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Split a POSIX path on '/' into non-empty components.
pub fn xal_split_segs(s: Val) -> Val {
    xal_split_segs_loop(s, 0, s.len(), 0, None)
}

/// Pop the last segment of an absolute canonical path, clamping at "/".
pub fn xal_abs_parent(cur: Val) -> Val {
    let n = cur.len();
    if (n <= 1) {
        "/"
    } else {
        let idx = xal_rfind_byte(cur, 47, al_wrap((n - 1)));
        if (idx <= 0) {
            "/"
        } else {
            (&cur[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m; a
/// component that cannot be probed (EACCES, ENOTDIR, ELOOP) yields nil, so callers take the /bin/sh fallback.
// !caps: (!fs-ro !try)
pub fn xal_realpath_m_loop(cur: Val, segs: Val, hops: Val) -> Val {
    if (hops > 40) {
        None
    } else if segs.is_none() {
        cur
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xal_realpath_m_loop(cur, rem, hops)
        } else if (seg == "..") {
            xal_realpath_m_loop(xal_abs_parent(cur), rem, hops)
        } else {
            let next_p = (if (cur == "/") { concat("/", seg) } else { concat(cur, "/", seg) });
            let st = xal_lstat_or_err(next_p);
            if al_eq(st, sym("err")) {
                None
            } else if ((!st.is_none()) && ((nth(2, st) & 61440) == 40960)) {
                let target = xal_readlink_quiet(next_p);
                if (target.is_none() || (target.len() == 0) || al_truthy(xal_has_nul_p(target, 0, target.len()))) {
                    None
                } else {
                    let base = (if (al_at(target, 0) == 47) { "/" } else { cur });
                    xal_realpath_m_loop(base, append(xal_split_segs(target), rem), al_wrap((hops + 1)))
                }
            } else {
                xal_realpath_m_loop(next_p, rem, hops)
            }
        }
    }
}

/// Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop, NUL,
/// an unreadable working directory, or a component that cannot be probed.
// !caps: (!fs-ro !try)
pub fn xal_realpath_missing(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0) || al_truthy(xal_has_nul_p(path, 0, path.len()))) {
        None
    } else {
        let abs_p = if (al_at(path, 0) == 47) {
            path
        } else {
            {
                let cwd = xal_current_dir();
                if (cwd.is_none() || (cwd.len() == 0)) {
                    None
                } else if (cwd == "/") {
                    concat("/", path)
                } else {
                    concat(cwd, "/", path)
                }
            }
        };
        if abs_p.is_none() {
            None
        } else {
            xal_realpath_m_loop("/", xal_split_segs(abs_p), 0)
        }
    }
}

/// Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking.
// !caps: (!fs-ro !try)
pub fn xal_resolve_out_native(out: Val) -> Val {
    if (out.is_none() || (out.len() == 0)) {
        (None, None, None)
    } else {
        let out_r = xal_realpath_missing(out);
        if out_r.is_none() {
            (None, None, None)
        } else {
            let tpath = xal_strip_trail_slashes(out);
            let tn = tpath.len();
            let sl = xal_rfind_byte(tpath, 47, al_wrap((tn - 1)));
            if (tpath == "/") {
                (out_r, "/", "/")
            } else if (sl >= 0) {
                let d = if (sl == 0) {
                    "/"
                } else {
                    (&tpath[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                };
                let b = (&tpath[al_wrap((sl + 1))..tn] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let out_p = xal_realpath_missing(d);
                if out_p.is_none() {
                    (None, None, None)
                } else {
                    let out_d = (if ((b.len() == 0) || (b == ".")) { out_p } else { (if (b == "..") { xal_realpath_missing(concat(out_p, "/..")) } else { (if (out_p == "/") { concat("/", b) } else { concat(out_p, "/", b) }) }) });
                    if out_d.is_none() {
                        (None, None, None)
                    } else {
                        (out_r, out_p, out_d)
                    }
                }
            } else if ((tpath == ".") || (tpath == "..")) {
                let out_p = xal_realpath_missing(".");
                if out_p.is_none() {
                    (None, None, None)
                } else {
                    (out_r, out_p, out_r)
                }
            } else {
                let out_p = xal_realpath_missing(".");
                if out_p.is_none() {
                    (None, None, None)
                } else {
                    (out_r, out_p, (if (out_p == "/") { concat("/", tpath) } else { concat(out_p, "/", tpath) }))
                }
            }
        }
    }
}

/// Check whether canonical path a equals or lies inside canonical directory b.
pub fn xal_in_dir_p(a: Val, b: Val) -> Val {
    let la = a.len();
    let lb = b.len();
    if (a == b) {
        true
    } else if (b == "/") {
        true
    } else if ((la > lb) && al_truthy(string_eq_at(a, 0, b)) && (al_at(a, lb) == 47)) {
        true
    } else {
        None
    }
}

/// Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef).
pub fn xal_stat_may_be_ef_p(st1: Val, st2: Val) -> Val {
    (
        (!st1.is_none()) &&
        (
            (!st2.is_none()) &&
            (
                (head(st1) == head(st2)) &&
                (
                    (head(tail(st1)) == head(tail(st2))) &&
                    ((nth(2, st1) == nth(2, st2)) && (nth(3, st1) == nth(3, st2)))
                )
            )
        )
    )
}

/// Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil.
// !caps: (!fs-ro !try)
pub fn xal_read_proc_env() -> Val {
    let r = xa_try(
        (|| {
            read_file("/proc/self/environ")
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        al_at(r, 1)
    } else {
        None
    }
}

/// Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil.
pub fn xal_env_get_loop(buf: Val, pos: Val, n: Val, pfx: Val, plen: Val) -> Val {
    if (pos >= n) {
        None
    } else {
        let nul = bytes_find_byte(buf, pos, 0);
        let end = (if (nul < 0) { n } else { nul });
        let nxt = (if (nul < 0) { n } else { al_wrap((nul + 1)) });
        if ((al_wrap((end - pos)) >= plen) && al_truthy(string_eq_at(buf, pos, pfx))) {
            (&buf[al_wrap((pos + plen))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            xal_env_get_loop(buf, nxt, n, pfx, plen)
        }
    }
}

/// Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent.
pub fn xal_env_get(env_buf: Val, name: Val) -> Val {
    if env_buf.is_none() {
        None
    } else {
        let pfx = concat(name, "=");
        xal_env_get_loop(env_buf, 0, env_buf.len(), pfx, pfx.len())
    }
}

/// Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script.
pub fn xal_default_key_from_env(env_buf: Val) -> Val {
    let akf = xal_env_get(env_buf, "ALIEN_XAO_KEY_FILE");
    if (al_truthy(akf) && (akf.len() > 0)) {
        (akf, true)
    } else {
        let xdg = xal_env_get(env_buf, "XDG_CONFIG_HOME");
        if (al_truthy(xdg) && (xdg.len() > 0)) {
            (concat(xdg, "/alien/xao-cache.key"), None)
        } else {
            let hm = xal_env_get(env_buf, "HOME");
            if (al_truthy(hm) && (hm.len() > 0)) {
                (concat(hm, "/.config/alien/xao-cache.key"), None)
            } else {
                (None, None)
            }
        }
    }
}

/// Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf").
pub fn xal_trim_trail_lf(s: Val, hi: Val) -> Val {
    if ((hi > 0) && (al_at(s, al_wrap((hi - 1))) == 10)) {
        xal_trim_trail_lf(s, al_wrap((hi - 1)))
    } else {
        (&s[0..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d).
pub fn xal_sh_resolve_out_script() -> String {
    concat("[ -n \"$out\" ] || exit 2; ", "out_r=$(/usr/bin/realpath -m -- \"$out\") || exit 2; ", "t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; ", "case \"$t\" in ", "/) out_p=/; out_d=/ ;; ", "*/*) d=${t%/*}; d=${d:-/}; b=${t##*/}; ", "out_p=$(/usr/bin/realpath -m -- \"$d\") || exit 2; ", "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(/usr/bin/realpath -m -- \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; ", ".|..) out_p=$(/usr/bin/realpath -m -- .) || exit 2; out_d=$out_r ;; ", "*) out_p=$(/usr/bin/realpath -m -- .) || exit 2; out_d=${out_p%/}/$t ;; ", "esac; ")
}

/// Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message.
pub fn xal_format_cache_alias(raw: String) -> String {
    if ((raw.len() >= 4) &&
        ((&raw[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "key:")) {
        concat("XAO output aliases the XAO cache key file: ", (&raw[4..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if ((raw.len() >= 5) &&
        ((&raw[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "plan:")) {
        concat("XAO output aliases the XAO cache plan file: ", (&raw[5..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if ((raw.len() >= 6) &&
        ((&raw[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "cache:")) {
        concat("XAO output aliases the XAO cache directory or a file inside it: ", (&raw[6..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if ((raw.len() >= 6) &&
        ((&raw[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "stage:")) {
        concat("XAO output aliases the XAO private staging directory: ", (&raw[6..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        concat("XAO output aliases an XAO cache path: ", raw)
    }
}

/// Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions.
// !caps: !exec
pub fn xal_output_cache_alias_sh(output: Val, cache_dir: Val, key_path: Val, plan_path: Val, staging_dir: Val) -> Val {
    let check = concat("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; ", xal_sh_resolve_out_script(), "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; ", "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(/usr/bin/realpath -m -- \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; ", "if [ -z \"$kf\" ]; then ", "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; ", "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; ", "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; ", "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; ", "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; ", "if [ -n \"$cdir\" ]; then cr=$(/usr/bin/realpath -m -- \"$cdir\") || exit 2; ", "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; ", "if [ -n \"$sdir\" ]; then sr=$(/usr/bin/realpath -m -- \"$sdir\") || exit 2; ", "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; ", "exit 1");
    let res = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            check,
            "_",
            output,
            (if cache_dir.is_none() { "" } else { cache_dir }),
            (if key_path.is_none() { "" } else { key_path }),
            (if plan_path.is_none() { "" } else { plan_path }),
            (if staging_dir.is_none() { "" } else { staging_dir })
        ],
        ""
    );
    if (head(res) == 0) {
        (xal_format_cache_alias(head(tail(res))), None)
    } else if (head(res) == 1) {
        (None, None)
    } else {
        (None, "Cannot check XAO output against XAO cache paths")
    }
}

/// Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop).
// !caps: (!fs-ro !try)
pub fn xal_native_same_p(out_r: Val, out_d: Val, out_st: Val, target: Val) -> Val {
    let tr = xal_realpath_missing(target);
    if tr.is_none() {
        sym("fallback")
    } else if ((out_r == tr) || (out_d == tr)) {
        sym("yes")
    } else if (al_truthy(out_st) && al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(target)))) {
        sym("fallback")
    } else {
        sym("no")
    }
}

/// Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)).
// !caps: (!fs-ro !try)
pub fn xal_native_in_dir_p(out_r: Val, out_p: Val, out_d: Val, out_st: Val, dir: Val) -> Val {
    let dr = xal_realpath_missing(dir);
    if dr.is_none() {
        (sym("fallback"), None)
    } else if (al_truthy(xal_in_dir_p(out_r, dr)) ||
        al_truthy(xal_in_dir_p(out_d, dr)) ||
        al_truthy(xal_in_dir_p(out_p, dr))) {
        (sym("yes"), dr)
    } else if (al_truthy(out_st) && al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(dir)))) {
        (sym("fallback"), dr)
    } else {
        (sym("no"), dr)
    }
}

/// Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
/// or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
// !caps: (!fs-ro !exec !try)
pub fn xal_output_cache_alias(output: Val, cache_dir: Val, key_path: Val, plan_path: Val, staging_dir: Val) -> Val {
    let (out_r, out_p, out_d) = xal_resolve_out_native(output);
    if out_r.is_none() {
        xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
    } else {
        let env_buf = (if (key_path.is_none() || (key_path.len() == 0)) { xal_read_proc_env() } else { None });
        let kf = (if (al_truthy(key_path) && (key_path.len() > 0)) { key_path } else { (if env_buf.is_none() { None } else { {
            let (dkf, _exp) = xal_default_key_from_env(env_buf);
            if al_truthy(dkf) {
                dkf
            } else {
                ""
            }
        } }) });
        if kf.is_none() {
            xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
        } else {
            let out_st = xal_stat_quiet(output);
            let kres = (if (kf.len() > 0) { xal_native_same_p(out_r, out_d, out_st, kf) } else { sym("no") });
            if al_eq(kres, sym("yes")) {
                (xal_format_cache_alias(concat("key:", kf)), None)
            } else if al_eq(kres, sym("fallback")) {
                xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
            } else {
                let pres = if (al_truthy(plan_path) && (plan_path.len() > 0)) {
                    xal_native_same_p(out_r, out_d, out_st, plan_path)
                } else {
                    sym("no")
                };
                if al_eq(pres, sym("yes")) {
                    (xal_format_cache_alias(concat("plan:", plan_path)), None)
                } else if al_eq(pres, sym("fallback")) {
                    xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                } else {
                    let (cres, cr) = if (al_truthy(cache_dir) && (cache_dir.len() > 0)) {
    xal_native_in_dir_p(out_r, out_p, out_d, out_st, cache_dir)
} else {
    (sym("no"), None)
};
                    if al_eq(cres, sym("yes")) {
                        (xal_format_cache_alias(concat("cache:", cr)), None)
                    } else if al_eq(cres, sym("fallback")) {
                        xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                    } else {
                        let (sres, sr) = if (al_truthy(staging_dir) && (staging_dir.len() > 0)) {
    xal_native_in_dir_p(out_r, out_p, out_d, out_st, staging_dir)
} else {
    (sym("no"), None)
};
                        if al_eq(sres, sym("yes")) {
                            (xal_format_cache_alias(concat("stage:", sr)), None)
                        } else if al_eq(sres, sym("fallback")) {
                            xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                        } else {
                            (None, None)
                        }
                    }
                }
            }
        }
    }
}

/// Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file.
// !caps: !exec
pub fn xal_output_input_alias_loop(output: String, inputs: XalStrList, batch_size: i64) -> Val {
    if inputs.is_none() {
        (None, None)
    } else {
        let (batch, remaining) = xal_split_prefix(inputs, batch_size, None);
        let check = concat("out=$1; shift; ", xal_sh_resolve_out_script(), if pairp(tail(batch)) {
            concat("check_batch() { resolved=$(/usr/bin/realpath -m -- \"$@\" && printf .) || return; ", "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; ", "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; ", "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; ", "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; ", "check_batch \"$@\"; ")
        } else {
            ""
        }, "for input do ", "if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; ", "in_r=$(/usr/bin/realpath -m -- \"$input\") || exit 2; ", "if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; ", "done; exit 1");
        let res = sys_exec(cons("/bin/sh", cons("-c", cons(check, cons("_", cons(output, batch))))), "");
        if (head(res) == 0) {
            (head(tail(res)), None)
        } else if (head(res) == 1) {
            xal_output_input_alias_loop(output, remaining, batch_size)
        } else if pairp(tail(batch)) {
            xal_output_input_alias_loop(output, inputs, 1)
        } else {
            (None, "Cannot check XAO output against build inputs")
        }
    }
}

/// Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification.
// !caps: (!fs-ro !try)
pub fn xal_output_input_alias_native_loop(inputs: Val, out_r: Val, out_d: Val, out_st: Val, need_ef: Val) -> Val {
    if inputs.is_none() {
        (None, reverse(need_ef), None)
    } else {
        let inp = head(inputs);
        let in_r = xal_realpath_missing(inp);
        if in_r.is_none() {
            (None, inputs, true)
        } else if ((out_r == in_r) || (out_d == in_r)) {
            (inp, None, None)
        } else if (al_truthy(out_st) && al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(inp)))) {
            xal_output_input_alias_native_loop(tail(inputs), out_r, out_d, out_st, cons(inp, need_ef))
        } else {
            xal_output_input_alias_native_loop(tail(inputs), out_r, out_d, out_st, need_ef)
        }
    }
}

/// Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop).
// !caps: (!fs-ro !exec !try)
pub fn xal_output_input_alias(output: Val, inputs: Val) -> Val {
    let (out_r, _out_p, out_d) = xal_resolve_out_native(output);
    if out_r.is_none() {
        xal_output_input_alias_loop(output, inputs, 16)
    } else {
        let (hit, need_ef, full_fb) = xal_output_input_alias_native_loop(inputs, out_r, out_d, xal_stat_quiet(output), None);
        if al_truthy(hit) {
            (hit, None)
        } else if al_truthy(full_fb) {
            xal_output_input_alias_loop(output, inputs, 16)
        } else if need_ef.is_none() {
            (None, None)
        } else {
            xal_output_input_alias_loop(output, inputs, 16)
        }
    }
}

/// Normalize target triples (x86-64-linux/x86_64-linux, aarch64-linux/arm64-linux) or return nil on invalid targets.
pub fn xal_norm_target(tgt: String) -> Val {
    if ((tgt == "x86_64-linux") || (tgt == "x86-64-linux")) {
        "x86_64-linux"
    } else if ((tgt == "aarch64-linux") || (tgt == "arm64-linux")) {
        "aarch64-linux"
    } else {
        None
    }
}

/// Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
/// Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
// !caps: (!fs-ro !exec !try)
pub fn xal_preflight_build(cache_dir: Val, out_elf: Val) -> Val {
    if (cache_dir.is_none() ||
        (cache_dir.len() == 0) ||
        al_truthy(xal_has_bad_ctrl_p(cache_dir)) ||
        (!xal_path_symlink_hit(cache_dir).is_none())) {
        (sym("bad-cache"), None, None, None, None)
    } else {
        let env_buf = xal_read_proc_env();
        let cdir_clean = xal_strip_trail_slashes(cache_dir);
        let cdir_lst = xal_lstat_or_err(cdir_clean);
        if env_buf.is_none() {
            (sym("fallback"), None, None, None, None)
        } else if (al_eq(cdir_lst, sym("err")) || (al_truthy(cdir_lst) && ((nth(2, cdir_lst) & 61440) == 40960))) {
            (sym("bad-cache"), None, None, None, None)
        } else {
            let (raw_kf, _exp_kf) = xal_default_key_from_env(env_buf);
            let raw_kd = if (al_truthy(raw_kf) && (raw_kf.len() > 1) && (al_at(raw_kf, 0) == 47)) {
                xal_strip_trail_slashes(xal_path_dirname(raw_kf))
            } else {
                None
            };
            let raw_od = xal_path_dirname(out_elf);
            let cdir_r = if (al_truthy(cdir_lst) && al_truthy(nth(3, cdir_lst))) {
                xal_realpath_missing(cdir_clean)
            } else {
                None
            };
            let kd_lst = (if al_truthy(raw_kd) { xal_lstat_quiet(raw_kd) } else { None });
            let kd_sym = (if al_truthy(kd_lst) { ((nth(2, kd_lst) & 61440) == 40960) } else { None });
            let kdir_r = if (al_truthy(kd_lst) && al_truthy(nth(3, kd_lst)) && (!al_truthy(kd_sym))) {
                xal_realpath_missing(raw_kd)
            } else {
                None
            };
            let kf_r = (if al_truthy(kdir_r) { xal_path_join(kdir_r, xal_path_basename(raw_kf)) } else { None });
            let kf_lst = (if al_truthy(kf_r) { xal_lstat_quiet(kf_r) } else { None });
            let od_r = xal_realpath_missing(raw_od);
            let od_st = (if al_truthy(od_r) { xal_stat_quiet(od_r) } else { None });
            if al_truthy(kd_sym) {
                (sym("bad-key"), None, None, None, None)
            } else if (cdir_r.is_none() ||
                kdir_r.is_none() ||
                kf_r.is_none() ||
                kf_lst.is_none() ||
                (!((nth(2, kf_lst) & 61440) == 32768)) ||
                od_r.is_none() ||
                od_st.is_none() ||
                (!(al_truthy(nth(3, od_st))))) {
                (sym("fallback"), None, None, None, None)
            } else {
                let (need_tmp, need_old) = xal_cache_reap_needs(cdir_r);
                let script = concat("set -eu; umask 077; LC_ALL=C; export LC_ALL; ", "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; ", "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "[ ! -L \"$cur\" ] || return 1; done; return 0; }; ", xal_sh_me_script(), xal_pgsafe_defs_script(), "chk_pfx \"$rc\" && { [ \"$rc\" = \"$cdir\" ] || chk_pfx \"$cdir\"; } || exit 11; ", "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; ", "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; ", "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; ", "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; ", "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_e=0; _over=0; ", "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do ", "case \"${_e##*/}\" in '*'|'.[!.]*'|'..?*') [ -e \"$_e\" ] || [ -L \"$_e\" ] || continue;; esac; ", "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; ", "set -- \"$@\" \"$_e\"; done; ", "if [ \"$_over\" -eq 1 ]; then exit 10; fi; ", "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; ", "_nl=$(printf '\\n_'); _nl=${_nl%_}; ", "_k=0; _e1=$((4+_n_c)); _e2=$((_e1+_n_k)); _e3=$((_e2+_n_o)); _ou=; _oa=; ", "chk_anc() { [ \"$_f\" = directory ] || exit $2; ", "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; ", "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; ", "set -f; IFS=$_nl; for _ln in $_st; do _k=$((_k+1)); [ $# -gt 0 ] || exit 10; ", "_u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; ", "if [ \"$_k\" -eq 1 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && { [ \"$_a\" = 700 ] || [ \"$_a\" = 2700 ]; } || exit 11; ", "elif [ \"$_k\" -eq 2 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] || exit 12; ", "elif [ \"$_k\" -eq 3 ]; then [ \"$_u\" = \"$me\" ] && [ $((0$_a & 077)) -eq 0 ] && [ \"$_h\" = 1 ] && ", "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 12; ", "elif [ \"$_k\" -eq 4 ]; then [ \"$_f\" = directory ] || exit 13; _ou=$_u; _oa=$_a; ", "elif [ \"$_k\" -le \"$_e1\" ]; then chk_anc \"$1\" 11; ", "elif [ \"$_k\" -le \"$_e2\" ]; then chk_anc \"$1\" 12; ", "elif [ \"$_k\" -le \"$_e3\" ]; then chk_anc \"$1\" 13; ", "else [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] && [ \"$_h\" = 1 ] && ", "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 11; fi; ", "shift; done; unset IFS; set +f; ", "[ \"$_k\" -eq $((_e3+_n_e)) ] && [ $# -eq 0 ] || exit 10; ", "directory=$cdir; ", (if al_truthy(need_tmp) { xal_reap_stale_tmps_script() } else { "" }), (if al_truthy(need_old) { xal_reap_old_format_script() } else { "" }), "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then ", "printf 'P%s' \"$odir\"; ", "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi");
                let res = sys_exec(vec!["/bin/sh", "-c", script, "_", cdir_clean, cdir_r, raw_kd, kdir_r, kf_r, od_r], "");
                let rc = head(res);
                let out = head(tail(res));
                if (rc == 11) {
                    (sym("bad-cache"), None, None, None, None)
                } else if (rc == 12) {
                    (sym("bad-key"), None, None, None, None)
                } else if (rc == 13) {
                    (sym("bad-out"), None, None, None, None)
                } else if ((!(rc == 0)) || (out.len() < 2)) {
                    (sym("fallback"), None, None, None, None)
                } else {
                    let raw_sec = xal_read_input(kf_r);
                    let sec = (if al_truthy(raw_sec) { xal_trim_trail_lf(raw_sec, raw_sec.len()) } else { None });
                    let tag = al_at(out, 0);
                    let spath = (&out[1..out.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    let sinfo = (if (tag == 80) { vec![sym("priv"), spath, ""] } else { vec![sym("stage"), spath] });
                    if (sec.is_none() || (sec.len() < 32)) {
                        xal_cleanup_stage_info(sinfo);
                        (sym("bad-key"), None, None, None, None)
                    } else {
                        (sym("ok"), cdir_r, kf_r, sec, sinfo)
                    }
                }
            }
        }
    }
}

/// Diagnose a --cache-dir that exists but cannot be searched, or that sits below a directory that cannot be searched,
/// returning a clear error string (nil when the directory is accessible or does not exist yet).
// !caps: (!fs-ro !try)
pub fn xal_cache_dir_access_err(cache_dir: String) -> Val {
    let c = xal_strip_trail_slashes(cache_dir);
    let st = xal_lstat_or_err(c);
    if al_eq(st, sym("err")) {
        concat("Cannot access XAO cache directory (permission denied or not a directory): ", cache_dir)
    } else if (al_truthy(st) &&
        al_truthy(nth(3, st)) &&
        al_eq(xal_lstat_or_err(xal_path_join(c, ".")), sym("err"))) {
        concat("Cannot access XAO cache directory (permission denied): ", cache_dir)
    } else {
        None
    }
}

/// Run the independent filesystem preflight while the coordinator hashes compiler bytes.
// local
// !caps: (!fs-ro !exec !actors !try)
fn xal_preflight_worker(parent: Pid, cache_dir: String, out_elf: String) -> Val {
    let res = xa_try(
        (|| {
            let (status, dir, key, secret, stage) = xal_preflight_build(cache_dir, out_elf);
            vec![status, dir, key, secret, stage]
        })
    );
    send(parent, vec![sym("xal-preflight"), self_(), res])
}

/// Keep the compiler snapshot local; only the small preflight result crosses an actor boundary.
/// Serial/one-worker builds and small compiler files keep the cheaper sequential path.
// local
// !caps: (!fs-ro !exec !actors !try)
fn xal_preflight_and_key(cache_dir: String, out_elf: String, target: String, tc_mode: String, bytes: String, workers: i64) -> Val {
    if ((!(workers == 1)) && (bytes.len() >= 4194304)) {
        let worker = spawn(xal_preflight_worker, vec![self_(), cache_dir, out_elf]);
        let comp_key = xal_compiler_cache_key_tc(target, tc_mode, bytes);
        let r = {
            let __xar_msg = recv(); // recv-match
            if ((is_vec(__xar_msg) && __xar_msg.len() == 3 && (__xar_msg[0] == sym("xal-preflight"))) &&
                (|pid, result| (pid == worker))(__xar_msg[1], __xar_msg[2])) {
                let pid = __xar_msg[1];
                let result = __xar_msg[2];
                result
            } else {
                None
            }
        };
        if al_eq(al_at(r, 0), sym("ok")) {
            let p = al_at(r, 1);
            (al_at(p, 0), al_at(p, 1), al_at(p, 2), al_at(p, 3), al_at(p, 4), comp_key)
        } else {
            panic!("{}", al_at(r, 1));
        }
    } else {
        let (pstat, pdir, kp, sec, sinfo) = xal_preflight_build(cache_dir, out_elf);
        (pstat, pdir, kp, sec, sinfo, None)
    }
}

/// Top-level incremental manifest builder with explicit typecheck mode (`""`, `"strict"`, or `"notc"`).
// !caps: (!io !fs !exec !actors !try)
pub fn xal_build_manifest_target_tc(manifest_path: Val, out_elf: Val, compiler_bin: Val, cache_dir: Val, wb_pair: Val, target: Val, tc_mode: Val) -> Val {
    let ntgt = xal_norm_target((if (target.is_none() || (target == "")) { "x86_64-linux" } else { target }));
    let tcm = (if (tc_mode.is_none() || (tc_mode == "")) { "" } else { tc_mode });
    let cacc = if (cache_dir.is_none() || (cache_dir == "")) {
        None
    } else {
        xal_cache_dir_access_err(cache_dir)
    };
    if ntgt.is_none() {
        (None, concat("Invalid target (expected x86_64-linux or aarch64-linux): ", target))
    } else if al_truthy(cacc) {
        (None, cacc)
    } else {
        let bytes = xal_read_input(compiler_bin);
        if bytes.is_none() {
            (None, concat("Cannot read native compiler: ", compiler_bin))
        } else {
            let pre_plan = xal_path_join(cache_dir, xal_plan_file_name_for(ntgt));
            let (calias, cerr) = xal_output_cache_alias(out_elf, cache_dir, None, pre_plan, None);
            if al_truthy(cerr) {
                (None, cerr)
            } else if al_truthy(calias) {
                (None, calias)
            } else {
                let (upaths, merr) = xal_read_manifest(manifest_path);
                let (ialias, ierr) = if (!al_truthy(merr)) {
    xal_output_input_alias(out_elf, cons(compiler_bin, cons(manifest_path, upaths)))
} else {
    (None, None)
};
                if al_truthy(merr) {
                    (None, merr)
                } else if al_truthy(ierr) {
                    (None, ierr)
                } else if al_truthy(ialias) {
                    (None, concat("XAO output aliases a build input: ", ialias))
                } else {
                    let (pstat, pdir, kp, sec, sinfo, pre_key) = xal_preflight_and_key(cache_dir, out_elf, ntgt, tcm, bytes, head(wb_pair));
                    if al_eq(pstat, sym("bad-cache")) {
                        (None, "XAO cache must be a private, user-owned directory containing regular cache files")
                    } else if al_eq(pstat, sym("bad-key")) {
                        (None, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)")
                    } else if al_eq(pstat, sym("bad-out")) {
                        (None, "Cannot stage XAO output under an untrusted or inaccessible directory")
                    } else if al_eq(pstat, sym("ok")) {
                        let key = (if al_truthy(pre_key) { pre_key } else { xal_compiler_cache_key_tc(ntgt, tcm, bytes) });
                        let sdir = if (al_truthy(sinfo) && al_eq(al_at(sinfo, 0), sym("stage"))) {
                            al_at(sinfo, 1)
                        } else {
                            None
                        };
                        xal_build_manifest_private(manifest_path, out_elf, vec![None, key, compiler_bin, sec, ntgt, kp, sdir, bytes, sinfo, upaths, tcm], pdir, wb_pair)
                    } else {
                        let private_dir = xal_prepare_cache_dir(cache_dir);
                        if private_dir.is_none() {
                            (None, "XAO cache must be a private, user-owned directory containing regular cache files")
                        } else {
                            let (secret, key_path, serr) = xal_resolve_cache_secret_with_path();
                            if al_truthy(serr) {
                                (None, serr)
                            } else {
                                let key = (if al_truthy(pre_key) { pre_key } else { xal_compiler_cache_key_tc(ntgt, tcm, bytes) });
                                xal_build_manifest_private(manifest_path, out_elf, vec![None, key, compiler_bin, secret, ntgt, key_path, None, bytes, None, upaths, tcm], private_dir, wb_pair)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Top-level incremental manifest builder defaulting to normal typechecking.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_build_manifest_target(manifest_path: Val, out_elf: Val, compiler_bin: Val, cache_dir: Val, wb_pair: Val, target: Val) -> Val {
    xal_build_manifest_target_tc(manifest_path, out_elf, compiler_bin, cache_dir, wb_pair, target, "")
}

/// Incremental manifest builder entrypoint defaulting to x86_64-linux.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_build_manifest(manifest_path: String, out_elf: String, compiler_bin: String, cache_dir: String, wb_pair: XalIntPair) -> Val {
    xal_build_manifest_target(manifest_path, out_elf, compiler_bin, cache_dir, wb_pair, "x86_64-linux")
}

/// Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_rt_compile_worker(parent: Pid, job: Vec<Val>) -> Val {
    let err = xal_exec_compile_job(job);
    send(parent, vec![sym("rt-done"), self_(), err])
}

/// Wait for the background _runtime compilation actor (if spawned) and return its error status.
// !caps: !actors
pub fn xal_join_rt_actor(rt_pid: Val) -> Val {
    if rt_pid.is_none() {
        None
    } else {
        let __xar_msg = recv(); // recv-match
        if ((is_vec(__xar_msg) && __xar_msg.len() == 3 && (__xar_msg[0] == sym("rt-done"))) &&
            (|pid, err| (pid == rt_pid))(__xar_msg[1], __xar_msg[2])) {
            let pid = __xar_msg[1];
            let err = __xar_msg[2];
            err
        } else {
            None
        }
    }
}

/// Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_incr_pipeline(user_paths: Val, fstats: Val, src_map: Val, rt_x2: Val, rt_hit: Val, rt_raw: Val, rt_seq_job: Val, manifest_path: Val, out_elf: Val, compiler_bin: Val, comp_key: Val, compiler_label: Val, secret: Val, target: Val, is_a64: Val, cache_dir: Val, nw: Val, bss_size: Val, t_scan0: Val, tc_mode: Val) -> Val {
    let n_user = xal_list_len(user_paths);
    let (eff_paths, eff_fstats, eff_src_map, pre_txt, xme_mowners, xme_iowners, mac_err) = xal_prepare_macro_fstats_with(user_paths, fstats, src_map, comp_key, cache_dir, compiler_bin, secret, nw);
    if al_truthy(mac_err) {
        vec![None, None, 0, 0, mac_err, None]
    } else {
        let sig_cache_path = xal_path_join(cache_dir, xal_sig_file_name_for(target));
        let sig_cache0 = xal_load_sig_cache(secret, sig_cache_path);
        let (hashes, sizes, hit_map, misses) = xal_prep_all_sources(user_paths, eff_fstats, sig_cache0);
        let miss_map = xal_run_scan_misses_with(misses, nw, eff_src_map);
        let changed = xal_first_missing_scan(misses, miss_map);
        if al_truthy(changed) {
            vec![None, None, 0, 0, concat("Source changed during XAO build: ", changed), None]
        } else {
            let (sums, sig_cache1, has_std_parse) = xal_merge_all_summaries(user_paths, hit_map, miss_map, sig_cache0);
            let _sv = if (!misses.is_none()) {
                xal_save_sig_cache(secret, sig_cache_path, sig_cache1)
            } else {
                None
            };
            let include_stdlib = (!al_truthy(has_std_parse));
            let scan_ns = al_wrap((sys_time_ns() - t_scan0));
            let t_comp0 = sys_time_ns();
            let std_x2 = xal_path_join(cache_dir, concat("_stdlib_", comp_key, ".xao2"));
            let std_raw0 = (if al_truthy(include_stdlib) { xal_read_authentic(secret, std_x2) } else { None });
            let std_hit = (if al_truthy(include_stdlib) { (!std_raw0.is_none()) } else { true });
            let std_entry = (if (target == "aarch64-linux") { "xa-compile-stdlib-xao-a64" } else { "xa-compile-stdlib-xao-air-x64" });
            let bj0 = if (al_truthy(include_stdlib) && (!al_truthy(std_hit))) {
                vec![vec![sym("base"), compiler_bin, std_entry, "_stdlib", cache_dir, std_x2, 500000, secret]]
            } else {
                None
            };
            let base_jobs = (if al_truthy(rt_seq_job) { cons(rt_seq_job, bj0) } else { bj0 });
            let (xif_jobs, xif_xps) = xal_xif_collect_loop_with(user_paths, eff_paths, hashes, sizes, 0, comp_key, cache_dir, compiler_bin, secret, eff_src_map, None, None);
            let berr = xal_run_compile_jobs(append(base_jobs, xif_jobs), nw);
            if al_truthy(berr) {
                vec![None, None, 0, 0, berr, None]
            } else {
                let std_raw = if (al_truthy(include_stdlib) && std_raw0.is_none()) {
                    xal_read_authentic(secret, std_x2)
                } else {
                    std_raw0
                };
                let (std_obj, serr) = if al_truthy(include_stdlib) {
    if std_raw.is_none() {
        (None, concat("Missing or unauthenticated XAO2 cache file: ", std_x2))
    } else {
        xal_decode_xao2_safe(std_raw)
    }
} else {
    (None, None)
};
                if al_truthy(serr) {
                    vec![None, None, 0, 0, serr, None]
                } else {
                    let gmap0 = if al_truthy(include_stdlib) {
                        {
                            let eb = al_at(std_obj, 14);
                            xal_seed_stdlib_sigs(eb, 0, eb.len(), HashMap::new())
                        }
                    } else {
                        HashMap::new()
                    };
                    let umap0 = if al_truthy(include_stdlib) {
                        xal_unpack_u64_map(al_at(std_obj, 16))
                    } else {
                        HashMap::new()
                    };
                    let cmap0 = if al_truthy(include_stdlib) {
                        xal_unpack_u64_map(al_at(std_obj, 18))
                    } else {
                        HashMap::new()
                    };
                    let (gmap1, umap, cmap) = xal_merge_all_sigs(sums, gmap0, umap0, cmap0);
                    let (imap0, lerr) = xal_xif_load_all(xif_xps, secret, 0, HashMap::new());
                    if al_truthy(lerr) {
                        vec![None, None, 0, 0, lerr, None]
                    } else {
                        let derr = al_or(
                            xal_xif_dup_check(0, xif_xps.len(), imap0, user_paths, HashMap::new()),
                            || if al_truthy(xal_xif_any_trait_p(0, xif_xps.len(), imap0)) {
                                {
                                    let n_u = xif_xps.len();
                                    let mod_exps = xal_prelude_mod_exports(pre_txt, xal_imap_mod_exports(0, n_u, imap0, HashMap::new()));
                                    let mowners = xal_merge_owner_map(xme_mowners, xal_prelude_macro_owners(pre_txt, n_user, xal_macro_owner_map(user_paths, 0, HashMap::new())));
                                    let iowners = xal_merge_owner_map(xme_iowners, xal_import_owner_map(user_paths, mod_exps, 0, HashMap::new()));
                                    xal_xif_trait_collide_check_with(imap0, sums, n_u, user_paths, mowners, iowners)
                                }
                            } else {
                                None
                            }
                        );
                        if al_truthy(derr) {
                            vec![None, None, 0, 0, derr, None]
                        } else {
                            let (imap, rerr) = xal_xif_refine(imap0, xal_xif_context(imap0, n_user, HashMap::new()), sums, user_paths, eff_paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, eff_src_map, nw);
                            if al_truthy(rerr) {
                                vec![None, None, 0, 0, rerr, None]
                            } else {
                                let ictx = xal_xif_with_pins(xal_xif_context(imap, n_user, xal_stdlib_overrides(sums, gmap0, HashMap::new())), xal_dbase_pins(imap0, n_user));
                                let gmap = xal_xif_seed_gmap(map_keys(al_at(ictx, 2)), al_at(ictx, 2), gmap1);
                                let raws0 = {
                                    let m0 = (if al_truthy(rt_raw) { map_put(HashMap::new(), rt_x2, rt_raw) } else { HashMap::new() });
                                    if al_truthy(std_raw) {
                                        map_put(m0, std_x2, std_raw)
                                    } else {
                                        m0
                                    }
                                };
                                let (user_x2s, comp_jobs, uhits, umisses, raws_map) = xal_plan_all_objs(user_paths, eff_paths, hashes, sizes, sums, vec![compiler_bin, comp_key, cache_dir, gmap, umap, cmap, secret, ictx, cons(target, tc_mode)], raws0);
                                let uerr = xal_run_compile_jobs(comp_jobs, nw);
                                if al_truthy(uerr) {
                                    vec![None, None, 0, 0, uerr, None]
                                } else {
                                    let all_x2s = cons(rt_x2, (if al_truthy(include_stdlib) { cons(std_x2, user_x2s) } else { user_x2s }));
                                    let btot = al_wrap((1 + (if al_truthy(include_stdlib) { 1 } else { 0 })));
                                    let bhits = al_wrap(((if al_truthy(rt_hit) { 1 } else { 0 }) + (if (al_truthy(include_stdlib) && al_truthy(std_hit)) { 1 } else { 0 })));
                                    let hits = al_wrap((bhits + uhits));
                                    let misses_tot = al_wrap((al_wrap((btot - bhits)) + umisses));
                                    let meta = vec![
                                        out_elf,
                                        manifest_path,
                                        compiler_label,
                                        cache_dir,
                                        n_user,
                                        include_stdlib,
                                        hits,
                                        misses_tot,
                                        uhits,
                                        umisses,
                                        rt_hit,
                                        std_hit,
                                        nw,
                                        bss_size,
                                        secret
                                    ];
                                    vec![all_x2s, meta, scan_ns, t_comp0, None, raws_map]
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Execute the incremental miss pipeline with a materialized private compiler binary path and save the updated plan.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_miss_build(user_paths: Val, fstats: Val, src_map: Val, mkey: Val, plan_path: Val, manifest_path: Val, out_elf: Val, compiler_bin: Val, comp_key: Val, compiler_label: Val, secret: Val, target: Val, is_a64: Val, cache_dir: Val, nw: Val, bss_size: Val, t_tot0: Val, t_scan0: Val, stage_info: Val, tc_mode: Val) -> Val {
    let rt_x2 = xal_path_join(cache_dir, concat("_runtime_", comp_key, ".xao2"));
    let rt_raw = xal_read_authentic(secret, rt_x2);
    let rt_hit = (!rt_raw.is_none());
    let rt_entry = (if (target == "aarch64-linux") { "xa-compile-rt-xao-a64" } else { "xa-compile-rt-xao-air-x64" });
    let rt_job = if (!al_truthy(rt_hit)) {
        vec![sym("base"), compiler_bin, rt_entry, "_runtime", cache_dir, rt_x2, 200000, secret]
    } else {
        None
    };
    let rt_pid = if (al_truthy(rt_job) && (nw > 1)) {
        spawn(xal_rt_compile_worker, vec![self_(), rt_job])
    } else {
        None
    };
    let rt_seq_job = (if (al_truthy(rt_job) && (nw <= 1)) { rt_job } else { None });
    let pres = xal_incr_pipeline(user_paths, fstats, src_map, rt_x2, rt_hit, rt_raw, rt_seq_job, manifest_path, out_elf, compiler_bin, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_scan0, tc_mode);
    let rt_err = xal_join_rt_actor(rt_pid);
    let pipe_err = al_at(pres, 4);
    if al_truthy(pipe_err) {
        xal_cleanup_stage_info(stage_info);
        (None, pipe_err)
    } else if al_truthy(rt_err) {
        xal_cleanup_stage_info(stage_info);
        (None, rt_err)
    } else {
        let all_x2s = al_at(pres, 0);
        let meta = al_at(pres, 1);
        let scan_ns = al_at(pres, 2);
        let comp_ns = al_wrap((sys_time_ns() - al_at(pres, 3)));
        let raws_map = al_at(pres, 5);
        let _sp = xal_save_plan(secret, plan_path, mkey, al_at(meta, 5), all_x2s);
        xal_finish_build_staged(all_x2s, None, raws_map, meta, t_tot0, scan_ns, comp_ns, stage_info)
    }
}

/// Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700).
// !caps: (!io !fs !try)
pub fn xal_ensure_cached_compiler_snap(cache_dir: Val, comp_key: Val, comp_bytes: Val) -> Val {
    let snap = xal_path_join(cache_dir, concat("_compiler_", comp_key, ".bin"));
    let st = xal_lstat_quiet(snap);
    if (al_truthy(st) &&
        ((nth(2, st) & 61440) == 32768) &&
        (head(st) == comp_bytes.len()) &&
        (!((nth(2, st) & 64) == 0)) &&
        al_truthy({
            let existing = xal_read_input(snap);
            (if al_truthy(existing) { (existing == comp_bytes) } else { None })
        })) {
        snap
    } else {
        let wr = xa_try(
            (|| {
                xal_atomic_write(comp_bytes, snap, 448, "comp")
            })
        );
        if (al_eq(al_at(wr, 0), sym("ok")) && al_truthy(al_at(wr, 1))) {
            snap
        } else {
            None
        }
    }
}

/// Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_miss_with_compiler(user_paths: Val, fstats: Val, src_map: Val, mkey: Val, plan_path: Val, manifest_path: Val, out_elf: Val, compiler_bin: Val, comp_bytes: Val, comp_key: Val, compiler_label: Val, secret: Val, target: Val, is_a64: Val, cache_dir: Val, nw: Val, bss_size: Val, t_tot0: Val, t_scan0: Val, stage_info: Val, tc_mode: Val) -> Val {
    if (!compiler_bin.is_none()) {
        xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
    } else if comp_bytes.is_none() {
        xal_cleanup_stage_info(stage_info);
        (None, "Cannot write the native compiler snapshot")
    } else {
        let cached_snap = xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes);
        if al_truthy(cached_snap) {
            xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, cached_snap, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
        } else {
            let (dir, err) = xal_output_staging(out_elf);
            if al_truthy(err) {
                xal_cleanup_stage_info(stage_info);
                (None, err)
            } else {
                let snapshot = xal_path_join(dir, "compiler");
                let written = xa_try(
                    (|| {
                        bytes_write_file(comp_bytes, snapshot, 448)
                    })
                );
                if al_eq(al_at(written, 0), sym("ok")) {
                    let (stats, build_err) = xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, snapshot, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode);
                    xal_rm_temp_dir(dir);
                    (stats, build_err)
                } else {
                    xal_rm_temp_dir(dir);
                    xal_cleanup_stage_info(stage_info);
                    (None, "Cannot write the native compiler snapshot")
                }
            }
        }
    }
}

/// Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_build_manifest_private(manifest_path: String, out_elf: String, compiler: Vec<Val>, cache_dir: String, wb_pair: XalIntPair) -> Val {
    let workers = head(wb_pair);
    let bss_size = tail(wb_pair);
    let t_tot0 = sys_time_ns();
    let compiler_bin = al_at(compiler, 0);
    let comp_key = al_at(compiler, 1);
    let compiler_label = al_at(compiler, 2);
    let secret = al_at(compiler, 3);
    let raw_target = al_vec_get_or(compiler, 4, "x86_64-linux");
    let key_path = al_vec_get_or(compiler, 5, None);
    let staging_dir = al_vec_get_or(compiler, 6, None);
    let comp_bytes = al_vec_get_or(compiler, 7, None);
    let stage_info = al_vec_get_or(compiler, 8, None);
    let pre_upaths = al_vec_get_or(compiler, 9, None);
    let tc_mode = al_vec_get_or(compiler, 10, "");
    let target = xal_norm_target((if (raw_target.is_none() || (raw_target == "")) { "x86_64-linux" } else { raw_target }));
    let is_a64 = (target == "aarch64-linux");
    if target.is_none() {
        xal_cleanup_stage_info(stage_info);
        (None, concat("Invalid target (expected x86_64-linux or aarch64-linux): ", raw_target))
    } else if ((workers < 0) || (workers > 64)) {
        xal_cleanup_stage_info(stage_info);
        (None, "Invalid workers (must be 0..64)")
    } else if ((bss_size < 0) || (bss_size > 268435456)) {
        xal_cleanup_stage_info(stage_info);
        (None, "Invalid bss-size (must be 0..268435456)")
    } else {
        let nw = (if (workers <= 0) { 4 } else { workers });
        let t_scan0 = sys_time_ns();
        let plan_path = xal_path_join(cache_dir, xal_plan_file_name_for(target));
        let (calias, cerr) = xal_output_cache_alias(out_elf, cache_dir, key_path, plan_path, staging_dir);
        if al_truthy(cerr) {
            xal_cleanup_stage_info(stage_info);
            (None, cerr)
        } else if al_truthy(calias) {
            xal_cleanup_stage_info(stage_info);
            (None, calias)
        } else {
            let (user_paths, merr) = (if al_truthy(pre_upaths) { (pre_upaths, None) } else { xal_read_manifest(manifest_path) });
            let (alias, alias_err) = if ((!al_truthy(merr)) && pre_upaths.is_none()) {
    xal_output_input_alias(out_elf, cons(compiler_label, cons(manifest_path, user_paths)))
} else {
    (None, None)
};
            if al_truthy(merr) {
                xal_cleanup_stage_info(stage_info);
                (None, merr)
            } else if al_truthy(alias_err) {
                xal_cleanup_stage_info(stage_info);
                (None, alias_err)
            } else if al_truthy(alias) {
                xal_cleanup_stage_info(stage_info);
                (None, concat("XAO output aliases a build input: ", alias))
            } else {
                let (fstats, src_map, ferr) = xal_hash_all_sources_with_srcs(user_paths, nw);
                if al_truthy(ferr) {
                    xal_cleanup_stage_info(stage_info);
                    (None, ferr)
                } else {
                    let n_user = xal_list_len(user_paths);
                    let mkey = xal_manifest_key(comp_key, fstats);
                    let (plan_ok, p_inc_std, p_x2s, p_raws) = xal_try_load_plan_par(secret, plan_path, mkey, cache_dir, nw);
                    if al_truthy(plan_ok) {
                        let scan_ns = al_wrap((sys_time_ns() - t_scan0));
                        let n_all = xal_list_len(p_x2s);
                        let meta = vec![
                            out_elf,
                            manifest_path,
                            compiler_label,
                            cache_dir,
                            n_user,
                            p_inc_std,
                            n_all,
                            0,
                            n_user,
                            0,
                            true,
                            true,
                            nw,
                            bss_size,
                            secret
                        ];
                        xal_finish_build_staged(p_x2s, p_raws, None, meta, t_tot0, scan_ns, 0, stage_info)
                    } else {
                        let dup_err = xal_manifest_dup_err_with_srcs(user_paths, nw, src_map);
                        if stringp(dup_err) {
                            xal_cleanup_stage_info(stage_info);
                            (None, dup_err)
                        } else {
                            xal_run_miss_with_compiler(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
                        }
                    }
                }
            }
        }
    }
}

/// Self-test helper appending an x86-64 RIP-relative instruction prefix, 4-byte placeholder, and TEXT_REL32 record.
pub fn xal_emit_rip(code_rev: XalStrList, rels_rev: Vec<XalIntStrPair>, cur_len: i64, pfx_bytes: String, sym_2: String) -> Val {
    let plen = pfx_bytes.len();
    let rel_off = al_wrap((cur_len + plen));
    let nc = cons(bytes_u32(0), cons(pfx_bytes, code_rev));
    let nr = cons(cons(rel_off, sym_2), rels_rev);
    (nc, nr, al_wrap((rel_off + 4)))
}

/// Self-test helper appending literal machine code bytes to the synthetic object code buffer.
pub fn xal_emit_raw(code_rev: XalStrList, cur_len: i64, b: String) -> Val {
    (cons(b, code_rev), al_wrap((cur_len + b.len())))
}

/// Construct a synthetic x86-64 XaoObject verifying global bounds, exports table, and cross-object relocations (returns exit code 42).
pub fn xal_self_test_build_obj2() -> Vec<Val> {
    let (c1, r1, l1) = xal_emit_rip(None, None, 0, xal_bytes_of(vec![72, 141, 5]), "xg_const_val");
    let (c2, l2) = xal_emit_raw(c1, l1, xal_bytes_of(vec![72, 199, 0, 10, 0, 0, 0]));
    let (c3, r3, l3) = xal_emit_rip(c2, r1, l2, xal_bytes_of(vec![72, 141, 5]), "xm_mut_accum");
    let (c4, l4) = xal_emit_raw(c3, l3, xal_bytes_of(vec![72, 199, 0, 2, 0, 0, 0, 195]));
    let pad = xal_align_pad(l4, 16);
    let c5 = (if (pad > 0) { cons(xal_nops(pad), c4) } else { c4 });
    let fn_off = al_wrap((l4 + pad));
    let (c6, r6, l6) = xal_emit_rip(c5, r3, fn_off, xal_bytes_of(vec![72, 141, 53]), "obj2_glob_bounds");
    let (c7, l7) = xal_emit_raw(c6, l6, xal_bytes_of(vec![72, 139, 6, 72, 59, 70, 8, 116, 6, 184, 91, 0, 0, 0, 195]));
    let (c8, r8, l8) = xal_emit_rip(c7, r6, l7, xal_bytes_of(vec![72, 141, 21]), "xg_const_val");
    let (c9, l9) = xal_emit_raw(c8, l8, xal_bytes_of(vec![72, 59, 86, 8, 115, 6, 184, 92, 0, 0, 0, 195, 72, 59, 86, 16, 114, 6, 184, 92, 0, 0, 0, 195]));
    let (c10, l10) = xal_emit_raw(c9, l9, xal_bytes_of(vec![72, 139, 70, 16, 72, 59, 70, 24, 116, 6, 184, 93, 0, 0, 0, 195]));
    let (c11, r11, l11) = xal_emit_rip(c10, r8, l10, xal_bytes_of(vec![72, 141, 13]), "xm_mut_accum");
    let (c12, l12) = xal_emit_raw(c11, l11, xal_bytes_of(vec![72, 59, 78, 24, 115, 6, 184, 94, 0, 0, 0, 195, 72, 59, 78, 32, 114, 6, 184, 94, 0, 0, 0, 195]));
    let (c13, l13) = xal_emit_raw(c12, l12, xal_bytes_of(vec![72, 139, 70, 32, 72, 59, 70, 40, 116, 6, 184, 95, 0, 0, 0, 195]));
    let (c14, r14, l14) = xal_emit_rip(c13, r11, l13, xal_bytes_of(vec![76, 139, 5]), "obj2_exports_ref");
    let (c15, l15) = xal_emit_raw(c14, l14, xal_bytes_of(vec![77, 139, 0]));
    let (c16, r16, l16) = xal_emit_rip(c15, r14, l15, xal_bytes_of(vec![76, 141, 13]), "obj2_name_cstr");
    let (c17, l17) = xal_emit_raw(c16, l16, xal_bytes_of(vec![77, 57, 200, 116, 6, 184, 99, 0, 0, 0, 195, 72, 139, 2, 72, 3, 1]));
    let (c18, r18, l18) = xal_emit_rip(c17, r16, l17, xal_bytes_of(vec![76, 139, 5]), "rt_ptr_to_obj2");
    let (c19, _l19) = xal_emit_raw(c18, l18, xal_bytes_of(vec![73, 3, 0, 195]));
    let cdata = bytes_concat(vec![bytes_u64(30), bytes_u64(0), "mock-fn", bytes_byte(0), bytes_u64(0), xal_zeros(48)]);
    xal_build_obj("o_mock2_", "init_obj2", None, bytes_concat(reverse(c19)), vec![cons("init_obj2", 0), cons("obj2_get_exit_code", fn_off)], reverse(r18), bytes_u64(0), vec![cons("xg_const_val", 0)], bytes_u64(0), vec![cons("xm_mut_accum", 0)], cdata, vec![
        cons("obj2_cval", 0),
        cons("obj2_clo_ptr", 8),
        cons("obj2_name_cstr", 16),
        cons("obj2_exports_ref", 24),
        cons("obj2_glob_bounds", 32)
    ], vec![
        cons(8, "obj2_get_exit_code"),
        cons(24, "xa_exports_table"),
        cons(32, "xa_user_globals_start"),
        cons(40, "xa_const_globals_start"),
        cons(48, "xa_const_globals_end"),
        cons(56, "xa_mut_globals_start"),
        cons(64, "xa_mut_globals_end"),
        cons(72, "xa_user_globals_end")
    ], vec![vec!["mock-fn", "obj2_clo_ptr", "obj2_name_cstr", 0]])
}

/// Self-test suite validating signature scanning, module exports, XSG8 round-trip, !unique/cap masks, XIF1 parsing, and CLI bounds.
pub fn xal_run_self_test_sigs() -> Val {
    let sample = bytes_concat(
        vec![
            "; comment (def fake (x) x)\n",
            "(def g-str () \"(def in-str (a) a)\")\n",
            "'(def quoted-fn (q) q)\n",
            "'\"str-clears-quote\" (def after-str (s) s)\n",
            "(defun add-two ; inline comment\n",
            "  (a b) (+ a b *ext-g* (ext-fn a)))\n",
            "(def- helper () nil)\n",
            "(def zero-nil nil 7)\n"
        ]
    );
    let sig = xal_scan_sigs(sample);
    let df = al_at(sig, 0);
    let ldf = al_at(sig, 1);
    let refs = al_at(sig, 3);
    let ext_e0: XalStrAnyPair = cons("ext-fn", 1);
    let ext_e1: XalStrAnyPair = cons("mut", cons(1, 1));
    let ext_e2: XalStrAnyPair = cons("log1", cons(1, cons(0, 1)));
    let ext_e3: XalStrAnyPair = cons("um", cons(2, cons(1, 257)));
    let ext_str = xal_format_externs(vec![ext_e0, ext_e1, ext_e2, ext_e3]);
    if (!((df.len() == 4) &&
        (df.get("g-str") == 0) &&
        (df.get("after-str") == 1) &&
        (df.get("add-two") == 2) &&
        (df.get("zero-nil") == 0))) {
        "Self-test failed: bad defuns map"
    } else if (!((ldf.len() == 1) && (ldf.get("helper") == 0))) {
        "Self-test failed: bad local-defuns map"
    } else if (!(refs.contains_key("*ext-g*") && refs.contains_key("ext-fn"))) {
        "Self-test failed: missing referenced_syms"
    } else if (refs.contains_key("fake") || refs.contains_key("in-str")) {
        "Self-test failed: comment or string leaked into referenced_syms"
    } else if df.contains_key("quoted-fn") {
        "Self-test failed: quoted-fn wrongly recorded as defun"
    } else if (!(ext_str == "((\"ext-fn\" . 1) (\"mut\" 1 . 1) (\"log1\" 1 0 . 1) (\"um\" 2 1 . 257))\n")) {
        concat("Self-test failed: bad format-externs: ", ext_str)
    } else if al_truthy({
        let evil_nm = "z . 0)) ((xif-sig \"id-vec\" 1 (def id-vec (v) -> !vec nil))) ;";
        let evil_ext = xal_format_externs(vec![cons(evil_nm, 0)]);
        let parsed_e = parse_lisp(evil_ext);
        (!(pairp(parsed_e) &&
            tail(parsed_e).is_none() &&
            pairp(head(parsed_e)) &&
            tail(head(parsed_e)).is_none() &&
            (head(head(head(parsed_e))) == evil_nm) &&
            (tail(head(head(parsed_e))) == 0)))
    }) {
        "Self-test failed: xal-format-externs did not neutralize symbol injection"
    } else if (!(al_at(xal_scan_sigs("(def f (xs) `(1 ,@xs))\n"), 3)).contains_key("xa-std-proper-list-p")) {
        "Self-test failed: ,@ splice scanner missed xa-std-proper-list-p ref"
    } else if (!(al_truthy(xal_is_int_slice("99999999999999999999", 0, 20)))) {
        "Self-test failed: BigInt token should scan as integer"
    } else {
        let mod_sample = bytes_concat(
            vec![
                "(import base)\n",
                "(module util.math (export add typed)\n",
                "  (import helper :as h)\n",
                "  (def- priv (x) x)\n",
                "  (def unexp () 1)\n",
                "  (def add (a b) (+ a b))\n",
                "  (def typed ((x i64) (y (vec i64))) -> i64 (+ x 1)))\n"
            ]
        );
        let msig = xal_scan_sigs(mod_sample);
        let mdf = al_at(msig, 0);
        let mldf = al_at(msig, 1);
        let mimps = al_at(msig, 4);
        if (!((mdf.len() == 2) && (mdf.get("util.math/add") == 2) && (mdf.get("util.math/typed") == 2))) {
            "Self-test failed: bad module exported defuns map"
        } else if (!((mldf.len() == 2) && (mldf.get("util.math/priv") == 1) && (mldf.get("util.math/unexp") == 0))) {
            "Self-test failed: bad module local-defuns map"
        } else if (!(mimps.contains_key("base") && mimps.contains_key("helper"))) {
            "Self-test failed: missing module imports"
        } else {
            let (_ov, ok_ov) = xal_parse_int_slice("99999999999999999999", 0, 20);
            if al_truthy(ok_ov) {
                "Self-test failed: integer overflow was not rejected"
            } else {
                let (_o1, e_w) = xal_parse_cli(vec!["--workers", "65"], xal_default_cli_opts());
                if e_w.is_none() {
                    "Self-test failed: --workers 65 was not rejected"
                } else {
                    let (_o2, e_b) = xal_parse_cli(vec!["--bss-size", "268435457"], xal_default_cli_opts());
                    if e_b.is_none() {
                        "Self-test failed: --bss-size > 256MiB was not rejected"
                    } else {
                        let xif_err = {
                            let e1 = xal_run_self_test_xif();
                            if al_truthy(e1) {
                                e1
                            } else {
                                xal_run_self_test_xif_closure()
                            }
                        };
                        if al_truthy(xif_err) {
                            xif_err
                        } else {
                            let s_a1 = al_at(xal_scan_sigs("(struct pt (x i64))\n"), 7);
                            let s_a2 = al_at(xal_scan_sigs("(struct pt (x i64) (y i64))\n"), 7);
                            let s_b1 = al_at(xal_scan_sigs("(data box (Box (v i64)))\n"), 7);
                            let s_b2 = al_at(xal_scan_sigs("(data box (Box (v i64)) Empty)\n"), 7);
                            let s_c1 = al_at(xal_scan_sigs("(defmacro m (x) x)\n"), 7);
                            let s_c2 = al_at(xal_scan_sigs("(defmacro m (x) (+ x 1))\n"), 7);
                            let s_d1 = al_at(xal_scan_sigs("(module foo (export a) (import b :only (x) :as c) (def a () 1))\n"), 7);
                            let s_d2 = al_at(xal_scan_sigs("(module foo (export a) (import b :only (x y) :as c) (def a () 1))\n"), 7);
                            let s_d3 = al_at(xal_scan_sigs("(module foo (export a) (import b :only (x) :as d) (def a () 1))\n"), 7);
                            let s_d4 = al_at(xal_scan_sigs("(module foo (export a e) (import b :only (x) :as c) (def a () 1))\n"), 7);
                            let cmap0 = map_put(HashMap::new(), "u.aln", xal_scan_summary("(struct pt (x i64))\n(def f () 1)\n", 30, 7, "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"));
                            let blob = xal_enc_sig_entries(vec!["u.aln"], cmap0, vec![bytes_u32(1), "XSG8"]);
                            let cmap1 = xal_dec_sig_entries(blob, 8, blob.len(), 1, HashMap::new());
                            let sum_u = xal_scan_summary("(def mut ((v !vec)) -> !vec v)\n", 31, 1, "1111111111111111111111111111111111111111111111111111111111111111");
                            let sum_s = xal_scan_summary("(def mut ((v vec)) -> vec v)\n", 30, 1, "2222222222222222222222222222222222222222222222222222222222222222");
                            let umap_u = xal_unpack_u64_map(al_at(sum_u, 8));
                            let umap_s = xal_unpack_u64_map(al_at(sum_s, 8));
                            let ext_u = xal_format_externs(vec![cons("mut", xal_ext_sig_val("mut", 1, umap_u, HashMap::new()))]);
                            let ext_s = xal_format_externs(vec![cons("mut", xal_ext_sig_val("mut", 1, umap_s, HashMap::new()))]);
                            let sum_m = xal_scan_summary("(def mfn ((a i64) (b !i64-vec) (c (vec i64)) (d !map (> (len d) 0))) -> i64 0)\n", 79, 1, "3333333333333333333333333333333333333333333333333333333333333333");
                            let umap_m = xal_unpack_u64_map(al_at(sum_m, 8));
                            let sum_mod = xal_scan_summary("(module um (export mu) (def mu ((v !vec)) -> !vec v) (def hu ((v !vec)) v))\n", 73, 1, "4444444444444444444444444444444444444444444444444444444444444444");
                            let umap_mod = xal_unpack_u64_map(al_at(sum_mod, 8));
                            let sum_c0 = xal_scan_summary("(def cfn (x) x)\n", 15, 1, "5555555555555555555555555555555555555555555555555555555555555555");
                            let sum_c1 = xal_scan_summary("(def cfn (x) !io (print x))\n", 27, 1, "6666666666666666666666666666666666666666666666666666666666666666");
                            let sum_c2 = xal_scan_summary("(def cret ((x i64)) -> (vec i64) (!fs-ro !dyn) x)\n", 50, 1, "7777777777777777777777777777777777777777777777777777777777777777");
                            let sum_c3 = xal_scan_summary("(def cnil nil -> (i64 (> result 0)) (!io !try) 1)\n", 49, 1, "8888888888888888888888888888888888888888888888888888888888888888");
                            let sum_cm = xal_scan_summary("(module cm (export cpub) (def cpub () !exec 1) (def chid () !net 2))\n", 73, 1, "9999999999999999999999999999999999999999999999999999999999999999");
                            let sum_ffi1 = xal_scan_summary("(def f1 (p) !ffi (ffi-ptr-add p 8))\n", 36, 1, "c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1");
                            let sum_ffi2 = xal_scan_summary("(def f2 (p) (!ffi !ffi) (ffi-read-i64 p 0))\n", 44, 1, "c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2");
                            let sum_ffi3 = xal_scan_summary("(def f3 (p) (!io !ffi) (ffi-write-i64 p 0 1))\n", 46, 1, "c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3");
                            let sum_ext1 = xal_scan_summary("(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> f64)\n", 52, 1, "c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4");
                            let sum_ext2 = xal_scan_summary("(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> i64)\n", 52, 1, "c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5");
                            let cpm_c0 = xal_unpack_u64_map(al_at(sum_c0, 9));
                            let cpm_c1 = xal_unpack_u64_map(al_at(sum_c1, 9));
                            let cpm_c2 = xal_unpack_u64_map(al_at(sum_c2, 9));
                            let cpm_c3 = xal_unpack_u64_map(al_at(sum_c3, 9));
                            let cpm_cm = xal_unpack_u64_map(al_at(sum_cm, 9));
                            let cpm_f1 = xal_unpack_u64_map(al_at(sum_ffi1, 9));
                            let cpm_f2 = xal_unpack_u64_map(al_at(sum_ffi2, 9));
                            let cpm_f3 = xal_unpack_u64_map(al_at(sum_ffi3, 9));
                            let ccache0 = map_put(HashMap::new(), "c.aln", sum_c1);
                            let cblob = xal_enc_sig_entries(vec!["c.aln"], ccache0, vec![bytes_u32(1), "XSG8"]);
                            let ccache1 = xal_dec_sig_entries(cblob, 8, cblob.len(), 1, HashMap::new());
                            let sum_mm = xal_scan_summary("(module m (def helper () 99))\n(module n (export g) (def g () (helper)))\n", 72, 1, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa");
                            let sum_mm_loc = xal_scan_summary("(module m (def helper () 99) (def f () (helper)))\n", 50, 1, "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb");
                            let hlp_tok = concat(bytes_u32(6), "helper");
                            let f_tok = concat(bytes_u32(1), "f");
                            if ((string_find(al_at(sum_mm, 5), hlp_tok, 0) < 0) ||
                                (string_find(al_at(sum_mm_loc, 5), hlp_tok, 0) >= 0) ||
                                (string_find(al_at(sum_mm_loc, 10), hlp_tok, 0) < 0)) {
                                "Self-test failed: cross-module top-level extern hidden by sibling module def"
                            } else if ((s_a1 == s_a2) ||
                                (s_b1 == s_b2) ||
                                (s_c1 == s_c2) ||
                                (s_d1 == s_d2) ||
                                (s_d1 == s_d3) ||
                                (s_d1 == s_d4) ||
                                (!(al_at(cmap1.get("u.aln"), 7) == s_a1)) ||
                                (string_find(al_at(cmap1.get("u.aln"), 10), f_tok, 0) < 0)) {
                                "Self-test failed: XSG8 decl signature or pruned-refs round-trip mismatch"
                            } else if ((!(umap_u.get("mut") == 1)) ||
                                umap_s.contains_key("mut") ||
                                (al_at(sum_u, 7) == al_at(sum_s, 7)) ||
                                (!(umap_m.get("mfn") == 10)) ||
                                (!(umap_mod.get("um/mu") == 1)) ||
                                umap_mod.contains_key("um/hu")) {
                                "Self-test failed: !unique umask extraction or hash invalidation"
                            } else if ((!(ext_u == "((\"mut\" 1 . 1))\n")) || (!(ext_s == "((\"mut\" . 1))\n"))) {
                                concat("Self-test failed: !unique externs formatting: ", ext_u, " / ", ext_s)
                            } else if (cpm_c0.contains_key("cfn") ||
                                (!(cpm_c1.get("cfn") == 1)) ||
                                (al_at(sum_c0, 7) == al_at(sum_c1, 7)) ||
                                (!(cpm_c2.get("cret") == 258)) ||
                                (!(cpm_c3.get("cnil") == 129)) ||
                                (!(cpm_cm.get("cm/cpub") == 16)) ||
                                cpm_cm.contains_key("cm/chid") ||
                                (!(al_at(ccache1.get("c.aln"), 9) == al_at(sum_c1, 9))) ||
                                (!(cpm_f1.get("f1") == 512)) ||
                                (!(cpm_f2.get("f2") == 512)) ||
                                (!(cpm_f3.get("f3") == 513)) ||
                                (al_at(sum_ext1, 7) == al_at(sum_ext2, 7)) ||
                                (!al_truthy(xal_cchk_mask_valid_p(512))) ||
                                (!al_truthy(xal_cchk_mask_valid_p(1023))) ||
                                al_truthy(xal_cchk_mask_valid_p(1024)) ||
                                (!al_truthy(xal_cchk_mask_valid_p(66048))) ||
                                (!al_truthy(xal_cchk_mask_valid_p(66559))) ||
                                al_truthy(xal_cchk_mask_valid_p(66560)) ||
                                (!(al_truthy(xal_unit_may_have_iface_p("(extern-c c-h \"hypot\" ((x f64)) -> f64)\n")))) ||
                                (!(al_truthy(xal_unit_may_have_iface_p("(export-c \"my_fn\" my-fn ((x i64)) -> i64)\n"))))) {
                                "Self-test failed: effect cap cmask scan, !ffi bit 9, hash invalidation, or XSG8 cap round-trip"
                            } else {
                                None
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Interface (XIF1) protocol: trigger/meta/sig lines parse, escaped weird names round-trip, bad input is rejected
pub fn xal_run_self_test_xif() -> Val {
    let txt = bytes_concat(
        vec![
            "XIF1\n",
            "T pt make-pt mod:m a\\sb\n",
            "M (__xa_struct_meta \"pt\" 1 (0) 0 (any) nil)\n",
            "S make-pt 1 (def make-pt ((x any)) -> pt nil)\n",
            "S a\\s\"b 1 (def |a \"b| ((x i64)) -> i64 nil)\n"
        ]
    );
    let (rec, err) = xal_xif_parse(txt);
    if al_truthy(err) {
        concat("Self-test failed: interface parse: ", err)
    } else if (!((al_at(rec, 0) == vec!["pt", "make-pt", "mod:m", "a b"]) &&
        (xal_list_len(al_at(rec, 1)) == 1) &&
        (head(al_at(rec, 1)) == "(__xa_struct_meta \"pt\" 1 (0) 0 (any) nil)") &&
        (xal_list_len(al_at(rec, 2)) == 2) &&
        (al_at(head(al_at(rec, 2)), 0) == "make-pt") &&
        (al_at(head(al_at(rec, 2)), 1) == 1) &&
        (al_at(head(al_at(rec, 2)), 2) == "(def make-pt ((x any)) -> pt nil)") &&
        (al_at(head(tail(al_at(rec, 2))), 0) == "a \"b") &&
        (xal_xif_meta_name("(__xa_struct_meta \"p\\\"t\" 1)") == "p\"t"))) {
        "Self-test failed: bad interface record"
    } else {
        let smap = map_put(HashMap::new(), "a \"b", vec![0, 1, "(def |a \"b| ((x i64)) -> i64 nil)"]);
        let sits = xal_xif_sig_items(vec!["a \"b"], smap, None);
        let parsed_s = parse_lisp(head(sits));
        if (!(pairp(parsed_s) && tail(parsed_s).is_none() && (nth(1, head(parsed_s)) == "a \"b"))) {
            "Self-test failed: xal-xif-sig-items did not escape quote in name"
        } else {
            let (_r2, e2) = xal_xif_parse("XIF0\n");
            let (_r3, e3) = xal_xif_parse("XIF1\nS broken\n");
            let (_r4, e4) = xal_xif_parse("XIF1\nS f 1 (def g (x) nil)\n");
            let (_r5, e5) = xal_xif_parse("XIF1\nS f 1 (def f (x) nil) (def h () nil)\n");
            let (_r6, e6) = xal_xif_parse("XIF1\nM (def bogus () 1)\n");
            let (_r7, e7) = xal_xif_parse("XIF1\nT bad\\q\n");
            if (!(al_truthy(e2) &&
                al_truthy(e3) &&
                al_truthy(e4) &&
                al_truthy(e5) &&
                al_truthy(e6) &&
                al_truthy(e7))) {
                "Self-test failed: malformed interface accepted"
            } else {
                let (k1, m1) = xal_iface_header_key("(struct pt (x i64))\n(def f ((a i64)) -> i64 (+ a 1))\n", "fh1");
                let (k2, m2) = xal_iface_header_key("; comment\n(struct pt (x i64))\n(def f ((a i64)) -> i64 (+ a 999))\n", "fh2");
                let (k3, m3) = xal_iface_header_key("(struct pt (x i64))\n(def f ((a i64)) -> f64 (+ a 1))\n", "fh3");
                let (k4, m4) = xal_iface_header_key("(def plain (x) (+ x 1))\n", "fh4");
                let (k5, m5) = xal_iface_header_key("(defmacro m (x) x)\n(def f ((a i64)) -> i64 a)\n", "fh5");
                let (k6, m6) = xal_iface_header_key("(def |f x| ((a i64)) -> i64 a)\n", "fh6");
                if (!(al_truthy(m1) && al_truthy(m2) && (k1 == k2) && (!(k1 == "fh1")))) {
                    "Self-test failed: xal-iface-header-key changed on body-only edit"
                } else if ((!al_truthy(m3)) || (k1 == k3)) {
                    "Self-test failed: xal-iface-header-key missed return-type change"
                } else if al_truthy(m4) {
                    "Self-test failed: xal-iface-header-key false positive on untyped file"
                } else if (!(al_truthy(m5) && (k5 == "fh5"))) {
                    "Self-test failed: xal-iface-header-key did not fail closed on defmacro"
                } else if (!(al_truthy(m6) && (k6 == "fh6"))) {
                    "Self-test failed: xal-iface-header-key did not fail closed on |...|"
                } else {
                    xal_run_self_test_t7_types()
                }
            }
        }
    }
}

/// Verify XIF1 stub validation, header-key invalidation, and XSG8 sig scanning for T7 effect-poly defs and new types.
pub fn xal_run_self_test_t7_types() -> Val {
    let stub_opt = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e nil)";
    let stub_t7 = "(def (t7-fn !e) ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) (!io !e) nil)";
    let stub_bad_hdr = "(def (bad-fn 123) ((x i64)) -> i64 nil)";
    let src_eff1 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None None)))\n";
    let src_eff2 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None (None))))\n";
    let src_eff3 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) (!io !e) (match o ((Some x) (Some (f x))) (None None)))\n";
    let src_eff4 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b (!io !e)))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None None)))\n";
    let src_cap1 = "(def log-x ((x i64)) -> i64 !io x)\n";
    let src_cap2 = "(def log-x ((x i64)) -> i64 !net x)\n";
    let src_t7a = "(def f ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) (if (null x) nil (vec (force fut) \"ok\")))\n";
    let src_t7b = "(def f ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) nil)\n";
    let src_t7c = "(def f ((x (? str)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) nil)\n";
    let src_type1 = "(type OptInt (? i64))\n";
    let src_type2 = "(type OptInt (? str))\n";
    let sig_eff = xal_scan_sigs(src_eff1);
    let sig_ioe = xal_scan_sigs(src_eff3);
    let sig_rev = xal_scan_sigs("(def (rev-cap !e) ((f (fn () i64 (!e !net)))) -> i64 (!e !net) (f))\n");
    let sig_mod = xal_scan_sigs("(module em (export om) (def (om a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) (!io !e) o))\n");
    let dh_t1 = al_at(xal_scan_sigs(src_type1), 7);
    let dh_t2 = al_at(xal_scan_sigs(src_type2), 7);
    if (!(al_truthy(xal_xif_valid_stub_p("option-map", stub_opt)))) {
        "Self-test failed: xal-xif-valid-stub-p rejected effect-poly option-map stub"
    } else if (!(al_truthy(xal_xif_valid_stub_p("t7-fn", stub_t7)))) {
        "Self-test failed: xal-xif-valid-stub-p rejected T7 (?/tuple/future/!e) stub"
    } else if al_truthy(xal_xif_valid_stub_p("bad-fn", stub_bad_hdr)) {
        "Self-test failed: xal-xif-valid-stub-p accepted non-symbol generic header"
    } else if al_truthy(xal_xif_valid_stub_p("bad-dot", "(def (bad-dot a) (x) nil . tail)")) {
        "Self-test failed: xal-xif-valid-stub-p accepted improper stub list"
    } else if (!(((al_at(sig_eff, 0)).get("option-map") == 2) &&
        (!(al_at(sig_eff, 9)).contains_key("option-map")) &&
        ((al_at(sig_ioe, 0)).get("option-map") == 2) &&
        ((al_at(sig_ioe, 9)).get("option-map") == 1) &&
        ((al_at(sig_rev, 0)).get("rev-cap") == 1) &&
        ((al_at(sig_rev, 9)).get("rev-cap") == 8) &&
        ((al_at(sig_mod, 0)).get("em/om") == 2) &&
        ((al_at(sig_mod, 9)).get("em/om") == 1) &&
        ((al_at(xal_scan_sigs("(def (. a) (x) x)\n(def (g . b) (x) x)\n"), 0)).len() == 0))) {
        "Self-test failed: XSG8 scanner missed generic/effect-poly def arity, cap mask, or malformed header rejection"
    } else if (dh_t1 == dh_t2) {
        "Self-test failed: XSG8 decl hash missed (type ...) alias change"
    } else if (!(al_truthy(xal_unit_may_have_iface_p(src_eff1)) &&
        al_truthy(xal_unit_may_have_iface_p(src_t7a)) &&
        al_truthy(xal_unit_may_have_iface_p(src_type1)) &&
        al_truthy(xal_unit_may_have_iface_p("(def f (x) !io (print x))\n")) &&
        al_truthy(xal_unit_may_have_iface_p("(def f (x) (!io !net) (print x))\n")) &&
        al_truthy(xal_unit_may_have_iface_p("(def f (x) (|!io|) (print x))\n")) &&
        al_truthy(xal_unit_may_have_iface_p("(def f (x) (\\!io) (print x))\n")) &&
        al_truthy(xal_unit_may_have_iface_p("(def f (x) (|!io| !net) (print x))\n")) &&
        (!(al_truthy(xal_unit_may_have_iface_p("(def plain (x) (+ x 1))\n")))))) {
        "Self-test failed: xal-unit-may-have-iface-p regression on T7 forms"
    } else {
        let (ke1, me1) = xal_iface_header_key(src_eff1, "e1");
        let (ke2, me2) = xal_iface_header_key(src_eff2, "e2");
        let (ke3, me3) = xal_iface_header_key(src_eff3, "e3");
        let (ke4, me4) = xal_iface_header_key(src_eff4, "e4");
        let (kc1, mc1) = xal_iface_header_key(src_cap1, "c1");
        let (kc2, mc2) = xal_iface_header_key(src_cap2, "c2");
        let (kt1, mt1) = xal_iface_header_key(src_t7a, "t1");
        let (kt2, mt2) = xal_iface_header_key(src_t7b, "t2");
        let (kt3, mt3) = xal_iface_header_key(src_t7c, "t3");
        if (!(al_truthy(me1) && al_truthy(me2) && (ke1 == ke2) && (!(ke1 == "e1")))) {
            "Self-test failed: xal-iface-header-key failed on effect-poly body-only edit"
        } else if ((!al_truthy(me3)) || (ke1 == ke3)) {
            "Self-test failed: xal-iface-header-key missed !e -> (!io !e) cap change"
        } else if ((!al_truthy(me4)) || (ke1 == ke4)) {
            "Self-test failed: xal-iface-header-key missed fn effect param change"
        } else if ((!al_truthy(mc1)) || (!al_truthy(mc2)) || (kc1 == kc2)) {
            "Self-test failed: xal-iface-header-key missed !io -> !net cap change"
        } else if (!(al_truthy(mt1) && al_truthy(mt2) && (kt1 == kt2) && (!(kt1 == "t1")))) {
            "Self-test failed: xal-iface-header-key changed on (?/tuple/future) body-only edit"
        } else if ((!al_truthy(mt3)) || (kt1 == kt3)) {
            "Self-test failed: xal-iface-header-key missed (? i64) -> (? str) change"
        } else {
            xal_run_self_test_t7_multi_unit_eff()
        }
    }
}

/// Verify multi-unit XIF1/XSG8 propagation and !e -> (!io !e) header-key invalidation for effect-polymorphic apply-e.
pub fn xal_run_self_test_t7_multi_unit_eff() -> Val {
    let stub_ae = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e nil)";
    let stub_ae_io = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 (!io !e) nil)";
    let src_u0_e = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (f x))\n";
    let src_u0_e2 = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (+ (f x) 1))\n";
    let src_u0_ioe = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 (!io !e) (f x))\n";
    let src_u0_noret_e = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) !e (f x))\n";
    let src_u0_noret_ioe = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) (!io !e) (f x))\n";
    let src_u1 = "(def main () -> i64 !io (apply-e (lambda ((n i64)) -> i64 (+ n 1)) 41))\n";
    let xif_u0_txt = concat("XIF1\nT apply-e\nS apply-e 2 ", stub_ae, "\n");
    let sum_u0_e = xal_scan_summary(src_u0_e, src_u0_e.len(), 1, "1111111111111111111111111111111111111111111111111111111111111111");
    let sum_u0_ioe = xal_scan_summary(src_u0_ioe, src_u0_ioe.len(), 2, "2222222222222222222222222222222222222222222222222222222222222222");
    let sum_u1 = xal_scan_summary(src_u1, src_u1.len(), 1, "3333333333333333333333333333333333333333333333333333333333333333");
    let cm_u0_e = xal_unpack_u64_map(al_at(sum_u0_e, 9));
    let cm_u0_ioe = xal_unpack_u64_map(al_at(sum_u0_ioe, 9));
    let (rec_u0, perr) = xal_xif_parse(xif_u0_txt);
    if (al_truthy(perr) ||
        (!(al_truthy(xal_xif_valid_stub_p("apply-e", stub_ae)))) ||
        (!(al_truthy(xal_xif_valid_stub_p("apply-e", stub_ae_io))))) {
        "Self-test failed: XIF1 rejected apply-e effect-poly stub"
    } else {
        let imap = map_put(map_put(HashMap::new(), 0, rec_u0), 1, vec![None, None, None]);
        let ictx = xal_xif_context(imap, 2, HashMap::new());
        let xif_for_u1 = xal_xif_text_for(1, al_at(sum_u1, 5), al_at(sum_u1, 10), "", ictx);
        let (ka1, ma1) = xal_iface_header_key(src_u0_e, "ae1");
        let (ka2, ma2) = xal_iface_header_key(src_u0_e2, "ae2");
        let (ka3, ma3) = xal_iface_header_key(src_u0_ioe, "ae3");
        let (kn1, mn1) = xal_iface_header_key(src_u0_noret_e, "an1");
        let (kn2, mn2) = xal_iface_header_key(src_u0_noret_ioe, "an2");
        if (string_find(xif_for_u1, concat("(xif-sig \"apply-e\" 2 ", stub_ae, ")"), 0) < 0) {
            "Self-test failed: multi-unit XIF1 did not propagate apply-e effect-poly stub to caller unit"
        } else if (cm_u0_e.contains_key("apply-e") ||
            (!(cm_u0_ioe.get("apply-e") == 1)) ||
            (al_at(sum_u0_e, 7) == al_at(sum_u0_ioe, 7))) {
            "Self-test failed: XSG8 cmask or decl-hash missed apply-e !e -> (!io !e) change"
        } else if (!(al_truthy(ma1) && al_truthy(ma2) && (ka1 == ka2) && (!(ka1 == "ae1")))) {
            "Self-test failed: xal-iface-header-key changed on apply-e body-only edit"
        } else if ((!al_truthy(ma3)) || (ka1 == ka3)) {
            "Self-test failed: xal-iface-header-key missed apply-e !e -> (!io !e) invalidation"
        } else if ((!al_truthy(mn1)) || (!al_truthy(mn2)) || (kn1 == kn2)) {
            "Self-test failed: xal-iface-header-key missed no-ret apply-e !e -> (!io !e) invalidation"
        } else {
            xal_run_self_test_w8_fixes()
        }
    }
}

/// Verify W8 linker fixes: string return type + !io cap scanning, sole-body !io/(!io) not misparsed as caps,
/// untyped (values ...) XIF1 trigger, bit-16 clo-ok verification, CAP_CHECKED high-bit rejection at the
/// XAO1, binary cchk, and link-check boundaries, the private-xao-v8 cache key bump, and the tc CLI flags.
pub fn xal_run_self_test_w8_fixes() -> Val {
    let s_str = xal_scan_sigs("(def f () -> \"i64\" !io (print 1))\n");
    let s_sb1 = xal_scan_sigs("(def f (!io) !io)\n");
    let s_sb2 = xal_scan_sigs("(def f () (!io))\n");
    let cm_str = al_at(s_str, 9);
    let cm_sb1 = al_at(s_sb1, 9);
    let cm_sb2 = al_at(s_sb2, 9);
    let mv_src = "(def get-p () (values 1 2))\n";
    let base_opts = xal_default_cli_opts();
    let x6_after = xal_xao6_cmd(vec!["comp", "--call", "xa-compile-xao-air-x64", "--strict-types", "--arg", "u0"]);
    let x6_notc = xal_xao6_cmd(vec!["comp", "--call", "xa-compile-xao-a64", "--no-typecheck", "--arg", "u0"]);
    let x6_before = xal_xao6_cmd(vec!["comp", "--strict-types", "--call", "xa-compile-xao-air-x64", "--arg", "u0"]);
    let x6_val_skip = xal_xao6_cmd(vec!["comp", "--arg", "--call", "xa-compile-xao-air-x64"]);
    let cchk_ok = map_put(HashMap::new(), "noisy", 65537);
    let cchk_hi = map_put(HashMap::new(), "noisy", 131073);
    let cchk_hi_clo = map_put(HashMap::new(), "noisy", 196609);
    let cchk_mid = map_put(HashMap::new(), "noisy", 1025);
    let cchk_bare = map_put(HashMap::new(), "noisy", 65536);
    let cchk_neg = map_put(HashMap::new(), "noisy", -1);
    let cexp_io = map_put(HashMap::new(), "noisy", cons(1, 1));
    let want_bad = "Link error: invalid CAP_CHECKED mask for noisy";
    let bin_ok = bytes_concat(vec![bytes_u32(5), "noisy", bytes_u32(65537), bytes_u32(0)]);
    let bin_hi17 = bytes_concat(vec![bytes_u32(5), "noisy", bytes_u32(131073), bytes_u32(0)]);
    let bin_hi63 = bytes_concat(vec![bytes_u32(5), "noisy", bytes_u32(1), bytes_u32(2147483648)]);
    let bin_short = bytes_concat(vec![bytes_u32(5), "noisy", bytes_u32(65537)]);
    let xao1_hi = "XAO1 o_hi_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED noisy 131073\nEND\n";
    let key_v7 = xal_hash16_multi(vec!["private-xao-v7", "x86_64-linux", sha256("same")]);
    let key_v8 = xal_compiler_cache_key("x86_64-linux", "same");
    let key_strict = xal_compiler_cache_key_tc("x86_64-linux", "strict", "same");
    let key_notc = xal_compiler_cache_key_tc("x86_64-linux", "notc", "same");
    let (kmv, mmv) = xal_iface_header_key(mv_src, "mv1");
    let (op1, e1) = xal_parse_cli(vec!["--strict-types"], base_opts);
    let (op2, e2) = xal_parse_cli(vec!["--strict-types", "--no-typecheck"], base_opts);
    let (op3, e3) = xal_parse_cli(vec!["--no-typecheck"], base_opts);
    let (_op4, e4) = xal_parse_cli(vec!["--no-typecheck", "--strict-types"], base_opts);
    let (_xo, e_xao1_hi) = xal_parse_xao1(xao1_hi);
    if (!(cm_str.get("f") == 1)) {
        "Self-test failed: XSG8 missed !io after string literal return type"
    } else if (cm_sb1.contains_key("f") || cm_sb2.contains_key("f")) {
        "Self-test failed: XSG8 misparsed sole-body !io or (!io) as capability clause"
    } else if ((!al_truthy(xal_unit_may_have_iface_p(mv_src))) || (!al_truthy(mmv)) || (!(kmv == "mv1"))) {
        "Self-test failed: untyped (values ...) must trigger XIF1 extraction"
    } else if (!(xal_check_one_cap(sym("clo"), "noisy", 0, None, cchk_ok, cexp_io)).is_none()) {
        "Self-test failed: bit-16 clo-ok flag in obj-cchk must allow verified effect-poly closure pass"
    } else if ((!(xal_check_one_cap(sym("clo"), "noisy", 0, None, cchk_hi, cexp_io) == want_bad)) ||
        (!(xal_check_one_cap(sym("clo"), "noisy", 0, None, cchk_hi_clo, cexp_io) == want_bad)) ||
        (!(xal_check_one_cap(sym("fn"), "noisy", 0, None, cchk_mid, cexp_io) == want_bad)) ||
        (!(xal_check_one_cap(sym("clo"), "noisy", 0, None, cchk_bare, cexp_io) == want_bad)) ||
        (!(xal_check_one_cap(sym("fn"), "noisy", 1, None, cchk_neg, cexp_io) == want_bad))) {
        "Self-test failed: xal-check-one-cap did not reject unvalidated CAP_CHECKED bits"
    } else if e_xao1_hi.is_none() {
        "Self-test failed: xal-parse-xao1 did not reject high-bit CAP_CHECKED"
    } else if ((!(al_truthy(xal_validate_cchk_bin(bin_ok, 0, bin_ok.len())))) ||
        al_truthy(xal_validate_cchk_bin(bin_hi17, 0, bin_hi17.len())) ||
        al_truthy(xal_validate_cchk_bin(bin_hi63, 0, bin_hi63.len())) ||
        al_truthy(xal_validate_cchk_bin(bin_short, 0, bin_short.len()))) {
        "Self-test failed: xal-validate-cchk-bin did not reject high-bit, u64-hi, or truncated CAP_CHECKED"
    } else if ((key_v8 == key_v7) ||
        (key_v8 == key_strict) ||
        (key_v8 == key_notc) ||
        (key_strict == key_notc)) {
        "Self-test failed: private-xao-v8 cache key did not invalidate v7 or isolate tc-mode"
    } else if ((!(x6_after == vec!["comp", "--call", "xa-compile-xao7-air-x64", "--strict-types", "--arg", "u0"])) ||
        (!(x6_notc == vec!["comp", "--call", "xa-compile-xao7-a64", "--no-typecheck", "--arg", "u0"])) ||
        (!(x6_before == vec!["comp", "--strict-types", "--call", "xa-compile-xao7-air-x64", "--arg", "u0"])) ||
        (!x6_val_skip.is_none())) {
        "Self-test failed: xal-xao6-cmd did not preserve XAO7 fast path with tc flags"
    } else if (al_truthy(e1) ||
        (!(al_at(op1, 9) == "strict")) ||
        al_truthy(e3) ||
        (!(al_at(op3, 9) == "notc"))) {
        "Self-test failed: xal-parse-cli did not accept --strict-types / --no-typecheck"
    } else if (e2.is_none() || e4.is_none()) {
        "Self-test failed: xal-parse-cli did not reject --strict-types with --no-typecheck"
    } else {
        xal_run_self_test_t9a_types()
    }
}

/// Verify XIF1 stub validation/serialization, XSG8 arity scanning, and header-key invalidation for the Wave-T9A
/// surface types: typed &rest binders, typed actors (pid M), and closed unions (or T1 T2 ...).
pub fn xal_run_self_test_t9a_types() -> Val {
    let stub_rest = "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 nil)";
    let stub_bare = "(def bare-rest (a &rest xs) nil)";
    let stub_pid = "(def ping ((p (pid Msg)) (x (or i64 str))) -> (pid Msg) nil)";
    let stub_union = "(def pick ((x (? (or i64 str)))) -> (or i64 str (list i64)) nil)";
    let meta_union = "(__xa_type_meta \"u\" 0 nil (or i64 str))";
    let src_rest = "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs)))\n";
    let src_rest2 = "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs) 1))\n";
    let src_rest3 = "(def rest-sum ((a i64) &rest (xs (list str))) -> i64 (+ a (len xs)))\n";
    let src_bare = "(def bare-rest (a &rest xs) (list a xs))\n";
    let src_bare2 = "(def bare-rest (a b) (list a b))\n";
    let src_union = "(def pick ((x (or i64 str))) -> (or i64 str) x)\n";
    let src_union2 = "(def pick ((x (or i64 sym))) -> (or i64 str) x)\n";
    let src_pid = "(def ping ((p (pid i64))) -> (pid i64) p)\n";
    let src_pid2 = "(def ping ((p (pid str))) -> (pid i64) p)\n";
    let xif_txt = concat("XIF1\nT rest-sum ping pick\n", "M ", meta_union, "\n", "S rest-sum 2 ", stub_rest, "\n", "S ping 2 ", stub_pid, "\n", "S pick 1 ", stub_union, "\n");
    let df_rest = al_at(xal_scan_sigs(src_rest), 0);
    let df_bare = al_at(xal_scan_sigs(src_bare), 0);
    let df_pid = al_at(xal_scan_sigs(src_pid), 0);
    let df_union = al_at(xal_scan_sigs(src_union), 0);
    let (rec, perr) = xal_xif_parse(xif_txt);
    if al_truthy(perr) {
        concat("Self-test failed: T9A interface parse: ", perr)
    } else if (!(al_truthy(xal_xif_valid_stub_p("rest-sum", stub_rest)) &&
        al_truthy(xal_xif_valid_stub_p("bare-rest", stub_bare)) &&
        al_truthy(xal_xif_valid_stub_p("ping", stub_pid)) &&
        al_truthy(xal_xif_valid_stub_p("pick", stub_union)) &&
        al_truthy(xal_xif_valid_meta_p(meta_union)))) {
        "Self-test failed: XIF1 rejected a T9A typed &rest / bare &rest / (pid M) / (or ...) stub"
    } else if (!((xal_list_len(al_at(rec, 2)) == 3) &&
        (al_at(head(al_at(rec, 2)), 0) == "rest-sum") &&
        (al_at(head(al_at(rec, 2)), 1) == 2) &&
        (al_at(head(al_at(rec, 2)), 2) == stub_rest))) {
        "Self-test failed: XIF1 did not round-trip the T9A typed &rest stub"
    } else if (!(al_map_get_or(df_rest, "rest-sum", -1) == 2)) {
        "Self-test failed: XSG8 sig scan counted the &rest marker as a parameter"
    } else if (!(al_map_get_or(df_bare, "bare-rest", -1) == 2)) {
        "Self-test failed: XSG8 sig scan miscounted a bare &rest parameter list"
    } else if (!((al_map_get_or(df_pid, "ping", -1) == 1) && (al_map_get_or(df_union, "pick", -1) == 1))) {
        "Self-test failed: XSG8 sig scan miscounted (pid M) / (or ...) parameters"
    } else {
        let (kr1, mr1) = xal_iface_header_key(src_rest, "r1");
        let (kr2, mr2) = xal_iface_header_key(src_rest2, "r2");
        let (kr3, mr3) = xal_iface_header_key(src_rest3, "r3");
        let (kb1, mb1) = xal_iface_header_key(src_bare, "b1");
        let (kb2, mb2) = xal_iface_header_key(src_bare2, "b2");
        let (ku1, mu1) = xal_iface_header_key(src_union, "u1");
        let (ku2, mu2) = xal_iface_header_key(src_union2, "u2");
        let (kp1, mp1) = xal_iface_header_key(src_pid, "p1");
        let (kp2, mp2) = xal_iface_header_key(src_pid2, "p2");
        if (!(al_truthy(mr1) && al_truthy(mr2) && (kr1 == kr2) && (!(kr1 == "r1")))) {
            "Self-test failed: xal-iface-header-key changed on a typed &rest body-only edit"
        } else if ((!al_truthy(mr3)) || (kr1 == kr3)) {
            "Self-test failed: xal-iface-header-key missed &rest (list i64) -> (list str) change"
        } else if (!al_truthy(mb1)) {
            "Self-test failed: xal-iface-header-key treated a bare &rest unit as interface-free"
        } else if (kb1 == kb2) {
            "Self-test failed: xal-iface-header-key missed bare (a &rest xs) -> (a b) change"
        } else if ((!al_truthy(mu1)) || (!al_truthy(mu2)) || (ku1 == ku2)) {
            "Self-test failed: xal-iface-header-key missed (or i64 str) -> (or i64 sym) change"
        } else if ((!al_truthy(mp1)) || (!al_truthy(mp2)) || (kp1 == kp2)) {
            "Self-test failed: xal-iface-header-key missed (pid i64) -> (pid str) change"
        } else {
            xal_run_self_test_t9b_types()
        }
    }
}

/// Verify XIF1 stub validation/serialization, XSG8 arity and uniqueness scanning, and header-key invalidation for the
/// Wave-T9B surface types: effect-parameterized struct/data/type headers and length-indexed vectors, plus a
/// real cross-unit `(type (Handler !e) ...)` alias pulled through the XIF closure by a sibling stub.
pub fn xal_run_self_test_t9b_types() -> Val {
    let stub_eff = "(def (route !e) ((r (Router !e)) (x i64)) -> (Router !e) nil)";
    let stub_vecn = "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> (u8-vec 2) nil)";
    let stub_uvecn = "(def mut ((v (!f64-vec 4)) (w (!vec i64 3))) -> (!u8-vec 2) nil)";
    let meta_eff = "(__xa_type_meta \"handler\" 1 (\"!e\") (fn (i64) i64 !e))";
    let meta_eff_bad = "(__xa_type_meta \"handler\" 1 (fn (i64) i64 !e) nil)";
    let meta_struct = "(__xa_struct_meta \"router\" 1 ((h (fn (i64) i64 !e))))";
    let src_eff = "(def (route !e) ((r (Router !e)) (x i64)) -> (Router !e) !e r)\n";
    let src_eff2 = "(def (route !e) ((r (Router !io)) (x i64)) -> (Router !e) !e r)\n";
    let src_vecn = "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> i64 (f64-vec-len v))\n";
    let src_vecn2 = "(def lanes ((v (f64-vec 8)) (w (vec i64 3))) -> i64 (f64-vec-len v))\n";
    let src_vecn3 = "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> i64 (fx+ 1 (f64-vec-len v)))\n";
    let src_uvecn = "(def mut ((v (!f64-vec 4)) (x i64)) -> i64 (f64-vec-len v))\n";
    let src_struct = "(struct (Router !e) (h (fn (i64) i64 !e)))\n";
    let src_struct2 = "(struct (Router !e) (h (fn (i64) i64 !e)) (nm str))\n";
    let xif_txt = concat("XIF1\nT route lanes mut\n", "M ", meta_eff, "\n", "M ", meta_struct, "\n", "S route 2 ", stub_eff, "\n", "S lanes 2 ", stub_vecn, "\n", "S mut 2 ", stub_uvecn, "\n");
    let df_eff = al_at(xal_scan_sigs(src_eff), 0);
    let df_vecn = al_at(xal_scan_sigs(src_vecn), 0);
    let imap_h = map_put(map_put(map_put(HashMap::new(), 0, vec![vec!["handler"], vec![meta_eff], None]), 1, vec![
        None,
        None,
        vec![vec!["use-h", 2, "(def (use-h !e) ((f (Handler !e)) (x i64)) -> i64 !e nil)"]]
    ]), 2, vec![None, None, None]);
    let ictx_h = xal_xif_context(imap_h, 3, HashMap::new());
    let txt_h = xal_xif_text_for(2, bytes_concat(vec![bytes_u32(5), "use-h"]), "", "", ictx_h);
    let uq_uvecn = al_at(xal_scan_sigs(src_uvecn), 8);
    let (rec, perr) = xal_xif_parse(xif_txt);
    if al_truthy(perr) {
        concat("Self-test failed: T9B interface parse: ", perr)
    } else if (!(al_truthy(xal_xif_valid_stub_p("route", stub_eff)) &&
        al_truthy(xal_xif_valid_stub_p("lanes", stub_vecn)) &&
        al_truthy(xal_xif_valid_stub_p("mut", stub_uvecn)) &&
        al_truthy(xal_xif_valid_meta_p(meta_eff)) &&
        al_truthy(xal_xif_valid_meta_p(meta_struct)))) {
        "Self-test failed: XIF1 rejected a T9B effect-parameterized / length-indexed stub or meta"
    } else if al_truthy(xal_xif_valid_meta_p(meta_eff_bad)) {
        "Self-test failed: XIF1 accepted a __xa_type_meta with tparams and target swapped"
    } else if ((string_find(txt_h, concat("(xif-meta ", concat(meta_eff, ")")), 0) < 0) ||
        (string_find(txt_h, "(xif-sig \"use-h\" 2 ", 0) < 0)) {
        "Self-test failed: XIF closure did not pull the cross-unit (type (Handler !e) ...) alias meta"
    } else if (!((xal_list_len(al_at(rec, 2)) == 3) &&
        (al_at(head(al_at(rec, 2)), 0) == "route") &&
        (al_at(head(al_at(rec, 2)), 1) == 2) &&
        (al_at(head(al_at(rec, 2)), 2) == stub_eff))) {
        "Self-test failed: XIF1 did not round-trip the T9B effect-parameterized stub"
    } else if (!((al_map_get_or(df_eff, "route", -1) == 2) && (al_map_get_or(df_vecn, "lanes", -1) == 2))) {
        "Self-test failed: XSG8 sig scan miscounted (Router !e) / (f64-vec N) parameters"
    } else if (!(al_map_get_or(uq_uvecn, "mut", -1) == 1)) {
        "Self-test failed: XSG8 sig scan lost the unique mask of a (!f64-vec N) parameter"
    } else {
        let (ke1, me1) = xal_iface_header_key(src_eff, "e1");
        let (ke2, me2) = xal_iface_header_key(src_eff2, "e2");
        let (kv1, mv1) = xal_iface_header_key(src_vecn, "v1");
        let (kv2, mv2) = xal_iface_header_key(src_vecn2, "v2");
        let (kv3, mv3) = xal_iface_header_key(src_vecn3, "v3");
        let (ks1, ms1) = xal_iface_header_key(src_struct, "s1");
        let (ks2, ms2) = xal_iface_header_key(src_struct2, "s2");
        if ((!al_truthy(me1)) || (!al_truthy(me2)) || (ke1 == ke2)) {
            "Self-test failed: xal-iface-header-key missed (Router !e) -> (Router !io) change"
        } else if ((!al_truthy(mv1)) || (!al_truthy(mv2)) || (kv1 == kv2)) {
            "Self-test failed: xal-iface-header-key missed (f64-vec 4) -> (f64-vec 8) change"
        } else if (!(al_truthy(mv3) && (kv1 == kv3) && (!(kv1 == "v1")))) {
            "Self-test failed: xal-iface-header-key changed on a length-indexed body-only edit"
        } else if (!al_truthy(ms1)) {
            "Self-test failed: xal-iface-header-key treated an (struct (Name !e) ...) unit as interface-free"
        } else if ((!al_truthy(ms2)) || (ks1 == ks2)) {
            "Self-test failed: xal-iface-header-key missed an effect-parameterized struct field change"
        } else {
            xal_run_self_test_t9c_types()
        }
    }
}

/// Verify Wave-T9C linking support: XIF1 validation of trait/impl metadata and trait-constrained generic stubs,
/// cross-unit duplicate-impl detection that still allows one trait to be implemented for several types, and XSG8
/// scanning that keeps impl method clauses out of a unit's top-level definition table.
pub fn xal_run_self_test_t9c_types() -> Val {
    let stub_con = "(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a nil)";
    let stub_bad = "(def (max-of (a Ord) 5) ((x a) (y a)) -> a nil)";
    let meta_trait = "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ((\"cmp\" ((\"x\" a) (\"y\" a)) i64 nil)))";
    let meta_impl_i64 = "(__xa_impl_meta \"ord\" \"i64\" ((\"cmp\" \"__xat_impl_ord_i64_cmp\")))";
    let meta_impl_str = "(__xa_impl_meta \"ord\" \"str\" ((\"cmp\" \"__xat_impl_ord_str_cmp\")))";
    let meta_trait_bad = "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ())";
    let meta_impl_bad = "(__xa_impl_meta \"ord\" 5 ((\"cmp\" \"__xat_impl_ord_i64_cmp\")))";
    let meta_trait_old = "(__xa_trait_meta \"ord\" \"a\" ((\"cmp\" 2)))";
    let meta_impl_old = "(__xa_impl_meta \"ord\" \"i64\" (\"cmp\"))";
    let meta_trait_noret = "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ((\"cmp\" ((\"x\" a)) nil nil)))";
    let meta_impl_dotted = "(__xa_impl_meta \"ord\" \"i64\" ((\"cmp\" . \"__xat_impl_ord_i64_cmp\")))";
    let meta_trait_ctr = "(__xa_trait_meta \"pos\" \"Pos\" \"a\" ((\"bump\" ((\"x\" a)) i64 nil ((ensures (>= result 50))))))";
    let meta_trait_ctr_bad = "(__xa_trait_meta \"pos\" \"Pos\" \"a\" ((\"bump\" ((\"x\" a)) i64 nil (bogus))))";
    let meta_trait_ptx = "(__xa_trait_meta \"evil\" \"Evil\" \"a\" ((\"pt-x\" ((\"v\" a)) i64 nil)))";
    let imap_hij = map_put(map_put(HashMap::new(), 0, vec![vec!["evil", "pt-x"], vec![meta_trait_ptx], None]), 1, vec![vec!["pt", "pt-x"], None, vec![vec!["pt-x", 1, "(def pt-x ((v pt)) -> i64 nil)"]]]);
    let imap_nohij = map_put(map_put(HashMap::new(), 0, vec![vec!["evil", "pt-x"], vec![meta_trait_ptx], None]), 1, vec![vec!["pt"], None, vec![vec!["pt-y", 1, "(def pt-y ((v pt)) -> i64 nil)"]]]);
    let src_t9c = concat("(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 1)))\n", "(def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n");
    let src_t9c2 = concat("(trait (Ord a) (cmp ((x a) (y a)) -> str))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> str \"x\"))\n", "(def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (len (cmp x y)) 0) x y))\n");
    let sig_t9c = xal_scan_sigs(src_t9c);
    let df_t9c = al_at(sig_t9c, 0);
    let paths = vec!["u0.aln", "u1.aln"];
    let imap_dup = map_put(map_put(HashMap::new(), 0, vec![vec!["ord"], vec![meta_trait, meta_impl_i64], None]), 1, vec![vec!["ord"], vec![meta_impl_i64], None]);
    let imap_ok = map_put(map_put(HashMap::new(), 0, vec![vec!["ord"], vec![meta_trait, meta_impl_i64], None]), 1, vec![vec!["ord"], vec![meta_impl_str], None]);
    let xif_txt = concat("XIF1\nT ord cmp max-of\n", "M ", meta_trait, "\n", "M ", meta_impl_i64, "\n", "S max-of 3 ", stub_con, "\n");
    let (rec, perr) = xal_xif_parse(xif_txt);
    if al_truthy(perr) {
        concat("Self-test failed: T9C interface parse: ", perr)
    } else if (!(al_truthy(xal_xif_valid_meta_p(meta_trait)) &&
        al_truthy(xal_xif_valid_meta_p(meta_impl_i64)) &&
        al_truthy(xal_xif_valid_stub_p("max-of", stub_con)))) {
        "Self-test failed: XIF1 rejected a T9C trait/impl meta or trait-constrained generic stub"
    } else if (al_truthy(xal_xif_valid_meta_p(meta_trait_bad)) ||
        al_truthy(xal_xif_valid_meta_p(meta_impl_bad)) ||
        al_truthy(xal_xif_valid_meta_p(meta_trait_old)) ||
        al_truthy(xal_xif_valid_meta_p(meta_impl_old)) ||
        al_truthy(xal_xif_valid_meta_p(meta_trait_noret)) ||
        al_truthy(xal_xif_valid_meta_p(meta_impl_dotted))) {
        "Self-test failed: XIF1 accepted a malformed T9C trait/impl meta"
    } else if al_truthy(xal_xif_valid_stub_p("max-of", stub_bad)) {
        "Self-test failed: XIF1 accepted a constrained generic header with a non-symbol constraint entry"
    } else if (!al_truthy(xal_xif_valid_meta_p(meta_trait_ctr))) {
        "Self-test failed: XIF1 rejected a T9C trait meta carrying method contracts"
    } else if al_truthy(xal_xif_valid_meta_p(meta_trait_ctr_bad)) {
        "Self-test failed: XIF1 accepted a T9C trait meta with a malformed contract slot"
    } else if (xal_xif_trait_collide_check(imap_hij, None, 2, paths, HashMap::new())).is_none() {
        "Self-test failed: linker accepted a trait method named like a sibling unit's struct accessor"
    } else if (!(xal_xif_trait_collide_check(imap_nohij, None, 2, paths, HashMap::new())).is_none()) {
        "Self-test failed: linker rejected a trait method that collides with nothing"
    } else if (xal_xif_trait_collide_check(imap_nohij, None, 2, paths, map_put(HashMap::new(), "pt-x", 1))).is_none() {
        "Self-test failed: linker accepted a trait method named like a user macro"
    } else if (!(xal_src_macro_names("#!/usr/bin/env alien-run\n(defmacro twice (e) e)\n(def f () 1)\n") == vec!["twice"])) {
        "Self-test failed: linker missed a top-level defmacro name"
    } else if (!(xal_src_macro_names("(DEFMACRO twice (e) e)\n") == vec!["twice"])) {
        "Self-test failed: linker missed an uppercase top-level DEFMACRO name"
    } else if (!(xal_src_macro_names("(|de\\fmacro| twice (e) e)\n") == vec!["twice"])) {
        "Self-test failed: linker missed a pipe-escaped top-level defmacro name"
    } else if (xal_xif_trait_collide_check(imap_nohij, None, 2, paths, xal_prelude_macro_owners("(xao-pre-item 1 (defmacro pt-x (x) x))\n", 2, HashMap::new()))).is_none() {
        "Self-test failed: linker accepted a trait method named like a prelude wave-generated macro"
    } else if (!(xal_parse_xme_meta(";; xao-xme-meta: ((\"bar\" \"m1\") (\"baz\"))\n(def main () 1)\n") == cons(vec!["bar", "m1"], vec!["baz"]))) {
        "Self-test failed: linker misparsed a valid xao-xme-meta header"
    } else if (!(xal_parse_xme_meta("(def main () 1)\n")).is_none()) {
        "Self-test failed: linker accepted an .xme payload missing xao-xme-meta"
    } else if (!(xal_parse_xme_meta(";; xao-xme-meta: ((123) ())\n(def main () 1)\n")).is_none()) {
        "Self-test failed: linker accepted a malformed xao-xme-meta header"
    } else if (xal_xif_trait_collide_check_with(imap_nohij, None, 2, paths, HashMap::new(), map_put(HashMap::new(), "pt-x", 1))).is_none() {
        "Self-test failed: linker accepted a trait method named like an unqualified import"
    } else if (!(xal_src_unqual_import_names("(IMPORT mb)\n(import mc :as c)\n(import md :only (qux))\n", map_put(map_put(HashMap::new(), "mb", vec!["bar"]), "mc", vec!["baz"])) == vec!["qux", "bar"])) {
        "Self-test failed: linker miscollected unqualified import names from source"
    } else if (!((xal_list_len(al_at(rec, 2)) == 1) &&
        (al_at(head(al_at(rec, 2)), 0) == "max-of") &&
        (al_at(head(al_at(rec, 2)), 2) == stub_con))) {
        "Self-test failed: XIF1 did not round-trip the T9C trait-constrained generic stub"
    } else if (!(al_map_get_or(df_t9c, "max-of", -1) == 2)) {
        "Self-test failed: XSG8 sig scan miscounted a trait-constrained generic def"
    } else if df_t9c.contains_key("cmp") {
        "Self-test failed: XSG8 sig scan exported an impl method clause as a top-level definition"
    } else if (xal_xif_dup_check(0, 2, imap_dup, paths, HashMap::new())).is_none() {
        "Self-test failed: linker accepted the same (trait, type) impl from two units"
    } else if (!(xal_xif_dup_check(0, 2, imap_ok, paths, HashMap::new())).is_none()) {
        "Self-test failed: linker rejected one trait implemented for two different types"
    } else {
        let (k1, m1) = xal_iface_header_key(src_t9c, "c1");
        let (k2, m2) = xal_iface_header_key(src_t9c2, "c2");
        if (!al_truthy(m1)) {
            "Self-test failed: xal-iface-header-key treated a (trait ...) unit as interface-free"
        } else if ((!al_truthy(m2)) || (k1 == k2)) {
            "Self-test failed: xal-iface-header-key missed a trait method signature change"
        } else {
            None
        }
    }
}

/// Self-test of per-unit XIF selection: a sibling stub naming alias `u` pulls the third unit that defines it (U7),
/// pruned local function tokens pull sibling type metas without pulling sibling sigs (B-R04), phase-2 gating skips
/// primitive/local structs while catching alias, 1-field, generic, and data fields (B-R05), and stdlib overrides work (U4).
pub fn xal_run_self_test_xif_closure() -> Val {
    let imap = map_put(map_put(map_put(HashMap::new(), 0, vec![vec!["u"], vec!["(__xa_type_meta \"u\" 0 nil (!vec i64))"], None]), 1, vec![None, None, vec![vec!["mut-u", 2, "(def mut-u ((v u) (x i64)) -> u nil)"]]]), 2, vec![None, None, None]);
    let ictx = xal_xif_context(imap, 3, map_put(HashMap::new(), "vec-get-or", true));
    let cbin = bytes_concat(vec![bytes_u32(5), "mut-u", bytes_u32(10), "vec-get-or", bytes_u32(10), "map-get-or"]);
    let txt = xal_xif_text_for(2, cbin, "", "", ictx);
    let none = xal_xif_text_for(2, bytes_concat(vec![bytes_u32(10), "map-get-or"]), "", "", ictx);
    let pbin = bytes_concat(vec![bytes_u32(1), "u", bytes_u32(5), "mut-u", bytes_u32(10), "vec-get-or"]);
    let ptxt = xal_xif_text_for(2, "", pbin, "", ictx);
    let r_prim = vec![vec!["loc"], vec!["(__xa_struct_meta \"loc\" 2 (2 2) 0 (i64 i64) nil)"], None];
    let r_self = vec![vec!["loc"], vec!["(__xa_struct_meta \"loc\" 2 (\"struct:loc\" 2) 0 (loc i64) nil)"], None];
    let r_alias = vec![vec!["pt"], vec!["(__xa_struct_meta \"pt\" 2 (\"struct:u\" \"struct:u\") 0 (u u) nil)"], None];
    let r_1f = vec![
        vec!["wrap"],
        vec!["(__xa_struct_meta \"wrap\" 2 (0 0) 0 (0 0) nil)"],
        vec![vec!["make-wrap", 2, "(def make-wrap (x u) -> wrap nil)"]]
    ];
    let r_gen = vec![vec!["box"], vec!["(__xa_struct_meta \"box\" 2 (0 \"struct:u\") 1 (a u) (\"a\"))"], None];
    let r_data = vec![
        vec!["opt"],
        vec!["(__xa_data_meta \"opt\" 1000 ((\"some\" 1000 (x) (\"struct:u\"))) 0 nil ((\"some\" u)))"],
        None
    ];
    let r_tparam = vec![vec!["box"], vec!["(__xa_struct_meta \"box\" 1 (0) 1 (u) (\"u\"))"], None];
    if (string_find(txt, "(xif-meta (__xa_type_meta \"u\" 0 nil (!vec i64)))", 0) < 0) {
        "Self-test failed: XIF closure did not pull the transitive alias meta"
    } else if (string_find(txt, "(xif-sig \"mut-u\" 2 ", 0) < 0) {
        "Self-test failed: XIF closure dropped the referenced sibling signature"
    } else if ((string_find(txt, "(xif-ustd \"vec-get-or\")", 0) < 0) ||
        (string_find(txt, "map-get-or", 0) >= 0)) {
        "Self-test failed: XIF stdlib-override items wrong"
    } else if (!(none == "")) {
        "Self-test failed: XIF text for a plain builtin reference is not empty"
    } else if ((string_find(ptxt, "(xif-meta (__xa_type_meta \"u\" 0 nil (!vec i64)))", 0) < 0) ||
        (string_find(ptxt, "(xif-sig ", 0) >= 0) ||
        (string_find(ptxt, "(xif-ustd ", 0) >= 0)) {
        "Self-test failed: B-R04 pruned-ref meta scan leaked sig/ustd or missed sibling meta"
    } else if (al_truthy(xal_xif_sd_needs_refine_p(2, r_prim, ictx)) ||
        al_truthy(xal_xif_sd_needs_refine_p(2, r_self, ictx)) ||
        al_truthy(xal_xif_sd_needs_refine_p(2, r_tparam, ictx))) {
        "Self-test failed: B-R05 refine gate false positive on primitive/self/tparam struct"
    } else if (!(al_truthy(xal_xif_sd_needs_refine_p(2, r_alias, ictx)) &&
        al_truthy(xal_xif_sd_needs_refine_p(2, r_1f, ictx)) &&
        al_truthy(xal_xif_sd_needs_refine_p(2, r_gen, ictx)) &&
        al_truthy(xal_xif_sd_needs_refine_p(2, r_data, ictx)))) {
        "Self-test failed: B-R05 refine gate missed alias/1-field/generic/data sibling trigger"
    } else {
        None
    }
}

/// Self-test suite verifying cross-unit !unique contract enforcement, closure-escape rejection, and defmacro prescan edge cases.
// !caps: (!fs !exec !actors !try)
pub fn xal_st_uniq_link_checks() -> Val {
    let u1_xao1 = bytes_concat(
        vec![
            "XAO1 o_u1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\n",
            "TEXT_DEF xfn:mut$u 0\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \n",
            "UNIQ_EXPORT mut 1\nEND\n"
        ]
    );
    let u2_miss_xao1 = bytes_concat(
        vec![
            "XAO1 o_u2_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nEND\n"
        ]
    );
    let u2_badm_xao1 = bytes_concat(
        vec![
            "XAO1 o_u2b_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut 2\nEND\n"
        ]
    );
    let u2_clo_xao1 = bytes_concat(
        vec![
            "XAO1 o_u2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 3 xclo:mut\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nEND\n"
        ]
    );
    let u2_ok_xao1 = bytes_concat(
        vec![
            "XAO1 o_u2ok_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut 1\nEND\n"
        ]
    );
    let (o1, e1) = xal_parse_xao1(u1_xao1);
    let (o2m, e2m) = xal_parse_xao1(u2_miss_xao1);
    let (o2b, e2b) = xal_parse_xao1(u2_badm_xao1);
    let (o2c, e2c) = xal_parse_xao1(u2_clo_xao1);
    let (o2k, e2k) = xal_parse_xao1(u2_ok_xao1);
    if (al_truthy(e1) || al_truthy(e2m) || al_truthy(e2b) || al_truthy(e2c) || al_truthy(e2k)) {
        "Self-test failed: XAO1 parse error in !unique test"
    } else {
        let (q1, d1) = xal_decode_xao2(xal_encode_xao2(o1));
        let (q2m, d2m) = xal_decode_xao2(xal_encode_xao2(o2m));
        let (q2b, d2b) = xal_decode_xao2(xal_encode_xao2(o2b));
        let (q2c, d2c) = xal_decode_xao2(xal_encode_xao2(o2c));
        let (q2k, d2k) = xal_decode_xao2(xal_encode_xao2(o2k));
        if (al_truthy(d1) || al_truthy(d2m) || al_truthy(d2b) || al_truthy(d2c) || al_truthy(d2k)) {
            "Self-test failed: XAO7 round-trip error in !unique test"
        } else {
            let s1 = xal_serialize_xao1(q1);
            if (string_find(s1, "UNIQ_EXPORT mut 1\n", 0) < 0) {
                "Self-test failed: UNIQ_EXPORT missing from XAO1 serialization"
            } else {
                let (_st1, err_m) = xal_link_xao_objects(vec![q1, q2m], "/dev/null", 0, 1);
                let (_st2, err_b) = xal_link_xao_objects(vec![q1, q2b], "/dev/null", 0, 1);
                let (_st3, err_c) = xal_link_xao_objects(vec![q1, q2c], "/dev/null", 0, 1);
                let err_ok = xal_verify_uniq_links(xal_idx_list(vec![q1, q2k], 0, None));
                if (!(err_m == "Link error: cross-unit !unique contract mismatch for mut")) {
                    concat("Self-test failed: missing UNIQ_CHECKED not caught: ", (if al_truthy(err_m) { err_m } else { "nil" }))
                } else if (!(err_b == "Link error: cross-unit !unique contract mismatch for mut")) {
                    concat("Self-test failed: mismatched UNIQ_CHECKED not caught: ", (if al_truthy(err_b) { err_b } else { "nil" }))
                } else if (!(err_c == "Link error: !unique function mut cannot escape as closure across .xao2")) {
                    concat("Self-test failed: cross-unit closure escape not caught: ", (if al_truthy(err_c) { err_c } else { "nil" }))
                } else if al_truthy(err_ok) {
                    concat("Self-test failed: valid UNIQ_CHECKED rejected: ", err_ok)
                } else {
                    let s_uq = xal_scan_sigs("(defun f ((v (!unique vec)) (w !map)) v)");
                    let u_map = al_at(s_uq, 8);
                    let s_mr = xal_scan_summary("(module M (def helper () 2))\n(def main () (helper))\n", 52, 1, "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef");
                    let cbin = al_at(s_mr, 5);
                    if (!(u_map.get("f") == 3)) {
                        concat("Self-test failed: (!unique vec) + !map umask expected 3, got ", u_map.get("f").to_string())
                    } else if (string_find(cbin, concat(bytes_u32(6), "helper"), 0) < 0) {
                        "Self-test failed: mod-raw hid top-level external helper"
                    } else if (!(al_truthy(xal_may_have_defmacro_p("(defmacro foo (x) x)")))) {
                        "Self-test failed: defmacro detector missed (defmacro ...)"
                    } else if (!(al_truthy(xal_may_have_defmacro_p("(DEFMACRO foo (x) x)")))) {
                        "Self-test failed: defmacro detector missed uppercase DEFMACRO"
                    } else if al_truthy(xal_may_have_defmacro_p("; defmacro in comment\n\"defmacro in string\"\n(def my-defmacro-fn (x) x)")) {
                        "Self-test failed: defmacro detector false positive"
                    } else if (!(al_truthy(xal_may_have_defmacro_p("(|defmacro| foo (x) x)")))) {
                        "Self-test failed: defmacro detector missed |defmacro|"
                    } else if (!(al_truthy(xal_may_have_defmacro_p("(|de\\fmacro| foo (x) x)")))) {
                        "Self-test failed: defmacro detector missed |de\\fmacro|"
                    } else if (!(al_truthy(xal_may_have_defmacro_p("|a\"b|(defmacro foo (x) x)")))) {
                        "Self-test failed: defmacro detector broke on quote inside |...|"
                    } else if (!(al_truthy(xal_may_have_defmacro_p("|a;b|(defmacro foo (x) x)")))) {
                        "Self-test failed: defmacro detector broke on semicolon inside |...|"
                    } else if al_truthy(xal_may_have_defmacro_p("(def |f| () 1e999)\n(def |a\\|defmacro| () 1)")) {
                        "Self-test failed: defmacro detector false positive on |...|"
                    } else {
                        xal_st_dollar_u_checks()
                    }
                }
            }
        }
    }
}

/// Verify functions literally named '*$u' cannot bypass cross-unit !unique or capability verification.
// !caps: (!fs !exec !actors !try)
pub fn xal_st_dollar_u_checks() -> Val {
    let (qu1, eu1) = xal_st_cap_roundtrip("XAO1 o_du1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:mut$u 0\nTEXT_DEF xfn:mut$u$u 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUNIQ_EXPORT mut$u 1\nEND\n");
    let (qu2m, eu2m) = xal_st_cap_roundtrip("XAO1 o_du2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
    let (qu2u, eu2u) = xal_st_cap_roundtrip("XAO1 o_du2u_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
    let (qu2c, eu2c) = xal_st_cap_roundtrip("XAO1 o_du2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
    let (qu2k, eu2k) = xal_st_cap_roundtrip("XAO1 o_du2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut$u 1\nEND\n");
    let (qc1, ec1) = xal_st_cap_roundtrip("XAO1 o_dc1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:evil$u 0\nTEXT_DEF xfn:evil$u$u 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT evil$u 17\nEND\n");
    let (qc2m, ec2m) = xal_st_cap_roundtrip("XAO1 o_dc2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
    let (qc2u, ec2u) = xal_st_cap_roundtrip("XAO1 o_dc2u_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
    let (qc2c, ec2c) = xal_st_cap_roundtrip("XAO1 o_dc2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED evil$u$u 17\nEND\n");
    let (qc2k, ec2k) = xal_st_cap_roundtrip("XAO1 o_dc2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED evil$u 17\nEND\n");
    if (al_truthy(eu1) ||
        al_truthy(eu2m) ||
        al_truthy(eu2u) ||
        al_truthy(eu2c) ||
        al_truthy(eu2k) ||
        al_truthy(ec1) ||
        al_truthy(ec2m) ||
        al_truthy(ec2u) ||
        al_truthy(ec2c) ||
        al_truthy(ec2k)) {
        "Self-test failed: XAO round-trip error in $u-suffix security test"
    } else {
        let um = xal_verify_uniq_links(xal_idx_list(vec![qu1, qu2m], 0, None));
        let uu = xal_verify_uniq_links(xal_idx_list(vec![qu1, qu2u], 0, None));
        let uc = xal_verify_uniq_links(xal_idx_list(vec![qu1, qu2c], 0, None));
        let uk = xal_verify_uniq_links(xal_idx_list(vec![qu1, qu2k], 0, None));
        let cm = xal_verify_cap_links(xal_idx_list(vec![qc1, qc2m], 0, None));
        let cu = xal_verify_cap_links(xal_idx_list(vec![qc1, qc2u], 0, None));
        let cc = xal_verify_cap_links(xal_idx_list(vec![qc1, qc2c], 0, None));
        let ck = xal_verify_cap_links(xal_idx_list(vec![qc1, qc2k], 0, None));
        if (!(um == "Link error: cross-unit !unique contract mismatch for mut$u")) {
            concat("Self-test failed: *$u checked uniq bypass not caught: ", (if al_truthy(um) { um } else { "nil" }))
        } else if (!(uu == "Link error: cross-unit !unique contract mismatch for mut$u")) {
            concat("Self-test failed: *$u unchecked uniq bypass not caught: ", (if al_truthy(uu) { uu } else { "nil" }))
        } else if (!(uc == "Link error: !unique function mut$u cannot escape as closure across .xao2")) {
            concat("Self-test failed: *$u closure uniq bypass not caught: ", (if al_truthy(uc) { uc } else { "nil" }))
        } else if al_truthy(uk) {
            concat("Self-test failed: valid *$u UNIQ_CHECKED rejected: ", uk)
        } else if (!(cm == "Link error: cross-unit capability mismatch for evil$u")) {
            concat("Self-test failed: *$u checked cap bypass not caught: ", (if al_truthy(cm) { cm } else { "nil" }))
        } else if (!(cu == "Link error: cross-unit capability mismatch for evil$u")) {
            concat("Self-test failed: *$u unchecked cap bypass not caught: ", (if al_truthy(cu) { cu } else { "nil" }))
        } else if (!(cc == "Link error: effectful function evil$u cannot escape as closure across .xao2 without !dyn")) {
            concat("Self-test failed: *$u closure cap bypass not caught: ", (if al_truthy(cc) { cc } else { "nil" }))
        } else if al_truthy(ck) {
            concat("Self-test failed: valid *$u CAP_CHECKED rejected: ", ck)
        } else {
            None
        }
    }
}

/// Self-test helper round-tripping an XAO1 snippet through XAO1 parse, XAO7 encode, and XAO7 decode.
pub fn xal_st_cap_roundtrip(raw: String) -> Val {
    let (o, pe) = xal_parse_xao1(raw);
    if al_truthy(pe) {
        (None, pe)
    } else {
        let (q, de) = xal_decode_xao2(xal_encode_xao2(o));
        (q, de)
    }
}

/// Self-test suite verifying cross-unit CAP_EXPORT/CAP_CHECKED, EFF_ESCAPE, PURE_IND_CALL, and !dyn link rules.
// !caps: (!fs !exec !actors !try)
pub fn xal_st_cap_link_checks() -> Val {
    let c1_xao1 = "XAO1 o_c1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:log1 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT log1 1\nEND\n";
    let c2m_xao1 = "XAO1 o_c2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n";
    let c2b_xao1 = "XAO1 o_c2b_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 2\nEND\n";
    let c2c_xao1 = "XAO1 o_c2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 1\nEND\n";
    let c2cn_xao1 = "XAO1 o_c2cn_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n";
    let c2c2_xao1 = "XAO1 o_c2c2_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED log1 2\nEND\n";
    let c2k_xao1 = "XAO1 o_c2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 1\nEND\n";
    let c2ck_xao1 = "XAO1 o_c2ck_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED log1 1\nEND\n";
    let cself_xao1 = "XAO1 o_cs_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF xfn:log1 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT log1 1\nEFF_ESCAPE 1\nEND\n";
    let cpic_xao1 = "XAO1 o_cpic_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nPURE_IND_CALL 1\nEND\n";
    let cdyn1_xao1 = "XAO1 o_cd1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:dyn_fn 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT dyn_fn 256\nEND\n";
    let cdyn2b_xao1 = "XAO1 o_cd2b_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n";
    let cdyn2t_xao1 = "XAO1 o_cd2t_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED dyn_fn 256\nEND\n";
    let cdyn_sb_xao1 = "XAO1 o_cdsb_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF xfn:dyn_fn 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT dyn_fn 256\nEND\n";
    let cdyn_u1_xao1 = "XAO1 o_cdu1_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:apply-dyn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED apply-dyn 256\nEND\n";
    let cdyn_u2_xao1 = "XAO1 o_cdu2_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:apply-dyn 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT apply-dyn 256\nEND\n";
    let (q1, e1) = xal_st_cap_roundtrip(c1_xao1);
    let (q2m, e2m) = xal_st_cap_roundtrip(c2m_xao1);
    let (q2b, e2b) = xal_st_cap_roundtrip(c2b_xao1);
    let (q2c, e2c) = xal_st_cap_roundtrip(c2c_xao1);
    let (q2cn, e2cn) = xal_st_cap_roundtrip(c2cn_xao1);
    let (q2c2, e2c2) = xal_st_cap_roundtrip(c2c2_xao1);
    let (q2k, e2k) = xal_st_cap_roundtrip(c2k_xao1);
    let (q2ck, e2ck) = xal_st_cap_roundtrip(c2ck_xao1);
    let (qself, eself) = xal_st_cap_roundtrip(cself_xao1);
    let (qpic, epic) = xal_st_cap_roundtrip(cpic_xao1);
    let (qd1, ed1) = xal_st_cap_roundtrip(cdyn1_xao1);
    let (qd2b, ed2b) = xal_st_cap_roundtrip(cdyn2b_xao1);
    let (qd2t, ed2t) = xal_st_cap_roundtrip(cdyn2t_xao1);
    let (qdsb, edsb) = xal_st_cap_roundtrip(cdyn_sb_xao1);
    let (qu1, eu1) = xal_st_cap_roundtrip(cdyn_u1_xao1);
    let (qu2, eu2) = xal_st_cap_roundtrip(cdyn_u2_xao1);
    if (al_truthy(e1) ||
        al_truthy(e2m) ||
        al_truthy(e2b) ||
        al_truthy(e2c) ||
        al_truthy(e2cn) ||
        al_truthy(e2c2) ||
        al_truthy(e2k) ||
        al_truthy(e2ck) ||
        al_truthy(eself) ||
        al_truthy(epic) ||
        al_truthy(ed1) ||
        al_truthy(ed2b) ||
        al_truthy(ed2t) ||
        al_truthy(edsb) ||
        al_truthy(eu1) ||
        al_truthy(eu2)) {
        "Self-test failed: XAO1/XAO7 round-trip error in cap test"
    } else {
        xal_st_cap_link_verdicts(q1, q2m, q2b, q2c, q2cn, q2c2, q2k, q2ck, qself, qpic, qd1, qd2b, qd2t, qdsb, qu1, qu2)
    }
}

/// Link-rule verdicts for the cap self-test objects: cross-unit references need the exact CAP_CHECKED mask, a closure
/// with neither CAP_CHECKED nor EFF_ESCAPE is an unaccounted escape, and same-unit closures are the compiler's call.
// !caps: (!fs !exec !actors !try)
pub fn xal_st_cap_link_verdicts(q1: Val, q2m: Val, q2b: Val, q2c: Val, q2cn: Val, q2c2: Val, q2k: Val, q2ck: Val, qself: Val, qpic: Val, qd1: Val, qd2b: Val, qd2t: Val, qdsb: Val, qu1: Val, qu2: Val) -> Val {
    let s1 = xal_serialize_xao1(q1);
    let s2ck = xal_serialize_xao1(q2ck);
    let spic = xal_serialize_xao1(qpic);
    if ((string_find(s1, "CAP_EXPORT log1 1\n", 0) < 0) ||
        (string_find(s2ck, "CAP_CHECKED log1 1\n", 0) < 0) ||
        (string_find(s2ck, "EFF_ESCAPE 1\n", 0) < 0) ||
        (string_find(spic, "PURE_IND_CALL 1\n", 0) < 0)) {
        "Self-test failed: cap directive missing from XAO1 serialization"
    } else {
        let (_l1, err_m) = xal_link_xao_objects(vec![q1, q2m], "/dev/null", 0, 1);
        let (_l2, err_b) = xal_link_xao_objects(vec![q1, q2b], "/dev/null", 0, 1);
        let (_l3, err_c) = xal_link_xao_objects(vec![q1, q2cn], "/dev/null", 0, 1);
        let (_l4, err_c2) = xal_link_xao_objects(vec![q1, q2c2], "/dev/null", 0, 1);
        let (_l5, err_pic) = xal_link_xao_objects(vec![q2ck, qpic], "/dev/null", 0, 1);
        let (_l6, err_dyn_esc) = xal_link_xao_objects(vec![qd1, qd2b], "/dev/null", 0, 1);
        let err_ok = xal_verify_cap_links(xal_idx_list(vec![q1, q2k], 0, None));
        let err_cok = xal_verify_cap_links(xal_idx_list(vec![q1, q2ck], 0, None));
        let err_tok = xal_verify_cap_links(xal_idx_list(vec![q1, q2c], 0, None));
        let err_sok = xal_verify_cap_links(xal_idx_list(vec![qself], 0, None));
        let err_dyn_tok = xal_verify_cap_links(xal_idx_list(vec![qd1, qd2t], 0, None));
        let err_dyn_self = xal_verify_cap_links(xal_idx_list(vec![qdsb], 0, None));
        let err_dyn_ok = xal_verify_cap_links(xal_idx_list(vec![qu1, qu2], 0, None));
        if (!(err_m == "Link error: cross-unit capability mismatch for log1")) {
            concat("Self-test failed: missing CAP_CHECKED not caught: ", (if al_truthy(err_m) { err_m } else { "nil" }))
        } else if (!(err_b == "Link error: cross-unit capability mismatch for log1")) {
            concat("Self-test failed: mismatched CAP_CHECKED not caught: ", (if al_truthy(err_b) { err_b } else { "nil" }))
        } else if (!(err_c == "Link error: effectful function log1 cannot escape as closure across .xao2 without !dyn")) {
            concat("Self-test failed: unaccounted cap closure escape not caught: ", (if al_truthy(err_c) { err_c } else { "nil" }))
        } else if (!(err_c2 == "Link error: cross-unit capability mismatch for log1")) {
            concat("Self-test failed: cap closure escape CAP_CHECKED mismatch not caught: ", (if al_truthy(err_c2) { err_c2 } else { "nil" }))
        } else if (!(err_pic == "Link error: cannot link pure dynamic closure call with escaping effectful closure")) {
            concat("Self-test failed: EFF_ESCAPE + PURE_IND_CALL not caught: ", (if al_truthy(err_pic) { err_pic } else { "nil" }))
        } else if (!(al_truthy(err_dyn_esc) && (string_find(err_dyn_esc, "Link error", 0) >= 0))) {
            concat("Self-test failed: unaccounted !dyn closure escape not caught: ", (if al_truthy(err_dyn_esc) { err_dyn_esc } else { "nil" }))
        } else if al_truthy(err_ok) {
            concat("Self-test failed: valid CAP_CHECKED rejected: ", err_ok)
        } else if al_truthy(err_cok) {
            concat("Self-test failed: valid !dyn CAP_CHECKED closure rejected: ", err_cok)
        } else if al_truthy(err_tok) {
            concat("Self-test failed: valid typed-effect/spawn closure (exact CAP_CHECKED, no EFF_ESCAPE) rejected: ", err_tok)
        } else if al_truthy(err_sok) {
            concat("Self-test failed: valid same-unit !dyn closure rejected: ", err_sok)
        } else if al_truthy(err_dyn_tok) {
            concat("Self-test failed: valid typed-effect !dyn(256) closure rejected: ", err_dyn_tok)
        } else if al_truthy(err_dyn_self) {
            concat("Self-test failed: same-unit closure without EFF_ESCAPE rejected: ", err_dyn_self)
        } else if al_truthy(err_dyn_ok) {
            concat("Self-test failed: valid EFF_ESCAPE + CAP_EXPORT !dyn(256) rejected: ", err_dyn_ok)
        } else {
            None
        }
    }
}

/// Create a mode-0700 private temporary directory for linker self-tests.
// !caps: !exec
pub fn xal_mktemp_dir(pfx: String) -> Val {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && chmod 700 \"$d\" && printf %s \"$d\"",
            "_",
            pfx
        ],
        ""
    );
    let rc = head(ex);
    let out = head(tail(ex));
    if ((rc == 0) && (out.len() > 0)) {
        let n = out.len();
        let clean = if (al_at(out, al_wrap((n - 1))) == 10) {
            (&out[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            out
        };
        (clean, None)
    } else {
        (None, "Failed to create private temporary directory")
    }
}

/// Recursively remove a temporary directory created during builds or self-tests.
// !caps: !exec
pub fn xal_rm_temp_dir(dir: Val) -> Val {
    if (al_truthy(dir) && (dir.len() > 0)) {
        let _ = sys_exec(vec!["/bin/rm", "-rf", "--", dir], "");
        None
    } else {
        None
    }
}

/// Reader parity: the dependency/signature scanner tokenizes |...|, strings and comments exactly like the compiler's reader.
/// Expected defuns come from builtin parse-lisp; the scanner must report the same (name . arity) set, keep scanning code
/// that follows tokens such as '|;| '|"| '|)|, and never leak comment/string/bar-token text into the symbol references.
/// Extract the expected public (name . arity) map from builtin parse-lisp output for reader-parity testing.
pub fn xal_rc_expected_defs(forms: Vec<Val>, acc: XalIntMap) -> XalIntMap {
    if forms.is_none() {
        acc
    } else if (pairp(head(forms)) &&
        symbolp(head(head(forms))) &&
        (head(head(forms)).to_string() == "def") &&
        pairp(tail(head(forms))) &&
        pairp(tail(tail(head(forms))))) {
        let hdr = head(tail(head(forms)));
        let nm = (if symbolp(hdr) { hdr } else { (if (pairp(hdr) && symbolp(head(hdr))) { head(hdr) } else { None }) });
        if al_truthy(nm) {
            xal_rc_expected_defs(tail(forms), map_put(acc, nm.to_string(), head(tail(tail(head(forms)))).len()))
        } else {
            xal_rc_expected_defs(tail(forms), acc)
        }
    } else {
        xal_rc_expected_defs(tail(forms), acc)
    }
}

/// Check that two defun arity maps agree on every key in ks.
pub fn xal_rc_map_same(a: XalIntMap, b: XalIntMap, ks: XalStrList) -> bool {
    if ks.is_none() {
        true
    } else if (!(b.contains_key(head(ks)) && (al_map_get_or(a, head(ks), -1) == al_map_get_or(b, head(ks), -2)))) {
        None
    } else {
        xal_rc_map_same(a, b, tail(ks))
    }
}

/// Assert that xal-scan-sigs extracts the exact same public defun arities as builtin parse-lisp on a sample.
pub fn xal_rc_check_text(label: String, txt: String) -> Val {
    let r = try_parse_lisp(txt);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        concat(label, ": compiler reader rejects the sample: ", al_at(r, 1))
    } else {
        let want = xal_rc_expected_defs(al_at(r, 1), HashMap::new());
        let sig = xal_scan_sigs(txt);
        let got = al_at(sig, 0);
        if ((want.len() == got.len()) && al_truthy(xal_rc_map_same(want, got, map_keys(want)))) {
            None
        } else {
            concat(label, ": scanner defuns ", format_sexp(map_keys(got)), " differ from the compiler reader's ", format_sexp(map_keys(want)))
        }
    }
}

/// Locate tests/reader_corpus.aln relative to the current directory or parent directory.
// !caps: !fs-ro
pub fn xal_rc_corpus_path() -> Val {
    if (!sys_stat("tests/reader_corpus.aln").is_none()) {
        "tests/reader_corpus.aln"
    } else if (!sys_stat("../tests/reader_corpus.aln").is_none()) {
        "../tests/reader_corpus.aln"
    } else {
        None
    }
}

/// Self-test checking signature-scanner parity with the compiler's reader on |...| escapes, strings, comments, and reader_corpus.aln.
// !caps: (!fs-ro !try)
pub fn xal_st_reader_parity() -> Val {
    let s1 = bytes_concat(
        vec![
            "(def f1 (x) (+ x 1) '|;| (+ x 1000))\n",
            "(def |g h| (a b) '|\"| (zz a))\n",
            "(def f3 () '|)| (def-not 1))\n",
            "(def f4 (q) (ref-after |a b| |;| q))\n",
            "(def f5 () \"(def in-str (a) a) |\" ; (def in-comment () 1) |\n",
            "  (def |f 6| () 1))\n"
        ]
    );
    let e1 = xal_rc_check_text("sample", s1);
    let sig1 = xal_scan_sigs(s1);
    let refs1 = al_at(sig1, 3);
    let e2 = (if (!(refs1.contains_key("zz") &&
        refs1.contains_key("def-not") &&
        refs1.contains_key("ref-after") &&
        refs1.contains_key("g h"))) { "sample: code after |;| |\"| |)| tokens was not scanned as code" } else { (if (refs1.contains_key("in-str") ||
        refs1.contains_key("in-comment") ||
        refs1.contains_key("|g h|")) { "sample: string/comment/bar-token text leaked into references" } else { None }) });
    let cp = xal_rc_corpus_path();
    let e3 = (if cp.is_none() { None } else { xal_rc_check_text("corpus", read_file(cp)) });
    let sb_src = "#!/usr/bin/env alien-run ; (def in-shebang () 0) \"\n(def sb-f (x) (+ x 1))\n";
    let e4 = xal_rc_check_text("shebang", sb_src);
    let sb_refs = al_at(xal_scan_sigs(sb_src), 3);
    let e5 = if (sb_refs.contains_key("in-shebang") || sb_refs.contains_key("alien-run")) {
        "shebang: shebang line text leaked into references"
    } else {
        None
    };
    let vec_src = "'#(def fake1 (x) x)\n#(def fake2 (x) x)\n(def real-v (x) (fake1 x))\n";
    let e6 = xal_rc_check_text("vec-lit-top", vec_src);
    let vt_sym = concat("a", bytes_byte(11), "b");
    let vt_src = concat("(def ", vt_sym, " ((x i64)) -> i64 (+ x 1))\n");
    let e7 = xal_rc_check_text("vt-sym", vt_src);
    let gen_src = "(def (gfn a) ((x a) (v (!vec a))) -> (!vec a) !io (print x) v)\n(def- (gpriv a) ((x a)) -> a x)\n";
    let e8 = xal_rc_check_text("generic-def", gen_src);
    let gsig = xal_scan_sigs(gen_src);
    let e9 = (if (!(al_map_get_or(al_at(gsig, 8), "gfn", 0) == 2)) { "generic-def: (!vec a) uniqueness mask missing" } else { (if (!(al_map_get_or(al_at(gsig, 9), "gfn", 0) == 1)) { "generic-def: !io capability mask missing" } else { (if (!(xal_dup_defs_for_src(gen_src) == vec![cons("gfn", true), cons("gpriv", None)])) { "generic-def: xal-dup-defs-for-src missed generic headers" } else { None }) }) });
    if (!e1.is_none()) {
        e1
    } else if (!e2.is_none()) {
        e2
    } else if (!e3.is_none()) {
        e3
    } else if (!e4.is_none()) {
        e4
    } else if (!e5.is_none()) {
        e5
    } else if (!e6.is_none()) {
        e6
    } else if (!e7.is_none()) {
        e7
    } else if (!e8.is_none()) {
        e8
    } else if (!e9.is_none()) {
        e9
    } else {
        None
    }
}

/// Execute the full XAO1/XAO7/ELF64 linker self-test, linking and running a synthetic x86-64 binary expecting exit code 42.
// !caps: (!fs !exec !actors !try)
pub fn xal_run_self_test() -> Val {
    let sig_err = xal_run_self_test_sigs();
    if al_truthy(sig_err) {
        (None, sig_err)
    } else {
        let uq_err = xal_st_uniq_link_checks();
        if al_truthy(uq_err) {
            (None, uq_err)
        } else {
            let cap_err = xal_st_cap_link_checks();
            if al_truthy(cap_err) {
                (None, cap_err)
            } else {
                let rt_text = xal_bytes_of(vec![232, 0, 0, 0, 0, 232, 0, 0, 0, 0, 72, 137, 199, 184, 60, 0, 0, 0, 15, 5]);
                let rt_cdata = bytes_concat(vec![bytes_u64(10), bytes_u64(0)]);
                let mock_rt = xal_build_obj("_runtime", None, true, rt_text, vec![cons("_start", 0)], vec![cons(1, "xa_init_program"), cons(6, "obj2_get_exit_code")], "", None, "", None, rt_cdata, vec![cons("rt_magic", 0), cons("rt_ptr_to_obj2", 8)], vec![cons(8, "obj2_cval")], None);
                let mock_obj2 = xal_self_test_build_obj2();
                let wire_rt = xal_serialize_xao1(mock_rt);
                let wire_obj2 = xal_serialize_xao1(mock_obj2);
                if (string_find(wire_rt, "MDATA_", 0) >= 0) {
                    (None, "Self-test failed: empty MDATA should be omitted in XAO1")
                } else if ((string_find(wire_obj2, "MDATA_LEN 8\n", 0) < 0) ||
                    (string_find(wire_obj2, "MDATA_DEF xm_mut_accum 0\n", 0) < 0)) {
                    (None, "Self-test failed: MDATA directives missing from XAO1")
                } else {
                    let (p_rt, e1) = xal_parse_xao1(wire_rt);
                    if al_truthy(e1) {
                        (None, concat("Self-test XAO1 parse rt: ", e1))
                    } else {
                        let (p_obj2, e2) = xal_parse_xao1(wire_obj2);
                        if al_truthy(e2) {
                            (None, concat("Self-test XAO1 parse obj2: ", e2))
                        } else if ((!(al_truthy(al_at(p_rt, 2)))) || al_truthy(al_at(p_obj2, 2))) {
                            (None, "Self-test failed: runtime detection mismatch")
                        } else {
                            let (q_rt, e3) = xal_decode_xao2(xal_encode_xao2(p_rt));
                            if al_truthy(e3) {
                                (None, concat("Self-test XAO2 rt: ", e3))
                            } else {
                                let (q_obj2, e4) = xal_decode_xao2(xal_encode_xao2(p_obj2));
                                if al_truthy(e4) {
                                    (None, concat("Self-test XAO2 obj2: ", e4))
                                } else {
                                    let (td, td_err) = xal_mktemp_dir("xa_xao_selftest");
                                    if al_truthy(td_err) {
                                        (None, td_err)
                                    } else {
                                        let elf_path = xal_path_join(td, "selftest_elf");
                                        let (stats, lerr) = xal_link_xao_objects(vec![q_rt, q_obj2], elf_path, 180224, 2);
                                        if al_truthy(lerr) {
                                            xal_rm_temp_dir(td);
                                            (None, concat("Self-test link: ", lerr))
                                        } else {
                                            let st = sys_stat(elf_path);
                                            let is_exec = (if al_truthy(st) { (!((nth(2, st) & 64) == 0)) } else { None });
                                            let exres = sys_exec(vec![elf_path], "");
                                            let rc = head(exres);
                                            xal_rm_temp_dir(td);
                                            if (!al_truthy(is_exec)) {
                                                (None, "Self-test failed: output ELF64 not executable")
                                            } else if (!(rc == 42)) {
                                                (None, concat("Self-test ELF64 exited with ", rc.to_string(), ", expected 42"))
                                            } else {
                                                (stats, None)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Options vec (10 slots):
/// 0:manifest 1:out-elf 2:compiler 3:cache-dir 4:workers 5:bss-size 6:json 7:self-test 8:target 9:tc-mode
/// Construct the default 10-slot CLI options vector expected by xal-parse-cli.
// local
fn xal_default_cli_opts() -> Vec<Val> {
    vec!["", "", "", "", 4, 180224, None, None, "x86_64-linux", ""]
}

/// Parse alien-link CLI flags into the 10-slot options vector, validating target, worker count (0..64), BSS size, and typecheck mode.
pub fn xal_parse_cli(args: XalStrList, opts: Vec<Val>) -> Val {
    if (opts.len() < 10) {
        (None, "Internal error: xal-parse-cli requires a 10-slot options vector")
    } else if args.is_none() {
        (opts, None)
    } else {
        let flag = head(args);
        let rem = tail(args);
        if ((flag == "--help") || (flag == "-h")) {
            (sym("help"), None)
        } else if (flag == "--self-test") {
            xal_parse_cli(rem, map_put(opts, 7, true))
        } else if (flag == "--json") {
            xal_parse_cli(rem, map_put(opts, 6, true))
        } else if (flag == "--strict-types") {
            if (al_at(opts, 9) == "notc") {
                (None, "CLI error: --strict-types cannot be combined with --no-typecheck")
            } else {
                xal_parse_cli(rem, map_put(opts, 9, "strict"))
            }
        } else if (flag == "--no-typecheck") {
            if (al_at(opts, 9) == "strict") {
                (None, "CLI error: --strict-types cannot be combined with --no-typecheck")
            } else {
                xal_parse_cli(rem, map_put(opts, 9, "notc"))
            }
        } else if (flag == "--manifest") {
            if rem.is_none() {
                (None, "Missing value for --manifest")
            } else {
                xal_parse_cli(tail(rem), map_put(opts, 0, head(rem)))
            }
        } else if (flag == "--out-elf") {
            if rem.is_none() {
                (None, "Missing value for --out-elf")
            } else {
                xal_parse_cli(tail(rem), map_put(opts, 1, head(rem)))
            }
        } else if (flag == "--compiler") {
            if rem.is_none() {
                (None, "Missing value for --compiler")
            } else {
                xal_parse_cli(tail(rem), map_put(opts, 2, head(rem)))
            }
        } else if (flag == "--cache-dir") {
            if rem.is_none() {
                (None, "Missing value for --cache-dir")
            } else {
                xal_parse_cli(tail(rem), map_put(opts, 3, head(rem)))
            }
        } else if (flag == "--target") {
            if rem.is_none() {
                (None, "Missing value for --target")
            } else {
                let ntgt = xal_norm_target(head(rem));
                if al_truthy(ntgt) {
                    xal_parse_cli(tail(rem), map_put(opts, 8, ntgt))
                } else {
                    (None, concat("Invalid --target (expected x86_64-linux or aarch64-linux): ", head(rem)))
                }
            }
        } else if (flag == "--workers") {
            if rem.is_none() {
                (None, "Missing value for --workers")
            } else {
                let (w, ok) = xal_parse_int_slice(head(rem), 0, head(rem).len());
                if (al_truthy(ok) && (w >= 0) && (w <= 64)) {
                    xal_parse_cli(tail(rem), map_put(opts, 4, w))
                } else {
                    (None, concat("Invalid --workers (must be 0..64): ", head(rem)))
                }
            }
        } else if (flag == "--bss-size") {
            if rem.is_none() {
                (None, "Missing value for --bss-size")
            } else {
                let (b, ok) = xal_parse_int_slice(head(rem), 0, head(rem).len());
                if (al_truthy(ok) && (b >= 0) && (b <= 268435456)) {
                    xal_parse_cli(tail(rem), map_put(opts, 5, b))
                } else {
                    (None, concat("Invalid --bss-size (must be 0..268435456): ", head(rem)))
                }
            }
        } else {
            (None, concat("Unknown argument: ", flag))
        }
    }
}

/// Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte for JSON escaping.
pub fn xalj_hex_nibble(v: i64) -> String {
    if (v < 10) {
        bytes_byte(al_wrap((48 + v)))
    } else {
        bytes_byte(al_wrap((87 + v)))
    }
}

/// Escape a special or invalid byte into its JSON string escape sequence.
pub fn xalj_json_esc_char(cc: i64) -> String {
    if (cc == 92) {
        "\\\\"
    } else if (cc == 34) {
        "\\\""
    } else if (cc == 10) {
        "\\n"
    } else if (cc == 13) {
        "\\r"
    } else if (cc == 9) {
        "\\t"
    } else {
        concat("\\u00", xalj_hex_nibble(((cc >> 4) & 15)), xalj_hex_nibble((cc & 15)))
    }
}

/// Check whether byte i is in bounds and within the UTF-8 continuation range [lo, hi].
pub fn xalj_cont_at_p(s: String, i: i64, n: i64, lo: i64, hi: i64) -> bool {
    ((i < n) && ((al_at(s, i) >= lo) && (al_at(s, i) <= hi)))
}

/// Length (2..4) of the strictly valid UTF-8 sequence starting at i whose lead
/// byte is >= 128, or 0 when the bytes there are not valid UTF-8 (overlong,
/// surrogate, > U+10FFFF, truncated, lone continuation).
pub fn xalj_utf8_len(s: String, i: i64, n: i64) -> i64 {
    let c = al_at(s, i);
    if ((c >= 194) && (c <= 223)) {
        if al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 128, 191)) {
            2
        } else {
            0
        }
    } else if (c == 224) {
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 160, 191)) &&
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))) {
            3
        } else {
            0
        }
    } else if (c == 237) {
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 128, 159)) &&
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))) {
            3
        } else {
            0
        }
    } else if ((c >= 225) && (c <= 239)) {
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 128, 191)) &&
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))) {
            3
        } else {
            0
        }
    } else if (c == 240) {
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 144, 191)) &&
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)) &&
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 3)), n, 128, 191))) {
            4
        } else {
            0
        }
    } else if (c == 244) {
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 128, 143)) &&
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)) &&
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 3)), n, 128, 191))) {
            4
        } else {
            0
        }
    } else if ((c >= 241) && (c <= 243)) {
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 128, 191)) &&
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)) &&
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 3)), n, 128, 191))) {
            4
        } else {
            0
        }
    } else {
        0
    }
}

/// Valid UTF-8 passes through unchanged; every byte of an invalid sequence
/// becomes \u00XX; quote, backslash and controls are escaped.
pub fn xalj_json_esc_loop(s: String, i: i64, n: i64, seg: i64, acc: XalStrList) -> String {
    if (i >= n) {
        let acc2 = if (i > seg) {
            cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        bytes_concat(reverse(acc2))
    } else {
        let cc = al_at(s, i);
        if (cc < 128) {
            if ((cc == 34) || (cc == 92) || (cc < 32)) {
                let acc2 = if (i > seg) {
                    cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                } else {
                    acc
                };
                xalj_json_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xalj_json_esc_char(cc), acc2))
            } else {
                xalj_json_esc_loop(s, al_wrap((i + 1)), n, seg, acc)
            }
        } else {
            let ul = xalj_utf8_len(s, i, n);
            if (ul > 0) {
                xalj_json_esc_loop(s, al_wrap((i + ul)), n, seg, acc)
            } else {
                let acc2 = if (i > seg) {
                    cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                } else {
                    acc
                };
                xalj_json_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xalj_json_esc_char(cc), acc2))
            }
        }
    }
}

/// Wrapper delegating JSON string escaping to the UTF-8-aware xalj-json-esc-loop.
pub fn xal_json_esc_loop(s: String, i: i64, n: i64, acc: XalStrList) -> String {
    xalj_json_esc_loop(s, i, n, i, acc)
}

/// Format a string as a double-quoted JSON string literal.
pub fn xal_json_str(s: String) -> String {
    bytes_concat(vec!["\"", xal_json_esc_loop(s, 0, s.len(), None), "\""])
}

/// Format a Lisp boolean as JSON 'true' or 'false'.
pub fn xal_json_bool(b: bool) -> String {
    if al_truthy(b) {
        "true"
    } else {
        "false"
    }
}

/// Print pretty-printed JSON build statistics (cache hits/misses, stage timings, ELF sizes, and relocation counts).
// !caps: !io
pub fn xal_print_build_json(st: Vec<Val>) -> Val {
    print(
        bytes_concat(
            vec![
                "{\n",
                "  \"out_elf\": ",
                xal_json_str(al_at(st, 0)),
                ",\n",
                "  \"manifest\": ",
                xal_json_str(al_at(st, 1)),
                ",\n",
                "  \"compiler\": ",
                xal_json_str(al_at(st, 2)),
                ",\n",
                "  \"cache_dir\": ",
                xal_json_str(al_at(st, 3)),
                ",\n",
                "  \"total_objects\": ",
                (al_at(st, 4)).to_string(),
                ",\n",
                "  \"user_objects\": ",
                (al_at(st, 5)).to_string(),
                ",\n",
                "  \"include_stdlib\": ",
                xal_json_bool(al_at(st, 6)),
                ",\n",
                "  \"hits\": ",
                (al_at(st, 7)).to_string(),
                ",\n",
                "  \"misses\": ",
                (al_at(st, 8)).to_string(),
                ",\n",
                "  \"user_hits\": ",
                (al_at(st, 9)).to_string(),
                ",\n",
                "  \"user_misses\": ",
                (al_at(st, 10)).to_string(),
                ",\n",
                "  \"rt_hit\": ",
                xal_json_bool(al_at(st, 11)),
                ",\n",
                "  \"stdlib_hit\": ",
                xal_json_bool(al_at(st, 12)),
                ",\n",
                "  \"scan_ms\": ",
                xal_fmt_ms10(al_at(st, 13)),
                ",\n",
                "  \"compile_ms\": ",
                xal_fmt_ms10(al_at(st, 14)),
                ",\n",
                "  \"load_ms\": ",
                xal_fmt_ms10(al_at(st, 15)),
                ",\n",
                "  \"link_ms\": ",
                xal_fmt_ms10(al_at(st, 16)),
                ",\n",
                "  \"total_ms\": ",
                xal_fmt_ms10(al_at(st, 17)),
                ",\n",
                "  \"elf_bytes\": ",
                (al_at(st, 18)).to_string(),
                ",\n",
                "  \"code_bytes\": ",
                (al_at(st, 19)).to_string(),
                ",\n",
                "  \"data_bytes\": ",
                (al_at(st, 20)).to_string(),
                ",\n",
                "  \"symbols\": ",
                (al_at(st, 21)).to_string(),
                ",\n",
                "  \"exports\": ",
                (al_at(st, 22)).to_string(),
                ",\n",
                "  \"rel32\": ",
                (al_at(st, 23)).to_string(),
                ",\n",
                "  \"rel64\": ",
                (al_at(st, 24)).to_string(),
                "\n",
                "}"
            ]
        )
    )
}

/// Print a concise single-line human-readable build summary with size, cache hits, and stage timings.
// !caps: !io
pub fn xal_print_build_text(st: Vec<Val>) -> Val {
    print(
        bytes_concat(
            vec![
                "Built ",
                al_at(st, 0),
                " (",
                (al_at(st, 18)).to_string(),
                " B, ",
                (al_at(st, 5)).to_string(),
                " engines, cache ",
                (al_at(st, 7)).to_string(),
                "/",
                (al_at(st, 4)).to_string(),
                " hits) in ",
                xal_fmt_ms10(al_at(st, 17)),
                " ms (scan=",
                xal_fmt_ms10(al_at(st, 13)),
                ", compile=",
                xal_fmt_ms10(al_at(st, 14)),
                ", load=",
                xal_fmt_ms10(al_at(st, 15)),
                ", link=",
                xal_fmt_ms10(al_at(st, 16)),
                ")"
            ]
        )
    )
}

/// Self-test verifying XAO1 symbol escaping/unescaping (including empty \e and special bytes) across XAO7 round-trips.
pub fn xal_st_name_escape() -> Val {
    let txt = concat("XAO1 o_esc_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:a\\sb\\tc\\nd\\r\\\\e;\"|#:,é% 0\n", "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nEXPORT a\\sb xclo:a\\sb @cdata+0 1\nEXPORT \\e xclo: @cdata+0 1\nEND\n");
    let (o1, e1) = xal_parse_xao1(txt);
    if al_truthy(e1) {
        concat("name-escape parse: ", e1)
    } else {
        let defs = al_at(o1, 7);
        let (q1, d1) = xal_decode_xao2(xal_encode_xao2(o1));
        if al_truthy(d1) {
            concat("name-escape XAO7 round trip: ", d1)
        } else {
            let s1 = xal_serialize_xao1(q1);
            if (string_find(s1, "TEXT_DEF xfn:a\\sb\\tc\\nd\\r\\\\e", 0) < 0) {
                "name-escape: serializer did not re-escape names"
            } else if (string_find(s1, "EXPORT \\e xclo: ", 0) < 0) {
                "name-escape: empty name not re-escaped"
            } else {
                let (o2, e2) = xal_parse_xao1(s1);
                if (al_truthy(e2) || (!(al_at(o2, 7) == defs))) {
                    "name-escape: serialize/parse round trip differs"
                } else {
                    let (_o3, e3) = xal_parse_xao1("XAO1 o_bad_\nTEXT_DEF xfn:a\\q 0\nEND\n");
                    if e3.is_none() {
                        "name-escape: malformed escape accepted"
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Cache identity self-tests: SHA-256 keys, key sensitivity, old-format caches ignored, stale temp reaping
/// Check that a string is a 64-character lowercase hexadecimal SHA-256 digest.
pub fn xal_st_hex_ok_p(h: String) -> bool {
    ((h.len() == 64) && (h == string_downcase(h)))
}

/// Self-test verifying SHA-256 content keys, manifest key sensitivity, length-prefixed multi-hashing, scanner-version sig invalidation, and bumped cache filenames.
pub fn xal_st_cache_checks_1() -> Val {
    let src_a = "(def f () 1)";
    let ha = xal_hash16(src_a);
    let fa = vec![vec![0, "m/a.aln", 12, 7, ha]];
    let fb = vec![vec![0, "m/a.aln", 12, 7, xal_hash16("(def f () 2)")]];
    let k1 = xal_manifest_key("ck", fa);
    let k2 = xal_manifest_key("ck", fb);
    let k3 = xal_manifest_key("ck2", fa);
    let eh = xal_sig_entry_hash(ha);
    let sum_cur = xal_scan_summary(src_a, 12, 7, ha);
    let sum_stale = vec![
        12,
        7,
        ha,
        al_at(sum_cur, 3),
        al_at(sum_cur, 4),
        al_at(sum_cur, 5),
        al_at(sum_cur, 6),
        al_at(sum_cur, 7),
        al_at(sum_cur, 8),
        al_at(sum_cur, 9),
        al_at(sum_cur, 10)
    ];
    let b_stale = xal_enc_sig_entries(vec!["m/a.aln"], map_put(HashMap::new(), "m/a.aln", sum_stale), vec![bytes_u32(1), "XSG8"]);
    let m_stale = xal_dec_sig_entries(b_stale, 8, b_stale.len(), 1, HashMap::new());
    let b_cur = xal_enc_sig_entries(vec!["m/a.aln"], map_put(HashMap::new(), "m/a.aln", sum_cur), vec![bytes_u32(1), "XSG8"]);
    let m_cur = xal_dec_sig_entries(b_cur, 8, b_cur.len(), 1, HashMap::new());
    let p_stale = xal_prep_sources(vec!["m/a.aln"], fa, m_stale, None, None, HashMap::new(), None);
    let p_cur = xal_prep_sources(vec!["m/a.aln"], fa, m_cur, None, None, HashMap::new(), None);
    if (!((xal_hash16("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad") &&
        (xal_sha256_hex("") == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855") &&
        (xal_hash8("abc") == "ba7816bf"))) {
        "cache self-test: unexpected SHA-256 hex encoding"
    } else if (!(al_truthy(xal_valid_plan_path_p("/cache/object.xao2", "/cache")) &&
        al_truthy(xal_valid_plan_path_p("/cache/.object", "/cache/")) &&
        al_truthy(xal_valid_plan_path_p("nested/object.xao2", ".")) &&
        (!(al_truthy(xal_valid_plan_path_p("/cache2/object.xao2", "/cache")))) &&
        (!(al_truthy(xal_valid_plan_path_p("/cache/nested/object.xao2", "/cache")))) &&
        (!(al_truthy(xal_valid_plan_path_p("/cache/..", "/cache/")))) &&
        (!(al_truthy(xal_valid_plan_path_p("/cache/", "/cache")))) &&
        (!(al_truthy(xal_valid_plan_path_p("/object.xao2", ".")))) &&
        (!(al_truthy(xal_valid_plan_path_p("nested//object.xao2", ".")))) &&
        (!(al_truthy(xal_valid_plan_path_p("nested/", ".")))) &&
        (!(al_truthy(xal_valid_plan_path_p(concat("object", bytes_byte(0)), ".")))))) {
        "cache self-test: plan path validation mismatch"
    } else if (!al_truthy(xal_st_hex_ok_p(k1))) {
        "cache self-test: manifest key is not a 256-bit hex digest"
    } else if (k1 == k2) {
        "cache self-test: manifest key unchanged after a one-byte source change"
    } else if (k1 == k3) {
        "cache self-test: manifest key ignores the compiler key"
    } else if (xal_hash16("(def f () 1)") == xal_hash16("(def f () 2)")) {
        "cache self-test: source hash ignores a one-byte change"
    } else if (xal_hash16_multi(vec!["ab", "c"]) == xal_hash16_multi(vec!["a", "bc"])) {
        "cache self-test: multi-key encoding is ambiguous"
    } else if ((!al_truthy(xal_st_hex_ok_p(eh))) || (eh == ha)) {
        "cache self-test: sig entry hash did not mix scanner version"
    } else if ((!((al_at(p_stale, 2)).len() == 0)) || (!(xal_list_len(al_at(p_stale, 3)) == 1))) {
        "cache self-test: stale pre-versioning XSG8 entry was not invalidated"
    } else if ((!((al_at(p_cur, 2)).len() == 1)) || (!(al_at(p_cur, 3)).is_none())) {
        "cache self-test: current-version XSG8 entry did not hit"
    } else if (xal_plan_file_name() == "_plan_v1.bin") {
        "cache self-test: plan cache format not bumped"
    } else if (xal_sig_file_name() == "_sigs_v5.bin") {
        "cache self-test: sig cache format not bumped"
    } else {
        None
    }
}

/// Self-test verifying private cache dir validation, stale .tmp_ reaping, legacy-format cleanup, and preservation of user files.
// !caps: (!fs !exec !try)
pub fn xal_st_cache_dir_checks(td: String) -> Val {
    let old_t = xal_path_join(td, ".tmp_mall_123.aln");
    let new_t = xal_path_join(td, ".tmp_mall_456.aln");
    let keep = xal_path_join(td, "keep_x.xao2");
    let oldp = xal_path_join(td, "_plan_v1.bin");
    let olds = xal_path_join(td, "_sigs_v5.bin");
    let oldo = xal_path_join(td, "mod_0123456789abcdef.xao2");
    let newo = xal_path_join(td, concat("mod_", xal_hash16("k"), ".xao2"));
    let w6 = xa_try(
        (|| {
            bytes_write_file("x", oldo, 384)
        })
    );
    let look = xal_path_join(td, "notes_0123456789abcdef.xao2");
    let look2 = xal_path_join(td, "_sigs_v3.bin");
    let orph = xal_path_join(td, "xif_0123456789abcdef.xif.mac");
    let wl = xa_try(
        (|| {
            bytes_write_file("user", look, 384)
        })
    );
    let wl2 = xa_try(
        (|| {
            bytes_write_file("user", look2, 384)
        })
    );
    let wm = xa_try(
        (|| {
            bytes_write_file("m", orph, 384)
        })
    );
    let wm1 = xa_try(
        (|| {
            bytes_write_file("m", concat(oldp, ".mac"), 384)
        })
    );
    let wm2 = xa_try(
        (|| {
            bytes_write_file("m", concat(olds, ".mac"), 384)
        })
    );
    let wm3 = xa_try(
        (|| {
            bytes_write_file("m", concat(oldo, ".mac"), 384)
        })
    );
    let w7 = xa_try(
        (|| {
            bytes_write_file("x", newo, 384)
        })
    );
    let mk = xal_path_join(td, ".alien-cache-marker");
    let w8 = xa_try(
        (|| {
            bytes_write_file("marker", mk, 384)
        })
    );
    let w1 = xa_try(
        (|| {
            bytes_write_file("x", old_t, 384)
        })
    );
    let w2 = xa_try(
        (|| {
            bytes_write_file("x", new_t, 384)
        })
    );
    let w3 = xa_try(
        (|| {
            bytes_write_file("x", keep, 384)
        })
    );
    let w4 = xa_try(
        (|| {
            bytes_write_file("XPL1garbage-garbage-garbage-garbage", oldp, 384)
        })
    );
    let w5 = xa_try(
        (|| {
            bytes_write_file("XSG6garbage", olds, 384)
        })
    );
    let _t = sys_exec(vec!["/usr/bin/touch", "-d", "3 hours ago", old_t, keep], "");
    if (!(al_eq(al_at(w1, 0), sym("ok")) &&
        al_eq(al_at(w2, 0), sym("ok")) &&
        al_eq(al_at(w3, 0), sym("ok")) &&
        al_eq(al_at(w4, 0), sym("ok")) &&
        al_eq(al_at(w5, 0), sym("ok")) &&
        al_eq(al_at(w6, 0), sym("ok")) &&
        al_eq(al_at(w7, 0), sym("ok")) &&
        al_eq(al_at(w8, 0), sym("ok")) &&
        al_eq(al_at(wl, 0), sym("ok")) &&
        al_eq(al_at(wl2, 0), sym("ok")) &&
        al_eq(al_at(wm, 0), sym("ok")) &&
        al_eq(al_at(wm1, 0), sym("ok")) &&
        al_eq(al_at(wm2, 0), sym("ok")) &&
        al_eq(al_at(wm3, 0), sym("ok")))) {
        "cache self-test: cannot create fixtures"
    } else if xal_prepare_cache_dir(td).is_none() {
        "cache self-test: private cache dir rejected"
    } else if al_truthy(sys_stat(old_t)) {
        "cache self-test: stale .tmp_ file was not reaped"
    } else if sys_stat(new_t).is_none() {
        "cache self-test: fresh .tmp_ file was reaped"
    } else if sys_stat(keep).is_none() {
        "cache self-test: non-temp cache file was reaped"
    } else if al_truthy(sys_stat(oldp)) {
        "cache self-test: old-format plan file was not removed"
    } else if al_truthy(sys_stat(olds)) {
        "cache self-test: old-format sig file was not removed"
    } else if al_truthy(sys_stat(oldo)) {
        "cache self-test: old-format 16-hex object was not removed"
    } else if al_truthy(sys_stat(concat(oldp, ".mac"))) {
        "cache self-test: old-format plan sidecar was left behind"
    } else if al_truthy(sys_stat(concat(olds, ".mac"))) {
        "cache self-test: old-format sig sidecar was left behind"
    } else if al_truthy(sys_stat(concat(oldo, ".mac"))) {
        "cache self-test: old-format object sidecar was left behind"
    } else if al_truthy(sys_stat(orph)) {
        "cache self-test: orphan old-format sidecar was not removed"
    } else if sys_stat(look).is_none() {
        "cache self-test: look-alike user .xao2 without sidecar was deleted"
    } else if sys_stat(look2).is_none() {
        "cache self-test: look-alike user _sigs_v3.bin without sidecar was deleted"
    } else if sys_stat(newo).is_none() {
        "cache self-test: current-format 64-hex object was removed"
    } else if sys_stat(mk).is_none() {
        "cache self-test: Makefile .alien-cache-marker was removed"
    } else {
        let key = "0123456789abcdef0123456789abcdef0123456789abcdef";
        let sg = xa_try(
            (|| {
                xal_load_sig_cache(key, xal_path_join(td, xal_sig_file_name()))
            })
        );
        let pl = xa_try(
            (|| {
                xal_try_load_plan(key, xal_path_join(td, xal_plan_file_name()), xal_hash16("m"), td)
            })
        );
        if (!(al_eq(al_at(sg, 0), sym("ok")) && (xal_list_len(map_keys(al_at(sg, 1))) == 0))) {
            "cache self-test: old-format sig cache was not ignored"
        } else if (!(al_eq(al_at(pl, 0), sym("ok")))) {
            "cache self-test: old-format plan cache was not ignored"
        } else {
            None
        }
    }
}

/// A refused (group-writable or symlinked/traversal) cache dir must be left untouched: no reaping or subdir creation.
// !caps: (!io !fs !exec !try)
pub fn xal_st_refused_dir_check(td: String) -> Val {
    let bad = xal_path_join(td, "refused");
    let t1 = xal_path_join(bad, ".tmp_old_1.aln");
    let o1 = xal_path_join(bad, "_plan_v1.bin");
    let victim = xal_path_join(td, "refused_sym_victim");
    let exsub = xal_path_join(victim, "existing_sub");
    let reald = xal_path_join(td, "refused_real_dir");
    let symc = xal_path_join(td, "refused_sym_cache");
    let dang = xal_path_join(td, "refused_dang_sym");
    let _m = sys_exec(vec!["/bin/mkdir", "-m", "770", bad], "");
    let _mv = sys_exec(vec!["/bin/mkdir", "-m", "700", victim], "");
    let _me = sys_exec(vec!["/bin/mkdir", "-m", "700", exsub], "");
    let _mr = sys_exec(vec!["/bin/mkdir", "-m", "700", reald], "");
    let _ln = sys_exec(vec!["/bin/ln", "-s", "--", victim, symc], "");
    let _lnd = sys_exec(vec!["/bin/ln", "-s", "--", xal_path_join(victim, "nonexistent"), dang], "");
    let w1 = xa_try(
        (|| {
            bytes_write_file("x", t1, 384)
        })
    );
    let w2 = xa_try(
        (|| {
            bytes_write_file("x", o1, 384)
        })
    );
    let _t = sys_exec(vec!["/usr/bin/touch", "-d", "3 hours ago", t1], "");
    let _c = sys_exec(vec!["/bin/chmod", "770", bad], "");
    let exe = head(sys_argv());
    let comp = xal_path_join(td, "refused_sym_fake_comp");
    let src = xal_path_join(td, "refused_sym_u.aln");
    let man = xal_path_join(td, "refused_sym_m.manifest");
    let wc = xa_try(
        (|| {
            bytes_write_file("fake", comp, 448)
        })
    );
    let ws = xa_try(
        (|| {
            bytes_write_file("(def main () 0)\n", src, 384)
        })
    );
    let wm = xa_try(
        (|| {
            bytes_write_file(concat(src, "\n"), man, 384)
        })
    );
    let out_ex = xal_path_join(td, "refused_sym_out.elf");
    let r_cwd = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"",
            "_",
            symc,
            exe,
            "--manifest",
            man,
            "--out-elf",
            out_ex,
            "--compiler",
            comp,
            "--cache-dir",
            "rel_sub"
        ],
        ""
    );
    let r_cwd_ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"",
            "_",
            symc,
            exe,
            "--manifest",
            man,
            "--out-elf",
            out_ex,
            "--compiler",
            comp,
            "--cache-dir",
            "existing_sub"
        ],
        ""
    );
    let pf_sym = {
        let (st, _d, _k, _s, _si) = xal_preflight_build(xal_path_join(symc, "existing_sub"), out_ex);
        st
    };
    let pf_dot = {
        let (st, _d, _k, _s, _si) = xal_preflight_build(xal_path_join(td, "refused_real_dir/../refused_sym_cache/existing_sub"), out_ex);
        st
    };
    if (!(al_eq(al_at(w1, 0), sym("ok")) &&
        al_eq(al_at(w2, 0), sym("ok")) &&
        al_eq(al_at(wc, 0), sym("ok")) &&
        al_eq(al_at(ws, 0), sym("ok")) &&
        al_eq(al_at(wm, 0), sym("ok")))) {
        "refused-dir self-test: cannot create fixtures"
    } else if al_truthy(xal_prepare_cache_dir(bad)) {
        "refused-dir self-test: group-writable cache dir was accepted"
    } else if sys_stat(t1).is_none() {
        "refused-dir self-test: stale .tmp_ file deleted in a refused dir"
    } else if sys_stat(o1).is_none() {
        "refused-dir self-test: old-format file deleted in a refused dir"
    } else if al_truthy(xal_prepare_cache_dir(symc)) {
        "refused-dir self-test: direct symlink cache dir was accepted"
    } else if al_truthy(xal_prepare_cache_dir(xal_path_join(symc, "sub"))) {
        "refused-dir self-test: child of symlink cache dir was accepted"
    } else if al_truthy(xal_prepare_cache_dir(xal_path_join(td, "refused_ghost/../refused_sym_cache/sub"))) {
        "refused-dir self-test: ghost/../sym_cache/sub traversal was accepted"
    } else if al_truthy(xal_prepare_cache_dir(xal_path_join(td, "refused_ghost/../refused_sym_cache/.."))) {
        "refused-dir self-test: ghost/../sym_cache/.. traversal was accepted"
    } else if al_truthy(xal_prepare_cache_dir(xal_path_join(td, "refused_ghost/../refused_dang_sym/.."))) {
        "refused-dir self-test: ghost/../dang_sym/.. dangling symlink traversal was accepted"
    } else if al_truthy(xal_prepare_cache_dir(xal_path_join(td, "refused_ghost/../refused_dang_sym/../sub"))) {
        "refused-dir self-test: ghost/../dang_sym/../sub dangling symlink traversal was accepted"
    } else if (!(al_eq(pf_sym, sym("bad-cache")))) {
        "refused-dir self-test: xal-preflight-build accepted existing 0700 dir under symlink parent"
    } else if (!(al_eq(pf_dot, sym("bad-cache")))) {
        "refused-dir self-test: xal-preflight-build accepted real_dir/../sym_cache/existing_sub"
    } else if (head(r_cwd) == 0) {
        "refused-dir self-test: relative --cache-dir in symlinked CWD was accepted"
    } else if (head(r_cwd_ex) == 0) {
        "refused-dir self-test: relative existing --cache-dir in symlinked CWD was accepted"
    } else if al_truthy(sys_stat(xal_path_join(victim, "sub"))) {
        "refused-dir self-test: sub dir created inside symlink target"
    } else if al_truthy(sys_stat(xal_path_join(victim, "rel_sub"))) {
        "refused-dir self-test: rel_sub created inside symlink target via CWD"
    } else {
        None
    }
}

/// Self-test assertion requiring xal-output-cache-alias to reject an aliased output path with the expected diagnostic.
// !caps: (!fs-ro !exec !try)
pub fn xal_st_alias_expect_hit(label: String, out: String, cdir: Val, kfile: Val, pfile: Val, sdir: Val, want_sub: String) -> Val {
    let (hit, err) = xal_output_cache_alias(out, cdir, kfile, pfile, sdir);
    if al_truthy(err) {
        concat("cache-alias self-test (", label, "): unexpected check error: ", err)
    } else if hit.is_none() {
        concat("cache-alias self-test (", label, "): aliased output was accepted: ", out)
    } else if (string_find(hit, want_sub, 0) < 0) {
        concat("cache-alias self-test (", label, "): expected '", want_sub, "' in: ", hit)
    } else {
        None
    }
}

/// Self-test assertion requiring xal-output-cache-alias to accept a valid non-aliasing output path.
// !caps: (!fs-ro !exec !try)
pub fn xal_st_alias_expect_ok(label: String, out: String, cdir: Val, kfile: Val, pfile: Val, sdir: Val) -> Val {
    let (hit, err) = xal_output_cache_alias(out, cdir, kfile, pfile, sdir);
    if al_truthy(err) {
        concat("cache-alias self-test (", label, "): unexpected check error: ", err)
    } else if al_truthy(hit) {
        concat("cache-alias self-test (", label, "): valid output rejected: ", hit)
    } else {
        None
    }
}

/// End-to-end CLI self-test asserting that alien-link rejects an aliased --out-elf before writing or staging.
// !caps: !exec
pub fn xal_st_cli_alias_reject(label: String, exe: String, kf: Val, man: String, comp: String, cdir: String, out: String, want_sub: String) -> Val {
    let cmd = if al_truthy(kf) {
        vec![
            "/usr/bin/env",
            concat("ALIEN_XAO_KEY_FILE=", kf),
            exe,
            "--manifest",
            man,
            "--out-elf",
            out,
            "--compiler",
            comp,
            "--cache-dir",
            cdir
        ]
    } else {
        vec![exe, "--manifest", man, "--out-elf", out, "--compiler", comp, "--cache-dir", cdir]
    };
    let r = sys_exec(cmd, "");
    let comb = concat(head(tail(r)), nth(2, r));
    if (head(r) == 0) {
        concat("cache-alias CLI (", label, "): accepted aliased --out-elf ", out)
    } else if (string_find(comb, want_sub, 0) < 0) {
        concat("cache-alias CLI (", label, "): expected '", want_sub, "', got: ", xal_tail_str(comb, 200))
    } else {
        None
    }
}

/// Comprehensive self-test covering cache-dir, key-file, plan-file, staging-dir, symlink, and input aliasing guards.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_cache_alias_checks(td: String) -> Val {
    let exe = head(sys_argv());
    let cdir = xal_path_join(td, "acache");
    let cdir2 = xal_path_join(td, "acache2");
    let cdir_sym = xal_path_join(td, "acache_sym");
    let kdir = xal_path_join(td, "akeys");
    let kfile = xal_path_join(kdir, "cache.key");
    let sdir = xal_path_join(td, ".alien-xao.fake");
    let fhome = xal_path_join(td, "fhome");
    let defkey = xal_path_join(fhome, ".config/alien/xao-cache.key");
    let comp = xal_path_join(td, "fake_comp");
    let src = xal_path_join(td, "u.aln");
    let man = xal_path_join(td, "m.manifest");
    let plan = xal_path_join(cdir, xal_plan_file_name());
    let sym_cdir = xal_path_join(td, "sym_cache");
    let sym_plan = xal_path_join(td, "sym_plan");
    let sym_new = xal_path_join(td, "sym_new");
    let sym_key = xal_path_join(td, "sym_key");
    let sym_in = xal_path_join(td, "sym_in");
    let sym_dang_in = xal_path_join(td, "sym_dang_in");
    let sym_dir = xal_path_join(td, "sym_dir");
    let out_in_cache = xal_path_join(cdir_sym, "out_link");
    let setup = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            concat("set -eu; umask 077; ", "mkdir -m 700 -- \"$1\" \"$2\" \"$3\" \"$4\" \"$5\" \"$6\"; ", "printf '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef' > \"$7\"; chmod 600 -- \"$7\"; ", "ln -s -- \"$1\" \"$8\"; ", "ln -s -- \"$1/_plan_v2.bin\" \"$9\"; ", "ln -s -- \"$1/nonexistent.xao2\" \"${10}\"; ", "ln -s -- \"$7\" \"${11}\"; ", "ln -s -- \"${12}\" \"${13}\"; ", "ln -s -- \"${14}/not_yet.aln\" \"${15}\"; ", "ln -s -- \"${14}\" \"${16}\"; ", "ln -s -- \"${14}/safe_out\" \"${17}\""),
            "_",
            cdir,
            cdir2,
            cdir_sym,
            kdir,
            sdir,
            fhome,
            kfile,
            sym_cdir,
            sym_plan,
            sym_new,
            sym_key,
            src,
            sym_in,
            td,
            sym_dang_in,
            sym_dir,
            out_in_cache
        ],
        ""
    );
    let wc = xa_try(
        (|| {
            bytes_write_file("fake-compiler-bytes", comp, 448)
        })
    );
    let ws = xa_try(
        (|| {
            bytes_write_file("(def xa-cli-main () 0)\n", src, 384)
        })
    );
    let wm = xa_try(
        (|| {
            bytes_write_file(concat(src, "\n"), man, 384)
        })
    );
    if (!((head(setup) == 0) &&
        al_eq(al_at(wc, 0), sym("ok")) &&
        al_eq(al_at(ws, 0), sym("ok")) &&
        al_eq(al_at(wm, 0), sym("ok")))) {
        "cache-alias self-test: cannot create fixtures"
    } else {
        al_or(
            xal_st_alias_expect_hit("cache-dir", cdir, cdir, kfile, plan, sdir, "cache directory"),
            || al_or(
                xal_st_alias_expect_hit("cache-dir-slash", concat(cdir, "/"), cdir, kfile, plan, sdir, "cache directory"),
                || al_or(
                    xal_st_alias_expect_hit("cache-dir-dot", xal_path_join(cdir, "."), cdir, kfile, plan, sdir, "cache directory"),
                    || al_or(
                        xal_st_alias_expect_hit("cache-dir-dotdot", xal_path_join(cdir, ".."), cdir, kfile, plan, sdir, "cache directory"),
                        || al_or(
                            xal_st_alias_expect_hit("cache-dir-sub-dotdot2", xal_path_join(cdir, "sub/../.."), cdir, kfile, plan, sdir, "cache directory"),
                            || al_or(
                                xal_st_alias_expect_hit("cache-dir-sym", sym_cdir, cdir, kfile, plan, sdir, "cache directory"),
                                || al_or(
                                    xal_st_alias_expect_hit("key-file", kfile, cdir, kfile, plan, sdir, "cache key file"),
                                    || al_or(
                                        xal_st_alias_expect_hit("key-sym", sym_key, cdir, kfile, plan, sdir, "cache key file"),
                                        || al_or(
                                            xal_st_alias_expect_hit("plan-missing", plan, cdir, kfile, plan, sdir, "plan file"),
                                            || al_or(
                                                xal_st_alias_expect_hit("plan-dangling-sym", sym_plan, cdir, kfile, plan, sdir, "plan file"),
                                                || al_or(
                                                    xal_st_alias_expect_hit("cache-new-file", xal_path_join(cdir, "new.elf"), cdir, kfile, plan, sdir, "cache directory"),
                                                    || al_or(
                                                        xal_st_alias_expect_hit("cache-new-sub", xal_path_join(cdir, "sub/new.elf"), cdir, kfile, plan, sdir, "cache directory"),
                                                        || al_or(
                                                            xal_st_alias_expect_hit("cache-sym-new", xal_path_join(sym_cdir, "new.elf"), cdir, kfile, plan, sdir, "cache directory"),
                                                            || al_or(
                                                                xal_st_alias_expect_hit("cache-dangling-sym", sym_new, cdir, kfile, plan, sdir, "cache directory"),
                                                                || al_or(
                                                                    xal_st_alias_expect_hit("cache-sym-pointing-out", out_in_cache, cdir_sym, kfile, "", sdir, "cache directory"),
                                                                    || al_or(
                                                                        xal_st_alias_expect_hit("cache-sym-pointing-out-slash", concat(out_in_cache, "/"), cdir_sym, kfile, "", sdir, "cache directory"),
                                                                        || al_or(
                                                                            xal_st_alias_expect_hit("stage-dir", sdir, cdir, kfile, plan, sdir, "staging directory"),
                                                                            || al_or(
                                                                                xal_st_alias_expect_hit("stage-file", xal_path_join(sdir, "compiler"), cdir, kfile, plan, sdir, "staging directory"),
                                                                                || al_or(
                                                                                    xal_st_alias_expect_hit("stage-new", xal_path_join(sdir, "new.elf"), cdir, kfile, plan, sdir, "staging directory"),
                                                                                    || al_or(
                                                                                        xal_st_alias_expect_ok("normal-new", xal_path_join(td, "normal.elf"), cdir, kfile, plan, sdir),
                                                                                        || al_or(
                                                                                            xal_st_alias_expect_ok("sibling-prefix", xal_path_join(cdir2, "sibling.elf"), cdir, kfile, plan, sdir),
                                                                                            || al_or(
                                                                                                xal_st_alias_expect_ok("new-parent-dir", xal_path_join(td, "fresh_out/normal.elf"), cdir, kfile, plan, sdir),
                                                                                                || al_or(
                                                                                                    {
                                                                                                        let (a1, e1) = xal_output_input_alias(sym_in, vec![comp, man, src]);
                                                                                                        let (a2, e2) = xal_output_input_alias(sym_dang_in, vec![xal_path_join(td, "not_yet.aln")]);
                                                                                                        let (a3, e3) = xal_output_input_alias(xal_path_join(sym_dir, "u.aln"), vec![comp, man, src]);
                                                                                                        let (a4, e4) = xal_output_input_alias(xal_path_join(td, "brand_new.elf"), vec![comp, man, src]);
                                                                                                        if (al_truthy(e1) || (!(a1 == src))) {
                                                                                                            "cache-alias self-test: symlink to input was not caught"
                                                                                                        } else if (al_truthy(e2) || a2.is_none()) {
                                                                                                            "cache-alias self-test: dangling symlink to non-existent input was not caught"
                                                                                                        } else if (al_truthy(e3) || (!(a3 == src))) {
                                                                                                            "cache-alias self-test: symlinked-dir path to input was not caught"
                                                                                                        } else if (al_truthy(e4) || al_truthy(a4)) {
                                                                                                            "cache-alias self-test: non-existent non-aliasing output falsely flagged"
                                                                                                        } else {
                                                                                                            None
                                                                                                        }
                                                                                                    },
                                                                                                    || al_or(
                                                                                                        {
                                                                                                            let lf_path = xal_path_join(td, "line\nbreak.aln");
                                                                                                            let (alias, err) = xal_output_input_alias(lf_path, vec![comp, lf_path, src]);
                                                                                                            if (al_truthy(err) || (!(alias == lf_path))) {
                                                                                                                "cache-alias self-test: input with a newline was not caught"
                                                                                                            } else {
                                                                                                                None
                                                                                                            }
                                                                                                        },
                                                                                                        || al_or(
                                                                                                            {
                                                                                                                let fake_comp = vec![comp, "ck", comp, "0123456789abcdef0123456789abcdef", "x86_64-linux", kfile, sdir];
                                                                                                                let (_s1, b1) = xal_build_manifest_private(man, plan, fake_comp, cdir, cons(1, 65536));
                                                                                                                let (_s2, b2) = xal_build_manifest_private(man, sym_plan, fake_comp, cdir, cons(1, 65536));
                                                                                                                let (_s3, b3) = xal_build_manifest_private(man, kfile, fake_comp, cdir, cons(1, 65536));
                                                                                                                let (_s4, b4) = xal_build_manifest_private(man, xal_path_join(sdir, "new.elf"), fake_comp, cdir, cons(1, 65536));
                                                                                                                if (b1.is_none() || (string_find(b1, "plan file", 0) < 0)) {
                                                                                                                    "cache-alias private: plan file not rejected"
                                                                                                                } else if (b2.is_none() || (string_find(b2, "plan file", 0) < 0)) {
                                                                                                                    "cache-alias private: dangling plan symlink not rejected"
                                                                                                                } else if (b3.is_none() || (string_find(b3, "key file", 0) < 0)) {
                                                                                                                    "cache-alias private: key file not rejected"
                                                                                                                } else if (b4.is_none() || (string_find(b4, "staging directory", 0) < 0)) {
                                                                                                                    "cache-alias private: staging path not rejected"
                                                                                                                } else {
                                                                                                                    None
                                                                                                                }
                                                                                                            },
                                                                                                            || al_or(
                                                                                                                xal_st_cli_alias_reject("cli-cdir", exe, kfile, man, comp, cdir, cdir, "XAO output aliases"),
                                                                                                                || al_or(
                                                                                                                    xal_st_cli_alias_reject("cli-key", exe, kfile, man, comp, cdir, kfile, "cache key file"),
                                                                                                                    || al_or(
                                                                                                                        xal_st_cli_alias_reject("cli-sym-key", exe, kfile, man, comp, cdir, sym_key, "cache key file"),
                                                                                                                        || al_or(
                                                                                                                            xal_st_cli_alias_reject("cli-plan", exe, kfile, man, comp, cdir, plan, "plan file"),
                                                                                                                            || al_or(
                                                                                                                                xal_st_cli_alias_reject("cli-sym-plan", exe, kfile, man, comp, cdir, sym_plan, "plan file"),
                                                                                                                                || al_or(
                                                                                                                                    xal_st_cli_alias_reject("cli-sym-new", exe, kfile, man, comp, cdir, sym_new, "cache directory"),
                                                                                                                                    || al_or(
                                                                                                                                        xal_st_cli_alias_reject("cli-sub-in-cache", exe, kfile, man, comp, cdir, xal_path_join(cdir, "sub/evil"), "cache directory"),
                                                                                                                                        || al_or(
                                                                                                                                            if al_truthy(sys_stat(xal_path_join(cdir, "sub"))) {
                                                                                                                                                "cache-alias CLI: staging created subdirectory inside cache-dir before rejecting --out-elf"
                                                                                                                                            } else {
                                                                                                                                                None
                                                                                                                                            },
                                                                                                                                            || {
                                                                                                                                                let rd = sys_exec(
                                                                                                                                                    vec![
                                                                                                                                                        "/usr/bin/env",
                                                                                                                                                        "-u",
                                                                                                                                                        "ALIEN_XAO_KEY_FILE",
                                                                                                                                                        "-u",
                                                                                                                                                        "XDG_CONFIG_HOME",
                                                                                                                                                        concat("HOME=", fhome),
                                                                                                                                                        exe,
                                                                                                                                                        "--manifest",
                                                                                                                                                        man,
                                                                                                                                                        "--out-elf",
                                                                                                                                                        defkey,
                                                                                                                                                        "--compiler",
                                                                                                                                                        comp,
                                                                                                                                                        "--cache-dir",
                                                                                                                                                        cdir
                                                                                                                                                    ],
                                                                                                                                                    ""
                                                                                                                                                );
                                                                                                                                                let comb = concat(head(tail(rd)), nth(2, rd));
                                                                                                                                                if (head(rd) == 0) {
                                                                                                                                                    "cache-alias CLI (default-key): accepted default key file as --out-elf"
                                                                                                                                                } else if (string_find(comb, "cache key file", 0) < 0) {
                                                                                                                                                    concat("cache-alias CLI (default-key): expected 'cache key file', got: ", xal_tail_str(comb, 200))
                                                                                                                                                } else if (!(read_file(kfile) == "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")) {
                                                                                                                                                    "cache-alias CLI: key file content was modified"
                                                                                                                                                } else {
                                                                                                                                                    None
                                                                                                                                                }
                                                                                                                                            }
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
}

/// Create n regular cache-entry fixtures `e<k>.bin` (mode 0600) in dir.
// !caps: (!fs !try)
pub fn xal_st_mk_entries(dir: String, k: i64, n: i64) -> Val {
    if (k > n) {
        true
    } else {
        let w = xa_try(
            (|| {
                bytes_write_file("x", xal_path_join(dir, concat("e", k.to_string(), ".bin")), 384)
            })
        );
        if al_eq(al_at(w, 0), sym("ok")) {
            xal_st_mk_entries(dir, al_wrap((k + 1)), n)
        } else {
            None
        }
    }
}

/// The single-pass cache-entry check (stat lines split once instead of popped one by one) must still vet every entry:
/// a private dir of 150 files passes, and one group-writable or hard-linked entry near the end fails it.
// !caps: (!fs !exec !try)
pub fn xal_st_cache_entry_checks(td: String) -> Val {
    let dir = xal_path_join(td, "entries");
    let _mk = sys_mkdir(dir);
    let _ch = sys_exec(vec!["/bin/chmod", "700", dir], "");
    let ok = xal_st_mk_entries(dir, 1, 150);
    let e149 = xal_path_join(dir, "e149.bin");
    if (!al_truthy(ok)) {
        "cache entry self-test: cannot create fixtures"
    } else if xal_prepare_cache_dir(dir).is_none() {
        "cache entry self-test: 150 private entries rejected"
    } else {
        let _g = sys_exec(vec!["/bin/chmod", "660", e149], "");
        let r_gw = xal_prepare_cache_dir(dir);
        let _r = sys_exec(vec!["/bin/chmod", "600", e149], "");
        let _l = sys_exec(vec!["/bin/ln", "--", e149, xal_path_join(dir, "zz-hard.bin")], "");
        let r_hl = xal_prepare_cache_dir(dir);
        if (!r_gw.is_none()) {
            "cache entry self-test: group-writable entry accepted"
        } else if (!r_hl.is_none()) {
            "cache entry self-test: hard-linked entry accepted"
        } else {
            None
        }
    }
}

/// Verify an authenticated _plan_v2.bin saved under another cache directory (e.g. after moving a cache dir) misses cleanly
/// instead of raising an uncaught LispError, while keeping its foreign path untouched.
// !caps: (!io !fs !try)
pub fn xal_st_moved_plan_check(td: String) -> Val {
    let d1 = xal_path_join(td, "plan_src");
    let d2 = xal_path_join(td, "plan_dst");
    let key = "0123456789abcdef0123456789abcdef0123456789abcdef";
    let mkey = xal_hash16("moved-plan-manifest");
    let obj1 = xal_path_join(d1, concat("u_", xal_hash16("u"), ".xao2"));
    let pl2 = xal_path_join(d2, xal_plan_file_name());
    sys_mkdir(d1);
    sys_mkdir(d2);
    xal_atomic_write_auth(key, "stub", obj1, 384, "obj");
    xal_save_plan(key, pl2, mkey, true, vec![obj1]);
    let r = xa_try(
        (|| {
            xal_try_load_plan(key, pl2, mkey, d2)
        })
    );
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        concat("moved-plan self-test: raised error instead of cache miss: ", (al_at(r, 1)).to_string())
    } else if (!(al_at(r, 1)).is_none()) {
        "moved-plan self-test: accepted plan referencing a foreign cache directory"
    } else {
        None
    }
}

/// Return a fake compiler script that exits 0 after writing malformed XAO7, XIF1, macro-expansion, or prelude output to --out.
pub fn xal_st_bad_comp_script() -> String {
    concat("#!/bin/sh\nout=; prev=\nfor a in \"$@\"; do [ \"$prev\" = --out ] && out=$a; prev=$a; done\n", "case \" $* \" in\n", "  *\" xa-xao-iface \"*) printf 'XIF1\\nZ bogus\\n' > \"$out\";;\n", "  *\" xa-xao-expand-unit\"*) printf '(def main () (* 2' > \"$out\";;\n", "  *\" xa-xao-macro-prelude-srcs \"*) printf '(defmacro m (x)' > \"$out\";;\n", "  *) printf XAO7 > \"$out\" && head -c 88 /dev/zero >> \"$out\";;\n", "esac\nexit 0\n")
}

/// Test that path p and its HMAC sidecar are both absent (nothing was signed into the cache).
// !caps: !fs-ro
pub fn xal_st_unsigned_p(p: String) -> bool {
    (sys_stat(p).is_none() && sys_stat(xal_mac_path(p)).is_none())
}

/// A compiler that exits 0 but emits malformed XAO7, XIF1, macro-expansion, or prelude output must fail the job
/// without HMAC-signing it into the cache, where every later build would load it as a hit and fail.
// !caps: (!io !fs !exec !try)
pub fn xal_st_compiler_output_check(td: String) -> Val {
    let comp = xal_path_join(td, "bad_out_comp.sh");
    let wc = xa_try(
        (|| {
            bytes_write_file(xal_st_bad_comp_script(), comp, 448)
        })
    );
    let key = "st-key";
    let src = xal_path_join(td, "bad_out_u.aln");
    let src_txt = "(def main () 0)\n";
    let ws = xa_try(
        (|| {
            bytes_write_file(src_txt, src, 384)
        })
    );
    let obj = xal_path_join(td, concat("u_", xal_hash16("bad-xao7"), ".xao2"));
    let rx = xa_try(
        (|| {
            xal_compile_one_xao_nt(vec![comp, "--call", "xa-compile-xao-air-x64"], obj, "bad (bad.aln)", td, "u0", key, "1")
        })
    );
    let xif = xal_path_join(td, "xif_bad.xif");
    let ri = xa_try(
        (|| {
            xal_exec_iface_job_nt(vec![sym("iface"), comp, src, None, vec![td, 0, xal_hash16(src_txt), src], xif, 0, key], "2")
        })
    );
    let pre = xal_path_join(td, "xmp_bad.xmp");
    let pre_txt = "(defmacro twice (x) (list (quote *) 2 x))\n";
    let wp = xal_atomic_write_auth(key, pre_txt, pre, 384, "xmp");
    let ck = "st-comp-key";
    let xme = xal_path_join(td, "xme_bad.xme");
    let rm = xa_try(
        (|| {
            xal_exec_mexp_job_nt(vec![
                sym("mexp"),
                comp,
                src,
                pre,
                vec![
                    td,
                    0,
                    xal_hash16(src_txt),
                    xal_sha256_hex(src_txt),
                    xal_sha256_multi_hex(vec![ck, "xmac2", pre_txt]),
                    ck
                ],
                xme,
                0,
                key
            ], "3")
        })
    );
    let rp = {
        let (ptxt, perr) = xal_extract_macro_prelude(vec![src_txt], comp, td, "4");
        vec![ptxt, perr]
    };
    if (!(al_eq(al_at(wc, 0), sym("ok")) && al_eq(al_at(ws, 0), sym("ok")) && al_truthy(wp))) {
        "compiler-output self-test: cannot create fixtures"
    } else if (al_eq(al_at(rx, 0), sym("ok")) && (al_at(rx, 1)).is_none()) {
        "compiler-output self-test: malformed compiler XAO7 was accepted into the cache"
    } else if (al_eq(al_at(rx, 0), sym("err")) &&
        (string_find((al_at(rx, 1)).to_string(), "Malformed XAO7", 0) < 0)) {
        concat("compiler-output self-test: unexpected XAO7 error: ", (al_at(rx, 1)).to_string())
    } else if (!(al_eq(al_at(ri, 0), sym("ok")) &&
        stringp(al_at(ri, 1)) &&
        (string_find(al_at(ri, 1), "malformed interface", 0) >= 0))) {
        concat("compiler-output self-test: malformed XIF1 interface was not rejected: ", (al_at(ri, 1)).to_string())
    } else if (!(al_eq(al_at(rm, 0), sym("ok")) &&
        stringp(al_at(rm, 1)) &&
        (string_find(al_at(rm, 1), "malformed macro expansion", 0) >= 0))) {
        concat("compiler-output self-test: truncated macro expansion was not rejected: ", (al_at(rm, 1)).to_string())
    } else if (!((al_at(rp, 0)).is_none() &&
        stringp(al_at(rp, 1)) &&
        (string_find(al_at(rp, 1), "malformed manifest macro prelude", 0) >= 0))) {
        "compiler-output self-test: truncated macro prelude was not rejected"
    } else if (!(al_truthy(xal_st_unsigned_p(obj)) &&
        al_truthy(xal_st_unsigned_p(xif)) &&
        al_truthy(xal_st_unsigned_p(xme)))) {
        "compiler-output self-test: malformed compiler output left a signed cache artifact"
    } else {
        None
    }
}

/// Orchestrate all cache identity, directory reaping, refused-dir, and output-aliasing self-tests in a temp directory.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_cache_checks() -> Val {
    let e1 = xal_st_cache_checks_1();
    if al_truthy(e1) {
        e1
    } else {
        let (td, td_err) = xal_mktemp_dir("xa_xao_cachetest");
        if al_truthy(td_err) {
            td_err
        } else {
            let e2a = xal_st_cache_dir_checks(td);
            let e2c = (if al_truthy(e2a) { e2a } else { xal_st_cache_entry_checks(td) });
            let e2m = (if al_truthy(e2c) { e2c } else { xal_st_moved_plan_check(td) });
            let e2v = (if al_truthy(e2m) { e2m } else { xal_st_compiler_output_check(td) });
            let e2b = (if al_truthy(e2v) { e2v } else { xal_st_refused_dir_check(td) });
            let e2 = (if al_truthy(e2b) { e2b } else { xal_st_cache_alias_checks(td) });
            xal_rm_temp_dir(td);
            e2
        }
    }
}

/// Self-test verifying AArch64 XAO1/XAO7 round-trips, arch flag bit 4, and rejection of malformed/duplicate ARCH and OOB defs.
pub fn xal_st_a64_xao6_and_parse() -> Val {
    let rt_txt = bytes_concat(
        vec![
            "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
            "TEXT_LEN 24\n",
            "TEXT_HEX 000000940000001401000090210000910000000000000000\n",
            "TEXT_DEF _start 0\n",
            "TEXT_REL_A64_CALL26 0 xa_init_program\n",
            "TEXT_REL_A64_JUMP26 4 obj2_fn\n",
            "TEXT_REL_A64_ADR21 8 rt_cval\n",
            "TEXT_REL_A64_ABS64 16 obj2_cval\n",
            "GDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 8\nCDATA_HEX 7b00000000000000\n",
            "CDATA_DEF rt_cval 0\nEND\n"
        ]
    );
    let (o1, e1) = xal_parse_xao1(rt_txt);
    if al_truthy(e1) {
        concat("a64 XAO1 parse failed: ", e1)
    } else {
        let enc = xal_encode_xao2(o1);
        let (o2, e2) = xal_decode_xao2(enc);
        if al_truthy(e2) {
            concat("a64 XAO7 decode failed: ", e2)
        } else if ((xal_read_u32_at(enc, 4) & 16) == 0) {
            "a64 XAO7 flags bit 4 (16) not set"
        } else if (!((o2.len() == 25) && al_truthy(al_at(o2, 22)))) {
            "a64 XAO7 decode did not set slot 22 = t"
        } else {
            let ser = xal_serialize_xao1(o2);
            if (string_find(ser, "ARCH aarch64\n", 0) < 0) {
                "a64 XAO1 serializer missing ARCH aarch64"
            } else if ((string_find(ser, "TEXT_REL_A64_CALL26 0 ", 0) < 0) ||
                (string_find(ser, "TEXT_REL_A64_JUMP26 4 ", 0) < 0) ||
                (string_find(ser, "TEXT_REL_A64_ADR21 8 ", 0) < 0) ||
                (string_find(ser, "TEXT_REL_A64_ABS64 16 ", 0) < 0)) {
                "a64 XAO1 serializer missing TEXT_REL_A64_* lines"
            } else {
                let (_b1, eb1) = xal_parse_xao1("XAO1 o_bad_\nARCH sparc64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n");
                let (_b2, eb2) = xal_parse_xao1("XAO1 o_bad_\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nTEXT_REL_A64_CALL26 2 foo\nEND\n");
                let (_b3, eb3) = xal_parse_xao1("XAO1 o_bad_\nARCH aarch64\nTEXT_LEN 3\nTEXT_HEX 010203\nEND\n");
                let (_b4, eb4) = xal_parse_xao1("XAO1 o_dup_\nARCH aarch64\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n");
                let (_b5, eb5) = xal_parse_xao1("XAO1 o_dup2_\nARCH aarch64\nARCH x86_64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n");
                let (_b6, eb6) = xal_parse_xao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3909090\nTEXT_DEF o_bad_fn 10000\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
                let (_b7, eb7) = xal_parse_xao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nGDATA_DEF o_bad_g 4096\nCDATA_LEN 0\nCDATA_HEX \nEND\n");
                let (_b8, eb8) = xal_parse_xao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nGDATA_DEF o_bad_g 0\nCDATA_LEN 0\nCDATA_HEX \nEND\n");
                if eb1.is_none() {
                    "unknown ARCH was not rejected"
                } else if eb2.is_none() {
                    "unaligned TEXT_REL_A64_CALL26 was not rejected"
                } else if eb3.is_none() {
                    "non-4B-aligned AArch64 .text was not rejected"
                } else if (eb4.is_none() || (string_find(eb4, "Duplicate ARCH directive in XAO1", 0) < 0)) {
                    "duplicate ARCH directive was not rejected"
                } else if (eb5.is_none() || (string_find(eb5, "Duplicate ARCH directive in XAO1", 0) < 0)) {
                    "conflicting ARCH directive was not rejected"
                } else if eb6.is_none() {
                    "out-of-bounds private TEXT_DEF was not rejected"
                } else if eb7.is_none() {
                    "out-of-bounds private GDATA_DEF was not rejected"
                } else if eb8.is_none() {
                    "zero-length section GDATA_DEF was not rejected"
                } else {
                    None
                }
            }
        }
    }
}

/// Self-test linking synthetic AArch64 objects and asserting EM_AARCH64 headers, 64 KiB alignment, and exact CALL26/JUMP26/ADR21/ABS64 encodings.
// !caps: (!fs !exec !actors !try)
pub fn xal_st_a64_link_and_relocs() -> Val {
    let rt_txt = bytes_concat(
        vec![
            "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
            "TEXT_LEN 24\n",
            "TEXT_HEX 000000940000001401000090210000910000000000000000\n",
            "TEXT_DEF _start 0\n",
            "TEXT_REL_A64_CALL26 0 xa_init_program\n",
            "TEXT_REL_A64_JUMP26 4 obj2_fn\n",
            "TEXT_REL_A64_ADR21 8 rt_cval\n",
            "TEXT_REL_A64_ABS64 16 obj2_cval\n",
            "GDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 8\nCDATA_HEX 7b00000000000000\n",
            "CDATA_DEF rt_cval 0\nEND\n"
        ]
    );
    let o2_txt = bytes_concat(
        vec![
            "XAO1 o_a64_\nARCH aarch64\nINIT init_a64\n",
            "TEXT_LEN 20\n",
            "TEXT_HEX c0035fd60200009042000091c0035fd61f2003d5\n",
            "TEXT_DEF init_a64 0\n",
            "TEXT_DEF obj2_fn 4\n",
            "TEXT_REL_A64_ADR21 4 o_a64_local_c\n",
            "GDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 16\nCDATA_HEX 4d000000000000000000000000000000\n",
            "CDATA_DEF obj2_cval 0\n",
            "CDATA_DEF o_a64_local_c 8\n",
            "CDATA_REL64 8 obj2_fn\nEND\n"
        ]
    );
    let (p1, e1) = xal_parse_xao1(rt_txt);
    let (p2, e2) = xal_parse_xao1(o2_txt);
    if (al_truthy(e1) || al_truthy(e2)) {
        concat("a64 link parse failed: ", (if al_truthy(e1) { e1 } else { e2 }))
    } else {
        let (q1, d1) = xal_decode_xao2(xal_encode_xao2(p1));
        let (q2, d2) = xal_decode_xao2(xal_encode_xao2(p2));
        if (al_truthy(d1) || al_truthy(d2)) {
            concat("a64 link XAO7 failed: ", (if al_truthy(d1) { d1 } else { d2 }))
        } else {
            let (td, td_err) = xal_mktemp_dir("xa_a64_linktest");
            if al_truthy(td_err) {
                td_err
            } else {
                let elf_path = xal_path_join(td, "a64_test.elf");
                let (_stats, lerr) = xal_link_xao_objects(vec![q1, q2], elf_path, 65536, 2);
                if al_truthy(lerr) {
                    xal_rm_temp_dir(td);
                    concat("a64 link failed: ", lerr)
                } else {
                    let elf = read_file(elf_path);
                    xal_rm_temp_dir(td);
                    let emach = ((xal_read_u32_at(elf, 16) >> 16) & 65535);
                    let p1_align = xal_read_u64_at(elf, al_wrap((64 + 48)));
                    let p2_off = xal_read_u64_at(elf, al_wrap((120 + 8)));
                    let p2_va = xal_read_u64_at(elf, al_wrap((120 + 16)));
                    let p2_align = xal_read_u64_at(elf, al_wrap((120 + 48)));
                    let w_bl = xal_read_u32_at(elf, 176);
                    let w_b = xal_read_u32_at(elf, 180);
                    let w_adrp = xal_read_u32_at(elf, 184);
                    let w_add = xal_read_u32_at(elf, 188);
                    let v_abs64 = xal_read_u64_at(elf, 192);
                    let w_pad1 = xal_read_u32_at(elf, 200);
                    let w_loc_adrp = xal_read_u32_at(elf, 212);
                    let w_loc_add = xal_read_u32_at(elf, 216);
                    let w_pad2 = xal_read_u32_at(elf, 228);
                    let w_init0 = xal_read_u32_at(elf, 240);
                    let w_init1 = xal_read_u32_at(elf, 244);
                    let w_init2 = xal_read_u32_at(elf, 248);
                    let w_init3 = xal_read_u32_at(elf, 252);
                    let w_init_bl = xal_read_u32_at(elf, 256);
                    let w_init4 = xal_read_u32_at(elf, 260);
                    let w_init5 = xal_read_u32_at(elf, 264);
                    let w_init6 = xal_read_u32_at(elf, 268);
                    let v_crel64 = xal_read_u64_at(elf, 65552);
                    if (!(emach == 183)) {
                        concat("a64 ELF64 e_machine expected 183, got ", emach.to_string())
                    } else if (!((p1_align == 65536) && (p2_align == 65536) && (p2_off == 65536) && (p2_va == 4259840))) {
                        "a64 ELF64 64KiB p_align/dataoff mismatch"
                    } else if (!((w_pad1 == 3573751839) && (w_pad2 == 3573751839))) {
                        "a64 inter-object NOP padding mismatch"
                    } else if (!(w_bl == 2483027984)) {
                        concat("a64 CALL26 mismatch: ", w_bl.to_string())
                    } else if (!(w_b == 335544328)) {
                        concat("a64 JUMP26 mismatch: ", w_b.to_string())
                    } else if (!((w_adrp == 2415919233) && (w_add == 2432696353))) {
                        "a64 external ADR21 mismatch"
                    } else if (!(v_abs64 == 4259848)) {
                        concat("a64 ABS64 mismatch: ", v_abs64.to_string())
                    } else if (!((w_loc_adrp == 2415919234) && (w_loc_add == 2432712770))) {
                        "a64 local ADR21 mismatch"
                    } else if (!((w_init0 == 2847898621) &&
                        (w_init1 == 2432697341) &&
                        (w_init2 == 3506455551) &&
                        (w_init3 == 2835382271) &&
                        (w_init_bl == 2550136820) &&
                        (w_init4 == 2432697279) &&
                        (w_init5 == 2831252477) &&
                        (w_init6 == 3596551104))) {
                        "a64 xa_init_program stub mismatch"
                    } else if (!(v_crel64 == 4194516)) {
                        "a64 CDATA_REL64 mismatch"
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Self-test verifying mixed-arch link rejection, AArch64 x16 veneer deduplication/encoding, and x86-64/aarch64 cache isolation.
// !caps: (!fs !exec !actors !try)
pub fn xal_st_a64_veneer_and_guards() -> Val {
    let rt_b = bytes_concat(vec![bytes_u32(2483027968), bytes_u32(335544320), bytes_u32(2483027968), bytes_u32(3596551104)]);
    let q_rt = xal_build_obj_arch("_runtime", None, true, rt_b, vec![cons("_start", 0)], vec![cons(0, "target_far"), cons((al_wrap((1 << 29)) | 4), "target_far"), cons(8, "target_near")], "", None, "", None, "", None, None, None, true);
    let o2_b = xal_repeat_chunk(bytes_u32(3596551104), 20, None);
    let q_o2 = xal_build_obj_arch("o_ven_", None, None, o2_b, vec![cons("target_near", 0), cons("target_far", 64)], None, "", None, "", None, "", None, None, None, true);
    let q_x64 = xal_build_obj("_runtime", None, true, xal_bytes_of(vec![195]), vec![cons("_start", 0)], None, "", None, "", None, "", None, None, None);
    let (_ms, merr) = xal_link_xao_objects(vec![q_x64, q_o2], "/dev/null", 0, 1);
    if (!(merr == "Cannot link mixed x86-64 and aarch64 objects")) {
        concat("a64 mixed-arch guard mismatch: ", (if al_truthy(merr) { merr } else { "nil" }))
    } else {
        let (td, td_err) = xal_mktemp_dir("xa_a64_veneer");
        if al_truthy(td_err) {
            td_err
        } else {
            let elf_path = xal_path_join(td, "a64_ven.elf");
            let (_st, verr) = xal_link_xao_objects_with_thresh(vec![q_rt, q_o2], elf_path, 65536, 1, 64);
            if al_truthy(verr) {
                xal_rm_temp_dir(td);
                concat("a64 veneer link failed: ", verr)
            } else {
                let elf = read_file(elf_path);
                xal_rm_temp_dir(td);
                let tva = 4194576;
                let w_far_bl = xal_read_u32_at(elf, 176);
                let w_far_b = xal_read_u32_at(elf, 180);
                let w_near_bl = xal_read_u32_at(elf, 184);
                let v0 = xal_read_u32_at(elf, 192);
                let v1 = xal_read_u32_at(elf, 196);
                let v2 = xal_read_u32_at(elf, 200);
                let v3 = xal_read_u32_at(elf, 204);
                let exp_v0 = (3531603984 | al_wrap(((tva & 65535) << 5)));
                let exp_v1 = (4070572048 | al_wrap((((tva >> 16) & 65535) << 5)));
                let exp_v2 = (4072669200 | al_wrap((((tva >> 32) & 65535) << 5)));
                let exp_v3 = 3592356352;
                let k_x64 = xal_compiler_cache_key("x86_64-linux", "same");
                let k_a64 = xal_compiler_cache_key("aarch64-linux", "same");
                let fake_fs = vec![vec![0, "a.aln", 1, 0, xal_hash16("x")]];
                let (cli_a64, cli_err1) = xal_parse_cli(vec!["--target", "arm64-linux"], xal_default_cli_opts());
                let (_cli_bad, cli_err2) = xal_parse_cli(vec!["--target", "riscv64-linux"], xal_default_cli_opts());
                let (_cli_be, cli_err3) = xal_parse_cli(vec!["--backend", "elf"], xal_default_cli_opts());
                let (_cli_xa, cli_err4) = xal_parse_cli(vec!["--target", "x86_64-linux-air"], xal_default_cli_opts());
                if (!(w_far_bl == 2483027972)) {
                    concat("a64 veneer bl mismatch: ", w_far_bl.to_string())
                } else if (!(w_far_b == 335544323)) {
                    concat("a64 veneer b mismatch: ", w_far_b.to_string())
                } else if (!(w_near_bl == 2483027974)) {
                    concat("a64 near direct bl mismatch: ", w_near_bl.to_string())
                } else if (!((v0 == exp_v0) && (v1 == exp_v1) && (v2 == exp_v2) && (v3 == exp_v3))) {
                    "a64 x16 veneer instruction words mismatch"
                } else if (!(xal_read_u64_at(elf, al_wrap((64 + 32))) == 316)) {
                    "a64 veneer island codeend / deduplication mismatch"
                } else if (k_x64 == k_a64) {
                    "cache key collided between x86_64-linux and aarch64-linux"
                } else if (xal_plan_file_name_for("x86_64-linux") == xal_plan_file_name_for("aarch64-linux")) {
                    "plan file name collided across targets"
                } else if (xal_sig_file_name_for("x86_64-linux") == xal_sig_file_name_for("aarch64-linux")) {
                    "sig file name collided across targets"
                } else if (xal_manifest_key(k_x64, fake_fs) == xal_manifest_key(k_a64, fake_fs)) {
                    "manifest key collided across targets"
                } else if (al_truthy(cli_err1) || (!(al_at(cli_a64, 8) == "aarch64-linux"))) {
                    "alien-link --target arm64-linux normalization failed"
                } else if cli_err2.is_none() {
                    "alien-link invalid --target was not rejected"
                } else if cli_err3.is_none() {
                    "alien-link --backend was not rejected"
                } else if cli_err4.is_none() {
                    "alien-link --target x86_64-linux-air was not rejected"
                } else {
                    None
                }
            }
        }
    }
}

/// Self-test verifying forward AArch64 veneer island placement and rejection of invalid ADR21 templates or rd=31.
// !caps: (!fs !exec !actors !try)
pub fn xal_st_a64_fwd_veneer_and_guards() -> Val {
    let thresh = 128;
    let f0_b = bytes_concat(vec![bytes_u32(2483027968), bytes_u32(3596551104), bytes_u32(3573751839), bytes_u32(3573751839)]);
    let q_f0 = xal_build_obj_arch("_runtime", None, true, f0_b, vec![cons("_start", 0)], vec![cons(0, "target_in_obj2")], "", None, "", None, "", None, None, None, true);
    let f1_b = xal_repeat_chunk(bytes_u32(3596551104), 40, None);
    let q_f1 = xal_build_obj_arch("o_mid_", None, None, f1_b, None, None, "", None, "", None, "", None, None, None, true);
    let f2_b = xal_repeat_chunk(bytes_u32(3596551104), 4, None);
    let q_f2 = xal_build_obj_arch("o_end_", None, None, f2_b, vec![cons("target_in_obj2", 0)], None, "", None, "", None, "", None, None, None, true);
    let (td, td_err) = xal_mktemp_dir("xa_a64_fwdven");
    if al_truthy(td_err) {
        td_err
    } else {
        let elf_path = xal_path_join(td, "a64_fwd.elf");
        let (_st, ferr) = xal_link_xao_objects_with_thresh(vec![q_f0, q_f1, q_f2], elf_path, 65536, 1, thresh);
        if al_truthy(ferr) {
            xal_rm_temp_dir(td);
            concat("a64 forward veneer link failed: ", ferr)
        } else {
            let elf = read_file(elf_path);
            xal_rm_temp_dir(td);
            let pc = 4194480;
            let veneer_va = 4194496;
            let obj1_va = 4194512;
            let tva = 4194672;
            let init_end_va = 4194704;
            let w_bl = xal_read_u32_at(elf, 176);
            let v0 = xal_read_u32_at(elf, 192);
            let v1 = xal_read_u32_at(elf, 196);
            let v2 = xal_read_u32_at(elf, 200);
            let v3 = xal_read_u32_at(elf, 204);
            let exp_v0 = (3531603984 | al_wrap(((tva & 65535) << 5)));
            let exp_v1 = (4070572048 | al_wrap((((tva >> 16) & 65535) << 5)));
            let exp_v2 = (4072669200 | al_wrap((((tva >> 32) & 65535) << 5)));
            let exp_v3 = 3592356352;
            let bad_nop_txt = bytes_concat(
                vec![
                    "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
                    "TEXT_LEN 8\nTEXT_HEX 1f2003d51f2003d5\n",
                    "TEXT_DEF _start 0\nTEXT_REL_A64_ADR21 0 rt_c\n",
                    "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0100000000000000\n",
                    "CDATA_DEF rt_c 0\nEND\n"
                ]
            );
            let bad_xzr_txt = bytes_concat(
                vec![
                    "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
                    "TEXT_LEN 8\nTEXT_HEX 1f000090ff030091\n",
                    "TEXT_DEF _start 0\nTEXT_REL_A64_ADR21 0 rt_c\n",
                    "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0100000000000000\n",
                    "CDATA_DEF rt_c 0\nEND\n"
                ]
            );
            let rtag_bad = xa_try(
                (|| {
                    xal_a64_rel_tag(4)
                })
            );
            let (onop, _e1) = xal_parse_xao1(bad_nop_txt);
            let (oxzr, _e2) = xal_parse_xao1(bad_xzr_txt);
            let (_sn, err_nop) = xal_link_xao_objects(vec![onop], "/dev/null", 65536, 1);
            let (_sx, err_xzr) = xal_link_xao_objects(vec![oxzr], "/dev/null", 65536, 1);
            if ((al_wrap((tva - pc)) < thresh) || (al_wrap((init_end_va - pc)) <= thresh)) {
                "a64 forward veneer test geometry invalid"
            } else if ((veneer_va >= obj1_va) || (al_wrap((veneer_va - pc)) >= thresh)) {
                "a64 forward veneer placement invalid"
            } else if (!(w_bl == 2483027972)) {
                concat("a64 forward veneer bl mismatch: ", w_bl.to_string())
            } else if (!((v0 == exp_v0) && (v1 == exp_v1) && (v2 == exp_v2) && (v3 == exp_v3))) {
                "a64 forward veneer x16 words mismatch"
            } else if (err_nop.is_none() || (string_find(err_nop, "invalid AArch64 ADR21 template or rd=31", 0) < 0)) {
                "a64 ADR21 NOP;NOP template was not rejected"
            } else if (err_xzr.is_none() || (string_find(err_xzr, "invalid AArch64 ADR21 template or rd=31", 0) < 0)) {
                "a64 ADR21 rd=31 (XZR/SP) was not rejected"
            } else if (!((xal_norm_target("arm64-linux") == "aarch64-linux") &&
                (xal_norm_target("x86-64-linux") == "x86_64-linux") &&
                xal_norm_target("riscv64-linux").is_none())) {
                "xal-norm-target failed"
            } else if (!(al_eq(al_at(rtag_bad, 0), sym("err")))) {
                "xal-a64-rel-tag accepted invalid kind 4"
            } else {
                None
            }
        }
    }
}

/// Self-test verifying xa_init_* -> rt_freeze_const_globals -> xa_top_* startup ordering on x86-64 and AArch64.
pub fn xal_st_init_freeze_top_order() -> Val {
    let x_rt = xal_build_obj("_runtime", None, true, xal_bytes_of(vec![195, 195]), vec![cons("_start", 0), cons("rt_freeze_const_globals", 1)], None, "", None, "", None, "", None, None, None);
    let x_u1 = xal_build_obj("u1", "xa_init_u1", None, xal_bytes_of(vec![195]), vec![cons("xa_init_u1", 0)], None, "", None, "", None, "", None, None, None);
    let x_u2 = xal_build_obj("u2", "xa_init_u2", None, xal_bytes_of(vec![195, 195]), vec![cons("xa_init_u2", 0), cons("xa_top_u2", 1)], None, "", None, "", None, "", None, None, None);
    let x_u3 = xal_build_obj("u3", "xa_init_u3", None, xal_bytes_of(vec![195, 195]), vec![cons("xa_init_u3", 0), cons("xa_top_u3", 1)], None, "", None, "", None, "", None, None, None);
    let a_ret = bytes_u32(3596551104);
    let a_ret2 = bytes_concat(vec![a_ret, a_ret]);
    let a_rt = xal_build_obj_arch("_runtime", None, true, a_ret2, vec![cons("_start", 0), cons("rt_freeze_const_globals", 4)], None, "", None, "", None, "", None, None, None, true);
    let a_u1 = xal_build_obj_arch("u1", "xa_init_u1", None, a_ret, vec![cons("xa_init_u1", 0)], None, "", None, "", None, "", None, None, None, true);
    let a_u2 = xal_build_obj_arch("u2", "xa_init_u2", None, a_ret2, vec![cons("xa_init_u2", 0), cons("xa_top_u2", 4)], None, "", None, "", None, "", None, None, None, true);
    let a_u3 = xal_build_obj_arch("u3", "xa_init_u3", None, a_ret2, vec![cons("xa_init_u3", 0), cons("xa_top_u3", 4)], None, "", None, "", None, "", None, None, None, true);
    let exp_full = vec!["xa_init_u1", "xa_init_u2", "xa_init_u3", "rt_freeze_const_globals", "xa_top_u2", "xa_top_u3"];
    let exp_notop = vec!["xa_init_u1"];
    let exp_nofreeze = vec!["xa_init_u2", "xa_top_u2"];
    let tx1 = xal_p1_layout_text(xal_idx_list(vec![x_rt, x_u1, x_u2, x_u3], 0, None), None, 134217728);
    let tx2 = xal_p1_layout_text(xal_idx_list(vec![x_rt, x_u1], 0, None), None, 134217728);
    let tx3 = xal_p1_layout_text(xal_idx_list(vec![x_u2], 0, None), None, 134217728);
    let ta1 = xal_p1_layout_text(xal_idx_list(vec![a_rt, a_u1, a_u2, a_u3], 0, None), true, 134217728);
    let ta2 = xal_p1_layout_text(xal_idx_list(vec![a_rt, a_u1], 0, None), true, 134217728);
    let ta3 = xal_p1_layout_text(xal_idx_list(vec![a_u2], 0, None), true, 134217728);
    if (al_truthy(al_at(tx1, 12)) || (!(al_at(tx1, 1) == exp_full))) {
        "x64 init/freeze/top ordering mismatch"
    } else if (al_truthy(al_at(tx2, 12)) || (!(al_at(tx2, 1) == exp_notop))) {
        "x64 no-top init list mismatch"
    } else if (al_truthy(al_at(tx3, 12)) || (!(al_at(tx3, 1) == exp_nofreeze))) {
        "x64 no-freeze init/top list mismatch"
    } else if (al_truthy(al_at(ta1, 12)) || (!(al_at(ta1, 1) == exp_full))) {
        "a64 init/freeze/top ordering mismatch"
    } else if (al_truthy(al_at(ta2, 12)) || (!(al_at(ta2, 1) == exp_notop))) {
        "a64 no-top init list mismatch"
    } else if (al_truthy(al_at(ta3, 12)) || (!(al_at(ta3, 1) == exp_nofreeze))) {
        "a64 no-freeze init/top list mismatch"
    } else {
        None
    }
}

/// Verify a linked ELF64's xa_exports_table + BTBL + barrier layout at file offset exp-off for one architecture.
pub fn xal_st_check_btbl_elf(elf: String, exp_off: i64, cva: i64, rt_va: i64, obj_bar_va: i64, tag: String) -> Val {
    let e0_cstr = xal_read_u64_at(elf, exp_off);
    let e0_clo = xal_read_u64_at(elf, al_wrap((exp_off + 8)));
    let e0_ar = xal_read_u64_at(elf, al_wrap((exp_off + 16)));
    let t0_q0 = xal_read_u64_at(elf, al_wrap((exp_off + 24)));
    let t0_q1 = xal_read_u64_at(elf, al_wrap((exp_off + 32)));
    let t0_q2 = xal_read_u64_at(elf, al_wrap((exp_off + 40)));
    let b0_q0 = xal_read_u64_at(elf, al_wrap((exp_off + 48)));
    let b0_q1 = xal_read_u64_at(elf, al_wrap((exp_off + 56)));
    let b0_q2 = xal_read_u64_at(elf, al_wrap((exp_off + 64)));
    let b1_cstr = xal_read_u64_at(elf, al_wrap((exp_off + 72)));
    let b1_clo = xal_read_u64_at(elf, al_wrap((exp_off + 80)));
    let b2_cstr = xal_read_u64_at(elf, al_wrap((exp_off + 96)));
    let b2_clo = xal_read_u64_at(elf, al_wrap((exp_off + 104)));
    let b3_cstr = xal_read_u64_at(elf, al_wrap((exp_off + 120)));
    let b3_clo = xal_read_u64_at(elf, al_wrap((exp_off + 128)));
    let b4_q0 = xal_read_u64_at(elf, al_wrap((exp_off + 144)));
    let b4_q1 = xal_read_u64_at(elf, al_wrap((exp_off + 152)));
    let b4_q2 = xal_read_u64_at(elf, al_wrap((exp_off + 160)));
    let end_q0 = xal_read_u64_at(elf, al_wrap((exp_off + 168)));
    let end_q1 = xal_read_u64_at(elf, al_wrap((exp_off + 176)));
    let end_q2 = xal_read_u64_at(elf, al_wrap((exp_off + 184)));
    if (!((e0_cstr == al_wrap((cva + 72))) && (e0_clo == cva) && (e0_ar == 1))) {
        concat(tag, ": public export entry mismatch")
    } else if (!((t0_q0 == 0) && (t0_q1 == 1112817986) && (t0_q2 == 0))) {
        concat(tag, ": BTBL sentinel terminator mismatch")
    } else if (!((b0_q0 == 1) && (b0_q1 == 0) && (b0_q2 == rt_va))) {
        concat(tag, ": runtime barrier entry mismatch")
    } else if (!((b1_cstr == al_wrap((cva + 72))) && (b1_clo == cva))) {
        concat(tag, ": BTBL public entry mismatch")
    } else if (!((b2_cstr == al_wrap((cva + 80))) && (b2_clo == al_wrap((cva + 24))))) {
        concat(tag, ": BTBL private def- entry mismatch")
    } else if (!((b3_cstr == al_wrap((cva + 80))) && (b3_clo == al_wrap((cva + 48))))) {
        concat(tag, ": BTBL lifted-lambda entry mismatch")
    } else if (!((b4_q0 == 1) && (b4_q1 == 0) && (b4_q2 == obj_bar_va))) {
        concat(tag, ": object non-user barrier entry mismatch")
    } else if (!((end_q0 == 0) && (end_q1 == 0) && (end_q2 == 0))) {
        concat(tag, ": BTBL trailing zero terminator mismatch")
    } else {
        None
    }
}

/// Verify M1/M2 short-closure (< 16B) guards across XAO1 parse, lazy xclo:* link, binary XAO7 EXPORT, and valid slow BTBL.
// !caps: (!fs !exec !actors !try)
pub fn xal_st_btbl_short_clo_guards(rx1: Vec<Val>) -> Val {
    let (_s1, es1) = xal_parse_xao1("XAO1 o_l_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:f 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF xclo:f 0\nCDATA_DEF o_l_xen_1 0\nEXPORT f xclo:f o_l_xen_1 0\nEND\n");
    let (_s2, es2) = xal_parse_xao1("XAO1 o_l_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:f 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF xclo:f 0\nCDATA_DEF o_l_xen_1 0\nBTBL xclo:f o_l_xen_1\nEND\n");
    let (_s3, es3) = xal_parse_xao1("XAO1 o_g_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:g 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6700000000000000\nCDATA_DEF glob_clo 0\nCDATA_DEF glob_str 0\nBTBL glob_clo glob_str\nEND\n");
    let (oa_short, eoa_s) = xal_parse_xao1("XAO1 o_a_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nCDATA_DEF xclo:short_f 0\nEND\n");
    let (ob_short, eob_s) = xal_parse_xao1("XAO1 o_b_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF o_b_xen_1 0\nBTBL xclo:short_f o_b_xen_1\nEND\n");
    let (oa_ok, eoa_ok) = xal_parse_xao1("XAO1 o_a_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 24\nCDATA_HEX 000000000000000000000000000000000000000000000000\nCDATA_DEF xclo:ext_f 0\nEND\n");
    let (ob_ok, eob_ok) = xal_parse_xao1("XAO1 o_b_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF o_b_xen_1 0\nBTBL xclo:ext_f o_b_xen_1\nEND\n");
    if es1.is_none() {
        "short local EXPORT closure (< 16B) was not rejected at parse time"
    } else if es2.is_none() {
        "short local BTBL xclo closure (< 16B) was not rejected at parse time"
    } else if es3.is_none() {
        "short local BTBL global closure (< 16B) was not rejected at parse time"
    } else if (al_truthy(eoa_s) || al_truthy(eob_s) || al_truthy(eoa_ok) || al_truthy(eob_ok)) {
        concat("cross-object BTBL fixture parse failed: ", if al_truthy(eoa_s) {
            eoa_s
        } else {
            (if al_truthy(eob_s) { eob_s } else { (if al_truthy(eoa_ok) { eoa_ok } else { eob_ok }) })
        })
    } else {
        let xshort_res = xa_try(
            (|| {
                xal_link_xao_objects(vec![rx1, oa_short, ob_short], "/dev/null", 65536, 1)
            })
        );
        let bad_exp_bin = bytes_concat(vec![bytes_u32(1), "f", bytes_u32(16), bytes_u32(0), bytes_u32(0)]);
        let ok_bt_bin = bytes_concat(vec![bytes_u32(0), bytes_u32(0)]);
        let ob_bin_base = map_put(map_put(map_put(xal_build_obj_full("o_x_", None, None, xal_bytes_of(vec![195]), None, None, "", None, "", None, xal_zeros(24), None, None, None, None, None, None), 14, bad_exp_bin), 23, ok_bt_bin), 24, 1);
        let bin_exp_res = xa_try(
            (|| {
                xal_link_xao_objects(vec![rx1, ob_bin_base], "/dev/null", 65536, 1)
            })
        );
        if (!(al_eq(al_at(xshort_res, 0), sym("err")))) {
            "cross-object 8B lazy xclo:* BTBL target was not rejected at link time"
        } else if (!(al_eq(al_at(bin_exp_res, 0), sym("err")))) {
            "binary XAO7 8B local EXPORT closure alongside BTBL was not rejected at link time"
        } else {
            let (td, td_err) = xal_mktemp_dir("xa_btbl_slow");
            if al_truthy(td_err) {
                td_err
            } else {
                let elf_p = xal_path_join(td, "slow_bt.elf");
                let (_st, sl_err) = xal_link_xao_objects(vec![rx1, oa_ok, ob_ok], elf_p, 65536, 1);
                xal_rm_temp_dir(td);
                if al_truthy(sl_err) {
                    concat("valid cross-object lazy xclo:* BTBL slow link failed: ", sl_err)
                } else {
                    None
                }
            }
        }
    }
}

/// Self-test verifying XAO7 BTBL + USER_TEXT_END round-trips, stale XAO6 rejection, and x86-64/AArch64 ELF64 BTBL layouts.
// !caps: (!fs !exec !actors !try)
pub fn xal_st_btbl_and_xao7() -> Val {
    let cdata_hex = xal_hex_encode(bytes_concat(vec![xal_zeros(72), "pub", xal_zeros(5), "prv", xal_zeros(5)]));
    let rt_x64_txt = "XAO1 _runtime\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUSER_TEXT_END 0\nEND\n";
    let o_x64_txt = bytes_concat(
        vec![
            "XAO1 o_bt_\nINIT init_bt\nTEXT_LEN 16\nTEXT_HEX c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3\n",
            "TEXT_DEF xfn:pub 0\nTEXT_DEF o_bt_xfn:prv 4\nTEXT_DEF o_bt_xlam_0 8\nTEXT_DEF init_bt 12\n",
            "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 88\nCDATA_HEX ",
            cdata_hex,
            "\n",
            "CDATA_DEF xclo:pub 0\nCDATA_DEF o_bt_xclo:prv 24\nCDATA_DEF o_bt_xclo_lam_f2_0 48\n",
            "CDATA_DEF o_bt_xen_1 72\nCDATA_DEF o_bt_xen_2 80\n",
            "EXPORT pub xclo:pub o_bt_xen_1 1\n",
            "BTBL xclo:pub o_bt_xen_1\nBTBL o_bt_xclo:prv o_bt_xen_2\nBTBL o_bt_xclo_lam_f2_0 o_bt_xen_2\n",
            "USER_TEXT_END 12\nEND\n"
        ]
    );
    let rt_a64_txt = "XAO1 _runtime\nARCH aarch64\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c0035fd6\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUSER_TEXT_END 0\nEND\n";
    let o_a64_txt = bytes_concat(
        vec![
            "XAO1 o_bt_\nARCH aarch64\nINIT init_bt\nTEXT_LEN 16\nTEXT_HEX c0035fd6c0035fd6c0035fd6c0035fd6\n",
            "TEXT_DEF xfn:pub 0\nTEXT_DEF o_bt_xfn:prv 4\nTEXT_DEF o_bt_xfn_lam_0 8\nTEXT_DEF init_bt 12\n",
            "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 88\nCDATA_HEX ",
            cdata_hex,
            "\n",
            "CDATA_DEF xclo:pub 0\nCDATA_DEF o_bt_xclo:prv 24\nCDATA_DEF o_bt_xclo_lam_f2_0 48\n",
            "CDATA_DEF o_bt_xen_1 72\nCDATA_DEF o_bt_xen_2 80\n",
            "EXPORT pub xclo:pub o_bt_xen_1 1\n",
            "BTBL xclo:pub o_bt_xen_1\nBTBL o_bt_xclo:prv o_bt_xen_2\nBTBL o_bt_xclo_lam_f2_0 o_bt_xen_2\n",
            "USER_TEXT_END 12\nEND\n"
        ]
    );
    let stale_xao6 = bytes_concat(vec!["XAO6", xal_zeros(88)]);
    let dec_stale = xa_try(
        (|| {
            xal_decode_xao2(stale_xao6)
        })
    );
    let trunc_bt = bytes_concat(vec!["XAO7", xal_zeros(80), bytes_u32(4), bytes_u32(4294967295), bytes_u32(0)]);
    let dec_trunc_bt = xa_try(
        (|| {
            xal_decode_xao2(trunc_bt)
        })
    );
    if (!(al_eq(al_at(dec_stale, 0), sym("err")))) {
        "stale XAO6 magic was not rejected by XAO7 decoder"
    } else if (!(al_eq(al_at(dec_trunc_bt, 0), sym("err")))) {
        "truncated XAO7 btbl section was not rejected by decoder"
    } else {
        let (_bad1, eb1) = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nUSER_TEXT_END 1\nUSER_TEXT_END 2\nEND\n");
        let (_bad2, eb2) = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nUSER_TEXT_END 8\nEND\n");
        let (_bad3, eb3) = xal_parse_xao1("XAO1 o_b_\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX c0035fd6\nUSER_TEXT_END 2\nEND\n");
        let (_bad4, eb4) = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 1\nTEXT_HEX c3\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nBTBL @cdata+999 @cdata+0\nEND\n");
        let (_bad5, eb5) = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 1\nTEXT_HEX c3\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nEXPORT f @cdata+4 @cdata+0 0\nEND\n");
        if eb1.is_none() {
            "duplicate USER_TEXT_END was not rejected"
        } else if eb2.is_none() {
            "out-of-bounds USER_TEXT_END was not rejected"
        } else if eb3.is_none() {
            "unaligned AArch64 USER_TEXT_END was not rejected"
        } else if eb4.is_none() {
            "out-of-bounds BTBL @cdata offset was not rejected"
        } else if (eb5.is_none() || (string_find(eb5, "EXPORT @cdata offset out of range", 0) < 0)) {
            "out-of-bounds EXPORT @cdata offset was not rejected"
        } else {
            let (rx1, er1) = xal_parse_xao1(rt_x64_txt);
            let (ox1, eo1) = xal_parse_xao1(o_x64_txt);
            let (ra1, era1) = xal_parse_xao1(rt_a64_txt);
            let (oa1, eoa1) = xal_parse_xao1(o_a64_txt);
            if (al_truthy(er1) || al_truthy(eo1) || al_truthy(era1) || al_truthy(eoa1)) {
                concat("btbl XAO1 parse failed: ", if al_truthy(er1) {
                    er1
                } else {
                    (if al_truthy(eo1) { eo1 } else { (if al_truthy(era1) { era1 } else { eoa1 }) })
                })
            } else {
                let gerr = xal_st_btbl_short_clo_guards(rx1);
                if al_truthy(gerr) {
                    gerr
                } else {
                    let ex1 = xal_encode_xao2(ox1);
                    let ea1 = xal_encode_xao2(oa1);
                    let (dx1, edx1) = xal_decode_xao2(ex1);
                    let (da1, eda1) = xal_decode_xao2(ea1);
                    if (al_truthy(edx1) || al_truthy(eda1)) {
                        concat("btbl XAO7 decode failed: ", (if al_truthy(edx1) { edx1 } else { eda1 }))
                    } else if ((!(al_truthy(string_eq_at(ex1, 0, "XAO7")))) || (!(al_truthy(string_eq_at(ea1, 0, "XAO7"))))) {
                        "XAO7 magic missing from encoded object"
                    } else if ((!(dx1.len() == 25)) || (!(al_at(dx1, 24) == 12)) || ((al_at(dx1, 23)).len() == 0)) {
                        "x86-64 XAO7 BTBL/USER_TEXT_END decode mismatch"
                    } else if ((!(da1.len() == 25)) || (!(al_at(da1, 24) == 12)) || ((al_at(da1, 23)).len() == 0)) {
                        "a64 XAO7 BTBL/USER_TEXT_END decode mismatch"
                    } else {
                        let sx1 = xal_serialize_xao1(dx1);
                        let sa1 = xal_serialize_xao1(da1);
                        if ((string_find(sx1, "BTBL @cdata+24 @cdata+80\n", 0) < 0) ||
                            (string_find(sx1, "USER_TEXT_END 12\n", 0) < 0) ||
                            (string_find(sa1, "BTBL @cdata+48 @cdata+80\n", 0) < 0) ||
                            (string_find(sa1, "USER_TEXT_END 12\n", 0) < 0)) {
                            "XAO1 serializer missing BTBL or USER_TEXT_END lines"
                        } else {
                            let (rx2, _er2) = xal_parse_xao1(xal_serialize_xao1(rx1));
                            let (ox2, eo2) = xal_parse_xao1(sx1);
                            let (ra2, _era2) = xal_parse_xao1(xal_serialize_xao1(ra1));
                            let (oa2, eoa2) = xal_parse_xao1(sa1);
                            if (al_truthy(eo2) || al_truthy(eoa2)) {
                                concat("btbl XAO1 round-trip parse failed: ", (if al_truthy(eo2) { eo2 } else { eoa2 }))
                            } else {
                                let (td, td_err) = xal_mktemp_dir("xa_btbl_test");
                                if al_truthy(td_err) {
                                    td_err
                                } else {
                                    let elf_x64 = xal_path_join(td, "bt_x64.elf");
                                    let elf_a64 = xal_path_join(td, "bt_a64.elf");
                                    let (_s1, l1) = xal_link_xao_objects(vec![rx2, ox2], elf_x64, 65536, 1);
                                    let (_s2, l2) = xal_link_xao_objects(vec![ra2, oa2], elf_a64, 65536, 1);
                                    if (al_truthy(l1) || al_truthy(l2)) {
                                        xal_rm_temp_dir(td);
                                        concat("btbl link failed: ", (if al_truthy(l1) { l1 } else { l2 }))
                                    } else {
                                        let bx = read_file(elf_x64);
                                        let ba = read_file(elf_a64);
                                        xal_rm_temp_dir(td);
                                        let cx = xal_st_check_btbl_elf(bx, 4184, 4198400, 4194480, 4194508, "x86-64 btbl");
                                        if al_truthy(cx) {
                                            cx
                                        } else {
                                            xal_st_check_btbl_elf(ba, 65624, 4259840, 4194480, 4194508, "a64 btbl")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// A nonzero .text slice bias must not change branch PCs or local target bases on either architecture.
pub fn xal_st_reloc_slice_bias() -> Val {
    let tb = xal_zeros(16);
    let base = 4194304;
    let bvas = vec![base, 0, 0, 0];
    let vas = bytes_u64(al_wrap((base + 32)));
    let tr = bytes_concat(vec![bytes_u32(0), bytes_u32(0), bytes_u32(8), bytes_u32(2147483648)]);
    let x64 = xal_patch_job_text(tb, tr, 0, 16, 0, bvas, vas, None, "bias");
    let a64_cfg = vec![None, 134217728];
    let a64 = xal_patch_job_text(tb, tr, 0, 16, 0, bvas, vas, a64_cfg, "bias");
    let xb = xal_patch_job_text((&tb[8..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&tr[8..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 8, 8, bvas, vas, None, "bias");
    let ab = xal_patch_job_text((&tb[8..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&tr[8..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 8, 8, bvas, vas, a64_cfg, "bias");
    let xo = xal_patch_job_text((&tb[8..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&tr[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 8, 8, bvas, vas, None, "bias");
    let ao = xal_patch_job_text((&tb[8..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&tr[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 8, 8, bvas, vas, a64_cfg, "bias");
    if (al_truthy(al_at(x64, 1)) ||
        al_truthy(al_at(a64, 1)) ||
        al_truthy(al_at(xb, 1)) ||
        al_truthy(al_at(ab, 1))) {
        "Relocation slice patch failed"
    } else if (!(al_at(xb, 0) == (&(al_at(x64, 0))[8..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) {
        "x86-64 relocation slice changed PC displacement"
    } else if (!(al_at(ab, 0) == (&(al_at(a64, 0))[8..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) {
        "AArch64 relocation slice changed PC displacement"
    } else if (!(al_truthy(al_at(xo, 1)) && al_truthy(al_at(ao, 1)))) {
        "Relocation before the slice was not rejected"
    } else {
        None
    }
}

/// Check local BTBL boundary offsets and both orders of mixed local/external fields.
pub fn xal_st_btbl_framing() -> Val {
    let clo = bytes_u32(0);
    let name = bytes_u32(15);
    let ext = concat(bytes_u32(4294967295), bytes_u32(1), "n");
    let local = concat(clo, name);
    let ext_first = concat(ext, name, local);
    let ext_last = concat(local, clo, ext);
    if (!(al_truthy(xal_validate_btbl_bin(local, 0, 8, 16)))) {
        "Local BTBL boundary offsets were rejected"
    } else if (al_truthy(xal_validate_btbl_bin(local, 0, 8, 15)) ||
        al_truthy(xal_validate_btbl_bin(concat(clo, bytes_u32(16)), 0, 8, 16)) ||
        al_truthy(xal_validate_btbl_bin(local, 0, 7, 16))) {
        "Invalid local BTBL framing or offset was accepted"
    } else if (!(al_truthy(xal_validate_btbl_bin(ext_first, 0, ext_first.len(), 16)) &&
        al_truthy(xal_validate_btbl_bin(ext_last, 0, ext_last.len(), 16)))) {
        "Mixed local/external BTBL framing was rejected"
    } else if al_truthy(xal_validate_btbl_bin(ext_last, 0, al_wrap((ext_last.len() - 1)), 16)) {
        "Truncated external BTBL field was accepted"
    } else {
        None
    }
}

/// Run all AArch64, init-freeze-top, and XAO7/BTBL linker self-test suites in sequence.
// !caps: (!fs !exec !actors !try)
pub fn xal_st_a64_tests() -> Val {
    let e0 = al_or(
        xal_st_reloc_slice_bias(),
        || al_or(xal_st_btbl_framing(), || xal_st_init_freeze_top_order())
    );
    let e1 = (if al_truthy(e0) { e0 } else { xal_st_a64_xao6_and_parse() });
    let e2 = (if al_truthy(e1) { e1 } else { xal_st_a64_link_and_relocs() });
    let e3 = (if al_truthy(e2) { e2 } else { xal_st_a64_veneer_and_guards() });
    let e4 = (if al_truthy(e3) { e3 } else { xal_st_a64_fwd_veneer_and_guards() });
    if al_truthy(e4) {
        e4
    } else {
        xal_st_btbl_and_xao7()
    }
}

/// Write fixture units and return a manifest in source order.
// !caps: (!io !fs)
pub fn xal_st_xif_write_units(td: String, sources: XalStrList, i: i64, paths: XalStrList) -> XalStrList {
    if sources.is_none() {
        reverse(paths)
    } else {
        let path = xal_path_join(td, concat("unit-", i.to_string(), ".aln"));
        let _w = bytes_write_file(head(sources), path, 384);
        xal_st_xif_write_units(td, tail(sources), al_wrap((i + 1)), cons(concat(path, "\n"), paths))
    }
}

/// Run one manifest through each target and check the value `main` prints or the specific build error. An
/// aarch64-linux binary runs under `qemu`; with `qemu` "" it is only built (the caller reports the run as [SKIP]).
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_xif_backends(td: String, comp: String, man: String, targets: XalStrList, want: String, bad: bool, qemu: String) -> Val {
    if targets.is_none() {
        None
    } else {
        let target = head(targets);
        let a64 = (target == "aarch64-linux");
        let out = xal_path_join(td, concat(target, ".elf"));
        let cache = xal_path_join(td, concat("cache-", target));
        let (_stats, err) = xal_build_manifest_target(man, out, comp, cache, cons(0, 180224), target);
        let problem = (if al_truthy(bad) { if (al_truthy(err) && (string_find(err, want, 0) >= 0)) {
            None
        } else {
            concat("expected ", want, ", got ", (if al_truthy(err) { err } else { "success" }))
        } } else { (if al_truthy(err) { err } else { (if (al_truthy(a64) && (qemu == "")) { None } else { {
            let r = sys_exec(
                (if al_truthy(a64) { vec![qemu, out, "--call", "main"] } else { vec![out, "--call", "main"] }),
                ""
            );
            if ((head(r) == 0) && (head(tail(r)) == concat(want, "\n"))) {
                None
            } else {
                concat("expected ", want, ", got ", head(tail(r)), nth(2, r))
            }
        } }) }) });
        if al_truthy(problem) {
            concat(target, ": ", problem)
        } else {
            xal_st_xif_backends(td, comp, man, tail(targets), want, bad, qemu)
        }
    }
}

/// Exercise the real XIF1/XAO7 stages in an isolated manifest and cache on `targets` (AArch64 runs under `qemu`).
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_xif_build_on(comp: String, label: String, sources: XalStrList, want: String, bad: bool, targets: XalStrList, qemu: String) -> Val {
    let (td, temp_err) = xal_mktemp_dir("xa_xif_test");
    if al_truthy(temp_err) {
        temp_err
    } else {
        let man = xal_path_join(td, "test.manifest");
        let paths = xal_st_xif_write_units(td, sources, 0, None);
        let _w = bytes_write_file(bytes_concat(paths), man, 384);
        let problem = xal_st_xif_backends(td, comp, man, targets, want, bad, qemu);
        xal_rm_temp_dir(td);
        if al_truthy(problem) {
            concat(label, ": ", problem)
        } else {
            None
        }
    }
}

/// Exercise the real XIF1/XAO7 stages in an isolated manifest and cache on x86-64 AIR.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_xif_build(comp: String, label: String, sources: XalStrList, want: String, bad: bool) -> Val {
    xal_st_xif_build_on(comp, label, sources, want, bad, vec!["x86_64-linux"], "")
}

/// First executable regular file `nm` in `dirs` (the system bin dirs `sys-exec` resolves bare names in), or "".
// !caps: !fs-ro
pub fn xal_st_which_in(nm: String, dirs: XalStrList) -> String {
    if dirs.is_none() {
        ""
    } else {
        let p = concat(head(dirs), "/", nm);
        let st = sys_stat(p);
        if (al_truthy(st) && (!(al_truthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0))) {
            p
        } else {
            xal_st_which_in(nm, tail(dirs))
        }
    }
}

/// Probe `$HOME/.local/bin/<nm>` for an optional tool only when it and that directory are owned by the user and not
/// group- (unless the user's own group) or world-writable; "" otherwise.
// !caps: !exec
pub fn xal_st_which_local(nm: String) -> String {
    let sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac";
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", nm], "");
    if (head(ex) == 0) {
        head(tail(ex))
    } else {
        ""
    }
}

/// Absolute path of optional tool `nm` in the system bin dirs, else a safe `$HOME/.local/bin` entry; "" when absent.
// !caps: (!fs-ro !exec)
pub fn xal_st_which(nm: String) -> String {
    let p = xal_st_which_in(nm, vec!["/usr/bin", "/bin", "/usr/local/bin"]);
    if (p == "") {
        xal_st_which_local(nm)
    } else {
        p
    }
}

/// Locate qemu-aarch64 (else qemu-aarch64-static) to run the AArch64 XIF self-test binaries; "" when absent.
// !caps: (!fs-ro !exec)
pub fn xal_st_find_qemu() -> String {
    let q = xal_st_which("qemu-aarch64");
    if (q == "") {
        xal_st_which("qemu-aarch64-static")
    } else {
        q
    }
}

/// Cover provisional fields, late Wave-2 activation, reserved twin defs/structs/ADTs/macros, and module flattening.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_xif_resolution(comp: String) -> Val {
    al_or(
        xal_st_xif_build(comp, "cross-unit fields", vec![
            "(type (Id a) a) (struct (Box a) (val a)) (data (Opt a) None (Some (val a)))",
            "(struct Pt (x (Id f64))) (struct Hold (b (Box i64))) (data Wrap (W (x (Opt i64))) Empty)\n         (def mk () (list (pt-x (make-pt 1.5)) (box-val (hold-b (make-hold (make-box 42))))))\n         (def wrap () -> Wrap (W (Some 24)))",
            "(def main () (list (mk) (match (wrap) ((W (Some n)) n) (_ 0))))"
        ], "((1.5 42) 24)", None),
        || al_or(
            xal_st_xif_build(comp, "undefined generic field", vec!["(struct Hold (b (Missing i64)))", "(def main () 42)"], "unknown parameterized type missing", true),
            || al_or(
                xal_st_xif_build(comp, "wrong sibling type arity", vec!["(struct (Box a) (val a))", "(struct Hold (b (Box i64 str))) (def main () 42)"], "Type box expects 1 type argument, got 2", true),
                || al_or(
                    xal_st_xif_build(comp, "caller-owned Wave-2 alias", vec![
                        "(def get-k ((m MyMap)) -> i64 (map-get-or m \"k\" 0))",
                        "(type MyMap (map str i64)) (def dyn-list () -> any (list 42))\n         (def take-str ((s str)) -> i64 (string-length s))\n         (def main () -> i64\n           (let ((xs (dyn-list)) (n (get-k (map \"k\" 7))))\n             (+ n (if (and (pairp xs) (stringp (car xs))) (take-str (car xs)) 0))))"
                    ], "7", None),
                    || al_or(
                        xal_st_xif_build(comp, "reserved parser twin", vec!["(def xa-std-parse-lisp-try (s) nil)", "(def main () 42)"], "Reserved internal name: xa-std-parse-lisp-try", true),
                        || al_or(
                            xal_st_xif_build(comp, "reserved parser twin via data", vec![
                                "(data Fake (xa-std-parse-lisp-try (x any)))",
                                "(def main () !try (xa-std-parse-lisp-try \"(+ 1 2)\"))"
                            ], "Reserved internal name: xa-std-parse-lisp-try", true),
                            || al_or(
                                xal_st_xif_build(comp, "reserved pvec len via data", vec!["(data Fake (xa-pvec-len (x any)))", "(def main () (xa-pvec-len (pvec-empty)))"], "Reserved internal name: xa-pvec-len", true),
                                || al_or(
                                    xal_st_xif_build(comp, "reserved pvec pred via struct", vec!["(struct xa-pvec-ok (v i64))", "(def main () (xa-pvec-ok-p (pvec-empty)))"], "Reserved internal name: xa-pvec-ok-p", true),
                                    || al_or(
                                        xal_st_xif_build(comp, "reserved pvec acc via struct", vec!["(struct xa-pvec (len i64) (ref i64))", "(def main () (xa-pvec-len (pvec-empty)))"], "Reserved internal name: xa-pvec-len", true),
                                        || al_or(
                                            xal_st_xif_build(comp, "reserved parser acc via struct", vec!["(struct xa-std-parse-lisp (try i64))", "(def main () (xa-std-parse-lisp-try \"(+ 1 2)\"))"], "Reserved internal name: xa-std-parse-lisp-try", true),
                                            || al_or(
                                                xal_st_xif_build(comp, "reserved pvec len via defmacro", vec!["(defmacro xa-pvec-len (x) 999)", "(def main () (xa-pvec-len (pvec-empty)))"], "reserved name", true),
                                                || al_or(
                                                    xal_st_xif_build(comp, "cross-unit macro with mixed-case head", vec!["(DeFmAcRo inc1 (x) `(+ ,x 1))", "(def main () (inc1 41))"], "42", None),
                                                    || al_or(
                                                        xal_st_xif_build(comp, "cross-unit macro with escaped head", vec!["(|def\\macro| inc1 (x) `(+ ,x 1))", "(def main () (inc1 41))"], "42", None),
                                                        || al_or(
                                                            xal_st_xif_build(comp, "module field and macro prelude", vec![
                                                                "(type Real f64)",
                                                                "(module gm (export Wrap make-wrap wrap-x) (struct Wrap (x Real)))",
                                                                "(defmacro real-value () 3.5) (def main () (gm/wrap-x (gm/make-wrap (real-value))))"
                                                            ], "3.5", None),
                                                            || al_or(
                                                                xal_st_xif_build(comp, "module field with outer type and sibling import", vec![
                                                                    "(type Real f64)",
                                                                    "(module a (export wrap-real) (def wrap-real () 99))\n         (module b (export Wrap make-wrap wrap-x call-a) (import a) (struct Wrap (x Real)) (def call-a () (wrap-real)))",
                                                                    "(def main () (list (b/wrap-x (b/make-wrap 2.5)) (b/call-a)))"
                                                                ], "(2.5 99)", None),
                                                                || al_or(
                                                                    xal_st_xif_build(comp, "genuine 2-field module import collision still rejected", vec![
                                                                        "(module a (export wrap-real) (def wrap-real () 99))\n         (module b (export Wrap make-wrap wrap-x call-a) (import a) (struct Wrap (x real)) (def call-a () (wrap-real)))",
                                                                        "(def main () (list (b/wrap-x (b/make-wrap 2.5 1)) (b/call-a)))"
                                                                    ], "conflicts with local definition in b", true),
                                                                    || al_or(
                                                                        xal_st_xif_build(comp, "cross-unit effect-poly direct effectful fn arg", vec![
                                                                            "(module mh (export apply1) (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x)))",
                                                                            "(module mio (export bump-io) (def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1)))",
                                                                            "(def main () -> i64 !io (mh/apply1 mio/bump-io 41))"
                                                                        ], "42", None),
                                                                        || al_or(
                                                                            xal_st_xif_build(comp, "cross-unit effect-poly missing caller cap rejected", vec![
                                                                                "(module mh (export apply1) (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x)))",
                                                                                "(module mio (export bump-io) (def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1)))",
                                                                                "(def main () -> i64 (mh/apply1 mio/bump-io 41))"
                                                                            ], "requires !io", true),
                                                                            || al_or(
                                                                                xal_st_xif_build(comp, "untyped cross-unit multiple values", vec![
                                                                                    "(def two () (values 1 2)) (def three (x) (if (> x 0) (values x (+ x 1) (+ x 2)) (values 0 0 0)))\n         (def spin-a (n) (if (= n 0) 'done (spin-b (- n 1))))",
                                                                                    "(def fwd () (two)) (def spin-b (n) (spin-a n))",
                                                                                    "(def main () (list (bind (x y) (two) (list x y)) (bind (x y) (fwd) (list x y)) (bind (a b c) (three 5) (list a b c))\n           (spin-a 1000000)))"
                                                                                ], "((1 2) (1 2) (5 6 7) done)", None),
                                                                                || xal_st_xif_build(comp, "cross-unit &rest packing (bare and typed, direct and apply)", vec![
                                                                                    "(def g (a &rest xs) (list a xs))\n         (def u1-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs)))",
                                                                                    "(def fwd (q) (g q 20 30))",
                                                                                    "(def main () (list (g 10 20) (u1-sum 10 1 2 3) (fwd 10) (apply g 10 (list 1 2)) (g 10)))"
                                                                                ], "((10 (20)) 13 (10 (20 30)) (10 (1 2)) (10 nil))", None)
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

/// Wave-T9C across real units: a unit declaring `(trait ...)` and `(impl ...)` publishes `__xa_trait_meta` and
/// `__xa_impl_meta` in its XIF1 interface, so a sibling that declares neither resolves trait-method calls and
/// constrained generics against it and links and runs; whole-program impl coherence rejects one `(trait, type)`
/// implemented by two units, while the same trait implemented for two types stays legal.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_xif_t9c_cross_unit(comp: String) -> Val {
    let trait_u = "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n";
    let impl_i64 = "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n";
    let impl_str = "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n";
    al_or(
        xal_st_xif_build(comp, "cross-unit trait call and constrained generic", vec![
            concat(trait_u, impl_i64),
            concat("(def (mx (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n", "(def main () -> (list i64) (list (cmp 9 2) (mx 3 8)))\n")
        ], "(7 8)", None),
        || al_or(
            xal_st_xif_build(comp, "cross-unit effect-polymorphic constrained generic", vec![
                concat(trait_u, impl_i64),
                concat("(def (mx (a Ord) !e) ((x a) (y a)) -> a !e (if (> (cmp x y) 0) x y))\n", "(def main () -> i64 (mx 7 3))\n")
            ], "7", None),
            || al_or(
                xal_st_xif_build(comp, "one trait implemented for two types across units", vec![
                    trait_u,
                    impl_i64,
                    impl_str,
                    "(def main () -> (list i64) (list (cmp 9 2) (cmp \"abc\" \"d\")))\n"
                ], "(7 2)", None),
                || xal_st_xif_build(comp, "duplicate cross-unit impl rejected", vec![
                    trait_u,
                    "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 111))\n",
                    "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 999))\n",
                    "(def main () -> i64 (cmp 1 2))\n"
                ], "duplicate impl of trait", true)
            )
        )
    )
}

/// Whole-program ADT tag bases across units on x86-64 AIR and aarch64-linux (run under `qemu`, built only when ""):
/// taa/tguh share hash slot 23117, tab/tgui slot 23118 and tac slot 23119, so later units' isolated bases are pinned to
/// the whole-program ones and sibling metas must carry the pinned bases when a pinned unit is refined or compiled.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_xif_adt_bases(comp: String, qemu: String) -> Val {
    let tgts = vec!["x86_64-linux", "aarch64-linux"];
    al_or(
        xal_st_xif_build_on(comp, "whole-program ADT tag bases across colliding units", vec![
            "(data Taa (A1) (A2 (x i64)))",
            "(data Tguh (G1) (G2 (y i64))) (def mk-g2 (n) (G2 n)) (def tg (v) (match v ((G1) 'g1) ((G2 y) (list 'g2 y)) (_ 'other)))",
            "(def ta (v) (match v ((A1) 'a1) ((A2 x) (list 'a2 x)) (_ 'other))) (data Tab (B1) (B2 (z i64)))",
            "(def main () (list (A2 1) (mk-g2 2) (B2 3) (ta (mk-g2 4)) (tg (A2 5)) (tg (B2 6)) (taa-p (mk-g2 7)) (tab-p (B2 8))))"
        ], "(#(1480489 1) #(1480553 2) #(1480617 3) other other other nil t)", None, tgts, qemu),
        || al_or(
            xal_st_xif_build_on(comp, "pinned ADT field naming a sibling isolated at its pinned base", vec![
                "(data Taa (A1) (A2 (x i64)))",
                "(data Tguh (G1) (G2 (b Tab))) (def tg (v) (match v ((G1) 'g1) ((G2 b) (list 'g2 (tab-p b))) (_ 'other)))",
                "(data Tab (B1) (B2 (z i64)))",
                "(def main () (list (A2 1) (G2 (B2 2)) (B2 3) (tg (G2 (B1))) (tg (B2 4)) (taa-p (G1)) (tguh-p (B1)) (tab-p (G2 (B1)))\n             (match (G2 (B2 5)) ((G2 (B2 z)) z) (_ 0))))"
            ], "(#(1480489 1) #(1480553 #(1480617 2)) #(1480617 3) (g2 t) other nil nil nil 5)", None, tgts, qemu),
            || al_or(
                xal_st_xif_build_on(comp, "pinned ADT field naming a generic sibling", vec![
                    "(data Taa (A1) (A2 (x i64)))",
                    "(data Tguh (G1) (G2 (b (Tab i64)))) (def tg ((v Tguh)) (match v ((G1) 'g1) ((G2 (B2 z)) (list 'g2 z)) ((G2 b) (list 'g2b (tab-p b)))))",
                    "(data (Tab a) (B1) (B2 (z a)))",
                    "(def main () (list (G2 (B2 2)) (B2 3) (tg (G2 (B2 4))) (tg (G2 (B1))) (tg (G1)) (tab-p (G1)) (tguh-p (B1)) (taa-p (G1))))"
                ], "(#(1480553 #(1480617 2)) #(1480617 3) (g2 4) (g2b t) g1 nil nil nil)", None, tgts, qemu),
                || al_or(
                    xal_st_xif_build_on(comp, "pinned ADT fields naming two siblings isolated at one base", vec![
                        "(data Taa (A1) (A2 (x i64)))",
                        "(data Tguh (G1) (G2 (y i64)))",
                        "(data Tab (B1 (a Taa) (g Tguh)) (B2)) (def tb (v) (match v ((B1 a g) (list (taa-p a) (tguh-p g) (tguh-p a))) ((B2) 'b2) (_ 'other)))",
                        "(def main () (list (A2 1) (G2 2) (B1 (A1) (G2 3)) (tb (B1 (A2 4) (G1))) (tb (G2 5)) (tb (B2)) (taa-p (G1)) (tguh-p (A1))\n             (match (B1 (A2 6) (G2 7)) ((B1 (A2 x) (G2 y)) (list x y)) (_ 0))))"
                    ], "(#(1480489 1) #(1480553 2) #(1480616 #(1480488) #(1480553 3)) (t t nil) other b2 nil nil (6 7))", None, tgts, qemu),
                    || xal_st_xif_build_on(comp, "mutual and chained colliding ADTs across units", vec![
                        "(data Taa (A1) (A2 (i Tgui)))",
                        "(data Tguh (G1) (G2 (b Tab))) (def tg (v) (match v ((G1) 'g1) ((G2 b) (list 'g2 (tab-p b))) (_ 'other)))",
                        "(data Tab (B1) (B2 (g Tguh)) (B3 (c Tac)))\n           (def tb (v) (match v ((B1) 'b1) ((B2 g) (list 'b2 (tguh-p g))) ((B3 c) (list 'b3 (tac-p c))) (_ 'other)))",
                        "(data Tac (C1 (a Taa)) (C2))",
                        "(data Tgui (I1) (I2 (c Tac))) (def ti (v) (match v ((I1) 'i1) ((I2 c) (list 'i2 (tac-p c))) (_ 'other)))",
                        "(def main () (list (A2 (I2 (C2))) (G2 (B2 (G1))) (B3 (C1 (A1))) (I1) (tg (B1)) (tg (G2 (B3 (C2)))) (tb (G2 (B1)))\n             (tb (B2 (G1))) (tb (B3 (C2))) (ti (C2)) (ti (I2 (C1 (A1)))) (taa-p (I1)) (tab-p (G1)) (tac-p (I1)) (tgui-p (B1))\n             (match (A2 (I2 (C1 (A2 (I1))))) ((A2 (I2 (C1 (A2 (I1))))) 'deep) (_ 'flat))))"
                    ], "(#(1480489 #(1480745 #(1480681))) #(1480553 #(1480617 #(1480552))) #(1480618 #(1480680 #(1480488))) #(1480744) other (g2 t) other (b2 t) (b3 t) other (i2 t) nil nil nil nil deep)", None, tgts, qemu)
                )
            )
        )
    )
}

/// Reject malformed/wraparound XAO1 directives, invalid XAO7 headers, malformed XIF1 meta/sig/trigger lines, and non-converging refinement.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_r16_malformed() -> Val {
    let (_o1, e1) = xal_parse_xao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 -1 foo\nEND\n");
    let (_o2, e2) = xal_parse_xao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 4294967296 foo\nEND\n");
    let (_o3, e3) = xal_parse_xao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 -4294967296 foo\nEND\n");
    let (_o4, e4) = xal_parse_xao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 2 foo\nEND\n");
    let (_o5, e5) = xal_parse_xao1("XAO1 o1_\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nCDATA_REL64 4294967296 foo\nEND\n");
    let (_o6, e6) = xal_parse_xao1("XAO1 o1_\nXAO1 o2_\nEND\n");
    let (_o7, e7) = xal_parse_xao1("XAO1 o1_\nARCH aarch64\nTEXT_LEN 8\nTEXT_HEX 1f2003d51f2003d5\nTEXT_REL_A64_ABS64 1 foo\nEND\n");
    let (_o8, e8) = xal_parse_xao1("XAO1 o1_\nCDATA_LEN 32\nCDATA_HEX 0000000000000000000000000000000000000000000000000000000000000000\nEXPORT f @cdata+0 @cdata+16 -1\nEND\n");
    let (_x1, ex1) = xal_decode_xao2_safe(concat("XAO7", xal_zeros(88)));
    let (_x2, ex2) = xal_decode_xao2_safe(bytes_concat(vec!["XAO7", bytes_u32(32), bytes_u32(3), xal_zeros(80), "o1_"]));
    let (_x3, ex3) = xal_decode_xao2_safe(bytes_concat(vec!["XAO7", bytes_u32(16), bytes_u32(3), bytes_u32(0), bytes_u32(5), xal_zeros(72), "o1_12345"]));
    let (_i1, ei1) = xal_xif_parse("XIF1\nM (__xa_struct_meta)\n");
    let (_i2, ei2) = xal_xif_parse("XIF1\nM (__xa_data_meta)\n");
    let (_i3, ei3) = xal_xif_parse("XIF1\nM (__xa_mod_meta \"m\" (123) () () ())\n");
    let (_i4, ei4) = xal_xif_parse("XIF1\nS f 1 (def f (x . y) nil)\n");
    let (_i5, ei5) = xal_xif_parse("XIF1\nS f 99 (def f (x) nil)\n");
    let (_i6, ei6) = xal_xif_parse("XIF1\nT a\nT b\n");
    let (_i7, ei7) = xal_xif_parse("XIF1\nM (__xa_data_base \"m0/s\")\n");
    let (_i8, ei8) = xal_xif_parse("XIF1\nM (__xa_data_base \"m0/s\" 1001)\n");
    let (_i9, ei9) = xal_xif_parse("XIF1\nM (__xa_data_base \"\" 1000)\n");
    let (_fp, efp) = xal_xif_refine_fp(4, 4, HashMap::new(), HashMap::new(), vec![], None, None, None, None, None, "", "", "", "", None, HashMap::new(), 1);
    if (al_truthy(e1) &&
        al_truthy(e2) &&
        al_truthy(e3) &&
        al_truthy(e4) &&
        al_truthy(e5) &&
        al_truthy(e6) &&
        al_truthy(e7) &&
        al_truthy(e8) &&
        al_truthy(ex1) &&
        al_truthy(ex2) &&
        al_truthy(ex3) &&
        al_truthy(ei1) &&
        al_truthy(ei2) &&
        al_truthy(ei3) &&
        al_truthy(ei4) &&
        al_truthy(ei5) &&
        al_truthy(ei6) &&
        al_truthy(ei7) &&
        al_truthy(ei8) &&
        al_truthy(ei9) &&
        al_truthy(efp) &&
        (string_find(efp, "did not converge", 0) >= 0)) {
        None
    } else {
        "malformed XAO1/XAO7/XIF1/refine-cap check unexpectedly succeeded"
    }
}

/// Build the `m0..m<hops-1>` module-alias chain units followed by `mw` (`(struct W (x T<hops-1>))`) and `main-src`.
pub fn xal_st_r18_alias_chain_loop(i: i64, hops: i64, main_src: String, acc: XalStrList) -> XalStrList {
    if (i >= hops) {
        let last_i = (al_wrap((hops - 1))).to_string();
        let mw = bytes_concat(vec!["(module mw (export W make-w w-x w-p) (import m", last_i, ") (struct W (x T", last_i, ")))"]);
        reverse(cons(main_src, cons(mw, acc)))
    } else {
        let si = i.to_string();
        let u = if (i == 0) {
            "(module m0 (export T0) (type T0 f64))"
        } else {
            {
                let sp = (al_wrap((i - 1))).to_string();
                bytes_concat(vec!["(module m", si, " (export T", si, ") (import m", sp, ") (type T", si, " T", sp, "))"])
            }
        };
        xal_st_r18_alias_chain_loop(al_wrap((i + 1)), hops, main_src, cons(u, acc))
    }
}

/// Construct a multi-unit manifest with a `hops`-long cross-unit module alias chain feeding `(struct W (x T<hops-1>))`.
pub fn xal_st_r18_alias_chain(hops: i64, main_src: String) -> XalStrList {
    xal_st_r18_alias_chain_loop(0, hops, main_src, None)
}

/// Round-16/18 cross-unit XAO/XIF1 self-tests on x86-64 AIR and aarch64-linux: cross-unit module imports (diamond, cyclic,
/// 3/9/12-hop alias chains, ADT match, defmacro), duplicate module rejection, module privacy + opaque types + colliding
/// private ADT tag-base allocation, and concrete effect-annotated fn params + funcall/apply eta-wrapping.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_r16_xao_checks(comp: String, qemu: String) -> Val {
    let tgts = vec!["x86_64-linux", "aarch64-linux"];
    let priv_u0 = "(module m0 (export leak leak2) (data Secret S1 S2) (def leak () -> any (S2)) (def leak2 () -> any (S1))) (import m0) (def get-leak () (leak)) (def get-leak2 () (leak2))";
    let priv_u0_ar = "(module m0 (export leak leak2) (data Secret (S1 (a i64) (b i64)) (S2 (c i64))) (def leak () -> any (S2 99)) (def leak2 () -> any (S1 1 2))) (import m0) (def get-leak () (leak)) (def get-leak2 () (leak2))";
    let nire_u1 = "(data Nire Red Green)";
    let cls_u2 = "(def classify (c) (match c (Red 'red) (Green 'green) (_ 'other))) (def main () (list (classify (get-leak)) (classify (get-leak2)) (green-p (get-leak)) (nire-p (get-leak))))";
    al_or(
        xal_st_r16_malformed(),
        || al_or(
            xal_st_xif_build_on(comp, "r16 diamond cross-unit module import + raw-f64 struct", vec![
                "(module base (export Real Pt make-pt pt-x pt-y pt-p) (type Real f64) (struct Pt (x Real) (y Real)))",
                "(module left (export add-x) (import base) (def add-x ((p Pt) (dx Real)) -> Real (f64+ (pt-x p) dx)))",
                "(module right (export add-y) (import base) (def add-y ((p Pt) (dy Real)) -> Real (f64+ (pt-y p) dy)))",
                "(import base) (import left) (import right)\n           (def main () (let ((p (make-pt 1.5 2.5)) (fake (vec '__struct_base/pt 1.5 2.5)))\n             (list (pt-p p) (pt-p fake) (add-x p 10.0) (add-y p 20.0) (match p ((Pt a b) (f64+ a b)) (_ -1.0)))))"
            ], "(t nil 11.5 22.5 4.0)", None, tgts, qemu),
            || al_or(
                xal_st_xif_build_on(comp, "r16 cyclic cross-unit module imports", vec![
                    "(module m0 (export even-p) (import m1) (def even-p ((n i64)) -> bool (if (= n 0) t (odd-p (- n 1)))))",
                    "(module m1 (export odd-p) (import m0) (def odd-p ((n i64)) -> bool (if (= n 0) nil (even-p (- n 1)))))",
                    "(import m0) (def main () (list (even-p 10) (even-p 11)))"
                ], "(t nil)", None, tgts, qemu),
                || al_or(
                    xal_st_xif_build_on(comp, "r16 3-hop module alias chain + 1-field raw-f64 struct", vec![
                        "(module u0 (export Real) (type Real f64))",
                        "(module m1 (export MyR) (import u0) (type MyR Real))",
                        "(module m2 (export Wrap make-wrap wrap-x wrap-p) (import m1) (struct Wrap (x MyR)))",
                        "(import m2) (def main () (let ((w (make-wrap 3.5)) (fake (vec '__struct_m2/wrap 3.5))) (list (wrap-p w) (wrap-p fake) (wrap-x w))))"
                    ], "(t nil 3.5)", None, tgts, qemu),
                    || al_or(
                        xal_st_xif_build_on(comp, "r18 9-hop module alias chain + 1-field raw-f64 struct", xal_st_r18_alias_chain(9, "(import mw) (def main () (let ((w (make-w 3.5)) (fake (vec '__struct_mw/w 3.5))) (list (w-p w) (w-p fake) (w-x w))))"), "(t nil 3.5)", None, tgts, qemu),
                        || al_or(
                            xal_st_xif_build_on(comp, "r18 9-hop module alias chain rejects wrong 2-arg ctor call", xal_st_r18_alias_chain(9, "(import mw) (def main () (make-w 3.5 9.25))"), "expects 1", true, tgts, qemu),
                            || al_or(
                                xal_st_xif_build_on(comp, "r18 9-hop module alias chain rejects wrong 2-field struct pattern", xal_st_r18_alias_chain(9, "(import mw) (def main () (match (make-w 3.5) ((W a b) (list a b)) (_ nil)))"), "match: wrong arity for struct", true, tgts, qemu),
                                || al_or(
                                    xal_st_xif_build_on(comp, "r18 12-hop module alias chain + 1-field raw-f64 struct", xal_st_r18_alias_chain(12, "(import mw) (def main () (let ((w (make-w 3.5)) (fake (vec '__struct_mw/w 3.5))) (list (w-p w) (w-p fake) (w-x w))))"), "(t nil 3.5)", None, tgts, qemu),
                                    || al_or(
                                        xal_st_xif_build_on(comp, "r16 cross-unit imported ADT + defmacro", vec![
                                            "(module m0 (export Color Red Green Blue add2) (data Color Red Green Blue) (defmacro add2 (x) `(+ ,x 2)))",
                                            "(import m0 :as c) (def main () (list (c/add2 40) (match (c/Red) (c/Red 1) (c/Green 2) (c/Blue 3))))"
                                        ], "(42 1)", None, tgts, qemu),
                                        || al_or(
                                            xal_st_xif_build_on(comp, "r16 duplicate module across units rejected", vec![
                                                "(module m (export f) (def f () 1))",
                                                "(module m (export g) (def g () 2))",
                                                "(def main () (+ (m/f) (m/g)))"
                                            ], "duplicate module m", true, tgts, qemu),
                                            || al_or(
                                                xal_st_xif_build_on(comp, "r16 module private struct ctor/accessor blocked", vec![
                                                    "(module m0 (export pub-fn) (struct Secret (x i64)) (def pub-fn () (secret-x (make-secret 42))))",
                                                    "(def main () (m0/secret-x (m0/make-secret 99)))"
                                                ], "Unbound variable", true, tgts, qemu),
                                                || al_or(
                                                    xal_st_xif_build_on(comp, "r16 module private opaque struct pass-through ok", vec![
                                                        "(module m0 (export mk-op read-op) (struct Secret (x i64)) (def mk-op ((n i64)) -> Secret (make-secret n)) (def read-op ((s Secret)) -> i64 (secret-x s)))",
                                                        "(import m0) (def main () (read-op (mk-op 42)))"
                                                    ], "42", None, tgts, qemu),
                                                    || al_or(
                                                        xal_st_xif_build_on(comp, "r16 module private opaque struct external match blocked", vec![
                                                            "(module m0 (export mk-op read-op) (struct Secret (x i64)) (def mk-op ((n i64)) -> Secret (make-secret n)) (def read-op ((s Secret)) -> i64 (secret-x s)))",
                                                            "(def main () (match (m0/mk-op 42) ((m0/Secret x) x) (_ -1)))"
                                                        ], "unknown pattern head", true, tgts, qemu),
                                                        || al_or(
                                                            xal_st_xif_build_on(comp, "r18 colliding private module ADT vs public ADT (private first, hash 46197)", vec![priv_u0, nire_u1, cls_u2], "(other other nil nil)", None, tgts, qemu),
                                                            || al_or(
                                                                xal_st_xif_build_on(comp, "r18 colliding private module ADT vs public ADT (public first, private pinned)", vec![nire_u1, priv_u0, cls_u2], "(other other nil nil)", None, tgts, qemu),
                                                                || al_or(
                                                                    xal_st_xif_build_on(comp, "r18 colliding private module ADT vs public ADT (differing variant arities)", vec![priv_u0_ar, nire_u1, cls_u2], "(other other nil nil)", None, tgts, qemu),
                                                                    || xal_st_xif_build_on(comp, "r16 concrete effect fn param + alias + funcall/apply", vec![
                                                                        "(type IoFn (fn (i64) i64 !io))",
                                                                        "(def run-io ((f IoFn) (x i64)) -> i64 !io (funcall f x))\n           (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x))",
                                                                        "(def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1))",
                                                                        "(def main () -> (list i64) !io (list (run-io bump-io 41) (funcall apply1 bump-io 41) (apply apply1 bump-io (list 41)) (funcall run-io bump-io 41)))"
                                                                    ], "(42 42 42 42)", None, tgts, qemu)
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

/// Run reader parity, XAO1 escaping, cache/alias security, AArch64, and end-to-end ELF64 linker self-tests.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_self_test_all(comp: String) -> Val {
    let rerr = {
        let e0 = xal_st_reader_parity();
        let e1 = (if e0.is_none() { xal_st_name_escape() } else { e0 });
        let e2 = (if e1.is_none() { xal_st_cache_checks() } else { e1 });
        if e2.is_none() {
            xal_st_a64_tests()
        } else {
            e2
        }
    };
    if xal_rc_corpus_path().is_none() {
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
    }
    print(concat((if rerr.is_none() { "[PASS] " } else { "[FAIL] " }), "linker reader parity (|...| strings comments vs compiler reader) + XAO1 name escaping + cache identity/reaping + AArch64 XAO7/BTBL/relocs/veneers", (if rerr.is_none() { "" } else { concat(": ", rerr) })));
    let ierr = (if al_truthy(rerr) { rerr } else { (if ((!(comp == "")) && xal_stat_quiet(comp).is_none()) { concat("Compiler not found: ", comp) } else { (if ((!(comp == "")) || al_truthy(xal_stat_quiet("build/alien-compiler"))) { {
        let c = (if (comp == "") { "build/alien-compiler" } else { comp });
        let err = al_or(xal_st_xif_resolution(c), || xal_st_xif_t9c_cross_unit(c));
        if al_truthy(err) {
            err
        } else {
            let _p_2 = print("[PASS] XIF field resolution, Wave-2 aliases, reserved names, untyped cross-unit values and Wave-T9C cross-unit traits/impl coherence (x86-64 AIR)");
            let qemu = xal_st_find_qemu();
            let aerr = xal_st_xif_adt_bases(c, qemu);
            if al_truthy(aerr) {
                aerr
            } else {
                let _p2 = if (qemu == "") {
                    {
                        print("[PASS] XIF whole-program ADT tag bases across colliding, mutual and chained units (x86-64 AIR run, aarch64-linux built)");
                        print("[SKIP] XIF whole-program ADT tag bases (aarch64-linux run): qemu-aarch64 not found")
                    }
                } else {
                    print("[PASS] XIF whole-program ADT tag bases across colliding, mutual and chained units (x86-64 AIR + aarch64-linux)")
                };
                let r16err = xal_st_r16_xao_checks(c, qemu);
                if al_truthy(r16err) {
                    r16err
                } else if (qemu == "") {
                    print("[PASS] XIF/XAO cross-unit imports, module privacy, concrete effect HOFs and malformed input checks (x86-64 AIR run, aarch64-linux built)");
                    print("[SKIP] XIF/XAO cross-unit imports/privacy/effects (aarch64-linux run): qemu-aarch64 not found");
                    None
                } else {
                    print("[PASS] XIF/XAO cross-unit imports, module privacy, concrete effect HOFs and malformed input checks (x86-64 AIR + aarch64-linux)");
                    None
                }
            }
        }
    } } else { {
        print("[SKIP] XIF integration: build/alien-compiler not found; pass --compiler");
        None
    } }) }) });
    if al_truthy(ierr) {
        (None, ierr)
    } else {
        xal_run_self_test()
    }
}

/// Return the single-line CLI usage string for alien-link.
pub fn xal_usage_line() -> String {
    "Usage: alien-link --manifest <file> --out-elf <path> --compiler <path> [--cache-dir <dir>] [--target x86_64-linux|aarch64-linux] [--workers 0..64] [--bss-size N] [--strict-types|--no-typecheck] [--json] | --self-test | --help"
}

/// Check whether the leading CLI argument requests help (--help or -h).
pub fn xal_help_arg_p(cli_args: XalStrList) -> bool {
    let arg0 = al_list_head_or(cli_args, "");
    ((arg0 == "--help") || (arg0 == "-h"))
}

/// Exported standalone alien-link entrypoint: parse CLI args, run --self-test or incremental manifest build, and print stats.
// !caps: (!io !fs !exec !actors !try)
pub fn xa_cli_main() -> i64 {
    let argv = sys_argv();
    let cli_args = (if argv.is_none() { None } else { tail(argv) });
    if al_truthy(xal_help_arg_p(cli_args)) {
        print(xal_usage_line());
        0
    } else {
        let (opts, perr) = xal_parse_cli(cli_args, xal_default_cli_opts());
        if al_truthy(perr) {
            print(concat("ERROR: ", perr));
            1
        } else if al_eq(opts, sym("help")) {
            print(xal_usage_line());
            0
        } else if al_truthy(al_at(opts, 7)) {
            let (stats, serr) = xal_run_self_test_all(al_at(opts, 2));
            if al_truthy(serr) {
                print(concat("FAIL: ", serr));
                1
            } else {
                print(
                    bytes_concat(
                        vec![
                            "[PASS] xa_xao_linker self-test: linked ELF64 (",
                            (al_at(stats, 1)).to_string(),
                            " B, code=",
                            (al_at(stats, 2)).to_string(),
                            " B, data=",
                            (al_at(stats, 3)).to_string(),
                            " B, rel32=",
                            (al_at(stats, 7)).to_string(),
                            ", rel64=",
                            (al_at(stats, 8)).to_string(),
                            ", exports=",
                            (al_at(stats, 6)).to_string(),
                            ") executed with exit code 42!"
                        ]
                    )
                );
                0
            }
        } else {
            let man = al_at(opts, 0);
            let out_elf = al_at(opts, 1);
            let comp = al_at(opts, 2);
            let cdir0 = al_at(opts, 3);
            let workers = al_at(opts, 4);
            let bss_sz = al_at(opts, 5);
            let as_json = al_at(opts, 6);
            let tc_mode = al_at(opts, 9);
            let target = al_at(opts, 8);
            if ((man == "") || (out_elf == "") || (comp == "")) {
                print("ERROR: --manifest, --out-elf, and --compiler are required unless --self-test is set");
                1
            } else {
                let cdir = (if (cdir0 == "") { xal_path_join(xal_path_dirname(out_elf), ".xao_cache") } else { cdir0 });
                let (st, berr) = xal_build_manifest_target_tc(man, out_elf, comp, cdir, cons(workers, bss_sz), target, tc_mode);
                if al_truthy(berr) {
                    print(concat("ERROR: ", berr));
                    1
                } else {
                    if al_truthy(as_json) {
                        xal_print_build_json(st);
                    } else {
                        xal_print_build_text(st);
                    }
                    0
                }
            }
        }
    }
}

