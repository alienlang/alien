# [Alien pure view (python) | 519 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# List of physical register names for target register descriptors and ABI pools.
type XaAirRaRegList = list[str]

# Canonical sorted ascending deduplicated integer set used by liveness and CFG passes.
type XaAirRaIset = list[int]

# Sorted integer position vector used for safepoint, call, and clobber binary searches.
type XaAirRaIntVec = list[int]

# Register-name to 0-based index map used by target descriptors.
type XaAirRaRegIdxMap = dict[str, int]

# Integer membership set used by worklists and handler must-spill maps.
type XaAirRaIntSet = dict[int, bool]

# String/register membership set used for physical register tracking.
type XaAirRaStrSet = dict[str, bool]

# Integer-to-integer map alias (e.g. block order positions, raw slot sizes).
type XaAirRaIntMap = dict[int, int]

# Pair of fixnum integers (e.g. `[start . end]` live spans and slot tallies).
type XaAirRaIntPair = tuple[int, int]

# Map from vreg ID to its `[start . end]` linear live-interval span pair.
type XaAirRaSpanMap = dict[int, XaAirRaIntPair]

# Amortized-O(1) two-list FIFO queue `(cons front back)` parameterized by element type.
type XaAirRaQueue[A] = tuple[list[A], list[A]]

# Checked strict-less-than comparator function type for polymorphic sorting.
type XaAirRaCmp[A] = Callable[[A, A], bool]

# Normalizes a list or vector into a vector for O(1) indexed access in RA passes.
def xa_air_ra_to_vec(xs) -> list[Any]:
    if vecp(xs):
        return xs
    else:
        return xa_air_list_to_vec(xs)

# Returns the element count of either a vector or a plain list.
def xa_air_ra_vlen(v) -> int:
    if vecp(v):
        return al_len(v)
    else:
        return xa_list_len(v)

# Indexed element lookup that works uniformly over vectors and lists.
def xa_air_ra_vref(v, i: int):
    if vecp(v):
        return al_vec_ref(v, i)
    else:
        return nth(i, v)

# Structural membership predicate over a list using `equal`.
def xa_air_ra_in_list_p[A](x: A, xs: list[A]) -> bool:
    if (xs is None):
        return None
    elif al_equal(x, head(xs)):
        return True
    else:
        return xa_air_ra_in_list_p(x, tail(xs))

# Prepends an element to a list only if an `equal` entry is not already present.
def xa_air_ra_add_unique[A](x: A, xs: list[A]) -> list[A]:
    if al_truthy(xa_air_ra_in_list_p(x, xs)):
        return xs
    else:
        return cons(x, xs)

# Tail-recursively drops all elements `equal` to the target while preserving order.
def xa_air_ra_filter_neq[A](x: A, xs: list[A], acc: list[A]) -> list[A]:
    if (xs is None):
        return reverse(acc)
    elif al_equal(x, head(xs)):
        return xa_air_ra_filter_neq(x, tail(xs), acc)
    else:
        return xa_air_ra_filter_neq(x, tail(xs), cons(head(xs), acc))

# Accumulator loop indexing list elements to their 0-based positions for O(1) class lookup.
def xa_air_ra_map_from_list_loop[A](xs: list[A], idx: int, m: dict[A, int]) -> dict[A, int]:
    if (xs is None):
        return m
    else:
        return xa_air_ra_map_from_list_loop(tail(xs), al_wrap((idx + 1)), map_put(m, head(xs), idx))

# Builds an element-to-index map from a register or symbol list for fast membership tests.
def xa_air_ra_map_from_list[A](xs: list[A]) -> dict[A, int]:
    return xa_air_ra_map_from_list_loop(xs, 0, {})

# Inserts every item of a list into a boolean set map used by worklists and checks.
def xa_air_ra_wl_set_loop[A](xs: list[A], m: dict[A, bool]) -> dict[A, bool]:
    if (xs is None):
        return m
    else:
        return xa_air_ra_wl_set_loop(tail(xs), map_put(m, head(xs), True))

# Rounds a byte size up to the next multiple of the required stack alignment boundary.
def xa_air_ra_align_up(n: int, align: int) -> int:
    if ((align <= 1) or (n <= 0)):
        if (n < 0):
            return 0
        else:
            return n
    else:
        rem = (n % align)
        if al_num_eq(rem, 0):
            return n
        else:
            return al_wrap((n + al_wrap((align - rem))))

# Fixnum maximum used for extending live-interval endpoints and frame alignment.
def xa_air_ra_max2(a: int, b: int) -> int:
    if (a >= b):
        return a
    else:
        return b

# Fixnum minimum used for tracking earliest live-interval start positions.
def xa_air_ra_min2(a: int, b: int) -> int:
    if (a <= b):
        return a
    else:
        return b

# Two-list FIFO queue: (cons front back)
# Returns true when both front and back stacks of the amortized-O(1) FIFO queue are empty.
def xa_air_ra_q_empty_p[A](q: XaAirRaQueue[A]) -> bool:
    return (al_bool((head(q) is None)) and al_bool((tail(q) is None)))

# Enqueues an item at the back of the two-list FIFO worklist queue in O(1).
def xa_air_ra_q_push[A](x: A, q: XaAirRaQueue[A]) -> XaAirRaQueue[A]:
    return cons(head(q), cons(x, tail(q)))

# Enqueues every element of a list in order onto the FIFO worklist queue.
def xa_air_ra_q_push_list[A](xs: list[A], q: XaAirRaQueue[A]) -> XaAirRaQueue[A]:
    if (xs is None):
        return q
    else:
        return xa_air_ra_q_push_list(tail(xs), xa_air_ra_q_push(head(xs), q))

# Dequeues the head item and returns `(cons item next-queue)`, reversing the back stack when needed.
def xa_air_ra_q_pop[A](q: XaAirRaQueue[A]) -> tuple[A, XaAirRaQueue[A]]:
    front = head(q)
    back = tail(q)
    if (not (front is None)):
        return cons(head(front), cons(tail(front), back))
    else:
        nf = reverse(back)
        return cons(head(nf), cons(tail(nf), front))

# Sorted ascending integer lists (deduplicated)
# Two-pointer merge loop computing the deduplicated union of two sorted integer sets.
def xa_air_ra_iset_union_loop(a: XaAirRaIset, b: XaAirRaIset, acc: XaAirRaIset) -> XaAirRaIset:
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    else:
        x = head(a)
        y = head(b)
        if (x < y):
            return xa_air_ra_iset_union_loop(tail(a), b, cons(x, acc))
        elif (x > y):
            return xa_air_ra_iset_union_loop(a, tail(b), cons(y, acc))
        else:
            return xa_air_ra_iset_union_loop(tail(a), tail(b), cons(x, acc))

# Computes the sorted set union of two deduplicated integer lists for dataflow liveness.
def xa_air_ra_iset_union(a: XaAirRaIset, b: XaAirRaIset) -> XaAirRaIset:
    if (a is None):
        return b
    elif (b is None):
        return a
    else:
        return xa_air_ra_iset_union_loop(a, b, None)

# Two-pointer merge loop subtracting sorted integer set `b` from `a`.
def xa_air_ra_iset_diff_loop(a: XaAirRaIset, b: XaAirRaIset, acc: XaAirRaIset) -> XaAirRaIset:
    if (a is None):
        return reverse(acc)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    else:
        x = head(a)
        y = head(b)
        if (x < y):
            return xa_air_ra_iset_diff_loop(tail(a), b, cons(x, acc))
        elif (x > y):
            return xa_air_ra_iset_diff_loop(a, tail(b), acc)
        else:
            return xa_air_ra_iset_diff_loop(tail(a), tail(b), acc)

# Computes the sorted set difference `a \ b` used for live-out minus block defs/params.
def xa_air_ra_iset_diff(a: XaAirRaIset, b: XaAirRaIset) -> XaAirRaIset:
    if (a is None):
        return None
    elif (b is None):
        return a
    else:
        return xa_air_ra_iset_diff_loop(a, b, None)

# Linear equality check on canonical sorted integer sets for liveness fixpoint detection.
def xa_air_ra_iset_eq_p(a: XaAirRaIset, b: XaAirRaIset) -> bool:
    if ((a is None) and (b is None)):
        return True
    elif ((a is None) or (b is None)):
        return None
    elif al_num_eq(head(a), head(b)):
        return xa_air_ra_iset_eq_p(tail(a), tail(b))
    else:
        return None

# Early-exit membership test on a sorted ascending integer set.
def xa_air_ra_iset_has_p(a: XaAirRaIset, x: int) -> bool:
    if (a is None):
        return None
    elif al_num_eq(head(a), x):
        return True
    elif (head(a) > x):
        return None
    else:
        return xa_air_ra_iset_has_p(tail(a), x)

# 60-bit fixnum bitmask helpers (valid for element IDs in 0..59)
# Computes bitwise `a & ~b` on 60-bit fixnum bitmasks for fast small-CFG liveness.
def xa_air_ra_bm_andnot(a: int, b: int) -> int:
    return (a ^ (a & b))

# Encodes integer IDs into a 60-bit bitmask, returning `-1` if any ID falls outside `0..59`.
def xa_air_ra_bm_from_list_loop(xs: list[Any], acc: int) -> int:
    if (xs is None):
        return acc
    else:
        x = head(xs)
        if ((not numberp(x)) or (x < 0) or (x >= 60)):
            return -1
        else:
            return xa_air_ra_bm_from_list_loop(tail(xs), (acc | al_wrap((1 << (x & 63)))))

# Extracts set bit indices from a bitmask into an ascending integer list, skipping zero bytes in O(1).
def xa_air_ra_bm_push_loop(m: int, v: int, acc: XaAirRaIset) -> XaAirRaIset:
    if al_num_eq(m, 0):
        return acc
    elif al_num_eq((m & 255), 0):
        return xa_air_ra_bm_push_loop((m >> 8), al_wrap((v + 8)), acc)
    else:
        nacc = (cons(v, acc) if (not al_num_eq((m & 1), 0)) else acc)
        return xa_air_ra_bm_push_loop((m >> 1), al_wrap((v + 1)), nacc)

# Extracts set bit indices from a bitmask into an ascending integer list.
def xa_air_ra_bm_to_list_loop(m: int, v: int, acc: XaAirRaIset) -> XaAirRaIset:
    return reverse(xa_air_ra_bm_push_loop(m, v, acc))

# Converts a 60-bit liveness bitmask back into the canonical sorted integer-set list.
def xa_air_ra_bm_to_list(m) -> XaAirRaIset:
    if ((m is None) or al_num_eq(m, 0)):
        return None
    else:
        return reverse(xa_air_ra_bm_push_loop(m, 0, None))

# Sparse 32-bit chunk-set helpers: canonical sorted list of `(widx . mask32)` pairs (ascending `widx >= 0`, `mask32 != 0`)
# representing non-negative integer sets via 32-bit fixnum bitmasks with zero division (`fxshr v 5`, `fxand v 31`).
# Tests whether `(widx, bit)` is set in a sorted sparse 32-bit chunk-set.
def xa_air_ra_cset_has_p(cs, widx: int, bit: int) -> bool:
    if (cs is None):
        return None
    elif al_num_eq(head(head(cs)), widx):
        return al_bool((not al_num_eq((tail(head(cs)) & bit), 0)))
    elif (head(head(cs)) > widx):
        return None
    else:
        return xa_air_ra_cset_has_p(tail(cs), widx, bit)

# Inserts `(widx, bit)` into a sorted sparse 32-bit chunk-set, returning `cs` unchanged if already present.
def xa_air_ra_cset_add_loop(cs, widx: int, bit: int, acc):
    if (cs is None):
        return xa_rev_prepend(acc, [cons(widx, bit)])
    elif (head(head(cs)) < widx):
        return xa_air_ra_cset_add_loop(tail(cs), widx, bit, cons(head(cs), acc))
    elif al_num_eq(head(head(cs)), widx):
        m = tail(head(cs))
        if (not al_num_eq((m & bit), 0)):
            return xa_rev_prepend(acc, cs)
        else:
            return xa_rev_prepend(acc, cons(cons(widx, (m | bit)), tail(cs)))
    else:
        return xa_rev_prepend(acc, cons(cons(widx, bit), cs))

# Adds non-negative integer `v` to a sorted sparse 32-bit chunk-set.
def xa_air_ra_cset_add(cs, v: int):
    widx = (v >> 5)
    bit = al_wrap((1 << ((v & 31) & 63)))
    if al_truthy(xa_air_ra_cset_has_p(cs, widx, bit)):
        return cs
    else:
        return xa_air_ra_cset_add_loop(cs, widx, bit, None)

# Two-pointer merge computing the union of two sorted sparse 32-bit chunk-sets.
def xa_air_ra_cset_union_loop(a, b, acc):
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    else:
        pa = head(a)
        pb = head(b)
        wa = head(pa)
        wb = head(pb)
        if (wa < wb):
            return xa_air_ra_cset_union_loop(tail(a), b, cons(pa, acc))
        elif (wa > wb):
            return xa_air_ra_cset_union_loop(a, tail(b), cons(pb, acc))
        else:
            return xa_air_ra_cset_union_loop(tail(a), tail(b), cons(cons(wa, (tail(pa) | tail(pb))), acc))

# Computes the bitwise union of two sorted sparse 32-bit chunk-sets.
def xa_air_ra_cset_union(a, b):
    if (a is None):
        return b
    elif (b is None):
        return a
    else:
        return xa_air_ra_cset_union_loop(a, b, None)

# Two-pointer merge computing the difference `a \ b` on sorted sparse 32-bit chunk-sets, dropping zero masks.
def xa_air_ra_cset_diff_loop(a, b, acc):
    if (a is None):
        return reverse(acc)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    else:
        pa = head(a)
        pb = head(b)
        wa = head(pa)
        wb = head(pb)
        if (wa < wb):
            return xa_air_ra_cset_diff_loop(tail(a), b, cons(pa, acc))
        elif (wa > wb):
            return xa_air_ra_cset_diff_loop(a, tail(b), acc)
        else:
            nm = xa_air_ra_bm_andnot(tail(pa), tail(pb))
            return xa_air_ra_cset_diff_loop(tail(a), tail(b), (acc if al_num_eq(nm, 0) else cons(cons(wa, nm), acc)))

# Computes the set difference `a \ b` of two sorted sparse 32-bit chunk-sets.
def xa_air_ra_cset_diff(a, b):
    if (a is None):
        return None
    elif (b is None):
        return a
    else:
        return xa_air_ra_cset_diff_loop(a, b, None)

# Structural equality check on canonical sorted sparse 32-bit chunk-sets.
def xa_air_ra_cset_eq_p(a, b) -> bool:
    if ((a is None) and (b is None)):
        return True
    elif ((a is None) or (b is None)):
        return None
    elif (al_num_eq(head(head(a)), head(head(b))) and al_num_eq(tail(head(a)), tail(head(b)))):
        return xa_air_ra_cset_eq_p(tail(a), tail(b))
    else:
        return None

# Decodes all set bits of a sorted sparse 32-bit chunk-set into a canonical ascending integer list.
def xa_air_ra_cset_to_list_loop(cs, acc) -> XaAirRaIset:
    if (cs is None):
        return reverse(acc)
    else:
        p = head(cs)
        return xa_air_ra_cset_to_list_loop(tail(cs), xa_air_ra_bm_push_loop(tail(p), al_wrap((head(p) << 5)), acc))

# Converts a sparse 32-bit chunk-set into the canonical sorted integer-set list.
def xa_air_ra_cset_to_list(cs) -> XaAirRaIset:
    if (cs is None):
        return None
    else:
        return xa_air_ra_cset_to_list_loop(cs, None)

# Tail-recursive bottom-up merge sort
# Strict-less-than comparator for ascending integer sorting.
def xa_air_ra_cmp_int_lt(a: int, b: int) -> bool:
    return al_bool((a < b))

# Strict-less-than comparator ordering live intervals by start position, breaking ties by vreg ID.
def xa_air_ra_cmp_iv_start_lt(a: list[Any], b: list[Any]) -> bool:
    sa = a[2]
    sb = b[2]
    if al_num_eq(sa, sb):
        return al_bool((a[0] < b[0]))
    else:
        return al_bool((sa < sb))

# Strict-less-than comparator ordering pairs by their integer `car`.
def xa_air_ra_cmp_pair_car_lt(a: tuple[Any, Any], b: tuple[Any, Any]) -> bool:
    return al_bool((head(a) < head(b)))

# Strict-less-than comparator ordering strings via fast length-first reverse-byte order.
def xa_air_ra_cmp_str_lt(a: str, b: str) -> bool:
    return al_bool((xa_str_cmp(a, b) < 0))

# Dispatches strict-less-than comparison for merge sort across ints, interval starts, pairs, and strings.
def xa_air_ra_cmp_lt(cmp_kind, a, b) -> bool:
    if al_eq(cmp_kind, sym("int")):
        return xa_air_ra_cmp_int_lt(a, b)
    elif al_eq(cmp_kind, sym("iv-start")):
        return xa_air_ra_cmp_iv_start_lt(a, b)
    elif al_eq(cmp_kind, sym("pair-car-int")):
        return xa_air_ra_cmp_pair_car_lt(a, b)
    elif al_eq(cmp_kind, sym("str")):
        return xa_air_ra_cmp_str_lt(a, b)
    else:
        return None

# Tail-recursive stable merge of two sorted runs under a checked comparator function.
def xa_air_ra_msort_merge_by[A](xs: list[A], ys: list[A], lt: XaAirRaCmp[A], acc: list[A]) -> list[A]:
    if (xs is None):
        return xa_rev_prepend(acc, ys)
    elif (ys is None):
        return xa_rev_prepend(acc, xs)
    elif al_truthy(lt(head(ys), head(xs))):
        return xa_air_ra_msort_merge_by(xs, tail(ys), lt, cons(head(ys), acc))
    else:
        return xa_air_ra_msort_merge_by(tail(xs), ys, lt, cons(head(xs), acc))

# Tail-recursive stable merge of two sorted runs under the selected comparator kind.
def xa_air_ra_msort_merge(a: list[Any], b: list[Any], cmp_kind, acc: list[Any]) -> list[Any]:
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif al_truthy(xa_air_ra_cmp_lt(cmp_kind, head(b), head(a))):
        return xa_air_ra_msort_merge(a, tail(b), cmp_kind, cons(head(b), acc))
    else:
        return xa_air_ra_msort_merge(tail(a), b, cmp_kind, cons(head(a), acc))

# Wraps each input element into a singleton run to seed bottom-up merge sort.
def xa_air_ra_msort_wrap[A](xs: list[A], acc: list[list[A]]) -> list[list[A]]:
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_ra_msort_wrap(tail(xs), cons([head(xs)], acc))

# Merges adjacent pairs of sorted runs for one bottom-up merge-sort level using a checked comparator.
def xa_air_ra_msort_pass_by[A](runs: list[list[A]], lt: XaAirRaCmp[A], acc: list[list[A]]) -> list[list[A]]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_air_ra_msort_pass_by(tail(tail(runs)), lt, cons(xa_air_ra_msort_merge_by(head(runs), head(tail(runs)), lt, None), acc))

# Repeatedly merges runs until a single fully sorted list remains under a checked comparator.
def xa_air_ra_msort_outer_by[A](runs: list[list[A]], lt: XaAirRaCmp[A]) -> list[A]:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_air_ra_msort_outer_by(xa_air_ra_msort_pass_by(runs, lt, None), lt)

# Stable, polymorphic tail-recursive bottom-up merge sort parameterized by a checked comparator.
def xa_air_ra_sort_by[A](xs: list[A], lt: XaAirRaCmp[A]) -> list[A]:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xa_air_ra_msort_outer_by(xa_air_ra_msort_wrap(xs, None), lt)

# Direct interval comparator ordering live intervals by start position, breaking ties by vreg ID.
def xa_air_ra_iv_lt(a: list[Any], b: list[Any]) -> bool:
    sa = a[2]
    sb = b[2]
    if al_num_eq(sa, sb):
        return al_bool((a[0] < b[0]))
    else:
        return al_bool((sa < sb))

# Tail-recursive stable merge of two sorted interval runs without indirect comparator dispatch.
def xa_air_ra_msort_merge_ivs(xs: list[Any], ys: list[Any], acc: list[Any]) -> list[Any]:
    if (xs is None):
        return xa_rev_prepend(acc, ys)
    elif (ys is None):
        return xa_rev_prepend(acc, xs)
    elif al_truthy(xa_air_ra_iv_lt(head(ys), head(xs))):
        return xa_air_ra_msort_merge_ivs(xs, tail(ys), cons(head(ys), acc))
    else:
        return xa_air_ra_msort_merge_ivs(tail(xs), ys, cons(head(xs), acc))

# Collects one maximal non-decreasing natural run of intervals from `xs`, returning `(run . rest)`.
def xa_air_ra_iv_take_run(xs: list[Any], prev: list[Any], acc: list[Any]):
    if (xs is None):
        return cons(reverse(acc), None)
    else:
        cur = head(xs)
        if al_truthy(xa_air_ra_iv_lt(cur, prev)):
            return cons(reverse(acc), xs)
        else:
            return xa_air_ra_iv_take_run(tail(xs), cur, cons(cur, acc))

# Partitions an interval list into maximal non-decreasing natural runs so nearly-sorted SSA intervals run in O(N).
def xa_air_ra_iv_natural_runs(xs: list[Any], acc: list[Any]) -> list[Any]:
    if (xs is None):
        return reverse(acc)
    else:
        first = head(xs)
        r = xa_air_ra_iv_take_run(tail(xs), first, [first])
        return xa_air_ra_iv_natural_runs(tail(r), cons(head(r), acc))

# Merges adjacent pairs of sorted interval runs for one bottom-up merge-sort level.
def xa_air_ra_msort_pass_ivs(runs: list[Any], acc: list[Any]) -> list[Any]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_air_ra_msort_pass_ivs(tail(tail(runs)), cons(xa_air_ra_msort_merge_ivs(head(runs), head(tail(runs)), None), acc))

# Repeatedly merges interval runs until one fully sorted interval list remains.
def xa_air_ra_msort_outer_ivs(runs: list[Any]) -> list[Any]:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_air_ra_msort_outer_ivs(xa_air_ra_msort_pass_ivs(runs, None))

# Specialized natural-run bottom-up merge sort for live intervals ordered by `(start, vid)`.
def xa_air_ra_sort_ivs(ivs: list[Any]) -> list[Any]:
    if ((ivs is None) or (tail(ivs) is None)):
        return ivs
    else:
        runs = xa_air_ra_iv_natural_runs(ivs, None)
        if (tail(runs) is None):
            return head(runs)
        else:
            return xa_air_ra_msort_outer_ivs(runs)

# Merges adjacent pairs of sorted runs for one bottom-up merge-sort level.
def xa_air_ra_msort_pass(runs: list[Any], cmp_kind, acc: list[Any]) -> list[Any]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_air_ra_msort_pass(tail(tail(runs)), cmp_kind, cons(xa_air_ra_msort_merge(head(runs), head(tail(runs)), cmp_kind, None), acc))

# Repeatedly merges runs until a single fully sorted list remains.
def xa_air_ra_msort_outer(runs: list[Any], cmp_kind) -> list[Any]:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_air_ra_msort_outer(xa_air_ra_msort_pass(runs, cmp_kind, None), cmp_kind)

# Stable, tail-recursive bottom-up merge sort used to order intervals and integer sets.
def xa_air_ra_sort(xs: list[Any], cmp_kind) -> list[Any]:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    elif al_eq(cmp_kind, sym("int")):
        return xa_air_ra_sort_by(xs, xa_air_ra_cmp_int_lt)
    elif al_eq(cmp_kind, sym("iv-start")):
        return xa_air_ra_sort_ivs(xs)
    elif al_eq(cmp_kind, sym("pair-car-int")):
        return xa_air_ra_sort_by(xs, xa_air_ra_cmp_pair_car_lt)
    elif al_eq(cmp_kind, sym("str")):
        return xa_air_ra_sort_by(xs, xa_air_ra_cmp_str_lt)
    else:
        return xa_air_ra_msort_outer(xa_air_ra_msort_wrap(xs, None), cmp_kind)

# Collapses adjacent duplicate integers in an already-sorted list.
def xa_air_ra_dedup_sorted_int_loop(xs: XaAirRaIset, prev: int, has_prev: bool, acc: XaAirRaIset) -> XaAirRaIset:
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        if (al_truthy(has_prev) and al_num_eq(x, prev)):
            return xa_air_ra_dedup_sorted_int_loop(tail(xs), prev, has_prev, acc)
        else:
            return xa_air_ra_dedup_sorted_int_loop(tail(xs), x, True, cons(x, acc))

# Canonicalizes an arbitrary integer list into a sorted, deduplicated integer set.
def xa_air_ra_iset_from_list(xs: XaAirRaIset) -> XaAirRaIset:
    if (xs is None):
        return None
    else:
        return xa_air_ra_dedup_sorted_int_loop(xa_air_ra_sort_by(xs, xa_air_ra_cmp_int_lt), 0, None, None)

# Iterative tail-recursive skew min-heap: node = (vec key val left right)
# Min-heap ordering comparator breaking key ties deterministically on numeric values.
def xa_air_ra_heap_lt(k1: int, v1, k2: int, v2) -> bool:
    if al_num_eq(k1, k2):
        if (numberp(v1) and numberp(v2)):
            return al_bool((v1 < v2))
        else:
            return None
    else:
        return al_bool((k1 < k2))

# Rebuilds skew-heap nodes along the merge spine while swapping children to preserve amortized balance.
def xa_air_ra_heap_up(acc, stk: list[Any]):
    if (stk is None):
        return acc
    else:
        fr = head(stk)
        return xa_air_ra_heap_up([fr[0], fr[1], acc, fr[2]], tail(stk))

# Iteratively descends the right spines of two skew heaps onto an explicit continuation stack.
def xa_air_ra_heap_down(h1, h2, stk: list[Any]):
    if (h1 is None):
        return xa_air_ra_heap_up(h2, stk)
    elif (h2 is None):
        return xa_air_ra_heap_up(h1, stk)
    elif al_truthy(xa_air_ra_heap_lt(h1[0], h1[1], h2[0], h2[1])):
        return xa_air_ra_heap_down(h1[3], h2, cons([h1[0], h1[1], h1[2]], stk))
    else:
        return xa_air_ra_heap_down(h1, h2[3], cons([h2[0], h2[1], h2[2]], stk))

# Merges two skew min-heaps in amortized O(log n) for spill-slot expiration and recycling.
def xa_air_ra_heap_merge(h1, h2):
    if (h1 is None):
        return h2
    elif (h2 is None):
        return h1
    else:
        return xa_air_ra_heap_down(h1, h2, None)

# Inserts a `(key, val)` entry into the skew min-heap by merging a singleton node.
def xa_air_ra_heap_push(h, k: int, v) -> list[Any]:
    return xa_air_ra_heap_merge(h, [k, v, None, None])

# Reads the minimum key at the root of a non-empty skew min-heap.
def xa_air_ra_heap_min_key(h: list[Any]) -> int:
    return h[0]

# Reads the payload value associated with the root of a non-empty skew min-heap.
def xa_air_ra_heap_min_val(h: list[Any]):
    return h[1]

# Removes the minimum root node by merging its left and right sub-heaps.
def xa_air_ra_heap_pop(h: list[Any]):
    return xa_air_ra_heap_merge(h[2], h[3])

# Binary search on sorted int vector: returns t iff any x in v satisfies lo < x < hi
def xa_air_ra_vec_any_between_loop(v: XaAirRaIntVec, lo: int, hi: int, l: int, r: int) -> bool:
    if (l > r):
        return None
    else:
        mid = (al_wrap((l + r)) >> 1)
        x = al_vec_ref(v, mid)
        if (x <= lo):
            return xa_air_ra_vec_any_between_loop(v, lo, hi, al_wrap((mid + 1)), r)
        elif (x >= hi):
            return xa_air_ra_vec_any_between_loop(v, lo, hi, l, al_wrap((mid - 1)))
        else:
            return True

# Entry point checking via binary search whether any sorted position lies strictly inside `(lo, hi)`.
# Used to detect safepoint, call, and register-clobber crossings over a live interval.
def xa_air_ra_vec_any_between_p(v, lo: int, hi: int) -> bool:
    if ((v is None) or al_num_eq(al_len(v), 0) or (al_wrap((lo + 1)) >= hi)):
        return None
    else:
        return xa_air_ra_vec_any_between_loop(v, lo, hi, 0, al_wrap((al_len(v) - 1)))

# Binary search over sorted int vector index range [l, r): index of the first element strictly greater than `x`
# (`r` when none is).
def xa_air_ra_vec_first_gt(v: XaAirRaIntVec, x: int, l: int, r: int) -> int:
    if (l >= r):
        return l
    else:
        mid = (al_wrap((l + r)) >> 1)
        if (al_vec_ref(v, mid) <= x):
            return xa_air_ra_vec_first_gt(v, x, al_wrap((mid + 1)), r)
        else:
            return xa_air_ra_vec_first_gt(v, x, l, mid)

# Membership test on a sorted int vector (nil or empty vectors contain nothing).
def xa_air_ra_vec_has_p(v, x: int) -> bool:
    if ((v is None) or al_num_eq(al_len(v), 0)):
        return None
    else:
        k = xa_air_ra_vec_first_gt(v, al_wrap((x - 1)), 0, al_len(v))
        return (al_bool((k < al_len(v))) and al_bool(al_num_eq(al_vec_ref(v, k), x)))

# Assigns consecutive 60-bit fixnum bit masks to each register name in `regs`, returning `(vec next-idx mask rbits overflow-p)`.
def xa_air_ra_tgt_assign_bits(regs: XaAirRaRegList, idx: int, mask: int, rbits: XaAirRaRegIdxMap, ovf: bool):
    if (regs is None):
        return [idx, mask, rbits, ovf]
    else:
        r = head(regs)
        if (r in rbits):
            return xa_air_ra_tgt_assign_bits(tail(regs), idx, (mask | rbits.get(r)), rbits, ovf)
        elif (idx < 60):
            b = al_wrap((1 << (idx & 63)))
            return xa_air_ra_tgt_assign_bits(tail(regs), al_wrap((idx + 1)), (mask | b), map_put(rbits, r, b), ovf)
        else:
            return xa_air_ra_tgt_assign_bits(tail(regs), idx, mask, rbits, True)

# Constructs a target register descriptor with pre-indexed class maps, combined pools, and 60-bit register bitmasks.
def xa_air_ra_mk_target(name: str, root: XaAirRaRegList, rawsave: XaAirRaRegList, scratch: XaAirRaRegList, fp: XaAirRaRegList, fpsave: XaAirRaRegList, pinned: XaAirRaRegList, reserved: XaAirRaRegList, stack_align: int, args: XaAirRaRegList, rets: XaAirRaRegList) -> list[Any]:
    b0 = xa_air_ra_tgt_assign_bits(root, 0, 0, {}, None)
    root_mask = b0[1]
    b1 = xa_air_ra_tgt_assign_bits(rawsave, b0[0], 0, b0[2], b0[3])
    rawsave_mask = b1[1]
    b2 = xa_air_ra_tgt_assign_bits(scratch, b1[0], 0, b1[2], b1[3])
    scratch_mask = b2[1]
    b3 = xa_air_ra_tgt_assign_bits(fp, b2[0], 0, b2[2], b2[3])
    fp_mask = b3[1]
    b4 = xa_air_ra_tgt_assign_bits(fpsave, b3[0], 0, b3[2], b3[3])
    fpsave_mask = b4[1]
    rbits = b4[2]
    bm_ok = al_bool((not al_truthy(b4[3])))
    val_unprot = xa_append_fast(scratch, root)
    raw_unprot = xa_append_fast(scratch, rawsave)
    fp_unprot = xa_append_fast(fp, fpsave)
    all_caller = xa_append_fast(scratch, fp)
    raw_prot_root = xa_append_fast(rawsave, root)
    raw_unprot_root = xa_append_fast(raw_unprot, root)
    return [sym("ra-target"), name, root, rawsave, scratch, fp, fpsave, pinned, reserved, stack_align, args, rets, xa_air_ra_map_from_list(root), xa_air_ra_map_from_list(rawsave), xa_air_ra_map_from_list(scratch), xa_air_ra_map_from_list(fp), xa_air_ra_map_from_list(fpsave), xa_air_ra_map_from_list(pinned), xa_air_ra_map_from_list(reserved), val_unprot, raw_unprot, fp_unprot, all_caller, rbits, (scratch_mask | fp_mask), root_mask, (scratch_mask | root_mask), rawsave_mask, (scratch_mask | rawsave_mask), (rawsave_mask | root_mask), ((scratch_mask | rawsave_mask) | root_mask), fpsave_mask, (fp_mask | fpsave_mask), fp_mask, raw_prot_root, raw_unprot_root, bm_ok]

# Accessor for the target architecture name (e.g. `"x86-64"` or `"aarch64"`).
def xa_air_ra_tgt_name(tgt: list[Any]) -> str:
    return tgt[1]

# Accessor for callee-saved GPRs scanned as GC roots across safepoints.
def xa_air_ra_tgt_root(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[2]

# Accessor for callee-saved GPRs reserved for raw non-GC integers across calls/safepoints.
def xa_air_ra_tgt_rawsave(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[3]

# Accessor for caller-saved GPRs clobbered across calls and safepoints.
def xa_air_ra_tgt_scratch(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[4]

# Accessor for caller-saved FP/SIMD registers clobbered across calls and safepoints.
def xa_air_ra_tgt_fp(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[5]

# Accessor for callee-saved FP registers preserved across calls and safepoints.
def xa_air_ra_tgt_fpsave(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[6]

# Accessor for ABI/runtime-pinned registers (e.g. heap/frame/stack pointers) never allocatable.
def xa_air_ra_tgt_pinned(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[7]

# Accessor for dedicated scratch registers reserved for parallel-copy cycle breaking and fixups.
def xa_air_ra_tgt_reserved(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[8]

# Accessor for the target's minimum stack frame alignment in bytes (8 on x86-64, 16 on AArch64).
def xa_air_ra_tgt_stack_align(tgt: list[Any]) -> int:
    return tgt[9]

# Accessor for the ordered integer ABI argument registers used when lowering call uses.
def xa_air_ra_tgt_args(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[10]

# Accessor for the ordered integer ABI return registers used when lowering call/ret defs.
def xa_air_ra_tgt_rets(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[11]

# Accessor for the pre-concatenated `scratch + root` register pool for non-crossing GC values.
def xa_air_ra_tgt_val_unprot(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[19]

# Accessor for the pre-concatenated `scratch + rawsave` register pool for non-crossing raw ints.
def xa_air_ra_tgt_raw_unprot(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[20]

# Accessor for the pre-concatenated `fp + fpsave` register pool for non-crossing FP values.
def xa_air_ra_tgt_fp_unprot(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[21]

# Accessor for the pre-concatenated `scratch + fp` caller-saved register clobber list.
def xa_air_ra_tgt_all_caller(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[22]

# Accessor for the map from allocatable physical register names to single-bit 60-bit fixnum masks.
def xa_air_ra_tgt_reg_bits(tgt: list[Any]) -> XaAirRaRegIdxMap:
    return tgt[23]

# Accessor for the 60-bit bitmask covering all caller-saved (`scratch + fp`) registers.
def xa_air_ra_tgt_all_caller_mask(tgt: list[Any]) -> int:
    return tgt[24]

# Accessor for the pre-concatenated `rawsave + root` pool used when root regs are unlocked for raw ints.
def xa_air_ra_tgt_raw_prot_root(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[34]

# Accessor for the pre-concatenated `scratch + rawsave + root` pool for non-crossing raw ints when roots are unlocked.
def xa_air_ra_tgt_raw_unprot_root(tgt: list[Any]) -> XaAirRaRegList:
    return tgt[35]

# True when every allocatable physical register of `tgt` fits inside the 60-bit register bitmask.
def xa_air_ra_tgt_bitmask_ok_p(tgt: list[Any]) -> bool:
    return tgt[36]

# O(1) predicate testing whether a physical register belongs to the target's GC root class.
def xa_air_ra_tgt_is_root_p(tgt: list[Any], r) -> bool:
    return al_bool((r in tgt[12]))

# O(1) predicate testing whether a physical register belongs to the callee-saved raw GPR class.
def xa_air_ra_tgt_is_rawsave_p(tgt: list[Any], r) -> bool:
    return al_bool((r in tgt[13]))

# O(1) predicate testing whether a physical register belongs to the caller-saved GPR class.
def xa_air_ra_tgt_is_scratch_p(tgt: list[Any], r) -> bool:
    return al_bool((r in tgt[14]))

# O(1) predicate testing whether a physical register belongs to the caller-saved FP/SIMD class.
def xa_air_ra_tgt_is_fp_p(tgt: list[Any], r) -> bool:
    return al_bool((r in tgt[15]))

# O(1) predicate testing whether a physical register belongs to the callee-saved FP class.
def xa_air_ra_tgt_is_fpsave_p(tgt: list[Any], r) -> bool:
    return al_bool((r in tgt[16]))

# O(1) predicate testing whether a physical register is runtime-pinned and forbidden to RA.
def xa_air_ra_tgt_is_pinned_p(tgt: list[Any], r) -> bool:
    return al_bool((r in tgt[17]))

# O(1) predicate testing whether a physical register is reserved for lowering temporaries.
def xa_air_ra_tgt_is_reserved_p(tgt: list[Any], r) -> bool:
    return al_bool((r in tgt[18]))

# Classifies a physical register name into its target register class symbol for legality checks.
def xa_air_ra_tgt_reg_class(tgt: list[Any], r) -> str:
    if al_truthy(xa_air_ra_tgt_is_root_p(tgt, r)):
        return sym("root")
    elif al_truthy(xa_air_ra_tgt_is_rawsave_p(tgt, r)):
        return sym("rawsave")
    elif al_truthy(xa_air_ra_tgt_is_scratch_p(tgt, r)):
        return sym("scratch")
    elif al_truthy(xa_air_ra_tgt_is_fp_p(tgt, r)):
        return sym("fp")
    elif al_truthy(xa_air_ra_tgt_is_fpsave_p(tgt, r)):
        return sym("fpsave")
    elif al_truthy(xa_air_ra_tgt_is_pinned_p(tgt, r)):
        return sym("pinned")
    elif al_truthy(xa_air_ra_tgt_is_reserved_p(tgt, r)):
        return sym("reserved")
    else:
        return sym("unknown")

# Defines the x86-64 target register descriptor (root `rbx/r14/r15`, pinned `r12/r13/rbp/rsp`, reserved `r11`).
def xa_air_ra_target_x64():
    return xa_air_ra_mk_target("x86-64", ["rbx", "r14", "r15"], None, ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7", "xmm8", "xmm9", "xmm10", "xmm11", "xmm12", "xmm13", "xmm14", "xmm15"], None, ["r12", "r13", "rbp", "rsp"], ["r11"], 8, ["rdi", "rsi", "rdx", "rcx", "r8", "r9"], ["rax", "rdx", "rcx", "r8"])

# Defines the AArch64 target register descriptor (root `x19..x22`, rawsave `x23..x25`, fpsave `d8..d15`, reserved `x16/x17`).
def xa_air_ra_target_a64():
    return xa_air_ra_mk_target("aarch64", ["x19", "x20", "x21", "x22"], ["x23", "x24", "x25"], ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7", "x8", "x9", "x10", "x11", "x12", "x13", "x14", "x15"], ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7", "d16", "d17", "d18", "d19", "d20", "d21", "d22", "d23", "d24", "d25", "d26", "d27", "d28", "d29"], ["d8", "d9", "d10", "d11", "d12", "d13", "d14", "d15"], ["x26", "x27", "x28", "x29", "x30", "sp", "x18"], ["x16", "x17"], 16, ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"], ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"])

# vreg: (vec vid name rep-type)
# Constructs a virtual register record after normalizing its AIR representation type.
def xa_air_ra_mk_vreg(vid, name, rep_type):
    return [vid, name, xa_air_ra_norm_rep(rep_type)]

# Accessor for the dense integer virtual register ID.
def xa_air_ra_vreg_id(v):
    return v[0]

# Accessor for the source AIR variable name associated with a vreg.
def xa_air_ra_vreg_name(v):
    return v[1]

# Accessor for the normalized representation string (`"val"`, `"i64"`, `"f64"`, `"ptr"`, `"b1"`, `"simd"`).
def xa_air_ra_vreg_rep(v):
    return v[2]

# use / def operands
# Constructs an instruction use operand pairing a vreg ID with its register constraint.
def xa_air_ra_mk_use(vid, constraint):
    return [sym("use"), vid, constraint]

# Constructs an instruction def operand pairing a vreg ID with its register/tied/early constraint.
def xa_air_ra_mk_def(vid, constraint):
    return [sym("def"), vid, constraint]

# Accessor for the vreg ID inside a MIR use or def operand.
def xa_air_ra_opnd_vid(o):
    return o[1]

# Accessor for the allocation constraint (`'any`, `'fp`, `'scratch`, `'early`, `(fixed r)`, `(tied i)`) on an operand.
def xa_air_ra_opnd_con(o):
    return o[2]

# minst: (vec op uses defs clobbers flags)
# flags bitmask: 1=safepoint, 2=call, 4=flag-def, 8=flag-use,
#                16=arena-enter, 32=arena-exit, 64=catch-enter, 128=catch-exit
def xa_air_ra_mk_minst(op, uses, defs, clobbers, flags):
    return [op, uses, defs, clobbers, flags]

# Accessor for the MIR instruction opcode string.
def xa_air_ra_minst_op(mi):
    return mi[0]

# Accessor for the MIR instruction's list of use operands.
def xa_air_ra_minst_uses(mi):
    return mi[1]

# Accessor for the MIR instruction's list of def operands.
def xa_air_ra_minst_defs(mi):
    return mi[2]

# Accessor for the list of physical registers explicitly clobbered by a MIR instruction.
def xa_air_ra_minst_clobbers(mi):
    return mi[3]

# Accessor for the MIR instruction's effect/control bitmask (safepoint, call, flags, arena, catch).
def xa_air_ra_minst_flags(mi):
    return mi[4]

# mblk: (vec bid name cold-p params minsts succs edge-copies handler-p)
# Constructs a standard (non-handler) MIR basic block with its instructions stored as a vector.
def xa_air_ra_mk_mblk(bid, name, cold_p, params, minsts, succs, edge_copies):
    return [bid, name, cold_p, params, xa_air_ra_to_vec(minsts), succs, edge_copies, None]

# Constructs a MIR basic block with an explicit catch-handler flag for must-spill enforcement.
def xa_air_ra_mk_mblk_h(bid, name, cold_p, handler_p, params, minsts, succs, edge_copies):
    return [bid, name, cold_p, params, xa_air_ra_to_vec(minsts), succs, edge_copies, al_bool((not (handler_p is None)))]

# Accessor for the dense integer block ID.
def xa_air_ra_mblk_id(b):
    return b[0]

# Accessor for the symbolic/string block label name.
def xa_air_ra_mblk_name(b):
    return b[1]

# Accessor for the cold-block attribute used to push slow paths to the end of RPO layout.
def xa_air_ra_mblk_cold_p(b):
    return b[2]

# Accessor for the block's SSA parameter vreg IDs.
def xa_air_ra_mblk_params(b):
    return b[3]

# Accessor for the block's vector of MIR instructions (including its lowered terminator).
def xa_air_ra_mblk_minsts(b):
    return b[4]

# Accessor for the block's sorted successor block IDs (including abnormal catch edges).
def xa_air_ra_mblk_succs(b):
    return b[5]

# Accessor for outgoing SSA block-argument parallel copies `((succ-bid ((dst . src) ...)) ...)`.
def xa_air_ra_mblk_edge_copies(b):
    return b[6]

# Returns true if the block carries the catch-handler flag at index 7.
def xa_air_ra_mblk_handler_p(b):
    return b[7]

# mfn: (vec 'ra-mfn name vregs blks has-safepoint has-catch attrs)
# Constructs a MIR function record with vreg and block vectors plus safepoint/catch summary flags.
def xa_air_ra_mk_mfn(name, vregs, blks, has_safepoint, has_catch, attrs):
    return [sym("ra-mfn"), name, xa_air_ra_to_vec(vregs), xa_air_ra_to_vec(blks), has_safepoint, has_catch, attrs]

# Accessor for the MIR function name.
def xa_air_ra_mfn_name(f):
    return f[1]

# Accessor for the MIR function's vreg descriptor vector.
def xa_air_ra_mfn_vregs(f):
    return f[2]

# Accessor for the MIR function's MIR basic block vector.
def xa_air_ra_mfn_blks(f):
    return f[3]

# Accessor for whether the function contains any safepoint (forcing a GC-counted frame).
def xa_air_ra_mfn_has_safepoint(f):
    return f[4]

# Accessor for whether the function uses exception catching (forcing full callee-saved preservation).
def xa_air_ra_mfn_has_catch(f):
    return f[5]

# Accessor for the function-level AIR attributes propagated onto the MIR function.
def xa_air_ra_mfn_attrs(f):
    return f[6]

# Canonicalizes AIR value types (including narrow ints, f32/f64, and vector forms) to allocator rep strings.
# Already-canonical lowercase spellings (the common case) return without allocating a downcased copy.
def xa_air_ra_norm_rep(ty):
    if stringp(ty):
        if al_equal(ty, "val"):
            return "val"
        elif al_equal(ty, "i64"):
            return "i64"
        elif al_equal(ty, "ptr"):
            return "ptr"
        elif al_equal(ty, "f64"):
            return "f64"
        elif al_equal(ty, "b1"):
            return "b1"
        else:
            return xa_air_ra_norm_rep_slow(ty)
    elif symbolp(ty):
        return xa_air_ra_norm_rep(string_downcase(symbol_to_string(ty)))
    elif (pairp(ty) and (al_equal(head(ty), sym("vec")) or al_equal(head(ty), sym("v")))):
        return "simd"
    else:
        return "val"

# Case-insensitive fallback of `xa-air-ra-norm-rep` for string types outside the canonical fast path.
def xa_air_ra_norm_rep_slow(ty):
    s = string_downcase(ty)
    if al_equal(s, "val"):
        return "val"
    elif (al_equal(s, "i64") or al_equal(s, "i32") or al_equal(s, "i16") or al_equal(s, "i8")):
        return "i64"
    elif (al_equal(s, "f64") or al_equal(s, "f32")):
        return "f64"
    elif al_equal(s, "ptr"):
        return "ptr"
    elif al_equal(s, "b1"):
        return "b1"
    elif al_equal(s, "simd"):
        return "simd"
    else:
        return "val"

# Maps a normalized rep string into the allocator's four register/spill classes: `val`, `fp`, `simd`, or `raw-int`.
def xa_air_ra_rep_kind(rep):
    if stringp(rep):
        if al_equal(rep, "val"):
            return sym("val")
        elif (al_equal(rep, "i64") or al_equal(rep, "ptr") or al_equal(rep, "b1")):
            return sym("raw-int")
        elif al_equal(rep, "f64"):
            return sym("fp")
        elif al_equal(rep, "simd"):
            return sym("simd")
        else:
            nr = xa_air_ra_norm_rep_slow(rep)
            if al_equal(nr, "val"):
                return sym("val")
            elif al_equal(nr, "f64"):
                return sym("fp")
            elif al_equal(nr, "simd"):
                return sym("simd")
            else:
                return sym("raw-int")
    else:
        nr = xa_air_ra_norm_rep(rep)
        if al_equal(nr, "val"):
            return sym("val")
        elif al_equal(nr, "f64"):
            return sym("fp")
        elif al_equal(nr, "simd"):
            return sym("simd")
        else:
            return sym("raw-int")

# AIR -> Mock-MIR Bridge (xa-air-ra-from-air-fn)
# Assigns dense sequential vreg IDs to ordered AIR variables and builds name-to-vid and vid-to-rep maps.
def xa_air_ra_bridge_vregs_loop(vars, valtbl, vid, vmap, vrep_m, acc):
    if (vars is None):
        return [vmap, vrep_m, xa_air_list_to_vec(reverse(acc))]
    else:
        nm = head(vars)
        ty = xa_air_v_val_type(nm, valtbl)
        rep = xa_air_ra_norm_rep(("val" if (ty is None) else ty))
        return xa_air_ra_bridge_vregs_loop(tail(vars), valtbl, al_wrap((vid + 1)), map_put(vmap, nm, vid), map_put(vrep_m, vid, rep), cons(xa_air_ra_mk_vreg(vid, nm, rep), acc))

# Maps every AIR block label name to its dense integer block ID.
def xa_air_ra_bridge_blk_map_loop(blocks, i, n, bmap):
    if (i >= n):
        return bmap
    else:
        blk = xa_air_v_blk_at(blocks, i)
        bname = xa_air_blk_name(blk)
        return xa_air_ra_bridge_blk_map_loop(blocks, al_wrap((i + 1)), n, map_put(bmap, bname, i))

# Resolves an AIR block's formal parameter names to their assigned MIR vreg IDs.
def xa_air_ra_bridge_param_vids(params, vmap, acc):
    if (params is None):
        return reverse(acc)
    else:
        nm = xa_air_v_param_name(head(params))
        vid = vmap.get(nm)
        return xa_air_ra_bridge_param_vids(tail(params), vmap, (acc if (vid is None) else cons(vid, acc)))

# Builds a block-indexed vector of formal parameter vreg ID lists for edge-copy construction.
def xa_air_ra_bridge_blk_param_vids_loop(blocks, i, n, vmap, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = xa_air_v_blk_at(blocks, i)
        return xa_air_ra_bridge_blk_param_vids_loop(blocks, al_wrap((i + 1)), n, vmap, cons(xa_air_ra_bridge_param_vids(xa_air_blk_params(blk), vmap, None), acc))

# Classifies high-level AIR heap/runtime ops that may trigger GC and therefore act as safepoints.
def xa_air_ra_bridge_is_h_gc_op_p(opstr):
    return (al_equal(opstr, "h.cons") or (al_equal(opstr, "h.vec.new") or (al_equal(opstr, "h.vec.set") or (al_equal(opstr, "h.vec.set.reuse") or (al_equal(opstr, "h.map.put") or (al_equal(opstr, "h.map.put.reuse") or (al_equal(opstr, "h.rev.reuse") or (al_equal(opstr, "h.str.cat") or (al_equal(opstr, "h.struct.new") or (al_equal(opstr, "h.clo.new") or (al_equal(opstr, "h.f64.box") or (al_equal(opstr, "h.add") or (al_equal(opstr, "h.sub") or (al_equal(opstr, "h.mul") or (al_equal(opstr, "h.div") or (al_equal(opstr, "h.mod") or (al_equal(opstr, "h.equal") or (al_equal(opstr, "l.alloc") or (al_equal(opstr, "l.alloc.fill") or (al_equal(opstr, "h.car") or (al_equal(opstr, "h.cdr") or (al_equal(opstr, "h.vec.ref") or (al_equal(opstr, "h.map.get") or al_equal(opstr, "h.catch.exit"))))))))))))))))))))))))

# Classifies AIR comparison and overflow-arithmetic ops that define hardware condition flags.
def xa_air_ra_bridge_is_flag_def_op_p(opstr):
    return (al_equal(opstr, "l.add.ovf") or (al_equal(opstr, "l.sub.ovf") or (al_equal(opstr, "l.mul.ovf") or (al_equal(opstr, "l.add.c") or (al_equal(opstr, "l.sub.c") or (al_equal(opstr, "l.eq") or (al_equal(opstr, "l.ne") or (al_equal(opstr, "l.lt") or (al_equal(opstr, "l.le") or (al_equal(opstr, "l.gt") or (al_equal(opstr, "l.ge") or (al_equal(opstr, "l.ult") or (al_equal(opstr, "l.ule") or (al_equal(opstr, "l.ugt") or (al_equal(opstr, "l.uge") or (al_equal(opstr, "l.fcmp") or (al_equal(opstr, "h.is") or (al_equal(opstr, "h.null?") or (al_equal(opstr, "h.lt") or (al_equal(opstr, "h.le") or (al_equal(opstr, "h.gt") or (al_equal(opstr, "h.ge") or (al_equal(opstr, "h.eq") or al_equal(opstr, "h.ne"))))))))))))))))))))))))

# Classifies AIR binary ops lowered to destructive two-address x86-64 instructions needing a tied def.
def xa_air_ra_bridge_is_x64_2addr_p(opstr):
    return (al_equal(opstr, "l.add") or (al_equal(opstr, "l.sub") or (al_equal(opstr, "l.and") or (al_equal(opstr, "l.or") or (al_equal(opstr, "l.xor") or (al_equal(opstr, "l.shl") or (al_equal(opstr, "l.shr") or (al_equal(opstr, "l.sar") or (al_equal(opstr, "l.add.ovf") or (al_equal(opstr, "l.sub.ovf") or (al_equal(opstr, "h.fx.add") or (al_equal(opstr, "h.fx.sub") or (al_equal(opstr, "h.fx.and") or (al_equal(opstr, "h.fx.or") or (al_equal(opstr, "h.fx.xor") or (al_equal(opstr, "l.fadd") or (al_equal(opstr, "l.fsub") or (al_equal(opstr, "l.fmul") or al_equal(opstr, "l.fdiv")))))))))))))))))))

# Resolves an AIR instruction's destination names to their MIR vreg IDs.
def xa_air_ra_bridge_dst_vids(dsts, vmap, acc):
    if (dsts is None):
        return reverse(acc)
    else:
        vid = vmap.get(xa_air_v_dst_name(head(dsts)))
        return xa_air_ra_bridge_dst_vids(tail(dsts), vmap, (acc if (vid is None) else cons(vid, acc)))

# Build uses preserving raw argument positions!
# For calls: handles closure arg0 (`clo-reg`) + separate GPR vs FP arg register indices.
def xa_air_ra_bridge_build_uses_raw(raw_args, raw_idx, vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, gidx, fidx, acc):
    if (raw_args is None):
        return reverse(acc)
    else:
        a = head(raw_args)
        if (not al_eq(xa_air_v_op_tag(a), sym("var"))):
            return xa_air_ra_bridge_build_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, gidx, fidx, acc)
        else:
            vid = vmap.get(xa_air_v_op_arg1(a))
            if (vid is None):
                return xa_air_ra_bridge_build_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, gidx, fidx, acc)
            else:
                rep0 = vrep_m.get(vid)
                rep = ("val" if (rep0 is None) else rep0)
                rk = xa_air_ra_rep_kind(rep)
                targs = xa_air_ra_tgt_args(target)
                tfp = xa_air_ra_tgt_fp(target)
                clo_reg = ("r10" if al_truthy(x64_p) else "x9")
                sdiv_p = (al_equal(opstr, "l.sdiv") or (al_equal(opstr, "l.udiv") or (al_equal(opstr, "l.srem") or al_equal(opstr, "l.urem"))))
                mulh_p = (al_equal(opstr, "l.mulh") or al_equal(opstr, "l.umulh"))
                shift_p = (al_equal(opstr, "l.shl") or (al_equal(opstr, "l.shr") or al_equal(opstr, "l.sar")))
                con = ([sym("fixed"), clo_reg] if (al_truthy(clo_call_p) and al_num_eq(raw_idx, 0)) else ((([sym("fixed"), nth(fidx, tfp)] if (fidx < 8) else sym("fp")) if al_eq(rk, sym("fp")) else (sym("fp") if al_eq(rk, sym("simd")) else ([sym("fixed"), nth(gidx, targs)] if (gidx < xa_list_len(targs)) else sym("any")))) if al_truthy(call_p) else ([sym("fixed"), "rax"] if (al_truthy(x64_p) and (al_truthy(sdiv_p) or al_truthy(mulh_p)) and al_num_eq(raw_idx, 0)) else (sym("scratch") if (al_truthy(x64_p) and al_truthy(sdiv_p) and al_num_eq(raw_idx, 1)) else ([sym("fixed"), "rcx"] if (al_truthy(x64_p) and al_truthy(shift_p) and al_num_eq(raw_idx, 1)) else (sym("fp") if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))) else sym("any")))))))
                gidx1 = (al_wrap((gidx + 1)) if (al_truthy(call_p) and (not (al_truthy(clo_call_p) and al_num_eq(raw_idx, 0))) and (not al_eq(rk, sym("fp"))) and (not al_eq(rk, sym("simd")))) else gidx)
                fidx1 = (al_wrap((fidx + 1)) if (al_truthy(call_p) and al_eq(rk, sym("fp"))) else fidx)
                return xa_air_ra_bridge_build_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, gidx1, fidx1, cons(xa_air_ra_mk_use(vid, con), acc))

# Build defs separating GPR vs FP return regs and checking raw arg0 for tied0
def xa_air_ra_bridge_build_defs(dvids, idx, vrep_m, opstr, target, call_p, ret_p, tied0_ok, x64_p, gidx, fidx, acc):
    if (dvids is None):
        return reverse(acc)
    else:
        vid = head(dvids)
        rep0 = vrep_m.get(vid)
        rep = ("val" if (rep0 is None) else rep0)
        rk = xa_air_ra_rep_kind(rep)
        trets = xa_air_ra_tgt_rets(target)
        tfp = xa_air_ra_tgt_fp(target)
        sdiv_p = (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.udiv"))
        srem_p = (al_equal(opstr, "l.srem") or al_equal(opstr, "l.urem"))
        mulh_p = (al_equal(opstr, "l.mulh") or al_equal(opstr, "l.umulh"))
        con = ([sym("fixed"), "rax"] if (al_num_eq(idx, 0) and al_truthy(x64_p) and al_truthy(sdiv_p)) else ([sym("fixed"), "rdx"] if (al_num_eq(idx, 0) and al_truthy(x64_p) and (al_truthy(srem_p) or al_truthy(mulh_p))) else ([sym("tied"), 0] if (al_num_eq(idx, 0) and al_truthy(tied0_ok)) else ((([sym("fixed"), nth(fidx, tfp)] if (fidx < 8) else sym("fp")) if al_eq(rk, sym("fp")) else (sym("fp") if al_eq(rk, sym("simd")) else ([sym("fixed"), nth(gidx, trets)] if (gidx < xa_list_len(trets)) else sym("any")))) if (al_truthy(call_p) or al_truthy(ret_p)) else (sym("fp") if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))) else sym("any"))))))
        gidx1 = (al_wrap((gidx + 1)) if ((al_truthy(call_p) or al_truthy(ret_p)) and (not al_eq(rk, sym("fp"))) and (not al_eq(rk, sym("simd")))) else gidx)
        fidx1 = (al_wrap((fidx + 1)) if ((al_truthy(call_p) or al_truthy(ret_p)) and al_eq(rk, sym("fp"))) else fidx)
        return xa_air_ra_bridge_build_defs(tail(dvids), al_wrap((idx + 1)), vrep_m, opstr, target, call_p, ret_p, tied0_ok, x64_p, gidx1, fidx1, cons(xa_air_ra_mk_def(vid, con), acc))

# Checks whether raw argument 0 is a variable operand so x86-64 two-address ops can legally tie def0 to use0.
def xa_air_ra_bridge_raw_arg0_var_p(raw_args):
    return (pairp(raw_args) and al_eq(xa_air_v_op_tag(head(raw_args)), sym("var")))

# Lowers one AIR instruction into a MIR instruction with ABI constraints, clobber sets, and effect flags.
def xa_air_ra_bridge_inst(ins, vmap, vrep_m, target):
    op = xa_air_inst_op(ins)
    opstr = str(op)
    x64_p = al_equal(xa_air_ra_tgt_name(target), "x86-64")
    raw_args = xa_air_inst_args(ins)
    def_vids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None)
    attrs = xa_air_inst_attrs(ins)
    call_p = xa_air_v_any_call_op_p(opstr)
    clo_call_p = (al_equal(opstr, "call.clo") or al_equal(opstr, "h.mv.call"))
    ng_attr = xa_air_v_get_attr(attrs, "nogc")
    aeres = xa_air_v_attr_eff_mask(attrs, 0, None)
    nogc_call_p = (al_equal(opstr, "call.rt") and (al_bool((not (ng_attr is None))) and (al_bool((not (tail(ng_attr) is None))) and (al_bool(al_num_eq((tail(aeres) & 28), 0)) and al_bool((xa_air_v_has_attr_p(attrs, "safepoint") is None))))))
    arena_enter_p = al_equal(opstr, "h.arena.enter")
    arena_exit_p = al_equal(opstr, "h.arena.exit")
    catch_enter_p = al_equal(opstr, "h.catch.enter")
    catch_exit_p = al_equal(opstr, "h.catch.exit")
    safepoint_p = al_or((al_bool((not al_truthy(nogc_call_p))) if al_truthy(call_p) else None), lambda: (arena_exit_p if al_truthy(arena_exit_p) else (catch_enter_p if al_truthy(catch_enter_p) else (catch_exit_p if al_truthy(catch_exit_p) else xa_air_ra_bridge_is_h_gc_op_p(opstr)))))
    flag_def_p = xa_air_ra_bridge_is_flag_def_op_p(opstr)
    flag_use_p = al_equal(opstr, "l.select")
    f0 = (1 if al_truthy(safepoint_p) else 0)
    f1 = ((f0 | 2) if al_truthy(call_p) else f0)
    f2 = ((f1 | 4) if al_truthy(flag_def_p) else f1)
    f3 = ((f2 | 8) if al_truthy(flag_use_p) else f2)
    f4 = ((f3 | 16) if al_truthy(arena_enter_p) else f3)
    f5 = ((f4 | 32) if al_truthy(arena_exit_p) else f4)
    f6 = ((f5 | 64) if al_truthy(catch_enter_p) else f5)
    flags = ((f6 | 128) if al_truthy(catch_exit_p) else f6)
    sdiv_p = (al_equal(opstr, "l.sdiv") or (al_equal(opstr, "l.udiv") or (al_equal(opstr, "l.srem") or al_equal(opstr, "l.urem"))))
    mul_clob_p = (al_equal(opstr, "l.mulh") or (al_equal(opstr, "l.umulh") or (al_equal(opstr, "l.mul.ovf") or (al_equal(opstr, "h.fx.div") or al_equal(opstr, "h.fx.mod")))))
    sys_p = al_equal(opstr, "l.sys")
    clobbers = (xa_air_ra_tgt_all_caller(target) if (al_truthy(call_p) or al_truthy(arena_exit_p) or al_truthy(safepoint_p) or al_truthy(arena_enter_p)) else (["rax", "rcx", "r11"] if (al_truthy(x64_p) and al_truthy(sys_p)) else (xa_air_ra_tgt_scratch(target) if al_truthy(sys_p) else (["rax", "rdx"] if (al_truthy(x64_p) and (al_truthy(sdiv_p) or al_truthy(mul_clob_p))) else None))))
    uses = xa_air_ra_bridge_build_uses_raw(raw_args, 0, vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, 0, 0, None)
    tied0_ok = ((((pairp(uses) and pairp(def_vids)) if al_truthy(xa_air_ra_bridge_raw_arg0_var_p(raw_args)) else None) if al_truthy(xa_air_ra_bridge_is_x64_2addr_p(opstr)) else None) if al_truthy(x64_p) else None)
    defs = xa_air_ra_bridge_build_defs(def_vids, 0, vrep_m, opstr, target, call_p, None, tied0_ok, x64_p, 0, 0, None)
    return xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)

# Lowers all body instructions of an AIR block into an ordered list of MIR instructions.
def xa_air_ra_bridge_insts_loop(insts, i, n, vmap, vrep_m, target, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_air_ra_bridge_insts_loop(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, cons(xa_air_ra_bridge_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target), acc))

# Zips successor block parameter vregs with branch variable arguments to form `(dst . src)` edge-copy pairs.
def xa_air_ra_bridge_edge_pairs(params, args, vmap, acc):
    if ((params is None) or (args is None)):
        return reverse(acc)
    else:
        pvid = head(params)
        aop = head(args)
        if al_eq(xa_air_v_op_tag(aop), sym("var")):
            vid = vmap.get(xa_air_v_op_arg1(aop))
            if (vid is None):
                return xa_air_ra_bridge_edge_pairs(tail(params), tail(args), vmap, acc)
            else:
                return xa_air_ra_bridge_edge_pairs(tail(params), tail(args), vmap, cons(cons(pvid, vid), acc))
        else:
            return xa_air_ra_bridge_edge_pairs(tail(params), tail(args), vmap, acc)

# Extracts successor block IDs and edge-copy lists from branch/switch target operands.
def xa_air_ra_bridge_blk_refs_loop(xs, bmap, bpvids, vmap, succs_acc, ec_acc):
    if (xs is None):
        return cons(reverse(succs_acc), reverse(ec_acc))
    else:
        it = head(xs)
        bref = (xa_air_v_op_arg2(it) if al_eq(xa_air_v_op_tag(it), sym("sw-arm")) else it)
        if al_eq(xa_air_v_op_tag(bref), sym("blk-ref")):
            bname = xa_air_v_op_arg1(bref)
            bargs = xa_air_v_op_arg2(bref)
            sbid = bmap.get(bname)
            if (sbid is None):
                return xa_air_ra_bridge_blk_refs_loop(tail(xs), bmap, bpvids, vmap, succs_acc, ec_acc)
            else:
                sparams = (al_vec_ref(bpvids, sbid) if (vecp(bpvids) and (sbid < al_len(bpvids))) else None)
                pairs = xa_air_ra_bridge_edge_pairs(sparams, bargs, vmap, None)
                return xa_air_ra_bridge_blk_refs_loop(tail(xs), bmap, bpvids, vmap, cons(sbid, succs_acc), (ec_acc if (pairs is None) else cons([sbid, pairs], ec_acc)))
        else:
            return xa_air_ra_bridge_blk_refs_loop(tail(xs), bmap, bpvids, vmap, succs_acc, ec_acc)

# Scans block body instructions for `h.case` dispatch ops to collect their target successors and edge copies.
def xa_air_ra_bridge_hcase_refs_insts(insts, i, n, bmap, bpvids, vmap, succs_acc, ec_acc):
    if (i >= n):
        return cons(succs_acc, ec_acc)
    else:
        ins = xa_air_v_inst_at(insts, i)
        opstr = str(xa_air_inst_op(ins))
        if al_equal(opstr, "h.case"):
            refs = xa_air_ra_bridge_blk_refs_loop(xa_air_inst_args(ins), bmap, bpvids, vmap, None, None)
            return xa_air_ra_bridge_hcase_refs_insts(insts, al_wrap((i + 1)), n, bmap, bpvids, vmap, xa_append_fast(succs_acc, head(refs)), xa_append_fast(ec_acc, tail(refs)))
        else:
            return xa_air_ra_bridge_hcase_refs_insts(insts, al_wrap((i + 1)), n, bmap, bpvids, vmap, succs_acc, ec_acc)

# Compute catch handler targets & active catch stack per block on air-fn
# Simulates `h.catch.enter`/`h.catch.exit` stack updates across a block and records abnormal edges to active handlers.
def xa_air_ra_bridge_catch_step_insts(insts, i, n, bmap, cstk, abn_acc, htargets_acc, pushed_full):
    if (i >= n):
        return [cstk, abn_acc, htargets_acc]
    else:
        ins = xa_air_v_inst_at(insts, i)
        opstr = str(xa_air_inst_op(ins))
        if al_equal(opstr, "h.catch.enter"):
            refs = xa_air_ra_bridge_blk_refs_loop(xa_air_inst_args(ins), bmap, [], {}, None, None)
            hid = (head(head(refs)) if pairp(head(refs)) else None)
            if (hid is None):
                return xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, cstk, abn_acc, htargets_acc, pushed_full)
            else:
                return xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, cons(hid, cstk), cons(hid, abn_acc), cons([hid, cstk], htargets_acc), None)
        elif al_equal(opstr, "h.catch.exit"):
            return xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, (tail(cstk) if pairp(cstk) else None), abn_acc, htargets_acc, None)
        else:
            call_p = xa_air_v_any_call_op_p(opstr)
            if (al_truthy(call_p) and pairp(cstk)):
                if al_truthy(pushed_full):
                    return xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, cstk, abn_acc, htargets_acc, True)
                else:
                    return xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, cstk, xa_append_fast(cstk, abn_acc), htargets_acc, True)
            else:
                return xa_air_ra_bridge_catch_step_insts(insts, al_wrap((i + 1)), n, bmap, cstk, abn_acc, htargets_acc, pushed_full)

# Collects normal CFG successors of an AIR block for forward catch-stack propagation.
def xa_air_ra_bridge_catch_succs(blocks, blk, bmap):
    insts = xa_air_blk_insts(blk)
    term = xa_air_blk_term(blk)
    hr = xa_air_ra_bridge_hcase_refs_insts(insts, 0, xa_air_v_ninsts(insts), bmap, [], {}, None, None)
    tr = (cons(None, None) if (term is None) else xa_air_ra_bridge_blk_refs_loop(xa_air_term_args(term), bmap, [], {}, None, None))
    return xa_air_ra_iset_from_list(xa_append_fast(head(hr), head(tr)))

# Seeds unvisited successor blocks onto the catch-stack BFS worklist with the outgoing catch stack.
def xa_air_ra_bridge_catch_wl_push(targets, cstk, cstk_in, q, vis):
    if (targets is None):
        return [cstk_in, q, vis]
    else:
        tb = head(targets)
        if (not (tb in vis)):
            return xa_air_ra_bridge_catch_wl_push(tail(targets), cstk, map_put(cstk_in, tb, cstk), xa_air_ra_q_push(tb, q), map_put(vis, tb, True))
        else:
            return xa_air_ra_bridge_catch_wl_push(tail(targets), cstk, cstk_in, q, vis)

# Enqueues newly discovered catch handler blocks with the enclosing catch stack active before `h.catch.enter`.
def xa_air_ra_bridge_catch_prop_handlers(htargets, cstk_in, q, vis):
    if (htargets is None):
        return [cstk_in, q, vis]
    else:
        h = head(htargets)
        res = xa_air_ra_bridge_catch_wl_push([nth(0, h)], nth(1, h), cstk_in, q, vis)
        return xa_air_ra_bridge_catch_prop_handlers(tail(htargets), nth(0, res), nth(1, res), nth(2, res))

# Runs forward BFS over the AIR CFG to compute abnormal control-flow edges from throwing blocks to active handlers.
def xa_air_ra_bridge_catch_wl(q, vis, blocks, bmap, cstk_in, abn_edges_m):
    if al_truthy(xa_air_ra_q_empty_p(q)):
        return abn_edges_m
    else:
        pop = xa_air_ra_q_pop(q)
        bid = head(pop)
        q1 = tail(pop)
        blk = xa_air_v_blk_at(blocks, bid)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        tm_op = ("" if (term is None) else str(xa_air_term_op(term)))
        stk0 = cstk_in.get(bid)
        sr = xa_air_ra_bridge_catch_step_insts(insts, 0, xa_air_v_ninsts(insts), bmap, stk0, None, None, None)
        stk1 = nth(0, sr)
        abn0 = nth(1, sr)
        htargets = nth(2, sr)
        abn2 = (xa_append_fast(stk1, abn0) if (pairp(stk1) and al_equal(tm_op, "h.catch-ret")) else abn0)
        abn_m1 = (abn_edges_m if (abn2 is None) else map_put(abn_edges_m, bid, xa_air_ra_iset_from_list(abn2)))
        succs = xa_air_ra_bridge_catch_succs(blocks, blk, bmap)
        pr1 = xa_air_ra_bridge_catch_wl_push(succs, stk1, cstk_in, q1, vis)
        pr2 = xa_air_ra_bridge_catch_prop_handlers(htargets, nth(0, pr1), nth(1, pr1), nth(2, pr1))
        return xa_air_ra_bridge_catch_wl(nth(1, pr2), nth(2, pr2), blocks, bmap, nth(0, pr2), abn_m1)

# Returns true if any MIR instruction in a list has at least one bit set from the given flags mask.
def xa_air_ra_bridge_any_flag_p(minsts, mask):
    if (minsts is None):
        return None
    elif (not al_num_eq((xa_air_ra_minst_flags(head(minsts)) & mask), 0)):
        return True
    else:
        return xa_air_ra_bridge_any_flag_p(tail(minsts), mask)

# Lowers every AIR block (body, terminator, normal/abnormal successors, edge copies) and tracks function-wide safepoint/catch flags.
def xa_air_ra_bridge_blocks_loop(blocks, i, n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, blk_acc, sp_p, catch_p):
    if (i >= n):
        return [xa_air_list_to_vec(reverse(blk_acc)), sp_p, catch_p]
    else:
        blk = xa_air_v_blk_at(blocks, i)
        bname = xa_air_blk_name(blk)
        battrs = xa_air_blk_attrs(blk)
        cold_p = xa_air_v_has_attr_p(battrs, "cold")
        handler_p = xa_air_v_has_attr_p(battrs, "handler")
        params = al_vec_ref(bpvids, i)
        insts = xa_air_blk_insts(blk)
        minsts_body = xa_air_ra_bridge_insts_loop(insts, 0, xa_air_v_ninsts(insts), vmap, vrep_m, target, None)
        tm = xa_air_blk_term(blk)
        tm_op = str(xa_air_term_op(tm))
        tm_args = xa_air_term_args(tm)
        tcall_p = xa_air_v_tailcall_op_p(tm_op)
        clo_tcall_p = al_equal(tm_op, "tailcall.clo")
        ret_p = al_equal(tm_op, "ret")
        br_p = al_equal(tm_op, "br")
        cret_p = al_equal(tm_op, "h.catch-ret")
        user_trap_p = (al_equal(tm_op, "trap") and (pairp(tm_args) and al_equal(xa_air_v_op_arg1(head(tm_args)), "user")))
        x64_p = al_equal(xa_air_ra_tgt_name(target), "x86-64")
        tm_uses = xa_air_ra_bridge_build_uses_raw(tm_args, 0, vmap, vrep_m, tm_op, target, (ret_p if al_truthy(ret_p) else tcall_p), clo_tcall_p, x64_p, 0, 0, None)
        tm_flags = ((8 if al_truthy(br_p) else 0) | (1 if (al_truthy(cret_p) or al_truthy(user_trap_p)) else 0))
        tm_minst = xa_air_ra_mk_minst(tm_op, tm_uses, None, None, tm_flags)
        minsts = xa_append_fast(minsts_body, [tm_minst])
        hcase_refs = xa_air_ra_bridge_hcase_refs_insts(insts, 0, xa_air_v_ninsts(insts), bmap, bpvids, vmap, None, None)
        trefs = xa_air_ra_bridge_blk_refs_loop(tm_args, bmap, bpvids, vmap, None, None)
        abn_succs = abn_edges_m.get(i)
        succs = xa_air_ra_iset_from_list(xa_append_fast(abn_succs, xa_append_fast(head(hcase_refs), head(trefs))))
        ecs = xa_append_fast(tail(hcase_refs), tail(trefs))
        blk_catch = (handler_p if al_truthy(handler_p) else al_or(xa_air_ra_bridge_any_flag_p(minsts, 64), lambda: al_or(xa_air_ra_bridge_any_flag_p(minsts, 128), lambda: cret_p)))
        blk_sp = (blk_catch if al_truthy(blk_catch) else xa_air_ra_bridge_any_flag_p(minsts, 1))
        mblk = xa_air_ra_mk_mblk_h(i, bname, cold_p, handler_p, params, minsts, succs, ecs)
        return xa_air_ra_bridge_blocks_loop(blocks, al_wrap((i + 1)), n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, cons(mblk, blk_acc), (sp_p if al_truthy(sp_p) else blk_sp), (catch_p if al_truthy(catch_p) else blk_catch))

# Fast pre-check detecting whether any AIR block has the `handler` attribute so non-catching functions skip catch BFS.
def xa_air_ra_blocks_have_handler_p(blocks, i, n):
    if (i >= n):
        return None
    elif al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(xa_air_v_blk_at(blocks, i)), "handler")):
        return True
    else:
        return xa_air_ra_blocks_have_handler_p(blocks, al_wrap((i + 1)), n)

# Top-level AIR-to-MIR bridge producing a complete `ra-mfn` ready for RPO, liveness, and register allocation.
def xa_air_ra_from_air_fn(air_fn, target):
    blocks = xa_air_fn_blocks(air_fn)
    nblks = xa_air_v_nblks(blocks)
    valtbl = xa_air_fn_valtbl(air_fn)
    vars = xa_air_v_ordered_vars(air_fn)
    vr = xa_air_ra_bridge_vregs_loop(vars, valtbl, 0, {}, {}, None)
    vmap = nth(0, vr)
    vrep_m = nth(1, vr)
    vregs = nth(2, vr)
    bmap = xa_air_ra_bridge_blk_map_loop(blocks, 0, nblks, {})
    bpvids = xa_air_ra_bridge_blk_param_vids_loop(blocks, 0, nblks, vmap, None)
    abn_edges_m = ({} if (al_num_eq(nblks, 0) or (not al_truthy(xa_air_ra_blocks_have_handler_p(blocks, 0, nblks)))) else xa_air_ra_bridge_catch_wl(xa_air_ra_q_push(0, cons(None, None)), map_put({}, 0, True), blocks, bmap, map_put({}, 0, None), {}))
    bres = xa_air_ra_bridge_blocks_loop(blocks, 0, nblks, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, None, None, None)
    return xa_air_ra_mk_mfn(xa_air_fn_name(air_fn), vregs, nth(0, bres), nth(1, bres), nth(2, bres), xa_air_fn_attrs(air_fn))

# Returns true if `needle` occurs anywhere inside `hay` (non-allocating native substring search).
def xa_air_ra_str_has_p(hay, needle):
    return al_bool((string_find(hay, needle, 0) >= 0))

# Heuristically identifies cold blocks (cold/handler attr, trap/tailcall terminator, or slow/err/oob label) to defer in layout.
def xa_air_ra_rpo_cold_blk_p(blk):
    return al_or(xa_air_ra_mblk_cold_p(blk), lambda: al_or(xa_air_ra_mblk_handler_p(blk), lambda: (lambda minsts: (lambda nm: (lambda tm_op: al_or(xa_air_v_tailcall_op_p(tm_op), lambda: (True if al_equal(tm_op, "trap") else (lambda low: al_or(xa_air_ra_str_has_p(low, "slow"), lambda: al_or(xa_air_ra_str_has_p(low, "err"), lambda: al_or(xa_air_ra_str_has_p(low, "trap"), lambda: al_or(xa_air_ra_str_has_p(low, "oob"), lambda: xa_air_ra_str_has_p(low, "fail"))))))(string_downcase(str(xa_air_ra_mblk_name(blk)))))))((xa_air_ra_minst_op(al_vec_ref(minsts, al_wrap((nm - 1)))) if (nm > 0) else "")))(al_len(minsts)))(xa_air_ra_mblk_minsts(blk))))

# Evaluates `xa-air-ra-rpo-cold-blk-p` once per block into a vector so successor ordering never re-derives it per edge.
def xa_air_ra_rpo_cold_vec_loop(blks, i, n, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_ra_rpo_cold_vec_loop(blks, al_wrap((i + 1)), n, cons(xa_air_ra_rpo_cold_blk_p(al_vec_ref(blks, i)), acc))

# Orders DFS successors with cold blocks pushed first so reverse postorder places hot paths before cold paths
# (`cold-v` holds the precomputed per-block cold predicate).
def xa_air_ra_rpo_split_succs(succs, cold_v, hot_acc, cold_acc):
    if (succs is None):
        return xa_append_fast(reverse(cold_acc), reverse(hot_acc))
    else:
        s = head(succs)
        cold_p = ((al_vec_ref(cold_v, s) if (s < al_len(cold_v)) else None) if (s >= 0) else None)
        if al_truthy(cold_p):
            return xa_air_ra_rpo_split_succs(tail(succs), cold_v, hot_acc, cons(s, cold_acc))
        else:
            return xa_air_ra_rpo_split_succs(tail(succs), cold_v, cons(s, hot_acc), cold_acc)

# Returns the DFS-path successor of loop header `hd` on the explicit stack (frames top first): the block of the
# frame directly above hd's frame, i.e. the successor of hd whose subtree just closed a back edge to hd.
def xa_air_ra_rpo_path_child(frames, hd):
    if (frames is None):
        return None
    elif al_num_eq(head(head(frames)), hd):
        return hd
    elif (pairp(tail(frames)) and al_num_eq(head(head(tail(frames))), hd)):
        return head(head(frames))
    else:
        return xa_air_ra_rpo_path_child(tail(frames), hd)

# Finds loop headers by an explicit-stack DFS from entry: a successor still on the stack closes a back edge, and the
# header's successor on the current DFS path is recorded as inside the loop (`heads`: header -> in-loop successors).
def xa_air_ra_rpo_heads_loop(stk, blks, nblks, vis, onstk, heads):
    if (stk is None):
        return heads
    else:
        top = head(stk)
        rem_stk = tail(stk)
        bid = head(top)
        rem_succs = tail(top)
        if (rem_succs is None):
            return xa_air_ra_rpo_heads_loop(rem_stk, blks, nblks, vis, map_put(onstk, bid, None), heads)
        else:
            s = head(rem_succs)
            nstk = cons(cons(bid, tail(rem_succs)), rem_stk)
            if ((s < 0) or (s >= nblks)):
                return xa_air_ra_rpo_heads_loop(nstk, blks, nblks, vis, onstk, heads)
            elif (not (onstk.get(s) is None)):
                child = xa_air_ra_rpo_path_child(nstk, s)
                cur = heads.get(s)
                return xa_air_ra_rpo_heads_loop(nstk, blks, nblks, vis, onstk, map_put(heads, s, (cur if (child is None) else cons(child, cur))))
            elif (s in vis):
                return xa_air_ra_rpo_heads_loop(nstk, blks, nblks, vis, onstk, heads)
            else:
                return xa_air_ra_rpo_heads_loop(cons(cons(s, xa_air_ra_mblk_succs(al_vec_ref(blks, s))), nstk), blks, nblks, map_put(vis, s, True), map_put(onstk, s, True), heads)

# Membership test of a block id in a small id list.
def xa_air_ra_rpo_mem_p(x, xs):
    if (xs is None):
        return None
    elif al_num_eq(head(xs), x):
        return True
    else:
        return xa_air_ra_rpo_mem_p(x, tail(xs))

# Splits a loop header's successors into those outside the loop and the in-loop ones (recorded DFS path children).
def xa_air_ra_rpo_loop_split(succs, inl, out_acc, in_acc):
    if (succs is None):
        return xa_append_fast(reverse(out_acc), reverse(in_acc))
    else:
        s = head(succs)
        if al_truthy(xa_air_ra_rpo_mem_p(s, inl)):
            return xa_air_ra_rpo_loop_split(tail(succs), inl, out_acc, cons(s, in_acc))
        else:
            return xa_air_ra_rpo_loop_split(tail(succs), inl, cons(s, out_acc), in_acc)

# DFS successor order of block `bid`: cold successors first, then hot ones; at a loop header the successors leaving
# the loop precede those inside it, so reverse postorder lays the loop body out right after its header (intervals of
# loop-carried values then cover only the loop, not the code after it).
def xa_air_ra_rpo_order_succs(bid, blks, cold_v, heads, nblks):
    ss = xa_air_ra_rpo_split_succs(xa_air_ra_mblk_succs(al_vec_ref(blks, bid)), cold_v, None, None)
    if (pairp(ss) and pairp(tail(ss)) and (bid in heads)):
        return xa_air_ra_rpo_loop_split(ss, heads.get(bid), None, None)
    else:
        return ss

# Iterative explicit-stack DFS building reverse postorder over reachable CFG blocks.
def xa_air_ra_rpo_dfs_loop(stk, blks, cold_v, heads, nblks, vis, rpo):
    if (stk is None):
        return cons(vis, rpo)
    else:
        top = head(stk)
        rem_stk = tail(stk)
        bid = head(top)
        rem_succs = tail(top)
        if (rem_succs is None):
            return xa_air_ra_rpo_dfs_loop(rem_stk, blks, cold_v, heads, nblks, vis, cons(bid, rpo))
        else:
            s = head(rem_succs)
            nstk = cons(cons(bid, tail(rem_succs)), rem_stk)
            if ((s >= 0) and (s < nblks) and (not (s in vis))):
                ssuccs = xa_air_ra_rpo_order_succs(s, blks, cold_v, heads, nblks)
                return xa_air_ra_rpo_dfs_loop(cons(cons(s, ssuccs), nstk), blks, cold_v, heads, nblks, map_put(vis, s, True), rpo)
            else:
                return xa_air_ra_rpo_dfs_loop(nstk, blks, cold_v, heads, nblks, vis, rpo)

# Appends RPO traversals of any unreachable blocks after reachable blocks so every block gets a linear span.
def xa_air_ra_rpo_unreached_loop(i, nblks, blks, cold_v, heads, vis, acc):
    if (i >= nblks):
        return acc
    elif (not (i in vis)):
        ssuccs = xa_air_ra_rpo_order_succs(i, blks, cold_v, heads, nblks)
        res = xa_air_ra_rpo_dfs_loop([cons(i, ssuccs)], blks, cold_v, heads, nblks, map_put(vis, i, True), None)
        return xa_air_ra_rpo_unreached_loop(al_wrap((i + 1)), nblks, blks, cold_v, heads, head(res), xa_append_fast(acc, tail(res)))
    else:
        return xa_air_ra_rpo_unreached_loop(al_wrap((i + 1)), nblks, blks, cold_v, heads, vis, acc)

# Stable partition separating non-cold blocks ahead of explicitly `cold`-marked blocks.
def xa_air_ra_rpo_partition_cold(order, blks, hot_acc, cold_acc):
    if (order is None):
        return xa_append_fast(reverse(hot_acc), reverse(cold_acc))
    else:
        bid = head(order)
        cold_p = xa_air_ra_mblk_cold_p(al_vec_ref(blks, bid))
        if al_truthy(cold_p):
            return xa_air_ra_rpo_partition_cold(tail(order), blks, hot_acc, cons(bid, cold_acc))
        else:
            return xa_air_ra_rpo_partition_cold(tail(order), blks, cons(bid, hot_acc), cold_acc)

# Bitmask-backed loop-header DFS for CFGs with `<= 60` blocks (zero vis/onstk map allocations).
def xa_air_ra_rpo_heads_bm_loop(stk, blks, nblks, vis, onstk, heads):
    if (stk is None):
        return heads
    else:
        top = head(stk)
        rem_stk = tail(stk)
        bid = head(top)
        rem_succs = tail(top)
        if (rem_succs is None):
            return xa_air_ra_rpo_heads_bm_loop(rem_stk, blks, nblks, vis, xa_air_ra_bm_andnot(onstk, al_wrap((1 << (bid & 63)))), heads)
        else:
            s = head(rem_succs)
            nstk = cons(cons(bid, tail(rem_succs)), rem_stk)
            if ((s < 0) or (s >= nblks)):
                return xa_air_ra_rpo_heads_bm_loop(nstk, blks, nblks, vis, onstk, heads)
            else:
                sbit = al_wrap((1 << (s & 63)))
                if (not al_num_eq((onstk & sbit), 0)):
                    child = xa_air_ra_rpo_path_child(nstk, s)
                    cur = heads.get(s)
                    return xa_air_ra_rpo_heads_bm_loop(nstk, blks, nblks, vis, onstk, map_put(heads, s, (cur if (child is None) else cons(child, cur))))
                elif (not al_num_eq((vis & sbit), 0)):
                    return xa_air_ra_rpo_heads_bm_loop(nstk, blks, nblks, vis, onstk, heads)
                else:
                    return xa_air_ra_rpo_heads_bm_loop(cons(cons(s, xa_air_ra_mblk_succs(al_vec_ref(blks, s))), nstk), blks, nblks, (vis | sbit), (onstk | sbit), heads)

# Bitmask-backed explicit-stack DFS building reverse postorder for CFGs with `<= 60` blocks.
def xa_air_ra_rpo_dfs_bm_loop(stk, blks, cold_v, heads, nblks, vis, rpo):
    if (stk is None):
        return cons(vis, rpo)
    else:
        top = head(stk)
        rem_stk = tail(stk)
        bid = head(top)
        rem_succs = tail(top)
        if (rem_succs is None):
            return xa_air_ra_rpo_dfs_bm_loop(rem_stk, blks, cold_v, heads, nblks, vis, cons(bid, rpo))
        else:
            s = head(rem_succs)
            nstk = cons(cons(bid, tail(rem_succs)), rem_stk)
            if ((s >= 0) and (s < nblks) and al_num_eq((vis & al_wrap((1 << (s & 63)))), 0)):
                ssuccs = xa_air_ra_rpo_order_succs(s, blks, cold_v, heads, nblks)
                return xa_air_ra_rpo_dfs_bm_loop(cons(cons(s, ssuccs), nstk), blks, cold_v, heads, nblks, (vis | al_wrap((1 << (s & 63)))), rpo)
            else:
                return xa_air_ra_rpo_dfs_bm_loop(nstk, blks, cold_v, heads, nblks, vis, rpo)

# Bitmask-backed unreachable-block RPO collector for CFGs with `<= 60` blocks.
def xa_air_ra_rpo_unreached_bm_loop(i, nblks, blks, cold_v, heads, vis, acc):
    if (i >= nblks):
        return acc
    elif al_num_eq((vis & al_wrap((1 << (i & 63)))), 0):
        ssuccs = xa_air_ra_rpo_order_succs(i, blks, cold_v, heads, nblks)
        res = xa_air_ra_rpo_dfs_bm_loop([cons(i, ssuccs)], blks, cold_v, heads, nblks, (vis | al_wrap((1 << (i & 63)))), None)
        return xa_air_ra_rpo_unreached_bm_loop(al_wrap((i + 1)), nblks, blks, cold_v, heads, head(res), xa_append_fast(acc, tail(res)))
    else:
        return xa_air_ra_rpo_unreached_bm_loop(al_wrap((i + 1)), nblks, blks, cold_v, heads, vis, acc)

# Computes `(rpo-order . cold-v)` with entry block 0 first and cold/unreachable blocks last, using 60-bit vis masks for `<= 60` blocks.
def xa_air_ra_rpo_order_with_cold(mfn):
    blks = xa_air_ra_mfn_blks(mfn)
    nblks = al_len(blks)
    if al_num_eq(nblks, 0):
        return cons(None, [])
    else:
        cold_v = xa_air_ra_rpo_cold_vec_loop(blks, 0, nblks, None)
        all_rpo = ((lambda heads: (lambda s0: (lambda res0: xa_air_ra_rpo_unreached_bm_loop(1, nblks, blks, cold_v, heads, head(res0), tail(res0)))(xa_air_ra_rpo_dfs_bm_loop([cons(0, s0)], blks, cold_v, heads, nblks, 1, None)))(xa_air_ra_rpo_order_succs(0, blks, cold_v, heads, nblks)))(xa_air_ra_rpo_heads_bm_loop([cons(0, xa_air_ra_mblk_succs(blks[0]))], blks, nblks, 1, 1, {})) if (nblks <= 60) else (lambda heads: (lambda s0: (lambda res0: xa_air_ra_rpo_unreached_loop(1, nblks, blks, cold_v, heads, head(res0), tail(res0)))(xa_air_ra_rpo_dfs_loop([cons(0, s0)], blks, cold_v, heads, nblks, map_put({}, 0, True), None)))(xa_air_ra_rpo_order_succs(0, blks, cold_v, heads, nblks)))(xa_air_ra_rpo_heads_loop([cons(0, xa_air_ra_mblk_succs(blks[0]))], blks, nblks, map_put({}, 0, True), map_put({}, 0, True), {})))
        return cons(all_rpo, cold_v)

# Computes the linear block order for interval numbering with entry block 0 first and cold/unreachable blocks last.
def xa_air_ra_rpo_order(mfn):
    return head(xa_air_ra_rpo_order_with_cold(mfn))

# Extracts all vreg IDs from a MIR operand list for per-block use/def scanning.
def xa_air_ra_liv_opnds_vids(opnds, acc):
    if (opnds is None):
        return acc
    else:
        return xa_air_ra_liv_opnds_vids(tail(opnds), cons(xa_air_ra_opnd_vid(head(opnds)), acc))

# Records upward-exposed uses (vregs read before being defined earlier in the same block).
def xa_air_ra_liv_scan_uses(uvids, def_m, use_m, use_acc):
    if (uvids is None):
        return cons(use_m, use_acc)
    else:
        v = head(uvids)
        if ((not (v in def_m)) and (not (v in use_m))):
            return xa_air_ra_liv_scan_uses(tail(uvids), def_m, map_put(use_m, v, True), cons(v, use_acc))
        else:
            return xa_air_ra_liv_scan_uses(tail(uvids), def_m, use_m, use_acc)

# Records vregs defined within a block so later uses in the block are not marked upward-exposed.
def xa_air_ra_liv_scan_defs(dvids, def_m, def_acc):
    if (dvids is None):
        return cons(def_m, def_acc)
    else:
        v = head(dvids)
        if (not (v in def_m)):
            return xa_air_ra_liv_scan_defs(tail(dvids), map_put(def_m, v, True), cons(v, def_acc))
        else:
            return xa_air_ra_liv_scan_defs(tail(dvids), def_m, def_acc)

# Records upward-exposed uses directly from MIR use operands without allocating an intermediate vid list.
def xa_air_ra_liv_scan_use_opnds(opnds, def_m, use_m, use_acc):
    if (opnds is None):
        return cons(use_m, use_acc)
    else:
        v = xa_air_ra_opnd_vid(head(opnds))
        if ((not (v in def_m)) and (not (v in use_m))):
            return xa_air_ra_liv_scan_use_opnds(tail(opnds), def_m, map_put(use_m, v, True), cons(v, use_acc))
        else:
            return xa_air_ra_liv_scan_use_opnds(tail(opnds), def_m, use_m, use_acc)

# Records block definitions directly from MIR def operands without allocating an intermediate vid list.
def xa_air_ra_liv_scan_def_opnds(opnds, def_m, def_acc):
    if (opnds is None):
        return cons(def_m, def_acc)
    else:
        v = xa_air_ra_opnd_vid(head(opnds))
        if (not (v in def_m)):
            return xa_air_ra_liv_scan_def_opnds(tail(opnds), map_put(def_m, v, True), cons(v, def_acc))
        else:
            return xa_air_ra_liv_scan_def_opnds(tail(opnds), def_m, def_acc)

# Computes a block's sorted `(use-set . def-set)` summary by scanning its MIR instructions forward.
def xa_air_ra_liv_blk_ud_insts(minsts, i, n, use_m, def_m, use_acc, def_acc):
    if (i >= n):
        return cons(xa_air_ra_iset_from_list(use_acc), xa_air_ra_iset_from_list(def_acc))
    else:
        mi = al_vec_ref(minsts, i)
        r1 = xa_air_ra_liv_scan_use_opnds(xa_air_ra_minst_uses(mi), def_m, use_m, use_acc)
        r2 = xa_air_ra_liv_scan_def_opnds(xa_air_ra_minst_defs(mi), def_m, def_acc)
        return xa_air_ra_liv_blk_ud_insts(minsts, al_wrap((i + 1)), n, head(r1), head(r2), tail(r1), tail(r2))

# Collects source vreg IDs read by outgoing SSA edge copies on a single CFG edge.
def xa_air_ra_liv_ec_srcs(pairs, acc):
    if (pairs is None):
        return acc
    else:
        return xa_air_ra_liv_ec_srcs(tail(pairs), cons(tail(head(pairs)), acc))

# Builds a per-successor map of sorted edge-copy source vreg sets for a block.
def xa_air_ra_liv_ec_map_loop(ecs, ec_map):
    if (ecs is None):
        return ec_map
    else:
        e = head(ecs)
        sbid = nth(0, e)
        srcs = xa_air_ra_iset_from_list(xa_air_ra_liv_ec_srcs(nth(1, e), None))
        prev = ec_map.get(sbid)
        merged = (srcs if (prev is None) else xa_air_ra_iset_union(prev, srcs))
        return xa_air_ra_liv_ec_map_loop(tail(ecs), map_put(ec_map, sbid, merged))

# Populates reverse CFG predecessor lists so liveness changes propagate backward to predecessors.
def xa_air_ra_liv_add_preds(succs, bid, nblks, preds_map):
    if (succs is None):
        return preds_map
    else:
        s = head(succs)
        if ((s >= 0) and (s < nblks)):
            cur = preds_map.get(s)
            upd = (cur if al_truthy(xa_air_ra_in_list_p(bid, cur)) else cons(bid, cur))
            return xa_air_ra_liv_add_preds(tail(succs), bid, nblks, map_put(preds_map, s, upd))
        else:
            return xa_air_ra_liv_add_preds(tail(succs), bid, nblks, preds_map)

# Precomputes per-block use, def, param, edge-copy, and predecessor tables before the general liveness worklist.
def xa_air_ra_liv_precompute_loop(blks, i, nblks, use_acc, def_acc, param_acc, ec_acc, preds_map):
    if (i >= nblks):
        return [xa_air_list_to_vec(reverse(use_acc)), xa_air_list_to_vec(reverse(def_acc)), xa_air_list_to_vec(reverse(param_acc)), xa_air_list_to_vec(reverse(ec_acc)), preds_map]
    else:
        blk = al_vec_ref(blks, i)
        minsts = xa_air_ra_mblk_minsts(blk)
        ud = xa_air_ra_liv_blk_ud_insts(minsts, 0, al_len(minsts), {}, {}, None, None)
        p_iset = xa_air_ra_iset_from_list(xa_air_ra_mblk_params(blk))
        ec_map = xa_air_ra_liv_ec_map_loop(xa_air_ra_mblk_edge_copies(blk), {})
        pm1 = xa_air_ra_liv_add_preds(xa_air_ra_mblk_succs(blk), i, nblks, preds_map)
        return xa_air_ra_liv_precompute_loop(blks, al_wrap((i + 1)), nblks, cons(head(ud), use_acc), cons(tail(ud), def_acc), cons(p_iset, param_acc), cons(ec_map, ec_acc), pm1)

# Converts the predecessor adjacency map into a block-indexed vector for O(1) lookup during iteration.
def xa_air_ra_liv_preds_vec_loop(i, nblks, preds_map, acc):
    if (i >= nblks):
        return xa_air_list_to_vec(reverse(acc))
    else:
        cur = preds_map.get(i)
        return xa_air_ra_liv_preds_vec_loop(al_wrap((i + 1)), nblks, preds_map, cons((None if (cur is None) else reverse(cur)), acc))

# Enqueues predecessor blocks onto the liveness FIFO queue while deduplicating via `in-wl`.
def xa_air_ra_liv_q_push(bs, q, in_wl):
    if (bs is None):
        return cons(q, in_wl)
    else:
        b = head(bs)
        if (not (b in in_wl)):
            return xa_air_ra_liv_q_push(tail(bs), xa_air_ra_q_push(b, q), map_put(in_wl, b, True))
        else:
            return xa_air_ra_liv_q_push(tail(bs), q, in_wl)

# Evaluates `live-out(B) = U_{S in succs(B)} ((live-in(S) \ params(S)) U ec-srcs(B->S))` on sorted integer sets.
def xa_air_ra_liv_compute_out(succs, nblks, live_in, param_vec, ec_map, acc):
    if (succs is None):
        return acc
    else:
        s = head(succs)
        if ((s >= 0) and (s < nblks)):
            s_in = live_in.get(s)
            s_params = al_vec_ref(param_vec, s)
            ec_srcs = ec_map.get(s)
            edge_live = xa_air_ra_iset_union(xa_air_ra_iset_diff(s_in, s_params), ec_srcs)
            return xa_air_ra_liv_compute_out(tail(succs), nblks, live_in, param_vec, ec_map, xa_air_ra_iset_union(acc, edge_live))
        else:
            return xa_air_ra_liv_compute_out(tail(succs), nblks, live_in, param_vec, ec_map, acc)

# Backward chaotic worklist computing sorted-set `live-in`/`live-out` fixpoints with an iteration cap against DoS.
def xa_air_ra_liv_wl_loop(q, in_wl, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, live_in, live_out, iters, max_iters):
    if al_truthy(xa_air_ra_q_empty_p(q)):
        return [live_in, live_out, iters, None]
    elif ((max_iters > 0) and (iters >= max_iters)):
        return [live_in, live_out, iters, True]
    else:
        pop = xa_air_ra_q_pop(q)
        bid = head(pop)
        q1 = tail(pop)
        in_wl1 = map_del(in_wl, bid)
        blk = al_vec_ref(blks, bid)
        succs = xa_air_ra_mblk_succs(blk)
        ec_map = al_vec_ref(ec_vec, bid)
        new_out = xa_air_ra_liv_compute_out(succs, nblks, live_in, param_vec, ec_map, None)
        new_in = xa_air_ra_iset_union(al_vec_ref(use_vec, bid), xa_air_ra_iset_diff(new_out, al_vec_ref(def_vec, bid)))
        old_in = live_in.get(bid)
        old_out = live_out.get(bid)
        live_out1 = (live_out if al_truthy(xa_air_ra_iset_eq_p(old_out, new_out)) else map_put(live_out, bid, new_out))
        if al_truthy(xa_air_ra_iset_eq_p(old_in, new_in)):
            return xa_air_ra_liv_wl_loop(q1, in_wl1, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, live_in, live_out1, al_wrap((iters + 1)), max_iters)
        else:
            live_in1 = map_put(live_in, bid, new_in)
            pr = xa_air_ra_liv_q_push(al_vec_ref(preds_vec, bid), q1, in_wl1)
            return xa_air_ra_liv_wl_loop(head(pr), tail(pr), blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, live_in1, live_out1, al_wrap((iters + 1)), max_iters)

# Materializes a block-keyed liveness map into a dense vector indexed by block ID.
def xa_air_ra_liv_map_to_vec_loop(i, n, m, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_ra_liv_map_to_vec_loop(al_wrap((i + 1)), n, m, cons(m.get(i), acc))

# Checks whether every vreg ID fits in `0..59`, enabling the fast 60-bit fixnum bitmask liveness path.
def xa_air_ra_liv_vregs_bm_ok_p(vregs, i, n):
    if (i >= n):
        return True
    else:
        vid = xa_air_ra_vreg_id(al_vec_ref(vregs, i))
        if (numberp(vid) and (vid >= 0) and (vid < 60)):
            return xa_air_ra_liv_vregs_bm_ok_p(vregs, al_wrap((i + 1)), n)
        else:
            return None

# Accumulates upward-exposed uses into a 60-bit bitmask, returning `-1` on out-of-range vreg IDs.
def xa_air_ra_liv_bm_scan_uses(opnds, def_bm, use_bm):
    if (opnds is None):
        return use_bm
    elif (use_bm < 0):
        return -1
    else:
        v = xa_air_ra_opnd_vid(head(opnds))
        if ((not numberp(v)) or (v < 0) or (v >= 60)):
            return -1
        else:
            bit = al_wrap((1 << (v & 63)))
            if al_num_eq((def_bm & bit), 0):
                return xa_air_ra_liv_bm_scan_uses(tail(opnds), def_bm, (use_bm | bit))
            else:
                return xa_air_ra_liv_bm_scan_uses(tail(opnds), def_bm, use_bm)

# Accumulates block definitions into a 60-bit bitmask, returning `-1` on out-of-range vreg IDs.
def xa_air_ra_liv_bm_scan_defs(opnds, def_bm):
    if (opnds is None):
        return def_bm
    else:
        v = xa_air_ra_opnd_vid(head(opnds))
        if ((not numberp(v)) or (v < 0) or (v >= 60)):
            return -1
        else:
            return xa_air_ra_liv_bm_scan_defs(tail(opnds), (def_bm | al_wrap((1 << (v & 63)))))

# Computes a block's bitmask `(use-bm . def-bm)` pair, bailing out with `nil` if any vreg exceeds 59.
def xa_air_ra_liv_bm_blk_ud_insts(minsts, i, n, use_bm, def_bm):
    if (i >= n):
        return cons(use_bm, def_bm)
    else:
        mi = al_vec_ref(minsts, i)
        ubm = xa_air_ra_liv_bm_scan_uses(xa_air_ra_minst_uses(mi), def_bm, use_bm)
        if (ubm < 0):
            return None
        else:
            dbm = xa_air_ra_liv_bm_scan_defs(xa_air_ra_minst_defs(mi), def_bm)
            if (dbm < 0):
                return None
            else:
                return xa_air_ra_liv_bm_blk_ud_insts(minsts, al_wrap((i + 1)), n, ubm, dbm)

# Encodes outgoing edge-copy source vregs into a 60-bit bitmask for the fast liveness path.
def xa_air_ra_liv_bm_ec_srcs(pairs, acc):
    if (pairs is None):
        return acc
    else:
        v = tail(head(pairs))
        if ((not numberp(v)) or (v < 0) or (v >= 60)):
            return -1
        else:
            return xa_air_ra_liv_bm_ec_srcs(tail(pairs), (acc | al_wrap((1 << (v & 63)))))

# Builds a per-successor map of edge-copy source bitmasks, returning `nil` if fallback to general sets is needed.
def xa_air_ra_liv_bm_ec_map_loop(ecs, ec_map):
    if (ecs is None):
        return ec_map
    else:
        e = head(ecs)
        sbid = nth(0, e)
        srcs = xa_air_ra_liv_bm_ec_srcs(nth(1, e), 0)
        if (srcs < 0):
            return None
        else:
            prev = ec_map.get(sbid)
            merged = (srcs if (prev is None) else (prev | srcs))
            return xa_air_ra_liv_bm_ec_map_loop(tail(ecs), map_put(ec_map, sbid, merged))

# Precomputes bitmask use/def/param/edge-copy tables and predecessor lists for small-vreg functions.
def xa_air_ra_liv_bm_precompute_loop(blks, i, nblks, use_acc, def_acc, param_acc, ec_acc, preds_map):
    if (i >= nblks):
        return [xa_air_list_to_vec(reverse(use_acc)), xa_air_list_to_vec(reverse(def_acc)), xa_air_list_to_vec(reverse(param_acc)), xa_air_list_to_vec(reverse(ec_acc)), preds_map]
    else:
        blk = al_vec_ref(blks, i)
        minsts = xa_air_ra_mblk_minsts(blk)
        ud = xa_air_ra_liv_bm_blk_ud_insts(minsts, 0, al_len(minsts), 0, 0)
        if (ud is None):
            return None
        else:
            p_bm = xa_air_ra_bm_from_list_loop(xa_air_ra_mblk_params(blk), 0)
            if (p_bm < 0):
                return None
            else:
                ec_map = xa_air_ra_liv_bm_ec_map_loop(xa_air_ra_mblk_edge_copies(blk), {})
                if (ec_map is None):
                    return None
                else:
                    pm1 = xa_air_ra_liv_add_preds(xa_air_ra_mblk_succs(blk), i, nblks, preds_map)
                    return xa_air_ra_liv_bm_precompute_loop(blks, al_wrap((i + 1)), nblks, cons(head(ud), use_acc), cons(tail(ud), def_acc), cons(p_bm, param_acc), cons(ec_map, ec_acc), pm1)

# Evaluates `live-out(B)` via O(1) bitwise `andnot`/`or` operations over successor bitmasks.
def xa_air_ra_liv_bm_compute_out(succs, nblks, live_in, param_vec, ec_map, acc):
    if (succs is None):
        return acc
    else:
        s = head(succs)
        if ((s >= 0) and (s < nblks)):
            s_in0 = live_in.get(s)
            s_in = (0 if (s_in0 is None) else s_in0)
            s_params = al_vec_ref(param_vec, s)
            ec0 = ec_map.get(s)
            ec_srcs = (0 if (ec0 is None) else ec0)
            edge_live = (xa_air_ra_bm_andnot(s_in, s_params) | ec_srcs)
            return xa_air_ra_liv_bm_compute_out(tail(succs), nblks, live_in, param_vec, ec_map, (acc | edge_live))
        else:
            return xa_air_ra_liv_bm_compute_out(tail(succs), nblks, live_in, param_vec, ec_map, acc)

# Enqueues predecessor blocks onto the bitmask liveness queue using either a 60-bit or map worklist membership set.
def xa_air_ra_liv_bm_q_push(bs, q, in_wl, bm_wl_p):
    if (bs is None):
        return cons(q, in_wl)
    else:
        b = head(bs)
        if al_truthy(bm_wl_p):
            bit = al_wrap((1 << (b & 63)))
            if al_num_eq((in_wl & bit), 0):
                return xa_air_ra_liv_bm_q_push(tail(bs), xa_air_ra_q_push(b, q), (in_wl | bit), True)
            else:
                return xa_air_ra_liv_bm_q_push(tail(bs), q, in_wl, True)
        elif (not (b in in_wl)):
            return xa_air_ra_liv_bm_q_push(tail(bs), xa_air_ra_q_push(b, q), map_put(in_wl, b, True), None)
        else:
            return xa_air_ra_liv_bm_q_push(tail(bs), q, in_wl, None)

# Backward FIFO worklist solving liveness fixpoints using 60-bit integer bitmasks and bounded iterations.
def xa_air_ra_liv_bm_wl_loop(q, in_wl, bm_wl_p, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, live_in, live_out, iters, max_iters):
    if al_truthy(xa_air_ra_q_empty_p(q)):
        return [live_in, live_out, iters, None]
    elif ((max_iters > 0) and (iters >= max_iters)):
        return [live_in, live_out, iters, True]
    else:
        pop = xa_air_ra_q_pop(q)
        bid = head(pop)
        q1 = tail(pop)
        in_wl1 = (xa_air_ra_bm_andnot(in_wl, al_wrap((1 << (bid & 63)))) if al_truthy(bm_wl_p) else map_del(in_wl, bid))
        blk = al_vec_ref(blks, bid)
        succs = xa_air_ra_mblk_succs(blk)
        ec_map = al_vec_ref(ec_vec, bid)
        new_out = xa_air_ra_liv_bm_compute_out(succs, nblks, live_in, param_vec, ec_map, 0)
        new_in = (al_vec_ref(use_vec, bid) | xa_air_ra_bm_andnot(new_out, al_vec_ref(def_vec, bid)))
        old_in0 = live_in.get(bid)
        old_in = (0 if (old_in0 is None) else old_in0)
        old_out0 = live_out.get(bid)
        old_out = (0 if (old_out0 is None) else old_out0)
        live_out1 = (live_out if al_num_eq(old_out, new_out) else map_put(live_out, bid, new_out))
        if al_num_eq(old_in, new_in):
            return xa_air_ra_liv_bm_wl_loop(q1, in_wl1, bm_wl_p, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, live_in, live_out1, al_wrap((iters + 1)), max_iters)
        else:
            live_in1 = map_put(live_in, bid, new_in)
            pr = xa_air_ra_liv_bm_q_push(al_vec_ref(preds_vec, bid), q1, in_wl1, bm_wl_p)
            return xa_air_ra_liv_bm_wl_loop(head(pr), tail(pr), bm_wl_p, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, live_in1, live_out1, al_wrap((iters + 1)), max_iters)

# Decodes each block's converged bitmask back into a canonical sorted integer-set list vector.
def xa_air_ra_liv_bm_map_to_vec_loop(i, n, m, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_ra_liv_bm_map_to_vec_loop(al_wrap((i + 1)), n, m, cons(xa_air_ra_bm_to_list(m.get(i)), acc))

# General unbounded-vreg backward liveness solver using sorted integer sets and a bounded FIFO worklist.
def xa_air_ra_liveness_general(mfn, order, max_iters):
    blks = xa_air_ra_mfn_blks(mfn)
    nblks = al_len(blks)
    pre = xa_air_ra_liv_precompute_loop(blks, 0, nblks, None, None, None, None, {})
    use_vec = nth(0, pre)
    def_vec = nth(1, pre)
    param_vec = nth(2, pre)
    ec_vec = nth(3, pre)
    preds_vec = xa_air_ra_liv_preds_vec_loop(0, nblks, nth(4, pre), None)
    init_front = reverse(order)
    init_q = cons(init_front, None)
    init_in_wl = xa_air_ra_wl_set_loop(init_front, {})
    eff_max = (max_iters if (numberp(max_iters) and (max_iters > 0)) else al_wrap((nblks * 32)))
    res = xa_air_ra_liv_wl_loop(init_q, init_in_wl, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, {}, {}, 0, eff_max)
    return [xa_air_ra_liv_map_to_vec_loop(0, nblks, nth(0, res), None), xa_air_ra_liv_map_to_vec_loop(0, nblks, nth(1, res), None), nth(2, res), nth(3, res)]

# Sparse 32-bit chunk-set liveness solver for functions with `> 60` non-negative vregs.
# Accumulates upward-exposed uses into a sparse 32-bit chunk-set, returning `'bad` on negative/non-int vreg IDs.
def xa_air_ra_liv_cs_scan_uses(opnds, def_cs, use_cs):
    if (opnds is None):
        return use_cs
    elif al_eq(use_cs, sym("bad")):
        return sym("bad")
    else:
        v = xa_air_ra_opnd_vid(head(opnds))
        if ((not numberp(v)) or (v < 0)):
            return sym("bad")
        else:
            widx = (v >> 5)
            bit = al_wrap((1 << ((v & 31) & 63)))
            if al_truthy(xa_air_ra_cset_has_p(def_cs, widx, bit)):
                return xa_air_ra_liv_cs_scan_uses(tail(opnds), def_cs, use_cs)
            else:
                return xa_air_ra_liv_cs_scan_uses(tail(opnds), def_cs, (use_cs if al_truthy(xa_air_ra_cset_has_p(use_cs, widx, bit)) else xa_air_ra_cset_add_loop(use_cs, widx, bit, None)))

# Accumulates block definitions into a sparse 32-bit chunk-set, returning `'bad` on negative/non-int vreg IDs.
def xa_air_ra_liv_cs_scan_defs(opnds, def_cs):
    if (opnds is None):
        return def_cs
    else:
        v = xa_air_ra_opnd_vid(head(opnds))
        if ((not numberp(v)) or (v < 0)):
            return sym("bad")
        else:
            return xa_air_ra_liv_cs_scan_defs(tail(opnds), xa_air_ra_cset_add(def_cs, v))

# Computes a block's chunk-set `(use-cs . def-cs)` summary, returning `nil` if any vreg ID is invalid.
def xa_air_ra_liv_cs_blk_ud_insts(minsts, i, n, use_cs, def_cs):
    if (i >= n):
        return cons(use_cs, def_cs)
    else:
        mi = al_vec_ref(minsts, i)
        ucs = xa_air_ra_liv_cs_scan_uses(xa_air_ra_minst_uses(mi), def_cs, use_cs)
        if al_eq(ucs, sym("bad")):
            return None
        else:
            dcs = xa_air_ra_liv_cs_scan_defs(xa_air_ra_minst_defs(mi), def_cs)
            if al_eq(dcs, sym("bad")):
                return None
            else:
                return xa_air_ra_liv_cs_blk_ud_insts(minsts, al_wrap((i + 1)), n, ucs, dcs)

# Encodes a list of non-negative integer IDs into a sparse 32-bit chunk-set, returning `'bad` on invalid entries.
def xa_air_ra_cset_from_list_loop(xs, acc):
    if (xs is None):
        return acc
    else:
        x = head(xs)
        if ((not numberp(x)) or (x < 0)):
            return sym("bad")
        else:
            return xa_air_ra_cset_from_list_loop(tail(xs), xa_air_ra_cset_add(acc, x))

# Encodes outgoing edge-copy source vregs into a sparse 32-bit chunk-set, returning `'bad` on invalid IDs.
def xa_air_ra_liv_cs_ec_srcs(pairs, acc):
    if (pairs is None):
        return acc
    else:
        v = tail(head(pairs))
        if ((not numberp(v)) or (v < 0)):
            return sym("bad")
        else:
            return xa_air_ra_liv_cs_ec_srcs(tail(pairs), xa_air_ra_cset_add(acc, v))

# Builds a per-successor map of edge-copy source chunk-sets, returning `nil` on invalid IDs.
def xa_air_ra_liv_cs_ec_map_loop(ecs, ec_map):
    if (ecs is None):
        return ec_map
    else:
        e = head(ecs)
        sbid = nth(0, e)
        srcs = xa_air_ra_liv_cs_ec_srcs(nth(1, e), None)
        if al_eq(srcs, sym("bad")):
            return None
        else:
            prev = ec_map.get(sbid)
            merged = (srcs if (prev is None) else xa_air_ra_cset_union(prev, srcs))
            return xa_air_ra_liv_cs_ec_map_loop(tail(ecs), map_put(ec_map, sbid, merged))

# Precomputes sparse 32-bit chunk-set use/def/param/edge-copy tables and predecessor lists for multi-word liveness.
def xa_air_ra_liv_cs_precompute_loop(blks, i, nblks, use_acc, def_acc, param_acc, ec_acc, preds_map):
    if (i >= nblks):
        return [xa_air_list_to_vec(reverse(use_acc)), xa_air_list_to_vec(reverse(def_acc)), xa_air_list_to_vec(reverse(param_acc)), xa_air_list_to_vec(reverse(ec_acc)), preds_map]
    else:
        blk = al_vec_ref(blks, i)
        minsts = xa_air_ra_mblk_minsts(blk)
        ud = xa_air_ra_liv_cs_blk_ud_insts(minsts, 0, al_len(minsts), None, None)
        if (ud is None):
            return None
        else:
            p_cs = xa_air_ra_cset_from_list_loop(xa_air_ra_mblk_params(blk), None)
            if al_eq(p_cs, sym("bad")):
                return None
            else:
                ec_map = xa_air_ra_liv_cs_ec_map_loop(xa_air_ra_mblk_edge_copies(blk), {})
                if (ec_map is None):
                    return None
                else:
                    pm1 = xa_air_ra_liv_add_preds(xa_air_ra_mblk_succs(blk), i, nblks, preds_map)
                    return xa_air_ra_liv_cs_precompute_loop(blks, al_wrap((i + 1)), nblks, cons(head(ud), use_acc), cons(tail(ud), def_acc), cons(p_cs, param_acc), cons(ec_map, ec_acc), pm1)

# Evaluates `live-out(B)` via sparse 32-bit chunk-set `diff`/`union` over successor sets.
def xa_air_ra_liv_cs_compute_out(succs, nblks, live_in, param_vec, ec_map, acc):
    if (succs is None):
        return acc
    else:
        s = head(succs)
        if ((s >= 0) and (s < nblks)):
            s_in = live_in.get(s)
            s_params = al_vec_ref(param_vec, s)
            ec_srcs = ec_map.get(s)
            edge_live = xa_air_ra_cset_union(xa_air_ra_cset_diff(s_in, s_params), ec_srcs)
            return xa_air_ra_liv_cs_compute_out(tail(succs), nblks, live_in, param_vec, ec_map, xa_air_ra_cset_union(acc, edge_live))
        else:
            return xa_air_ra_liv_cs_compute_out(tail(succs), nblks, live_in, param_vec, ec_map, acc)

# Backward FIFO worklist solving liveness fixpoints with sparse 32-bit chunk-sets and bounded iterations.
def xa_air_ra_liv_cs_wl_loop(q, in_wl, bm_wl_p, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, live_in, live_out, iters, max_iters):
    if al_truthy(xa_air_ra_q_empty_p(q)):
        return [live_in, live_out, iters, None]
    elif ((max_iters > 0) and (iters >= max_iters)):
        return [live_in, live_out, iters, True]
    else:
        pop = xa_air_ra_q_pop(q)
        bid = head(pop)
        q1 = tail(pop)
        in_wl1 = (xa_air_ra_bm_andnot(in_wl, al_wrap((1 << (bid & 63)))) if al_truthy(bm_wl_p) else map_del(in_wl, bid))
        blk = al_vec_ref(blks, bid)
        succs = xa_air_ra_mblk_succs(blk)
        ec_map = al_vec_ref(ec_vec, bid)
        new_out = xa_air_ra_liv_cs_compute_out(succs, nblks, live_in, param_vec, ec_map, None)
        new_in = xa_air_ra_cset_union(al_vec_ref(use_vec, bid), xa_air_ra_cset_diff(new_out, al_vec_ref(def_vec, bid)))
        old_in = live_in.get(bid)
        old_out = live_out.get(bid)
        live_out1 = (live_out if al_truthy(xa_air_ra_cset_eq_p(old_out, new_out)) else map_put(live_out, bid, new_out))
        if al_truthy(xa_air_ra_cset_eq_p(old_in, new_in)):
            return xa_air_ra_liv_cs_wl_loop(q1, in_wl1, bm_wl_p, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, live_in, live_out1, al_wrap((iters + 1)), max_iters)
        else:
            live_in1 = map_put(live_in, bid, new_in)
            pr = xa_air_ra_liv_bm_q_push(al_vec_ref(preds_vec, bid), q1, in_wl1, bm_wl_p)
            return xa_air_ra_liv_cs_wl_loop(head(pr), tail(pr), bm_wl_p, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, live_in1, live_out1, al_wrap((iters + 1)), max_iters)

# Decodes each block's converged sparse 32-bit chunk-set back into a canonical sorted integer-set list vector.
def xa_air_ra_liv_cs_map_to_vec_loop(i, n, m, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_ra_liv_cs_map_to_vec_loop(al_wrap((i + 1)), n, m, cons(xa_air_ra_cset_to_list(m.get(i)), acc))

# Sparse 32-bit chunk-set backward liveness solver falling back to `xa-air-ra-liveness-general` on invalid vreg IDs.
def xa_air_ra_liveness_chunked(mfn, order, max_iters):
    blks = xa_air_ra_mfn_blks(mfn)
    nblks = al_len(blks)
    cs_pre = xa_air_ra_liv_cs_precompute_loop(blks, 0, nblks, None, None, None, None, {})
    if (cs_pre is None):
        return xa_air_ra_liveness_general(mfn, order, max_iters)
    else:
        use_vec = nth(0, cs_pre)
        def_vec = nth(1, cs_pre)
        param_vec = nth(2, cs_pre)
        ec_vec = nth(3, cs_pre)
        preds_vec = xa_air_ra_liv_preds_vec_loop(0, nblks, nth(4, cs_pre), None)
        init_front = reverse(order)
        init_q = cons(init_front, None)
        bm_wl_p = al_bool((nblks <= 60))
        init_in_wl = ((lambda b0: (xa_air_ra_wl_set_loop(init_front, {}) if (b0 < 0) else b0))(xa_air_ra_bm_from_list_loop(init_front, 0)) if al_truthy(bm_wl_p) else xa_air_ra_wl_set_loop(init_front, {}))
        eff_bm_wl_p = (numberp(init_in_wl) if al_truthy(bm_wl_p) else None)
        eff_max = (max_iters if (numberp(max_iters) and (max_iters > 0)) else al_wrap((nblks * 32)))
        res = xa_air_ra_liv_cs_wl_loop(init_q, init_in_wl, eff_bm_wl_p, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, {}, {}, 0, eff_max)
        return [xa_air_ra_liv_cs_map_to_vec_loop(0, nblks, nth(0, res), None), xa_air_ra_liv_cs_map_to_vec_loop(0, nblks, nth(1, res), None), nth(2, res), nth(3, res)]

# Top-level liveness entry point dispatching to the 60-bit single-word solver (`<= 60` vregs), else the sparse 32-bit chunk-set solver.
def xa_air_ra_liveness(mfn, order, max_iters):
    blks = xa_air_ra_mfn_blks(mfn)
    nblks = al_len(blks)
    vregs = xa_air_ra_mfn_vregs(mfn)
    nv = al_len(vregs)
    if al_num_eq(nblks, 0):
        return [[], [], 0, None]
    else:
        bm_pre = (xa_air_ra_liv_bm_precompute_loop(blks, 0, nblks, None, None, None, None, {}) if ((nv <= 60) and al_truthy(xa_air_ra_liv_vregs_bm_ok_p(vregs, 0, nv))) else None)
        if (bm_pre is None):
            return xa_air_ra_liveness_chunked(mfn, order, max_iters)
        else:
            use_vec = nth(0, bm_pre)
            def_vec = nth(1, bm_pre)
            param_vec = nth(2, bm_pre)
            ec_vec = nth(3, bm_pre)
            preds_vec = xa_air_ra_liv_preds_vec_loop(0, nblks, nth(4, bm_pre), None)
            init_front = reverse(order)
            init_q = cons(init_front, None)
            bm_wl_p = al_bool((nblks <= 60))
            init_in_wl = ((lambda b0: (xa_air_ra_wl_set_loop(init_front, {}) if (b0 < 0) else b0))(xa_air_ra_bm_from_list_loop(init_front, 0)) if al_truthy(bm_wl_p) else xa_air_ra_wl_set_loop(init_front, {}))
            eff_bm_wl_p = (numberp(init_in_wl) if al_truthy(bm_wl_p) else None)
            eff_max = (max_iters if (numberp(max_iters) and (max_iters > 0)) else al_wrap((nblks * 32)))
            res = xa_air_ra_liv_bm_wl_loop(init_q, init_in_wl, eff_bm_wl_p, blks, nblks, use_vec, def_vec, param_vec, ec_vec, preds_vec, {}, {}, 0, eff_max)
            return [xa_air_ra_liv_bm_map_to_vec_loop(0, nblks, nth(0, res), None), xa_air_ra_liv_bm_map_to_vec_loop(0, nblks, nth(1, res), None), nth(2, res), nth(3, res)]

# Accessor for the virtual register ID of a live interval.
def xa_air_ra_iv_vid(iv):
    return iv[0]

# Accessor for the normalized representation string of a live interval.
def xa_air_ra_iv_rep(iv):
    return iv[1]

# Accessor for the first linear program position where the interval is live (`-1` if unreferenced).
def xa_air_ra_iv_start(iv):
    return iv[2]

# Accessor for the last linear program position where the interval is live.
def xa_air_ra_iv_end(iv):
    return iv[3]

# Accessor for whether the interval strictly spans at least one GC safepoint position.
def xa_air_ra_iv_crosses_sp(iv):
    return iv[4]

# Accessor for whether the interval strictly spans at least one call position.
def xa_air_ra_iv_crosses_call(iv):
    return iv[5]

# Accessor for the interval's first fixed physical-register preference hint, or `nil`.
def xa_air_ra_iv_fixed(iv):
    return iv[6]

# Accessor for the source vreg ID that this interval prefers to coalesce with for two-address ops.
def xa_air_ra_iv_tied(iv):
    return iv[7]

# Accessor for the positive arena region ID where this vreg was defined, used for arena-exit scrubbing.
def xa_air_ra_iv_arena_born(iv):
    return iv[8]

# Accessor for whether this vreg must reside in a stack slot (e.g. catch-handler live-in).
def xa_air_ra_iv_must_spill(iv):
    return iv[9]

# Accessor for the hole-aware crossed positions (calls, safepoints and clobbering instructions the vreg stays live
# across, ascending), or the symbol `span` when only the linear span is known (fast allocator, older records).
def xa_air_ra_iv_xp(iv):
    if (al_len(iv) > 11):
        return iv[11]
    else:
        return sym("span")

# Accessor for the vregs edge-copied into this interval's block parameter (its copy sources), or nil.
def xa_air_ra_iv_ein(iv):
    if (al_len(iv) > 12):
        return iv[12]
    else:
        return None

# Accessor for the block parameters this interval's vreg is edge-copied into, or nil.
def xa_air_ra_iv_eout(iv):
    if (al_len(iv) > 13):
        return iv[13]
    else:
        return None

# Accessor for the list of all built live intervals inside an `ra-ivinfo` bundle.
def xa_air_ra_ivinfo_ivs(info):
    return info[1]

# Accessor for the list of `(start . end)` hardware condition-flag live ranges.
def xa_air_ra_ivinfo_flag_ranges(info):
    return info[2]

# Accessor for the ordered list of linear safepoint instruction positions.
def xa_air_ra_ivinfo_safepoints(info):
    return info[3]

# Accessor for the ordered list of linear non-tail call instruction positions.
def xa_air_ra_ivinfo_calls(info):
    return info[4]

# Accessor for explicit `(pos . reg-list)` clobber records collected during interval numbering.
def xa_air_ra_ivinfo_clobbers(info):
    return info[5]

# Accessor for `(ae-pos res-vids closing-rid)` descriptors driving arena-exit root scrubbing.
def xa_air_ra_ivinfo_arena_exits(info):
    return info[6]

# Accessor for the map from block ID to `(blk-start . blk-end)` linear position bounds.
def xa_air_ra_ivinfo_blk_spans(info):
    return info[7]

# Accessor for the set map of vregs forced to spill due to catch-handler live-in requirements.
def xa_air_ra_ivinfo_must_spill_m(info):
    return info[8]

# Accessor for linear positions where a MIR op illegally clobbers live hardware flags.
def xa_air_ra_ivinfo_flag_clobs(info):
    return info[9]

# Accessor for the ascending cold-safepoint positions (nil for bundles built before the full interval walk).
def xa_air_ra_ivinfo_csps(info):
    if (al_len(info) > 10):
        return info[10]
    else:
        return None

# Assign unique deterministic integer region IDs (1, 2, ...) to each arena-enter site (bid . idx)
# Packs a `(bid, inst-idx)` arena-enter coordinate into a unique integer map key.
def xa_air_ra_arena_id_key(bid, idx):
    return al_wrap((al_wrap((bid * 65536)) + idx))

# Scans one block's instructions and assigns sequential positive region IDs to each `h.arena.enter` site.
def xa_air_ra_assign_arena_ids_insts(minsts, i, n, bid, next_rid, id_map):
    if (i >= n):
        return cons(next_rid, id_map)
    else:
        fl = xa_air_ra_minst_flags(al_vec_ref(minsts, i))
        if (not al_num_eq((fl & 16), 0)):
            return xa_air_ra_assign_arena_ids_insts(minsts, al_wrap((i + 1)), n, bid, al_wrap((next_rid + 1)), map_put(id_map, xa_air_ra_arena_id_key(bid, i), next_rid))
        else:
            return xa_air_ra_assign_arena_ids_insts(minsts, al_wrap((i + 1)), n, bid, next_rid, id_map)

# Assigns deterministic integer arena region IDs across all blocks of a MIR function.
def xa_air_ra_assign_arena_ids_blks(blks, i, n, next_rid, id_map):
    if (i >= n):
        return id_map
    else:
        blk = al_vec_ref(blks, i)
        minsts = xa_air_ra_mblk_minsts(blk)
        r = xa_air_ra_assign_arena_ids_insts(minsts, 0, al_len(minsts), i, next_rid, id_map)
        return xa_air_ra_assign_arena_ids_blks(blks, al_wrap((i + 1)), n, head(r), tail(r))

# Forward CFG propagation of explicit arena region stack (list of enclosing rid ints, innermost at car)
# Steps the enclosing arena region stack through a block's `h.arena.enter` pushes and `h.arena.exit` pops.
def xa_air_ra_arena_blk_delta_stk(minsts, i, n, bid, id_map, stk):
    if (i >= n):
        return stk
    else:
        fl = xa_air_ra_minst_flags(al_vec_ref(minsts, i))
        if (not al_num_eq((fl & 16), 0)):
            rid0 = id_map.get(xa_air_ra_arena_id_key(bid, i))
            rid = (1 if (rid0 is None) else rid0)
            return xa_air_ra_arena_blk_delta_stk(minsts, al_wrap((i + 1)), n, bid, id_map, cons(rid, stk))
        elif (not al_num_eq((fl & 32), 0)):
            return xa_air_ra_arena_blk_delta_stk(minsts, al_wrap((i + 1)), n, bid, id_map, (tail(stk) if pairp(stk) else None))
        else:
            return xa_air_ra_arena_blk_delta_stk(minsts, al_wrap((i + 1)), n, bid, id_map, stk)

# Propagates a block's exit arena stack to unvisited CFG successors on the BFS queue.
def xa_air_ra_arena_prop_succs(succs, out_stk, nblks, arena_in, q, vis):
    if (succs is None):
        return [arena_in, q, vis]
    else:
        s = head(succs)
        if ((s >= 0) and (s < nblks) and (not (s in vis))):
            return xa_air_ra_arena_prop_succs(tail(succs), out_stk, nblks, map_put(arena_in, s, out_stk), xa_air_ra_q_push(s, q), map_put(vis, s, True))
        else:
            return xa_air_ra_arena_prop_succs(tail(succs), out_stk, nblks, arena_in, q, vis)

# Forward CFG BFS computing each reachable block's entry arena region stack.
def xa_air_ra_arena_wl_loop(q, vis, blks, nblks, id_map, arena_in):
    if al_truthy(xa_air_ra_q_empty_p(q)):
        return arena_in
    else:
        pop = xa_air_ra_q_pop(q)
        bid = head(pop)
        q1 = tail(pop)
        blk = al_vec_ref(blks, bid)
        in_stk = arena_in.get(bid)
        minsts = xa_air_ra_mblk_minsts(blk)
        out_stk = xa_air_ra_arena_blk_delta_stk(minsts, 0, al_len(minsts), bid, id_map, in_stk)
        res = xa_air_ra_arena_prop_succs(xa_air_ra_mblk_succs(blk), out_stk, nblks, arena_in, q1, vis)
        return xa_air_ra_arena_wl_loop(nth(1, res), nth(2, res), blks, nblks, id_map, nth(0, res))

# Builds the `(id-map . arena-in)` arena region context needed to tag arena-born vregs and exit sites.
def xa_air_ra_compute_arena_cfg(blks, order):
    nblks = al_len(blks)
    if al_num_eq(nblks, 0):
        return cons({}, {})
    else:
        id_map = xa_air_ra_assign_arena_ids_blks(blks, 0, nblks, 1, {})
        if al_num_eq(al_len(id_map), 0):
            return cons(id_map, {})
        else:
            init_q = xa_air_ra_q_push(0, cons(None, None))
            init_vis = map_put({}, 0, True)
            arena_in = xa_air_ra_arena_wl_loop(init_q, init_vis, blks, nblks, id_map, map_put({}, 0, None))
            return cons(id_map, arena_in)

# Marks non-parameter vregs live-in to any catch handler block as must-spill so unwinding restores them safely.
def xa_air_ra_compute_must_spill_loop(blks, ord, live_in, m):
    if (ord is None):
        return m
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        if al_truthy(xa_air_ra_mblk_handler_p(blk)):
            lin = al_vec_ref(live_in, bid)
            ps = xa_air_ra_iset_from_list(xa_air_ra_mblk_params(blk))
            nonp = xa_air_ra_iset_diff(lin, ps)
            return xa_air_ra_compute_must_spill_loop(blks, tail(ord), live_in, xa_air_ra_wl_set_loop(nonp, m))
        else:
            return xa_air_ra_compute_must_spill_loop(blks, tail(ord), live_in, m)

# Widens a vreg's `[start, end]` linear span to include `pos`, initializing it if first seen.
def xa_air_ra_iv_extend_span(vid: int, pos: int, spans: XaAirRaSpanMap) -> XaAirRaSpanMap:
    sp = spans.get(vid)
    if (sp is None):
        return map_put(spans, vid, cons(pos, pos))
    else:
        s0 = head(sp)
        e0 = tail(sp)
        if ((pos >= s0) and (pos <= e0)):
            return spans
        else:
            return map_put(spans, vid, cons(xa_air_ra_min2(s0, pos), xa_air_ra_max2(e0, pos)))

# Widens a vreg's `[start, end]` linear span to cover `[lo, hi]`, initializing it if first seen.
def xa_air_ra_iv_extend_range(vid: int, lo: int, hi: int, spans: XaAirRaSpanMap) -> XaAirRaSpanMap:
    sp = spans.get(vid)
    if (sp is None):
        return map_put(spans, vid, cons(lo, hi))
    else:
        s0 = head(sp)
        e0 = tail(sp)
        if ((s0 <= lo) and (e0 >= hi)):
            return spans
        else:
            return map_put(spans, vid, cons(xa_air_ra_min2(s0, lo), xa_air_ra_max2(e0, hi)))

# Extends linear spans across `[lo, hi]` for every vreg ID in a list.
def xa_air_ra_iv_extend_vids_range(vids: XaAirRaIset, lo: int, hi: int, spans: XaAirRaSpanMap) -> XaAirRaSpanMap:
    if (vids is None):
        return spans
    else:
        return xa_air_ra_iv_extend_vids_range(tail(vids), lo, hi, xa_air_ra_iv_extend_range(head(vids), lo, hi, spans))

# Records a vreg's span start at its first sighting; the forward interval walk visits positions in non-decreasing
# order, so the first sighting is the minimum (span ends are found by the reverse pass `xa-air-ra-iv-rev-blks`).
def xa_air_ra_iv_note_start(vid: int, pos: int, starts: XaAirRaIntMap) -> XaAirRaIntMap:
    if (vid in starts):
        return starts
    else:
        return map_put(starts, vid, pos)

# Start update for an early-clobber def at `ipos`: the only event that can sit below an already-recorded start,
# namely a normal def (`ipos+1`) of the same vreg listed earlier in the same instruction; keeps the minimum.
def xa_air_ra_iv_note_start_min(vid, pos, starts):
    cur = starts.get(vid)
    if ((cur is None) or (pos < cur)):
        return map_put(starts, vid, pos)
    else:
        return starts

# Records span starts for every vreg ID in a list (such as block live-in or live-out sets) at `pos`.
def xa_air_ra_iv_note_start_vids(vids: XaAirRaIset, pos: int, starts: XaAirRaIntMap) -> XaAirRaIntMap:
    if (vids is None):
        return starts
    else:
        return xa_air_ra_iv_note_start_vids(tail(vids), pos, xa_air_ra_iv_note_start(head(vids), pos, starts))

# Records span starts for an instruction's use operands at `ipos` and first fixed-register preferences.
def xa_air_ra_iv_extend_uses(uses, ipos, spans, fixed_m):
    if (uses is None):
        return cons(spans, fixed_m)
    else:
        u = head(uses)
        vid = xa_air_ra_opnd_vid(u)
        con = xa_air_ra_opnd_con(u)
        sp1 = xa_air_ra_iv_note_start(vid, ipos, spans)
        fm1 = (map_put(fixed_m, vid, nth(1, con)) if (pairp(con) and al_eq(head(con), sym("fixed")) and (not (vid in fixed_m))) else fixed_m)
        return xa_air_ra_iv_extend_uses(tail(uses), ipos, sp1, fm1)

# Records span starts for def operands (at `ipos` for early-clobber, `ipos+1` otherwise) plus fixed, tied, and arena metadata.
def xa_air_ra_iv_extend_defs(defs, uses, ipos, cur_rid, spans, fixed_m, tied_m, arena_m):
    if (defs is None):
        return [spans, fixed_m, tied_m, arena_m]
    else:
        d = head(defs)
        vid = xa_air_ra_opnd_vid(d)
        con = xa_air_ra_opnd_con(d)
        dpos = (ipos if al_eq(con, sym("early")) else al_wrap((ipos + 1)))
        sp1 = (xa_air_ra_iv_note_start_min(vid, dpos, spans) if al_eq(con, sym("early")) else xa_air_ra_iv_note_start(vid, dpos, spans))
        fm1 = (map_put(fixed_m, vid, nth(1, con)) if (pairp(con) and al_eq(head(con), sym("fixed")) and (not (vid in fixed_m))) else fixed_m)
        tm1 = ((lambda uidx: (map_put(tied_m, vid, xa_air_ra_opnd_vid(nth(uidx, uses))) if (numberp(uidx) and (uidx >= 0) and (uidx < xa_list_len(uses))) else tied_m))(nth(1, con)) if (pairp(con) and al_eq(head(con), sym("tied")) and pairp(tail(con))) else tied_m)
        am1 = (map_put(arena_m, vid, cur_rid) if (not (cur_rid is None)) else arena_m)
        return xa_air_ra_iv_extend_defs(tail(defs), uses, ipos, cur_rid, sp1, fm1, tm1, am1)

# Tags a block's formal parameter vregs with the innermost enclosing arena region ID active on block entry.
def xa_air_ra_iv_mark_vids_arena(vids, rid, arena_m):
    if ((vids is None) or (rid is None)):
        return arena_m
    else:
        return xa_air_ra_iv_mark_vids_arena(tail(vids), rid, map_put(arena_m, head(vids), rid))

# Linearly numbers one block's instructions (2 slots per inst) while tracking spans, flag ranges/clobbers, safepoints,
# calls, cold safepoints, hole-aware crossing metadata, and arena exits in a single pass.
def xa_air_ra_iv_walk_insts(minsts, i, n, blk_start, bid, id_map, astk, spans, fixed_m, tied_m, arena_m, flag_open, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, csp_acc, xp_pos_acc, xp_bid_acc, xp_kind_acc, blk_has_xp):
    if (i >= n):
        blk_end = al_wrap((blk_start + al_wrap((2 * al_wrap((n + 1))))))
        fr_acc1 = (fr_acc if (flag_open is None) else cons(cons(flag_open, blk_end), fr_acc))
        return [blk_end, spans, fixed_m, tied_m, arena_m, fr_acc1, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, csp_acc, xp_pos_acc, xp_bid_acc, xp_kind_acc, blk_has_xp]
    else:
        ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))))
        mi = al_vec_ref(minsts, i)
        uses = xa_air_ra_minst_uses(mi)
        defs = xa_air_ra_minst_defs(mi)
        clobs = xa_air_ra_minst_clobbers(mi)
        fl = xa_air_ra_minst_flags(mi)
        tcall_p = (None if al_num_eq((fl & 3), 0) else xa_air_v_tailcall_op_p(xa_air_ra_minst_op(mi)))
        csp_p = al_bool((not al_num_eq((fl & 256), 0)))
        sp_p = (al_bool((not al_truthy(tcall_p))) and (al_bool((not al_truthy(csp_p))) and al_bool((not al_num_eq((fl & 1), 0)))))
        call_p = (al_bool((not al_truthy(tcall_p))) and al_bool((not al_num_eq((fl & 2), 0))))
        fdef_p = al_bool((not al_num_eq((fl & 4), 0)))
        fuse_p = al_bool((not al_num_eq((fl & 8), 0)))
        aenter_p = al_bool((not al_num_eq((fl & 16), 0)))
        aexit_p = al_bool((not al_num_eq((fl & 32), 0)))
        fclob_acc1 = (cons(ipos, fclob_acc) if ((not (flag_open is None)) and (not al_truthy(fuse_p)) and (al_truthy(fdef_p) or al_truthy(call_p) or al_truthy(xa_air_ra_in_list_p("flags", clobs)))) else fclob_acc)
        fr_acc1 = (cons(cons(flag_open, ipos), fr_acc) if (al_truthy(fuse_p) and (not (flag_open is None))) else fr_acc)
        flag_open1 = (ipos if al_truthy(fdef_p) else (None if al_truthy(fuse_p) else flag_open))
        closing_rid = (head(astk) if (al_truthy(aexit_p) and pairp(astk)) else None)
        astk_after_exit = (tail(astk) if (al_truthy(aexit_p) and pairp(astk)) else astk)
        def_rid = (head(astk_after_exit) if pairp(astk_after_exit) else None)
        ur = (None if (uses is None) else xa_air_ra_iv_extend_uses(uses, ipos, spans, fixed_m))
        sp1 = (spans if (uses is None) else head(ur))
        fm1 = (fixed_m if (uses is None) else tail(ur))
        dr = (None if (defs is None) else xa_air_ra_iv_extend_defs(defs, uses, ipos, def_rid, sp1, fm1, tied_m, arena_m))
        sp2 = (sp1 if (defs is None) else dr[0])
        fm2 = (fm1 if (defs is None) else dr[1])
        tm2 = (xa_air_ra_iv_copy_hint(xa_air_ra_minst_op(mi), uses, defs, dr[2]) if (pairp(defs) and (tail(defs) is None) and pairp(uses) and (tail(uses) is None)) else (tied_m if (defs is None) else dr[2]))
        am2 = (arena_m if (defs is None) else dr[3])
        astk_next = ((lambda rid0: (lambda rid: cons(rid, astk_after_exit))((1 if (rid0 is None) else rid0)))(id_map.get(xa_air_ra_arena_id_key(bid, i))) if al_truthy(aenter_p) else astk_after_exit)
        sp_acc1 = (cons(ipos, sp_acc) if al_truthy(sp_p) else sp_acc)
        call_acc1 = (cons(ipos, call_acc) if al_truthy(call_p) else call_acc)
        clob_acc1 = (clob_acc if (clobs is None) else cons(cons(ipos, clobs), clob_acc))
        ae_acc1 = (cons([ipos, xa_air_ra_liv_opnds_vids(defs, None), closing_rid], ae_acc) if al_truthy(aexit_p) else ae_acc)
        csp_acc1 = (cons(ipos, csp_acc) if al_truthy(csp_p) else csp_acc)
        xp_p = (sp_p if al_truthy(sp_p) else (call_p if al_truthy(call_p) else (csp_p if al_truthy(csp_p) else al_bool((not (clobs is None))))))
        xp_pos_acc1 = (cons(ipos, xp_pos_acc) if al_truthy(xp_p) else xp_pos_acc)
        xp_bid_acc1 = (cons(bid, xp_bid_acc) if al_truthy(xp_p) else xp_bid_acc)
        xp_kind_acc1 = (cons((((1 if al_truthy(sp_p) else 0) | (2 if al_truthy(call_p) else 0)) | (4 if al_truthy(csp_p) else 0)), xp_kind_acc) if al_truthy(xp_p) else xp_kind_acc)
        blk_has_xp1 = (blk_has_xp if al_truthy(blk_has_xp) else xp_p)
        return xa_air_ra_iv_walk_insts(minsts, al_wrap((i + 1)), n, blk_start, bid, id_map, astk_next, sp2, fm2, tm2, am2, flag_open1, fr_acc1, sp_acc1, call_acc1, clob_acc1, ae_acc1, fclob_acc1, csp_acc1, xp_pos_acc1, xp_bid_acc1, xp_kind_acc1, blk_has_xp1)

# Returns true for AIR-L ops that only re-type a register (the backend lowers them to a move or nothing).
def xa_air_ra_copy_op_p(op):
    return (al_bool((al_len(op) >= 10)) and (al_bool(al_num_eq(al_at(op, 0), 108)) and (al_equal(op, "l.i64.to.ptr") or (al_equal(op, "l.ptr.to.i64") or (al_equal(op, "l.val.bits") or al_equal(op, "l.val.from.i64"))))))

# Records a coalescing preference for a re-typing op with one def and one use: the def prefers the source's
# register, which linear scan can reuse when the source's interval ends at this instruction (no move).
def xa_air_ra_iv_copy_hint(op, uses, defs, tied_m):
    if (pairp(defs) and (tail(defs) is None) and pairp(uses) and (tail(uses) is None) and al_truthy(xa_air_ra_copy_op_p(op))):
        dv = xa_air_ra_opnd_vid(head(defs))
        uv = xa_air_ra_opnd_vid(head(uses))
        if (numberp(dv) and numberp(uv) and (uv >= 0) and (not (dv in tied_m))):
            return map_put(tied_m, dv, uv)
        else:
            return tied_m
    else:
        return tied_m

# Walks blocks in RPO order to assign linear positions and accumulate span starts, instruction metadata,
# crossing positions, and edge-copy partner maps in a single pass.
def xa_air_ra_iv_walk_blks(ord, blks, live_in, live_out, id_map, arena_in, has_arena_in, single_blk_p, cur_pos, spans, fixed_m, tied_m, arena_m, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, blk_spans, csp_acc, xp_pos_acc, xp_bid_acc, xp_kind_acc, xp_blks, ein_m, eout_m):
    if (ord is None):
        return [spans, fixed_m, tied_m, arena_m, reverse(fr_acc), reverse(sp_acc), reverse(call_acc), reverse(clob_acc), reverse(ae_acc), reverse(fclob_acc), blk_spans, reverse(csp_acc), reverse(xp_pos_acc), reverse(xp_bid_acc), reverse(xp_kind_acc), xp_blks, (None if al_truthy(single_blk_p) else cons(ein_m, eout_m))]
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        blk_start = cur_pos
        in_vids = al_vec_ref(live_in, bid)
        params = xa_air_ra_mblk_params(blk)
        minsts = xa_air_ra_mblk_minsts(blk)
        astk = (arena_in.get(bid) if al_truthy(has_arena_in) else None)
        in_rid = (head(astk) if pairp(astk) else None)
        sp0 = xa_air_ra_iv_note_start_vids(in_vids, blk_start, spans)
        sp1 = xa_air_ra_iv_note_start_vids(params, blk_start, sp0)
        am0 = xa_air_ra_iv_mark_vids_arena(params, in_rid, arena_m)
        wres = xa_air_ra_iv_walk_insts(minsts, 0, al_len(minsts), blk_start, bid, id_map, astk, sp1, fixed_m, tied_m, am0, None, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, csp_acc, xp_pos_acc, xp_bid_acc, xp_kind_acc, None)
        blk_end = wres[0]
        sp2 = wres[1]
        bs1 = map_put(blk_spans, bid, cons(blk_start, blk_end))
        xp_blks1 = (map_put(xp_blks, bid, True) if al_truthy(wres[15]) else xp_blks)
        ecs = (None if al_truthy(single_blk_p) else xa_air_ra_mblk_edge_copies(blk))
        ecr = (None if (ecs is None) else xa_air_ra_ec_partner_ecs(ecs, ein_m, eout_m))
        ein1 = (ein_m if (ecs is None) else head(ecr))
        eout1 = (eout_m if (ecs is None) else tail(ecr))
        return xa_air_ra_iv_walk_blks(tail(ord), blks, live_in, live_out, id_map, arena_in, has_arena_in, single_blk_p, blk_end, sp2, wres[2], wres[3], wres[4], wres[5], wres[6], wres[7], wres[8], wres[9], wres[10], bs1, wres[11], wres[12], wres[13], wres[14], xp_blks1, ein1, eout1)

# Records a vreg's span end at its first sighting in the reverse walk (= its last forward position).
def xa_air_ra_iv_note_end(vid, pos, ends):
    if (vid in ends):
        return ends
    else:
        return map_put(ends, vid, pos)

# Reverse-walk span ends for every vreg ID in a list at `pos`.
def xa_air_ra_iv_note_end_vids(vids, pos, ends):
    if (vids is None):
        return ends
    else:
        return xa_air_ra_iv_note_end_vids(tail(vids), pos, xa_air_ra_iv_note_end(head(vids), pos, ends))

# Reverse-walk span ends for MIR operands sitting at `pos` (instruction uses).
def xa_air_ra_iv_note_end_uses(uses, pos, ends):
    if (uses is None):
        return ends
    else:
        return xa_air_ra_iv_note_end_uses(tail(uses), pos, xa_air_ra_iv_note_end(xa_air_ra_opnd_vid(head(uses)), pos, ends))

# Simultaneously records span ends and per-block last-use positions for MIR use operands.
def xa_air_ra_iv_note_end_uses_lu(uses, pos, ends, lu):
    if (uses is None):
        return cons(ends, lu)
    else:
        vid = xa_air_ra_opnd_vid(head(uses))
        return xa_air_ra_iv_note_end_uses_lu(tail(uses), pos, (ends if (vid in ends) else map_put(ends, vid, pos)), (lu if (vid in lu) else map_put(lu, vid, pos)))

# Reverse-walk end update for a normal def at `ipos+1`: the only event that can sit above an already-recorded end,
# namely an early-clobber def (`ipos`) of the same vreg listed earlier in the same instruction; keeps the maximum.
def xa_air_ra_iv_note_end_max(vid, pos, ends):
    cur = ends.get(vid)
    if (cur is None):
        return map_put(ends, vid, pos)
    elif (cur < pos):
        return map_put(ends, vid, pos)
    else:
        return ends

# Reverse-walk span ends for def operands (`ipos` for early-clobber, `ipos+1` otherwise).
def xa_air_ra_iv_note_end_defs(defs, ipos, ends):
    if (defs is None):
        return ends
    else:
        d = head(defs)
        return xa_air_ra_iv_note_end_defs(tail(defs), ipos, (xa_air_ra_iv_note_end(xa_air_ra_opnd_vid(d), ipos, ends) if al_eq(xa_air_ra_opnd_con(d), sym("early")) else xa_air_ra_iv_note_end_max(xa_air_ra_opnd_vid(d), al_wrap((ipos + 1)), ends)))

# Visits one block's instructions last-to-first (defs before uses) recording span ends.
def xa_air_ra_iv_rev_insts(minsts, i, blk_start, ends):
    if (i < 0):
        return ends
    else:
        ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))))
        mi = al_vec_ref(minsts, i)
        defs = xa_air_ra_minst_defs(mi)
        uses = xa_air_ra_minst_uses(mi)
        e1 = (ends if (defs is None) else xa_air_ra_iv_note_end_defs(defs, ipos, ends))
        return xa_air_ra_iv_rev_insts(minsts, al_wrap((i - 1)), blk_start, (e1 if (uses is None) else xa_air_ra_iv_note_end_uses(uses, ipos, e1)))

# Visits one xp-bearing block's instructions last-to-first, recording span ends AND per-block last-use map `lu`.
def xa_air_ra_iv_rev_insts_lu(minsts, i, blk_start, ends, lu):
    if (i < 0):
        return cons(ends, lu)
    else:
        ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))))
        mi = al_vec_ref(minsts, i)
        defs = xa_air_ra_minst_defs(mi)
        uses = xa_air_ra_minst_uses(mi)
        e1 = (ends if (defs is None) else xa_air_ra_iv_note_end_defs(defs, ipos, ends))
        if (uses is None):
            return xa_air_ra_iv_rev_insts_lu(minsts, al_wrap((i - 1)), blk_start, e1, lu)
        else:
            r = xa_air_ra_iv_note_end_uses_lu(uses, ipos, e1, lu)
            return xa_air_ra_iv_rev_insts_lu(minsts, al_wrap((i - 1)), blk_start, head(r), tail(r))

# Reverse of the forward interval walk over `rord` (reversed block order): records each vreg's max position in `ends`
# and builds per-block last-use maps in `lu-m` for blocks containing interesting crossing positions in the same walk.
def xa_air_ra_iv_rev_blks(rord, blks, live_in, live_out, blk_spans, xp_blks, ends, lu_m):
    if (rord is None):
        return cons(ends, lu_m)
    else:
        bid = head(rord)
        blk = al_vec_ref(blks, bid)
        bs = blk_spans.get(bid)
        blk_start = head(bs)
        blk_end = tail(bs)
        lo = al_vec_ref(live_out, bid)
        minsts = xa_air_ra_mblk_minsts(blk)
        e1 = xa_air_ra_iv_note_end_vids(lo, blk_end, ends)
        if (bid in xp_blks):
            lu0 = xa_air_ra_xp_note_vids(lo, blk_end, {})
            ir = xa_air_ra_iv_rev_insts_lu(minsts, al_wrap((al_len(minsts) - 1)), blk_start, e1, lu0)
            e3 = xa_air_ra_iv_note_end_vids(xa_air_ra_mblk_params(blk), al_wrap((blk_start + 1)), head(ir))
            return xa_air_ra_iv_rev_blks(tail(rord), blks, live_in, live_out, blk_spans, xp_blks, e3, map_put(lu_m, bid, tail(ir)))
        else:
            e2 = xa_air_ra_iv_rev_insts(minsts, al_wrap((al_len(minsts) - 1)), blk_start, e1)
            e3 = xa_air_ra_iv_note_end_vids(xa_air_ra_mblk_params(blk), al_wrap((blk_start + 1)), e2)
            return xa_air_ra_iv_rev_blks(tail(rord), blks, live_in, live_out, blk_spans, xp_blks, e3, lu_m)

# Extends each vreg's span end in `ends` to at least `hi` for loop back-edge hole closing.
def xa_air_ra_iv_extend_vids_end(vids: XaAirRaIset, hi: int, ends: XaAirRaIntMap) -> XaAirRaIntMap:
    if (vids is None):
        return ends
    else:
        vid = head(vids)
        cur = ends.get(vid)
        ends1 = (map_put(ends, vid, hi) if ((cur is None) or (cur < hi)) else ends)
        return xa_air_ra_iv_extend_vids_end(tail(vids), hi, ends1)

# Drops a block's own parameters from its live-in list: liveness reports a parameter used in its block as
# live-in (no instruction defines it), but the parameter is born at the block start, not carried around the loop.
def xa_air_ra_iv_drop_params(vids, params, acc):
    if (vids is None):
        return reverse(acc)
    elif al_truthy(xa_air_ra_in_list_p(head(vids), params)):
        return xa_air_ra_iv_drop_params(tail(vids), params, acc)
    else:
        return xa_air_ra_iv_drop_params(tail(vids), params, cons(head(vids), acc))

# Extends all vregs live-in to a loop header (other than its own parameters) through the latch end `src-end`
# (their starts are already `<= s-start` from the forward walk of the header's live-in set).
def xa_air_ra_iv_backedge_succs(succs, src_end, blks, blk_spans, live_in, ends):
    if (succs is None):
        return ends
    else:
        sbid = head(succs)
        sh = blk_spans.get(sbid)
        if (sh is None):
            return xa_air_ra_iv_backedge_succs(tail(succs), src_end, blks, blk_spans, live_in, ends)
        else:
            s_start = head(sh)
            if (s_start <= src_end):
                sparams = xa_air_ra_mblk_params(al_vec_ref(blks, sbid))
                s_in0 = al_vec_ref(live_in, sbid)
                s_in = (s_in0 if (sparams is None) else xa_air_ra_iv_drop_params(s_in0, sparams, None))
                return xa_air_ra_iv_backedge_succs(tail(succs), src_end, blks, blk_spans, live_in, xa_air_ra_iv_extend_vids_end(s_in, src_end, ends))
            else:
                return xa_air_ra_iv_backedge_succs(tail(succs), src_end, blks, blk_spans, live_in, ends)

# Closes loop lifetime holes across all blocks in RPO order so linear scan never reuses a loop-live location.
# Only the header's live-ins are extended: a header parameter is dead from its last use until the back-edge
# parallel copy rewrites it, and both backends emit edge copies on the edge itself (after the conditional
# branch), where only the header's live-ins and the copy sources are live. Leaving the parameter's span short
# lets the loop-carried update (`i' = i + k`, `acc' = fma(a, b, acc)`) take the parameter's register (tied),
# so the back-edge copy is a self-move and the loop carries no register shuffles.
def xa_air_ra_iv_backedge_loop(ord, blks, blk_spans, live_in, ends):
    if (ord is None):
        return ends
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        bh = blk_spans.get(bid)
        src_end = (0 if (bh is None) else tail(bh))
        __th_1 = ends
        __th_2 = xa_air_ra_iv_backedge_succs(xa_air_ra_mblk_succs(blk), src_end, blks, blk_spans, live_in, __th_1)
        return xa_air_ra_iv_backedge_loop(tail(ord), blks, blk_spans, live_in, __th_2)

# Positions of the `(pos . regs)` explicit clobber records, in record order.
def xa_air_ra_xp_clob_poss(clob_list, acc):
    if (clob_list is None):
        return reverse(acc)
    else:
        return xa_air_ra_xp_clob_poss(tail(clob_list), cons(head(head(clob_list)), acc))

# Sorted, deduplicated positions of every instruction that is a call, a safepoint or declares register clobbers.
def xa_air_ra_xp_positions(sp_list, call_list, clob_list):
    return xa_air_ra_iset_union(xa_air_ra_iset_union(xa_air_ra_ensure_iset(sp_list), xa_air_ra_ensure_iset(call_list)), xa_air_ra_ensure_iset(xa_air_ra_xp_clob_poss(clob_list, None)))

# Pairs each sorted interesting position with its block (walking the contiguous linear block order alongside) and its
# kind bits (1 = safepoint, 2 = call, 4 = cold safepoint); returns `(bids . kinds)` lists parallel to `ips`, block -1
# (all kinds) if none matched.
def xa_air_ra_xp_pos_info(ord, blk_spans, ips, sp_m, call_m, csp_m, bacc, kacc):
    if (ips is None):
        return cons(reverse(bacc), reverse(kacc))
    elif (ord is None):
        return xa_air_ra_xp_pos_info(ord, blk_spans, tail(ips), sp_m, call_m, csp_m, cons(-1, bacc), cons(7, kacc))
    else:
        bs = blk_spans.get(head(ord))
        p = head(ips)
        if ((not (bs is None)) and (p < tail(bs))):
            return xa_air_ra_xp_pos_info(ord, blk_spans, tail(ips), sp_m, call_m, csp_m, cons(head(ord), bacc), cons((((1 if (p in sp_m) else 0) | (2 if (p in call_m) else 0)) | (4 if (p in csp_m) else 0)), kacc))
        else:
            return xa_air_ra_xp_pos_info(tail(ord), blk_spans, ips, sp_m, call_m, csp_m, bacc, kacc)

# Records `pos` as the last need of every vreg in `vids` not seen yet (a reverse walk sees the last need first).
def xa_air_ra_xp_note_vids(vids, pos, m):
    if (vids is None):
        return m
    elif (head(vids) in m):
        return xa_air_ra_xp_note_vids(tail(vids), pos, m)
    else:
        return xa_air_ra_xp_note_vids(tail(vids), pos, map_put(m, head(vids), pos))

# Records `pos` as the last need of every use operand's vreg not seen yet.
def xa_air_ra_xp_note_uses(uses, pos, m):
    if (uses is None):
        return m
    elif (xa_air_ra_opnd_vid(head(uses)) in m):
        return xa_air_ra_xp_note_uses(tail(uses), pos, m)
    else:
        return xa_air_ra_xp_note_uses(tail(uses), pos, map_put(m, xa_air_ra_opnd_vid(head(uses)), pos))

# Reverse walk of one block's instructions recording each vreg's last use position.
def xa_air_ra_xp_lastuse_insts(minsts, i, blk_start, m):
    if (i < 0):
        return m
    else:
        return xa_air_ra_xp_lastuse_insts(minsts, al_wrap((i - 1)), blk_start, xa_air_ra_xp_note_uses(xa_air_ra_minst_uses(al_vec_ref(minsts, i)), al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1)))))), m))

# Per-block last-need maps (vreg -> block end when live-out, else its last use position) for the blocks holding
# interesting positions, keyed by block id.
def xa_air_ra_xp_lastuse_blks(bids, blks, blk_spans, live_out, m):
    if (bids is None):
        return m
    else:
        bid = head(bids)
        if ((bid < 0) or (bid in m)):
            return xa_air_ra_xp_lastuse_blks(tail(bids), blks, blk_spans, live_out, m)
        else:
            bs = blk_spans.get(bid)
            lo = (al_vec_ref(live_out, bid) if (bid < al_len(live_out)) else None)
            minsts = xa_air_ra_mblk_minsts(al_vec_ref(blks, bid))
            return xa_air_ra_xp_lastuse_blks(tail(bids), blks, blk_spans, live_out, map_put(m, bid, xa_air_ra_xp_lastuse_insts(minsts, al_wrap((al_len(minsts) - 1)), head(bs), xa_air_ra_xp_note_vids(lo, tail(bs), {}))))

# Hole-aware crossing scan of one vreg from index `k` (first interesting position after its start) while positions
# stay below its end `e`; keeps the positions the vreg is still needed after. `cbid`/`clast` cache the block of the
# previous position and the vreg's last need there (looked up once per block run in dense vector `lu-vec`).
def xa_air_ra_xp_scan_vid(vid, e, ipv, pbv, kv, lu_vec, k, n, cbid, clast, bits, acc):
    if (k >= n):
        return cons(bits, reverse(acc))
    else:
        p = al_vec_ref(ipv, k)
        if (p >= e):
            return cons(bits, reverse(acc))
        else:
            bid = al_vec_ref(pbv, k)
            last = (clast if al_num_eq(bid, cbid) else (None if (bid < 0) else (lambda lu: (None if (lu is None) else lu.get(vid)))(al_vec_ref(lu_vec, bid))))
            if ((bid < 0) or ((not (last is None)) and (last > p))):
                return xa_air_ra_xp_scan_vid(vid, e, ipv, pbv, kv, lu_vec, al_wrap((k + 1)), n, bid, last, (bits | al_vec_ref(kv, k)), cons(p, acc))
            else:
                return xa_air_ra_xp_scan_vid(vid, e, ipv, pbv, kv, lu_vec, al_wrap((k + 1)), n, bid, last, bits, acc)

# Builds the hole-aware crossing context `(vec ipv pbv kv lu-vec)` from the interval walk results, or nil when the
# function has no call, safepoint or clobbering instruction. Cold-safepoint positions (`csp-list`) get kind bit 4.
def xa_air_ra_xp_context(order, blks, live_out, blk_spans, sp_list, call_list, clob_list, csp_list):
    ips = xa_air_ra_iset_union(xa_air_ra_xp_positions(sp_list, call_list, clob_list), xa_air_ra_ensure_iset(csp_list))
    if (ips is None):
        return None
    else:
        pinfo = xa_air_ra_xp_pos_info(order, blk_spans, ips, xa_air_ra_wl_set_loop(sp_list, {}), xa_air_ra_wl_set_loop(call_list, {}), xa_air_ra_wl_set_loop(csp_list, {}), None, None)
        lu_m = xa_air_ra_xp_lastuse_blks(head(pinfo), blks, blk_spans, live_out, {})
        lu_vec = xa_air_ra_liv_map_to_vec_loop(0, al_len(blks), lu_m, None)
        return [xa_air_list_to_vec(ips), xa_air_list_to_vec(head(pinfo)), xa_air_list_to_vec(tail(pinfo)), lu_vec]

# Linear positions of the cold-safepoint instructions (MIR flag 256: GC and caller-saved clobbers only on an
# out-of-line slow path whose live caller-saved registers the backend saves per the RA save plan), ascending.
def xa_air_ra_csp_positions(ord, blks, blk_spans, acc):
    if (ord is None):
        return reverse(acc)
    else:
        bid = head(ord)
        bs = blk_spans.get(bid)
        minsts = xa_air_ra_mblk_minsts(al_vec_ref(blks, bid))
        return xa_air_ra_csp_positions(tail(ord), blks, blk_spans, (acc if (bs is None) else xa_air_ra_csp_insts(minsts, 0, al_len(minsts), head(bs), acc)))

# Prepends the positions of one block's cold-safepoint instructions (reversed accumulation).
def xa_air_ra_csp_insts(minsts, i, n, blk_start, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_ra_csp_insts(minsts, al_wrap((i + 1)), n, blk_start, (acc if al_num_eq((xa_air_ra_minst_flags(al_vec_ref(minsts, i)) & 256), 0) else cons(al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1)))))), acc)))

# Records one edge copy `dst <- src` in the partner maps `(ein-m . eout-m)` (self-copies skipped).
def xa_air_ra_ec_partner_pairs(pairs, ein_m, eout_m):
    if (pairs is None):
        return cons(ein_m, eout_m)
    else:
        d = head(head(pairs))
        sv = tail(head(pairs))
        if al_num_eq(d, sv):
            return xa_air_ra_ec_partner_pairs(tail(pairs), ein_m, eout_m)
        else:
            return xa_air_ra_ec_partner_pairs(tail(pairs), map_put(ein_m, d, xa_air_ra_add_unique(sv, ein_m.get(d))), map_put(eout_m, sv, xa_air_ra_add_unique(d, eout_m.get(sv))))

# Records every pair of one block's outgoing edge-copy lists in the partner maps.
def xa_air_ra_ec_partner_ecs(ecs, ein_m, eout_m):
    if (ecs is None):
        return cons(ein_m, eout_m)
    else:
        r = xa_air_ra_ec_partner_pairs(nth(1, head(ecs)), ein_m, eout_m)
        return xa_air_ra_ec_partner_ecs(tail(ecs), head(r), tail(r))

# Edge-copy partner maps over the block order: `(ein-m . eout-m)` with ein-m = block parameter vid -> the vregs copied
# into it and eout-m = vreg -> the block parameters it is copied into (copy-coalescing hints for linear scan).
def xa_air_ra_ec_partner_maps(ord, blks, ein_m, eout_m):
    if (ord is None):
        return cons(ein_m, eout_m)
    else:
        r = xa_air_ra_ec_partner_ecs(xa_air_ra_mblk_edge_copies(al_vec_ref(blks, head(ord))), ein_m, eout_m)
        return xa_air_ra_ec_partner_maps(tail(ord), blks, head(r), tail(r))

# Materializes the final list of interval records with hole-aware safepoint/call crossing flags, crossed positions,
# and optional entry-parameter preferences, skipping binary search for short or out-of-range spans.
def xa_air_ra_iv_build_list_loop(vregs, i, n, starts, ends, fixed_m, tied_m, arena_m, must_spill_m, ipv, pbv, kv, lu_vec, np, first_ip, last_ip, ein_m, eout_m, pref_m, has_fixed, has_tied, has_arena, has_ms, has_ec, has_pref, acc):
    if (i >= n):
        return reverse(acc)
    else:
        vr = al_vec_ref(vregs, i)
        vid = xa_air_ra_vreg_id(vr)
        rep = xa_air_ra_vreg_rep(vr)
        s0 = starts.get(vid)
        s = (-1 if (s0 is None) else s0)
        e0 = (-1 if (s < 0) else ends.get(vid))
        e = (s if (e0 is None) else e0)
        xr = (cons(0, None) if (al_num_eq(np, 0) or (s < 0) or (e <= al_wrap((s + 1))) or (e <= first_ip) or (s >= last_ip)) else xa_air_ra_xp_scan_vid(vid, e, ipv, pbv, kv, lu_vec, xa_air_ra_vec_first_gt(ipv, s, 0, np), np, -2, None, 0, None))
        cross_sp = al_bool((not al_num_eq((head(xr) & 1), 0)))
        cross_call = (al_bool((not al_num_eq((head(xr) & 2), 0))) or (al_bool((not al_num_eq((head(xr) & 4), 0))) and al_eq(xa_air_ra_rep_kind(rep), sym("simd"))))
        fh = (fixed_m.get(vid) if al_truthy(has_fixed) else None)
        th = (tied_m.get(vid) if al_truthy(has_tied) else None)
        ah = (arena_m.get(vid) if al_truthy(has_arena) else None)
        msh = (al_bool((vid in must_spill_m)) if al_truthy(has_ms) else None)
        ph = (pref_m.get(vid) if al_truthy(has_pref) else None)
        return xa_air_ra_iv_build_list_loop(vregs, al_wrap((i + 1)), n, starts, ends, fixed_m, tied_m, arena_m, must_spill_m, ipv, pbv, kv, lu_vec, np, first_ip, last_ip, ein_m, eout_m, pref_m, has_fixed, has_tied, has_arena, has_ms, has_ec, has_pref, cons([vid, rep, s, e, cross_sp, cross_call, fh, th, ah, msh, ph, tail(xr), (ein_m.get(vid) if al_truthy(has_ec) else None), (eout_m.get(vid) if al_truthy(has_ec) else None)], acc))

# Builds full `ra-ivinfo` (intervals, flag ranges, safepoints, calls, clobbers, arena exits) with optional entry
# parameter preferences fused into interval construction and a fast single-block bypass.
def xa_air_ra_build_intervals_with_prefs(mfn, order, live_in, live_out, single_blk_p, pref_m):
    vregs = xa_air_ra_mfn_vregs(mfn)
    blks = xa_air_ra_mfn_blks(mfn)
    nblks = al_len(blks)
    acfg = ((lambda minsts0: cons(tail(xa_air_ra_assign_arena_ids_insts(minsts0, 0, al_len(minsts0), 0, 1, {})), {}))(xa_air_ra_mblk_minsts(blks[0])) if al_truthy(single_blk_p) else xa_air_ra_compute_arena_cfg(blks, order))
    id_map = head(acfg)
    arena_in = tail(acfg)
    has_arena_in = al_bool((al_len(arena_in) > 0))
    must_spill_m = ({} if (al_truthy(single_blk_p) or (xa_air_ra_mfn_has_catch(mfn) is None)) else xa_air_ra_compute_must_spill_loop(blks, order, live_in, {}))
    wres = xa_air_ra_iv_walk_blks(order, blks, live_in, live_out, id_map, arena_in, has_arena_in, single_blk_p, 0, {}, {}, {}, {}, None, None, None, None, None, None, {}, None, None, None, None, {}, {}, {})
    starts = wres[0]
    fixed_m = wres[1]
    tied_m = wres[2]
    arena_m = wres[3]
    fr_list = wres[4]
    sp_list = wres[5]
    call_list = wres[6]
    clob_list = wres[7]
    ae_list = wres[8]
    fclob_list = wres[9]
    blk_spans = wres[10]
    csp_list = wres[11]
    xp_pos_list = wres[12]
    xp_bid_list = wres[13]
    xp_kind_list = wres[14]
    xp_blks = wres[15]
    ecp = wres[16]
    revr = xa_air_ra_iv_rev_blks(reverse(order), blks, live_in, live_out, blk_spans, xp_blks, {}, {})
    ends0 = head(revr)
    lu_m = tail(revr)
    ends1 = (ends0 if al_truthy(single_blk_p) else xa_air_ra_iv_backedge_loop(order, blks, blk_spans, live_in, ends0))
    has_xp = al_bool((not (xp_pos_list is None)))
    ipv = (xa_air_list_to_vec(xp_pos_list) if al_truthy(has_xp) else None)
    pbv = (xa_air_list_to_vec(xp_bid_list) if al_truthy(has_xp) else None)
    kv = (xa_air_list_to_vec(xp_kind_list) if al_truthy(has_xp) else None)
    lu_vec = (xa_air_ra_liv_map_to_vec_loop(0, nblks, lu_m, None) if al_truthy(has_xp) else None)
    np = (al_len(ipv) if al_truthy(has_xp) else 0)
    first_ip = (ipv[0] if (np > 0) else 0)
    last_ip = (al_vec_ref(ipv, al_wrap((np - 1))) if (np > 0) else 0)
    has_ec = (al_bool((not (ecp is None))) and (al_bool((al_len(head(ecp)) > 0)) or al_bool((al_len(tail(ecp)) > 0))))
    ein_m = (head(ecp) if al_truthy(has_ec) else None)
    eout_m = (tail(ecp) if al_truthy(has_ec) else None)
    has_pref = (al_bool((not (pref_m is None))) and al_bool((al_len(pref_m) > 0)))
    ivs = xa_air_ra_iv_build_list_loop(vregs, 0, al_len(vregs), starts, ends1, fixed_m, tied_m, arena_m, must_spill_m, ipv, pbv, kv, lu_vec, np, first_ip, last_ip, ein_m, eout_m, pref_m, al_bool((al_len(fixed_m) > 0)), al_bool((al_len(tied_m) > 0)), al_bool((al_len(arena_m) > 0)), al_bool((al_len(must_spill_m) > 0)), has_ec, has_pref, None)
    return [sym("ra-ivinfo"), ivs, fr_list, sp_list, call_list, clob_list, ae_list, blk_spans, must_spill_m, fclob_list, csp_list, ein_m]

# Builds full `ra-ivinfo` (intervals, flag ranges, safepoints, calls, clobbers, arena exits), with a fast single-block bypass.
def xa_air_ra_build_intervals_core(mfn, order, live_in, live_out, single_blk_p):
    return xa_air_ra_build_intervals_with_prefs(mfn, order, live_in, live_out, single_blk_p, None)

# Multi-block interval-construction entry point wrapping `xa-air-ra-build-intervals-core`; expects converged
# `(live-in, live-out)` vectors satisfying `live-in[B] = use[B] U (live-out[B] \ def[B])`.
def xa_air_ra_build_intervals(mfn, order, live_in, live_out):
    return xa_air_ra_build_intervals_core(mfn, order, live_in, live_out, None)

# Returns true when a parallel-copy location is a stack/memory slot (`gc-slot`, `raw-slot`, `simd-slot`, or `scratch-slot`).
def xa_air_ra_parcopy_slot_p(loc):
    return (pairp(loc) and (al_eq(head(loc), sym("gc-slot")) or (al_eq(head(loc), sym("raw-slot")) or (al_eq(head(loc), sym("simd-slot")) or al_eq(head(loc), sym("scratch-slot"))))))

# Prefix-matching helper used to classify FP and SIMD register names (non-allocating).
def xa_air_ra_parcopy_starts_with_p(s, pfx):
    return string_eq_at(s, 0, pfx)

# Checks whether an ASCII code point is a decimal digit `'0'..'9'`.
def xa_air_ra_parcopy_digit_p(cc):
    return (al_bool((cc >= 48)) and al_bool((cc <= 57)))

# Identifies scalar/vector FP register names (`xmm*` on x86-64, `d<digit>*` on AArch64).
def xa_air_ra_parcopy_fp_reg_p(loc):
    return (al_or(xa_air_ra_parcopy_starts_with_p(loc, "xmm"), lambda: ((xa_air_ra_parcopy_digit_p(al_at(loc, 1)) if al_num_eq(al_at(loc, 0), 100) else None) if (al_len(loc) >= 2) else None)) if stringp(loc) else None)

# Identifies 128-bit+ SIMD locations (tagged SIMD slots, `ymm*`/`zmm*`, or AArch64 `q*`/`v*` regs).
def xa_air_ra_parcopy_simd_loc_p(loc):
    if pairp(loc):
        return (al_eq(head(loc), sym("simd-slot")) or (al_eq(head(loc), sym("raw-slot")) and (pairp(tail(tail(loc))) and al_eq(nth(2, loc), sym("simd")))))
    elif stringp(loc):
        return al_or(xa_air_ra_parcopy_starts_with_p(loc, "ymm"), lambda: al_or(xa_air_ra_parcopy_starts_with_p(loc, "zmm"), lambda: ((xa_air_ra_parcopy_digit_p(al_at(loc, 1)) if (al_num_eq(al_at(loc, 0), 113) or al_num_eq(al_at(loc, 0), 118)) else None) if (al_len(loc) >= 2) else None)))
    else:
        return None

# Rejects parallel copies that touch the reserved cycle-break temp register or assign the same destination twice.
def xa_air_ra_parcopy_validate(copies, tmp_reg, dsts):
    if (copies is None):
        return None
    else:
        p = head(copies)
        d = head(p)
        s = tail(p)
        if (al_equal(d, tmp_reg) or al_equal(s, tmp_reg)):
            return [sym("err"), ("parcopy tmp-reg conflict: " + format_sexp(tmp_reg))]
        elif (d in dsts):
            return [sym("err"), ("parcopy duplicate destination: " + format_sexp(d))]
        else:
            return xa_air_ra_parcopy_validate(tail(copies), tmp_reg, map_put(dsts, d, True))

# Drops trivial `dst == src` identity moves before parallel-copy scheduling.
def xa_air_ra_parcopy_filter_self(copies, acc):
    if (copies is None):
        return reverse(acc)
    else:
        p = head(copies)
        d = head(p)
        s = tail(p)
        if al_equal(d, s):
            return xa_air_ra_parcopy_filter_self(tail(copies), acc)
        else:
            return xa_air_ra_parcopy_filter_self(tail(copies), cons(p, acc))

# Classifies any location belonging to the unified FP/SIMD register-and-slot partition.
def xa_air_ra_parcopy_fp_simd_p(loc):
    return al_or(xa_air_ra_parcopy_simd_loc_p(loc), lambda: xa_air_ra_parcopy_fp_reg_p(loc))

# Checks whether an FP/SIMD copy partition touches any 16-byte SIMD location to select wide scratch temporaries.
def xa_air_ra_parcopy_has_simd_p(copies):
    if (copies is None):
        return None
    elif (al_truthy(xa_air_ra_parcopy_simd_loc_p(head(head(copies)))) or al_truthy(xa_air_ra_parcopy_simd_loc_p(tail(head(copies))))):
        return True
    else:
        return xa_air_ra_parcopy_has_simd_p(tail(copies))

# Checks whether a copy partition names a 256-bit "ymm" register (x86-64 edges carrying AVX vectors), whose cycles
# must break through the 32-byte `ymm-tmp` rather than a 16-byte temp.
def xa_air_ra_parcopy_has_ymm_p(copies):
    if (copies is None):
        return None
    elif ((stringp(head(head(copies))) and al_truthy(xa_air_ra_parcopy_starts_with_p(head(head(copies)), "ymm"))) or (stringp(tail(head(copies))) and al_truthy(xa_air_ra_parcopy_starts_with_p(tail(head(copies)), "ymm")))):
        return True
    else:
        return xa_air_ra_parcopy_has_ymm_p(tail(copies))

# Splits parallel copies into initial FP/SIMD and GPR buckets while seeding the set of FP/SIMD-touched locations.
def xa_air_ra_parcopy_seed(copies, fp_locs, fp_simd_acc, gpr_acc):
    if (copies is None):
        return [fp_locs, fp_simd_acc, reverse(gpr_acc)]
    else:
        p = head(copies)
        d = head(p)
        s = tail(p)
        if (al_truthy(xa_air_ra_parcopy_fp_simd_p(d)) or al_truthy(xa_air_ra_parcopy_fp_simd_p(s))):
            return xa_air_ra_parcopy_seed(tail(copies), map_put(map_put(fp_locs, d, True), s, True), cons(p, fp_simd_acc), gpr_acc)
        else:
            return xa_air_ra_parcopy_seed(tail(copies), fp_locs, fp_simd_acc, cons(p, gpr_acc))

# Iterates transitive closure over shared slots so any move touching an FP/SIMD-connected slot stays in the FP/SIMD partition.
def xa_air_ra_parcopy_expand(rem, fp_locs, fp_simd_acc, gpr_acc, changed):
    if (rem is None):
        if al_truthy(changed):
            return xa_air_ra_parcopy_expand(reverse(gpr_acc), fp_locs, fp_simd_acc, None, None)
        else:
            return [reverse(gpr_acc), reverse(fp_simd_acc)]
    else:
        p = head(rem)
        d = head(p)
        s = tail(p)
        if ((d in fp_locs) or (s in fp_locs)):
            return xa_air_ra_parcopy_expand(tail(rem), map_put(map_put(fp_locs, d, True), s, True), cons(p, fp_simd_acc), gpr_acc, True)
        else:
            return xa_air_ra_parcopy_expand(tail(rem), fp_locs, fp_simd_acc, cons(p, gpr_acc), changed)

# Partition GPR vs unified FP/SIMD moves (with transitive slot-closure so shared raw-slots stay together)
def xa_air_ra_parcopy_partition(copies):
    seeded = xa_air_ra_parcopy_seed(copies, {}, None, None)
    return xa_air_ra_parcopy_expand(nth(2, seeded), nth(0, seeded), nth(1, seeded), None, None)

# Counts how many pending parallel copies still read each source location to find safe overwrite targets.
def xa_air_ra_parcopy_src_counts(rem, counts):
    if (rem is None):
        return counts
    else:
        s = tail(head(rem))
        c0 = counts.get(s)
        c = (0 if (c0 is None) else c0)
        return xa_air_ra_parcopy_src_counts(tail(rem), map_put(counts, s, al_wrap((c + 1))))

# Finds a pending copy whose destination has zero remaining readers so it can be emitted without clobbering live inputs.
def xa_air_ra_parcopy_find_ready(rem, counts, prev_rev):
    if (rem is None):
        return None
    else:
        p = head(rem)
        d = head(p)
        c0 = counts.get(d)
        c = (0 if (c0 is None) else c0)
        if al_num_eq(c, 0):
            return cons(p, xa_rev_prepend(prev_rev, tail(rem)))
        else:
            return xa_air_ra_parcopy_find_ready(tail(rem), counts, cons(p, prev_rev))

# Picks a slot-targeted copy within a cycle so x86-64 can break memory cycles via `scratch-slot` instead of starving `r11`.
def xa_air_ra_parcopy_find_slot_pair(rem):
    if (rem is None):
        return None
    elif al_truthy(xa_air_ra_parcopy_slot_p(head(head(rem)))):
        return head(rem)
    else:
        return xa_air_ra_parcopy_find_slot_pair(tail(rem))

# Redirects all pending copies reading `old-src` to read from the cycle-break temporary `new-src`.
def xa_air_ra_parcopy_rewrite_src(rem, old_src, new_src, acc):
    if (rem is None):
        return reverse(acc)
    else:
        p = head(rem)
        if al_equal(tail(p), old_src):
            return xa_air_ra_parcopy_rewrite_src(tail(rem), old_src, new_src, cons(cons(head(p), new_src), acc))
        else:
            return xa_air_ra_parcopy_rewrite_src(tail(rem), old_src, new_src, cons(p, acc))

# Emit move lowering mem-to-mem via `mem-tmp` (never emitting mem-to-mem directly!)
def xa_air_ra_parcopy_emit_mov(dst, src, mem_tmp, acc):
    if (al_truthy(xa_air_ra_parcopy_slot_p(dst)) and al_truthy(xa_air_ra_parcopy_slot_p(src))):
        return cons([sym("mov"), dst, mem_tmp], cons([sym("mov"), mem_tmp, src], acc))
    else:
        return cons([sym("mov"), dst, src], acc)

# Decrements the remaining-reader count for `src` in `counts` after emitting a ready copy.
def xa_air_ra_parcopy_dec_count(counts, src):
    c0 = counts.get(src)
    if ((c0 is None) or (c0 <= 1)):
        return map_del(counts, src)
    else:
        return map_put(counts, src, al_wrap((c0 - 1)))

# Sequentializes a register-class copy partition by emitting ready moves (updating `counts` incrementally) and
# breaking remaining cycles with bounded steps.
def xa_air_ra_parcopy_loop(rem, counts, cycle_tmp, mem_tmp, slot_cycle_tmp, steps, max_steps, acc):
    if (rem is None):
        return reverse(acc)
    elif (steps >= max_steps):
        return [sym("err"), "parcopy iteration cap exceeded"]
    else:
        ready = xa_air_ra_parcopy_find_ready(rem, counts, None)
        if (not (ready is None)):
            p = head(ready)
            nrem = tail(ready)
            ncounts = xa_air_ra_parcopy_dec_count(counts, tail(p))
            return xa_air_ra_parcopy_loop(nrem, ncounts, cycle_tmp, mem_tmp, slot_cycle_tmp, al_wrap((steps + 1)), max_steps, xa_air_ra_parcopy_emit_mov(head(p), tail(p), mem_tmp, acc))
        else:
            slot_p = xa_air_ra_parcopy_find_slot_pair(rem)
            use_slot_break = (al_bool((not (slot_p is None))) and al_bool((not (slot_cycle_tmp is None))))
            p0 = (slot_p if al_truthy(use_slot_break) else head(rem))
            d0 = head(p0)
            ctmp = (slot_cycle_tmp if al_truthy(use_slot_break) else cycle_tmp)
            nrem = xa_air_ra_parcopy_rewrite_src(rem, d0, ctmp, None)
            acc1 = xa_air_ra_parcopy_emit_mov(ctmp, d0, mem_tmp, acc)
            return xa_air_ra_parcopy_loop(nrem, xa_air_ra_parcopy_src_counts(nrem, {}), cycle_tmp, mem_tmp, slot_cycle_tmp, al_wrap((steps + 1)), max_steps, acc1)

# Runs the parallel-copy scheduler on one non-empty class partition with a `4*(N+1)` step bound.
def xa_air_ra_parcopy_run_part(part, cycle_tmp, mem_tmp, slot_cycle_tmp):
    if (part is None):
        return None
    else:
        return xa_air_ra_parcopy_loop(part, xa_air_ra_parcopy_src_counts(part, {}), cycle_tmp, mem_tmp, slot_cycle_tmp, 0, al_wrap((4 * al_wrap((1 + xa_list_len(part))))), None)

# Top-level parallel-copy resolver validating inputs, partitioning GPR vs FP/SIMD copies, and emitting mem-to-mem-free moves.
def xa_air_ra_resolve_parcopy(copies, tmp_reg):
    if (copies is None):
        return None
    elif (tail(copies) is None):
        p = head(copies)
        d = head(p)
        s = tail(p)
        if (al_equal(d, tmp_reg) or al_equal(s, tmp_reg)):
            return [sym("err"), ("parcopy tmp-reg conflict: " + format_sexp(tmp_reg))]
        elif al_equal(d, s):
            return None
        elif (al_truthy(xa_air_ra_parcopy_slot_p(d)) and al_truthy(xa_air_ra_parcopy_slot_p(s))):
            mem_tmp = (([sym("simd-tmp2")] if (al_truthy(xa_air_ra_parcopy_simd_loc_p(d)) or al_truthy(xa_air_ra_parcopy_simd_loc_p(s))) else [sym("fp-tmp2")]) if (al_truthy(xa_air_ra_parcopy_fp_simd_p(d)) or al_truthy(xa_air_ra_parcopy_fp_simd_p(s))) else ("x17" if al_equal(tmp_reg, "x16") else tmp_reg))
            return [[sym("mov"), mem_tmp, s], [sym("mov"), d, mem_tmp]]
        else:
            return [[sym("mov"), d, s]]
    else:
        verr = xa_air_ra_parcopy_validate(copies, tmp_reg, {})
        if (not (verr is None)):
            return verr
        else:
            filtered = xa_air_ra_parcopy_filter_self(copies, None)
            if (filtered is None):
                return None
            else:
                parts = xa_air_ra_parcopy_partition(filtered)
                gpr_part = nth(0, parts)
                fp_simd_part = nth(1, parts)
                is_a64 = al_equal(tmp_reg, "x16")
                gpr_mem_tmp = ("x17" if al_truthy(is_a64) else tmp_reg)
                gpr_slot_tmp = (None if al_truthy(is_a64) else [sym("scratch-slot")])
                r_gpr = xa_air_ra_parcopy_run_part(gpr_part, tmp_reg, gpr_mem_tmp, gpr_slot_tmp)
                if (pairp(r_gpr) and al_eq(head(r_gpr), sym("err"))):
                    return r_gpr
                else:
                    has_ymm = xa_air_ra_parcopy_has_ymm_p(fp_simd_part)
                    has_simd = xa_air_ra_parcopy_has_simd_p(fp_simd_part)
                    fp_cycle_tmp = ([sym("ymm-tmp")] if al_truthy(has_ymm) else ([sym("simd-tmp")] if al_truthy(has_simd) else [sym("fp-tmp")]))
                    fp_mem_tmp = ([sym("simd-tmp2")] if al_truthy(has_simd) else [sym("fp-tmp2")])
                    r_fp_simd = xa_air_ra_parcopy_run_part(fp_simd_part, fp_cycle_tmp, fp_mem_tmp, None)
                    if (pairp(r_fp_simd) and al_eq(head(r_fp_simd), sym("err"))):
                        return r_fp_simd
                    else:
                        return xa_append_fast(r_gpr, r_fp_simd)

# Result record:
# (vec 'ra-result mode target-name loc-map loc-vec counted-p n-gc-slots
#      saved-roots saved-rawsave saved-fpsave raw-bytes total-frame-bytes
#      scrub-plan parcopies moves order ivinfo save-plan)
# Accessor for the allocator mode (`'full` or `'fast`) recorded in an `ra-result`.
def xa_air_ra_res_mode(r):
    return r[1]

# Accessor for the target architecture name recorded in an `ra-result`.
def xa_air_ra_res_target_name(r):
    return r[2]

# Accessor for the vreg-ID-to-location map (physical register or stack slot) in an `ra-result`.
def xa_air_ra_res_loc_map(r):
    return r[3]

# Accessor for the dense vreg-index-ordered location vector in an `ra-result`.
def xa_air_ra_res_loc_vec(r):
    return r[4]

# Accessor for whether the function requires a GC-counted root frame.
def xa_air_ra_res_counted_p(r):
    return r[5]

# Accessor for the total number of GC root slots (saved roots plus GC spills and alignment padding).
def xa_air_ra_res_n_gc_slots(r):
    return r[6]

# Accessor for callee-saved root registers (paired with GC slot indices when counted, bare names otherwise).
def xa_air_ra_res_saved_roots(r):
    return r[7]

# Accessor for callee-saved raw GPRs that must be preserved in the raw frame area.
def xa_air_ra_res_saved_rawsave(r):
    return r[8]

# Accessor for callee-saved FP registers that must be preserved in the raw frame area.
def xa_air_ra_res_saved_fpsave(r):
    return r[9]

# Accessor for the aligned byte size of the non-GC raw spill and callee-save frame area.
def xa_air_ra_res_raw_bytes(r):
    return r[10]

# Accessor for the aligned total stack frame size (GC header + GC slots + raw area).
def xa_air_ra_res_total_frame_bytes(r):
    return r[11]

# Accessor for the per-`h.arena.exit` list of dead root locations to zero before releasing an arena.
def xa_air_ra_res_scrub_plan(r):
    return r[12]

# Accessor for the resolved per-edge sequentialized move lists for all CFG block arguments.
def xa_air_ra_res_parcopies(r):
    return r[13]

# Accessor for pre/post-instruction constraint fixup, reload, spill, and tied-copy move records.
def xa_air_ra_res_moves(r):
    return r[14]

# Accessor for the RPO block order used to linearize and allocate the function.
def xa_air_ra_res_order(r):
    return r[15]

# Accessor for the `ra-ivinfo` interval and instruction metadata bundle.
def xa_air_ra_res_ivinfo(r):
    return r[16]

# Accessor for the cold-safepoint save plan `((pos (reg save-loc rk) ...) ...)` (ascending positions; nil if none).
def xa_air_ra_res_save_plan(r):
    if (al_len(r) > 17):
        return r[17]
    else:
        return None

# Returns true if a location is a GC-traced stack slot `(gc-slot idx)`.
def xa_air_ra_gc_slot_p(loc):
    return (pairp(loc) and al_eq(head(loc), sym("gc-slot")))

# Returns true if a location is an untraced raw stack slot `(raw-slot idx)`.
def xa_air_ra_raw_slot_p(loc):
    return (pairp(loc) and al_eq(head(loc), sym("raw-slot")))

# Returns true if a location is either a GC stack slot or a raw stack slot.
def xa_air_ra_any_slot_p(loc):
    return al_or(xa_air_ra_gc_slot_p(loc), lambda: xa_air_ra_raw_slot_p(loc))

# Flag-liveness checks:
# pre-inst moves (reload, fixup-in, tied-copy) at ipos: fstart < ipos <= fend
# post-inst moves (spill, fixup-out) at dpos: fstart < dpos < fend
def xa_air_ra_in_flag_pre_p(pos, flag_ranges):
    if (flag_ranges is None):
        return None
    elif al_truthy((lambda fr: (al_bool((head(fr) < pos)) and al_bool((pos <= tail(fr)))))(head(flag_ranges))):
        return True
    else:
        return xa_air_ra_in_flag_pre_p(pos, tail(flag_ranges))

# Checks via linear scan whether a post-instruction move at `pos` lies strictly inside any live condition-flag range.
def xa_air_ra_in_flag_post_p(pos, flag_ranges):
    if (flag_ranges is None):
        return None
    elif al_truthy((lambda fr: (al_bool((head(fr) < pos)) and al_bool((pos < tail(fr)))))(head(flag_ranges))):
        return True
    else:
        return xa_air_ra_in_flag_post_p(pos, tail(flag_ranges))

# Advances a sorted flag-range cursor past ranges that ended strictly before `pos` for amortized-O(1) queries.
def xa_air_ra_advance_fr(pos, frs):
    if (pairp(frs) and (tail(head(frs)) < pos)):
        return xa_air_ra_advance_fr(pos, tail(frs))
    else:
        return frs

# Fast sorted-cursor flag-liveness test (`fstart < pos <= fend`) for pre-instruction moves.
def xa_air_ra_in_flag_pre_sorted_p(pos, frs):
    if (frs is None):
        return None
    else:
        fr = head(frs)
        if (head(fr) >= pos):
            return None
        elif (pos <= tail(fr)):
            return True
        else:
            return xa_air_ra_in_flag_pre_sorted_p(pos, tail(frs))

# Fast sorted-cursor flag-liveness test (`fstart < pos < fend`) for post-instruction moves.
def xa_air_ra_in_flag_post_sorted_p(pos, frs):
    if (frs is None):
        return None
    else:
        fr = head(frs)
        if (head(fr) >= pos):
            return None
        elif (pos < tail(fr)):
            return True
        else:
            return xa_air_ra_in_flag_post_sorted_p(pos, tail(frs))

# Build compact clobber structure: (vec target call-sp-vec explicit-clob-map exp-pos-mask-m all-caller-mask any-clob-mask)
# Calls and default safepoints (safepoints without explicit clobbers) share one sorted vector
# for all scratch+fp regs instead of duplicating & sorting 24+ times per function.
def xa_air_ra_clob_add_regs(regs, pos, cmap):
    if (regs is None):
        return cmap
    else:
        r = head(regs)
        cur = cmap.get(r)
        return xa_air_ra_clob_add_regs(tail(regs), pos, map_put(cmap, r, cons(pos, cur)))

# Computes the 60-bit register bitmask for an explicit clobber register list using the target's `reg-bits` map.
def xa_air_ra_clob_regs_mask(regs, rbits, acc):
    if (regs is None):
        return acc
    else:
        b = rbits.get(head(regs))
        return xa_air_ra_clob_regs_mask(tail(regs), rbits, (acc if (b is None) else (acc | b)))

# Records instruction-specific clobber lists, per-position clobber bitmasks, union explicit mask, and tracks which positions supplied explicit clobbers.
def xa_air_ra_clob_add_explicit(clob_list, tgt_all, all_ptr, all_pos, cmap, pos_m, rbits, mask_m, u_mask):
    if (clob_list is None):
        return [cmap, pos_m, reverse(all_pos), mask_m, u_mask]
    else:
        it = head(clob_list)
        pos = head(it)
        regs = tail(it)
        if ((not (all_ptr is None)) and al_eq(regs, all_ptr)):
            return xa_air_ra_clob_add_explicit(tail(clob_list), tgt_all, all_ptr, cons(pos, all_pos), cmap, map_put(pos_m, pos, True), rbits, mask_m, u_mask)
        elif al_equal(regs, tgt_all):
            return xa_air_ra_clob_add_explicit(tail(clob_list), tgt_all, regs, cons(pos, all_pos), cmap, map_put(pos_m, pos, True), rbits, mask_m, u_mask)
        else:
            rm = xa_air_ra_clob_regs_mask(regs, rbits, 0)
            prev_m = mask_m.get(pos)
            mm1 = (mask_m if al_num_eq(rm, 0) else map_put(mask_m, pos, (rm if (prev_m is None) else (prev_m | rm))))
            return xa_air_ra_clob_add_explicit(tail(clob_list), tgt_all, all_ptr, all_pos, xa_air_ra_clob_add_regs(regs, pos, cmap), map_put(pos_m, pos, True), rbits, mm1, (u_mask | rm))

# Applies default caller-saved clobbers at safepoints that did not declare an explicit clobber list.
def xa_air_ra_clob_filter_sps(sps, explicit_pos_m, acc):
    if (sps is None):
        return reverse(acc)
    else:
        p = head(sps)
        if (p in explicit_pos_m):
            return xa_air_ra_clob_filter_sps(tail(sps), explicit_pos_m, acc)
        else:
            return xa_air_ra_clob_filter_sps(tail(sps), explicit_pos_m, cons(p, acc))

def xa_air_ra_strict_asc_loop(xs, prev):
    if (xs is None):
        return True
    elif (head(xs) <= prev):
        return None
    else:
        return xa_air_ra_strict_asc_loop(tail(xs), head(xs))

def xa_air_ra_ensure_iset(xs):
    if (xs is None):
        return None
    elif (tail(xs) is None):
        return xs
    elif al_truthy(xa_air_ra_strict_asc_loop(tail(xs), head(xs))):
        return xs
    else:
        return xa_air_ra_iset_from_list(xs)

# Sorts, deduplicates, and converts each register's clobber positions into a binary-searchable vector.
def xa_air_ra_clob_finalize_regs(regs, cmap, out):
    if (regs is None):
        return out
    else:
        r = head(regs)
        h = cmap.get(r)
        if (h is None):
            return xa_air_ra_clob_finalize_regs(tail(regs), cmap, out)
        else:
            sorted = xa_air_ra_iset_from_list(h)
            return xa_air_ra_clob_finalize_regs(tail(regs), cmap, map_put(out, r, xa_air_list_to_vec(sorted)))

# Builds the per-physical-register sorted clobber position table and per-position 60-bit clobber masks from calls, safepoints, and explicit clobbers.
def xa_air_ra_build_clob_map(target, safepoints, calls, clob_list):
    has_exp = al_bool((not (clob_list is None)))
    tgt_all = xa_air_ra_tgt_all_caller(target)
    rbits = xa_air_ra_tgt_reg_bits(target)
    er = (xa_air_ra_clob_add_explicit(clob_list, tgt_all, None, None, {}, {}, rbits, {}, 0) if al_truthy(has_exp) else [{}, {}, None, {}, 0])
    exp_raw = nth(0, er)
    exp_pos_m = nth(1, er)
    all_pos = nth(2, er)
    exp_mask_m = nth(3, er)
    exp_u_mask = nth(4, er)
    def_sps = (xa_air_ra_clob_filter_sps(safepoints, exp_pos_m, None) if al_truthy(has_exp) else safepoints)
    csp0 = xa_air_ra_iset_union(xa_air_ra_ensure_iset(calls), xa_air_ra_ensure_iset(def_sps))
    csp_list = (csp0 if (all_pos is None) else xa_air_ra_iset_union(csp0, xa_air_ra_ensure_iset(all_pos)))
    csp_vec = (None if (csp_list is None) else xa_air_list_to_vec(csp_list))
    exp_out = ({} if al_num_eq(al_len(exp_raw), 0) else xa_air_ra_clob_finalize_regs(map_keys(exp_raw), exp_raw, {}))
    all_mask = xa_air_ra_tgt_all_caller_mask(target)
    any_mask = ((0 if (csp_vec is None) else all_mask) | exp_u_mask)
    return [target, csp_vec, exp_out, exp_mask_m, all_mask, any_mask]

# Tests via binary search whether physical register `preg` is clobbered strictly inside live interval `(s, e)`.
def xa_air_ra_reg_clobbered_p(preg, s, e, clob_map):
    if (s < 0):
        return None
    else:
        tgt = clob_map[0]
        csp_v = clob_map[1]
        exp_m = clob_map[2]
        if ((not (csp_v is None)) and (al_truthy(xa_air_ra_tgt_is_scratch_p(tgt, preg)) or al_truthy(xa_air_ra_tgt_is_fp_p(tgt, preg))) and al_truthy(xa_air_ra_vec_any_between_p(csp_v, s, e))):
            return True
        elif al_num_eq(al_len(exp_m), 0):
            return None
        else:
            v = exp_m.get(preg)
            if (v is None):
                return None
            else:
                return xa_air_ra_vec_any_between_p(v, s, e)

# Walks crossed positions `ps`: a call or default safepoint (in `csp-v`) clobbers every scratch/FP register (`all-p`),
# an explicit clobber list only the registers indexed in `ev`.
def xa_air_ra_reg_clobbered_at_loop(ps, all_p, csp_v, ev):
    if (ps is None):
        return None
    elif (al_truthy(all_p) and al_truthy(xa_air_ra_vec_has_p(csp_v, head(ps)))):
        return True
    elif ((not (ev is None)) and al_truthy(xa_air_ra_vec_has_p(ev, head(ps)))):
        return True
    else:
        return xa_air_ra_reg_clobbered_at_loop(tail(ps), all_p, csp_v, ev)

# True when physical register `preg` is clobbered at any of the positions in `ps`.
def xa_air_ra_reg_clobbered_at_p(preg, ps, clob_map):
    if (ps is None):
        return None
    else:
        tgt = clob_map[0]
        csp_v = clob_map[1]
        exp_m = clob_map[2]
        all_p = (al_or(xa_air_ra_tgt_is_scratch_p(tgt, preg), lambda: xa_air_ra_tgt_is_fp_p(tgt, preg)) if (not (csp_v is None)) else None)
        return xa_air_ra_reg_clobbered_at_loop(ps, all_p, csp_v, (None if al_num_eq(al_len(exp_m), 0) else exp_m.get(preg)))

# True when `preg` is clobbered by an instruction interval `iv` is live across: its hole-aware crossed positions when
# known, else any clobber strictly inside its linear span.
def xa_air_ra_iv_clobbered_p(preg, iv, clob_map):
    xp = xa_air_ra_iv_xp(iv)
    if al_eq(xp, sym("span")):
        return xa_air_ra_reg_clobbered_p(preg, xa_air_ra_iv_start(iv), xa_air_ra_iv_end(iv), clob_map)
    else:
        return xa_air_ra_reg_clobbered_at_p(preg, xp, clob_map)

# Accumulates the 60-bit mask of all registers clobbered across crossed positions `ps` with early exit once every
# relevant candidate register is already covered.
def xa_air_ra_xp_clob_mask_loop(ps, csp_v, exp_mask_m, has_exp, all_mask, stop_mask, acc):
    if (ps is None):
        return acc
    elif ((not al_num_eq(stop_mask, 0)) and al_num_eq((acc & stop_mask), stop_mask)):
        return acc
    else:
        p = head(ps)
        m1 = ((acc | all_mask) if ((not (csp_v is None)) and (not al_num_eq((acc & all_mask), all_mask)) and al_truthy(xa_air_ra_vec_has_p(csp_v, p))) else acc)
        em = (exp_mask_m.get(p) if al_truthy(has_exp) else None)
        m2 = (m1 if (em is None) else (m1 | em))
        return xa_air_ra_xp_clob_mask_loop(tail(ps), csp_v, exp_mask_m, has_exp, all_mask, stop_mask, m2)

# Computes the 60-bit clobber bitmask for `iv` restricted to `cand-mask` (`0` immediately when no clobber in the
# function can intersect `cand-mask`, `-1` sentinel for span-only intervals or targets with `> 60` allocatable regs).
def xa_air_ra_iv_clob_mask(iv, cand_mask: int, clob_map):
    if (not al_truthy(xa_air_ra_tgt_bitmask_ok_p(clob_map[0]))):
        return -1
    else:
        any_mask = clob_map[5]
        if al_num_eq((any_mask & cand_mask), 0):
            return 0
        else:
            xp = xa_air_ra_iv_xp(iv)
            if (xp is None):
                return 0
            elif al_eq(xp, sym("span")):
                return -1
            else:
                csp_v = clob_map[1]
                exp_mask_m = clob_map[3]
                all_mask = clob_map[4]
                return xa_air_ra_xp_clob_mask_loop(xp, csp_v, exp_mask_m, al_bool((al_len(exp_mask_m) > 0)), all_mask, (any_mask & cand_mask), 0)

# O(1) bitmask membership test checking whether physical register `r` is in bitmask `mask`.
def xa_air_ra_reg_in_mask_p(r, mask: int, rbits) -> bool:
    if al_num_eq(mask, 0):
        return None
    else:
        b = rbits.get(r)
        return (al_bool((not (b is None))) and al_bool((not al_num_eq((mask & b), 0))))

# Candidate membership test using O(1) 60-bit bitmask when `bm-ok` holds, falling back to `cands` list scan otherwise.
def xa_air_ra_reg_in_cands_p(r, cands, cand_mask: int, rbits, bm_ok: bool) -> bool:
    if al_truthy(bm_ok):
        return xa_air_ra_reg_in_mask_p(r, cand_mask, rbits)
    else:
        return xa_air_ra_in_list_p(r, cands)

# O(1) bitmask clobber check with automatic fallback to `xa-air-ra-iv-clobbered-p` for span-only intervals.
def xa_air_ra_reg_clob_fast_p(r, iv, cmask: int, rbits, clob_map) -> bool:
    if al_num_eq(cmask, 0):
        return None
    elif (cmask > 0):
        return xa_air_ra_reg_in_mask_p(r, cmask, rbits)
    else:
        return xa_air_ra_iv_clobbered_p(r, iv, clob_map)

# Allowed candidate register list and 60-bit bitmask `(cands . mask)` for an interval (zero list concatenation).
def xa_air_ra_cand_regs_and_mask_opt(iv, target, allow_raw_root_p):
    if al_truthy(xa_air_ra_iv_must_spill(iv)):
        return cons(None, 0)
    else:
        rk = xa_air_ra_rep_kind(xa_air_ra_iv_rep(iv))
        protected_p = al_or(xa_air_ra_iv_crosses_sp(iv), lambda: xa_air_ra_iv_crosses_call(iv))
        if al_eq(rk, sym("val")):
            if al_truthy(protected_p):
                return cons(xa_air_ra_tgt_root(target), target[25])
            else:
                return cons(xa_air_ra_tgt_val_unprot(target), target[26])
        elif al_eq(rk, sym("raw-int")):
            if al_truthy(protected_p):
                if al_truthy(allow_raw_root_p):
                    return cons(xa_air_ra_tgt_raw_prot_root(target), target[29])
                else:
                    return cons(xa_air_ra_tgt_rawsave(target), target[27])
            elif al_truthy(allow_raw_root_p):
                return cons(xa_air_ra_tgt_raw_unprot_root(target), target[30])
            else:
                return cons(xa_air_ra_tgt_raw_unprot(target), target[28])
        elif al_eq(rk, sym("fp")):
            if al_truthy(protected_p):
                return cons(xa_air_ra_tgt_fpsave(target), target[31])
            else:
                return cons(xa_air_ra_tgt_fp_unprot(target), target[32])
        elif al_eq(rk, sym("simd")):
            if al_truthy(protected_p):
                return cons(None, 0)
            else:
                return cons(xa_air_ra_tgt_fp(target), target[33])
        else:
            return cons(None, 0)

# Allowed candidate register list for an interval (never pinned, never reserved)
# Raw values crossing EITHER safepoint OR call cannot live in scratch / fp!
# When allow-raw-root-p is true (zero safepoints & max-stage==0 guaranteed),
# tgt-root (rbx/r14/r15 on x64) are saved/restored in raw area and unlocked for raw-int/ptr.
def xa_air_ra_cand_regs_opt(iv, target, allow_raw_root_p):
    return head(xa_air_ra_cand_regs_and_mask_opt(iv, target, allow_raw_root_p))

# Returns candidate registers for an interval under default policy (root registers withheld from raw ints).
def xa_air_ra_cand_regs(iv, target):
    return xa_air_ra_cand_regs_opt(iv, target, None)

# Returns true if physical register `preg` has no active interval overlapping start position `s`.
def xa_air_ra_reg_free_at_p(preg, s, active_regs):
    info = active_regs.get(preg)
    if (info is None):
        return True
    else:
        return al_bool((head(info) < s))

# Selects the first candidate register that is both free at `s` and unclobbered under bitmask `cmask`.
def xa_air_ra_pick_free_reg_fast(cands, iv, s, active_regs, cmask, rbits, clob_map):
    if (cands is None):
        return None
    else:
        r = head(cands)
        if (al_truthy(xa_air_ra_reg_free_at_p(r, s, active_regs)) and (not al_truthy(xa_air_ra_reg_clob_fast_p(r, iv, cmask, rbits, clob_map)))):
            return r
        else:
            return xa_air_ra_pick_free_reg_fast(tail(cands), iv, s, active_regs, cmask, rbits, clob_map)

# Selects the first candidate register that is both free at `s` and unclobbered wherever `iv` is live across.
def xa_air_ra_pick_free_reg(cands, iv, s, active_regs, clob_map):
    if (cands is None):
        return None
    else:
        r = head(cands)
        if (al_truthy(xa_air_ra_reg_free_at_p(r, s, active_regs)) and (not al_truthy(xa_air_ra_iv_clobbered_p(r, iv, clob_map)))):
            return r
        else:
            return xa_air_ra_pick_free_reg(tail(cands), iv, s, active_regs, clob_map)

# Moves stack slots whose active intervals ended strictly before `s` from the active min-heap to the free-slot heap.
def xa_air_ra_expire_slots(act_heap, free_heap, s):
    if ((act_heap is None) or (xa_air_ra_heap_min_key(act_heap) >= s)):
        return cons(act_heap, free_heap)
    else:
        slot = xa_air_ra_heap_min_val(act_heap)
        return xa_air_ra_expire_slots(xa_air_ra_heap_pop(act_heap), xa_air_ra_heap_push(free_heap, slot, slot), s)

# Allocates the lowest-indexed recycled stack slot available at `s`, or allocates a fresh slot index.
def xa_air_ra_alloc_slot(act_heap, free_heap, next_idx, s, e):
    exp = xa_air_ra_expire_slots(act_heap, free_heap, s)
    act1 = head(exp)
    free1 = tail(exp)
    if (not (free1 is None)):
        slot = xa_air_ra_heap_min_val(free1)
        free2 = xa_air_ra_heap_pop(free1)
        act2 = xa_air_ra_heap_push(act1, e, slot)
        return [slot, act2, free2, next_idx]
    else:
        act2 = xa_air_ra_heap_push(act1, e, next_idx)
        return [next_idx, act2, free1, al_wrap((next_idx + 1))]

# State for linear scan:
# (vec loc-map active-regs gc-act gc-free gc-next raw-act raw-free raw-next raw-sizes weight-m)
# Note: 16-byte SIMD raw slots are tracked separately in raw-sizes (sz=16) vs scalar (sz=8),
# and we never share a 16-byte raw slot with an 8-byte slot unless sized >= 16; slot 9 holds lazy `weight-m`.
# Assigns a GC or raw spill slot (tracking 16-byte SIMD slot sizes) to an interval in the linear-scan state.
def xa_air_ra_ls_spill_iv(iv, allow_gc_p, st):
    vid = xa_air_ra_iv_vid(iv)
    rk = xa_air_ra_rep_kind(xa_air_ra_iv_rep(iv))
    s = xa_air_ra_iv_start(iv)
    e = xa_air_ra_iv_end(iv)
    loc_map = st[0]
    active_regs = st[1]
    gc_act = st[2]
    gc_free = st[3]
    gc_next = st[4]
    raw_act = st[5]
    raw_free = st[6]
    raw_next = st[7]
    raw_sizes = st[8]
    wm = st[9]
    if (al_truthy(allow_gc_p) and al_eq(rk, sym("val"))):
        ar = xa_air_ra_alloc_slot(gc_act, gc_free, gc_next, s, e)
        slot = nth(0, ar)
        loc = [sym("gc-slot"), slot]
        return [map_put(loc_map, vid, loc), active_regs, nth(1, ar), nth(2, ar), nth(3, ar), raw_act, raw_free, raw_next, raw_sizes, wm]
    else:
        ar = xa_air_ra_alloc_slot(raw_act, raw_free, raw_next, s, e)
        slot = nth(0, ar)
        loc = [sym("raw-slot"), slot]
        sz = (16 if al_eq(rk, sym("simd")) else 8)
        prev_sz0 = raw_sizes.get(slot)
        prev_sz = (0 if (prev_sz0 is None) else prev_sz0)
        rs1 = (map_put(raw_sizes, slot, sz) if (sz > prev_sz) else raw_sizes)
        return [map_put(loc_map, vid, loc), active_regs, gc_act, gc_free, gc_next, nth(1, ar), nth(2, ar), nth(3, ar), rs1, wm]

# Evicts the non-fixed interval currently holding `preg` to a fresh spill slot and assigns `preg` to `iv`.
def xa_air_ra_ls_evict_and_take(iv, preg, allow_gc_p, st):
    vid = xa_air_ra_iv_vid(iv)
    e = xa_air_ra_iv_end(iv)
    loc_map = st[0]
    active_regs = st[1]
    gc_act = st[2]
    gc_free = st[3]
    gc_next = st[4]
    raw_act = st[5]
    raw_free = st[6]
    raw_next = st[7]
    raw_sizes = st[8]
    wm = st[9]
    ah = active_regs.get(preg)
    other_end = head(ah)
    other_iv = tail(ah)
    other_vid = xa_air_ra_iv_vid(other_iv)
    other_rk = xa_air_ra_rep_kind(xa_air_ra_iv_rep(other_iv))
    if al_equal(xa_air_ra_iv_fixed(other_iv), preg):
        return None
    elif al_truthy(xa_air_ra_adj_held_p(other_iv, preg, xa_air_ra_iv_start(iv), loc_map)):
        return None
    elif (al_truthy(allow_gc_p) and al_eq(other_rk, sym("val"))):
        slot = gc_next
        oloc = [sym("gc-slot"), slot]
        gc_act1 = xa_air_ra_heap_push(gc_act, other_end, slot)
        lm1 = map_put(map_put(loc_map, vid, preg), other_vid, oloc)
        ar1 = map_put(active_regs, preg, cons(e, iv))
        return [lm1, ar1, gc_act1, gc_free, al_wrap((gc_next + 1)), raw_act, raw_free, raw_next, raw_sizes, wm]
    else:
        slot = raw_next
        oloc = [sym("raw-slot"), slot]
        sz = (16 if al_eq(other_rk, sym("simd")) else 8)
        rs1 = map_put(raw_sizes, slot, sz)
        raw_act1 = xa_air_ra_heap_push(raw_act, other_end, slot)
        lm1 = map_put(map_put(loc_map, vid, preg), other_vid, oloc)
        ar1 = map_put(active_regs, preg, cons(e, iv))
        return [lm1, ar1, gc_act, gc_free, gc_next, raw_act1, raw_free, al_wrap((raw_next + 1)), rs1, wm]

# Builds a map from block ID to RPO position index for back-edge detection.
def xa_air_ra_ord_pos_loop(ord, idx, m):
    if (ord is None):
        return m
    else:
        return xa_air_ra_ord_pos_loop(tail(ord), al_wrap((idx + 1)), map_put(m, head(ord), idx))

# Appends backward CFG edges `(hdr-pos . latch-pos)` and marks loop-header block IDs for one block's successors.
def xa_air_ra_be_succs_loop(succs, src_pos, ord_pos, be_acc, hdr_m):
    if (succs is None):
        return cons(be_acc, hdr_m)
    else:
        sbid = head(succs)
        spos = ord_pos.get(sbid)
        if ((not (spos is None)) and (spos <= src_pos)):
            return xa_air_ra_be_succs_loop(tail(succs), src_pos, ord_pos, cons(cons(spos, src_pos), be_acc), map_put(hdr_m, sbid, True))
        else:
            return xa_air_ra_be_succs_loop(tail(succs), src_pos, ord_pos, be_acc, hdr_m)

# Collects all backward RPO index ranges `(lo . hi)` and loop-header block IDs across `order`.
def xa_air_ra_collect_backedges(ord, blks, ord_pos, be_acc, hdr_m):
    if (ord is None):
        return cons(be_acc, hdr_m)
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        src_pos = ord_pos.get(bid)
        sr = xa_air_ra_be_succs_loop(xa_air_ra_mblk_succs(blk), src_pos, ord_pos, be_acc, hdr_m)
        return xa_air_ra_collect_backedges(tail(ord), blks, ord_pos, head(sr), tail(sr))

# Counts enclosing back-edge spans containing RPO index `pos` (clamped at depth 2).
def xa_air_ra_loop_depth(pos, backedges, depth):
    if ((backedges is None) or (depth >= 2)):
        return depth
    else:
        be = head(backedges)
        if ((head(be) <= pos) and (pos <= tail(be))):
            return xa_air_ra_loop_depth(pos, tail(backedges), al_wrap((depth + 1)))
        else:
            return xa_air_ra_loop_depth(pos, tail(backedges), depth)

# Adds `delta` to `vid`'s accumulated spill weight in `wm`.
def xa_air_ra_w_add(vid, delta, wm):
    cur = wm.get(vid)
    return map_put(wm, vid, (delta if (cur is None) else al_wrap((cur + delta))))

# Adds `delta` spill weight for every operand vreg in `opnds`.
def xa_air_ra_w_opnds(opnds, delta, wm):
    if (opnds is None):
        return wm
    else:
        return xa_air_ra_w_opnds(tail(opnds), delta, xa_air_ra_w_add(xa_air_ra_opnd_vid(head(opnds)), delta, wm))

# Adds `delta` spill weight for every vreg ID in `vids`.
def xa_air_ra_w_vids(vids, delta, wm):
    if (vids is None):
        return wm
    else:
        return xa_air_ra_w_vids(tail(vids), delta, xa_air_ra_w_add(head(vids), delta, wm))

# Adds `delta` spill weight for source and destination vregs of edge-copy pairs.
def xa_air_ra_w_ec_pairs(pairs, delta, wm):
    if (pairs is None):
        return wm
    else:
        p = head(pairs)
        return xa_air_ra_w_ec_pairs(tail(pairs), delta, xa_air_ra_w_add(head(p), delta, xa_air_ra_w_add(tail(p), delta, wm)))

# Adds `delta` spill weight across all outgoing edge copies of a block.
def xa_air_ra_w_ecs(ecs, delta, wm):
    if (ecs is None):
        return wm
    else:
        return xa_air_ra_w_ecs(tail(ecs), delta, xa_air_ra_w_ec_pairs(nth(1, head(ecs)), delta, wm))

# Accumulates per-vreg spill weights across one block's MIR instructions.
def xa_air_ra_w_insts(minsts, i, n, bw, wm):
    if (i >= n):
        return wm
    else:
        mi = al_vec_ref(minsts, i)
        __th_1 = wm
        __th_2 = xa_air_ra_w_opnds(xa_air_ra_minst_uses(mi), bw, __th_1)
        __th_3 = xa_air_ra_w_opnds(xa_air_ra_minst_defs(mi), bw, __th_2)
        return xa_air_ra_w_insts(minsts, al_wrap((i + 1)), n, bw, __th_3)

# Accumulates loop-depth-weighted spill costs for all vregs across `order`.
def xa_air_ra_w_blks(ord, blks, ord_pos, backedges, hdr_m, wm):
    if (ord is None):
        return wm
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        pos = ord_pos.get(bid)
        bw = (1 if al_truthy(xa_air_ra_mblk_cold_p(blk)) else (8 if (backedges is None) else (lambda d: (8 if al_num_eq(d, 0) else (128 if al_num_eq(d, 1) else 2048)))(xa_air_ra_loop_depth(pos, backedges, 0))))
        params = xa_air_ra_mblk_params(blk)
        wm0 = (xa_air_ra_w_vids(params, al_wrap((2 * bw)), wm) if (pairp(params) and (bid in hdr_m)) else xa_air_ra_w_vids(params, bw, wm))
        minsts = xa_air_ra_mblk_minsts(blk)
        __th_1 = wm0
        __th_2 = xa_air_ra_w_insts(minsts, 0, al_len(minsts), bw, __th_1)
        __th_3 = xa_air_ra_w_ecs(xa_air_ra_mblk_edge_copies(blk), bw, __th_2)
        return xa_air_ra_w_blks(tail(ord), blks, ord_pos, backedges, hdr_m, __th_3)

# Computes per-vreg loop-depth-weighted spill costs for multi-block linear-scan eviction.
def xa_air_ra_compute_weights(order, blks):
    ord_pos = xa_air_ra_ord_pos_loop(order, 0, {})
    ber = xa_air_ra_collect_backedges(order, blks, ord_pos, None, {})
    return xa_air_ra_w_blks(order, blks, ord_pos, head(ber), tail(ber), {})

# Reads the accumulated spill weight for `vid`, defaulting to 0 when no weight table is active.
def xa_air_ra_iv_weight(vid, weight_m):
    if (weight_m is None):
        return 0
    else:
        w = weight_m.get(vid)
        if (w is None):
            return 0
        else:
            return w

# Computes the smoothed spill-density `weight * 1024 / (16 + max(0, e - s))` (with block weights
# 1/8/128/2048 for cold/depth0/depth1/depth2+) for linear-scan eviction decisions.
def xa_air_ra_iv_density(iv, weight_m):
    if (weight_m is None):
        return 0
    else:
        w = xa_air_ra_iv_weight(xa_air_ra_iv_vid(iv), weight_m)
        if (w <= 0):
            return 0
        else:
            s = xa_air_ra_iv_start(iv)
            e = xa_air_ra_iv_end(iv)
            span = (al_wrap((16 + al_wrap((e - s)))) if (e > s) else 16)
            return al_wrap((al_wrap((w * 1024)) // span))

# Binds `iv` to physical register `preg` in `loc-map` and updates its active endpoint in `active-regs`.
def xa_air_ra_ls_assign_reg(iv, preg, st):
    vid = xa_air_ra_iv_vid(iv)
    e = xa_air_ra_iv_end(iv)
    lm1 = map_put(st[0], vid, preg)
    ar1 = map_put(st[1], preg, cons(e, iv))
    return [lm1, ar1, st[2], st[3], st[4], st[5], st[6], st[7], st[8], st[9]]

# Spill-density eviction heuristic picking the lowest-density (farthest-end tie-break) non-fixed, unclobbered
# active register eligible when `(oend > e && ow <= iv-w)` or `2 * ow < iv-w`, while refusing to evict an interval
# whose total loop-weighted spill cost exceeds 2x the incoming interval's weight.
def xa_air_ra_ls_find_evict_cand(cands, iv, e, iv_w, iv_raw_w, active_regs, cmask, rbits, clob_map, weight_m, loc_map, best_preg, best_w, best_end):
    if (cands is None):
        return best_preg
    else:
        r = head(cands)
        info = active_regs.get(r)
        if ((not (info is None)) and (not al_truthy(xa_air_ra_reg_clob_fast_p(r, iv, cmask, rbits, clob_map)))):
            oend = head(info)
            oiv = tail(info)
            oraw = xa_air_ra_iv_weight(xa_air_ra_iv_vid(oiv), weight_m)
            ow = xa_air_ra_iv_density(oiv, weight_m)
            if ((not al_equal(xa_air_ra_iv_fixed(oiv), r)) and (not al_truthy(xa_air_ra_adj_held_p(oiv, r, xa_air_ra_iv_start(iv), loc_map))) and ((oraw < 128) or (oraw <= al_wrap((iv_raw_w * 2)))) and (((oend > e) and (ow <= iv_w)) or (al_wrap((ow * 2)) < iv_w)) and ((best_preg is None) or (ow < best_w) or (al_num_eq(ow, best_w) and (oend > best_end)))):
                return xa_air_ra_ls_find_evict_cand(tail(cands), iv, e, iv_w, iv_raw_w, active_regs, cmask, rbits, clob_map, weight_m, loc_map, r, ow, oend)
            else:
                return xa_air_ra_ls_find_evict_cand(tail(cands), iv, e, iv_w, iv_raw_w, active_regs, cmask, rbits, clob_map, weight_m, loc_map, best_preg, best_w, best_end)
        else:
            return xa_air_ra_ls_find_evict_cand(tail(cands), iv, e, iv_w, iv_raw_w, active_regs, cmask, rbits, clob_map, weight_m, loc_map, best_preg, best_w, best_end)

# True when an edge-copy source among `ps` owns register `preg`.
def xa_air_ra_adj_src_loc_p(ps, preg, loc_map):
    if (ps is None):
        return None
    elif al_equal(loc_map.get(head(ps)), preg):
        return True
    else:
        return xa_air_ra_adj_src_loc_p(tail(ps), preg, loc_map)

# True when active interval `oiv` may hold `preg` by edge-copy adjacency (it starts at `s`, where a source copied into
# it owning `preg` ends): evicting it would hand `preg` to another interval touching that source, which only the
# copy's own destination may do.
def xa_air_ra_adj_held_p(oiv, preg, s, loc_map):
    return (xa_air_ra_adj_src_loc_p(xa_air_ra_iv_ein(oiv), preg, loc_map) if al_num_eq(xa_air_ra_iv_start(oiv), s) else None)

# Accessor for an interval's soft register preference (an entry parameter's incoming ABI register), or `nil`.
def xa_air_ra_iv_pref(iv):
    return iv[10]

# Representation of vreg vid (vregs are indexed by their dense IDs), or nil when the vector disagrees.
def xa_air_ra_vid_rep(vregs, vid):
    if (numberp(vid) and (vid >= 0) and (vid < al_len(vregs))):
        vr = al_vec_ref(vregs, vid)
        if al_num_eq(xa_air_ra_vreg_id(vr), vid):
            return xa_air_ra_vreg_rep(vr)
        else:
            return None
    else:
        return None

# Maps entry-block parameter vregs to their incoming registers: GPR-class params take the target's integer
# argument registers in order, FP/SIMD params the first 8 FP registers (the backends' entry ABI split).
# A parameter whose representation is unknown stops the mapping (no guesses past it).
def xa_air_ra_param_prefs(params, vregs, target, gidx, fidx, m):
    if (params is None):
        return m
    else:
        vid = head(params)
        rep = xa_air_ra_vid_rep(vregs, vid)
        if (rep is None):
            return m
        else:
            rk = xa_air_ra_rep_kind(rep)
            fp_p = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
            args = xa_air_ra_tgt_args(target)
            reg = ((nth(fidx, xa_air_ra_tgt_fp(target)) if (fidx < 8) else None) if al_truthy(fp_p) else (nth(gidx, args) if (gidx < xa_list_len(args)) else None))
            return xa_air_ra_param_prefs(tail(params), vregs, target, (gidx if al_truthy(fp_p) else al_wrap((gidx + 1))), (al_wrap((fidx + 1)) if al_truthy(fp_p) else fidx), (m if (reg is None) else map_put(m, vid, reg)))

# Stores a soft register preference in slot 10 of the intervals in pref-m, copying only the list prefix
# up to the last annotated interval (left counts the preferences still to place).
def xa_air_ra_add_prefs(ivs, pref_m, left, acc):
    if ((ivs is None) or (left <= 0)):
        return xa_rev_prepend(acc, ivs)
    else:
        iv = head(ivs)
        p = pref_m.get(xa_air_ra_iv_vid(iv))
        if (p is None):
            return xa_air_ra_add_prefs(tail(ivs), pref_m, left, cons(iv, acc))
        else:
            return xa_air_ra_add_prefs(tail(ivs), pref_m, al_wrap((left - 1)), cons([iv[0], iv[1], iv[2], iv[3], iv[4], iv[5], iv[6], iv[7], iv[8], iv[9], p, xa_air_ra_iv_xp(iv), xa_air_ra_iv_ein(iv), xa_air_ra_iv_eout(iv)], acc))

# Attaches entry-parameter preferences so parameters stay in their incoming registers when those are free.
def xa_air_ra_prefer_entry_params(ivs, mfn, target):
    blks = xa_air_ra_mfn_blks(mfn)
    params = (xa_air_ra_mblk_params(blks[0]) if (al_len(blks) > 0) else None)
    pref_m = (None if (params is None) else xa_air_ra_param_prefs(params, xa_air_ra_mfn_vregs(mfn), target, 0, 0, {}))
    if ((pref_m is None) or al_num_eq(al_len(pref_m), 0)):
        return ivs
    else:
        return xa_air_ra_add_prefs(ivs, pref_m, al_len(pref_m), None)

# Scans copy partners `ps` for a register legal in `cands`/`cand-mask`, free at `s`, and unclobbered under `cmask`.
def xa_air_ra_pick_partner_loop(ps, iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map):
    if (ps is None):
        return None
    else:
        p = head(ps)
        ploc = loc_map.get(p)
        info = (active_regs.get(ploc) if stringp(ploc) else None)
        if (stringp(ploc) and ((info is None) or (head(info) < s)) and al_truthy(xa_air_ra_reg_in_cands_p(ploc, cands, cand_mask, rbits, bm_ok)) and (not al_truthy(xa_air_ra_reg_clob_fast_p(ploc, iv, cmask, rbits, clob_map)))):
            return ploc
        else:
            return xa_air_ra_pick_partner_loop(tail(ps), iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map)

# Scans outgoing block parameters `ps` for either the parameter's own allocated register or, when the parameter is
# not allocated yet (forward join), a sibling copy source's register so all arms of an if/cond/case coalesce.
def xa_air_ra_pick_eout_loop(ps, iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map, ein_m):
    if (ps is None):
        return None
    else:
        p = head(ps)
        ploc = loc_map.get(p)
        if stringp(ploc):
            info = active_regs.get(ploc)
            if (((info is None) or (head(info) < s)) and al_truthy(xa_air_ra_reg_in_cands_p(ploc, cands, cand_mask, rbits, bm_ok)) and (not al_truthy(xa_air_ra_reg_clob_fast_p(ploc, iv, cmask, rbits, clob_map)))):
                return ploc
            else:
                return xa_air_ra_pick_eout_loop(tail(ps), iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map, ein_m)
        else:
            sibs = (None if (ein_m is None) else ein_m.get(p))
            sr = (None if (sibs is None) else xa_air_ra_pick_partner_loop(sibs, iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map))
            if (not (sr is None)):
                return sr
            else:
                return xa_air_ra_pick_eout_loop(tail(ps), iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map, ein_m)

# Scans edge-copy sources `ps` of block parameter `iv` for one still holding its register right up to `iv`'s start
# `s` (its last read is the copy into this block): taking that register makes the copy a self-move.
def xa_air_ra_pick_adjacent_loop(ps, iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map):
    if (ps is None):
        return None
    else:
        p = head(ps)
        ploc = loc_map.get(p)
        info = (active_regs.get(ploc) if stringp(ploc) else None)
        if ((not (info is None)) and al_num_eq(head(info), s) and al_num_eq(xa_air_ra_iv_vid(tail(info)), p) and al_truthy(xa_air_ra_reg_in_cands_p(ploc, cands, cand_mask, rbits, bm_ok)) and (not al_truthy(xa_air_ra_reg_clob_fast_p(ploc, iv, cmask, rbits, clob_map)))):
            return ploc
        else:
            return xa_air_ra_pick_adjacent_loop(tail(ps), iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map)

# Copy-coalescing register hint for `iv`: an edge-copy source ending exactly at this block parameter's start, then
# any free register of an edge-copy source, then of a block parameter `iv` is copied into or a sibling source
# (see xa-air-ra-pick-eout-loop); nil when none qualifies.
def xa_air_ra_pick_partner_reg(iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map, ein_m):
    ein = xa_air_ra_iv_ein(iv)
    r0 = (None if (ein is None) else xa_air_ra_pick_adjacent_loop(ein, iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map))
    r1 = (r0 if ((not (r0 is None)) or (ein is None)) else xa_air_ra_pick_partner_loop(ein, iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map))
    if (r1 is None):
        return xa_air_ra_pick_eout_loop(xa_air_ra_iv_eout(iv), iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map, ein_m)
    else:
        return r1

# Replaces the cached lazy weight map in slot 9 of the linear-scan state `st`.
def xa_air_ra_ls_set_wm(st, wm):
    return [st[0], st[1], st[2], st[3], st[4], st[5], st[6], st[7], st[8], wm]

# Linear-scan allocation step honoring must-spill, fixed hints, tied coalescing, entry-parameter preferences,
# free regs, and density eviction (computing loop weights lazily on the first eviction).
def xa_air_ra_ls_step(iv, target, clob_map, allow_gc_p, allow_raw_root_p, ein_m, order, blks, st):
    s = xa_air_ra_iv_start(iv)
    e = xa_air_ra_iv_end(iv)
    cm = xa_air_ra_cand_regs_and_mask_opt(iv, target, allow_raw_root_p)
    cands = head(cm)
    cand_mask = tail(cm)
    if (cands is None):
        return xa_air_ra_ls_spill_iv(iv, allow_gc_p, st)
    elif (s < 0):
        return xa_air_ra_ls_assign_reg(iv, head(cands), st)
    else:
        rbits = xa_air_ra_tgt_reg_bits(target)
        bm_ok = xa_air_ra_tgt_bitmask_ok_p(target)
        cmask = xa_air_ra_iv_clob_mask(iv, cand_mask, clob_map)
        fixed = xa_air_ra_iv_fixed(iv)
        tied = xa_air_ra_iv_tied(iv)
        active_regs = st[1]
        loc_map = st[0]
        tloc = (None if (tied is None) else loc_map.get(tied))
        pref = xa_air_ra_iv_pref(iv)
        if ((not (fixed is None)) and al_truthy(xa_air_ra_reg_free_at_p(fixed, s, active_regs)) and al_truthy(xa_air_ra_reg_in_cands_p(fixed, cands, cand_mask, rbits, bm_ok)) and (not al_truthy(xa_air_ra_reg_clob_fast_p(fixed, iv, cmask, rbits, clob_map)))):
            return xa_air_ra_ls_assign_reg(iv, fixed, st)
        elif (stringp(tloc) and al_truthy(xa_air_ra_reg_free_at_p(tloc, s, active_regs)) and al_truthy(xa_air_ra_reg_in_cands_p(tloc, cands, cand_mask, rbits, bm_ok)) and (not al_truthy(xa_air_ra_reg_clob_fast_p(tloc, iv, cmask, rbits, clob_map)))):
            return xa_air_ra_ls_assign_reg(iv, tloc, st)
        else:
            ppick = (None if ((xa_air_ra_iv_ein(iv) is None) and (xa_air_ra_iv_eout(iv) is None)) else xa_air_ra_pick_partner_reg(iv, cands, cand_mask, s, active_regs, loc_map, cmask, rbits, bm_ok, clob_map, ein_m))
            if (not (ppick is None)):
                return xa_air_ra_ls_assign_reg(iv, ppick, st)
            elif ((not (pref is None)) and al_truthy(xa_air_ra_reg_free_at_p(pref, s, active_regs)) and al_truthy(xa_air_ra_reg_in_cands_p(pref, cands, cand_mask, rbits, bm_ok)) and (not al_truthy(xa_air_ra_reg_clob_fast_p(pref, iv, cmask, rbits, clob_map)))):
                return xa_air_ra_ls_assign_reg(iv, pref, st)
            else:
                reg = xa_air_ra_pick_free_reg_fast(cands, iv, s, active_regs, cmask, rbits, clob_map)
                if (not (reg is None)):
                    return xa_air_ra_ls_assign_reg(iv, reg, st)
                else:
                    wm0 = st[9]
                    weight_m = (xa_air_ra_compute_weights(order, blks) if al_eq(wm0, sym("lazy")) else wm0)
                    st1 = (xa_air_ra_ls_set_wm(st, weight_m) if al_eq(wm0, sym("lazy")) else st)
                    iv_raw_w = xa_air_ra_iv_weight(xa_air_ra_iv_vid(iv), weight_m)
                    iv_w = xa_air_ra_iv_density(iv, weight_m)
                    finfo = (active_regs.get(fixed) if ((not (fixed is None)) and al_truthy(xa_air_ra_reg_in_cands_p(fixed, cands, cand_mask, rbits, bm_ok)) and (not al_truthy(xa_air_ra_reg_clob_fast_p(fixed, iv, cmask, rbits, clob_map)))) else None)
                    can_ev_fixed = ((lambda foend: (lambda foiv: (lambda foraw: (lambda fow: (al_bool((not al_equal(xa_air_ra_iv_fixed(foiv), fixed))) and (al_bool((not al_truthy(xa_air_ra_adj_held_p(foiv, fixed, s, loc_map)))) and ((al_bool((foraw < 128)) or al_bool((foraw <= al_wrap((iv_raw_w * 2))))) and ((al_bool((foend > e)) and al_bool((fow <= iv_w))) or al_bool((al_wrap((fow * 2)) < iv_w)))))))(xa_air_ra_iv_density(foiv, weight_m)))(xa_air_ra_iv_weight(xa_air_ra_iv_vid(foiv), weight_m)))(tail(finfo)))(head(finfo)) if (not (finfo is None)) else None)
                    ev_reg = (fixed if al_truthy(can_ev_fixed) else xa_air_ra_ls_find_evict_cand(cands, iv, e, iv_w, iv_raw_w, active_regs, cmask, rbits, clob_map, weight_m, loc_map, None, 0, -1))
                    if (not (ev_reg is None)):
                        ev = xa_air_ra_ls_evict_and_take(iv, ev_reg, allow_gc_p, st1)
                        if (not (ev is None)):
                            return ev
                        else:
                            return xa_air_ra_ls_spill_iv(iv, allow_gc_p, st1)
                    else:
                        return xa_air_ra_ls_spill_iv(iv, allow_gc_p, st1)

# Drives the linear-scan allocator across all intervals sorted by start position.
def xa_air_ra_ls_loop(sorted_ivs, target, clob_map, allow_gc_p, allow_raw_root_p, ein_m, order, blks, st):
    if (sorted_ivs is None):
        return st
    else:
        return xa_air_ra_ls_loop(tail(sorted_ivs), target, clob_map, allow_gc_p, allow_raw_root_p, ein_m, order, blks, xa_air_ra_ls_step(head(sorted_ivs), target, clob_map, allow_gc_p, allow_raw_root_p, ein_m, order, blks, st))

# Collects the set of all physical registers actually assigned to at least one vreg.
def xa_air_ra_collect_used_regs_map(vregs: list[Any], i: int, n: int, loc_map: dict[Any, Any], used_m: XaAirRaStrSet) -> XaAirRaStrSet:
    if (i >= n):
        return used_m
    else:
        vid = xa_air_ra_vreg_id(al_vec_ref(vregs, i))
        loc = loc_map.get(vid)
        if stringp(loc):
            return xa_air_ra_collect_used_regs_map(vregs, al_wrap((i + 1)), n, loc_map, map_put(used_m, loc, True))
        else:
            return xa_air_ra_collect_used_regs_map(vregs, al_wrap((i + 1)), n, loc_map, used_m)

# Filters a target callee-saved register list down to registers used by the allocation, preserving canonical ABI order.
def xa_air_ra_filter_ordered_used(regs: XaAirRaRegList, used_m: XaAirRaStrSet, acc: XaAirRaRegList) -> XaAirRaRegList:
    if (regs is None):
        return reverse(acc)
    else:
        r = head(regs)
        if (r in used_m):
            return xa_air_ra_filter_ordered_used(tail(regs), used_m, cons(r, acc))
        else:
            return xa_air_ra_filter_ordered_used(tail(regs), used_m, acc)

# Shifts spilled `(gc-slot i)` indices up by `k` to reserve low GC slots `0..k-1` for callee-saved root registers.
def xa_air_ra_offset_gc_loc_map(vregs, i, n, k, loc_map, acc_m, acc_list):
    if (i >= n):
        return cons(acc_m, xa_air_list_to_vec(reverse(acc_list)))
    else:
        vid = xa_air_ra_vreg_id(al_vec_ref(vregs, i))
        loc = loc_map.get(vid)
        nloc = ([sym("gc-slot"), al_wrap((k + nth(1, loc)))] if ((k > 0) and al_truthy(xa_air_ra_gc_slot_p(loc))) else loc)
        return xa_air_ra_offset_gc_loc_map(vregs, al_wrap((i + 1)), n, k, loc_map, map_put(acc_m, vid, nloc), cons(nloc, acc_list))

# Post-allocation constraint-lowering pass over every minst (shared by BOTH allocate and allocate-fast!):
# - Pre-inst: (use vid (fixed preg)) where loc != preg -> (ipos, vid, 'fixup-in, preg, loc, in-fl-pre, 'mov-noflags)
# - Pre-inst: (use vid any/...) where loc is a slot -> (ipos, vid, 'reload, 'scratch-tmp, loc, in-fl-pre, 'mov-noflags)
# - Pre-inst: (def dvid (tied use-idx)) where loc(dvid) != loc(uvid) -> (ipos, dvid, 'tied-copy, loc(dvid), loc(uvid), in-fl-pre, 'mov-noflags)
# - Post-inst: (def dvid (fixed preg)) where loc != preg -> (dpos, dvid, 'fixup-out, loc, preg, in-fl-post, 'mov-noflags)
# - Post-inst: (def dvid non-fixed) where loc is a slot -> (dpos, dvid, 'spill, loc, 'scratch-tmp, in-fl-post, 'mov-noflags)
def xa_air_ra_lower_uses(uses, ipos, loc_map, in_fl_pre, acc):
    if (uses is None):
        return acc
    else:
        u = head(uses)
        vid = xa_air_ra_opnd_vid(u)
        con = xa_air_ra_opnd_con(u)
        loc = loc_map.get(vid)
        if (pairp(con) and al_eq(head(con), sym("fixed"))):
            preg = nth(1, con)
            if al_equal(loc, preg):
                return xa_air_ra_lower_uses(tail(uses), ipos, loc_map, in_fl_pre, acc)
            else:
                return xa_air_ra_lower_uses(tail(uses), ipos, loc_map, in_fl_pre, cons([ipos, vid, sym("fixup-in"), preg, loc, in_fl_pre, sym("mov-noflags")], acc))
        elif al_truthy(xa_air_ra_any_slot_p(loc)):
            return xa_air_ra_lower_uses(tail(uses), ipos, loc_map, in_fl_pre, cons([ipos, vid, sym("reload"), sym("scratch-tmp"), loc, in_fl_pre, sym("mov-noflags")], acc))
        else:
            return xa_air_ra_lower_uses(tail(uses), ipos, loc_map, in_fl_pre, acc)

# Emits pre-inst `tied-copy` moves and post-inst `fixup-out`/`spill` moves for each instruction's def operands.
def xa_air_ra_lower_defs(defs, uses, ipos, loc_map, fr_cur, in_fl_pre, acc):
    if (defs is None):
        return acc
    else:
        d = head(defs)
        dvid = xa_air_ra_opnd_vid(d)
        con = xa_air_ra_opnd_con(d)
        dpos = (ipos if al_eq(con, sym("early")) else al_wrap((ipos + 1)))
        dloc = loc_map.get(dvid)
        in_fl_post = xa_air_ra_in_flag_post_sorted_p(dpos, fr_cur)
        acc1 = ((lambda uidx: ((lambda uvid: (lambda uloc: (acc if al_equal(dloc, uloc) else cons([ipos, dvid, sym("tied-copy"), dloc, uloc, in_fl_pre, sym("mov-noflags")], acc)))(loc_map.get(uvid)))(xa_air_ra_opnd_vid(nth(uidx, uses))) if (numberp(uidx) and (uidx >= 0) and (uidx < xa_list_len(uses))) else acc))(nth(1, con)) if (pairp(con) and al_eq(head(con), sym("tied")) and pairp(tail(con))) else acc)
        acc2 = ((lambda preg: (acc1 if al_equal(dloc, preg) else cons([dpos, dvid, sym("fixup-out"), dloc, preg, in_fl_post, sym("mov-noflags")], acc1)))(nth(1, con)) if (pairp(con) and al_eq(head(con), sym("fixed"))) else (cons([dpos, dvid, sym("spill"), dloc, sym("scratch-tmp"), in_fl_post, sym("mov-noflags")], acc1) if al_truthy(xa_air_ra_any_slot_p(dloc)) else acc1))
        return xa_air_ra_lower_defs(tail(defs), uses, ipos, loc_map, fr_cur, in_fl_pre, acc2)

# Walks one block's instructions in order to lower use and def operand constraints while tracking flag liveness.
def xa_air_ra_lower_insts(minsts, i, n, bstart, loc_map, fr_cur, acc):
    if (i >= n):
        return cons(acc, fr_cur)
    else:
        ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))))
        fr_cur1 = xa_air_ra_advance_fr(ipos, fr_cur)
        mi = al_vec_ref(minsts, i)
        uses = xa_air_ra_minst_uses(mi)
        defs = xa_air_ra_minst_defs(mi)
        in_fl_pre = xa_air_ra_in_flag_pre_sorted_p(ipos, fr_cur1)
        __th_1 = acc
        __th_2 = xa_air_ra_lower_uses(uses, ipos, loc_map, in_fl_pre, __th_1)
        __th_3 = xa_air_ra_lower_defs(defs, uses, ipos, loc_map, fr_cur1, in_fl_pre, __th_2)
        return xa_air_ra_lower_insts(minsts, al_wrap((i + 1)), n, bstart, loc_map, fr_cur1, __th_3)

# Runs the post-allocation constraint-lowering pass across all blocks in RPO order.
def xa_air_ra_lower_constraints_blks(blks, ord, blk_spans, loc_map, fr_cur, acc):
    if (ord is None):
        return reverse(acc)
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        bstart = head(blk_spans.get(bid))
        minsts = xa_air_ra_mblk_minsts(blk)
        ir = xa_air_ra_lower_insts(minsts, 0, al_len(minsts), bstart, loc_map, fr_cur, acc)
        return xa_air_ra_lower_constraints_blks(blks, tail(ord), blk_spans, loc_map, tail(ir), head(ir))

# Segregate 16-byte SIMD slots on 16-byte boundaries before 8-byte scalar slots
def xa_air_ra_raw_layout_stats(i, raw_next, raw_sizes, n16, n8):
    if (i >= raw_next):
        return cons(n16, n8)
    else:
        sz0 = raw_sizes.get(i)
        sz = (8 if (sz0 is None) else sz0)
        if (sz > 8):
            return xa_air_ra_raw_layout_stats(al_wrap((i + 1)), raw_next, raw_sizes, al_wrap((n16 + 1)), n8)
        else:
            return xa_air_ra_raw_layout_stats(al_wrap((i + 1)), raw_next, raw_sizes, n16, al_wrap((n8 + 1)))

# Pairs each saved GC root register with its dedicated low GC slot index `0..k-1`.
def xa_air_ra_mk_saved_root_slots(roots, idx, acc):
    if (roots is None):
        return reverse(acc)
    else:
        return xa_air_ra_mk_saved_root_slots(tail(roots), al_wrap((idx + 1)), cons(cons(idx, head(roots)), acc))

# Region-based arena-exit scrub plan:
# - live-locs: ONLY locations of vregs truly live ACROSS ae-pos (s < ae-pos < e) (NEVER res-vids!)
# - scrub-locs: locations of ALL val vregs born in closing-rid (regardless of linear position!)
#               not live across ae-pos.
def xa_air_ra_live_across_ae_locs(ivs, ae_pos, loc_map, acc_m):
    if (ivs is None):
        return acc_m
    else:
        iv = head(ivs)
        vid = xa_air_ra_iv_vid(iv)
        rk = xa_air_ra_rep_kind(xa_air_ra_iv_rep(iv))
        s = xa_air_ra_iv_start(iv)
        e = xa_air_ra_iv_end(iv)
        live_p = (al_bool((s >= 0)) and (al_bool((s < ae_pos)) and al_bool((ae_pos < e))))
        if (al_truthy(live_p) and al_eq(rk, sym("val"))):
            loc = loc_map.get(vid)
            if (not (loc is None)):
                return xa_air_ra_live_across_ae_locs(tail(ivs), ae_pos, loc_map, map_put(acc_m, loc, True))
            else:
                return xa_air_ra_live_across_ae_locs(tail(ivs), ae_pos, loc_map, acc_m)
        else:
            return xa_air_ra_live_across_ae_locs(tail(ivs), ae_pos, loc_map, acc_m)

# Collects GC slots and root registers holding dead `val` vregs born in `closing-rid` that must be zeroed at arena exit.
def xa_air_ra_scrub_locs_for_ae(ivs, closing_rid, res_vids, live_locs, loc_map, target, seen, acc):
    if (ivs is None):
        return reverse(acc)
    else:
        iv = head(ivs)
        vid = xa_air_ra_iv_vid(iv)
        rk = xa_air_ra_rep_kind(xa_air_ra_iv_rep(iv))
        ab_rid = xa_air_ra_iv_arena_born(iv)
        matches_region = (al_bool((not (ab_rid is None))) and (al_bool((closing_rid is None)) or al_bool(al_num_eq(ab_rid, closing_rid))))
        if (al_truthy(matches_region) and al_eq(rk, sym("val")) and (not al_truthy(xa_air_ra_in_list_p(vid, res_vids)))):
            loc = loc_map.get(vid)
            if (loc is None):
                return xa_air_ra_scrub_locs_for_ae(tail(ivs), closing_rid, res_vids, live_locs, loc_map, target, seen, acc)
            else:
                scrubbable = al_or(xa_air_ra_gc_slot_p(loc), lambda: (xa_air_ra_tgt_is_root_p(target, loc) if stringp(loc) else None))
                if (al_truthy(scrubbable) and (not (loc in live_locs)) and (not (loc in seen))):
                    return xa_air_ra_scrub_locs_for_ae(tail(ivs), closing_rid, res_vids, live_locs, loc_map, target, map_put(seen, loc, True), cons(loc, acc))
                else:
                    return xa_air_ra_scrub_locs_for_ae(tail(ivs), closing_rid, res_vids, live_locs, loc_map, target, seen, acc)
        else:
            return xa_air_ra_scrub_locs_for_ae(tail(ivs), closing_rid, res_vids, live_locs, loc_map, target, seen, acc)

# Builds the `(ae-pos scrub-locs)` scrub plan for every `h.arena.exit` instruction in the function.
def xa_air_ra_build_scrub_plan(ae_list, ivs, loc_map, target, acc):
    if (ae_list is None):
        return reverse(acc)
    else:
        ae = head(ae_list)
        ae_pos = nth(0, ae)
        res_vids = nth(1, ae)
        closing_rid = nth(2, ae)
        live_locs = xa_air_ra_live_across_ae_locs(ivs, ae_pos, loc_map, {})
        scrub_locs = xa_air_ra_scrub_locs_for_ae(ivs, closing_rid, res_vids, live_locs, loc_map, target, {}, None)
        return xa_air_ra_build_scrub_plan(tail(ae_list), ivs, loc_map, target, cons([ae_pos, scrub_locs], acc))

# Resolve edge-copies on all blocks using loc-map, tagging SIMD slots for class-safe cycle breaking
# Re-tags raw stack slots belonging to `simd` vregs as `simd-slot` so parallel-copy resolution uses 16-byte temps.
def xa_air_ra_parcopy_tag_loc(vid, loc, vrep_m):
    if (al_truthy(xa_air_ra_raw_slot_p(loc)) and (not (vrep_m is None))):
        rep = vrep_m.get(vid)
        if ((not (rep is None)) and al_equal(rep, "simd")):
            return [sym("simd-slot"), nth(1, loc)]
        else:
            return loc
    else:
        return loc

# Maps `(dst-vid . src-vid)` edge-copy pairs into allocated physical locations with SIMD slot tagging.
def xa_air_ra_map_ec_pairs(pairs, loc_map, vrep_m, acc):
    if (pairs is None):
        return reverse(acc)
    else:
        p = head(pairs)
        dvid = head(p)
        svid = tail(p)
        dloc = loc_map.get(dvid)
        sloc = loc_map.get(svid)
        if ((not (dloc is None)) and (not (sloc is None))):
            return xa_air_ra_map_ec_pairs(tail(pairs), loc_map, vrep_m, cons(cons(xa_air_ra_parcopy_tag_loc(dvid, dloc, vrep_m), xa_air_ra_parcopy_tag_loc(svid, sloc, vrep_m)), acc))
        else:
            return xa_air_ra_map_ec_pairs(tail(pairs), loc_map, vrep_m, acc)

# Resolves every outgoing SSA edge-copy list of one block into sequentialized move lists.
def xa_air_ra_resolve_blk_ecs(ecs, bid, loc_map, vrep_m, tmp_reg, acc):
    if (ecs is None):
        return acc
    else:
        e = head(ecs)
        sbid = nth(0, e)
        loc_pairs = xa_air_ra_map_ec_pairs(nth(1, e), loc_map, vrep_m, None)
        movs = xa_air_ra_resolve_parcopy(loc_pairs, tmp_reg)
        return xa_air_ra_resolve_blk_ecs(tail(ecs), bid, loc_map, vrep_m, tmp_reg, cons([bid, sbid, movs], acc))

# Resolves all CFG edge-copies across the function in RPO order using the target's reserved temp register.
def xa_air_ra_resolve_all_parcopies(ord, blks, loc_map, vrep_m, tmp_reg, acc):
    if (ord is None):
        return reverse(acc)
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        acc1 = xa_air_ra_resolve_blk_ecs(xa_air_ra_mblk_edge_copies(blk), bid, loc_map, vrep_m, tmp_reg, acc)
        return xa_air_ra_resolve_all_parcopies(tail(ord), blks, loc_map, vrep_m, tmp_reg, acc1)

def xa_air_ra_offset_gc_loc_only(vregs, i, n, k, loc_map):
    if (i >= n):
        return loc_map
    else:
        vid = xa_air_ra_vreg_id(al_vec_ref(vregs, i))
        loc = loc_map.get(vid)
        if al_truthy(xa_air_ra_gc_slot_p(loc)):
            return xa_air_ra_offset_gc_loc_only(vregs, al_wrap((i + 1)), n, k, map_put(loc_map, vid, [sym("gc-slot"), al_wrap((k + nth(1, loc)))]))
        else:
            return xa_air_ra_offset_gc_loc_only(vregs, al_wrap((i + 1)), n, k, loc_map)

def xa_air_ra_build_simd_vrep_map(vregs, i, n, m):
    if (i >= n):
        return m
    else:
        vr = al_vec_ref(vregs, i)
        rep = xa_air_ra_vreg_rep(vr)
        if al_equal(rep, "simd"):
            return xa_air_ra_build_simd_vrep_map(vregs, al_wrap((i + 1)), n, map_put(m, xa_air_ra_vreg_id(vr), rep))
        else:
            return xa_air_ra_build_simd_vrep_map(vregs, al_wrap((i + 1)), n, m)

def xa_air_ra_has_any_ecs_p(ord, blks):
    if (ord is None):
        return None
    elif (not (xa_air_ra_mblk_edge_copies(al_vec_ref(blks, head(ord))) is None)):
        return True
    else:
        return xa_air_ra_has_any_ecs_p(tail(ord), blks)

# Indexes each vreg ID to its normalized rep string for SIMD slot tagging during edge-copy resolution.
def xa_air_ra_build_vrep_map(vregs, i, n, m):
    if (i >= n):
        return m
    else:
        vr = al_vec_ref(vregs, i)
        return xa_air_ra_build_vrep_map(vregs, al_wrap((i + 1)), n, map_put(m, xa_air_ra_vreg_id(vr), xa_air_ra_vreg_rep(vr)))

# Cold-safepoint positions strictly inside the linear span (s, e), for span-only (fast allocator) intervals.
def xa_air_ra_span_csps_loop(v, k, e, acc):
    if ((k >= al_len(v)) or (al_vec_ref(v, k) >= e)):
        return reverse(acc)
    else:
        return xa_air_ra_span_csps_loop(v, al_wrap((k + 1)), e, cons(al_vec_ref(v, k), acc))

# Cold-safepoint positions an interval with only a linear span (s, e) may be live across.
def xa_air_ra_span_csps(csp_v, s, e):
    if (s < 0):
        return None
    else:
        return xa_air_ra_span_csps_loop(csp_v, xa_air_ra_vec_first_gt(csp_v, s, 0, al_len(csp_v)), e, None)

# Adds save entry `ent` under every cold-safepoint position of `ps`.
def xa_air_ra_save_add(ps, csp_m, ent, m):
    if (ps is None):
        return m
    elif (head(ps) in csp_m):
        return xa_air_ra_save_add(tail(ps), csp_m, ent, map_put(m, head(ps), cons(ent, m.get(head(ps)))))
    else:
        return xa_air_ra_save_add(tail(ps), csp_m, ent, m)

# Groups the intervals held in caller-saved registers (scratch or FP class) by the cold-safepoint positions they are
# live across (hole-aware crossed positions, else the linear span): `pos -> ((vid loc rk) ...)`.
def xa_air_ra_save_group(ivs, csp_m, csp_v, loc_map, target, m):
    if (ivs is None):
        return m
    else:
        iv = head(ivs)
        vid = xa_air_ra_iv_vid(iv)
        loc = loc_map.get(vid)
        if (stringp(loc) and (al_truthy(xa_air_ra_tgt_is_scratch_p(target, loc)) or al_truthy(xa_air_ra_tgt_is_fp_p(target, loc)))):
            xp = xa_air_ra_iv_xp(iv)
            return xa_air_ra_save_group(tail(ivs), csp_m, csp_v, loc_map, target, xa_air_ra_save_add((xa_air_ra_span_csps(csp_v, xa_air_ra_iv_start(iv), xa_air_ra_iv_end(iv)) if al_eq(xp, sym("span")) else xp), csp_m, [vid, loc, xa_air_ra_rep_kind(xa_air_ra_iv_rep(iv))], m))
        else:
            return xa_air_ra_save_group(tail(ivs), csp_m, csp_v, loc_map, target, m)

# Assigns one position's save slots: `val` entries take GC save slots gc-base.., other scalars raw save slots
# raw-base..; returns `(pairs kv kr)` with pairs `((loc save-loc rk) ...)`. A SIMD entry fails closed (SIMD values
# never stay in registers across a cold safepoint).
def xa_air_ra_save_assign(ents, gc_base, raw_base, kv, kr, acc):
    if (ents is None):
        return [reverse(acc), kv, kr]
    else:
        ent = head(ents)
        loc = nth(1, ent)
        rk = nth(2, ent)
        if al_eq(rk, sym("val")):
            return xa_air_ra_save_assign(tail(ents), gc_base, raw_base, al_wrap((kv + 1)), kr, cons([loc, [sym("gc-slot"), al_wrap((gc_base + kv))], rk], acc))
        elif al_eq(rk, sym("simd")):
            raise RuntimeError(("air-ra: SIMD register live across a cold safepoint: " + loc))
        else:
            return xa_air_ra_save_assign(tail(ents), gc_base, raw_base, kv, al_wrap((kr + 1)), cons([loc, [sym("raw-slot"), al_wrap((raw_base + kr))], rk], acc))

# Builds the save plan over ascending cold-safepoint positions: `(plan k-gc k-raw)` with plan
# `((pos (loc save-loc rk) ...) ...)` and the save slot counts (maximum over positions; slots are shared).
def xa_air_ra_save_plan_loop(poss, grp, gc_base, raw_base, kg, kr, acc):
    if (poss is None):
        return [reverse(acc), kg, kr]
    else:
        ents = grp.get(head(poss))
        if (ents is None):
            return xa_air_ra_save_plan_loop(tail(poss), grp, gc_base, raw_base, kg, kr, acc)
        else:
            r = xa_air_ra_save_assign(reverse(ents), gc_base, raw_base, 0, 0, None)
            return xa_air_ra_save_plan_loop(tail(poss), grp, gc_base, raw_base, xa_air_ra_max2(kg, nth(1, r)), xa_air_ra_max2(kr, nth(2, r)), cons(cons(head(poss), nth(0, r)), acc))

# Save plan of a finished allocation (`(plan k-gc k-raw)`, all empty without cold safepoints); `gc-base` is the
# first free final GC slot index (after saved roots and GC spill slots), `raw-base` the first free raw slot.
def xa_air_ra_build_save_plan(csps, ivs, loc_map, target, gc_base, raw_base):
    if (csps is None):
        return [None, 0, 0]
    else:
        grp = xa_air_ra_save_group(ivs, xa_air_ra_wl_set_loop(csps, {}), xa_air_list_to_vec(csps), loc_map, target, {})
        if al_num_eq(al_len(grp), 0):
            return [None, 0, 0]
        else:
            return xa_air_ra_save_plan_loop(csps, grp, gc_base, raw_base, 0, 0, None)

# Computes final GC/raw frame layout, shifts GC slots past saved roots, lowers constraints, and builds scrub/parcopy plans.
def xa_air_ra_finalize_frame_and_res_opts(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p, need_moves_p):
    vregs = xa_air_ra_mfn_vregs(mfn)
    nv = al_len(vregs)
    blks = xa_air_ra_mfn_blks(mfn)
    has_catch = al_bool((not (xa_air_ra_mfn_has_catch(mfn) is None)))
    has_sp = (True if (not (xa_air_ra_mfn_has_safepoint(mfn) is None)) else (True if (not (xa_air_ra_ivinfo_safepoints(ivinfo) is None)) else (True if (not (xa_air_ra_ivinfo_csps(ivinfo) is None)) else (has_catch if al_truthy(has_catch) else al_bool((gc_next > 0))))))
    used_m = xa_air_ra_collect_used_regs_map(vregs, 0, nv, loc_map, {})
    saved_root_names = (xa_air_ra_tgt_root(target) if al_truthy(has_catch) else xa_air_ra_filter_ordered_used(xa_air_ra_tgt_root(target), used_m, None))
    saved_rawsave = (xa_air_ra_tgt_rawsave(target) if al_truthy(has_catch) else xa_air_ra_filter_ordered_used(xa_air_ra_tgt_rawsave(target), used_m, None))
    saved_fpsave = (xa_air_ra_tgt_fpsave(target) if al_truthy(has_catch) else xa_air_ra_filter_ordered_used(xa_air_ra_tgt_fpsave(target), used_m, None))
    k_roots = xa_list_len(saved_root_names)
    counted_p = al_bool((not (has_sp is None)))
    k_shift = (k_roots if al_truthy(counted_p) else 0)
    splan = xa_air_ra_build_save_plan(xa_air_ra_ivinfo_csps(ivinfo), ivs, loc_map, target, al_wrap((k_shift + gc_next)), raw_next)
    _splan_ok = (raise_err("air-ra: cold-safepoint GC save slots need a counted frame") if ((not al_truthy(counted_p)) and (nth(1, splan) > 0)) else None)
    gc_next_s = al_wrap((gc_next + nth(1, splan)))
    raw_next_s = al_wrap((raw_next + nth(2, splan)))
    loc_pair = (xa_air_ra_offset_gc_loc_map(vregs, 0, nv, k_shift, loc_map, {}, None) if al_truthy(need_moves_p) else cons((xa_air_ra_offset_gc_loc_only(vregs, 0, nv, k_shift, loc_map) if ((k_shift > 0) and (gc_next > 0)) else loc_map), None))
    final_loc_map = head(loc_pair)
    final_loc_vec = tail(loc_pair)
    align = xa_air_ra_tgt_stack_align(target)
    n_gc_raw = (al_wrap((k_roots + gc_next_s)) if al_truthy(counted_p) else 0)
    n_gc_slots = (al_wrap((n_gc_raw + 1)) if (al_truthy(counted_p) and al_num_eq(align, 16) and al_num_eq((al_wrap((1 + n_gc_raw)) % 2), 1)) else n_gc_raw)
    saved_roots = (xa_air_ra_mk_saved_root_slots(saved_root_names, 0, None) if al_truthy(counted_p) else saved_root_names)
    rlay = xa_air_ra_raw_layout_stats(0, raw_next_s, raw_sizes, 0, 0)
    n16 = head(rlay)
    n8 = tail(rlay)
    eff_align = (xa_air_ra_max2(16, align) if (n16 > 0) else align)
    spill_raw_bytes = al_wrap((al_wrap((16 * n16)) + al_wrap((8 * n8))))
    save_raw_bytes = al_wrap((8 * al_wrap(((0 if al_truthy(counted_p) else k_roots) + al_wrap((xa_list_len(saved_rawsave) + xa_list_len(saved_fpsave)))))))
    raw_bytes = xa_air_ra_align_up(al_wrap((spill_raw_bytes + save_raw_bytes)), eff_align)
    hdr_gc_bytes = (al_wrap((8 * al_wrap((1 + n_gc_slots)))) if al_truthy(counted_p) else 0)
    total_frame_bytes = xa_air_ra_align_up(al_wrap((hdr_gc_bytes + raw_bytes)), eff_align)
    flag_ranges = xa_air_ra_ivinfo_flag_ranges(ivinfo)
    blk_spans = xa_air_ra_ivinfo_blk_spans(ivinfo)
    moves = (xa_air_ra_lower_constraints_blks(blks, order, blk_spans, final_loc_map, flag_ranges, None) if al_truthy(need_moves_p) else None)
    ae_list = xa_air_ra_ivinfo_arena_exits(ivinfo)
    scrub_plan = (None if (ae_list is None) else xa_air_ra_build_scrub_plan(ae_list, ivs, final_loc_map, target, None))
    parcopies = (None if (al_truthy(skip_parcopy_p) or (not al_truthy(xa_air_ra_has_any_ecs_p(order, blks)))) else (lambda resv: (lambda tmp_reg: (lambda vrep_m: xa_air_ra_resolve_all_parcopies(order, blks, final_loc_map, vrep_m, tmp_reg, None))(xa_air_ra_build_simd_vrep_map(vregs, 0, nv, {})))(("r11" if (resv is None) else head(resv))))(xa_air_ra_tgt_reserved(target)))
    return [sym("ra-result"), mode, xa_air_ra_tgt_name(target), final_loc_map, final_loc_vec, counted_p, n_gc_slots, saved_roots, saved_rawsave, saved_fpsave, raw_bytes, total_frame_bytes, scrub_plan, parcopies, moves, order, ivinfo, nth(0, splan)]

def xa_air_ra_finalize_frame_and_res_opt(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p):
    return xa_air_ra_finalize_frame_and_res_opts(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p, True)

# Standard frame-finalization entry point with full edge-copy resolution enabled.
def xa_air_ra_finalize_frame_and_res(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes):
    return xa_air_ra_finalize_frame_and_res_opts(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, None, True)

# Accumulates 16-byte-aligned stack offsets for constant-sized `l.alloca` instructions in one AIR block.
def xa_air_ra_scan_allocas_insts(insts, i, n, tot, offs_m):
    if (i >= n):
        return cons(tot, offs_m)
    else:
        inst = xa_air_v_inst_at(insts, i)
        opstr = str(xa_air_inst_op(inst))
        if al_equal(opstr, "l.alloca"):
            dsts = xa_air_inst_dsts(inst)
            args = xa_air_inst_args(inst)
            d0 = (xa_air_v_dst_name(head(dsts)) if pairp(dsts) else None)
            a0 = (head(args) if pairp(args) else None)
            sz = (xa_air_v_op_arg1(a0) if ((not (a0 is None)) and al_eq(xa_air_v_op_tag(a0), sym("imm-i"))) else 0)
            asz = (xa_air_ra_align_up(sz, 16) if (sz > 0) else 0)
            if ((not (d0 is None)) and (asz > 0)):
                return xa_air_ra_scan_allocas_insts(insts, al_wrap((i + 1)), n, al_wrap((tot + asz)), map_put(offs_m, d0, tot))
            else:
                return xa_air_ra_scan_allocas_insts(insts, al_wrap((i + 1)), n, tot, offs_m)
        else:
            return xa_air_ra_scan_allocas_insts(insts, al_wrap((i + 1)), n, tot, offs_m)

# Scans all AIR blocks to compute total static `l.alloca` bytes and per-destination stack offsets.
def xa_air_ra_scan_allocas_blks(blocks, b, nb, tot, offs_m):
    if (b >= nb):
        return cons(tot, offs_m)
    else:
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        res = xa_air_ra_scan_allocas_insts(insts, 0, xa_air_v_ninsts(insts), tot, offs_m)
        return xa_air_ra_scan_allocas_blks(blocks, al_wrap((b + 1)), nb, head(res), tail(res))

# Entry point computing `(total-bytes . dst-offset-map)` for fixed-size `l.alloca` buffers in an AIR function.
def xa_air_ra_scan_allocas(fn):
    blocks = xa_air_fn_blocks(fn)
    return xa_air_ra_scan_allocas_blks(blocks, 0, xa_air_v_nblks(blocks), 0, {})

# Detects trivial single-block functions (no edges, edge copies, or catch) that can bypass RPO and liveness.
def xa_air_ra_single_blk_p(mfn):
    blks = xa_air_ra_mfn_blks(mfn)
    if (not al_num_eq(al_len(blks), 1)):
        return None
    else:
        blk0 = blks[0]
        return (al_bool((xa_air_ra_mblk_succs(blk0) is None)) and (al_bool((xa_air_ra_mblk_edge_copies(blk0) is None)) and (al_bool((xa_air_ra_mfn_has_catch(mfn) is None)) and al_bool((not al_truthy(xa_air_ra_mblk_handler_p(blk0)))))))

# Returns true if a call has any overflow/unfixed use operand requiring backend staging slots.
def xa_air_ra_uses_has_unfixed_p(uses):
    if (uses is None):
        return None
    else:
        con = xa_air_ra_opnd_con(head(uses))
        if (pairp(con) and al_eq(head(con), sym("fixed"))):
            return xa_air_ra_uses_has_unfixed_p(tail(uses))
        else:
            return True

# Checks whether any instruction in a block may need backend staging slots (which prevents unlocking root regs for raw ints).
def xa_air_ra_insts_may_stage_p(minsts, i, n):
    if (i >= n):
        return None
    else:
        mi = al_vec_ref(minsts, i)
        op = xa_air_ra_minst_op(mi)
        fl = xa_air_ra_minst_flags(mi)
        if (al_equal(op, "tailcall.clo") or (al_equal(op, "tailcall.rt") and ((not al_num_eq((fl & 1), 0)) or al_truthy(xa_air_ra_uses_has_unfixed_p(xa_air_ra_minst_uses(mi))))) or (al_equal(op, "trap") and (not al_num_eq((fl & 1), 0))) or al_equal(op, "call.clo") or (al_equal(op, "call.rt") and al_truthy(xa_air_ra_uses_has_unfixed_p(xa_air_ra_minst_uses(mi)))) or al_equal(op, "h.mv.call") or al_equal(op, "h.arena.exit") or al_equal(op, "h.clo.new") or al_equal(op, "l.alloc") or al_equal(op, "l.alloc.fill")):
            return True
        else:
            return xa_air_ra_insts_may_stage_p(minsts, al_wrap((i + 1)), n)

# Scans all MIR blocks to detect whether any instruction requires backend argument/call staging.
def xa_air_ra_blks_may_stage_p(blks, i, n):
    if (i >= n):
        return None
    else:
        minsts = xa_air_ra_mblk_minsts(al_vec_ref(blks, i))
        if al_truthy(xa_air_ra_insts_may_stage_p(minsts, 0, al_len(minsts))):
            return True
        else:
            return xa_air_ra_blks_may_stage_p(blks, al_wrap((i + 1)), n)

# Returns true if the MIR function contains ops that may stage through root-reserved areas.
def xa_air_ra_mfn_may_stage_p(mfn):
    blks = xa_air_ra_mfn_blks(mfn)
    return xa_air_ra_blks_may_stage_p(blks, 0, al_len(blks))

# True when no vreg used by minsts[i..n) is live into the block (each use reads a value defined earlier in it).
def xa_air_ra_minsts_no_live_in_p(minsts, i, n, defs):
    if (i >= n):
        return True
    else:
        mi = al_vec_ref(minsts, i)
        if al_truthy(xa_air_ra_opnds_defined_p(xa_air_ra_minst_uses(mi), defs)):
            return xa_air_ra_minsts_no_live_in_p(minsts, al_wrap((i + 1)), n, xa_air_ra_opnds_add_defs(xa_air_ra_minst_defs(mi), defs))
        else:
            return None

# True when every operand's vreg is in the `defs` set.
def xa_air_ra_opnds_defined_p(opnds, defs):
    if (opnds is None):
        return True
    elif (xa_air_ra_opnd_vid(head(opnds)) in defs):
        return xa_air_ra_opnds_defined_p(tail(opnds), defs)
    else:
        return None

# Adds every operand's vreg to the `defs` set.
def xa_air_ra_opnds_add_defs(opnds, defs):
    if (opnds is None):
        return defs
    else:
        return xa_air_ra_opnds_add_defs(tail(opnds), map_put(defs, xa_air_ra_opnd_vid(head(opnds)), True))

# A non-entry, non-handler cold block with no successors, parameters or live-in vregs (an error exit such as a
# never-returning runtime call then `ret nil`, or a bare `trap`): moving it to the end lengthens no live interval.
def xa_air_ra_sinkable_exit_p(blk, bid):
    return ((((((lambda minsts: xa_air_ra_minsts_no_live_in_p(minsts, 0, al_len(minsts), {}))(xa_air_ra_mblk_minsts(blk)) if al_truthy(xa_air_ra_rpo_cold_blk_p(blk)) else None) if (not al_truthy(xa_air_ra_mblk_handler_p(blk))) else None) if (xa_air_ra_mblk_params(blk) is None) else None) if (xa_air_ra_mblk_succs(blk) is None) else None) if (not al_num_eq(bid, 0)) else None)

# Stable partition of a block order into the kept blocks followed by the sinkable exit blocks.
def xa_air_ra_sink_exits_loop(ord, blks, keep, sink):
    if (ord is None):
        if (sink is None):
            return reverse(keep)
        else:
            return xa_append_fast(reverse(keep), reverse(sink))
    else:
        bid = head(ord)
        if al_truthy(xa_air_ra_sinkable_exit_p(al_vec_ref(blks, bid), bid)):
            return xa_air_ra_sink_exits_loop(tail(ord), blks, keep, cons(bid, sink))
        else:
            return xa_air_ra_sink_exits_loop(tail(ord), blks, cons(bid, keep), sink)

# Single-pass partition sinking use-free cold exits to the end while collecting cold trap exits that read live-in
# values (reusing `cold-v` so neither `rpo-cold-blk-p` nor `minsts-no-live-in-p` runs twice on the same block).
def xa_air_ra_sink_exits_and_traps_loop(ord, blks, cold_v, keep, sink, traps):
    if (ord is None):
        return cons((reverse(keep) if (sink is None) else xa_append_fast(reverse(keep), reverse(sink))), reverse(traps))
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        if ((not al_num_eq(bid, 0)) and al_truthy(al_vec_ref(cold_v, bid)) and (xa_air_ra_mblk_succs(blk) is None) and (xa_air_ra_mblk_params(blk) is None) and (not al_truthy(xa_air_ra_mblk_handler_p(blk)))):
            minsts = xa_air_ra_mblk_minsts(blk)
            nm = al_len(minsts)
            if al_truthy(xa_air_ra_minsts_no_live_in_p(minsts, 0, nm, {})):
                return xa_air_ra_sink_exits_and_traps_loop(tail(ord), blks, cold_v, keep, cons(bid, sink), traps)
            else:
                tm = (al_vec_ref(minsts, al_wrap((nm - 1))) if (nm > 0) else None)
                trap_cand_p = (al_bool((not (tm is None))) and (al_equal(xa_air_ra_minst_op(tm), "trap") and al_bool((not al_truthy(xa_air_ra_minsts_flag_p(minsts, 0, nm, 243))))))
                return xa_air_ra_sink_exits_and_traps_loop(tail(ord), blks, cold_v, cons(bid, keep), sink, (cons(bid, traps) if al_truthy(trap_cand_p) else traps))
        else:
            return xa_air_ra_sink_exits_and_traps_loop(tail(ord), blks, cold_v, cons(bid, keep), sink, traps)

# Builds `(hoisted-set . pred -> reversed list of hoisted trap blocks)` solely from pre-filtered trap candidates.
def xa_air_ra_trap_hoist_cands(cands, preds, hset, pm):
    if (cands is None):
        return cons(hset, pm)
    else:
        bid = head(cands)
        p = preds.get(bid)
        if (numberp(p) and (p >= 0)):
            return xa_air_ra_trap_hoist_cands(tail(cands), preds, map_put(hset, bid, True), map_put(pm, p, cons(bid, pm.get(p))))
        else:
            return xa_air_ra_trap_hoist_cands(tail(cands), preds, hset, pm)

# RA/emission block order: reverse postorder with use-free cold exits last (their calls leave hot intervals) and cold
# traps reading live values right after their only predecessor (e.g. a failed parameter guard ends its live range).
def xa_air_ra_lin_order(mfn):
    blks = xa_air_ra_mfn_blks(mfn)
    rc = xa_air_ra_rpo_order_with_cold(mfn)
    sr = xa_air_ra_sink_exits_and_traps_loop(head(rc), blks, tail(rc), None, None, None)
    ord0 = head(sr)
    traps = tail(sr)
    if (traps is None):
        return ord0
    else:
        preds = xa_air_ra_unique_preds_loop(blks, 0, al_len(blks), {})
        hm = xa_air_ra_trap_hoist_cands(traps, preds, {}, {})
        if al_num_eq(al_len(head(hm)), 0):
            return ord0
        else:
            return xa_air_ra_hoist_traps_loop(ord0, head(hm), tail(hm), None)

# Maps each block id to its only predecessor, or -1 when it has several (from every block's successor list).
def xa_air_ra_unique_preds_loop(blks, i, n, m):
    if (i >= n):
        return m
    else:
        return xa_air_ra_unique_preds_loop(blks, al_wrap((i + 1)), n, xa_air_ra_unique_preds_succs(xa_air_ra_mblk_succs(al_vec_ref(blks, i)), i, m))

# Records predecessor `p` for each successor in `succs` (a second distinct predecessor turns the entry into -1).
def xa_air_ra_unique_preds_succs(succs, p, m):
    if (succs is None):
        return m
    else:
        s = head(succs)
        cur = m.get(s)
        return xa_air_ra_unique_preds_succs(tail(succs), p, (map_put(m, s, p) if (cur is None) else (m if al_num_eq(cur, p) else map_put(m, s, -1))))

# A cold `trap` exit reading live-in values, with one predecessor, no successors, parameters or handler role, and
# no call/safepoint/arena/catch op (flags 243): moving it after its predecessor makes no interval cross a call.
def xa_air_ra_hoistable_trap_p(blk, bid, preds):
    minsts = xa_air_ra_mblk_minsts(blk)
    nm = al_len(minsts)
    tm = (al_vec_ref(minsts, al_wrap((nm - 1))) if (nm > 0) else None)
    p = preds.get(bid)
    return ((((((((numberp(p) and (al_bool((p >= 0)) and (al_bool((not al_truthy(xa_air_ra_minsts_flag_p(minsts, 0, nm, 243)))) and al_bool((not al_truthy(xa_air_ra_minsts_no_live_in_p(minsts, 0, nm, {}))))))) if al_truthy(xa_air_ra_rpo_cold_blk_p(blk)) else None) if (not al_truthy(xa_air_ra_mblk_handler_p(blk))) else None) if (xa_air_ra_mblk_params(blk) is None) else None) if (xa_air_ra_mblk_succs(blk) is None) else None) if al_equal(xa_air_ra_minst_op(tm), "trap") else None) if (not (tm is None)) else None) if (not al_num_eq(bid, 0)) else None)

# True when some MIR instruction in minsts[i..n) has a bit of `mask` set in its flags.
def xa_air_ra_minsts_flag_p(minsts, i, n, mask):
    if (i >= n):
        return None
    elif (not al_num_eq((xa_air_ra_minst_flags(al_vec_ref(minsts, i)) & mask), 0)):
        return True
    else:
        return xa_air_ra_minsts_flag_p(minsts, al_wrap((i + 1)), n, mask)

# Collects (hoisted-set . pred -> reversed list of hoisted trap blocks) over a block order.
def xa_air_ra_trap_hoist_map(ord, blks, preds, hset, pm):
    if (ord is None):
        return cons(hset, pm)
    else:
        bid = head(ord)
        if al_truthy(xa_air_ra_hoistable_trap_p(al_vec_ref(blks, bid), bid, preds)):
            p = preds.get(bid)
            return xa_air_ra_trap_hoist_map(tail(ord), blks, preds, map_put(hset, bid, True), map_put(pm, p, cons(bid, pm.get(p))))
        else:
            return xa_air_ra_trap_hoist_map(tail(ord), blks, preds, hset, pm)

# Rebuilds a block order placing each hoisted trap block right after its predecessor (in original relative order).
def xa_air_ra_hoist_traps_loop(ord, hset, pm, acc):
    if (ord is None):
        return reverse(acc)
    else:
        bid = head(ord)
        if (bid in hset):
            return xa_air_ra_hoist_traps_loop(tail(ord), hset, pm, acc)
        else:
            hs = pm.get(bid)
            return xa_air_ra_hoist_traps_loop(tail(ord), hset, pm, (cons(bid, acc) if (hs is None) else xa_append_fast(hs, cons(bid, acc))))

# Computes the entry-block parameter register preference map for `mfn` on `target`, or `nil` when none apply.
def xa_air_ra_entry_param_pref_map(mfn, target):
    blks = xa_air_ra_mfn_blks(mfn)
    params = (xa_air_ra_mblk_params(blks[0]) if (al_len(blks) > 0) else None)
    if (params is None):
        return None
    else:
        return xa_air_ra_param_prefs(params, xa_air_ra_mfn_vregs(mfn), target, 0, 0, {})

# Main full linear-scan register allocator: runs RPO, liveness (with fast-mode DoS fallback), intervals, allocation, and frame finalization.
def xa_air_ra_allocate_opts(mfn, target, need_moves_p):
    if al_truthy(xa_air_ra_single_blk_p(mfn)):
        order = [0]
        empty_v = xa_air_list_to_vec([None])
        pref_m = xa_air_ra_entry_param_pref_map(mfn, target)
        ivinfo = xa_air_ra_build_intervals_with_prefs(mfn, order, empty_v, empty_v, True, pref_m)
        ivs = xa_air_ra_ivinfo_ivs(ivinfo)
        sorted_ivs = xa_air_ra_sort(ivs, sym("iv-start"))
        clob_map = xa_air_ra_build_clob_map(target, xa_air_ra_ivinfo_safepoints(ivinfo), xa_air_ra_ivinfo_calls(ivinfo), xa_air_ra_ivinfo_clobbers(ivinfo))
        allow_gc_p = (al_bool((not (xa_air_ra_mfn_has_safepoint(mfn) is None))) or (al_bool((not (xa_air_ra_ivinfo_safepoints(ivinfo) is None))) or al_bool((not (xa_air_ra_ivinfo_csps(ivinfo) is None)))))
        allow_raw_root_p = (al_bool((not al_truthy(allow_gc_p))) and al_bool((not al_truthy(xa_air_ra_mfn_may_stage_p(mfn)))))
        init_st = [{}, {}, None, None, 0, None, None, 0, {}, None]
        st = xa_air_ra_ls_loop(sorted_ivs, target, clob_map, allow_gc_p, allow_raw_root_p, None, order, xa_air_ra_mfn_blks(mfn), init_st)
        return xa_air_ra_finalize_frame_and_res_opts(sym("full"), mfn, target, order, ivinfo, ivs, st[0], st[4], st[7], st[8], True, need_moves_p)
    else:
        order = xa_air_ra_lin_order(mfn)
        liv = xa_air_ra_liveness(mfn, order, 0)
        if (not (nth(3, liv) is None)):
            return xa_air_ra_allocate_fast_opts(mfn, target, need_moves_p)
        else:
            live_in = nth(0, liv)
            live_out = nth(1, liv)
            pref_m = xa_air_ra_entry_param_pref_map(mfn, target)
            ivinfo = xa_air_ra_build_intervals_with_prefs(mfn, order, live_in, live_out, None, pref_m)
            ivs = xa_air_ra_ivinfo_ivs(ivinfo)
            sorted_ivs = xa_air_ra_sort(ivs, sym("iv-start"))
            clob_map = xa_air_ra_build_clob_map(target, xa_air_ra_ivinfo_safepoints(ivinfo), xa_air_ra_ivinfo_calls(ivinfo), xa_air_ra_ivinfo_clobbers(ivinfo))
            allow_gc_p = (al_bool((not (xa_air_ra_mfn_has_safepoint(mfn) is None))) or (al_bool((not (xa_air_ra_mfn_has_catch(mfn) is None))) or (al_bool((not (xa_air_ra_ivinfo_safepoints(ivinfo) is None))) or al_bool((not (xa_air_ra_ivinfo_csps(ivinfo) is None))))))
            allow_raw_root_p = (al_bool((not al_truthy(allow_gc_p))) and al_bool((not al_truthy(xa_air_ra_mfn_may_stage_p(mfn)))))
            ein_m = (ivinfo[11] if (al_len(ivinfo) > 11) else None)
            init_st = [{}, {}, None, None, 0, None, None, 0, {}, sym("lazy")]
            st = xa_air_ra_ls_loop(sorted_ivs, target, clob_map, allow_gc_p, allow_raw_root_p, ein_m, order, xa_air_ra_mfn_blks(mfn), init_st)
            return xa_air_ra_finalize_frame_and_res_opts(sym("full"), mfn, target, order, ivinfo, ivs, st[0], st[4], st[7], st[8], None, need_moves_p)

def xa_air_ra_allocate(mfn, target):
    return xa_air_ra_allocate_opts(mfn, target, True)

# Marks all vregs participating in a block's edge copies as cross-block so the fast allocator assigns them slots.
def xa_air_ra_fast_mark_ecs(ecs, cross_m):
    if (ecs is None):
        return cross_m
    else:
        pairs = nth(1, head(ecs))
        return xa_air_ra_fast_mark_ecs(tail(ecs), xa_air_ra_fast_mark_ec_pairs(pairs, cross_m))

# Adds both destination and source vregs of edge-copy pairs into the cross-block spill map.
def xa_air_ra_fast_mark_ec_pairs(pairs, cross_m):
    if (pairs is None):
        return cross_m
    else:
        p = head(pairs)
        cm1 = map_put(map_put(cross_m, tail(p), True), head(p), True)
        return xa_air_ra_fast_mark_ec_pairs(tail(pairs), cm1)

# Single-pass O(N) use scanner detecting cross-block, safepoint-crossing, and call-crossing vregs without liveness fixpoint.
def xa_air_ra_fast_scan_uses(uses, ipos, bid, sp_cnt, call_cnt, def_blk, cross_m, sp_cross_m, call_cross_m, def_sp_m, def_call_m, fixed_m, spans):
    if (uses is None):
        return [cross_m, sp_cross_m, call_cross_m, fixed_m, spans]
    else:
        u = head(uses)
        vid = xa_air_ra_opnd_vid(u)
        con = xa_air_ra_opnd_con(u)
        db = def_blk.get(vid)
        cross_p = (al_bool((db is None)) or al_bool((not al_num_eq(db, bid))))
        cm1 = (map_put(cross_m, vid, True) if al_truthy(cross_p) else cross_m)
        dsp = def_sp_m.get(vid)
        dc = def_call_m.get(vid)
        spm1 = (map_put(sp_cross_m, vid, True) if ((not (dsp is None)) and (sp_cnt > dsp)) else sp_cross_m)
        clm1 = (map_put(call_cross_m, vid, True) if ((not (dc is None)) and (call_cnt > dc)) else call_cross_m)
        fm1 = (map_put(fixed_m, vid, nth(1, con)) if (pairp(con) and al_eq(head(con), sym("fixed")) and (not (vid in fixed_m))) else fixed_m)
        sp1 = xa_air_ra_iv_extend_span(vid, ipos, spans)
        return xa_air_ra_fast_scan_uses(tail(uses), ipos, bid, sp_cnt, call_cnt, def_blk, cm1, spm1, clm1, def_sp_m, def_call_m, fm1, sp1)

# Single-pass O(N) def scanner recording defining block, safepoint/call counters, arena region, and non-SSA redefinitions.
def xa_air_ra_fast_scan_defs(defs, ipos, bid, sp_cnt, call_cnt, cur_rid, def_blk, cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans):
    if (defs is None):
        return [def_blk, cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans]
    else:
        d = head(defs)
        vid = xa_air_ra_opnd_vid(d)
        con = xa_air_ra_opnd_con(d)
        dpos = (ipos if al_eq(con, sym("early")) else al_wrap((ipos + 1)))
        cm1 = (map_put(cross_m, vid, True) if (vid in def_blk) else cross_m)
        db1 = map_put(def_blk, vid, bid)
        dsp1 = map_put(def_sp_m, vid, sp_cnt)
        dc1 = map_put(def_call_m, vid, call_cnt)
        am1 = (map_put(arena_m, vid, cur_rid) if (not (cur_rid is None)) else arena_m)
        fm1 = (map_put(fixed_m, vid, nth(1, con)) if (pairp(con) and al_eq(head(con), sym("fixed")) and (not (vid in fixed_m))) else fixed_m)
        sp1 = xa_air_ra_iv_extend_span(vid, dpos, spans)
        return xa_air_ra_fast_scan_defs(tail(defs), ipos, bid, sp_cnt, call_cnt, cur_rid, db1, cm1, dsp1, dc1, am1, fm1, sp1)

# Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits.
def xa_air_ra_fast_scan_insts(minsts, i, n, blk_start, bid, id_map, sp_cnt, call_cnt, astk, flag_open, def_blk, cross_m, sp_cross_m, call_cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc):
    if (i >= n):
        blk_end = al_wrap((blk_start + al_wrap((2 * al_wrap((n + 1))))))
        fr_acc1 = (fr_acc if (flag_open is None) else cons(cons(flag_open, blk_end), fr_acc))
        return [blk_end, def_blk, cross_m, sp_cross_m, call_cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans, fr_acc1, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc]
    else:
        ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))))
        mi = al_vec_ref(minsts, i)
        uses = xa_air_ra_minst_uses(mi)
        defs = xa_air_ra_minst_defs(mi)
        clobs = xa_air_ra_minst_clobbers(mi)
        fl = xa_air_ra_minst_flags(mi)
        tcall_p = (None if al_num_eq((fl & 3), 0) else xa_air_v_tailcall_op_p(xa_air_ra_minst_op(mi)))
        sp_p = (al_bool((not al_truthy(tcall_p))) and al_bool((not al_num_eq((fl & 1), 0))))
        call_p = (al_bool((not al_truthy(tcall_p))) and al_bool((not al_num_eq((fl & 2), 0))))
        fdef_p = al_bool((not al_num_eq((fl & 4), 0)))
        fuse_p = al_bool((not al_num_eq((fl & 8), 0)))
        aenter_p = al_bool((not al_num_eq((fl & 16), 0)))
        aexit_p = al_bool((not al_num_eq((fl & 32), 0)))
        fclob_acc1 = (cons(ipos, fclob_acc) if ((not (flag_open is None)) and (not al_truthy(fuse_p)) and (al_truthy(fdef_p) or al_truthy(call_p) or al_truthy(xa_air_ra_in_list_p("flags", clobs)))) else fclob_acc)
        fr_acc1 = (cons(cons(flag_open, ipos), fr_acc) if (al_truthy(fuse_p) and (not (flag_open is None))) else fr_acc)
        flag_open1 = (ipos if al_truthy(fdef_p) else (None if al_truthy(fuse_p) else flag_open))
        ur = xa_air_ra_fast_scan_uses(uses, ipos, bid, sp_cnt, call_cnt, def_blk, cross_m, sp_cross_m, call_cross_m, def_sp_m, def_call_m, fixed_m, spans)
        cross1 = nth(0, ur)
        sp_cross1 = nth(1, ur)
        call_cross1 = nth(2, ur)
        fixed1 = nth(3, ur)
        spans1 = nth(4, ur)
        sp_cnt1 = (al_wrap((sp_cnt + 1)) if al_truthy(sp_p) else sp_cnt)
        call_cnt1 = (al_wrap((call_cnt + 1)) if al_truthy(call_p) else call_cnt)
        closing_rid = (head(astk) if (al_truthy(aexit_p) and pairp(astk)) else None)
        astk_after_exit = (tail(astk) if (al_truthy(aexit_p) and pairp(astk)) else astk)
        def_rid = (head(astk_after_exit) if pairp(astk_after_exit) else None)
        dr = xa_air_ra_fast_scan_defs(defs, ipos, bid, sp_cnt1, call_cnt1, def_rid, def_blk, cross1, def_sp_m, def_call_m, arena_m, fixed1, spans1)
        def_blk1 = nth(0, dr)
        cross2 = nth(1, dr)
        def_sp1 = nth(2, dr)
        def_call1 = nth(3, dr)
        arena1 = nth(4, dr)
        fixed2 = nth(5, dr)
        spans2 = nth(6, dr)
        astk_next = ((lambda rid0: (lambda rid: cons(rid, astk_after_exit))((1 if (rid0 is None) else rid0)))(id_map.get(xa_air_ra_arena_id_key(bid, i))) if al_truthy(aenter_p) else astk_after_exit)
        sp_acc1 = (cons(ipos, sp_acc) if al_truthy(sp_p) else sp_acc)
        call_acc1 = (cons(ipos, call_acc) if al_truthy(call_p) else call_acc)
        clob_acc1 = (clob_acc if (clobs is None) else cons(cons(ipos, clobs), clob_acc))
        ae_acc1 = (cons([ipos, xa_air_ra_liv_opnds_vids(defs, None), closing_rid], ae_acc) if al_truthy(aexit_p) else ae_acc)
        return xa_air_ra_fast_scan_insts(minsts, al_wrap((i + 1)), n, blk_start, bid, id_map, sp_cnt1, call_cnt1, astk_next, flag_open1, def_blk1, cross2, sp_cross1, call_cross1, def_sp1, def_call1, arena1, fixed2, spans2, fr_acc1, sp_acc1, call_acc1, clob_acc1, ae_acc1, fclob_acc1)

# Marks block parameters as cross-block (forcing dedicated slots) and records their entry spans and arena region.
def xa_air_ra_fast_scan_params(params, bid, sp_cnt, call_cnt, blk_start, in_rid, def_blk, cross_m, def_sp_m, def_call_m, arena_m, spans):
    if (params is None):
        return [def_blk, cross_m, def_sp_m, def_call_m, arena_m, spans]
    else:
        vid = head(params)
        sp1 = xa_air_ra_iv_extend_span(vid, blk_start, xa_air_ra_iv_extend_span(vid, al_wrap((blk_start + 1)), spans))
        return xa_air_ra_fast_scan_params(tail(params), bid, sp_cnt, call_cnt, blk_start, in_rid, map_put(def_blk, vid, bid), map_put(cross_m, vid, True), map_put(def_sp_m, vid, sp_cnt), map_put(def_call_m, vid, call_cnt), (map_put(arena_m, vid, in_rid) if (not (in_rid is None)) else arena_m), sp1)

# Walks blocks in RPO order to collect all single-pass metadata needed by the O(N) fast allocator.
def xa_air_ra_fast_scan_blks(blks, ord, id_map, arena_in, cur_pos, def_blk, cross_m, sp_cross_m, call_cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, blk_spans):
    if (ord is None):
        return [def_blk, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, reverse(fr_acc), reverse(sp_acc), reverse(call_acc), reverse(clob_acc), reverse(ae_acc), reverse(fclob_acc), blk_spans]
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        blk_start = cur_pos
        astk = arena_in.get(bid)
        in_rid = (head(astk) if pairp(astk) else None)
        pr = xa_air_ra_fast_scan_params(xa_air_ra_mblk_params(blk), bid, 0, 0, blk_start, in_rid, def_blk, cross_m, def_sp_m, def_call_m, arena_m, spans)
        cm1 = xa_air_ra_fast_mark_ecs(xa_air_ra_mblk_edge_copies(blk), nth(1, pr))
        minsts = xa_air_ra_mblk_minsts(blk)
        ir = xa_air_ra_fast_scan_insts(minsts, 0, al_len(minsts), blk_start, bid, id_map, 0, 0, astk, None, nth(0, pr), cm1, sp_cross_m, call_cross_m, nth(2, pr), nth(3, pr), nth(4, pr), fixed_m, nth(5, pr), fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc)
        blk_end = nth(0, ir)
        bs1 = map_put(blk_spans, bid, cons(blk_start, blk_end))
        return xa_air_ra_fast_scan_blks(blks, tail(ord), id_map, arena_in, blk_end, nth(1, ir), nth(2, ir), nth(3, ir), nth(4, ir), nth(5, ir), nth(6, ir), nth(7, ir), nth(8, ir), nth(9, ir), nth(10, ir), nth(11, ir), nth(12, ir), nth(13, ir), nth(14, ir), nth(15, ir), bs1)

# Pops the next unclobbered local scratch/FP register from a block's per-block register pool.
def xa_air_ra_fast_pick_local(pool, s, e, clob_map):
    if (pool is None):
        return None
    else:
        r = head(pool)
        if al_truthy(xa_air_ra_reg_clobbered_p(r, s, e, clob_map)):
            return xa_air_ra_fast_pick_local(tail(pool), s, e, clob_map)
        else:
            return cons(r, tail(pool))

# Assigns dedicated spill slots to cross-block/safepoint/call vregs and unique per-block scratch/FP regs to block-local vregs.
def xa_air_ra_fast_assign_safe(vregs, i, n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, loc_map, gc_next, raw_next, raw_sizes, iv_acc, blk_pools):
    if (i >= n):
        return [loc_map, gc_next, raw_next, raw_sizes, reverse(iv_acc)]
    else:
        vr = al_vec_ref(vregs, i)
        vid = xa_air_ra_vreg_id(vr)
        rep = xa_air_ra_vreg_rep(vr)
        rk = xa_air_ra_rep_kind(rep)
        sph = spans.get(vid)
        s = (-1 if (sph is None) else head(sph))
        e = (-1 if (sph is None) else tail(sph))
        cross_blk_p = al_bool((vid in cross_m))
        cross_sp_p = (cross_blk_p if al_truthy(cross_blk_p) else al_bool((vid in sp_cross_m)))
        cross_call_p = (cross_blk_p if al_truthy(cross_blk_p) else al_bool((vid in call_cross_m)))
        ab_rid = arena_m.get(vid)
        fixed = fixed_m.get(vid)
        iv = [vid, rep, s, e, cross_sp_p, cross_call_p, fixed, None, ab_rid, cross_blk_p, None, sym("span")]
        my_blk0 = def_blk.get(vid)
        my_blk = (-1 if (my_blk0 is None) else my_blk0)
        ph = blk_pools.get(my_blk)
        lscr = (xa_air_ra_tgt_scratch(target) if (ph is None) else head(ph))
        lfp = (xa_air_ra_tgt_fp(target) if (ph is None) else tail(ph))
        if (al_truthy(cross_blk_p) or al_truthy(cross_sp_p) or al_truthy(cross_call_p) or (s < 0)):
            if (al_truthy(allow_gc_p) and al_eq(rk, sym("val"))):
                return xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, [sym("gc-slot"), gc_next]), al_wrap((gc_next + 1)), raw_next, raw_sizes, cons(iv, iv_acc), blk_pools)
            else:
                sz = (16 if al_eq(rk, sym("simd")) else 8)
                return xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, [sym("raw-slot"), raw_next]), gc_next, al_wrap((raw_next + 1)), map_put(raw_sizes, raw_next, sz), cons(iv, iv_acc), blk_pools)
        elif (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            pick = xa_air_ra_fast_pick_local(lfp, s, e, clob_map)
            if (not (pick is None)):
                return xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, head(pick)), gc_next, raw_next, raw_sizes, cons(iv, iv_acc), map_put(blk_pools, my_blk, cons(lscr, tail(pick))))
            else:
                sz = (16 if al_eq(rk, sym("simd")) else 8)
                return xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, [sym("raw-slot"), raw_next]), gc_next, al_wrap((raw_next + 1)), map_put(raw_sizes, raw_next, sz), cons(iv, iv_acc), blk_pools)
        else:
            pick = xa_air_ra_fast_pick_local(lscr, s, e, clob_map)
            if (not (pick is None)):
                return xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, head(pick)), gc_next, raw_next, raw_sizes, cons(iv, iv_acc), map_put(blk_pools, my_blk, cons(tail(pick), lfp)))
            elif (al_truthy(allow_gc_p) and al_eq(rk, sym("val"))):
                return xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, [sym("gc-slot"), gc_next]), al_wrap((gc_next + 1)), raw_next, raw_sizes, cons(iv, iv_acc), blk_pools)
            else:
                return xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, [sym("raw-slot"), raw_next]), gc_next, al_wrap((raw_next + 1)), map_put(raw_sizes, raw_next, 8), cons(iv, iv_acc), blk_pools)

# Strict O(N) fallback/sandbox register allocator requiring no backward liveness iteration while preserving all GC/ABI invariants.
def xa_air_ra_allocate_fast_opts(mfn, target, need_moves_p):
    blks = xa_air_ra_mfn_blks(mfn)
    vregs = xa_air_ra_mfn_vregs(mfn)
    order = xa_air_ra_lin_order(mfn)
    acfg = xa_air_ra_compute_arena_cfg(blks, order)
    id_map = head(acfg)
    arena_in = tail(acfg)
    scan = xa_air_ra_fast_scan_blks(blks, order, id_map, arena_in, 0, {}, {}, {}, {}, {}, {}, {}, {}, {}, None, None, None, None, None, None, {})
    def_blk = nth(0, scan)
    cross_m = nth(1, scan)
    sp_cross_m = nth(2, scan)
    call_cross_m = nth(3, scan)
    arena_m = nth(4, scan)
    fixed_m = nth(5, scan)
    spans = nth(6, scan)
    fr_list = nth(7, scan)
    sp_list = nth(8, scan)
    call_list = nth(9, scan)
    clob_list = nth(10, scan)
    ae_list = nth(11, scan)
    fclob_list = nth(12, scan)
    blk_spans = nth(13, scan)
    clob_map = xa_air_ra_build_clob_map(target, sp_list, call_list, clob_list)
    csps = xa_air_ra_csp_positions(order, blks, blk_spans, None)
    allow_gc_p = (al_bool((not (xa_air_ra_mfn_has_safepoint(mfn) is None))) or (al_bool((not (xa_air_ra_mfn_has_catch(mfn) is None))) or (al_bool((not (sp_list is None))) or al_bool((not (csps is None))))))
    ares = xa_air_ra_fast_assign_safe(vregs, 0, al_len(vregs), target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, {}, 0, 0, {}, None, {})
    ivs = nth(4, ares)
    ivinfo = [sym("ra-ivinfo"), ivs, fr_list, sp_list, call_list, clob_list, ae_list, blk_spans, {}, fclob_list, csps]
    return xa_air_ra_finalize_frame_and_res_opts(sym("fast"), mfn, target, order, ivinfo, ivs, nth(0, ares), nth(1, ares), nth(2, ares), nth(3, ares), None, need_moves_p)

def xa_air_ra_allocate_fast(mfn, target):
    return xa_air_ra_allocate_fast_opts(mfn, target, True)

# Note: val in raw-slot is ONLY permitted when (not counted-p) (leaf/noalloc with zero safepoints & zero catch)
# Raw values (raw-int/fp/simd) crossing EITHER safepoint OR call may NEVER use scratch or fp!
def xa_air_ra_chk_loc_allowed_p(rk, cross_sp, cross_call, counted_p, loc, target):
    if al_eq(rk, sym("val")):
        if al_truthy(xa_air_ra_gc_slot_p(loc)):
            return counted_p
        elif al_truthy(xa_air_ra_raw_slot_p(loc)):
            return al_bool((not al_truthy(counted_p)))
        elif stringp(loc):
            cls = xa_air_ra_tgt_reg_class(target, loc)
            if al_eq(cls, sym("root")):
                return True
            elif al_eq(cls, sym("scratch")):
                return (al_bool((not al_truthy(cross_sp))) and al_bool((not al_truthy(cross_call))))
            else:
                return None
        else:
            return None
    elif al_eq(rk, sym("raw-int")):
        if al_truthy(xa_air_ra_raw_slot_p(loc)):
            return True
        elif al_truthy(xa_air_ra_gc_slot_p(loc)):
            return None
        elif stringp(loc):
            cls = xa_air_ra_tgt_reg_class(target, loc)
            if al_eq(cls, sym("rawsave")):
                return True
            elif al_eq(cls, sym("root")):
                return al_bool((not al_truthy(counted_p)))
            elif al_eq(cls, sym("scratch")):
                return (al_bool((not al_truthy(cross_sp))) and al_bool((not al_truthy(cross_call))))
            else:
                return None
        else:
            return None
    elif al_eq(rk, sym("fp")):
        if al_truthy(xa_air_ra_raw_slot_p(loc)):
            return True
        elif al_truthy(xa_air_ra_gc_slot_p(loc)):
            return None
        elif stringp(loc):
            cls = xa_air_ra_tgt_reg_class(target, loc)
            if al_eq(cls, sym("fpsave")):
                return True
            elif al_eq(cls, sym("fp")):
                return (al_bool((not al_truthy(cross_sp))) and al_bool((not al_truthy(cross_call))))
            else:
                return None
        else:
            return None
    elif al_eq(rk, sym("simd")):
        if al_truthy(xa_air_ra_raw_slot_p(loc)):
            return True
        elif al_truthy(xa_air_ra_gc_slot_p(loc)):
            return None
        elif stringp(loc):
            cls = xa_air_ra_tgt_reg_class(target, loc)
            return (al_eq(cls, sym("fp")) and (al_bool((not al_truthy(cross_sp))) and al_bool((not al_truthy(cross_call)))))
        else:
            return None
    else:
        return None

# Builds a set map of physical register names listed in `saved-roots` (unwrapping `(slot . reg)` pairs when counted).
def xa_air_ra_chk_saved_roots_set(saved_roots, counted_p, m):
    if (saved_roots is None):
        return m
    else:
        it = head(saved_roots)
        r = (tail(it) if (al_truthy(counted_p) and pairp(it)) else it)
        return xa_air_ra_chk_saved_roots_set(tail(saved_roots), counted_p, map_put(m, r, True))

# Verifies that every required callee-saved register (e.g. under `has-catch`) is present in the result's saved set.
def xa_air_ra_chk_all_present(regs, saved_m, label, errs):
    if (regs is None):
        return errs
    else:
        r = head(regs)
        if (not (r in saved_m)):
            return xa_air_ra_chk_all_present(tail(regs), saved_m, label, cons((label + (": missing saved reg " + r)), errs))
        else:
            return xa_air_ra_chk_all_present(tail(regs), saved_m, label, errs)

# Verifies exact element-by-element agreement between the result's `loc-vec` and `loc-map`.
def xa_air_ra_chk_loc_vec(vregs, i, n, loc_vec, loc_map, errs):
    if (i >= n):
        return errs
    else:
        vid = xa_air_ra_vreg_id(al_vec_ref(vregs, i))
        mloc = loc_map.get(vid)
        vloc = al_vec_ref(loc_vec, i)
        if al_equal(mloc, vloc):
            return xa_air_ra_chk_loc_vec(vregs, al_wrap((i + 1)), n, loc_vec, loc_map, errs)
        else:
            return xa_air_ra_chk_loc_vec(vregs, al_wrap((i + 1)), n, loc_vec, loc_map, cons(("loc-vec mismatch at index " + str(i)), errs))

# Audits every interval for completeness, R1/R2 legality, must-spill, R4 callee-save/GC-slot bounds, clobbers, and overlap buckets.
def xa_air_ra_chk_ivs_loop(ivs, loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, buckets, raw_sizes, errs):
    if (ivs is None):
        return [buckets, raw_sizes, errs]
    else:
        iv = head(ivs)
        vid = xa_air_ra_iv_vid(iv)
        rk = xa_air_ra_rep_kind(xa_air_ra_iv_rep(iv))
        s = xa_air_ra_iv_start(iv)
        e = xa_air_ra_iv_end(iv)
        cross_sp = xa_air_ra_iv_crosses_sp(iv)
        cross_call = xa_air_ra_iv_crosses_call(iv)
        must_spill = xa_air_ra_iv_must_spill(iv)
        loc = loc_map.get(vid)
        if (loc is None):
            return xa_air_ra_chk_ivs_loop(tail(ivs), loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, buckets, raw_sizes, cons(("missing allocation for vreg " + str(vid)), errs))
        else:
            errs1 = (cons(("pinned/reserved reg assigned to vreg " + (str(vid) + (": " + loc))), errs) if (stringp(loc) and (al_truthy(xa_air_ra_tgt_is_pinned_p(target, loc)) or al_truthy(xa_air_ra_tgt_is_reserved_p(target, loc)))) else errs)
            errs2 = (cons(("R1/R2 violation on vreg " + (str(vid) + (" loc=" + format_sexp(loc)))), errs1) if (not al_truthy(xa_air_ra_chk_loc_allowed_p(rk, cross_sp, cross_call, counted_p, loc, target))) else errs1)
            errs3 = (cons(("catch handler live-in not spilled for vreg " + str(vid)), errs2) if (al_truthy(must_spill) and (not al_truthy(xa_air_ra_any_slot_p(loc)))) else errs2)
            errs4 = ((cons(("R4 violation: used root reg not in saved-roots: " + loc), errs3) if (al_truthy(xa_air_ra_tgt_is_root_p(target, loc)) and (not (loc in saved_root_m))) else (cons(("used rawsave reg not in saved-rawsave: " + loc), errs3) if (al_truthy(xa_air_ra_tgt_is_rawsave_p(target, loc)) and (not (loc in saved_raw_m))) else (cons(("used fpsave reg not in saved-fpsave: " + loc), errs3) if (al_truthy(xa_air_ra_tgt_is_fpsave_p(target, loc)) and (not (loc in saved_fp_m))) else errs3))) if stringp(loc) else errs3)
            errs5 = (cons(("R4 violation: gc-slot out of range or collides with saved-roots: " + format_sexp(loc)), errs4) if (al_truthy(xa_air_ra_gc_slot_p(loc)) and ((not al_truthy(counted_p)) or (nth(1, loc) < k_roots) or (nth(1, loc) >= n_gc_slots))) else errs4)
            errs6 = (cons(("clobber violation on vreg " + (str(vid) + (" reg=" + loc))), errs5) if (stringp(loc) and (s >= 0) and al_truthy(xa_air_ra_iv_clobbered_p(loc, iv, clob_map))) else errs5)
            raw_sizes1 = ((lambda slot: (lambda sz: (lambda prev_sz0: (lambda prev_sz: (map_put(raw_sizes, slot, sz) if (sz > prev_sz) else raw_sizes))((0 if (prev_sz0 is None) else prev_sz0)))(raw_sizes.get(slot)))((16 if al_eq(rk, sym("simd")) else 8)))(nth(1, loc)) if al_truthy(xa_air_ra_raw_slot_p(loc)) else raw_sizes)
            buckets1 = ((lambda cur: map_put(buckets, loc, cons(iv, cur)))(buckets.get(loc)) if (s >= 0) else buckets)
            return xa_air_ra_chk_ivs_loop(tail(ivs), loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, buckets1, raw_sizes1, errs6)

# Checks a location's start-sorted interval list for any overlapping live intervals assigned to the same register or
# slot. The one tolerated touch: a block parameter starting exactly where an edge-copy source of it ends (`adj-m` holds
# `(param . source)` pairs), which shares the register by making that edge copy a self-move.
def xa_air_ra_chk_bucket_sorted(sorted_ivs, prev_iv, loc, adj_m, errs):
    if (sorted_ivs is None):
        return errs
    else:
        cur = head(sorted_ivs)
        if ((not (prev_iv is None)) and (xa_air_ra_iv_start(cur) <= xa_air_ra_iv_end(prev_iv)) and (not (al_num_eq(xa_air_ra_iv_start(cur), xa_air_ra_iv_end(prev_iv)) and (cons(xa_air_ra_iv_vid(cur), xa_air_ra_iv_vid(prev_iv)) in adj_m)))):
            return xa_air_ra_chk_bucket_sorted(tail(sorted_ivs), (cur if (xa_air_ra_iv_end(cur) >= xa_air_ra_iv_end(prev_iv)) else prev_iv), loc, adj_m, cons(("overlap at loc " + (format_sexp(loc) + (" between vregs " + (str(xa_air_ra_iv_vid(prev_iv)) + (" and " + str(xa_air_ra_iv_vid(cur))))))), errs))
        else:
            return xa_air_ra_chk_bucket_sorted(tail(sorted_ivs), (cur if ((prev_iv is None) or (xa_air_ra_iv_end(cur) >= xa_air_ra_iv_end(prev_iv))) else prev_iv), loc, adj_m, errs)

# Collects `(param . source)` pairs of every block's edge copies (self-copies skipped).
def xa_air_ra_chk_adj_pairs(pairs, m):
    if (pairs is None):
        return m
    elif al_num_eq(head(head(pairs)), tail(head(pairs))):
        return xa_air_ra_chk_adj_pairs(tail(pairs), m)
    else:
        return xa_air_ra_chk_adj_pairs(tail(pairs), map_put(m, cons(head(head(pairs)), tail(head(pairs))), True))

# Builds the `(param . source)` edge-copy pair set over all blocks.
def xa_air_ra_chk_adj_blks(blks, i, n, m):
    if (i >= n):
        return m
    else:
        return xa_air_ra_chk_adj_blks(blks, al_wrap((i + 1)), n, xa_air_ra_chk_adj_ecs(xa_air_ra_mblk_edge_copies(al_vec_ref(blks, i)), m))

# Adds one block's edge-copy lists to the pair set.
def xa_air_ra_chk_adj_ecs(ecs, m):
    if (ecs is None):
        return m
    else:
        return xa_air_ra_chk_adj_ecs(tail(ecs), xa_air_ra_chk_adj_pairs(nth(1, head(ecs)), m))

# Runs non-overlap verification across every physical register and stack slot bucket.
def xa_air_ra_chk_all_buckets(keys, buckets, adj_m, errs):
    if (keys is None):
        return errs
    else:
        loc = head(keys)
        ivs = buckets.get(loc)
        sorted = xa_air_ra_sort(ivs, sym("iv-start"))
        errs1 = xa_air_ra_chk_bucket_sorted(sorted, None, loc, adj_m, errs)
        return xa_air_ra_chk_all_buckets(tail(keys), buckets, adj_m, errs1)

# Verifies that counted-frame `saved-roots` occupy contiguous GC slot indices `0..k-1` in order.
def xa_air_ra_chk_saved_root_slots_order(saved_roots, idx, errs):
    if (saved_roots is None):
        return errs
    else:
        it = head(saved_roots)
        if (pairp(it) and al_num_eq(head(it), idx)):
            return xa_air_ra_chk_saved_root_slots_order(tail(saved_roots), al_wrap((idx + 1)), errs)
        else:
            return xa_air_ra_chk_saved_root_slots_order(tail(saved_roots), al_wrap((idx + 1)), cons(("R4 violation: saved-root slot mismatch at index " + str(idx)), errs))

# Verifies that every pre/post move emitted inside a live hardware condition-flag range is marked `mov-noflags`.
def xa_air_ra_chk_moves_flags(moves, flag_ranges, errs):
    if (moves is None):
        return errs
    else:
        mv = head(moves)
        pos = nth(0, mv)
        kind = nth(2, mv)
        in_fl_flag = nth(5, mv)
        flav = nth(6, mv)
        is_pre = (al_eq(kind, sym("reload")) or (al_eq(kind, sym("fixup-in")) or al_eq(kind, sym("tied-copy"))))
        need_noflags = (xa_air_ra_in_flag_pre_p(pos, flag_ranges) if al_truthy(is_pre) else xa_air_ra_in_flag_post_p(pos, flag_ranges))
        if (al_truthy(need_noflags) and ((not al_truthy(in_fl_flag)) or (not al_eq(flav, sym("mov-noflags"))))):
            return xa_air_ra_chk_moves_flags(tail(moves), flag_ranges, cons(("flag-liveness violation at pos " + str(pos)), errs))
        else:
            return xa_air_ra_chk_moves_flags(tail(moves), flag_ranges, errs)

# Reports any MIR instruction recorded as illegally clobbering hardware flags inside an open flag-live range.
def xa_air_ra_chk_flag_clobs(fclobs, errs):
    if (fclobs is None):
        return errs
    else:
        return xa_air_ra_chk_flag_clobs(tail(fclobs), cons(("flag-clobbering MIR op inside flag-live range at pos " + str(head(fclobs))), errs))

# Index moves by (list pos vid kind) for O(1) lookup of fixup-in / fixup-out / tied-copy
def xa_air_ra_chk_index_moves(moves, m):
    if (moves is None):
        return m
    else:
        mv = head(moves)
        k = [nth(0, mv), nth(1, mv), nth(2, mv)]
        return xa_air_ra_chk_index_moves(tail(moves), map_put(m, k, mv))

# Verifies that every fixed-register use constraint is either directly satisfied or backed by a matching `fixup-in` move.
def xa_air_ra_chk_inst_uses_con(uses, ipos, loc_map, mv_map, errs):
    if (uses is None):
        return errs
    else:
        u = head(uses)
        vid = xa_air_ra_opnd_vid(u)
        con = xa_air_ra_opnd_con(u)
        if (pairp(con) and al_eq(head(con), sym("fixed"))):
            preg = nth(1, con)
            loc = loc_map.get(vid)
            if al_equal(loc, preg):
                return xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, errs)
            else:
                mv = mv_map.get([ipos, vid, sym("fixup-in")])
                if ((not (mv is None)) and al_equal(nth(3, mv), preg) and al_equal(nth(4, mv), loc)):
                    return xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, errs)
                else:
                    return xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, cons(("fixed use constraint unlowered for vreg " + (str(vid) + (" at pos " + str(ipos)))), errs))
        else:
            return xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, errs)

# Verifies that every fixed or tied def constraint is either directly satisfied or backed by a matching `fixup-out`/`tied-copy` move.
def xa_air_ra_chk_inst_defs_con(defs, uses, ipos, loc_map, mv_map, errs):
    if (defs is None):
        return errs
    else:
        d = head(defs)
        dvid = xa_air_ra_opnd_vid(d)
        con = xa_air_ra_opnd_con(d)
        dpos = (ipos if al_eq(con, sym("early")) else al_wrap((ipos + 1)))
        dloc = loc_map.get(dvid)
        if (pairp(con) and al_eq(head(con), sym("fixed"))):
            preg = nth(1, con)
            if al_equal(dloc, preg):
                return xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
            else:
                mv = mv_map.get([dpos, dvid, sym("fixup-out")])
                if ((not (mv is None)) and al_equal(nth(3, mv), dloc) and al_equal(nth(4, mv), preg)):
                    return xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
                else:
                    return xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, cons(("fixed def constraint unlowered for vreg " + (str(dvid) + (" at pos " + str(dpos)))), errs))
        elif (pairp(con) and al_eq(head(con), sym("tied")) and pairp(tail(con))):
            uidx = nth(1, con)
            if (numberp(uidx) and (uidx >= 0) and (uidx < xa_list_len(uses))):
                uvid = xa_air_ra_opnd_vid(nth(uidx, uses))
                uloc = loc_map.get(uvid)
                if al_equal(dloc, uloc):
                    return xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
                else:
                    mv = mv_map.get([ipos, dvid, sym("tied-copy")])
                    if ((not (mv is None)) and al_equal(nth(3, mv), dloc) and al_equal(nth(4, mv), uloc)):
                        return xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
                    else:
                        return xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, cons(("tied def constraint unlowered for vreg " + (str(dvid) + (" at pos " + str(ipos)))), errs))
            else:
                return xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
        else:
            return xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)

# Audits operand constraint satisfaction across every instruction in one basic block.
def xa_air_ra_chk_constraints_insts(minsts, i, n, bstart, loc_map, mv_map, errs):
    if (i >= n):
        return errs
    else:
        ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))))
        mi = al_vec_ref(minsts, i)
        uses = xa_air_ra_minst_uses(mi)
        defs = xa_air_ra_minst_defs(mi)
        __th_1 = errs
        __th_2 = xa_air_ra_chk_inst_uses_con(uses, ipos, loc_map, mv_map, __th_1)
        __th_3 = xa_air_ra_chk_inst_defs_con(defs, uses, ipos, loc_map, mv_map, __th_2)
        return xa_air_ra_chk_constraints_insts(minsts, al_wrap((i + 1)), n, bstart, loc_map, mv_map, __th_3)

# Audits operand constraint lowering across all blocks in RPO order.
def xa_air_ra_chk_constraints_blks(blks, ord, blk_spans, loc_map, mv_map, errs):
    if (ord is None):
        return errs
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        bh = blk_spans.get(bid)
        bstart = (0 if (bh is None) else head(bh))
        minsts = xa_air_ra_mblk_minsts(blk)
        return xa_air_ra_chk_constraints_blks(blks, tail(ord), blk_spans, loc_map, mv_map, xa_air_ra_chk_constraints_insts(minsts, 0, al_len(minsts), bstart, loc_map, mv_map, errs))

# Looks up the scrub-plan entry corresponding to an `h.arena.exit` linear position.
def xa_air_ra_chk_ae_find(ae_pos, scrub_plan):
    if (scrub_plan is None):
        return None
    elif al_num_eq(nth(0, head(scrub_plan)), ae_pos):
        return head(scrub_plan)
    else:
        return xa_air_ra_chk_ae_find(ae_pos, tail(scrub_plan))

# Reports any dead arena-born root location omitted from an `h.arena.exit` scrub list.
def xa_air_ra_chk_ae_missing(expected, scrub_m, ae_pos, errs):
    if (expected is None):
        return errs
    else:
        loc = head(expected)
        if (not (loc in scrub_m)):
            return xa_air_ra_chk_ae_missing(tail(expected), scrub_m, ae_pos, cons(("arena-exit scrub missing loc " + (format_sexp(loc) + (" at pos " + str(ae_pos)))), errs))
        else:
            return xa_air_ra_chk_ae_missing(tail(expected), scrub_m, ae_pos, errs)

# Reports any `h.arena.exit` scrub entry that would erroneously overwrite a value still live across the exit.
def xa_air_ra_chk_ae_live(scrub_locs, live_locs, ae_pos, errs):
    if (scrub_locs is None):
        return errs
    else:
        loc = head(scrub_locs)
        if (loc in live_locs):
            return xa_air_ra_chk_ae_live(tail(scrub_locs), live_locs, ae_pos, cons(("arena-exit scrub overwrites live loc " + (format_sexp(loc) + (" at pos " + str(ae_pos)))), errs))
        else:
            return xa_air_ra_chk_ae_live(tail(scrub_locs), live_locs, ae_pos, errs)

# Independent region-based scrub verification
# Recomputes expected arena-exit scrub sets independently and checks every exit for missing scrubs and live-value clobbers.
def xa_air_ra_chk_arena_exits(ae_list, scrub_plan, ivs, loc_map, target, errs):
    if (ae_list is None):
        return errs
    else:
        ae = head(ae_list)
        ae_pos = nth(0, ae)
        res_vids = nth(1, ae)
        closing_rid = nth(2, ae)
        live_locs = xa_air_ra_live_across_ae_locs(ivs, ae_pos, loc_map, {})
        expected = xa_air_ra_scrub_locs_for_ae(ivs, closing_rid, res_vids, live_locs, loc_map, target, {}, None)
        entry = xa_air_ra_chk_ae_find(ae_pos, scrub_plan)
        if (entry is None):
            return xa_air_ra_chk_arena_exits(tail(ae_list), scrub_plan, ivs, loc_map, target, cons(("missing scrub-plan entry for arena-exit at pos " + str(ae_pos)), errs))
        else:
            slocs = nth(1, entry)
            sm = xa_air_ra_wl_set_loop(slocs, {})
            __th_1 = errs
            __th_2 = xa_air_ra_chk_ae_missing(expected, sm, ae_pos, __th_1)
            __th_3 = xa_air_ra_chk_ae_live(slocs, live_locs, ae_pos, __th_2)
            return xa_air_ra_chk_arena_exits(tail(ae_list), scrub_plan, ivs, loc_map, target, __th_3)

# Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves.
def xa_air_ra_chk_parcopy_movs(movs, errs):
    if (movs is None):
        return errs
    else:
        m = head(movs)
        if (pairp(m) and al_eq(head(m), sym("mov")) and al_truthy(xa_air_ra_parcopy_slot_p(nth(1, m))) and al_truthy(xa_air_ra_parcopy_slot_p(nth(2, m)))):
            return xa_air_ra_chk_parcopy_movs(tail(movs), cons("parcopy emitted illegal mem-to-mem mov", errs))
        else:
            return xa_air_ra_chk_parcopy_movs(tail(movs), errs)

# Audits all resolved edge parallel copies for resolver errors and forbidden memory-to-memory moves.
def xa_air_ra_chk_parcopies(pcs, errs):
    if (pcs is None):
        return errs
    else:
        movs = nth(2, head(pcs))
        if (pairp(movs) and al_eq(head(movs), sym("err"))):
            return xa_air_ra_chk_parcopies(tail(pcs), cons(("parcopy error: " + nth(1, movs)), errs))
        else:
            return xa_air_ra_chk_parcopies(tail(pcs), xa_air_ra_chk_parcopy_movs(movs, errs))

# Tallies 16-byte SIMD vs 8-byte scalar raw slots observed by the checker to independently validate `raw-bytes`.
def xa_air_ra_chk_sum_raw_sizes(keys: XaAirRaIset, raw_sizes: XaAirRaIntMap, n16: int, n8: int) -> XaAirRaIntPair:
    if (keys is None):
        return cons(n16, n8)
    else:
        sz = raw_sizes.get(head(keys))
        if (sz > 8):
            return xa_air_ra_chk_sum_raw_sizes(tail(keys), raw_sizes, al_wrap((n16 + 1)), n8)
        else:
            return xa_air_ra_chk_sum_raw_sizes(tail(keys), raw_sizes, n16, al_wrap((n8 + 1)))

# True when save-plan entries `ents` hold a `(loc save-loc rk)` pair saving register `loc` with kind `rk`.
def xa_air_ra_chk_plan_has_p(ents, loc, rk):
    if (ents is None):
        return None
    elif (al_equal(nth(0, head(ents)), loc) and al_eq(nth(2, head(ents)), rk)):
        return True
    else:
        return xa_air_ra_chk_plan_has_p(tail(ents), loc, rk)

# Checks the vregs live across one checker-visited instruction (independent of the interval builder): across a call
# or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a cold safepoint a
# caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register may hold them.
def xa_air_ra_chk_precise_vids(vids, defs, sp_p, call_p, csp_p, clobs, ents, loc_map, vrep_m, target, counted_p, ipos, errs):
    if (vids is None):
        return errs
    else:
        vid = head(vids)
        loc = loc_map.get(vid)
        rk = xa_air_ra_rep_kind(vrep_m.get(vid))
        csave_p = ((al_or(xa_air_ra_tgt_is_scratch_p(target, loc), lambda: xa_air_ra_tgt_is_fp_p(target, loc)) if stringp(loc) else None) if al_truthy(csp_p) else None)
        errs1 = (errs if ((loc is None) or (vid in defs)) else (cons(("live-across violation on vreg " + (str(vid) + (" loc=" + (format_sexp(loc) + (" at pos " + str(ipos)))))), errs) if ((al_truthy(sp_p) or al_truthy(call_p) or (al_truthy(csp_p) and (not al_truthy(csave_p)))) and (not al_truthy(xa_air_ra_chk_loc_allowed_p(rk, (sp_p if al_truthy(sp_p) else csp_p), call_p, counted_p, loc, target)))) else (cons(("live-across clobber of vreg " + (str(vid) + (" reg=" + (loc + (" at pos " + str(ipos)))))), errs) if (stringp(loc) and al_truthy(xa_air_ra_in_list_p(loc, clobs))) else (cons(("cold-safepoint save missing for vreg " + (str(vid) + (" reg=" + (loc + (" at pos " + str(ipos)))))), errs) if (al_truthy(csave_p) and (al_eq(rk, sym("simd")) or (not al_truthy(xa_air_ra_chk_plan_has_p(ents, loc, rk))))) else errs))))
        return xa_air_ra_chk_precise_vids(tail(vids), defs, sp_p, call_p, csp_p, clobs, ents, loc_map, vrep_m, target, counted_p, ipos, errs1)

# Removes the vregs of `opnds` from the live set map.
def xa_air_ra_chk_live_kill(opnds, live):
    if (opnds is None):
        return live
    else:
        return xa_air_ra_chk_live_kill(tail(opnds), map_del(live, xa_air_ra_opnd_vid(head(opnds))))

# Adds the vregs of `opnds` to the live set map.
def xa_air_ra_chk_live_gen(opnds, live):
    if (opnds is None):
        return live
    else:
        return xa_air_ra_chk_live_gen(tail(opnds), map_put(live, xa_air_ra_opnd_vid(head(opnds)), True))

# Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
# non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
# caller-saved register; `plan-m` maps cold-safepoint positions to their save entries).
def xa_air_ra_chk_precise_insts(minsts, i, blk_start, live, loc_map, vrep_m, target, counted_p, all_caller, plan_m, errs):
    if (i < 0):
        return errs
    else:
        mi = al_vec_ref(minsts, i)
        ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))))
        fl = xa_air_ra_minst_flags(mi)
        tcall_p = (None if al_num_eq((fl & 3), 0) else xa_air_v_tailcall_op_p(xa_air_ra_minst_op(mi)))
        csp_p = al_bool((not al_num_eq((fl & 256), 0)))
        sp_p = (al_bool((not al_truthy(tcall_p))) and (al_bool((not al_truthy(csp_p))) and al_bool((not al_num_eq((fl & 1), 0)))))
        call_p = (al_bool((not al_truthy(tcall_p))) and al_bool((not al_num_eq((fl & 2), 0))))
        clobs0 = xa_air_ra_minst_clobbers(mi)
        clobs = (all_caller if (al_truthy(call_p) or (al_truthy(sp_p) and (clobs0 is None))) else clobs0)
        defs = xa_air_ra_minst_defs(mi)
        errs1 = (errs if ((clobs is None) and (not al_truthy(sp_p)) and (not al_truthy(call_p)) and (not al_truthy(csp_p))) else xa_air_ra_chk_precise_vids(map_keys(live), xa_air_ra_chk_live_gen(defs, {}), sp_p, call_p, csp_p, clobs, (plan_m.get(ipos) if al_truthy(csp_p) else None), loc_map, vrep_m, target, counted_p, ipos, errs))
        return xa_air_ra_chk_precise_insts(minsts, al_wrap((i - 1)), blk_start, xa_air_ra_chk_live_gen(xa_air_ra_minst_uses(mi), xa_air_ra_chk_live_kill(defs, live)), loc_map, vrep_m, target, counted_p, all_caller, plan_m, errs1)

# Independent hole-aware crossing check over every block (live-out sets from the shared liveness solver).
def xa_air_ra_chk_precise_blks(ord, blks, blk_spans, live_out, loc_map, vrep_m, target, counted_p, plan_m, errs):
    if (ord is None):
        return errs
    else:
        bid = head(ord)
        bs = blk_spans.get(bid)
        minsts = xa_air_ra_mblk_minsts(al_vec_ref(blks, bid))
        lo = (al_vec_ref(live_out, bid) if (bid < al_len(live_out)) else None)
        return xa_air_ra_chk_precise_blks(tail(ord), blks, blk_spans, live_out, loc_map, vrep_m, target, counted_p, plan_m, (errs if (bs is None) else xa_air_ra_chk_precise_insts(minsts, al_wrap((al_len(minsts) - 1)), head(bs), xa_air_ra_wl_set_loop(lo, {}), loc_map, vrep_m, target, counted_p, xa_air_ra_tgt_all_caller(target), plan_m, errs)))

# Save plan sanity: positions ascending, unique and cold safepoints (`csp-m`), every save slot a dedicated location
# (a GC slot at or above `gc-floor` and below `n-gc-slots`, or a non-negative raw slot no vreg owns) never shared by
# two saves of one position, every saved register caller-saved.
def xa_air_ra_chk_save_plan(plan, prev, csp_m, gc_floor, n_gc_slots, owned_m, target, errs):
    if (plan is None):
        return errs
    else:
        ent = head(plan)
        pos = head(ent)
        __th_1 = (cons(("save plan position out of order: " + str(pos)), errs) if (pos <= prev) else (cons(("save plan position is no cold safepoint: " + str(pos)), errs) if (not (pos in csp_m)) else errs))
        __th_2 = xa_air_ra_chk_save_slots(tail(ent), gc_floor, n_gc_slots, owned_m, target, {}, pos, __th_1)
        return xa_air_ra_chk_save_plan(tail(plan), pos, csp_m, gc_floor, n_gc_slots, owned_m, target, __th_2)

# Checks one position's `(reg save-loc rk)` pairs (see xa-air-ra-chk-save-plan).
def xa_air_ra_chk_save_slots(pairs, gc_floor, n_gc_slots, owned_m, target, seen, pos, errs):
    if (pairs is None):
        return errs
    else:
        reg = nth(0, head(pairs))
        sl = nth(1, head(pairs))
        rk = nth(2, head(pairs))
        bad = ("saved register not caller-saved" if (not (stringp(reg) and (al_truthy(xa_air_ra_tgt_is_scratch_p(target, reg)) or al_truthy(xa_air_ra_tgt_is_fp_p(target, reg))))) else ("shared save slot" if (sl in seen) else ("save slot owned by a vreg" if (sl in owned_m) else ((None if (al_truthy(xa_air_ra_gc_slot_p(sl)) and (nth(1, sl) >= gc_floor) and (nth(1, sl) < n_gc_slots)) else "val save outside the GC save area") if al_eq(rk, sym("val")) else (None if (al_truthy(xa_air_ra_raw_slot_p(sl)) and (nth(1, sl) >= 0)) else "raw save not in a raw slot")))))
        return xa_air_ra_chk_save_slots(tail(pairs), gc_floor, n_gc_slots, owned_m, target, map_put(seen, sl, True), pos, (errs if (bad is None) else cons((bad + (" at pos " + str(pos))), errs)))

# Adds the raw save slots of a save plan (8 bytes each) to the checker's raw slot size map so the raw area must
# cover them too.
def xa_air_ra_chk_plan_raw_sizes(plan, m):
    if (plan is None):
        return m
    else:
        return xa_air_ra_chk_plan_raw_sizes(tail(plan), xa_air_ra_chk_pairs_raw_sizes(tail(head(plan)), m))

# Adds one position's raw save slots to the raw slot size map (see xa-air-ra-chk-plan-raw-sizes).
def xa_air_ra_chk_pairs_raw_sizes(pairs, m):
    if (pairs is None):
        return m
    elif (al_truthy(xa_air_ra_raw_slot_p(nth(1, head(pairs)))) and (not (nth(1, nth(1, head(pairs))) in m))):
        return xa_air_ra_chk_pairs_raw_sizes(tail(pairs), map_put(m, nth(1, nth(1, head(pairs))), 8))
    else:
        return xa_air_ra_chk_pairs_raw_sizes(tail(pairs), m)

# Collects every stack slot location assigned to a vreg.
def xa_air_ra_chk_owned_slots(vregs, i, n, loc_map, m):
    if (i >= n):
        return m
    else:
        loc = loc_map.get(xa_air_ra_vreg_id(al_vec_ref(vregs, i)))
        return xa_air_ra_chk_owned_slots(vregs, al_wrap((i + 1)), n, loc_map, (map_put(m, loc, True) if al_truthy(xa_air_ra_any_slot_p(loc)) else m))

# One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index).
def xa_air_ra_chk_gc_floor(vregs, i, n, loc_map, floor):
    if (i >= n):
        return floor
    else:
        loc = loc_map.get(xa_air_ra_vreg_id(al_vec_ref(vregs, i)))
        return xa_air_ra_chk_gc_floor(vregs, al_wrap((i + 1)), n, loc_map, (al_wrap((nth(1, loc) + 1)) if (al_truthy(xa_air_ra_gc_slot_p(loc)) and (nth(1, loc) >= floor)) else floor))

# Indexes a save plan by position.
def xa_air_ra_chk_plan_map(plan, m):
    if (plan is None):
        return m
    else:
        return xa_air_ra_chk_plan_map(tail(plan), map_put(m, head(head(plan)), tail(head(plan))))

# Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs.
def xa_air_ra_check_result(mfn, target, res):
    order = xa_air_ra_lin_order(mfn)
    liv = xa_air_ra_liveness(mfn, order, 0)
    errs0 = (["liveness worklist truncated before fixpoint"] if (not (nth(3, liv) is None)) else None)
    ivinfo = xa_air_ra_build_intervals(mfn, order, nth(0, liv), nth(1, liv))
    ivs = xa_air_ra_ivinfo_ivs(ivinfo)
    clob_map = xa_air_ra_build_clob_map(target, xa_air_ra_ivinfo_safepoints(ivinfo), xa_air_ra_ivinfo_calls(ivinfo), xa_air_ra_ivinfo_clobbers(ivinfo))
    vregs = xa_air_ra_mfn_vregs(mfn)
    nv = al_len(vregs)
    loc_map = xa_air_ra_res_loc_map(res)
    loc_vec = xa_air_ra_res_loc_vec(res)
    counted_p = xa_air_ra_res_counted_p(res)
    n_gc_slots = xa_air_ra_res_n_gc_slots(res)
    saved_roots = xa_air_ra_res_saved_roots(res)
    saved_rawsave = xa_air_ra_res_saved_rawsave(res)
    saved_fpsave = xa_air_ra_res_saved_fpsave(res)
    k_roots = xa_list_len(saved_roots)
    saved_root_m = xa_air_ra_chk_saved_roots_set(saved_roots, counted_p, {})
    saved_raw_m = xa_air_ra_wl_set_loop(saved_rawsave, {})
    saved_fp_m = xa_air_ra_wl_set_loop(saved_fpsave, {})
    raw_bytes = xa_air_ra_res_raw_bytes(res)
    tot_bytes = xa_air_ra_res_total_frame_bytes(res)
    align = xa_air_ra_tgt_stack_align(target)
    has_catch = al_bool((not (xa_air_ra_mfn_has_catch(mfn) is None)))
    has_sp = (True if (not (xa_air_ra_mfn_has_safepoint(mfn) is None)) else (True if (not (xa_air_ra_ivinfo_safepoints(ivinfo) is None)) else (True if (not (xa_air_ra_ivinfo_csps(ivinfo) is None)) else has_catch)))
    errs1 = (xa_air_ra_chk_saved_root_slots_order(saved_roots, 0, errs0) if al_truthy(counted_p) else (cons("uncounted frame must have n-gc-slots = 0", errs0) if (not al_num_eq(n_gc_slots, 0)) else errs0))
    errs2 = (cons("safepointing/catch function must have counted frame", errs1) if (al_truthy(has_sp) and (not al_truthy(counted_p))) else errs1)
    errs3 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_air_ra_chk_all_present(xa_air_ra_tgt_fpsave(target), saved_fp_m, "has-catch fpsave", __th_3))(xa_air_ra_chk_all_present(xa_air_ra_tgt_rawsave(target), saved_raw_m, "has-catch rawsave", __th_2)))(xa_air_ra_chk_all_present(xa_air_ra_tgt_root(target), saved_root_m, "has-catch root", __th_1)))(errs2) if al_truthy(has_catch) else errs2)
    errs4 = (cons("loc-vec length mismatch", errs3) if ((not vecp(loc_vec)) or (not al_num_eq(al_len(loc_vec), nv))) else xa_air_ra_chk_loc_vec(vregs, 0, nv, loc_vec, loc_map, errs3))
    chk = xa_air_ra_chk_ivs_loop(ivs, loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, {}, {}, errs4)
    buckets = nth(0, chk)
    raw_sizes = xa_air_ra_chk_plan_raw_sizes(xa_air_ra_res_save_plan(res), nth(1, chk))
    errs5 = nth(2, chk)
    rstats = xa_air_ra_chk_sum_raw_sizes(map_keys(raw_sizes), raw_sizes, 0, 0)
    n16 = head(rstats)
    n8 = tail(rstats)
    eff_align = (xa_air_ra_max2(16, align) if (n16 > 0) else align)
    save_raw_bytes = al_wrap((8 * al_wrap(((0 if al_truthy(counted_p) else k_roots) + al_wrap((xa_list_len(saved_rawsave) + xa_list_len(saved_fpsave)))))))
    req_raw = xa_air_ra_align_up(al_wrap((al_wrap((16 * n16)) + al_wrap((al_wrap((8 * n8)) + save_raw_bytes)))), eff_align)
    hdr_gc_bytes = (al_wrap((8 * al_wrap((1 + n_gc_slots)))) if al_truthy(counted_p) else 0)
    errs6 = (cons(("raw-bytes not aligned to " + str(eff_align)), errs5) if (not al_num_eq((raw_bytes % eff_align), 0)) else errs5)
    errs7 = (cons(("raw-bytes too small: " + (str(raw_bytes) + (" < " + str(req_raw)))), errs6) if (raw_bytes < req_raw) else errs6)
    errs8 = (cons("total-frame-bytes smaller than hdr+gc+raw", errs7) if (tot_bytes < al_wrap((hdr_gc_bytes + raw_bytes))) else errs7)
    errs9 = (cons("A64 total frame bytes not 16-byte aligned", errs8) if (al_num_eq(align, 16) and (not al_num_eq((tot_bytes % 16), 0))) else errs8)
    errs10 = (cons("A64 counted GC area not 16-byte aligned", errs9) if (al_num_eq(align, 16) and al_truthy(counted_p) and (not al_num_eq((hdr_gc_bytes % 16), 0))) else errs9)
    errs11 = xa_air_ra_chk_all_buckets(map_keys(buckets), buckets, xa_air_ra_chk_adj_blks(xa_air_ra_mfn_blks(mfn), 0, al_len(xa_air_ra_mfn_blks(mfn)), {}), errs10)
    errs12 = xa_air_ra_chk_moves_flags(xa_air_ra_res_moves(res), xa_air_ra_ivinfo_flag_ranges(ivinfo), errs11)
    errs13 = xa_air_ra_chk_flag_clobs(xa_air_ra_ivinfo_flag_clobs(ivinfo), errs12)
    mv_map = xa_air_ra_chk_index_moves(xa_air_ra_res_moves(res), {})
    errs14 = xa_air_ra_chk_constraints_blks(xa_air_ra_mfn_blks(mfn), order, xa_air_ra_ivinfo_blk_spans(ivinfo), loc_map, mv_map, errs13)
    errs15 = xa_air_ra_chk_parcopies(xa_air_ra_res_parcopies(res), errs14)
    errs16 = xa_air_ra_chk_arena_exits(xa_air_ra_ivinfo_arena_exits(ivinfo), xa_air_ra_res_scrub_plan(res), ivs, loc_map, target, errs15)
    plan = xa_air_ra_res_save_plan(res)
    owned_m = xa_air_ra_chk_owned_slots(vregs, 0, nv, loc_map, {})
    gc_floor = xa_air_ra_chk_gc_floor(vregs, 0, nv, loc_map, k_roots)
    errs17 = xa_air_ra_chk_precise_blks(order, xa_air_ra_mfn_blks(mfn), xa_air_ra_ivinfo_blk_spans(ivinfo), nth(1, liv), loc_map, xa_air_ra_build_vrep_map(vregs, 0, nv, {}), target, counted_p, xa_air_ra_chk_plan_map(plan, {}), errs16)
    errs18 = xa_air_ra_chk_save_plan(plan, -1, xa_air_ra_wl_set_loop(xa_air_ra_csp_positions(order, xa_air_ra_mfn_blks(mfn), xa_air_ra_ivinfo_blk_spans(ivinfo), None), {}), gc_floor, n_gc_slots, owned_m, target, errs17)
    final_errs = reverse(errs18)
    return [al_bool((final_errs is None)), final_errs]

# Deterministic 50% `val` / 30% `i64` / 10% `f64` / 10% `simd` rep selector for synthetic stress benchmarks.
def xa_air_ra_gen_rep_for(idx):
    m = (idx % 10)
    if (m < 5):
        return "val"
    elif (m < 8):
        return "i64"
    elif al_num_eq(m, 8):
        return "f64"
    else:
        return "simd"

# Synthesizes a block's batch of typed virtual register descriptors for stress testing.
def xa_air_ra_gen_blk_vregs(vid, count, base_idx, acc):
    if (count <= 0):
        return reverse(acc)
    else:
        rep = xa_air_ra_gen_rep_for(al_wrap((base_idx + count)))
        vr = xa_air_ra_mk_vreg(vid, ("v" + str(vid)), rep)
        return xa_air_ra_gen_blk_vregs(al_wrap((vid + 1)), al_wrap((count - 1)), base_idx, cons(vr, acc))

# Synthesizes mixed GC, call, arithmetic, flag-def, FP, SIMD, and arena enter/exit instructions for one stress block.
def xa_air_ra_gen_blk_insts(vids, live_val, live_i64, live_f64, live_simd, bid, in_arena, acc):
    if (vids is None):
        return reverse(acc)
    else:
        vid = head(vids)
        rest = tail(vids)
        idx = al_wrap((bid + vid))
        rep = xa_air_ra_gen_rep_for(vid)
        is_last = al_bool((rest is None))
        if (al_truthy(in_arena) and al_truthy(is_last) and al_num_eq((bid % 10), 7)):
            return xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, None, cons(xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(live_val, sym("any"))], [xa_air_ra_mk_def(vid, sym("any"))], None, 33), acc))
        elif ((not al_truthy(in_arena)) and (acc is None) and al_num_eq((bid % 10), 6)):
            return xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, True, cons(xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(live_val, sym("any"))], [xa_air_ra_mk_def(vid, sym("any"))], None, 1), cons(xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16), acc)))
        elif al_equal(rep, "val"):
            is_call = al_bool(al_num_eq((idx % 5), 0))
            is_sp = al_bool(al_num_eq((idx % 3), 0))
            return xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, in_arena, cons(xa_air_ra_mk_minst(("call" if al_truthy(is_call) else ("h.cons" if al_truthy(is_sp) else "h.car")), [xa_air_ra_mk_use(live_val, sym("any"))], [xa_air_ra_mk_def(vid, sym("any"))], None, (3 if al_truthy(is_call) else (1 if al_truthy(is_sp) else 0))), acc))
        elif al_equal(rep, "i64"):
            is_fdef = (al_bool(al_num_eq((bid % 10), 4)) if al_truthy(is_last) else None)
            return xa_air_ra_gen_blk_insts(rest, live_val, vid, live_f64, live_simd, bid, in_arena, cons(xa_air_ra_mk_minst(("l.add.ovf" if al_truthy(is_fdef) else "l.add"), [xa_air_ra_mk_use(live_i64, sym("any"))], [xa_air_ra_mk_def(vid, sym("any"))], None, (4 if al_truthy(is_fdef) else 0)), acc))
        elif al_equal(rep, "f64"):
            return xa_air_ra_gen_blk_insts(rest, live_val, live_i64, vid, live_simd, bid, in_arena, cons(xa_air_ra_mk_minst("l.fadd", [xa_air_ra_mk_use(live_f64, sym("fp"))], [xa_air_ra_mk_def(vid, sym("fp"))], None, 0), acc))
        else:
            return xa_air_ra_gen_blk_insts(rest, live_val, live_i64, live_f64, vid, bid, in_arena, cons(xa_air_ra_mk_minst("v.add", [xa_air_ra_mk_use(live_simd, sym("fp"))], [xa_air_ra_mk_def(vid, sym("fp"))], None, 0), acc))

# Generates a contiguous list of sequential vreg IDs for stress-block parameters or body defs.
def xa_air_ra_gen_vid_list(start: int, cnt: int, acc: XaAirRaIset) -> XaAirRaIset:
    if (cnt <= 0):
        return reverse(acc)
    else:
        return xa_air_ra_gen_vid_list(al_wrap((start + 1)), al_wrap((cnt - 1)), cons(start, acc))

# Constructs a cyclic CFG with loops, diamonds, cold blocks, arena regions, and swapping edge copies for stress testing.
def xa_air_ra_gen_stress_loop(bid, n_blks, vpb, next_vid, live_val, live_i64, live_f64, live_simd, vreg_acc, blk_acc):
    if (bid >= n_blks):
        return xa_air_ra_mk_mfn("stress_fn", xa_air_list_to_vec(reverse(vreg_acc)), xa_air_list_to_vec(reverse(blk_acc)), True, None, None)
    else:
        is_entry = al_bool(al_num_eq(bid, 0))
        rem_blks = al_wrap((n_blks - bid))
        mod10 = (bid % 10)
        is_loop_hdr = (al_bool((not al_truthy(is_entry))) and (al_bool(al_num_eq(mod10, 2)) and al_bool((rem_blks >= 3))))
        is_loop_body = (al_bool((not al_truthy(is_entry))) and (al_bool(al_num_eq(mod10, 3)) and al_bool((bid >= 3))))
        is_diamond_split = (al_bool((not al_truthy(is_entry))) and (al_bool(al_num_eq(mod10, 4)) and al_bool((rem_blks >= 4))))
        is_diamond_join = (al_bool((not al_truthy(is_entry))) and al_bool(al_num_eq(mod10, 7)))
        is_cold = (al_bool((not al_truthy(is_entry))) and (al_bool(al_num_eq(mod10, 9)) and al_bool((al_wrap((bid + 1)) < n_blks))))
        n_params = (4 if al_truthy(is_entry) else (2 if (al_truthy(is_loop_hdr) or al_truthy(is_diamond_join)) else 0))
        n_body = xa_air_ra_max2(2, al_wrap((vpb - n_params)))
        pvids = xa_air_ra_gen_vid_list(next_vid, n_params, None)
        bvids = xa_air_ra_gen_vid_list(al_wrap((next_vid + n_params)), n_body, None)
        p_vregs = ([xa_air_ra_mk_vreg(nth(0, pvids), "p_val", "val"), xa_air_ra_mk_vreg(nth(1, pvids), "p_i64", "i64"), xa_air_ra_mk_vreg(nth(2, pvids), "p_f64", "f64"), xa_air_ra_mk_vreg(nth(3, pvids), "p_simd", "simd")] if al_truthy(is_entry) else ([xa_air_ra_mk_vreg(nth(0, pvids), ("p" + str(nth(0, pvids))), "val"), xa_air_ra_mk_vreg(nth(1, pvids), ("p" + str(nth(1, pvids))), "val")] if al_num_eq(n_params, 2) else None))
        b_vregs = xa_air_ra_gen_blk_vregs(al_wrap((next_vid + n_params)), n_body, bid, None)
        lv0 = (nth(0, pvids) if al_truthy(is_entry) else (nth(0, pvids) if al_num_eq(n_params, 2) else live_val))
        li0 = (nth(1, pvids) if al_truthy(is_entry) else live_i64)
        lf0 = (nth(2, pvids) if al_truthy(is_entry) else live_f64)
        ls0 = (nth(3, pvids) if al_truthy(is_entry) else live_simd)
        in_arena0 = al_bool(al_num_eq(mod10, 7))
        body_insts = xa_air_ra_gen_blk_insts(bvids, lv0, li0, lf0, ls0, bid, in_arena0, None)
        last_bvid = nth(al_wrap((n_body - 1)), bvids)
        ret_inst = ([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(lv0, sym("any"))], None, None, 0)] if al_num_eq(al_wrap((bid + 1)), n_blks) else [xa_air_ra_mk_minst(("br" if al_truthy(is_diamond_split) else "jump"), [xa_air_ra_mk_use(last_bvid, sym("any"))], None, None, (8 if al_truthy(is_diamond_split) else 0))])
        minsts = xa_append_fast(body_insts, ret_inst)
        next_bid = al_wrap((bid + 1))
        succs = (None if al_num_eq(next_bid, n_blks) else ([al_wrap((bid - 1)), next_bid] if al_truthy(is_loop_body) else ([next_bid, al_wrap((bid + 2))] if al_truthy(is_diamond_split) else ([al_wrap((bid + 2))] if (al_num_eq(mod10, 5) and (al_wrap((bid + 2)) < n_blks)) else [next_bid]))))
        ecs = ((lambda hdr_p0: (lambda hdr_p1: [[al_wrap((bid - 1)), [cons(hdr_p0, hdr_p1), cons(hdr_p1, hdr_p0)]]])(al_wrap((hdr_p0 + 1))))(al_wrap((next_vid - vpb))) if al_truthy(is_loop_body) else ((lambda np0: (lambda np1: [[next_bid, [cons(np0, lv0), cons(np1, lv0)]]])(al_wrap((np0 + 1))))(al_wrap((next_vid + al_wrap((n_params + n_body))))) if (al_num_eq((next_bid % 10), 2) and (al_wrap((next_bid + 3)) <= n_blks)) else ((lambda np0: (lambda np1: [[next_bid, [cons(np0, lv0), cons(np1, lv0)]]])(al_wrap((np0 + 1))))(al_wrap((next_vid + al_wrap((n_params + n_body))))) if (al_num_eq((next_bid % 10), 7) and (next_bid < n_blks)) else ((lambda np0: (lambda np1: [[al_wrap((bid + 2)), [cons(np0, lv0), cons(np1, lv0)]]])(al_wrap((np0 + 1))))(al_wrap((next_vid + al_wrap((n_params + al_wrap((n_body + vpb))))))) if (al_num_eq(mod10, 5) and (al_wrap((bid + 2)) < n_blks) and al_num_eq((al_wrap((bid + 2)) % 10), 7)) else None))))
        blk = xa_air_ra_mk_mblk(bid, ("b" + str(bid)), is_cold, pvids, minsts, succs, ecs)
        vreg_acc1 = xa_rev_prepend(b_vregs, xa_rev_prepend(p_vregs, vreg_acc))
        return xa_air_ra_gen_stress_loop(al_wrap((bid + 1)), n_blks, vpb, al_wrap((next_vid + al_wrap((n_params + n_body)))), lv0, li0, lf0, ls0, vreg_acc1, cons(blk, blk_acc))

# Builds a parameterized synthetic MIR stress function (minimum 6 blocks, 4 vregs/block) for benchmarking and verification.
def xa_air_ra_gen_stress_mfn(n_blks, vregs_per_blk):
    nb = xa_air_ra_max2(6, n_blks)
    vpb = xa_air_ra_max2(4, vregs_per_blk)
    return xa_air_ra_gen_stress_loop(0, nb, vpb, 0, 0, 1, 2, 3, None, None)

# Pure benchmark runner & self-test suite (covers all 12 audit fixes!)
# Sums the total sequentialized moves emitted across all resolved CFG edge parallel copies for benchmark stats.
def xa_air_ra_count_parcopy_movs(pcs, acc):
    if (pcs is None):
        return acc
    else:
        return xa_air_ra_count_parcopy_movs(tail(pcs), al_wrap((acc + xa_list_len(nth(2, head(pcs))))))

# Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics.
def xa_air_ra_bench_run(mfn, target):
    r_full = xa_air_ra_allocate(mfn, target)
    c_full = xa_air_ra_check_result(mfn, target, r_full)
    r_fast = xa_air_ra_allocate_fast(mfn, target)
    c_fast = xa_air_ra_check_result(mfn, target, r_fast)
    return [nth(0, c_full), nth(0, c_fast), al_len(xa_air_ra_mfn_vregs(mfn)), al_len(xa_air_ra_mfn_blks(mfn)), xa_air_ra_res_n_gc_slots(r_full), xa_air_ra_res_n_gc_slots(r_fast), xa_air_ra_res_raw_bytes(r_full), xa_air_ra_count_parcopy_movs(xa_air_ra_res_parcopies(r_full), 0), nth(1, c_full), nth(1, c_fast)]

# Executes a resolved sequential move list against a symbolic register/slot environment for parallel-copy testing.
def xa_air_ra_sim_parcopy_apply(movs, env):
    if (movs is None):
        return env
    else:
        m = head(movs)
        dst = nth(1, m)
        src = nth(2, m)
        val = (env.get(src) if (src in env) else src)
        return xa_air_ra_sim_parcopy_apply(tail(movs), map_put(env, dst, val))

# Populates distinct symbolic initial values for every location referenced by a parallel-copy test case.
def xa_air_ra_sim_init_env(copies, env):
    if (copies is None):
        return env
    else:
        p = head(copies)
        d = head(p)
        s = tail(p)
        e1 = (env if (d in env) else map_put(env, d, ("V_" + format_sexp(d))))
        e2 = (e1 if (s in e1) else map_put(e1, s, ("V_" + format_sexp(s))))
        return xa_air_ra_sim_init_env(tail(copies), e2)

# Checks that each parallel-copy destination ends up holding the exact initial symbolic value of its source.
def xa_air_ra_sim_verify_copies(copies, init_env, end_env):
    if (copies is None):
        return True
    else:
        p = head(copies)
        d = head(p)
        s = tail(p)
        want = init_env.get(s)
        got = end_env.get(d)
        if al_equal(want, got):
            return xa_air_ra_sim_verify_copies(tail(copies), init_env, end_env)
        else:
            return None

# Predicate asserting that a simulated parallel-copy move sequence contains no direct slot-to-slot moves.
def xa_air_ra_sim_no_mem2mem(movs):
    if (movs is None):
        return True
    elif (pairp(head(movs)) and al_eq(head(head(movs)), sym("mov")) and al_truthy(xa_air_ra_parcopy_slot_p(nth(1, head(movs)))) and al_truthy(xa_air_ra_parcopy_slot_p(nth(2, head(movs))))):
        return None
    else:
        return xa_air_ra_sim_no_mem2mem(tail(movs))

# End-to-end oracle testing `xa-air-ra-resolve-parcopy` for error-free, mem-to-mem-free semantic equivalence.
def xa_air_ra_sim_parcopy_check_p(copies, tmp_reg):
    movs = xa_air_ra_resolve_parcopy(copies, tmp_reg)
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        return None
    else:
        init_env = xa_air_ra_sim_init_env(copies, {})
        end_env = xa_air_ra_sim_parcopy_apply(movs, init_env)
        return (xa_air_ra_sim_verify_copies(copies, init_env, end_env) if al_truthy(xa_air_ra_sim_no_mem2mem(movs)) else None)

# Test helper retrieving the scrub-location list at a given `h.arena.exit` position from a scrub plan.
def xa_air_ra_find_scrub_entry(ae_pos, plan):
    if (plan is None):
        return None
    elif al_num_eq(nth(0, head(plan)), ae_pos):
        return nth(1, head(plan))
    else:
        return xa_air_ra_find_scrub_entry(ae_pos, tail(plan))

# Test helper checking whether an allocation's move list contains at least one move of a given kind.
def xa_air_ra_has_move_kind_p(moves, kind):
    if (moves is None):
        return None
    elif al_eq(nth(2, head(moves)), kind):
        return True
    else:
        return xa_air_ra_has_move_kind_p(tail(moves), kind)

# Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, and 100-block stress.
def xa_air_ra_bench_suite():
    tx64 = xa_air_ra_target_x64()
    ta64 = xa_air_ra_target_a64()
    pc1 = xa_air_ra_sim_parcopy_check_p([cons("rax", "rbx"), cons("rbx", "rax"), cons("rcx", "rax"), cons("rdx", "rdx")], "r11")
    pc2 = xa_air_ra_sim_parcopy_check_p([cons("x0", "x1"), cons("x1", "x2"), cons("x2", "x0"), cons([sym("gc-slot"), 0], [sym("gc-slot"), 1]), cons([sym("gc-slot"), 1], [sym("gc-slot"), 0])], "x16")
    pc3 = xa_air_ra_sim_parcopy_check_p([cons([sym("gc-slot"), 0], [sym("gc-slot"), 1]), cons([sym("gc-slot"), 1], [sym("gc-slot"), 0]), cons("xmm0", "xmm1"), cons("xmm1", "xmm0"), cons([sym("simd-slot"), 0], [sym("simd-slot"), 1]), cons([sym("simd-slot"), 1], [sym("simd-slot"), 0])], "r11")
    pc_a64_simd_fp_movs = xa_air_ra_resolve_parcopy([cons([sym("simd-slot"), 0], "d0"), cons("d0", "d1")], "x16")
    pc_a64_simd_fp_ok = (((al_equal(xa_air_ra_resolve_parcopy([cons([sym("simd-slot"), 0], "xmm0"), cons("xmm0", "xmm1")], "r11"), [[sym("mov"), [sym("simd-slot"), 0], "xmm0"], [sym("mov"), "xmm0", "xmm1"]]) if al_truthy(xa_air_ra_sim_parcopy_check_p([cons("d0", [sym("raw-slot"), 0]), cons([sym("raw-slot"), 0], [sym("raw-slot"), 1])], "x16")) else None) if al_truthy(xa_air_ra_sim_parcopy_check_p([cons([sym("simd-slot"), 0], "d0"), cons("d0", "d1"), cons("d1", "d0")], "x16")) else None) if al_equal(pc_a64_simd_fp_movs, [[sym("mov"), [sym("simd-slot"), 0], "d0"], [sym("mov"), "d0", "d1"]]) else None)
    pc_err_tmp = al_eq(head(xa_air_ra_resolve_parcopy([cons("rax", "r11")], "r11")), sym("err"))
    pc_err_dup = al_eq(head(xa_air_ra_resolve_parcopy([cons("rax", "rbx"), cons("rax", "rcx")], "r11")), sym("err"))
    air_src = "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))"
    air_fn = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_src))))
    mfn_x64 = xa_air_ra_from_air_fn(air_fn, tx64)
    mfn_a64 = xa_air_ra_from_air_fn(air_fn, ta64)
    b_air_x64 = xa_air_ra_bench_run(mfn_x64, tx64)
    b_air_a64 = xa_air_ra_bench_run(mfn_a64, ta64)
    avregs = xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "v_outer", "val"), xa_air_ra_mk_vreg(1, "v_a1", "val"), xa_air_ra_mk_vreg(2, "v_a2_cold", "val"), xa_air_ra_mk_vreg(3, "v_res2", "val"), xa_air_ra_mk_vreg(4, "v_res1", "val")])
    ab0 = xa_air_ra_mk_mblk(0, "entry", None, [0], [xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16), xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(0, sym("any"))], [xa_air_ra_mk_def(1, sym("any"))], None, 1), xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16), xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(1, sym("any"))], None, None, 0)], [2, 1], None)
    ab1 = xa_air_ra_mk_mblk(1, "inner_cold", True, None, [xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(1, sym("any"))], [xa_air_ra_mk_def(2, sym("any"))], None, 1), xa_air_ra_mk_minst("call", None, None, None, 3), xa_air_ra_mk_minst("h.car", [xa_air_ra_mk_use(2, sym("any"))], None, None, 0), xa_air_ra_mk_minst("jump", None, None, None, 0)], [2], None)
    ab2 = xa_air_ra_mk_mblk(2, "exits", None, None, [xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, sym("any"))], [xa_air_ra_mk_def(3, sym("any"))], None, 33), xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(3, sym("any"))], [xa_air_ra_mk_def(4, sym("any"))], None, 33), xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(4, sym("any"))], [xa_air_ra_mk_def(4, sym("any"))], None, 1), xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(4, sym("any"))], None, None, 0)], None, None)
    amfn = xa_air_ra_mk_mfn("nested_arena_cold", avregs, xa_air_list_to_vec([ab0, ab1, ab2]), True, None, None)
    ar_x64 = xa_air_ra_allocate(amfn, tx64)
    ac_x64 = xa_air_ra_check_result(amfn, tx64, ar_x64)
    ar_fast = xa_air_ra_allocate_fast(amfn, tx64)
    ac_fast = xa_air_ra_check_result(amfn, tx64, ar_fast)
    v2_loc = xa_air_ra_res_loc_map(ar_x64).get(2)
    v0_loc = xa_air_ra_res_loc_map(ar_x64).get(0)
    v1_loc = xa_air_ra_res_loc_map(ar_x64).get(1)
    ae0_scrubs = nth(1, nth(0, xa_air_ra_res_scrub_plan(ar_x64)))
    arena_nested_ok = ((((al_bool((not al_truthy(xa_air_ra_in_list_p(v0_loc, ae0_scrubs)))) and al_bool((not al_truthy(xa_air_ra_in_list_p(v1_loc, ae0_scrubs))))) if al_truthy(xa_air_ra_in_list_p(v2_loc, ae0_scrubs)) else None) if al_truthy(nth(0, ac_fast)) else None) if al_truthy(nth(0, ac_x64)) else None)
    air_catch = "(func catch_test ((x val) (n i64)) -> (val)\n                       (attrs (effects alloc trap) (caps))\n                       (block entry ((x val) (n i64))\n                         (h.catch.enter (blk hblk))\n                         (= (sh i64) (l.shl (i 1) n))\n                         (= y (call.clo x sh))\n                         (h.catch.exit)\n                         (ret y))\n                       (block hblk () (attrs handler)\n                         (= r (h.cons x x))\n                         (ret r)))"
    af_catch = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_catch))))
    mc_x64 = xa_air_ra_from_air_fn(af_catch, tx64)
    mc_a64 = xa_air_ra_from_air_fn(af_catch, ta64)
    rc_x64 = xa_air_ra_allocate(mc_x64, tx64)
    rc_a64 = xa_air_ra_allocate(mc_a64, ta64)
    rc_fast = xa_air_ra_allocate_fast(mc_x64, tx64)
    cc_x64 = xa_air_ra_check_result(mc_x64, tx64, rc_x64)
    cc_a64 = xa_air_ra_check_result(mc_a64, ta64, rc_a64)
    cc_fast = xa_air_ra_check_result(mc_x64, tx64, rc_fast)
    catch_ok = (((((((xa_air_ra_gc_slot_p(xa_air_ra_res_loc_map(rc_x64).get(0)) if al_num_eq(xa_list_len(xa_air_ra_res_saved_fpsave(rc_a64)), 8) else None) if al_num_eq(xa_list_len(xa_air_ra_res_saved_rawsave(rc_a64)), 3) else None) if al_num_eq(xa_list_len(xa_air_ra_res_saved_roots(rc_a64)), 4) else None) if al_truthy(xa_air_ra_res_counted_p(rc_x64)) else None) if al_truthy(nth(0, cc_fast)) else None) if al_truthy(nth(0, cc_a64)) else None) if al_truthy(nth(0, cc_x64)) else None)
    lvregs = xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "a", "val"), xa_air_ra_mk_vreg(1, "b", "i64"), xa_air_ra_mk_vreg(2, "c", "f64")])
    linsts = xa_air_list_to_vec([xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(0, sym("any"))], [xa_air_ra_mk_def(0, sym("any"))], None, 1), xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("any")), xa_air_ra_mk_use(2, sym("fp"))], None, None, 0)])
    raw_sp_mfn = xa_air_ra_mk_mfn("raw_across_sp", lvregs, xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", None, [0, 1, 2], linsts, None, None)]), True, None, None)
    rsp_x64 = xa_air_ra_allocate(raw_sp_mfn, tx64)
    rsp_a64 = xa_air_ra_allocate(raw_sp_mfn, ta64)
    raw_sp_ok = (((xa_air_ra_raw_slot_p(xa_air_ra_res_loc_map(rsp_x64).get(2)) if al_truthy(xa_air_ra_raw_slot_p(xa_air_ra_res_loc_map(rsp_x64).get(1))) else None) if al_truthy(nth(0, xa_air_ra_check_result(raw_sp_mfn, ta64, rsp_a64))) else None) if al_truthy(nth(0, xa_air_ra_check_result(raw_sp_mfn, tx64, rsp_x64))) else None)
    unr_mfn = xa_air_ra_mk_mfn("unreach", xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "v0", "val")]), xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", None, [0], [xa_air_ra_mk_minst("jump", None, None, None, 0)], [2], None), xa_air_ra_mk_mblk(1, "dead", None, None, [xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None), xa_air_ra_mk_mblk(2, "exit", None, None, [xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any"))], None, None, 0)], None, None)]), None, None, None)
    unr_ord = xa_air_ra_rpo_order(unr_mfn)
    rpo_ok = al_equal(unr_ord, [0, 2, 1])
    r_x64 = xa_air_ra_allocate(mfn_x64, tx64)
    bad_lm = map_put(xa_air_ra_res_loc_map(r_x64), 1, "rax")
    bad_res = [sym("ra-result"), sym("full"), "x86-64", bad_lm, xa_air_ra_res_loc_vec(r_x64), True, xa_air_ra_res_n_gc_slots(r_x64), xa_air_ra_res_saved_roots(r_x64), None, None, xa_air_ra_res_raw_bytes(r_x64), xa_air_ra_res_total_frame_bytes(r_x64), xa_air_ra_res_scrub_plan(r_x64), xa_air_ra_res_parcopies(r_x64), xa_air_ra_res_moves(r_x64), xa_air_ra_res_order(r_x64), xa_air_ra_res_ivinfo(r_x64)]
    neg_chk = xa_air_ra_check_result(mfn_x64, tx64, bad_res)
    air_alloca = "(func alloca_test ((n i64)) -> (i64)\n                        (attrs (effects sync) (caps))\n                        (block entry ((n i64))\n                          (= (b0 ptr) (l.alloca (i 24)))\n                          (= (b1 ptr) (l.alloca (i 8)))\n                          (= (a0 i64) (l.ptr.to.i64 b0))\n                          (l.icache.flush a0 n)\n                          (ret a0)))"
    af_alloca = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_alloca))))
    al_scan = xa_air_ra_scan_allocas(af_alloca)
    al_tot = head(al_scan)
    al_m = tail(al_scan)
    ma_x64 = xa_air_ra_from_air_fn(af_alloca, tx64)
    ma_a64 = xa_air_ra_from_air_fn(af_alloca, ta64)
    ba_x64 = xa_air_ra_bench_run(ma_x64, tx64)
    ba_a64 = xa_air_ra_bench_run(ma_a64, ta64)
    alloca_ok = ((((((((nth(1, ba_a64) if al_truthy(nth(0, ba_a64)) else None) if al_truthy(nth(1, ba_x64)) else None) if al_truthy(nth(0, ba_x64)) else None) if al_num_eq(al_m.get("b1"), 32) else None) if ("b1" in al_m) else None) if al_num_eq(al_m.get("b0"), 0) else None) if ("b0" in al_m) else None) if al_num_eq(al_tot, 48) else None)
    stress = xa_air_ra_gen_stress_mfn(100, 10)
    b_stress_x64 = xa_air_ra_bench_run(stress, tx64)
    b_stress_a64 = xa_air_ra_bench_run(stress, ta64)
    air_tcall = "(func tcall_fast ((x i64) (y i64) (cond b1)) -> (i64)\n                       (attrs (effects) (caps))\n                       (block entry ((x i64) (y i64) (cond b1))\n                         (br cond slow fast))\n                       (block slow ()\n                         (tailcall \"rt_slow\" x))\n                       (block fast ()\n                         (= (s i64) (l.add x y))\n                         (ret s)))"
    af_tc = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_tcall))))
    mtc_x64 = xa_air_ra_from_air_fn(af_tc, tx64)
    rtc_x64 = xa_air_ra_allocate(mtc_x64, tx64)
    ctc_x64 = xa_air_ra_check_result(mtc_x64, tx64, rtc_x64)
    tc_ord = xa_air_ra_res_order(rtc_x64)
    tc_ivs = xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(rtc_x64))
    tc_ok = ((al_equal(tc_ord, [0, 2, 1]) and (al_bool((xa_air_ra_ivinfo_calls(xa_air_ra_res_ivinfo(rtc_x64)) is None)) and al_bool((xa_air_ra_iv_crosses_call(nth(1, tc_ivs)) is None)))) if al_truthy(nth(0, ctc_x64)) else None)
    ng_vregs = xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "a", "i64"), xa_air_ra_mk_vreg(1, "b", "i64")])
    ng_insts = xa_air_list_to_vec([xa_air_ra_mk_minst("call.rt", [xa_air_ra_mk_use(0, [sym("fixed"), "rdi"])], [xa_air_ra_mk_def(0, [sym("fixed"), "rax"])], xa_air_ra_tgt_all_caller(tx64), 2), xa_air_ra_mk_minst("l.add", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("any"))], [xa_air_ra_mk_def(0, sym("any"))], None, 0), xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, [sym("fixed"), "rax"])], None, None, 0)])
    ng_mfn = xa_air_ra_mk_mfn("nogc_raw_root", ng_vregs, xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", None, [0, 1], ng_insts, None, None)]), None, None, None)
    rng_x64 = xa_air_ra_allocate(ng_mfn, tx64)
    cng_x64 = xa_air_ra_check_result(ng_mfn, tx64, rng_x64)
    loc_b = xa_air_ra_res_loc_map(rng_x64).get(1)
    bad_ng_res = [sym("ra-result"), sym("full"), "x86-64", xa_air_ra_res_loc_map(rng_x64), xa_air_ra_res_loc_vec(rng_x64), True, 1, [cons(0, loc_b)], None, None, 0, 16, None, None, None, xa_air_ra_res_order(rng_x64), xa_air_ra_res_ivinfo(rng_x64)]
    neg_raw_root = xa_air_ra_check_result(ng_mfn, tx64, bad_ng_res)
    raw_root_ok = (((((al_bool((nth(0, neg_raw_root) is None)) if al_truthy(xa_air_ra_in_list_p(loc_b, xa_air_ra_res_saved_roots(rng_x64))) else None) if al_truthy(xa_air_ra_tgt_is_root_p(tx64, loc_b)) else None) if stringp(loc_b) else None) if (not al_truthy(xa_air_ra_res_counted_p(rng_x64))) else None) if al_truthy(nth(0, cng_x64)) else None)
    liv_bm = xa_air_ra_liveness(mtc_x64, tc_ord, 0)
    liv_gen = xa_air_ra_liveness_general(mtc_x64, tc_ord, 0)
    liv_eq_ok = (al_equal(nth(0, liv_bm), nth(0, liv_gen)) and al_equal(nth(1, liv_bm), nth(1, liv_gen)))
    cs_mfn = xa_air_ra_mk_mfn("csp_neg", xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "x", "i64"), xa_air_ra_mk_vreg(1, "p", "ptr")]), xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", None, [0], xa_air_list_to_vec([xa_air_ra_mk_minst("l.alloc", None, [xa_air_ra_mk_def(1, sym("any"))], ["rax", "rcx"], 257), xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any"))], None, None, 0)]), None, None)]), True, None, None)
    cs_res = xa_air_ra_allocate(cs_mfn, tx64)
    cs_reg = xa_air_ra_res_loc_map(cs_res).get(0)
    cs_bad = [sym("ra-result"), sym("full"), "x86-64", xa_air_ra_res_loc_map(cs_res), xa_air_ra_res_loc_vec(cs_res), xa_air_ra_res_counted_p(cs_res), xa_air_ra_res_n_gc_slots(cs_res), xa_air_ra_res_saved_roots(cs_res), None, None, 0, xa_air_ra_res_total_frame_bytes(cs_res), xa_air_ra_res_scrub_plan(cs_res), xa_air_ra_res_parcopies(cs_res), xa_air_ra_res_moves(cs_res), xa_air_ra_res_order(cs_res), xa_air_ra_res_ivinfo(cs_res), [cons(2, [[cs_reg, [sym("raw-slot"), -5], sym("raw-int")]])]]
    bs_mfn = xa_air_ra_mk_mfn("csp_bare", xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "v", "val"), xa_air_ra_mk_vreg(1, "n", "i64"), xa_air_ra_mk_vreg(2, "p", "ptr")]), xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", None, [0, 1], xa_air_list_to_vec([xa_air_ra_mk_minst("l.alloc", None, [xa_air_ra_mk_def(2, sym("any"))], ["rax", "rcx"], 256), xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("any"))], None, None, 0)]), None, None)]), None, None, None)
    bs_res = xa_air_ra_allocate(bs_mfn, tx64)
    bs_bad = [sym("ra-result"), sym("full"), "x86-64", map_put(map_put(map_put({}, 0, [sym("raw-slot"), 0]), 1, "rbx"), 2, "rax"), [[sym("raw-slot"), 0], "rbx", "rax"], None, 0, ["rbx"], None, None, 16, 16, None, None, None, [0], xa_air_ra_build_intervals_core(bs_mfn, [0], [None], [None], True), None]
    csp_ok = (((((al_bool((nth(0, xa_air_ra_check_result(bs_mfn, tx64, bs_bad)) is None)) if al_truthy(xa_air_ra_res_counted_p(bs_res)) else None) if al_truthy(nth(0, xa_air_ra_check_result(bs_mfn, tx64, bs_res))) else None) if (nth(0, xa_air_ra_check_result(cs_mfn, tx64, cs_bad)) is None) else None) if stringp(cs_reg) else None) if al_truthy(nth(0, xa_air_ra_check_result(cs_mfn, tx64, cs_res))) else None)
    clob_seq_mfn = xa_air_ra_mk_mfn("partial_then_all_clob", xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "v", "val"), xa_air_ra_mk_vreg(1, "f", "f64"), xa_air_ra_mk_vreg(2, "p", "ptr")]), xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", None, [0, 1], xa_air_list_to_vec([xa_air_ra_mk_minst("l.alloc", None, [xa_air_ra_mk_def(2, sym("any"))], ["rax", "rcx"], 257), xa_air_ra_mk_minst("l.store.wb", [xa_air_ra_mk_use(2, sym("any"))], None, xa_air_ra_tgt_all_caller(tx64), 0), xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("fp"))], None, None, 0)]), None, None)]), True, None, None)
    clob_seq_res = xa_air_ra_allocate(clob_seq_mfn, tx64)
    clob_seq_lm = xa_air_ra_res_loc_map(clob_seq_res)
    clob_seq_ok = ((xa_air_ra_raw_slot_p(clob_seq_lm.get(1)) if (not (stringp(clob_seq_lm.get(0)) and al_truthy(xa_air_ra_tgt_is_scratch_p(tx64, clob_seq_lm.get(0))))) else None) if al_truthy(nth(0, xa_air_ra_check_result(clob_seq_mfn, tx64, clob_seq_res))) else None)
    return [((((((((((((((((((((((((nth(1, b_stress_a64) if al_truthy(nth(0, b_stress_a64)) else None) if al_truthy(nth(1, b_stress_x64)) else None) if al_truthy(nth(0, b_stress_x64)) else None) if (nth(0, neg_chk) is None) else None) if al_truthy(clob_seq_ok) else None) if al_truthy(csp_ok) else None) if al_truthy(liv_eq_ok) else None) if al_truthy(raw_root_ok) else None) if al_truthy(tc_ok) else None) if al_truthy(alloca_ok) else None) if al_truthy(rpo_ok) else None) if al_truthy(raw_sp_ok) else None) if al_truthy(catch_ok) else None) if al_truthy(arena_nested_ok) else None) if al_truthy(nth(1, b_air_a64)) else None) if al_truthy(nth(0, b_air_a64)) else None) if al_truthy(nth(1, b_air_x64)) else None) if al_truthy(nth(0, b_air_x64)) else None) if al_truthy(pc_err_dup) else None) if al_truthy(pc_err_tmp) else None) if al_truthy(pc_a64_simd_fp_ok) else None) if al_truthy(pc3) else None) if al_truthy(pc2) else None) if al_truthy(pc1) else None), [sym("parcopy"), pc1, pc2, pc3, pc_a64_simd_fp_ok, pc_err_tmp, pc_err_dup], [sym("air-x64"), nth(0, b_air_x64), nth(1, b_air_x64), nth(4, b_air_x64)], [sym("air-a64"), nth(0, b_air_a64), nth(1, b_air_a64), nth(4, b_air_a64)], [sym("nested-arena"), arena_nested_ok], [sym("catch"), catch_ok], [sym("raw-sp"), raw_sp_ok], [sym("rpo"), rpo_ok], [sym("alloca"), alloca_ok], [sym("tailcall-rpo"), tc_ok], [sym("raw-root"), raw_root_ok], [sym("liv-bm-eq"), liv_eq_ok], [sym("neg-caught"), al_bool((nth(0, neg_chk) is None))], [sym("stress-x64"), b_stress_x64], [sym("stress-a64"), b_stress_a64]]

