# [Alien pure view (python) | 771 fns, 0 structs | 0 effectful]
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
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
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

# Merge loop of xa-air-ra-iset-union-diff: `x` the remaining set to keep, `a` the remaining set to filter by the
# sorted set `b`, `out` the reversed result.
def xa_air_ra_iset_ud_loop(x: XaAirRaIset, a: XaAirRaIset, b: XaAirRaIset, out: XaAirRaIset) -> XaAirRaIset:
    if (a is None):
        return xa_rev_prepend(out, x)
    else:
        v = head(a)
        if (pairp(b) and (head(b) < v)):
            return xa_air_ra_iset_ud_loop(x, a, tail(b), out)
        elif (pairp(b) and al_num_eq(head(b), v)):
            return xa_air_ra_iset_ud_loop(x, tail(a), tail(b), out)
        elif (pairp(x) and (head(x) < v)):
            return xa_air_ra_iset_ud_loop(tail(x), a, b, cons(head(x), out))
        elif (pairp(x) and al_num_eq(head(x), v)):
            return xa_air_ra_iset_ud_loop(tail(x), tail(a), b, cons(v, out))
        else:
            return xa_air_ra_iset_ud_loop(x, tail(a), b, cons(v, out))

# Computes `x U (a \ b)` on sorted deduplicated integer sets in one merge pass (the liveness transfer function
# without the intermediate difference list).
def xa_air_ra_iset_union_diff(x: XaAirRaIset, a: XaAirRaIset, b: XaAirRaIset) -> XaAirRaIset:
    if (a is None):
        return x
    elif (b is None):
        return xa_air_ra_iset_union(x, a)
    elif (x is None):
        return xa_air_ra_iset_diff(a, b)
    else:
        return xa_air_ra_iset_ud_loop(x, a, b, None)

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

# Extracts set bit indices from a bitmask into an ascending integer list, skipping 8 zero bits at a time.
def xa_air_ra_bm_to_list_loop(m: int, v: int, acc: XaAirRaIset) -> XaAirRaIset:
    if al_num_eq(m, 0):
        return reverse(acc)
    elif al_num_eq((m & 255), 0):
        return xa_air_ra_bm_to_list_loop((m >> 8), al_wrap((v + 8)), acc)
    elif al_num_eq((m & 15), 0):
        return xa_air_ra_bm_to_list_loop((m >> 4), al_wrap((v + 4)), acc)
    else:
        return xa_air_ra_bm_to_list_loop((m >> 1), al_wrap((v + 1)), (cons(v, acc) if (not al_num_eq((m & 1), 0)) else acc))

# Conses the set bit indices of bitmask `m`, biased by the current bit offset `v`, onto `acc` and returns it
# unreversed (descending order), for callers that already hold a reversed accumulator.
def xa_air_ra_bm_to_list_rev(m: int, v: int, acc: XaAirRaIset) -> XaAirRaIset:
    if al_num_eq(m, 0):
        return acc
    elif al_num_eq((m & 255), 0):
        return xa_air_ra_bm_to_list_rev((m >> 8), al_wrap((v + 8)), acc)
    elif al_num_eq((m & 15), 0):
        return xa_air_ra_bm_to_list_rev((m >> 4), al_wrap((v + 4)), acc)
    else:
        return xa_air_ra_bm_to_list_rev((m >> 1), al_wrap((v + 1)), (cons(v, acc) if (not al_num_eq((m & 1), 0)) else acc))

# Converts a 60-bit liveness bitmask back into the canonical sorted integer-set list.
def xa_air_ra_bm_to_list(m) -> XaAirRaIset:
    if ((m is None) or al_num_eq(m, 0)):
        return None
    else:
        return xa_air_ra_bm_to_list_loop(m, 0, None)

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

# Collects an ascending run (no element less than its predecessor) from `xs` after `prev`, reversed in `acc`;
# returns `(reversed-run . rest)`.
def xa_air_ra_nat_asc[A](xs: list[A], lt: XaAirRaCmp[A], prev, acc: list[A]) -> tuple[Any, Any]:
    if ((xs is None) or al_truthy(lt(head(xs), prev))):
        return cons(acc, xs)
    else:
        return xa_air_ra_nat_asc(tail(xs), lt, head(xs), cons(head(xs), acc))

# Collects a strictly descending run from `xs` after `prev` (accumulating it in ascending order); returns
# `(ascending-run . rest)`.
def xa_air_ra_nat_desc[A](xs: list[A], lt: XaAirRaCmp[A], prev, acc: list[A]) -> tuple[Any, Any]:
    if (pairp(xs) and al_truthy(lt(head(xs), prev))):
        return xa_air_ra_nat_desc(tail(xs), lt, head(xs), cons(head(xs), acc))
    else:
        return cons(acc, xs)

# Splits `xs` into its maximal natural runs, each ascending (strictly descending runs are reversed, so equal elements
# keep their order), returned in order: nearly sorted input (intervals by start, mostly ascending vreg lists) yields a
# few long runs instead of one singleton run per element.
def xa_air_ra_nat_runs[A](xs: list[A], lt: XaAirRaCmp[A], acc: list[list[A]]) -> list[list[A]]:
    if (xs is None):
        return reverse(acc)
    elif (pairp(tail(xs)) and al_truthy(lt(head(tail(xs)), head(xs)))):
        r = xa_air_ra_nat_desc(tail(xs), lt, head(xs), [head(xs)])
        return xa_air_ra_nat_runs(tail(r), lt, cons(head(r), acc))
    else:
        r = xa_air_ra_nat_asc(tail(xs), lt, head(xs), [head(xs)])
        return xa_air_ra_nat_runs(tail(r), lt, cons(reverse(head(r)), acc))

# Collects an ascending run of pairs by integer `car` from `xs` after car `prev`, reversed in `acc`;
# returns `(reversed-run . rest)`.
def xa_air_ra_csort_asc(xs, prev, acc):
    if ((xs is None) or (head(head(xs)) < prev)):
        return cons(acc, xs)
    else:
        return xa_air_ra_csort_asc(tail(xs), head(head(xs)), cons(head(xs), acc))

# Collects a strictly descending run of pairs by integer `car` (accumulated ascending); returns `(run . rest)`.
def xa_air_ra_csort_desc(xs, prev, acc):
    if (pairp(xs) and (head(head(xs)) < prev)):
        return xa_air_ra_csort_desc(tail(xs), head(head(xs)), cons(head(xs), acc))
    else:
        return cons(acc, xs)

# Natural runs of a pair list by integer `car`, each ascending, in order.
def xa_air_ra_csort_runs(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(tail(xs)) and (head(head(tail(xs))) < head(head(xs)))):
        r = xa_air_ra_csort_desc(tail(xs), head(head(xs)), [head(xs)])
        return xa_air_ra_csort_runs(tail(r), cons(head(r), acc))
    else:
        r = xa_air_ra_csort_asc(tail(xs), head(head(xs)), [head(xs)])
        return xa_air_ra_csort_runs(tail(r), cons(reverse(head(r)), acc))

# Stable merge of two pair lists ascending by integer `car` (ties keep `a` first).
def xa_air_ra_csort_merge(a, b, acc):
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif (head(head(b)) < head(head(a))):
        return xa_air_ra_csort_merge(a, tail(b), cons(head(b), acc))
    else:
        return xa_air_ra_csort_merge(tail(a), b, cons(head(a), acc))

# One pairwise merge pass over the runs.
def xa_air_ra_csort_pass(runs, acc):
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_air_ra_csort_pass(tail(tail(runs)), cons(xa_air_ra_csort_merge(head(runs), head(tail(runs)), None), acc))

# Merges the runs until one remains.
def xa_air_ra_csort_outer(runs):
    if (tail(runs) is None):
        return head(runs)
    else:
        return xa_air_ra_csort_outer(xa_air_ra_csort_pass(runs, None))

# Stable natural merge sort of pairs by integer `car`, specialized (no comparator call) for the interval walk's
# vid-keyed hint events.
def xa_air_ra_sort_car(xs):
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xa_air_ra_csort_outer(xa_air_ra_csort_runs(xs, None))

# Drops the leading events of `vid`.
def xa_air_ra_ev_drop_eq(evs, vid):
    if (pairp(evs) and al_num_eq(head(head(evs)), vid)):
        return xa_air_ra_ev_drop_eq(tail(evs), vid)
    else:
        return evs

# Value of the first leading event of `vid`, or nil.
def xa_air_ra_ev_first(evs, vid):
    if (pairp(evs) and al_num_eq(head(head(evs)), vid)):
        return tail(head(evs))
    else:
        return None

# Folds the leading tied-hint events of `vid` in program order: `(vid . src)` (a tied def) sets the hint, `(vid src)`
# (a pure copy) sets it only while unset.
def xa_air_ra_ev_tied(evs, vid, acc):
    if (pairp(evs) and al_num_eq(head(head(evs)), vid)):
        x = tail(head(evs))
        return xa_air_ra_ev_tied(tail(evs), vid, ((head(x) if (acc is None) else acc) if pairp(x) else x))
    else:
        return acc

# Folds the leading partner events of `vid` in program order into a list of distinct partners (newest first).
def xa_air_ra_ev_uniq(evs, vid, acc):
    if (pairp(evs) and al_num_eq(head(head(evs)), vid)):
        return xa_air_ra_ev_uniq(tail(evs), vid, xa_air_ra_add_unique(tail(head(evs)), acc))
    else:
        return acc

# Stable, polymorphic tail-recursive natural merge sort parameterized by a checked comparator (adjacent natural runs
# merge pairwise until one remains).
def xa_air_ra_sort_by[A](xs: list[A], lt: XaAirRaCmp[A]) -> list[A]:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xa_air_ra_msort_outer_by(xa_air_ra_nat_runs(xs, lt, None), lt)

# Merge intervals by (start, vreg ID), keeping the left run first on exact ties. This is the hot merge
# path; avoid dispatching a comparator closure for each pair of interval heads.
# local
def xa_air_ra_ivsort_merge(a: list[Any], b: list[Any], acc: list[Any]) -> list[Any]:
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    else:
        av = head(a)
        bv = head(b)
        ap = av[2]
        bp = bv[2]
        if ((bp < ap) or (al_num_eq(bp, ap) and (bv[0] < av[0]))):
            return xa_air_ra_ivsort_merge(a, tail(b), cons(bv, acc))
        else:
            return xa_air_ra_ivsort_merge(tail(a), b, cons(av, acc))

# Collects an ascending run of intervals (none ordered before its predecessor by (start, vreg ID), the order of
# xa-air-ra-cmp-iv-start-lt) from `xs` after `prev`, reversed in `acc`; returns `(reversed-run . rest)`.
# local
def xa_air_ra_ivsort_asc(xs, prev, sp: int, acc):
    if (xs is None):
        return cons(acc, xs)
    else:
        x = head(xs)
        sx = x[2]
        if ((sx < sp) or (al_num_eq(sx, sp) and (x[0] < prev[0]))):
            return cons(acc, xs)
        else:
            return xa_air_ra_ivsort_asc(tail(xs), x, sx, cons(x, acc))

# Collects a strictly descending run of intervals by (start, vreg ID) (accumulated ascending); returns `(run . rest)`.
# local
def xa_air_ra_ivsort_desc(xs, prev, sp: int, acc):
    if (xs is None):
        return cons(acc, xs)
    else:
        x = head(xs)
        sx = x[2]
        if ((sx < sp) or (al_num_eq(sx, sp) and (x[0] < prev[0]))):
            return xa_air_ra_ivsort_desc(tail(xs), x, sx, cons(x, acc))
        else:
            return cons(acc, xs)

# Natural ascending runs of an interval list by (start, vreg ID), in order: xa-air-ra-nat-runs specialized to the
# interval order so the hot interval sort makes no comparator call per element.
def xa_air_ra_ivsort_runs(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        x0 = head(xs)
        rest = tail(xs)
        s0 = x0[2]
        if (pairp(rest) and
            al_truthy((
                lambda x1:
                    (
                        lambda s1:
                            (al_bool((s1 < s0)) or (al_bool(al_num_eq(s1, s0)) and al_bool((x1[0] < x0[0]))))
                    )(x1[2])
            )(head(rest)))):
            r = xa_air_ra_ivsort_desc(rest, x0, s0, [x0])
            return xa_air_ra_ivsort_runs(tail(r), cons(head(r), acc))
        else:
            r = xa_air_ra_ivsort_asc(rest, x0, s0, [x0])
            return xa_air_ra_ivsort_runs(tail(r), cons(reverse(head(r)), acc))

# Merges adjacent pairs of sorted runs for one bottom-up merge-sort level.
def xa_air_ra_msort_pass(runs: list[Any], cmp_kind, acc: list[Any]) -> list[Any]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        a = head(runs)
        tail_2 = tail(runs)
        b = head(tail_2)
        ab = (
            xa_air_ra_ivsort_merge(a, b, None)
            if al_eq(cmp_kind, sym("iv-start"))
            else xa_air_ra_msort_merge(a, b, cmp_kind, None)
        )
        return xa_air_ra_msort_pass(tail(tail_2), cmp_kind, cons(ab, acc))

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
        return xa_air_ra_msort_outer(xa_air_ra_ivsort_runs(xs, None), cmp_kind)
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

# Collects an ascending (non-decreasing) integer run from `xs` after `prev`, reversed in `acc`; returns
# `(reversed-run . rest)`.
def xa_air_ra_isort_asc(xs, prev, acc):
    if ((xs is None) or (head(xs) < prev)):
        return cons(acc, xs)
    else:
        return xa_air_ra_isort_asc(tail(xs), head(xs), cons(head(xs), acc))

# Collects a strictly descending integer run (accumulated ascending); returns `(run . rest)`.
def xa_air_ra_isort_desc(xs, prev, acc):
    if (pairp(xs) and (head(xs) < prev)):
        return xa_air_ra_isort_desc(tail(xs), head(xs), cons(head(xs), acc))
    else:
        return cons(acc, xs)

# Natural ascending runs of an integer list, in order.
def xa_air_ra_isort_runs(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(tail(xs)) and (head(tail(xs)) < head(xs))):
        r = xa_air_ra_isort_desc(tail(xs), head(xs), [head(xs)])
        return xa_air_ra_isort_runs(tail(r), cons(head(r), acc))
    else:
        r = xa_air_ra_isort_asc(tail(xs), head(xs), [head(xs)])
        return xa_air_ra_isort_runs(tail(r), cons(reverse(head(r)), acc))

# Merge of two ascending integer lists.
def xa_air_ra_isort_merge(a, b, acc):
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif (head(b) < head(a)):
        return xa_air_ra_isort_merge(a, tail(b), cons(head(b), acc))
    else:
        return xa_air_ra_isort_merge(tail(a), b, cons(head(a), acc))

# One pairwise merge pass over integer runs.
def xa_air_ra_isort_pass(runs, acc):
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_air_ra_isort_pass(tail(tail(runs)), cons(xa_air_ra_isort_merge(head(runs), head(tail(runs)), None), acc))

# Merges integer runs until one remains.
def xa_air_ra_isort_outer(runs):
    if (tail(runs) is None):
        return head(runs)
    else:
        return xa_air_ra_isort_outer(xa_air_ra_isort_pass(runs, None))

# Ascending natural merge sort of an integer list, specialized (no comparator call) for vreg sets.
def xa_air_ra_isort(xs):
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xa_air_ra_isort_outer(xa_air_ra_isort_runs(xs, None))

# Canonicalizes an arbitrary integer list into a sorted, deduplicated integer set.
def xa_air_ra_iset_from_list(xs: XaAirRaIset) -> XaAirRaIset:
    if (xs is None):
        return None
    else:
        return xa_air_ra_dedup_sorted_int_loop(xa_air_ra_isort(xs), 0, None, None)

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

# Constructs a target register descriptor with pre-indexed class maps and combined unprotected pools, plus the
# register numbering the linear scan works in (slots 23..27: index -> name vector, name -> index map, caller-saved
# mask, and the nine candidate pools as index lists with their masks, see xa-air-ra-lx-cand-code).
def xa_air_ra_mk_target(name: str, root: XaAirRaRegList, rawsave: XaAirRaRegList, scratch: XaAirRaRegList, fp: XaAirRaRegList, fpsave: XaAirRaRegList, pinned: XaAirRaRegList, reserved: XaAirRaRegList, stack_align: int, args: XaAirRaRegList, rets: XaAirRaRegList) -> list[Any]:
    names = xa_append_fast(root, xa_append_fast(rawsave, xa_append_fast(scratch, xa_append_fast(fp, fpsave))))
    _lim = (
        raise_err(("air-ra: more than 60 allocatable registers on " + name))
        if (xa_list_len(names) > 60)
        else None
    )
    idx_m = xa_air_ra_map_from_list(names)
    pools = [
        root,
        xa_append_fast(scratch, root),
        rawsave,
        xa_append_fast(rawsave, root),
        xa_append_fast(scratch, rawsave),
        xa_append_fast(xa_append_fast(scratch, rawsave), root),
        fpsave,
        xa_append_fast(fp, fpsave),
        fp
    ]
    ipools = xa_air_ra_tgt_idx_pools(pools, idx_m, None)
    return [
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

# Register indices of every name list in `pools`, in order (names outside the numbering are dropped).
def xa_air_ra_tgt_idx_pools(pools, idx_m, acc):
    if (pools is None):
        return reverse(acc)
    else:
        return xa_air_ra_tgt_idx_pools(tail(pools), idx_m, cons(xa_air_ra_tgt_idx_list(head(pools), idx_m, None), acc))

# Register indices of a name list, in order.
def xa_air_ra_tgt_idx_list(regs, idx_m, acc):
    if (regs is None):
        return reverse(acc)
    else:
        i = idx_m.get(head(regs))
        return xa_air_ra_tgt_idx_list(tail(regs), idx_m, (acc if (i is None) else cons(i, acc)))

# Fixnum register mask of a name list.
def xa_air_ra_tgt_idx_mask(regs, idx_m, acc):
    if (regs is None):
        return acc
    else:
        i = idx_m.get(head(regs))
        return xa_air_ra_tgt_idx_mask(tail(regs), idx_m, (acc if (i is None) else (acc | al_wrap((1 << (i & 63))))))

# Fixnum masks of index lists.
def xa_air_ra_tgt_pool_masks(ipools, acc):
    if (ipools is None):
        return reverse(acc)
    else:
        return xa_air_ra_tgt_pool_masks(tail(ipools), cons(xa_air_ra_idx_list_mask(head(ipools), 0), acc))

# Fixnum mask of a register index list.
def xa_air_ra_idx_list_mask(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_air_ra_idx_list_mask(tail(xs), (acc | al_wrap((1 << (head(xs) & 63)))))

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

# Accessor for the allocatable register names by linear-scan register index (root, rawsave, scratch, fp, fpsave).
def xa_air_ra_tgt_reg_names(tgt: list[Any]) -> list[Any]:
    return tgt[23]

# Accessor for the register name -> linear-scan index map.
def xa_air_ra_tgt_reg_idx_map(tgt: list[Any]):
    return tgt[24]

# Accessor for the fixnum mask of the caller-saved registers (scratch and fp) a call or default safepoint clobbers.
def xa_air_ra_tgt_caller_mask(tgt: list[Any]) -> int:
    return tgt[25]

# Accessor for the nine candidate pools as register index lists (see xa-air-ra-lx-cand-code for the numbering).
def xa_air_ra_tgt_idx_pools_vec(tgt: list[Any]) -> list[Any]:
    return tgt[26]

# Accessor for the fixnum masks of the nine candidate pools.
def xa_air_ra_tgt_pool_mask_vec(tgt: list[Any]) -> list[Any]:
    return tgt[27]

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
    return xa_air_ra_mk_target("x86-64", ["rbx", "r14", "r15"], None, ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], [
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
    ], None, ["r12", "r13", "rbp", "rsp"], ["r11"], 8, ["rdi", "rsi", "rdx", "rcx", "r8", "r9"], ["rax", "rdx", "rcx", "r8"])

# Defines the x86-64 r15-pinned-TC descriptor (x86-64 Android: root `rbx/r14`, pinned `r12/r13/r15/rbp/rsp`).
def xa_air_ra_target_x64_r15():
    return xa_air_ra_mk_target("x86-64", ["rbx", "r14"], None, ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], [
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
    ], None, ["r12", "r13", "r15", "rbp", "rsp"], ["r11"], 8, ["rdi", "rsi", "rdx", "rcx", "r8", "r9"], ["rax", "rdx", "rcx", "r8"])

# Defines the Windows x64 descriptor (root `rbx/r14`, pinned `r12/r13/r15/rbp/rsp`, volatile FP `xmm0..xmm5` only).
def xa_air_ra_target_win64():
    return xa_air_ra_mk_target("x86-64", ["rbx", "r14"], None, ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5"], None, ["r12", "r13", "r15", "rbp", "rsp"], ["r11"], 8, ["rdi", "rsi", "rdx", "rcx", "r8", "r9"], ["rax", "rdx", "rcx", "r8"])

# Select the appropriate x86-64 RA target descriptor for a canonical target descriptor (or nil for default Linux).
def xa_air_ra_target_for_x64_td(td):
    if ((not (td is None)) and al_truthy(xa_tgt_win64_abi_p(td))):
        return xa_air_ra_target_win64()
    elif ((not (td is None)) and al_truthy(xa_tgt_tc_r15_p(td))):
        return xa_air_ra_target_x64_r15()
    else:
        return xa_air_ra_target_x64()

# Defines the AArch64 target register descriptor (root `x19..x22`, rawsave `x23..x25`, fpsave `d8..d15`, reserved `x16/x17`).
def xa_air_ra_target_a64():
    return xa_air_ra_mk_target("aarch64", ["x19", "x20", "x21", "x22"], ["x23", "x24", "x25"], [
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
    ], [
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
    ], ["d8", "d9", "d10", "d11", "d12", "d13", "d14", "d15"], ["x26", "x27", "x28", "x29", "x30", "sp", "x18"], ["x16", "x17"], 16, ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"], ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"])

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
    return [
        bid,
        name,
        cold_p,
        params,
        xa_air_ra_to_vec(minsts),
        succs,
        edge_copies,
        al_bool((not (handler_p is None)))
    ]

# Constructs a MIR basic block with an explicit catch-handler flag and optional `h.catch.enter` target list
# `((inst-idx . handler-bid) ...)` so arena-CFG analysis snapshots each handler's entry stack at `h.catch.enter`.
# Every successor of a block built here is a normal successor; one with abnormal catch edges uses
# xa-air-ra-mk-mblk-hca.
def xa_air_ra_mk_mblk_hc(bid, name, cold_p, handler_p, params, minsts, succs, edge_copies, catch_enters):
    if pairp(catch_enters):
        return [
            bid,
            name,
            cold_p,
            params,
            xa_air_ra_to_vec(minsts),
            succs,
            edge_copies,
            al_bool((not (handler_p is None))),
            catch_enters
        ]
    else:
        return [
            bid,
            name,
            cold_p,
            params,
            xa_air_ra_to_vec(minsts),
            succs,
            edge_copies,
            al_bool((not (handler_p is None)))
        ]

# Constructs a MIR basic block whose normal successors `norm-succs` (ascending, a subset of `succs`) are given
# explicitly, for hand-built fixtures: `succs` minus `norm-succs` are abnormal catch edges, and slot 9 keeps the
# normal successors only when some successor is reached solely by such an edge.
def xa_air_ra_mk_mblk_hn(bid, name, cold_p, handler_p, params, minsts, succs, norm_succs, edge_copies, catch_enters):
    if (not (al_eq(norm_succs, succs) or al_truthy(xa_air_ra_iset_eq_p(norm_succs, succs)))):
        return xa_air_ra_mk_mblk_hca(bid, name, cold_p, handler_p, params, minsts, succs, edge_copies, catch_enters, norm_succs)
    else:
        return xa_air_ra_mk_mblk_hc(bid, name, cold_p, handler_p, params, minsts, succs, edge_copies, catch_enters)

# Constructs a MIR basic block carrying both `catch-enters` and the exact normal successor list `norm-succs`
# (excluding abnormal catch-unwind edges) whenever abnormal edges are present on the block.
def xa_air_ra_mk_mblk_hca(bid, name, cold_p, handler_p, params, minsts, succs, edge_copies, catch_enters, norm_succs):
    return [
        bid,
        name,
        cold_p,
        params,
        xa_air_ra_to_vec(minsts),
        succs,
        edge_copies,
        al_bool((not (handler_p is None))),
        catch_enters,
        norm_succs
    ]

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

# Returns the ascending `((inst-idx . handler-bid) ...)` list of `h.catch.enter` targets in `b`, or nil.
def xa_air_ra_mblk_catch_enters(b):
    if (al_len(b) > 8):
        return b[8]
    else:
        return None

# Returns true when the block carries an explicit normal-successor list (slot 9) separate from abnormal catch edges.
def xa_air_ra_mblk_has_norm_succs_p(b):
    return al_bool((al_len(b) > 9))

# Returns the block's normal CFG successor IDs (excluding abnormal catch-unwind edges when slot 9 is populated).
def xa_air_ra_mblk_norm_succs(b):
    if (al_len(b) > 9):
        return b[9]
    else:
        return b[5]

# mfn: (vec 'ra-mfn name vregs blks has-safepoint has-catch attrs)
# Constructs a MIR function record with vreg and block vectors plus safepoint/catch summary flags.
def xa_air_ra_mk_mfn(name, vregs, blks, has_safepoint, has_catch, attrs):
    return [
        sym("ra-mfn"),
        name,
        xa_air_ra_to_vec(vregs),
        xa_air_ra_to_vec(blks),
        has_safepoint,
        has_catch,
        attrs
    ]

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
    nr = xa_air_ra_norm_rep(rep)
    if al_equal(nr, "val"):
        return sym("val")
    elif al_equal(nr, "f64"):
        return sym("fp")
    elif al_equal(nr, "simd"):
        return sym("simd")
    else:
        return sym("raw-int")

# Vreg id of AIR variable `nm` in a name table: a name -> id map, or a function value table whose `(vid ty ...)` entries
# carry the bridge ids (see `xa-air-ra-bridge-vregs-v`); nil when absent.
def xa_air_ra_vmap_get(vmap, nm):
    v = vmap.get(nm)
    if pairp(v):
        return head(v)
    else:
        return v

# Representation of vreg `vid` in a rep table: a vector indexed by vreg id, or a vid -> rep map; nil when absent.
def xa_air_ra_vrep_get(vrep, vid):
    if vecp(vrep):
        if (numberp(vid) and (vid >= 0) and (vid < al_len(vrep))):
            return al_vec_ref(vrep, vid)
        else:
            return None
    else:
        return vrep.get(vid)

# Bridge vregs for the ordered variables `vars` with no map insert per variable: `(list vmap vrep vregs)` with the same
# ids as `xa-air-ra-bridge-vregs-loop`, where vrep is the rep vector indexed by vreg id and vmap is `valtbl` itself
# when its entries already carry every variable's position as their id (a freshly rebuilt table holding exactly the
# variables), else a name -> id map. Read both through `xa-air-ra-vmap-get` and `xa-air-ra-vrep-get`.
def xa_air_ra_bridge_vregs_v(vars, valtbl):
    r = xa_air_ra_bridge_vregs_scan(vars, valtbl, 0, True, None, None)
    return [
        (
            valtbl
            if (al_truthy(r[0]) and (not (valtbl is None)) and al_num_eq(al_len(valtbl), r[1]))
            else xa_air_ra_bridge_vmap_loop(vars, 0, {})
        ),
        xa_air_list_to_vec(reverse(r[2])),
        xa_air_list_to_vec(reverse(r[3]))
    ]

# One pass of `xa-air-ra-bridge-vregs-v`: `(vec ok n reps-rev vregs-rev)`, `ok` while each variable's value-table
# entry holds its own position as the id.
def xa_air_ra_bridge_vregs_scan(vars, valtbl, vid, ok, reps, acc):
    if (vars is None):
        return [ok, vid, reps, acc]
    else:
        nm = head(vars)
        ent = (None if (valtbl is None) else valtbl.get(nm))
        ty = nth(1, ent)
        rep = xa_air_ra_norm_rep(("val" if (ty is None) else ty))
        return xa_air_ra_bridge_vregs_scan(tail(vars), valtbl, al_wrap((vid + 1)), ((pairp(ent) and al_eq(head(ent), vid)) if al_truthy(ok) else None), cons(rep, reps), cons([vid, nm, rep], acc))

# Name -> vreg id map of the ordered variables `vars` (a later duplicate name keeps the later id).
def xa_air_ra_bridge_vmap_loop(vars, vid, vmap):
    if (vars is None):
        return vmap
    else:
        return xa_air_ra_bridge_vmap_loop(tail(vars), al_wrap((vid + 1)), map_put(vmap, head(vars), vid))

# AIR -> Mock-MIR Bridge (xa-air-ra-from-air-fn)
# Assigns dense sequential vreg IDs to ordered AIR variables and builds name-to-vid and vid-to-rep maps.
def xa_air_ra_bridge_vregs_loop(vars, valtbl, vid, vmap, vrep_m, acc):
    if (vars is None):
        return [vmap, vrep_m, xa_air_list_to_vec(reverse(acc))]
    else:
        nm = head(vars)
        ty = nth(1, (None if (valtbl is None) else valtbl.get(nm)))
        rep = xa_air_ra_norm_rep(("val" if (ty is None) else ty))
        return xa_air_ra_bridge_vregs_loop(tail(vars), valtbl, al_wrap((vid + 1)), map_put(vmap, nm, vid), map_put(vrep_m, vid, rep), cons([vid, nm, rep], acc))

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
        vid = xa_air_ra_vmap_get(vmap, nm)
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
    return (
        al_equal(opstr, "h.cons") or
        (
            al_equal(opstr, "h.vec.new") or
            (
                al_equal(opstr, "h.vec.set") or
                (
                    al_equal(opstr, "h.vec.set.reuse") or
                    (
                        al_equal(opstr, "h.map.put") or
                        (
                            al_equal(opstr, "h.map.put.reuse") or
                            (
                                al_equal(opstr, "h.rev.reuse") or
                                (
                                    al_equal(opstr, "h.str.cat") or
                                    (
                                        al_equal(opstr, "h.struct.new") or
                                        (
                                            al_equal(opstr, "h.clo.new") or
                                            (
                                                al_equal(opstr, "h.f64.box") or
                                                (
                                                    al_equal(opstr, "h.add") or
                                                    (
                                                        al_equal(opstr, "h.sub") or
                                                        (
                                                            al_equal(opstr, "h.mul") or
                                                            (
                                                                al_equal(opstr, "h.div") or
                                                                (
                                                                    al_equal(opstr, "h.mod") or
                                                                    (
                                                                        al_equal(opstr, "h.equal") or
                                                                        (
                                                                            al_equal(opstr, "l.alloc") or
                                                                            (
                                                                                al_equal(opstr, "l.alloc.fill") or
                                                                                (
                                                                                    al_equal(opstr, "h.car") or
                                                                                    (
                                                                                        al_equal(opstr, "h.cdr") or
                                                                                        (
                                                                                            al_equal(opstr, "h.vec.ref") or
                                                                                            (al_equal(opstr, "h.map.get") or al_equal(opstr, "h.catch.exit"))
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

# Classifies AIR comparison and overflow-arithmetic ops that define hardware condition flags.
def xa_air_ra_bridge_is_flag_def_op_p(opstr):
    return (
        al_equal(opstr, "l.add.ovf") or
        (
            al_equal(opstr, "l.sub.ovf") or
            (
                al_equal(opstr, "l.mul.ovf") or
                (
                    al_equal(opstr, "l.add.c") or
                    (
                        al_equal(opstr, "l.sub.c") or
                        (
                            al_equal(opstr, "l.eq") or
                            (
                                al_equal(opstr, "l.ne") or
                                (
                                    al_equal(opstr, "l.lt") or
                                    (
                                        al_equal(opstr, "l.le") or
                                        (
                                            al_equal(opstr, "l.gt") or
                                            (
                                                al_equal(opstr, "l.ge") or
                                                (
                                                    al_equal(opstr, "l.ult") or
                                                    (
                                                        al_equal(opstr, "l.ule") or
                                                        (
                                                            al_equal(opstr, "l.ugt") or
                                                            (
                                                                al_equal(opstr, "l.uge") or
                                                                (
                                                                    al_equal(opstr, "l.fcmp") or
                                                                    (
                                                                        al_equal(opstr, "h.is") or
                                                                        (
                                                                            al_equal(opstr, "h.null?") or
                                                                            (
                                                                                al_equal(opstr, "h.lt") or
                                                                                (
                                                                                    al_equal(opstr, "h.le") or
                                                                                    (
                                                                                        al_equal(opstr, "h.gt") or
                                                                                        (al_equal(opstr, "h.ge") or (al_equal(opstr, "h.eq") or al_equal(opstr, "h.ne")))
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

# Classifies AIR binary ops lowered to destructive two-address x86-64 instructions needing a tied def.
def xa_air_ra_bridge_is_x64_2addr_p(opstr):
    return (
        al_equal(opstr, "l.add") or
        (
            al_equal(opstr, "l.sub") or
            (
                al_equal(opstr, "l.and") or
                (
                    al_equal(opstr, "l.or") or
                    (
                        al_equal(opstr, "l.xor") or
                        (
                            al_equal(opstr, "l.shl") or
                            (
                                al_equal(opstr, "l.shr") or
                                (
                                    al_equal(opstr, "l.sar") or
                                    (
                                        al_equal(opstr, "l.add.ovf") or
                                        (
                                            al_equal(opstr, "l.sub.ovf") or
                                            (
                                                al_equal(opstr, "h.fx.add") or
                                                (
                                                    al_equal(opstr, "h.fx.sub") or
                                                    (
                                                        al_equal(opstr, "h.fx.and") or
                                                        (
                                                            al_equal(opstr, "h.fx.or") or
                                                            (
                                                                al_equal(opstr, "h.fx.xor") or
                                                                (
                                                                    al_equal(opstr, "l.fadd") or
                                                                    (al_equal(opstr, "l.fsub") or (al_equal(opstr, "l.fmul") or al_equal(opstr, "l.fdiv")))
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

# Resolves an AIR instruction's destination names to their MIR vreg IDs.
def xa_air_ra_bridge_dst_vids(dsts, vmap, acc):
    if (dsts is None):
        return reverse(acc)
    else:
        vid = xa_air_ra_vmap_get(vmap, xa_air_v_dst_name(head(dsts)))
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
            vid = xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(a))
            if (vid is None):
                return xa_air_ra_bridge_build_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, gidx, fidx, acc)
            else:
                rep0 = xa_air_ra_vrep_get(vrep_m, vid)
                rep = ("val" if (rep0 is None) else rep0)
                rk = xa_air_ra_rep_kind(rep)
                targs = xa_air_ra_tgt_args(target)
                tfp = xa_air_ra_tgt_fp(target)
                clo_reg = ("r10" if al_truthy(x64_p) else "x9")
                sdiv_p = (
                    al_equal(opstr, "l.sdiv") or
                    (al_equal(opstr, "l.udiv") or (al_equal(opstr, "l.srem") or al_equal(opstr, "l.urem")))
                )
                mulh_p = (al_equal(opstr, "l.mulh") or al_equal(opstr, "l.umulh"))
                shift_p = (al_equal(opstr, "l.shl") or (al_equal(opstr, "l.shr") or al_equal(opstr, "l.sar")))
                con = ([sym("fixed"), clo_reg] if (al_truthy(clo_call_p) and al_num_eq(raw_idx, 0)) else ((([sym("fixed"), nth(fidx, tfp)] if (fidx < 8) else sym("fp")) if al_eq(rk, sym("fp")) else (sym("fp") if al_eq(rk, sym("simd")) else ([sym("fixed"), nth(gidx, targs)] if (gidx < xa_list_len(targs)) else sym("any")))) if al_truthy(call_p) else ([sym("fixed"), "rax"] if (al_truthy(x64_p) and (al_truthy(sdiv_p) or al_truthy(mulh_p)) and al_num_eq(raw_idx, 0)) else (sym("scratch") if (al_truthy(x64_p) and al_truthy(sdiv_p) and al_num_eq(raw_idx, 1)) else ([sym("fixed"), "rcx"] if (al_truthy(x64_p) and al_truthy(shift_p) and al_num_eq(raw_idx, 1)) else (sym("fp") if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))) else sym("any")))))))
                gidx1 = (
                    al_wrap((gidx + 1))
                    if (al_truthy(call_p) and
                        (not (al_truthy(clo_call_p) and al_num_eq(raw_idx, 0))) and
                        (not al_eq(rk, sym("fp"))) and
                        (not al_eq(rk, sym("simd"))))
                    else gidx
                )
                fidx1 = (al_wrap((fidx + 1)) if (al_truthy(call_p) and al_eq(rk, sym("fp"))) else fidx)
                return xa_air_ra_bridge_build_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, gidx1, fidx1, cons(xa_air_ra_mk_use(vid, con), acc))

# Build defs separating GPR vs FP return regs and checking raw arg0 for tied0
def xa_air_ra_bridge_build_defs(dvids, idx, vrep_m, opstr, target, call_p, ret_p, tied0_ok, x64_p, gidx, fidx, acc):
    if (dvids is None):
        return reverse(acc)
    else:
        vid = head(dvids)
        rep0 = xa_air_ra_vrep_get(vrep_m, vid)
        rep = ("val" if (rep0 is None) else rep0)
        rk = xa_air_ra_rep_kind(rep)
        trets = xa_air_ra_tgt_rets(target)
        tfp = xa_air_ra_tgt_fp(target)
        sdiv_p = (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.udiv"))
        srem_p = (al_equal(opstr, "l.srem") or al_equal(opstr, "l.urem"))
        mulh_p = (al_equal(opstr, "l.mulh") or al_equal(opstr, "l.umulh"))
        con = ([sym("fixed"), "rax"] if (al_num_eq(idx, 0) and al_truthy(x64_p) and al_truthy(sdiv_p)) else ([sym("fixed"), "rdx"] if (al_num_eq(idx, 0) and al_truthy(x64_p) and (al_truthy(srem_p) or al_truthy(mulh_p))) else ([sym("tied"), 0] if (al_num_eq(idx, 0) and al_truthy(tied0_ok)) else ((([sym("fixed"), nth(fidx, tfp)] if (fidx < 8) else sym("fp")) if al_eq(rk, sym("fp")) else (sym("fp") if al_eq(rk, sym("simd")) else ([sym("fixed"), nth(gidx, trets)] if (gidx < xa_list_len(trets)) else sym("any")))) if (al_truthy(call_p) or al_truthy(ret_p)) else (sym("fp") if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))) else sym("any"))))))
        gidx1 = (
            al_wrap((gidx + 1))
            if ((al_truthy(call_p) or al_truthy(ret_p)) and
                (not al_eq(rk, sym("fp"))) and
                (not al_eq(rk, sym("simd"))))
            else gidx
        )
        fidx1 = (
            al_wrap((fidx + 1))
            if ((al_truthy(call_p) or al_truthy(ret_p)) and al_eq(rk, sym("fp")))
            else fidx
        )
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
    ext_call_p = al_equal(opstr, "call.ext")
    ext_raw_p = al_equal(opstr, "call.ext.raw")
    clo_call_p = (al_equal(opstr, "call.clo") or al_equal(opstr, "h.mv.call"))
    ng_attr = xa_air_v_get_attr(attrs, "nogc")
    aeres = xa_air_v_attr_eff_mask(attrs, 0, None)
    nogc_call_p = (
        ext_raw_p
        if al_truthy(ext_raw_p)
        else (
            al_equal(opstr, "call.rt") and
            (
                al_bool((not (ng_attr is None))) and
                (
                    al_bool((not (tail(ng_attr) is None))) and
                    (
                        al_bool(al_num_eq((tail(aeres) & 28), 0)) and
                        al_bool((xa_air_v_has_attr_p(attrs, "safepoint") is None))
                    )
                )
            )
        )
    )
    arena_enter_p = al_equal(opstr, "h.arena.enter")
    arena_exit_p = al_equal(opstr, "h.arena.exit")
    catch_enter_p = al_equal(opstr, "h.catch.enter")
    catch_exit_p = al_equal(opstr, "h.catch.exit")
    safepoint_p = al_or(
        (al_bool((not al_truthy(nogc_call_p))) if al_truthy(call_p) else None),
        lambda: (
            arena_exit_p
            if al_truthy(arena_exit_p)
            else (
                catch_enter_p
                if al_truthy(catch_enter_p)
                else (catch_exit_p if al_truthy(catch_exit_p) else xa_air_ra_bridge_is_h_gc_op_p(opstr))
            )
        )
    )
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
    sdiv_p = (
        al_equal(opstr, "l.sdiv") or
        (al_equal(opstr, "l.udiv") or (al_equal(opstr, "l.srem") or al_equal(opstr, "l.urem")))
    )
    mul_clob_p = (
        al_equal(opstr, "l.mulh") or
        (
            al_equal(opstr, "l.umulh") or
            (al_equal(opstr, "l.mul.ovf") or (al_equal(opstr, "h.fx.div") or al_equal(opstr, "h.fx.mod")))
        )
    )
    sys_p = al_equal(opstr, "l.sys")
    clobbers = (append(xa_air_ra_tgt_all_caller(target), xa_air_ra_tgt_root(target)) if al_truthy(ext_call_p) else (xa_air_ra_tgt_all_caller(target) if (al_truthy(call_p) or
        al_truthy(arena_exit_p) or
        al_truthy(safepoint_p) or
        al_truthy(arena_enter_p)) else (["rax", "rcx", "r11"] if (al_truthy(x64_p) and al_truthy(sys_p)) else (xa_air_ra_tgt_scratch(target) if al_truthy(sys_p) else (["rax", "rdx"] if (al_truthy(x64_p) and (al_truthy(sdiv_p) or al_truthy(mul_clob_p))) else None)))))
    uses = xa_air_ra_bridge_build_uses_raw(raw_args, 0, vmap, vrep_m, opstr, target, call_p, clo_call_p, x64_p, 0, 0, None)
    tied0_ok = (
        (
            (
                (pairp(uses) and pairp(def_vids))
                if al_truthy(xa_air_ra_bridge_raw_arg0_var_p(raw_args))
                else None
            )
            if al_truthy(xa_air_ra_bridge_is_x64_2addr_p(opstr))
            else None
        )
        if al_truthy(x64_p)
        else None
    )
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
            vid = xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(aop))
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
    tr = (
        cons(None, None)
        if (term is None)
        else xa_air_ra_bridge_blk_refs_loop(xa_air_term_args(term), bmap, [], {}, None, None)
    )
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

# Scans AIR block body instructions for `h.catch.enter` sites and returns `(inst-idx . handler-bid)` pairs in order.
def xa_air_ra_bridge_catch_enters_insts(insts, i, n, bmap, acc):
    if (i >= n):
        return reverse(acc)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(ins)
        if (al_eq(op, sym("h.catch.enter")) or al_equal(op, "h.catch.enter")):
            refs = xa_air_ra_bridge_blk_refs_loop(xa_air_inst_args(ins), bmap, [], {}, None, None)
            hid = (head(head(refs)) if pairp(head(refs)) else None)
            return xa_air_ra_bridge_catch_enters_insts(insts, al_wrap((i + 1)), n, bmap, (acc if (hid is None) else cons(cons(i, hid), acc)))
        else:
            return xa_air_ra_bridge_catch_enters_insts(insts, al_wrap((i + 1)), n, bmap, acc)

# Returns true if any MIR instruction in a list has at least one bit set from the given flags mask.
def xa_air_ra_bridge_any_flag_p(minsts, mask):
    if (minsts is None):
        return None
    elif (not al_num_eq((head(minsts)[4] & mask), 0)):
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
        user_trap_p = (
            al_equal(tm_op, "trap") and
            (pairp(tm_args) and al_equal(xa_air_v_op_arg1(head(tm_args)), "user"))
        )
        x64_p = al_equal(xa_air_ra_tgt_name(target), "x86-64")
        tm_uses = xa_air_ra_bridge_build_uses_raw(tm_args, 0, vmap, vrep_m, tm_op, target, (ret_p if al_truthy(ret_p) else tcall_p), clo_tcall_p, x64_p, 0, 0, None)
        tm_flags = ((8 if al_truthy(br_p) else 0) | (1 if (al_truthy(cret_p) or al_truthy(user_trap_p)) else 0))
        tm_minst = xa_air_ra_mk_minst(tm_op, tm_uses, None, None, tm_flags)
        minsts = xa_append_fast(minsts_body, [tm_minst])
        hcase_refs = xa_air_ra_bridge_hcase_refs_insts(insts, 0, xa_air_v_ninsts(insts), bmap, bpvids, vmap, None, None)
        trefs = xa_air_ra_bridge_blk_refs_loop(tm_args, bmap, bpvids, vmap, None, None)
        abn_succs = abn_edges_m.get(i)
        norm_succs = xa_air_ra_iset_from_list(xa_append_fast(head(hcase_refs), head(trefs)))
        succs = (norm_succs if (abn_succs is None) else xa_air_ra_iset_union(abn_succs, norm_succs))
        ecs = xa_append_fast(tail(hcase_refs), tail(trefs))
        has_ce = xa_air_ra_bridge_any_flag_p(minsts_body, 64)
        ce_targets = (
            xa_air_ra_bridge_catch_enters_insts(insts, 0, xa_air_v_ninsts(insts), bmap, None)
            if al_truthy(has_ce)
            else None
        )
        blk_catch = (
            handler_p
            if al_truthy(handler_p)
            else (
                has_ce
                if al_truthy(has_ce)
                else al_or(xa_air_ra_bridge_any_flag_p(minsts, 128), lambda: cret_p)
            )
        )
        blk_sp = (blk_catch if al_truthy(blk_catch) else xa_air_ra_bridge_any_flag_p(minsts, 1))
        mblk = (
            xa_air_ra_mk_mblk_hc(i, bname, cold_p, handler_p, params, minsts, succs, ecs, ce_targets)
            if (abn_succs is None)
            else xa_air_ra_mk_mblk_hca(i, bname, cold_p, handler_p, params, minsts, succs, ecs, ce_targets, norm_succs)
        )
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
    abn_edges_m = (
        {}
        if (al_num_eq(nblks, 0) or (not al_truthy(xa_air_ra_blocks_have_handler_p(blocks, 0, nblks))))
        else xa_air_ra_bridge_catch_wl(xa_air_ra_q_push(0, cons(None, None)), map_put({}, 0, True), blocks, bmap, map_put({}, 0, None), {})
    )
    bres = xa_air_ra_bridge_blocks_loop(blocks, 0, nblks, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, None, None, None)
    return xa_air_ra_mk_mfn(xa_air_fn_name(air_fn), vregs, nth(0, bres), nth(1, bres), nth(2, bres), xa_air_fn_attrs(air_fn))

# Returns true if `needle` occurs anywhere inside `hay` (non-allocating native substring search).
def xa_air_ra_str_has_p(hay, needle):
    return al_bool((string_find(hay, needle, 0) >= 0))

# True when all bytes of `s` from index `i` to `n` are ASCII digits `0..9`.
def xa_air_ra_all_digits_p(s, i, n):
    if (i >= n):
        return True
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xa_air_ra_all_digits_p(s, al_wrap((i + 1)), n)
        else:
            return None

# Fast negative filter for compiler-generated `<2..3 lowercase letters>_<digits>` block names (such as `lb_0`,
# `cth_1`, `cel_2`, `thn_0`, `els_1`, `ifj_3`, `and_2`, `or_3`, `entry`) that cannot contain slow/err/trap/oob/fail.
def xa_air_ra_cold_name_p(nm):
    n = al_len(nm)
    if (n < 3):
        return None
    elif (al_num_eq(n, 5) and al_equal(nm, "entry")):
        return None
    elif ((n >= 4) and al_num_eq(al_at(nm, 2), 95) and al_truthy(xa_air_ra_all_digits_p(nm, 3, n))):
        return None
    elif ((n >= 5) and
        al_num_eq(al_at(nm, 3), 95) and
        al_truthy(xa_air_ra_all_digits_p(nm, 4, n)) and
        al_truthy((
            lambda c0:
                (
                    al_bool((not al_num_eq(c0, 101))) and
                    (
                        al_bool((not al_num_eq(c0, 69))) and
                        (al_bool((not al_num_eq(c0, 111))) and al_bool((not al_num_eq(c0, 79))))
                    )
                )
        )(al_at(nm, 0)))):
        return None
    else:
        low = string_downcase(nm)
        return al_or(
            xa_air_ra_str_has_p(low, "slow"),
            lambda: al_or(
                xa_air_ra_str_has_p(low, "err"),
                lambda: al_or(
                    xa_air_ra_str_has_p(low, "trap"),
                    lambda: al_or(xa_air_ra_str_has_p(low, "oob"), lambda: xa_air_ra_str_has_p(low, "fail"))
                )
            )
        )

# Heuristically identifies cold blocks (cold/handler attr, trap/tailcall terminator, or slow/err/oob label) to defer in layout.
def xa_air_ra_rpo_cold_blk_p(blk):
    return al_or(
        blk[2],
        lambda: al_or(
            blk[7],
            lambda: (
                lambda minsts:
                    (
                        lambda nm:
                            (
                                lambda tm_op:
                                    al_or(
                                        xa_air_v_tailcall_op_p(tm_op),
                                        lambda: (
                                            True
                                            if al_equal(tm_op, "trap")
                                            else (lambda bn: xa_air_ra_cold_name_p((bn if stringp(bn) else str(bn))))(blk[1])
                                        )
                                    )
                            )(((al_vec_ref(minsts, al_wrap((nm - 1))))[0] if (nm > 0) else ""))
                    )(al_len(minsts))
            )(blk[4])
        )
    )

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

# Block-id sets for the DFS walks: a fixnum bitmask when the function has at most 60 blocks, else a persistent
# i64-vec of 32-bit words (an update copies only nblks/32 words, no map node).
def xa_air_ra_bset_new(nblks):
    if (nblks <= 60):
        return 0
    else:
        return ([0] * (al_wrap(((nblks >> 5) + 1))))

# True when block `b` is in block set `bs`.
def xa_air_ra_bset_has(bs, b):
    if numberp(bs):
        return al_bool((not al_num_eq((bs & al_wrap((1 << (b & 63)))), 0)))
    else:
        return al_bool((not al_num_eq((al_vec_ref(bs, (b >> 5)) & al_wrap((1 << ((b & 31) & 63)))), 0)))

# Block set `bs` with `b` added.
def xa_air_ra_bset_add(bs, b):
    if numberp(bs):
        return (bs | al_wrap((1 << (b & 63))))
    else:
        w = (b >> 5)
        return i64_vec_set(bs, w, (al_vec_ref(bs, w) | al_wrap((1 << ((b & 31) & 63)))))

# Block set `bs` with `b` removed.
def xa_air_ra_bset_del(bs, b):
    if numberp(bs):
        return xa_air_ra_bm_andnot(bs, al_wrap((1 << (b & 63))))
    else:
        w = (b >> 5)
        return i64_vec_set(bs, w, xa_air_ra_bm_andnot(al_vec_ref(bs, w), al_wrap((1 << ((b & 31) & 63)))))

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
            return xa_air_ra_rpo_heads_loop(rem_stk, blks, nblks, vis, xa_air_ra_bset_del(onstk, bid), heads)
        else:
            s = head(rem_succs)
            nstk = cons(cons(bid, tail(rem_succs)), rem_stk)
            if ((s < 0) or (s >= nblks)):
                return xa_air_ra_rpo_heads_loop(nstk, blks, nblks, vis, onstk, heads)
            elif al_truthy(xa_air_ra_bset_has(onstk, s)):
                child = xa_air_ra_rpo_path_child(nstk, s)
                cur = heads.get(s)
                return xa_air_ra_rpo_heads_loop(nstk, blks, nblks, vis, onstk, map_put(heads, s, (cur if (child is None) else cons(child, cur))))
            elif al_truthy(xa_air_ra_bset_has(vis, s)):
                return xa_air_ra_rpo_heads_loop(nstk, blks, nblks, vis, onstk, heads)
            else:
                return xa_air_ra_rpo_heads_loop(cons(cons(s, (al_vec_ref(blks, s))[5]), nstk), blks, nblks, xa_air_ra_bset_add(vis, s), xa_air_ra_bset_add(onstk, s), heads)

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
    ss = xa_air_ra_rpo_split_succs((al_vec_ref(blks, bid))[5], cold_v, None, None)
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
            if ((s >= 0) and (s < nblks) and (not al_truthy(xa_air_ra_bset_has(vis, s)))):
                ssuccs = xa_air_ra_rpo_order_succs(s, blks, cold_v, heads, nblks)
                return xa_air_ra_rpo_dfs_loop(cons(cons(s, ssuccs), nstk), blks, cold_v, heads, nblks, xa_air_ra_bset_add(vis, s), rpo)
            else:
                return xa_air_ra_rpo_dfs_loop(nstk, blks, cold_v, heads, nblks, vis, rpo)

# Appends RPO traversals of any unreachable blocks after reachable blocks so every block gets a linear span.
def xa_air_ra_rpo_unreached_loop(i, nblks, blks, cold_v, heads, vis, acc):
    if (i >= nblks):
        return acc
    elif (not al_truthy(xa_air_ra_bset_has(vis, i))):
        ssuccs = xa_air_ra_rpo_order_succs(i, blks, cold_v, heads, nblks)
        res = xa_air_ra_rpo_dfs_loop([cons(i, ssuccs)], blks, cold_v, heads, nblks, xa_air_ra_bset_add(vis, i), None)
        return xa_air_ra_rpo_unreached_loop(al_wrap((i + 1)), nblks, blks, cold_v, heads, head(res), xa_append_fast(acc, tail(res)))
    else:
        return xa_air_ra_rpo_unreached_loop(al_wrap((i + 1)), nblks, blks, cold_v, heads, vis, acc)

# Stable partition separating non-cold blocks ahead of explicitly `cold`-marked blocks.
def xa_air_ra_rpo_partition_cold(order, blks, hot_acc, cold_acc):
    if (order is None):
        return xa_append_fast(reverse(hot_acc), reverse(cold_acc))
    else:
        bid = head(order)
        cold_p = (al_vec_ref(blks, bid))[2]
        if al_truthy(cold_p):
            return xa_air_ra_rpo_partition_cold(tail(order), blks, hot_acc, cons(bid, cold_acc))
        else:
            return xa_air_ra_rpo_partition_cold(tail(order), blks, cons(bid, hot_acc), cold_acc)

# Computes the linear block order for interval numbering with entry block 0 first and cold/unreachable blocks last.
def xa_air_ra_rpo_order(mfn):
    blks = mfn[3]
    return xa_air_ra_rpo_order_cv(mfn, xa_air_ra_rpo_cold_vec_loop(blks, 0, al_len(blks), None))

# In-place block set of `nblks` (more than 60) blocks holding block 0.
# local
# !unique: -> !i64-vec
def xa_air_ra_bset_u0(nblks) -> list[int]:
    return i64_vec_set(([0] * (al_wrap(((nblks >> 5) + 1)))), 0, 1)

# xa-air-ra-rpo-heads-loop over in-place block sets (`vis`, `onstk`: unique bsets of more than 60 blocks).
# local
# !unique: vis: !i64-vec, onstk: !i64-vec
def xa_air_ra_rpo_heads_loop_u(stk, blks, nblks, vis: list[int], onstk: list[int], heads):
    if (stk is None):
        return heads
    else:
        top = head(stk)
        rem_stk = tail(stk)
        bid = head(top)
        rem_succs = tail(top)
        if (rem_succs is None):
            return xa_air_ra_rpo_heads_loop_u(rem_stk, blks, nblks, vis, i64_vec_set(
                onstk,
                (bid >> 5),
                xa_air_ra_bm_andnot(al_vec_ref(onstk, (bid >> 5)), al_wrap((1 << ((bid & 31) & 63))))
            ), heads)
        else:
            s = head(rem_succs)
            nstk = cons(cons(bid, tail(rem_succs)), rem_stk)
            if ((s < 0) or (s >= nblks)):
                return xa_air_ra_rpo_heads_loop_u(nstk, blks, nblks, vis, onstk, heads)
            elif (not al_num_eq((al_vec_ref(onstk, (s >> 5)) & al_wrap((1 << ((s & 31) & 63)))), 0)):
                child = xa_air_ra_rpo_path_child(nstk, s)
                cur = heads.get(s)
                return xa_air_ra_rpo_heads_loop_u(nstk, blks, nblks, vis, onstk, map_put(heads, s, (cur if (child is None) else cons(child, cur))))
            elif (not al_num_eq((al_vec_ref(vis, (s >> 5)) & al_wrap((1 << ((s & 31) & 63)))), 0)):
                return xa_air_ra_rpo_heads_loop_u(nstk, blks, nblks, vis, onstk, heads)
            else:
                return xa_air_ra_rpo_heads_loop_u(cons(cons(s, (al_vec_ref(blks, s))[5]), nstk), blks, nblks, i64_vec_set(vis, (s >> 5), (al_vec_ref(vis, (s >> 5)) | al_wrap((1 << ((s & 31) & 63))))), i64_vec_set(onstk, (s >> 5), (al_vec_ref(onstk, (s >> 5)) | al_wrap((1 << ((s & 31) & 63))))), heads)

# xa-air-ra-rpo-dfs-loop then xa-air-ra-rpo-unreached-loop over an in-place visited set `vis` (more than 60 blocks):
# a finished traversal `rpo` is appended to `acc`, then the next unvisited block from `i` on starts another; returns
# the whole order.
# local
# !unique: vis: !i64-vec
def xa_air_ra_rpo_dfs_all_u(stk, i, blks, cold_v, heads, nblks, vis: list[int], rpo, acc):
    if (stk is None):
        acc1 = (acc if (rpo is None) else xa_append_fast(acc, rpo))
        if (i >= nblks):
            return acc1
        elif al_num_eq((al_vec_ref(vis, (i >> 5)) & al_wrap((1 << ((i & 31) & 63)))), 0):
            return xa_air_ra_rpo_dfs_all_u([cons(i, xa_air_ra_rpo_order_succs(i, blks, cold_v, heads, nblks))], al_wrap((i + 1)), blks, cold_v, heads, nblks, i64_vec_set(vis, (i >> 5), (al_vec_ref(vis, (i >> 5)) | al_wrap((1 << ((i & 31) & 63))))), None, acc1)
        else:
            return xa_air_ra_rpo_dfs_all_u(None, al_wrap((i + 1)), blks, cold_v, heads, nblks, vis, None, acc1)
    else:
        top = head(stk)
        rem_stk = tail(stk)
        bid = head(top)
        rem_succs = tail(top)
        if (rem_succs is None):
            return xa_air_ra_rpo_dfs_all_u(rem_stk, i, blks, cold_v, heads, nblks, vis, cons(bid, rpo), acc)
        else:
            s = head(rem_succs)
            nstk = cons(cons(bid, tail(rem_succs)), rem_stk)
            if ((s >= 0) and
                (s < nblks) and
                al_num_eq((al_vec_ref(vis, (s >> 5)) & al_wrap((1 << ((s & 31) & 63)))), 0)):
                return xa_air_ra_rpo_dfs_all_u(cons(cons(s, xa_air_ra_rpo_order_succs(s, blks, cold_v, heads, nblks)), nstk), i, blks, cold_v, heads, nblks, i64_vec_set(vis, (s >> 5), (al_vec_ref(vis, (s >> 5)) | al_wrap((1 << ((s & 31) & 63))))), rpo, acc)
            else:
                return xa_air_ra_rpo_dfs_all_u(nstk, i, blks, cold_v, heads, nblks, vis, rpo, acc)

# xa-air-ra-rpo-order with the per-block cold predicates `cold-v` already computed (in-place visited and on-stack
# sets above 60 blocks).
def xa_air_ra_rpo_order_cv(mfn, cold_v):
    blks = mfn[3]
    nblks = al_len(blks)
    if al_num_eq(nblks, 0):
        return None
    elif (nblks > 60):
        heads = xa_air_ra_rpo_heads_loop_u([cons(0, blks[0][5])], blks, nblks, xa_air_ra_bset_u0(nblks), xa_air_ra_bset_u0(nblks), {})
        s0 = xa_air_ra_rpo_order_succs(0, blks, cold_v, heads, nblks)
        return xa_air_ra_rpo_dfs_all_u([cons(0, s0)], 1, blks, cold_v, heads, nblks, xa_air_ra_bset_u0(nblks), None, None)
    else:
        s00 = xa_air_ra_bset_add(xa_air_ra_bset_new(nblks), 0)
        heads = xa_air_ra_rpo_heads_loop([cons(0, blks[0][5])], blks, nblks, s00, s00, {})
        s0 = xa_air_ra_rpo_order_succs(0, blks, cold_v, heads, nblks)
        res0 = xa_air_ra_rpo_dfs_loop([cons(0, s0)], blks, cold_v, heads, nblks, s00, None)
        reach_rpo = tail(res0)
        all_rpo = xa_air_ra_rpo_unreached_loop(1, nblks, blks, cold_v, heads, head(res0), reach_rpo)
        return all_rpo

# Extracts all vreg IDs from a MIR operand list for per-block use/def scanning.
def xa_air_ra_liv_opnds_vids(opnds, acc):
    if (opnds is None):
        return acc
    else:
        return xa_air_ra_liv_opnds_vids(tail(opnds), cons(head(opnds)[1], acc))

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
        v = head(opnds)[1]
        if ((not (v in def_m)) and (not (v in use_m))):
            return xa_air_ra_liv_scan_use_opnds(tail(opnds), def_m, map_put(use_m, v, True), cons(v, use_acc))
        else:
            return xa_air_ra_liv_scan_use_opnds(tail(opnds), def_m, use_m, use_acc)

# Records block definitions directly from MIR def operands without allocating an intermediate vid list.
def xa_air_ra_liv_scan_def_opnds(opnds, def_m, def_acc):
    if (opnds is None):
        return cons(def_m, def_acc)
    else:
        v = head(opnds)[1]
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
        r1 = xa_air_ra_liv_scan_use_opnds(mi[1], def_m, use_m, use_acc)
        r2 = xa_air_ra_liv_scan_def_opnds(mi[2], def_m, def_acc)
        return xa_air_ra_liv_blk_ud_insts(minsts, al_wrap((i + 1)), n, head(r1), head(r2), tail(r1), tail(r2))

# True when integer `x` occurs in list `xs`.
def xa_air_ra_memq_int(x, xs):
    if (xs is None):
        return None
    elif al_num_eq(head(xs), x):
        return True
    else:
        return xa_air_ra_memq_int(x, tail(xs))

# Prepends the use operands of `opnds` not defined earlier in the block (`defs`, a plain list) to `acc`.
def xa_air_ra_liv_small_uses(opnds, defs, acc):
    if (opnds is None):
        return acc
    else:
        v = head(opnds)[1]
        return xa_air_ra_liv_small_uses(tail(opnds), defs, (acc if al_truthy(xa_air_ra_memq_int(v, defs)) else cons(v, acc)))

# Prepends the def operands of `opnds` to `acc`.
def xa_air_ra_liv_small_defs(opnds, acc):
    if (opnds is None):
        return acc
    else:
        return xa_air_ra_liv_small_defs(tail(opnds), cons(head(opnds)[1], acc))

# Small-block form of xa-air-ra-liv-blk-ud-insts with plain lists for the def set (a short block's linear membership
# test beats map updates); the final sorted sets are identical.
def xa_air_ra_liv_small_ud_insts(minsts, i, n, use_acc, def_acc):
    if (i >= n):
        return cons(xa_air_ra_iset_from_list(use_acc), xa_air_ra_iset_from_list(def_acc))
    else:
        mi = al_vec_ref(minsts, i)
        return xa_air_ra_liv_small_ud_insts(minsts, al_wrap((i + 1)), n, xa_air_ra_liv_small_uses(mi[1], def_acc, use_acc), xa_air_ra_liv_small_defs(mi[2], def_acc))

# Bitset form of xa-air-ra-liv-scan-use-opnds over vreg ids `0..lim-1` (`use-s` / `def-s`: block sets, see
# xa-air-ra-bset-has); returns `(use-s . use-acc)`, or nil at an operand id that is not a fixnum in range.
def xa_air_ra_liv_bs_scan_uses(opnds, lim, def_s, use_s, use_acc):
    if (opnds is None):
        return cons(use_s, use_acc)
    else:
        v = head(opnds)[1]
        if ((not numberp(v)) or (v < 0) or (v >= lim)):
            return None
        elif (al_truthy(xa_air_ra_bset_has(def_s, v)) or al_truthy(xa_air_ra_bset_has(use_s, v))):
            return xa_air_ra_liv_bs_scan_uses(tail(opnds), lim, def_s, use_s, use_acc)
        else:
            return xa_air_ra_liv_bs_scan_uses(tail(opnds), lim, def_s, xa_air_ra_bset_add(use_s, v), cons(v, use_acc))

# Bitset form of xa-air-ra-liv-scan-def-opnds; returns `(def-s . def-acc)`, or nil at an out-of-range operand id.
def xa_air_ra_liv_bs_scan_defs(opnds, lim, def_s, def_acc):
    if (opnds is None):
        return cons(def_s, def_acc)
    else:
        v = head(opnds)[1]
        if ((not numberp(v)) or (v < 0) or (v >= lim)):
            return None
        elif al_truthy(xa_air_ra_bset_has(def_s, v)):
            return xa_air_ra_liv_bs_scan_defs(tail(opnds), lim, def_s, def_acc)
        else:
            return xa_air_ra_liv_bs_scan_defs(tail(opnds), lim, xa_air_ra_bset_add(def_s, v), cons(v, def_acc))

# Bitset form of xa-air-ra-liv-blk-ud-insts (a set update copies lim/32 words instead of a map path); nil when an
# operand id falls outside `0..lim-1`.
def xa_air_ra_liv_bs_ud_insts(minsts, i, n, lim, use_s, def_s, use_acc, def_acc):
    if (i >= n):
        return cons(xa_air_ra_iset_from_list(use_acc), xa_air_ra_iset_from_list(def_acc))
    else:
        mi = al_vec_ref(minsts, i)
        r1 = xa_air_ra_liv_bs_scan_uses(mi[1], lim, def_s, use_s, use_acc)
        if (r1 is None):
            return None
        else:
            r2 = xa_air_ra_liv_bs_scan_defs(mi[2], lim, def_s, def_acc)
            if (r2 is None):
                return None
            else:
                return xa_air_ra_liv_bs_ud_insts(minsts, al_wrap((i + 1)), n, lim, head(r1), head(r2), tail(r1), tail(r2))

# A block's sorted `(use-set . def-set)`: lists for blocks of at most 12 instructions, beyond them block sets over the
# vreg ids `0..lim-1` when `lim` is positive and every operand id is in range, else maps.
def xa_air_ra_liv_blk_ud(minsts, lim):
    n = al_len(minsts)
    if (n <= 12):
        return xa_air_ra_liv_small_ud_insts(minsts, 0, n, None, None)
    else:
        r = (
            xa_air_ra_liv_bs_ud_insts(minsts, 0, n, lim, xa_air_ra_bset_new(lim), xa_air_ra_bset_new(lim), None, None)
            if (lim > 0)
            else None
        )
        if (r is None):
            return xa_air_ra_liv_blk_ud_insts(minsts, 0, n, {}, {}, None, None)
        else:
            return r

# Collects source vreg IDs read by outgoing SSA edge copies on a single CFG edge.
def xa_air_ra_liv_ec_srcs(pairs, acc):
    if (pairs is None):
        return acc
    else:
        return xa_air_ra_liv_ec_srcs(tail(pairs), cons(tail(head(pairs)), acc))

# Value of integer key `k` in association list `al`, or nil.
def xa_air_ra_alist_get_int(k, al):
    if (al is None):
        return None
    elif al_num_eq(head(head(al)), k):
        return tail(head(al))
    else:
        return xa_air_ra_alist_get_int(k, tail(al))

# Association list `al` with integer key `k` bound to `v` (an existing binding is replaced where it stands).
def xa_air_ra_alist_put_int(k, v, al, acc):
    if (al is None):
        return cons(cons(k, v), reverse(acc))
    elif al_num_eq(head(head(al)), k):
        return xa_rev_prepend(acc, cons(cons(k, v), tail(al)))
    else:
        return xa_air_ra_alist_put_int(k, v, tail(al), cons(head(al), acc))

# Builds a per-successor association list of sorted edge-copy source vreg sets for a block (a block has few
# successors, so a list beats a map).
def xa_air_ra_liv_ec_map_loop(ecs, ec_map):
    if (ecs is None):
        return ec_map
    else:
        e = head(ecs)
        sbid = nth(0, e)
        srcs = xa_air_ra_iset_from_list(xa_air_ra_liv_ec_srcs(nth(1, e), None))
        prev = xa_air_ra_alist_get_int(sbid, ec_map)
        merged = (srcs if (prev is None) else xa_air_ra_iset_union(prev, srcs))
        return xa_air_ra_liv_ec_map_loop(tail(ecs), xa_air_ra_alist_put_int(sbid, merged, ec_map, None))

# Total length of the successor lists of blocks `i..n-1`: an upper bound on the predecessor entries.
def xa_air_ra_lp_nsucc(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_ra_lp_nsucc(blks, al_wrap((i + 1)), n, al_wrap((acc + xa_list_len((al_vec_ref(blks, i))[5]))))

# Counts block `b1 - 1` once in `pv[s]` for each in-range successor `s` of `succs`.
# local
# !unique: pv: !i64-vec, -> !i64-vec
def xa_air_ra_lp_count_succs(succs, b1, n, pv: list[int]) -> list[int]:
    if (succs is None):
        return pv
    else:
        s = head(succs)
        if ((s >= 0) and (s < n) and (not al_num_eq(al_vec_ref(pv, al_wrap((n + s))), b1))):
            return xa_air_ra_lp_count_succs(tail(succs), b1, n, i64_vec_set(i64_vec_set(pv, s, al_wrap((al_vec_ref(pv, s) + 1))), al_wrap((n + s)), b1))
        else:
            return xa_air_ra_lp_count_succs(tail(succs), b1, n, pv)

# Predecessor counts from the successor lists of blocks `i..n-1`.
# local
# !unique: pv: !i64-vec, -> !i64-vec
def xa_air_ra_lp_count(blks, i, n, pv: list[int]) -> list[int]:
    if (i >= n):
        return pv
    else:
        return xa_air_ra_lp_count(blks, al_wrap((i + 1)), n, xa_air_ra_lp_count_succs((al_vec_ref(blks, i))[5], al_wrap((i + 1)), n, pv))

# Replaces the counts of blocks `i..n-1` by their first entry index (`acc`: the running total), clearing the scratch.
# local
# !unique: pv: !i64-vec, -> !i64-vec
def xa_air_ra_lp_starts(pv: list[int], i, n, acc) -> list[int]:
    if (i >= n):
        return pv
    else:
        c = al_vec_ref(pv, i)
        return xa_air_ra_lp_starts(i64_vec_set(i64_vec_set(pv, i, acc), al_wrap((n + i)), 0), al_wrap((i + 1)), n, al_wrap((acc + c)))

# Appends block `b1 - 1` to the entries of each in-range successor `s` of `succs` (`pv[s]`: its next free entry).
# local
# !unique: pv: !i64-vec, -> !i64-vec
def xa_air_ra_lp_fill_succs(succs, b1, n, pv: list[int]) -> list[int]:
    if (succs is None):
        return pv
    else:
        s = head(succs)
        if ((s >= 0) and (s < n) and (not al_num_eq(al_vec_ref(pv, al_wrap((n + s))), b1))):
            k = al_vec_ref(pv, s)
            return xa_air_ra_lp_fill_succs(tail(succs), b1, n, i64_vec_set(
                i64_vec_set(
                    i64_vec_set(pv, al_wrap((al_wrap((2 * n)) + k)), al_wrap((b1 - 1))),
                    s,
                    al_wrap((k + 1))
                ),
                al_wrap((n + s)),
                b1
            ))
        else:
            return xa_air_ra_lp_fill_succs(tail(succs), b1, n, pv)

# Fills the predecessor entries from the successor lists of blocks `i..n-1`.
# local
# !unique: pv: !i64-vec, -> !i64-vec
def xa_air_ra_lp_fill(blks, i, n, pv: list[int]) -> list[int]:
    if (i >= n):
        return pv
    else:
        return xa_air_ra_lp_fill(blks, al_wrap((i + 1)), n, xa_air_ra_lp_fill_succs((al_vec_ref(blks, i))[5], al_wrap((i + 1)), n, pv))

# Prepends `(s . b)` for each in-range successor `s` of `succs` (block `b`) not already listed earlier in `succs`
# (`seen`: the successors emitted for `b` so far).
def xa_air_ra_lp_edges_succs(succs, b, n, seen, acc):
    if (succs is None):
        return acc
    else:
        s = head(succs)
        if ((s >= 0) and (s < n) and (not al_truthy(xa_air_ra_memq_int(s, seen)))):
            return xa_air_ra_lp_edges_succs(tail(succs), b, n, cons(s, seen), cons(cons(s, b), acc))
        else:
            return xa_air_ra_lp_edges_succs(tail(succs), b, n, seen, acc)

# The `(succ . pred)` CFG edges of blocks `i..n-1` in ascending predecessor order (reversed in `acc` until done).
def xa_air_ra_lp_edges(blks, i, n, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_air_ra_lp_edges(blks, al_wrap((i + 1)), n, xa_air_ra_lp_edges_succs((al_vec_ref(blks, i))[5], i, n, None, acc))

# Predecessors of the edges `es` (sorted by successor), in order, consed onto `tail`.
def xa_air_ra_lp_dat(es, acc, tail_2):
    if (es is None):
        return xa_rev_prepend(acc, tail_2)
    else:
        return xa_air_ra_lp_dat(tail(es), cons(tail(head(es)), acc), tail_2)

# Entry end offsets of blocks `s..n-1` from the edges `es` sorted by successor (`k`: the running end, `acc`: the reversed
# ends so far), consed onto `tail`.
def xa_air_ra_lp_ends(es, s, n, k, acc, tail_2):
    if (s >= n):
        return xa_rev_prepend(acc, tail_2)
    elif (pairp(es) and al_num_eq(head(head(es)), s)):
        return xa_air_ra_lp_ends(tail(es), s, n, al_wrap((k + 1)), acc, tail_2)
    else:
        return xa_air_ra_lp_ends(es, al_wrap((s + 1)), n, k, cons(k, acc), tail_2)

# Predecessor table of the `n` blocks of `blks` (see the section comment).
def xa_air_ra_liv_preds_pv(blks, n):
    nsucc = xa_air_ra_lp_nsucc(blks, 0, n, 0)
    if ((nsucc > 6) and (al_wrap((al_wrap((2 * n)) + nsucc)) <= 4000)):
        return xa_air_ra_lp_fill(blks, 0, n, xa_air_ra_lp_starts(xa_air_ra_lp_count(blks, 0, n, ([0] * (al_wrap((al_wrap((2 * n)) + nsucc))))), 0, n, 0))
    else:
        es = xa_air_ra_sort_car(xa_air_ra_lp_edges(blks, 0, n, None))
        return list(xa_air_ra_lp_ends(es, 0, n, 0, None, xa_air_ra_pa_rep(0, n, xa_air_ra_lp_dat(es, None, None))))

# Index (relative to `2 * nblks`) of the first predecessor entry of block `b` in table `pv`.
def xa_air_ra_lp_start(pv, b):
    if al_num_eq(b, 0):
        return 0
    else:
        return al_vec_ref(pv, al_wrap((b - 1)))

# In-place fill of a fresh block-set word vector with the blocks of `bs` (the word form of xa-air-ra-bset-add).
# local
# !unique: w: !i64-vec, -> !i64-vec
def xa_air_ra_bset_fill(bs, w: list[int]) -> list[int]:
    if (bs is None):
        return w
    else:
        b = head(bs)
        k = (b >> 5)
        return xa_air_ra_bset_fill(tail(bs), i64_vec_set(w, k, (al_vec_ref(w, k) | al_wrap((1 << ((b & 31) & 63))))))

# Persistent block-indexed arrays of the general liveness solver: a vector of 32-slot chunk vectors, so an update
# copies one chunk and the chunk vector instead of a map path. `n` nil entries, all chunks sharing one empty chunk.
def xa_air_ra_pa_new(n):
    return xa_air_list_to_vec(xa_air_ra_pa_rep(xa_air_list_to_vec(xa_air_ra_lx_nils(32, None)), (al_wrap((n + 31)) >> 5), None))

# `k` copies of `x` consed onto `acc`.
def xa_air_ra_pa_rep(x, k, acc):
    if (k <= 0):
        return acc
    else:
        return xa_air_ra_pa_rep(x, al_wrap((k - 1)), cons(x, acc))

# Entry `i` of persistent array `pa`.
def xa_air_ra_pa_ref(pa, i):
    return al_vec_ref(al_vec_ref(pa, (i >> 5)), (i & 31))

# Persistent array `pa` with entry `i` set to `v`.
def xa_air_ra_pa_set(pa, i, v):
    c = (i >> 5)
    return vec_set(pa, c, vec_set(al_vec_ref(pa, c), (i & 31), v))

# Block-indexed vector of the entries `[i, n)` of persistent array `pa`.
def xa_air_ra_pa_to_vec(pa, i, n, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_ra_pa_to_vec(pa, al_wrap((i + 1)), n, cons(xa_air_ra_pa_ref(pa, i), acc))

# Precomputes per-block use, def, param and edge-copy tables before the general liveness worklist (`lim`: the vreg id
# bound of the block-set use/def scan, 0 for maps).
def xa_air_ra_liv_precompute_loop(blks, i, nblks, lim, use_acc, def_acc, param_acc, ec_acc):
    if (i >= nblks):
        return [
            xa_air_list_to_vec(reverse(use_acc)),
            xa_air_list_to_vec(reverse(def_acc)),
            xa_air_list_to_vec(reverse(param_acc)),
            xa_air_list_to_vec(reverse(ec_acc))
        ]
    else:
        blk = al_vec_ref(blks, i)
        minsts = blk[4]
        ud = xa_air_ra_liv_blk_ud(minsts, lim)
        p_iset = xa_air_ra_iset_from_list(blk[3])
        ec_map = xa_air_ra_liv_ec_map_loop(blk[6], None)
        return xa_air_ra_liv_precompute_loop(blks, al_wrap((i + 1)), nblks, lim, cons(head(ud), use_acc), cons(tail(ud), def_acc), cons(p_iset, param_acc), cons(ec_map, ec_acc))

# Initial queued-block set of the liveness worklists holding the blocks of `bs`: a fixnum bitmask for at most 60
# blocks, else a block-set word vector (xa-air-ra-bset-has).
def xa_air_ra_liv_wl_init(bs, nblks):
    if (nblks <= 60):
        return xa_air_ra_bm_from_list_loop(bs, 0)
    else:
        return xa_air_ra_bset_fill(bs, ([0] * (al_wrap(((nblks >> 5) + 1)))))

# Enqueues the predecessor entries `pv[base + k]` (`k` in [k, e)) not already in the queued-block set `in-wl`; returns
# `(cons q in-wl)`.
def xa_air_ra_liv_q_push_pv(pv, base, k, e, q, in_wl):
    if (k >= e):
        return cons(q, in_wl)
    else:
        b = al_vec_ref(pv, al_wrap((base + k)))
        if al_truthy(xa_air_ra_bset_has(in_wl, b)):
            return xa_air_ra_liv_q_push_pv(pv, base, al_wrap((k + 1)), e, q, in_wl)
        else:
            return xa_air_ra_liv_q_push_pv(pv, base, al_wrap((k + 1)), e, xa_air_ra_q_push(b, q), xa_air_ra_bset_add(in_wl, b))

# Evaluates `live-out(B) = U_{S in succs(B)} ((live-in(S) \ params(S)) U ec-srcs(B->S))` on sorted integer sets
# (`live-in`: a persistent array, xa-air-ra-pa-ref).
def xa_air_ra_liv_compute_out(succs, nblks, live_in, param_vec, ec_map, acc):
    if (succs is None):
        return acc
    else:
        s = head(succs)
        if ((s >= 0) and (s < nblks)):
            s_in = xa_air_ra_pa_ref(live_in, s)
            ec_srcs = xa_air_ra_alist_get_int(s, ec_map)
            acc1 = (acc if (s_in is None) else xa_air_ra_iset_union_diff(acc, s_in, al_vec_ref(param_vec, s)))
            return xa_air_ra_liv_compute_out(tail(succs), nblks, live_in, param_vec, ec_map, (acc1 if (ec_srcs is None) else xa_air_ra_iset_union(acc1, ec_srcs)))
        else:
            return xa_air_ra_liv_compute_out(tail(succs), nblks, live_in, param_vec, ec_map, acc)

# Backward chaotic worklist computing sorted-set `live-in`/`live-out` fixpoints (persistent arrays) with an iteration
# cap against DoS; predecessors come from the table `pv`, queued blocks are the block set `in-wl`.
def xa_air_ra_liv_wl_loop(q, in_wl, blks, nblks, use_vec, def_vec, param_vec, ec_vec, pv, live_in, live_out, iters, max_iters):
    if al_truthy(xa_air_ra_q_empty_p(q)):
        return [live_in, live_out, iters, None]
    elif ((max_iters > 0) and (iters >= max_iters)):
        return [live_in, live_out, iters, True]
    else:
        pop = xa_air_ra_q_pop(q)
        bid = head(pop)
        q1 = tail(pop)
        in_wl1 = xa_air_ra_bset_del(in_wl, bid)
        blk = al_vec_ref(blks, bid)
        new_out = xa_air_ra_liv_compute_out(blk[5], nblks, live_in, param_vec, al_vec_ref(ec_vec, bid), None)
        old_in = xa_air_ra_pa_ref(live_in, bid)
        old_out = xa_air_ra_pa_ref(live_out, bid)
        out_same = xa_air_ra_iset_eq_p(old_out, new_out)
        keep_in = (al_bool((not (old_in is None))) if al_truthy(out_same) else None)
        new_in = (
            old_in
            if al_truthy(keep_in)
            else xa_air_ra_iset_union_diff(al_vec_ref(use_vec, bid), new_out, al_vec_ref(def_vec, bid))
        )
        live_out1 = (live_out if al_truthy(out_same) else xa_air_ra_pa_set(live_out, bid, new_out))
        if (al_truthy(keep_in) or al_truthy(xa_air_ra_iset_eq_p(old_in, new_in))):
            return xa_air_ra_liv_wl_loop(q1, in_wl1, blks, nblks, use_vec, def_vec, param_vec, ec_vec, pv, live_in, live_out1, al_wrap((iters + 1)), max_iters)
        else:
            pr = xa_air_ra_liv_q_push_pv(pv, al_wrap((2 * nblks)), xa_air_ra_lp_start(pv, bid), al_vec_ref(pv, bid), q1, in_wl1)
            return xa_air_ra_liv_wl_loop(head(pr), tail(pr), blks, nblks, use_vec, def_vec, param_vec, ec_vec, pv, xa_air_ra_pa_set(live_in, bid, new_in), live_out1, al_wrap((iters + 1)), max_iters)

# Checks whether every vreg ID fits in `0..59`, enabling the fast 60-bit fixnum bitmask liveness path.
def xa_air_ra_liv_vregs_bm_ok_p(vregs, i, n):
    if (i >= n):
        return True
    else:
        vid = (al_vec_ref(vregs, i))[0]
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
        v = head(opnds)[1]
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
        v = head(opnds)[1]
        if ((not numberp(v)) or (v < 0) or (v >= 60)):
            return -1
        else:
            return xa_air_ra_liv_bm_scan_defs(tail(opnds), (def_bm | al_wrap((1 << (v & 63)))))

# Scans one block's instructions into `(use-bm def-bm has-arena)` bitmasks, returning `nil` if any vreg ID >= 60.
def xa_air_ra_liv_bm_blk_ud_insts(minsts, i, n, use_bm, def_bm, has_a):
    if (i >= n):
        return [use_bm, def_bm, has_a]
    else:
        mi = al_vec_ref(minsts, i)
        ha = (has_a if al_truthy(has_a) else al_bool((not al_num_eq((mi[4] & 16), 0))))
        ubm = xa_air_ra_liv_bm_scan_uses(mi[1], def_bm, use_bm)
        if (ubm < 0):
            return None
        else:
            dbm = xa_air_ra_liv_bm_scan_defs(mi[2], def_bm)
            if (dbm < 0):
                return None
            else:
                return xa_air_ra_liv_bm_blk_ud_insts(minsts, al_wrap((i + 1)), n, ubm, dbm, ha)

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

# Builds a per-successor association list of edge-copy source bitmasks (`(vec)` when the block has no edge copies),
# returning `nil` if fallback to general sets is needed.
def xa_air_ra_liv_bm_ec_map_loop(ecs, ec_map):
    if (ecs is None):
        if (ec_map is None):
            return []
        else:
            return ec_map
    else:
        e = head(ecs)
        sbid = nth(0, e)
        srcs = xa_air_ra_liv_bm_ec_srcs(nth(1, e), 0)
        if (srcs < 0):
            return None
        else:
            prev = (None if vecp(ec_map) else xa_air_ra_alist_get_int(sbid, ec_map))
            merged = (srcs if (prev is None) else (prev | srcs))
            return xa_air_ra_liv_bm_ec_map_loop(tail(ecs), xa_air_ra_alist_put_int(sbid, merged, (None if vecp(ec_map) else ec_map), None))

# Precomputes bitmask use/def/param/edge-copy tables and arena presence for small-vreg functions; returns
# `(use-vec def-vec param-vec ec-vec has-arena)` or nil when an id needs the general solver.
def xa_air_ra_liv_bm_precompute_loop(blks, i, nblks, use_acc, def_acc, param_acc, ec_acc, has_a):
    if (i >= nblks):
        return [
            xa_air_list_to_vec(reverse(use_acc)),
            xa_air_list_to_vec(reverse(def_acc)),
            xa_air_list_to_vec(reverse(param_acc)),
            xa_air_list_to_vec(reverse(ec_acc)),
            has_a
        ]
    else:
        blk = al_vec_ref(blks, i)
        minsts = blk[4]
        ud = xa_air_ra_liv_bm_blk_ud_insts(minsts, 0, al_len(minsts), 0, 0, has_a)
        if (ud is None):
            return None
        else:
            p_bm = xa_air_ra_bm_from_list_loop(blk[3], 0)
            if (p_bm < 0):
                return None
            else:
                ec_map = xa_air_ra_liv_bm_ec_map_loop(blk[6], None)
                if (ec_map is None):
                    return None
                else:
                    return xa_air_ra_liv_bm_precompute_loop(blks, al_wrap((i + 1)), nblks, cons(nth(0, ud), use_acc), cons(nth(1, ud), def_acc), cons(p_bm, param_acc), cons(ec_map, ec_acc), nth(2, ud))

# Initial bitmask-solver state: `2W*n + n + W` zeros with the queued flags of `bs` set when `wl` is -1.
# local
# !unique: -> !i64-vec
def xa_air_ra_liv_st_new(bs, wl, w, n) -> list[int]:
    st: list[int] = ([0] * (al_wrap((al_wrap((al_wrap((al_wrap((2 * w)) * n)) + n)) + w))))  # !unique
    if (wl < 0):
        return xa_air_ra_liv_st_flags(bs, al_wrap((al_wrap((2 * w)) * n)), st)
    else:
        return st

# Sets the queued flags (base slot `base`) of the blocks of `bs`.
# local
# !unique: st: !i64-vec, -> !i64-vec
def xa_air_ra_liv_st_flags(bs, base, st: list[int]) -> list[int]:
    if (bs is None):
        return st
    else:
        return xa_air_ra_liv_st_flags(tail(bs), base, i64_vec_set(st, al_wrap((base + head(bs))), 1))

# Initial queued set `wl` of a bitmask solver: the fixnum mask of `bs` for at most 60 blocks, else -1 (flags in `st`).
def xa_air_ra_liv_st_wl(bs, nblks):
    if (nblks <= 60):
        b0 = xa_air_ra_bm_from_list_loop(bs, 0)
        if (b0 < 0):
            return -1
        else:
            return b0
    else:
        return -1

# 60-bit live-out of a block: ORs `(live-in(S) & ~params(S)) | ec-srcs(B->S)` over its successors `succs` into the
# scratch slot `st[3n]`.
# local
# !unique: st: !i64-vec, -> !i64-vec
def xa_air_ra_liv_bm_out(succs, n, param_vec, ec_map, acc, st: list[int]) -> list[int]:
    if (succs is None):
        return i64_vec_set(st, al_wrap((3 * n)), acc)
    else:
        s = head(succs)
        if ((s >= 0) and (s < n)):
            ec0 = (None if vecp(ec_map) else xa_air_ra_alist_get_int(s, ec_map))
            edge_live = (xa_air_ra_bm_andnot(al_vec_ref(st, s), al_vec_ref(param_vec, s)) | (0 if (ec0 is None) else ec0))
            return xa_air_ra_liv_bm_out(tail(succs), n, param_vec, ec_map, (acc | edge_live), st)
        else:
            return xa_air_ra_liv_bm_out(tail(succs), n, param_vec, ec_map, acc, st)

# 60-bit worklist (see the section comment): one state read per successor and at most two writes per work item.
# local
# !unique: st: !i64-vec
def xa_air_ra_liv_bm_wl_loop(q, wl, k, e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st: list[int], iters, max_iters):
    if (k < e):
        b = al_vec_ref(pv, al_wrap((al_wrap((2 * n)) + k)))
        if (wl >= 0):
            bit = al_wrap((1 << (b & 63)))
            if al_num_eq((wl & bit), 0):
                return xa_air_ra_liv_bm_wl_loop(xa_air_ra_q_push(b, q), (wl | bit), al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
            else:
                return xa_air_ra_liv_bm_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
        elif al_num_eq(al_vec_ref(st, al_wrap((al_wrap((2 * n)) + b))), 0):
            return xa_air_ra_liv_bm_wl_loop(xa_air_ra_q_push(b, q), wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, i64_vec_set(st, al_wrap((al_wrap((2 * n)) + b)), 1), iters, max_iters)
        else:
            return xa_air_ra_liv_bm_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
    elif al_truthy(xa_air_ra_q_empty_p(q)):
        return [st, iters, None]
    elif ((max_iters > 0) and (iters >= max_iters)):
        return [st, iters, True]
    else:
        pop = xa_air_ra_q_pop(q)
        bid = head(pop)
        q1 = tail(pop)
        st1: list[int] = (i64_vec_set(st, al_wrap((al_wrap((2 * n)) + bid)), 0) if (wl < 0) else st)  # !unique
        st2: list[int] = xa_air_ra_liv_bm_out((al_vec_ref(blks, bid))[5], n, param_vec, al_vec_ref(ec_vec, bid), 0, st1)  # !unique
        new_out = al_vec_ref(st2, al_wrap((3 * n)))
        new_in = (al_vec_ref(use_vec, bid) | xa_air_ra_bm_andnot(new_out, al_vec_ref(def_vec, bid)))
        same_in = al_bool(al_num_eq(new_in, al_vec_ref(st2, bid)))
        st3: list[int] = (
            st2
            if (al_truthy(same_in) and al_num_eq(new_out, al_vec_ref(st2, al_wrap((n + bid)))))
            else i64_vec_set(i64_vec_set(st2, bid, new_in), al_wrap((n + bid)), new_out)
        )  # !unique
        wl1 = (wl if (wl < 0) else xa_air_ra_bm_andnot(wl, al_wrap((1 << (bid & 63)))))
        if al_truthy(same_in):
            return xa_air_ra_liv_bm_wl_loop(q1, wl1, 0, 0, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st3, al_wrap((iters + 1)), max_iters)
        else:
            return xa_air_ra_liv_bm_wl_loop(q1, wl1, xa_air_ra_lp_start(pv, bid), al_vec_ref(pv, bid), blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st3, al_wrap((iters + 1)), max_iters)

# Decodes the live-in and live-out masks of blocks [i, n) of a 60-bit solver state `st` in one pass.
def xa_air_ra_liv_bm_decode(i, n, st, ins, outs):
    if (i >= n):
        return cons(xa_air_list_to_vec(reverse(ins)), xa_air_list_to_vec(reverse(outs)))
    else:
        return xa_air_ra_liv_bm_decode(al_wrap((i + 1)), n, st, cons(xa_air_ra_bm_to_list(al_vec_ref(st, i)), ins), cons(xa_air_ra_bm_to_list(al_vec_ref(st, al_wrap((n + i)))), outs))

# General unbounded-vreg backward liveness solver using sorted integer sets and a bounded FIFO worklist.
def xa_air_ra_liveness_general(mfn, order, max_iters):
    blks = mfn[3]
    nblks = al_len(blks)
    vregs = mfn[2]
    nv = al_len(vregs)
    lim = (nv if ((nv <= 1024) and al_truthy(xa_air_ra_liv_vregs_lim_ok_p(vregs, 0, nv, nv))) else 0)
    pre = xa_air_ra_liv_precompute_loop(blks, 0, nblks, lim, None, None, None, None)
    init_front = reverse(order)
    eff_max = (max_iters if (numberp(max_iters) and (max_iters > 0)) else al_wrap((nblks * 32)))
    res = xa_air_ra_liv_wl_loop(cons(init_front, None), xa_air_ra_liv_wl_init(init_front, nblks), blks, nblks, nth(0, pre), nth(1, pre), nth(2, pre), nth(3, pre), xa_air_ra_liv_preds_pv(blks, nblks), xa_air_ra_pa_new(nblks), xa_air_ra_pa_new(nblks), 0, eff_max)
    return [
        xa_air_ra_pa_to_vec(nth(0, res), 0, nblks, None),
        xa_air_ra_pa_to_vec(nth(1, res), 0, nblks, None),
        nth(2, res),
        nth(3, res),
        True
    ]

# Checks whether all vregs carry valid IDs in `0..lim-1` so a fixed-width bitmask liveness solver applies.
def xa_air_ra_liv_vregs_lim_ok_p(vregs, i, n, lim):
    if (i >= n):
        return True
    else:
        vid = (al_vec_ref(vregs, i))[0]
        if (numberp(vid) and (vid >= 0) and (vid < lim)):
            return xa_air_ra_liv_vregs_lim_ok_p(vregs, al_wrap((i + 1)), n, lim)
        else:
            return None

# 2-word (120-bit) bitmask liveness helpers for functions with 61..120 vregs.
# Scans instruction use operands into a 2-word `(lo . hi)` use bitmask, skipping vregs already defined in the block.
def xa_air_ra_liv_bm2_scan_uses(opnds, d0, d1, u0, u1):
    if (opnds is None):
        return cons(u0, u1)
    else:
        v = head(opnds)[1]
        if ((not numberp(v)) or (v < 0) or (v >= 120)):
            return None
        elif (v < 60):
            bit = al_wrap((1 << (v & 63)))
            return xa_air_ra_liv_bm2_scan_uses(tail(opnds), d0, d1, ((u0 | bit) if al_num_eq((d0 & bit), 0) else u0), u1)
        else:
            bit = al_wrap((1 << (al_wrap((v - 60)) & 63)))
            return xa_air_ra_liv_bm2_scan_uses(tail(opnds), d0, d1, u0, ((u1 | bit) if al_num_eq((d1 & bit), 0) else u1))

# Scans instruction def operands into a 2-word `(lo . hi)` def bitmask.
def xa_air_ra_liv_bm2_scan_defs(opnds, d0, d1):
    if (opnds is None):
        return cons(d0, d1)
    else:
        v = head(opnds)[1]
        if ((not numberp(v)) or (v < 0) or (v >= 120)):
            return None
        elif (v < 60):
            return xa_air_ra_liv_bm2_scan_defs(tail(opnds), (d0 | al_wrap((1 << (v & 63)))), d1)
        else:
            return xa_air_ra_liv_bm2_scan_defs(tail(opnds), d0, (d1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))))

# Computes 2-word `(use-pair def-pair has-arena)` for one block's instructions.
def xa_air_ra_liv_bm2_blk_ud(minsts, i, n, u0, u1, d0, d1, has_a):
    if (i >= n):
        return [cons(u0, u1), cons(d0, d1), has_a]
    else:
        mi = al_vec_ref(minsts, i)
        ha = (has_a if al_truthy(has_a) else al_bool((not al_num_eq((mi[4] & 16), 0))))
        ur = xa_air_ra_liv_bm2_scan_uses(mi[1], d0, d1, u0, u1)
        if (ur is None):
            return None
        else:
            dr = xa_air_ra_liv_bm2_scan_defs(mi[2], d0, d1)
            if (dr is None):
                return None
            else:
                return xa_air_ra_liv_bm2_blk_ud(minsts, al_wrap((i + 1)), n, head(ur), tail(ur), head(dr), tail(dr), ha)

# Encodes a list of vreg IDs in `0..119` into a 2-word `(lo . hi)` bitmask, or nil on out-of-range.
def xa_air_ra_bm2_from_list(xs, w0, w1):
    if (xs is None):
        return cons(w0, w1)
    else:
        v = head(xs)
        if ((not numberp(v)) or (v < 0) or (v >= 120)):
            return None
        elif (v < 60):
            return xa_air_ra_bm2_from_list(tail(xs), (w0 | al_wrap((1 << (v & 63)))), w1)
        else:
            return xa_air_ra_bm2_from_list(tail(xs), w0, (w1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))))

# Encodes edge-copy source vreg IDs in `0..119` into a 2-word `(lo . hi)` bitmask, or nil on out-of-range.
def xa_air_ra_liv_bm2_ec_srcs(pairs, w0, w1):
    if (pairs is None):
        return cons(w0, w1)
    else:
        v = tail(head(pairs))
        if ((not numberp(v)) or (v < 0) or (v >= 120)):
            return None
        elif (v < 60):
            return xa_air_ra_liv_bm2_ec_srcs(tail(pairs), (w0 | al_wrap((1 << (v & 63)))), w1)
        else:
            return xa_air_ra_liv_bm2_ec_srcs(tail(pairs), w0, (w1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))))

# Builds a per-successor assoc list of 2-word edge-copy source bitmasks, or nil if out-of-range.
def xa_air_ra_liv_bm2_ec_map(ecs, ec_map):
    if (ecs is None):
        if (ec_map is None):
            return []
        else:
            return ec_map
    else:
        e = head(ecs)
        sbid = nth(0, e)
        srcs = xa_air_ra_liv_bm2_ec_srcs(nth(1, e), 0, 0)
        if (srcs is None):
            return None
        else:
            prev = (None if vecp(ec_map) else xa_air_ra_alist_get_int(sbid, ec_map))
            merged = (srcs if (prev is None) else cons((head(prev) | head(srcs)), (tail(prev) | tail(srcs))))
            return xa_air_ra_liv_bm2_ec_map(tail(ecs), xa_air_ra_alist_put_int(sbid, merged, (None if vecp(ec_map) else ec_map), None))

# Precomputes 2-word bitmask tables and arena presence across all blocks; returns
# `(use-vec def-vec param-vec ec-vec has-arena)` or nil.
def xa_air_ra_liv_bm2_precompute(blks, i, nblks, use_acc, def_acc, param_acc, ec_acc, has_a):
    if (i >= nblks):
        return [
            xa_air_list_to_vec(reverse(use_acc)),
            xa_air_list_to_vec(reverse(def_acc)),
            xa_air_list_to_vec(reverse(param_acc)),
            xa_air_list_to_vec(reverse(ec_acc)),
            has_a
        ]
    else:
        blk = al_vec_ref(blks, i)
        minsts = blk[4]
        ud = xa_air_ra_liv_bm2_blk_ud(minsts, 0, al_len(minsts), 0, 0, 0, 0, has_a)
        if (ud is None):
            return None
        else:
            p_bm = xa_air_ra_bm2_from_list(blk[3], 0, 0)
            if (p_bm is None):
                return None
            else:
                ec_map = xa_air_ra_liv_bm2_ec_map(blk[6], None)
                if (ec_map is None):
                    return None
                else:
                    return xa_air_ra_liv_bm2_precompute(blks, al_wrap((i + 1)), nblks, cons(nth(0, ud), use_acc), cons(nth(1, ud), def_acc), cons(p_bm, param_acc), cons(ec_map, ec_acc), nth(2, ud))

# 120-bit live-out of a block over its successors `succs` (live-in words `st[2s]`, `st[2s+1]`) into the scratch
# slots `st[5n]`, `st[5n+1]`.
# local
# !unique: st: !i64-vec, -> !i64-vec
def xa_air_ra_liv_bm2_out(succs, n, param_vec, ec_map, a0, a1, st: list[int]) -> list[int]:
    if (succs is None):
        return i64_vec_set(i64_vec_set(st, al_wrap((5 * n)), a0), al_wrap((al_wrap((5 * n)) + 1)), a1)
    else:
        s = head(succs)
        if ((s >= 0) and (s < n)):
            sp = al_vec_ref(param_vec, s)
            ec = (None if vecp(ec_map) else xa_air_ra_alist_get_int(s, ec_map))
            e0 = (xa_air_ra_bm_andnot(al_vec_ref(st, al_wrap((2 * s))), head(sp)) | (0 if (ec is None) else head(ec)))
            e1 = (xa_air_ra_bm_andnot(al_vec_ref(st, al_wrap((al_wrap((2 * s)) + 1))), tail(sp)) | (0 if (ec is None) else tail(ec)))
            return xa_air_ra_liv_bm2_out(tail(succs), n, param_vec, ec_map, (a0 | e0), (a1 | e1), st)
        else:
            return xa_air_ra_liv_bm2_out(tail(succs), n, param_vec, ec_map, a0, a1, st)

# 120-bit worklist (see the bitmask solver section comment, W = 2).
# local
# !unique: st: !i64-vec
def xa_air_ra_liv_bm2_wl_loop(q, wl, k, e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st: list[int], iters, max_iters):
    if (k < e):
        b = al_vec_ref(pv, al_wrap((al_wrap((2 * n)) + k)))
        if (wl >= 0):
            bit = al_wrap((1 << (b & 63)))
            if al_num_eq((wl & bit), 0):
                return xa_air_ra_liv_bm2_wl_loop(xa_air_ra_q_push(b, q), (wl | bit), al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
            else:
                return xa_air_ra_liv_bm2_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
        elif al_num_eq(al_vec_ref(st, al_wrap((al_wrap((4 * n)) + b))), 0):
            return xa_air_ra_liv_bm2_wl_loop(xa_air_ra_q_push(b, q), wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, i64_vec_set(st, al_wrap((al_wrap((4 * n)) + b)), 1), iters, max_iters)
        else:
            return xa_air_ra_liv_bm2_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
    elif al_truthy(xa_air_ra_q_empty_p(q)):
        return [st, iters, None]
    elif ((max_iters > 0) and (iters >= max_iters)):
        return [st, iters, True]
    else:
        pop = xa_air_ra_q_pop(q)
        bid = head(pop)
        q1 = tail(pop)
        st1: list[int] = (i64_vec_set(st, al_wrap((al_wrap((4 * n)) + bid)), 0) if (wl < 0) else st)  # !unique
        st2: list[int] = xa_air_ra_liv_bm2_out((al_vec_ref(blks, bid))[5], n, param_vec, al_vec_ref(ec_vec, bid), 0, 0, st1)  # !unique
        no0 = al_vec_ref(st2, al_wrap((5 * n)))
        no1 = al_vec_ref(st2, al_wrap((al_wrap((5 * n)) + 1)))
        uv = al_vec_ref(use_vec, bid)
        dv = al_vec_ref(def_vec, bid)
        ni0 = (head(uv) | xa_air_ra_bm_andnot(no0, head(dv)))
        ni1 = (tail(uv) | xa_air_ra_bm_andnot(no1, tail(dv)))
        ib = al_wrap((2 * bid))
        ob = al_wrap((al_wrap((2 * n)) + ib))
        in_same = (
            al_bool(al_num_eq(ni0, al_vec_ref(st2, ib))) and
            al_bool(al_num_eq(ni1, al_vec_ref(st2, al_wrap((ib + 1)))))
        )
        out_same = (
            al_bool(al_num_eq(no0, al_vec_ref(st2, ob))) and
            al_bool(al_num_eq(no1, al_vec_ref(st2, al_wrap((ob + 1)))))
        )
        st3: list[int] = (st2 if al_truthy(out_same) else i64_vec_set(i64_vec_set(st2, ob, no0), al_wrap((ob + 1)), no1))  # !unique
        st4: list[int] = (st3 if al_truthy(in_same) else i64_vec_set(i64_vec_set(st3, ib, ni0), al_wrap((ib + 1)), ni1))  # !unique
        wl1 = (wl if (wl < 0) else xa_air_ra_bm_andnot(wl, al_wrap((1 << (bid & 63)))))
        if al_truthy(in_same):
            return xa_air_ra_liv_bm2_wl_loop(q1, wl1, 0, 0, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st4, al_wrap((iters + 1)), max_iters)
        else:
            return xa_air_ra_liv_bm2_wl_loop(q1, wl1, xa_air_ra_lp_start(pv, bid), al_vec_ref(pv, bid), blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st4, al_wrap((iters + 1)), max_iters)

# Decodes the 2-word sets of blocks [i, n) at word base `base` of a 120-bit solver state `st` into canonical
# ascending integer-set lists (a block vector).
def xa_air_ra_liv_bm2_decode(st, base, i, n, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        k = al_wrap((base + al_wrap((2 * i))))
        return xa_air_ra_liv_bm2_decode(st, base, al_wrap((i + 1)), n, cons(
            reverse(xa_air_ra_bm_to_list_rev(al_vec_ref(st, al_wrap((k + 1))), 60, xa_air_ra_bm_to_list_rev(al_vec_ref(st, k), 0, None))),
            acc
        ))

# 4-word (240-bit) bitmask liveness helpers for functions with 121..240 vregs (zero inner loops).
# Scans use operands into a 4-word `(vec u0 u1 u2 u3)` bitmask, skipping vregs already defined in the block.
def xa_air_ra_liv_bm4_scan_uses(opnds, d0, d1, d2, d3, u0, u1, u2, u3):
    if (opnds is None):
        return [u0, u1, u2, u3]
    else:
        v = head(opnds)[1]
        if ((not numberp(v)) or (v < 0) or (v >= 240)):
            return None
        elif (v < 120):
            if (v < 60):
                bit = al_wrap((1 << (v & 63)))
                return xa_air_ra_liv_bm4_scan_uses(tail(opnds), d0, d1, d2, d3, ((u0 | bit) if al_num_eq((d0 & bit), 0) else u0), u1, u2, u3)
            else:
                bit = al_wrap((1 << (al_wrap((v - 60)) & 63)))
                return xa_air_ra_liv_bm4_scan_uses(tail(opnds), d0, d1, d2, d3, u0, ((u1 | bit) if al_num_eq((d1 & bit), 0) else u1), u2, u3)
        elif (v < 180):
            bit = al_wrap((1 << (al_wrap((v - 120)) & 63)))
            return xa_air_ra_liv_bm4_scan_uses(tail(opnds), d0, d1, d2, d3, u0, u1, ((u2 | bit) if al_num_eq((d2 & bit), 0) else u2), u3)
        else:
            bit = al_wrap((1 << (al_wrap((v - 180)) & 63)))
            return xa_air_ra_liv_bm4_scan_uses(tail(opnds), d0, d1, d2, d3, u0, u1, u2, ((u3 | bit) if al_num_eq((d3 & bit), 0) else u3))

# Scans def operands into a 4-word `(vec d0 d1 d2 d3)` bitmask.
def xa_air_ra_liv_bm4_scan_defs(opnds, d0, d1, d2, d3):
    if (opnds is None):
        return [d0, d1, d2, d3]
    else:
        v = head(opnds)[1]
        if ((not numberp(v)) or (v < 0) or (v >= 240)):
            return None
        elif (v < 120):
            if (v < 60):
                return xa_air_ra_liv_bm4_scan_defs(tail(opnds), (d0 | al_wrap((1 << (v & 63)))), d1, d2, d3)
            else:
                return xa_air_ra_liv_bm4_scan_defs(tail(opnds), d0, (d1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))), d2, d3)
        elif (v < 180):
            return xa_air_ra_liv_bm4_scan_defs(tail(opnds), d0, d1, (d2 | al_wrap((1 << (al_wrap((v - 120)) & 63)))), d3)
        else:
            return xa_air_ra_liv_bm4_scan_defs(tail(opnds), d0, d1, d2, (d3 | al_wrap((1 << (al_wrap((v - 180)) & 63)))))

# Computes 4-word `(use-vec def-vec has-arena)` for one block's instructions.
def xa_air_ra_liv_bm4_blk_ud(minsts, i, n, u0, u1, u2, u3, d0, d1, d2, d3, has_a):
    if (i >= n):
        return [[u0, u1, u2, u3], [d0, d1, d2, d3], has_a]
    else:
        mi = al_vec_ref(minsts, i)
        ha = (has_a if al_truthy(has_a) else al_bool((not al_num_eq((mi[4] & 16), 0))))
        ur = xa_air_ra_liv_bm4_scan_uses(mi[1], d0, d1, d2, d3, u0, u1, u2, u3)
        if (ur is None):
            return None
        else:
            dr = xa_air_ra_liv_bm4_scan_defs(mi[2], d0, d1, d2, d3)
            if (dr is None):
                return None
            else:
                return xa_air_ra_liv_bm4_blk_ud(minsts, al_wrap((i + 1)), n, ur[0], ur[1], ur[2], ur[3], dr[0], dr[1], dr[2], dr[3], ha)

# Encodes integer IDs in `0..239` into a 4-word vector bitmask, or nil on out-of-range.
def xa_air_ra_bm4_from_list(xs, w0, w1, w2, w3):
    if (xs is None):
        return [w0, w1, w2, w3]
    else:
        v = head(xs)
        if ((not numberp(v)) or (v < 0) or (v >= 240)):
            return None
        elif (v < 120):
            if (v < 60):
                return xa_air_ra_bm4_from_list(tail(xs), (w0 | al_wrap((1 << (v & 63)))), w1, w2, w3)
            else:
                return xa_air_ra_bm4_from_list(tail(xs), w0, (w1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))), w2, w3)
        elif (v < 180):
            return xa_air_ra_bm4_from_list(tail(xs), w0, w1, (w2 | al_wrap((1 << (al_wrap((v - 120)) & 63)))), w3)
        else:
            return xa_air_ra_bm4_from_list(tail(xs), w0, w1, w2, (w3 | al_wrap((1 << (al_wrap((v - 180)) & 63)))))

# Encodes edge-copy source vreg IDs in `0..239` into a 4-word vector bitmask, or nil on out-of-range.
def xa_air_ra_liv_bm4_ec_srcs(pairs, w0, w1, w2, w3):
    if (pairs is None):
        return [w0, w1, w2, w3]
    else:
        v = tail(head(pairs))
        if ((not numberp(v)) or (v < 0) or (v >= 240)):
            return None
        elif (v < 120):
            if (v < 60):
                return xa_air_ra_liv_bm4_ec_srcs(tail(pairs), (w0 | al_wrap((1 << (v & 63)))), w1, w2, w3)
            else:
                return xa_air_ra_liv_bm4_ec_srcs(tail(pairs), w0, (w1 | al_wrap((1 << (al_wrap((v - 60)) & 63)))), w2, w3)
        elif (v < 180):
            return xa_air_ra_liv_bm4_ec_srcs(tail(pairs), w0, w1, (w2 | al_wrap((1 << (al_wrap((v - 120)) & 63)))), w3)
        else:
            return xa_air_ra_liv_bm4_ec_srcs(tail(pairs), w0, w1, w2, (w3 | al_wrap((1 << (al_wrap((v - 180)) & 63)))))

# Builds a per-successor assoc list of 4-word edge-copy source bitmasks, or nil if out-of-range.
def xa_air_ra_liv_bm4_ec_map(ecs, ec_map):
    if (ecs is None):
        if (ec_map is None):
            return []
        else:
            return ec_map
    else:
        e = head(ecs)
        sbid = nth(0, e)
        srcs = xa_air_ra_liv_bm4_ec_srcs(nth(1, e), 0, 0, 0, 0)
        if (srcs is None):
            return None
        else:
            prev = (None if vecp(ec_map) else xa_air_ra_alist_get_int(sbid, ec_map))
            merged = (
                srcs
                if (prev is None)
                else [(prev[0] | srcs[0]), (prev[1] | srcs[1]), (prev[2] | srcs[2]), (prev[3] | srcs[3])]
            )
            return xa_air_ra_liv_bm4_ec_map(tail(ecs), xa_air_ra_alist_put_int(sbid, merged, (None if vecp(ec_map) else ec_map), None))

# Precomputes 4-word bitmask tables and arena presence across all blocks; returns
# `(use-vec def-vec param-vec ec-vec has-arena)` or nil.
def xa_air_ra_liv_bm4_precompute(blks, i, nblks, use_acc, def_acc, param_acc, ec_acc, has_a):
    if (i >= nblks):
        return [
            xa_air_list_to_vec(reverse(use_acc)),
            xa_air_list_to_vec(reverse(def_acc)),
            xa_air_list_to_vec(reverse(param_acc)),
            xa_air_list_to_vec(reverse(ec_acc)),
            has_a
        ]
    else:
        blk = al_vec_ref(blks, i)
        minsts = blk[4]
        ud = xa_air_ra_liv_bm4_blk_ud(minsts, 0, al_len(minsts), 0, 0, 0, 0, 0, 0, 0, 0, has_a)
        if (ud is None):
            return None
        else:
            p_bm = xa_air_ra_bm4_from_list(blk[3], 0, 0, 0, 0)
            if (p_bm is None):
                return None
            else:
                ec_map = xa_air_ra_liv_bm4_ec_map(blk[6], None)
                if (ec_map is None):
                    return None
                else:
                    return xa_air_ra_liv_bm4_precompute(blks, al_wrap((i + 1)), nblks, cons(nth(0, ud), use_acc), cons(nth(1, ud), def_acc), cons(p_bm, param_acc), cons(ec_map, ec_acc), nth(2, ud))

# 240-bit live-out of a block over its successors `succs` (live-in words `st[4s..4s+3]`) into the scratch slots
# `st[9n..9n+3]`.
# local
# !unique: st: !i64-vec, -> !i64-vec
def xa_air_ra_liv_bm4_out(succs, n, param_vec, ec_map, a0, a1, a2, a3, st: list[int]) -> list[int]:
    if (succs is None):
        x = al_wrap((9 * n))
        return i64_vec_set(
            i64_vec_set(i64_vec_set(i64_vec_set(st, x, a0), al_wrap((x + 1)), a1), al_wrap((x + 2)), a2),
            al_wrap((x + 3)),
            a3
        )
    else:
        s = head(succs)
        if ((s >= 0) and (s < n)):
            sp = al_vec_ref(param_vec, s)
            ec = (None if vecp(ec_map) else xa_air_ra_alist_get_int(s, ec_map))
            b = al_wrap((4 * s))
            e0 = (xa_air_ra_bm_andnot(al_vec_ref(st, b), sp[0]) | (0 if (ec is None) else ec[0]))
            e1 = (xa_air_ra_bm_andnot(al_vec_ref(st, al_wrap((b + 1))), sp[1]) | (0 if (ec is None) else ec[1]))
            e2 = (xa_air_ra_bm_andnot(al_vec_ref(st, al_wrap((b + 2))), sp[2]) | (0 if (ec is None) else ec[2]))
            e3 = (xa_air_ra_bm_andnot(al_vec_ref(st, al_wrap((b + 3))), sp[3]) | (0 if (ec is None) else ec[3]))
            return xa_air_ra_liv_bm4_out(tail(succs), n, param_vec, ec_map, (a0 | e0), (a1 | e1), (a2 | e2), (a3 | e3), st)
        else:
            return xa_air_ra_liv_bm4_out(tail(succs), n, param_vec, ec_map, a0, a1, a2, a3, st)

# 240-bit worklist (see the bitmask solver section comment, W = 4).
# local
# !unique: st: !i64-vec
def xa_air_ra_liv_bm4_wl_loop(q, wl, k, e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st: list[int], iters, max_iters):
    if (k < e):
        b = al_vec_ref(pv, al_wrap((al_wrap((2 * n)) + k)))
        if (wl >= 0):
            bit = al_wrap((1 << (b & 63)))
            if al_num_eq((wl & bit), 0):
                return xa_air_ra_liv_bm4_wl_loop(xa_air_ra_q_push(b, q), (wl | bit), al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
            else:
                return xa_air_ra_liv_bm4_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
        elif al_num_eq(al_vec_ref(st, al_wrap((al_wrap((8 * n)) + b))), 0):
            return xa_air_ra_liv_bm4_wl_loop(xa_air_ra_q_push(b, q), wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, i64_vec_set(st, al_wrap((al_wrap((8 * n)) + b)), 1), iters, max_iters)
        else:
            return xa_air_ra_liv_bm4_wl_loop(q, wl, al_wrap((k + 1)), e, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st, iters, max_iters)
    elif al_truthy(xa_air_ra_q_empty_p(q)):
        return [st, iters, None]
    elif ((max_iters > 0) and (iters >= max_iters)):
        return [st, iters, True]
    else:
        pop = xa_air_ra_q_pop(q)
        bid = head(pop)
        q1 = tail(pop)
        st1: list[int] = (i64_vec_set(st, al_wrap((al_wrap((8 * n)) + bid)), 0) if (wl < 0) else st)  # !unique
        st2: list[int] = xa_air_ra_liv_bm4_out((al_vec_ref(blks, bid))[5], n, param_vec, al_vec_ref(ec_vec, bid), 0, 0, 0, 0, st1)  # !unique
        x = al_wrap((9 * n))
        no0 = al_vec_ref(st2, x)
        no1 = al_vec_ref(st2, al_wrap((x + 1)))
        no2 = al_vec_ref(st2, al_wrap((x + 2)))
        no3 = al_vec_ref(st2, al_wrap((x + 3)))
        uv = al_vec_ref(use_vec, bid)
        dv = al_vec_ref(def_vec, bid)
        ni0 = (uv[0] | xa_air_ra_bm_andnot(no0, dv[0]))
        ni1 = (uv[1] | xa_air_ra_bm_andnot(no1, dv[1]))
        ni2 = (uv[2] | xa_air_ra_bm_andnot(no2, dv[2]))
        ni3 = (uv[3] | xa_air_ra_bm_andnot(no3, dv[3]))
        ib = al_wrap((4 * bid))
        ob = al_wrap((al_wrap((4 * n)) + ib))
        in_same = (
            al_bool(al_num_eq(ni0, al_vec_ref(st2, ib))) and
            (
                al_bool(al_num_eq(ni1, al_vec_ref(st2, al_wrap((ib + 1))))) and
                (
                    al_bool(al_num_eq(ni2, al_vec_ref(st2, al_wrap((ib + 2))))) and
                    al_bool(al_num_eq(ni3, al_vec_ref(st2, al_wrap((ib + 3)))))
                )
            )
        )
        out_same = (
            al_bool(al_num_eq(no0, al_vec_ref(st2, ob))) and
            (
                al_bool(al_num_eq(no1, al_vec_ref(st2, al_wrap((ob + 1))))) and
                (
                    al_bool(al_num_eq(no2, al_vec_ref(st2, al_wrap((ob + 2))))) and
                    al_bool(al_num_eq(no3, al_vec_ref(st2, al_wrap((ob + 3)))))
                )
            )
        )
        st3: list[int] = (
            st2
            if al_truthy(out_same)
            else i64_vec_set(
                i64_vec_set(i64_vec_set(i64_vec_set(st2, ob, no0), al_wrap((ob + 1)), no1), al_wrap((ob + 2)), no2),
                al_wrap((ob + 3)),
                no3
            )
        )  # !unique
        st4: list[int] = (
            st3
            if al_truthy(in_same)
            else i64_vec_set(
                i64_vec_set(i64_vec_set(i64_vec_set(st3, ib, ni0), al_wrap((ib + 1)), ni1), al_wrap((ib + 2)), ni2),
                al_wrap((ib + 3)),
                ni3
            )
        )  # !unique
        wl1 = (wl if (wl < 0) else xa_air_ra_bm_andnot(wl, al_wrap((1 << (bid & 63)))))
        if al_truthy(in_same):
            return xa_air_ra_liv_bm4_wl_loop(q1, wl1, 0, 0, blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st4, al_wrap((iters + 1)), max_iters)
        else:
            return xa_air_ra_liv_bm4_wl_loop(q1, wl1, xa_air_ra_lp_start(pv, bid), al_vec_ref(pv, bid), blks, n, use_vec, def_vec, param_vec, ec_vec, pv, st4, al_wrap((iters + 1)), max_iters)

# Decodes the 4-word sets of blocks [i, n) at word base `base` of a 240-bit solver state `st` into canonical
# ascending integer-set lists (a block vector).
def xa_air_ra_liv_bm4_decode(st, base, i, n, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        k = al_wrap((base + al_wrap((4 * i))))
        return xa_air_ra_liv_bm4_decode(st, base, al_wrap((i + 1)), n, cons(
            reverse(xa_air_ra_bm_to_list_rev(al_vec_ref(st, al_wrap((k + 3))), 180, xa_air_ra_bm_to_list_rev(al_vec_ref(st, al_wrap((k + 2))), 120, xa_air_ra_bm_to_list_rev(al_vec_ref(st, al_wrap((k + 1))), 60, xa_air_ra_bm_to_list_rev(al_vec_ref(st, k), 0, None))))),
            acc
        ))

# General-solver liveness of `mfn` reporting the arena presence `has-a` found by a bitmask precompute (the fallback of
# the bitmask solvers for functions whose state vector would exceed the in-place size cap).
def xa_air_ra_liveness_general_ha(mfn, order, max_iters, has_a):
    g = xa_air_ra_liveness_general(mfn, order, max_iters)
    return [nth(0, g), nth(1, g), nth(2, g), nth(3, g), has_a]

# Top-level liveness entry point dispatching to 60-bit, 120-bit, or 240-bit bitmask solvers before falling back
# to sorted integer sets; returns `(live-in live-out iters truncated-p has-arena-p)`. A bitmask solver keeps its
# in-place state vector within 4000 slots (larger vectors leave the nursery, where every in-place update copies).
def xa_air_ra_liveness(mfn, order, max_iters):
    blks = mfn[3]
    nblks = al_len(blks)
    vregs = mfn[2]
    nv = al_len(vregs)
    if al_num_eq(nblks, 0):
        return [[], [], 0, None, None]
    elif ((nv <= 60) and al_truthy(xa_air_ra_liv_vregs_bm_ok_p(vregs, 0, nv))):
        pre = xa_air_ra_liv_bm_precompute_loop(blks, 0, nblks, None, None, None, None, None)
        if (pre is None):
            return xa_air_ra_liveness_general(mfn, order, max_iters)
        elif (nblks > 1333):
            return xa_air_ra_liveness_general_ha(mfn, order, max_iters, nth(4, pre))
        else:
            init_front = reverse(order)
            wl = xa_air_ra_liv_st_wl(init_front, nblks)
            eff_max = (max_iters if (numberp(max_iters) and (max_iters > 0)) else al_wrap((nblks * 32)))
            res = xa_air_ra_liv_bm_wl_loop(cons(init_front, None), wl, 0, 0, blks, nblks, nth(0, pre), nth(1, pre), nth(2, pre), nth(3, pre), xa_air_ra_liv_preds_pv(blks, nblks), xa_air_ra_liv_st_new(init_front, wl, 1, nblks), 0, eff_max)
            sets = xa_air_ra_liv_bm_decode(0, nblks, nth(0, res), None, None)
            return [head(sets), tail(sets), nth(1, res), nth(2, res), nth(4, pre)]
    elif ((nv <= 120) and al_truthy(xa_air_ra_liv_vregs_lim_ok_p(vregs, 0, nv, 120))):
        pre = xa_air_ra_liv_bm2_precompute(blks, 0, nblks, None, None, None, None, None)
        if (pre is None):
            return xa_air_ra_liveness_general(mfn, order, max_iters)
        elif (nblks > 799):
            return xa_air_ra_liveness_general_ha(mfn, order, max_iters, nth(4, pre))
        else:
            init_front = reverse(order)
            wl = xa_air_ra_liv_st_wl(init_front, nblks)
            eff_max = (max_iters if (numberp(max_iters) and (max_iters > 0)) else al_wrap((nblks * 32)))
            res = xa_air_ra_liv_bm2_wl_loop(cons(init_front, None), wl, 0, 0, blks, nblks, nth(0, pre), nth(1, pre), nth(2, pre), nth(3, pre), xa_air_ra_liv_preds_pv(blks, nblks), xa_air_ra_liv_st_new(init_front, wl, 2, nblks), 0, eff_max)
            st = nth(0, res)
            return [
                xa_air_ra_liv_bm2_decode(st, 0, 0, nblks, None),
                xa_air_ra_liv_bm2_decode(st, al_wrap((2 * nblks)), 0, nblks, None),
                nth(1, res),
                nth(2, res),
                nth(4, pre)
            ]
    elif ((nv <= 240) and al_truthy(xa_air_ra_liv_vregs_lim_ok_p(vregs, 0, nv, 240))):
        pre = xa_air_ra_liv_bm4_precompute(blks, 0, nblks, None, None, None, None, None)
        if (pre is None):
            return xa_air_ra_liveness_general(mfn, order, max_iters)
        elif (nblks > 443):
            return xa_air_ra_liveness_general_ha(mfn, order, max_iters, nth(4, pre))
        else:
            init_front = reverse(order)
            wl = xa_air_ra_liv_st_wl(init_front, nblks)
            eff_max = (max_iters if (numberp(max_iters) and (max_iters > 0)) else al_wrap((nblks * 32)))
            res = xa_air_ra_liv_bm4_wl_loop(cons(init_front, None), wl, 0, 0, blks, nblks, nth(0, pre), nth(1, pre), nth(2, pre), nth(3, pre), xa_air_ra_liv_preds_pv(blks, nblks), xa_air_ra_liv_st_new(init_front, wl, 4, nblks), 0, eff_max)
            st = nth(0, res)
            return [
                xa_air_ra_liv_bm4_decode(st, 0, 0, nblks, None),
                xa_air_ra_liv_bm4_decode(st, al_wrap((4 * nblks)), 0, nblks, None),
                nth(1, res),
                nth(2, res),
                nth(4, pre)
            ]
    else:
        return xa_air_ra_liveness_general(mfn, order, max_iters)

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

# Accessor for the positive arena region ID where this vreg was defined (nil when not arena-born), used for arena-exit scrubbing.
def xa_air_ra_iv_arena_born(iv):
    return iv[8]

# Accessor for whether this vreg must reside in a stack slot (e.g. catch-handler live-in).
def xa_air_ra_iv_must_spill(iv):
    return iv[9]

# Accessor for crossed call, safepoint and clobber positions. Checked intervals carry a list; allocator records
# carry nil, `crossed` or `csp` (includes a cold safepoint); `span` means only the linear span is known.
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

# Accessor for the exact live ranges `((lo . hi) ...)` (ascending, disjoint, closed), or the single span range when the
# record carries none (single-block and fast-allocator intervals).
def xa_air_ra_iv_ranges(iv):
    rs = (iv[14] if (al_len(iv) > 14) else None)
    if (rs is None):
        return [cons(iv[2], iv[3])]
    else:
        return rs

# Accessor for the copy-class root: the single-def vreg whose bits this pure re-typing copy holds, or nil.
def xa_air_ra_iv_croot(iv):
    if (al_len(iv) > 15):
        return iv[15]
    else:
        return None

# Secondary tie of an interval (x86-64 commutative ops): the second operand, whose register the destination takes
# when the first operand's is busy (the backend then operates on it in place), or nil.
def xa_air_ra_iv_tied2(iv):
    if (al_len(iv) > 17):
        return iv[17]
    else:
        return None

# Copy-class identity of an interval: its class root when it is a pure copy, else its own vreg ID.
def xa_air_ra_iv_class(iv):
    r = xa_air_ra_iv_croot(iv)
    if (r is None):
        return iv[0]
    else:
        return r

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

# Accessor for the soft fixed-operand uses `(reg pos . vid)` of non-call instructions, latest first (nil for bundles
# built without the interval walk).
def xa_air_ra_ivinfo_soft(info):
    if (al_len(info) > 11):
        return info[11]
    else:
        return None

# Accessor for the clobber structure built with the intervals for a target (records in compact crossing form with
# clobber masks), or nil for the checker's bundles.
def xa_air_ra_ivinfo_clob_map(info):
    if (al_len(info) > 12):
        return info[12]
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
        fl = (al_vec_ref(minsts, i))[4]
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
        minsts = blk[4]
        r = xa_air_ra_assign_arena_ids_insts(minsts, 0, al_len(minsts), i, next_rid, id_map)
        return xa_air_ra_assign_arena_ids_blks(blks, al_wrap((i + 1)), n, head(r), tail(r))

# Forward CFG propagation of explicit arena region stack (list of enclosing rid ints, innermost at car).
# Steps enclosing arena and catch stacks through a block's instructions, snapshotting `(hid astk cstk)` at each
# `h.catch.enter` site (`ce-rem`: ascending `(inst-idx . handler-bid)`); returns `(vec astk cstk snapshots)`.
def xa_air_ra_arena_blk_step(minsts, i, n, bid, id_map, astk, cstk, ce_rem, h_acc):
    if (i >= n):
        return [astk, cstk, reverse(h_acc)]
    else:
        fl = xa_air_ra_minst_flags(al_vec_ref(minsts, i))
        ce_hit = (pairp(ce_rem) and al_bool(al_num_eq(head(head(ce_rem)), i)))
        ce_next = (tail(ce_rem) if al_truthy(ce_hit) else ce_rem)
        h_acc1 = (cons([tail(head(ce_rem)), astk, cstk], h_acc) if al_truthy(ce_hit) else h_acc)
        cstk1 = (cons(tail(head(ce_rem)), cstk) if al_truthy(ce_hit) else ((tail(cstk) if pairp(cstk) else None) if (not al_num_eq((fl & 128), 0)) else cstk))
        astk1 = ((
            lambda rid0:
                (lambda rid: cons(rid, astk))((1 if (rid0 is None) else rid0))
        )(id_map.get(xa_air_ra_arena_id_key(bid, i))) if (not al_num_eq((fl & 16), 0)) else ((tail(astk) if pairp(astk) else None) if (not al_num_eq((fl & 32), 0)) else astk))
        return xa_air_ra_arena_blk_step(minsts, al_wrap((i + 1)), n, bid, id_map, astk1, cstk1, ce_next, h_acc1)

# Propagates handler entry arena and catch stacks captured at `h.catch.enter` sites to unvisited handlers.
def xa_air_ra_arena_prop_handlers(h_edges, nblks, arena_in, cstk_in, q, vis):
    if (h_edges is None):
        return [arena_in, cstk_in, q, vis]
    else:
        he = head(h_edges)
        s = nth(0, he)
        h_astk = nth(1, he)
        h_cstk = nth(2, he)
        if ((s >= 0) and (s < nblks) and (not (s in vis))):
            return xa_air_ra_arena_prop_handlers(tail(h_edges), nblks, map_put(arena_in, s, h_astk), map_put(cstk_in, s, h_cstk), xa_air_ra_q_push(s, q), map_put(vis, s, True))
        else:
            return xa_air_ra_arena_prop_handlers(tail(h_edges), nblks, arena_in, cstk_in, q, vis)

# Propagates a block's exit arena and catch stacks to unvisited normal CFG successors on the BFS queue. Its
# abnormal catch edges are not among them: their handlers enter with the snapshot of their own `h.catch.enter`.
def xa_air_ra_arena_prop_succs(succs, out_astk, out_cstk, nblks, arena_in, cstk_in, q, vis):
    if (succs is None):
        return [arena_in, cstk_in, q, vis]
    else:
        s = head(succs)
        if ((s >= 0) and (s < nblks) and (not (s in vis))):
            return xa_air_ra_arena_prop_succs(tail(succs), out_astk, out_cstk, nblks, map_put(arena_in, s, out_astk), map_put(cstk_in, s, out_cstk), xa_air_ra_q_push(s, q), map_put(vis, s, True))
        else:
            return xa_air_ra_arena_prop_succs(tail(succs), out_astk, out_cstk, nblks, arena_in, cstk_in, q, vis)

# Forward CFG BFS computing each reachable block's entry arena region stack and active catch stack.
def xa_air_ra_arena_wl_loop(q, vis, blks, nblks, id_map, arena_in, cstk_in):
    if al_truthy(xa_air_ra_q_empty_p(q)):
        return cons(arena_in, cstk_in)
    else:
        pop = xa_air_ra_q_pop(q)
        bid = head(pop)
        q1 = tail(pop)
        blk = al_vec_ref(blks, bid)
        in_astk = arena_in.get(bid)
        in_cstk = cstk_in.get(bid)
        minsts = xa_air_ra_mblk_minsts(blk)
        step = xa_air_ra_arena_blk_step(minsts, 0, al_len(minsts), bid, id_map, in_astk, in_cstk, xa_air_ra_mblk_catch_enters(blk), None)
        r1 = xa_air_ra_arena_prop_handlers(step[2], nblks, arena_in, cstk_in, q1, vis)
        res = xa_air_ra_arena_prop_succs(xa_air_ra_mblk_norm_succs(blk), step[0], step[1], nblks, r1[0], r1[1], r1[2], r1[3])
        return xa_air_ra_arena_wl_loop(res[2], res[3], blks, nblks, id_map, res[0], res[1])

# True when two arena region stacks are the same list of region ids.
def xa_air_ra_arena_stk_eq_p(a, b):
    if (a is None):
        return al_bool((b is None))
    elif (b is None):
        return None
    elif (not al_num_eq(head(a), head(b))):
        return None
    else:
        return xa_air_ra_arena_stk_eq_p(tail(a), tail(b))

# True when target block `s` is in range and was either never reached by the forward pass or reached with a
# different region stack than `stk`, leaving its entry region undetermined.
def xa_air_ra_arena_snap_conflict_p(s, stk, nblks, arena_in):
    return (
        al_bool((s >= 0)) and
        (
            al_bool((s < nblks)) and
            (
                al_bool((not (s in arena_in))) or
                al_bool((not al_truthy(xa_air_ra_arena_stk_eq_p(arena_in.get(s), stk))))
            )
        )
    )

# Returns the first handler block id whose `h.catch.enter` snapshot disagrees with its recorded entry stack, or nil.
def xa_air_ra_arena_hsnap_conflict_blk(hsnaps, nblks, arena_in):
    if (hsnaps is None):
        return None
    else:
        he = head(hsnaps)
        s = nth(0, he)
        if al_truthy(xa_air_ra_arena_snap_conflict_p(s, nth(1, he), nblks, arena_in)):
            return s
        else:
            return xa_air_ra_arena_hsnap_conflict_blk(tail(hsnaps), nblks, arena_in)

# Returns the first normal successor block id whose recorded entry stack is missing or disagrees with `stk`, or nil.
# A jump, branch or back edge into a handler is checked like any other edge; an abnormal catch edge is not in the
# list, since its unwind leaves from inside the block and xa-air-ra-arena-hsnap-conflict-blk settles its snapshot.
def xa_air_ra_arena_succ_conflict_blk(succs, stk, nblks, arena_in):
    if (succs is None):
        return None
    else:
        s = head(succs)
        if ((s < 0) or (s >= nblks)):
            return xa_air_ra_arena_succ_conflict_blk(tail(succs), stk, nblks, arena_in)
        elif ((not (s in arena_in)) or (not al_truthy(xa_air_ra_arena_stk_eq_p(arena_in.get(s), stk)))):
            return s
        else:
            return xa_air_ra_arena_succ_conflict_blk(tail(succs), stk, nblks, arena_in)

# Returns the target block id of the first merge reached with two different arena region stacks, else nil.
# Checks `h.catch.enter` snapshots and normal edges (xa-air-ra-mblk-norm-succs) strictly over reached blocks, so an
# unreachable `h.catch.enter` exempts nothing and no normal edge into a handler is skipped.
def xa_air_ra_arena_conflict_blk(blks, i, nblks, id_map, arena_in, cstk_in):
    if (i >= nblks):
        return None
    elif (not (i in arena_in)):
        return xa_air_ra_arena_conflict_blk(blks, al_wrap((i + 1)), nblks, id_map, arena_in, cstk_in)
    else:
        blk = al_vec_ref(blks, i)
        minsts = xa_air_ra_mblk_minsts(blk)
        step = xa_air_ra_arena_blk_step(minsts, 0, al_len(minsts), i, id_map, arena_in.get(i), cstk_in.get(i), xa_air_ra_mblk_catch_enters(blk), None)
        hc = xa_air_ra_arena_hsnap_conflict_blk(step[2], nblks, arena_in)
        if (not (hc is None)):
            return hc
        else:
            sc = xa_air_ra_arena_succ_conflict_blk(xa_air_ra_mblk_norm_succs(blk), step[0], nblks, arena_in)
            if (not (sc is None)):
                return sc
            else:
                return xa_air_ra_arena_conflict_blk(blks, al_wrap((i + 1)), nblks, id_map, arena_in, cstk_in)

# Runs the forward region pass over a MIR block vector and returns `(id-map arena-in conflict-bid cstk-in)` without
# refusing anything, so the allocator can raise the refusal while self-tests and checkers inspect conflicts cleanly.
def xa_air_ra_arena_cfg_probe(blks):
    nblks = al_len(blks)
    if al_num_eq(nblks, 0):
        return [{}, {}, None, {}]
    else:
        id_map = xa_air_ra_assign_arena_ids_blks(blks, 0, nblks, 1, {})
        if al_num_eq(al_len(id_map), 0):
            return [id_map, {}, None, {}]
        else:
            init_q = xa_air_ra_q_push(0, cons(None, None))
            init_vis = map_put({}, 0, True)
            wl = xa_air_ra_arena_wl_loop(init_q, init_vis, blks, nblks, id_map, map_put({}, 0, None), map_put({}, 0, None))
            arena_in = head(wl)
            cstk_in = tail(wl)
            return [id_map, arena_in, xa_air_ra_arena_conflict_blk(blks, 0, nblks, id_map, arena_in, cstk_in), cstk_in]

# Builds the `(id-map . arena-in)` arena region context needed to tag arena-born vregs and exit sites, raising
# when an edge disagrees about its target's stack. Guessing the first stack seen leaves dead roots of the other
# region rooted into rewound memory, and widening every region into one lets the fast allocator zero live values.
def xa_air_ra_compute_arena_cfg(blks, order):
    pr = xa_air_ra_arena_cfg_probe(blks)
    bid = nth(2, pr)
    if (bid is None):
        return cons(nth(0, pr), nth(1, pr))
    else:
        raise RuntimeError(("air-ra: ambiguous arena region stack at block " + (str(bid) + (" (" + (str(xa_air_ra_mblk_name(al_vec_ref(blks, bid))) + "): it is reached with two different enclosing with-arena regions")))))

# Marks non-parameter vregs live-in to any catch handler block as must-spill so unwinding restores them safely.
def xa_air_ra_compute_must_spill_loop(blks, ord, live_in, m):
    if (ord is None):
        return m
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        if al_truthy(blk[7]):
            lin = al_vec_ref(live_in, bid)
            ps = xa_air_ra_iset_from_list(blk[3])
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

# Records span starts (when `st-p`) for an instruction's use operands at `ipos` and prepends a `(vid . reg)` event
# to `fixed-ev` per fixed-register use (the first one per vreg in program order becomes its preference).
def xa_air_ra_iv_extend_uses(uses, ipos, st_p, spans, fixed_ev):
    if (uses is None):
        return cons(spans, fixed_ev)
    else:
        u = head(uses)
        vid = u[1]
        con = u[2]
        sp1 = (xa_air_ra_iv_note_start(vid, ipos, spans) if al_truthy(st_p) else spans)
        fe1 = (
            cons(cons(vid, nth(1, con)), fixed_ev)
            if (pairp(con) and al_eq(head(con), sym("fixed")))
            else fixed_ev
        )
        return xa_air_ra_iv_extend_uses(tail(uses), ipos, st_p, sp1, fe1)

# Records span starts (when `st-p`) for def operands (at `ipos` for early-clobber, `ipos+1` otherwise), fixed and
# tied hint events (`(vid . reg)`, `(vid . src)`), and arena metadata.
def xa_air_ra_iv_extend_defs(defs, uses, ipos, cur_rid, st_p, spans, fixed_ev, tied_ev, arena_m):
    if (defs is None):
        return [spans, fixed_ev, tied_ev, arena_m]
    else:
        d = head(defs)
        vid = d[1]
        con = d[2]
        dpos = (ipos if al_eq(con, sym("early")) else al_wrap((ipos + 1)))
        sp1 = (spans if (not al_truthy(st_p)) else (xa_air_ra_iv_note_start_min(vid, dpos, spans) if al_eq(con, sym("early")) else xa_air_ra_iv_note_start(vid, dpos, spans)))
        fm1 = (
            cons(cons(vid, nth(1, con)), fixed_ev)
            if (pairp(con) and al_eq(head(con), sym("fixed")))
            else fixed_ev
        )
        tm1 = (
            (
                lambda uidx:
                    (
                        cons(cons(vid, (nth(uidx, uses))[1]), tied_ev)
                        if (numberp(uidx) and (uidx >= 0) and (uidx < xa_list_len(uses)))
                        else tied_ev
                    )
            )(nth(1, con))
            if (pairp(con) and al_eq(head(con), sym("tied")) and pairp(tail(con)))
            else tied_ev
        )
        am1 = (map_put(arena_m, vid, cur_rid) if (not (cur_rid is None)) else arena_m)
        return xa_air_ra_iv_extend_defs(tail(defs), uses, ipos, cur_rid, st_p, sp1, fm1, tm1, am1)

# Tags a block's formal parameter vregs with the innermost enclosing arena region ID active on block entry.
def xa_air_ra_iv_mark_vids_arena(vids, rid, arena_m):
    if ((vids is None) or (rid is None)):
        return arena_m
    else:
        return xa_air_ra_iv_mark_vids_arena(tail(vids), rid, map_put(arena_m, head(vids), rid))

# True when no operand of `opnds` carries a pair constraint (`(fixed r)` / `(tied k)`), so the interval walk has no
# hint to record for them.
def xa_air_ra_opnds_plain_p(opnds):
    if (opnds is None):
        return True
    elif pairp(head(opnds)[2]):
        return None
    else:
        return xa_air_ra_opnds_plain_p(tail(opnds))

# Prepends `(reg pos . vid)` for every fixed-register use among `uses` at `ipos` (soft fixed-operand clobbers of a
# non-call instruction, see xa-air-ra-clob-map-with-soft).
def xa_air_ra_walk_soft_uses(uses, ipos, acc):
    if (uses is None):
        return acc
    else:
        u = head(uses)
        con = u[2]
        return xa_air_ra_walk_soft_uses(tail(uses), ipos, (
            cons(cons(nth(1, con), cons(ipos, u[1])), acc)
            if (pairp(con) and al_eq(head(con), sym("fixed")))
            else acc
        ))

# Linearly numbers one block's instructions (2 slots per inst) while tracking spans, fixed/tied hint events (newest
# first), flag ranges/clobbers, safepoints, calls, arena exits, and (fused into the same pass) cold-safepoint positions
# `csp-acc`, soft fixed-operand uses `soft-acc`, defined vregs `dlist` and the candidate pure copies `cand-l`.
# local
def xa_air_ra_iv_walk_insts(minsts: list[Any], i: int, n: int, blk_start: int, bid: int, id_map, astk, st_p, spans, fixed_ev, tied_ev, arena_m, cand, flag_open, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, csp_acc, soft_acc, dlist, cand_l, x64_p, cold_p, tied2_ev):
    if (i >= n):
        blk_end = al_wrap((blk_start + al_wrap((2 * al_wrap((n + 1))))))
        fr_acc1 = (fr_acc if (flag_open is None) else cons(cons(flag_open, blk_end), fr_acc))
        return [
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
    else:
        mi = al_vec_ref(minsts, i)
        clobs = mi[3]
        fl = mi[4]
        if (al_num_eq(fl, 0) and (clobs is None) and (astk is None)):
            ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))))
            uses = mi[1]
            defs = mi[2]
            ur = (
                None
                if ((uses is None) or
                    ((not al_truthy(st_p)) and
                        al_truthy((al_bool((not pairp(head(uses)[2]))) if (tail(uses) is None) else xa_air_ra_opnds_plain_p(uses)))))
                else xa_air_ra_iv_extend_uses(uses, ipos, st_p, spans, fixed_ev)
            )
            sp1 = (spans if (ur is None) else head(ur))
            fm1 = (fixed_ev if ((ur is None) or al_truthy(cold_p)) else tail(ur))
            dr = (
                None
                if ((defs is None) or
                    ((not al_truthy(st_p)) and
                        al_truthy((al_bool((not pairp(head(defs)[2]))) if (tail(defs) is None) else xa_air_ra_opnds_plain_p(defs)))))
                else xa_air_ra_iv_extend_defs(defs, uses, ipos, None, st_p, sp1, fm1, tied_ev, arena_m)
            )
            one_def = (pairp(defs) and al_bool((tail(defs) is None)))
            ohk = (
                xa_air_ra_op_hint_kind(mi[0], x64_p, al_bool((tail(uses) is None)))
                if (al_truthy(one_def) and pairp(uses))
                else 0
            )
            copy_p = al_bool(al_num_eq(ohk, 4))
            hk0 = (0 if al_truthy(copy_p) else ohk)
            hk = (0 if al_num_eq(hk0, 0) else (hk0 if (not pairp(head(defs)[2])) else (2 if (al_num_eq(hk0, 2) and pairp(tail(uses))) else 0)))
            tm1 = (tied_ev if (dr is None) else dr[2])
            tm2 = (
                xa_air_ra_iv_copy_hint(uses, defs, tm1)
                if (al_truthy(copy_p) or al_num_eq(hk, 1) or al_num_eq(hk, 3))
                else tm1
            )
            t2e = (
                cons(cons(head(defs)[1], head(tail(uses))[1]), tied2_ev)
                if ((hk >= 2) and pairp(tail(uses)) and (not al_num_eq(head(uses)[1], head(tail(uses))[1])))
                else tied2_ev
            )
            cand_new_p = (al_bool((not al_num_eq(head(defs)[1], head(uses)[1]))) if al_truthy(copy_p) else None)
            return xa_air_ra_iv_walk_insts(minsts, al_wrap((i + 1)), n, blk_start, bid, id_map, astk, st_p, (sp1 if (dr is None) else dr[0]), (fm1 if (dr is None) else dr[1]), tm2, (arena_m if (dr is None) else dr[3]), (map_put(cand, head(defs)[1], head(uses)[1]) if al_truthy(cand_new_p) else cand), flag_open, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, csp_acc, (soft_acc if (ur is None) else xa_air_ra_walk_soft_uses(uses, ipos, soft_acc)), (dlist if (defs is None) else (cons(head(defs)[1], dlist) if al_truthy(one_def) else xa_air_ra_liv_small_defs(defs, dlist))), (cons(head(defs)[1], cand_l) if al_truthy(cand_new_p) else cand_l), x64_p, cold_p, t2e)
        else:
            ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))))
            uses = mi[1]
            defs = mi[2]
            tcall_p = (None if al_num_eq((fl & 3), 0) else xa_air_v_tailcall_op_p(mi[0]))
            sp_p = (
                al_bool((not al_truthy(tcall_p))) and
                (al_bool((not al_num_eq((fl & 1), 0))) and al_bool(al_num_eq((fl & 256), 0)))
            )
            call_p = (al_bool((not al_truthy(tcall_p))) and al_bool((not al_num_eq((fl & 2), 0))))
            fdef_p = al_bool((not al_num_eq((fl & 4), 0)))
            fuse_p = al_bool((not al_num_eq((fl & 8), 0)))
            aenter_p = al_bool((not al_num_eq((fl & 16), 0)))
            aexit_p = al_bool((not al_num_eq((fl & 32), 0)))
            fclob_acc1 = (
                cons(ipos, fclob_acc)
                if ((not (flag_open is None)) and
                    (not al_truthy(fuse_p)) and
                    (al_truthy(fdef_p) or
                        al_truthy(call_p) or
                        (pairp(clobs) and al_truthy(xa_air_ra_in_list_p("flags", clobs)))))
                else fclob_acc
            )
            fr_acc1 = (
                cons(cons(flag_open, ipos), fr_acc)
                if (al_truthy(fuse_p) and (not (flag_open is None)))
                else fr_acc
            )
            flag_open1 = (ipos if al_truthy(fdef_p) else (None if al_truthy(fuse_p) else flag_open))
            closing_rid = (head(astk) if (al_truthy(aexit_p) and pairp(astk)) else None)
            astk_after_exit = (tail(astk) if (al_truthy(aexit_p) and pairp(astk)) else astk)
            def_rid = (head(astk_after_exit) if pairp(astk_after_exit) else None)
            ur = (
                None
                if ((uses is None) or
                    ((not al_truthy(st_p)) and
                        ((al_truthy(cold_p) and (not al_num_eq((fl & 2), 0))) or
                            al_truthy((al_bool((not pairp(head(uses)[2]))) if (tail(uses) is None) else xa_air_ra_opnds_plain_p(uses))))))
                else xa_air_ra_iv_extend_uses(uses, ipos, st_p, spans, fixed_ev)
            )
            sp1 = (spans if (ur is None) else head(ur))
            fm1 = (fixed_ev if ((ur is None) or al_truthy(cold_p)) else tail(ur))
            dr = (
                None
                if ((defs is None) or
                    ((not al_truthy(st_p)) and
                        (def_rid is None) and
                        al_truthy((al_bool((not pairp(head(defs)[2]))) if (tail(defs) is None) else xa_air_ra_opnds_plain_p(defs)))))
                else xa_air_ra_iv_extend_defs(defs, uses, ipos, def_rid, st_p, sp1, fm1, tied_ev, arena_m)
            )
            one_def = (pairp(defs) and al_bool((tail(defs) is None)))
            ohk = (
                xa_air_ra_op_hint_kind(mi[0], x64_p, al_bool((tail(uses) is None)))
                if (al_truthy(one_def) and pairp(uses))
                else 0
            )
            copy_p = al_bool(al_num_eq(ohk, 4))
            hk0 = (0 if al_truthy(copy_p) else ohk)
            hk = (0 if al_num_eq(hk0, 0) else (hk0 if (not pairp(head(defs)[2])) else (2 if (al_num_eq(hk0, 2) and pairp(tail(uses))) else 0)))
            sp2 = (sp1 if (dr is None) else dr[0])
            fm2 = (fm1 if (dr is None) else dr[1])
            tm1 = (tied_ev if (dr is None) else dr[2])
            tm2 = (
                xa_air_ra_iv_copy_hint(uses, defs, tm1)
                if (al_truthy(copy_p) or al_num_eq(hk, 1) or al_num_eq(hk, 3))
                else tm1
            )
            t2e = (
                cons(cons(head(defs)[1], head(tail(uses))[1]), tied2_ev)
                if ((hk >= 2) and pairp(tail(uses)) and (not al_num_eq(head(uses)[1], head(tail(uses))[1])))
                else tied2_ev
            )
            cand_new_p = (al_bool((not al_num_eq(head(defs)[1], head(uses)[1]))) if al_truthy(copy_p) else None)
            cand1 = (map_put(cand, head(defs)[1], head(uses)[1]) if al_truthy(cand_new_p) else cand)
            am2 = (arena_m if (dr is None) else dr[3])
            astk_next = (
                (
                    lambda rid0:
                        (lambda rid: cons(rid, astk_after_exit))((1 if (rid0 is None) else rid0))
                )(id_map.get(xa_air_ra_arena_id_key(bid, i)))
                if al_truthy(aenter_p)
                else astk_after_exit
            )
            sp_acc1 = (cons(ipos, sp_acc) if al_truthy(sp_p) else sp_acc)
            call_acc1 = (cons(ipos, call_acc) if al_truthy(call_p) else call_acc)
            clob_acc1 = (clob_acc if (clobs is None) else cons(cons(ipos, clobs), clob_acc))
            ae_acc1 = (
                cons([ipos, xa_air_ra_liv_opnds_vids(defs, None), closing_rid], ae_acc)
                if al_truthy(aexit_p)
                else ae_acc
            )
            csp_acc1 = (csp_acc if al_num_eq((fl & 256), 0) else cons(ipos, csp_acc))
            soft_acc1 = (
                soft_acc
                if ((not al_num_eq((fl & 2), 0)) or (ur is None))
                else xa_air_ra_walk_soft_uses(uses, ipos, soft_acc)
            )
            dlist1 = (dlist if (defs is None) else (cons(head(defs)[1], dlist) if al_truthy(one_def) else xa_air_ra_liv_small_defs(defs, dlist)))
            return xa_air_ra_iv_walk_insts(minsts, al_wrap((i + 1)), n, blk_start, bid, id_map, astk_next, st_p, sp2, fm2, tm2, am2, cand1, flag_open1, fr_acc1, sp_acc1, call_acc1, clob_acc1, ae_acc1, fclob_acc1, csp_acc1, soft_acc1, dlist1, (cons(head(defs)[1], cand_l) if al_truthy(cand_new_p) else cand_l), x64_p, cold_p, t2e)

# Fused single-dispatch hint classification for a single-def instruction: 4 for pure re-typing copies (when 1 use),
# 1 for x86-64 unary in-place ops, 2 for x86-64 commutative ALU ops, 3 for x86-64 l.mul, else 0.
def xa_air_ra_op_hint_kind(op, x64_p, one_use_p):
    n = al_len(op)
    if ((n < 4) or (not al_num_eq(al_at(op, 0), 108)) or (not al_num_eq(al_at(op, 1), 46))):
        return 0
    else:
        c = al_at(op, 2)
        if (al_truthy(one_use_p) and
            (n >= 10) and
            ((al_num_eq(c, 118) and (al_equal(op, "l.val.bits") or al_equal(op, "l.val.from.i64"))) or
                (al_num_eq(c, 105) and al_equal(op, "l.i64.to.ptr")) or
                (al_num_eq(c, 112) and al_equal(op, "l.ptr.to.i64")))):
            return 4
        elif (not al_truthy(x64_p)):
            return 0
        elif al_num_eq(c, 97):
            if (al_equal(op, "l.add") or al_equal(op, "l.and")):
                return 2
            else:
                return 0
        elif al_num_eq(c, 111):
            if al_equal(op, "l.or"):
                return 2
            else:
                return 0
        elif al_num_eq(c, 120):
            if al_equal(op, "l.xor"):
                return 2
            else:
                return 0
        elif al_num_eq(c, 109):
            if al_equal(op, "l.mul"):
                return 3
            else:
                return 0
        elif al_num_eq(c, 110):
            if (al_equal(op, "l.not") or al_equal(op, "l.neg")):
                return 1
            else:
                return 0
        elif al_num_eq(c, 98):
            if al_equal(op, "l.bswap"):
                return 1
            else:
                return 0
        else:
            return 0

# x86-64 two-address hint kind of an AIR-L op: 1 when the backend copies operand 0 into the destination before an
# in-place unary op (`l.not`, `l.neg`, `l.bswap`), 2 for commutative ALU ops it can also apply in place to operand 1
# (`l.add`, `l.and`, `l.or`, `l.xor`, already tied to operand 0), 3 for `l.mul` (both), else 0.
def xa_air_ra_x64_hint_kind(op):
    if ((al_len(op) < 4) or (not al_num_eq(al_at(op, 0), 108)) or (not al_num_eq(al_at(op, 1), 46))):
        return 0
    else:
        c = al_at(op, 2)
        if al_num_eq(c, 97):
            if (al_equal(op, "l.add") or al_equal(op, "l.and")):
                return 2
            else:
                return 0
        elif al_num_eq(c, 111):
            if al_equal(op, "l.or"):
                return 2
            else:
                return 0
        elif al_num_eq(c, 120):
            if al_equal(op, "l.xor"):
                return 2
            else:
                return 0
        elif al_num_eq(c, 109):
            if al_equal(op, "l.mul"):
                return 3
            else:
                return 0
        elif al_num_eq(c, 110):
            if (al_equal(op, "l.not") or al_equal(op, "l.neg")):
                return 1
            else:
                return 0
        elif al_num_eq(c, 98):
            if al_equal(op, "l.bswap"):
                return 1
            else:
                return 0
        else:
            return 0

# Returns true for AIR-L ops that only re-type a register (the backend lowers them to a move or nothing).
def xa_air_ra_copy_op_p(op):
    return (
        al_bool((al_len(op) >= 10)) and
        (
            al_bool(al_num_eq(al_at(op, 0), 108)) and
            (
                al_equal(op, "l.i64.to.ptr") or
                (al_equal(op, "l.ptr.to.i64") or (al_equal(op, "l.val.bits") or al_equal(op, "l.val.from.i64")))
            )
        )
    )

# Records a coalescing preference for a re-typing op with one def and one use: the def prefers the source's
# register, which linear scan can reuse when the source's interval ends at this instruction (no move). Prepends a
# `(dv uv)` event, which applies only while the def has no tied hint yet (see xa-air-ra-ev-tied).
def xa_air_ra_iv_copy_hint(uses, defs, tied_ev):
    dv = head(defs)[1]
    uv = head(uses)[1]
    if (numberp(dv) and numberp(uv) and (uv >= 0)):
        return cons(cons(dv, [uv]), tied_ev)
    else:
        return tied_ev

# Walks blocks in RPO order to assign linear positions and accumulate span starts (when `st-p`), instruction
# metadata, the candidate pure copies `cand` (`d -> u`, see xa-air-ra-cc-roots; `cand-l` lists their defs), cold
# safepoints, soft fixed-operand uses, the defined vregs (parameters included) for copy-class def counting and, for
# x86-64 (`x64-p`), two-address hints (secondary ties in `tied2-ev`).
def xa_air_ra_iv_walk_blks(ord, blks, live_in, live_out, id_map, arena_in, cur_pos, st_p, spans, fixed_ev, tied_ev, arena_m, cand, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, blk_spans, csp_acc, soft_acc, dlist, cand_l, x64_p, tied2_ev):
    if (ord is None):
        return [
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
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        blk_start = cur_pos
        params = blk[3]
        minsts = blk[4]
        astk = (None if al_num_eq(al_len(arena_in), 0) else arena_in.get(bid))
        in_rid = (head(astk) if pairp(astk) else None)
        sp1 = (
            xa_air_ra_iv_note_start_vids(params, blk_start, xa_air_ra_iv_note_start_vids(al_vec_ref(live_in, bid), blk_start, spans))
            if al_truthy(st_p)
            else spans
        )
        am0 = xa_air_ra_iv_mark_vids_arena(params, in_rid, arena_m)
        wres = xa_air_ra_iv_walk_insts(minsts, 0, al_len(minsts), blk_start, bid, id_map, astk, st_p, sp1, fixed_ev, tied_ev, am0, cand, None, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc, csp_acc, soft_acc, xa_rev_prepend(params, dlist), cand_l, x64_p, blk[2], tied2_ev)
        blk_end = wres[0]
        sp2 = (
            xa_air_ra_iv_note_start_vids(al_vec_ref(live_out, bid), blk_end, wres[1])
            if al_truthy(st_p)
            else wres[1]
        )
        bs1 = map_put(blk_spans, bid, cons(blk_start, blk_end))
        return xa_air_ra_iv_walk_blks(tail(ord), blks, live_in, live_out, id_map, arena_in, blk_end, st_p, sp2, wres[2], wres[3], wres[4], wres[11], wres[5], wres[6], wres[7], wres[8], wres[9], wres[10], bs1, wres[12], wres[13], wres[14], wres[15], x64_p, wres[16])

# Records a vreg's final `(start . end)` span at its first sighting in the reverse walk (= its last forward position).
def xa_air_ra_iv_note_end(vid, pos, starts, spans):
    if (vid in spans):
        return spans
    else:
        return map_put(spans, vid, cons(starts.get(vid), pos))

# Reverse-walk span ends for every vreg ID in a list at `pos`.
def xa_air_ra_iv_note_end_vids(vids, pos, starts, spans):
    if (vids is None):
        return spans
    else:
        return xa_air_ra_iv_note_end_vids(tail(vids), pos, starts, xa_air_ra_iv_note_end(head(vids), pos, starts, spans))

# Reverse-walk span ends for MIR operands sitting at `pos` (instruction uses).
def xa_air_ra_iv_note_end_uses(uses, pos, starts, spans):
    if (uses is None):
        return spans
    else:
        return xa_air_ra_iv_note_end_uses(tail(uses), pos, starts, xa_air_ra_iv_note_end(head(uses)[1], pos, starts, spans))

# Reverse-walk end update for a normal def at `ipos+1`: the only event that can sit above an already-recorded end,
# namely an early-clobber def (`ipos`) of the same vreg listed earlier in the same instruction; keeps the maximum.
def xa_air_ra_iv_note_end_max(vid, pos, starts, spans):
    cur = spans.get(vid)
    if (cur is None):
        return map_put(spans, vid, cons(starts.get(vid), pos))
    elif (tail(cur) < pos):
        return map_put(spans, vid, cons(head(cur), pos))
    else:
        return spans

# Reverse-walk span ends for def operands (`ipos` for early-clobber, `ipos+1` otherwise).
def xa_air_ra_iv_note_end_defs(defs, ipos, starts, spans):
    if (defs is None):
        return spans
    else:
        d = head(defs)
        return xa_air_ra_iv_note_end_defs(tail(defs), ipos, starts, (
            xa_air_ra_iv_note_end(d[1], ipos, starts, spans)
            if al_eq(d[2], sym("early"))
            else xa_air_ra_iv_note_end_max(d[1], al_wrap((ipos + 1)), starts, spans)
        ))

# Visits one block's instructions last-to-first (defs before uses) recording span ends.
def xa_air_ra_iv_rev_insts(minsts, i, blk_start, starts, spans):
    if (i < 0):
        return spans
    else:
        ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))))
        mi = al_vec_ref(minsts, i)
        s1 = xa_air_ra_iv_note_end_defs(mi[2], ipos, starts, spans)
        return xa_air_ra_iv_rev_insts(minsts, al_wrap((i - 1)), blk_start, starts, xa_air_ra_iv_note_end_uses(mi[1], ipos, starts, s1))

# Reverse of the forward interval walk over `rord` (reversed block order): live-out, instructions, params
# (`blk-start+1`), live-in; yields each vreg's `(min . max)` position span with one map insert per vreg.
def xa_air_ra_iv_rev_blks(rord, blks, live_in, live_out, blk_spans, starts, spans):
    if (rord is None):
        return spans
    else:
        bid = head(rord)
        blk = al_vec_ref(blks, bid)
        bs = blk_spans.get(bid)
        blk_start = head(bs)
        minsts = blk[4]
        s1 = xa_air_ra_iv_note_end_vids(al_vec_ref(live_out, bid), tail(bs), starts, spans)
        s2 = xa_air_ra_iv_rev_insts(minsts, al_wrap((al_len(minsts) - 1)), blk_start, starts, s1)
        s3 = xa_air_ra_iv_note_end_vids(blk[3], al_wrap((blk_start + 1)), starts, s2)
        return xa_air_ra_iv_rev_blks(tail(rord), blks, live_in, live_out, blk_spans, starts, xa_air_ra_iv_note_end_vids(al_vec_ref(live_in, bid), blk_start, starts, s3))

# Positions of the `(pos . regs)` explicit clobber records, in record order.
def xa_air_ra_xp_clob_poss(clob_list, acc):
    if (clob_list is None):
        return reverse(acc)
    else:
        return xa_air_ra_xp_clob_poss(tail(clob_list), cons(head(head(clob_list)), acc))

# Sorted, deduplicated positions of every instruction that is a call, a safepoint or declares register clobbers.
def xa_air_ra_xp_positions(sp_list, call_list, clob_list):
    return xa_air_ra_iset_union(xa_air_ra_iset_union(xa_air_ra_ensure_iset(sp_list), xa_air_ra_ensure_iset(call_list)), xa_air_ra_ensure_iset(xa_air_ra_xp_clob_poss(clob_list, None)))

# Drops the elements below `p` from the front of an ascending list.
def xa_air_ra_xp_drop_below(xs, p):
    if (pairp(xs) and (head(xs) < p)):
        return xa_air_ra_xp_drop_below(tail(xs), p)
    else:
        return xs

# Merges position kinds: bit 0 is a safepoint, bit 1 a call, bit 2 a cold safepoint, and bit 3 any crossing.
# The last bit preserves explicit-clobber-only positions in the compact interval record.
def xa_air_ra_xp_kinds(ips, sps, calls, csps, acc):
    if (ips is None):
        return reverse(acc)
    else:
        p = head(ips)
        s1 = xa_air_ra_xp_drop_below(sps, p)
        c1 = xa_air_ra_xp_drop_below(calls, p)
        k1 = xa_air_ra_xp_drop_below(csps, p)
        return xa_air_ra_xp_kinds(tail(ips), s1, c1, k1, cons(
            (((9 if (pairp(s1) and al_num_eq(head(s1), p)) else 8) | (2 if (pairp(c1) and al_num_eq(head(c1), p)) else 0)) | (4 if (pairp(k1) and al_num_eq(head(k1), p)) else 0)),
            acc
        ))

# Collects the positions ipv[k..] below `hi`, OR-ing their kind bits; returns `(bits . positions-reversed)`.
def xa_air_ra_xp_range_scan(hi, ipv, kv, k, n, bits, acc):
    if ((k >= n) or (al_vec_ref(ipv, k) >= hi)):
        return cons(bits, acc)
    else:
        return xa_air_ra_xp_range_scan(hi, ipv, kv, al_wrap((k + 1)), n, (bits | al_vec_ref(kv, k)), cons(al_vec_ref(ipv, k), acc))

# Crossing scan of one vreg over its ascending live ranges `rs`: the interesting positions strictly inside a range.
# Returns `(kind-bits . positions)`, positions ascending.
def xa_air_ra_xp_ranges(rs, ipv, kv, n, bits, acc):
    if (rs is None):
        return cons(bits, reverse(acc))
    else:
        r = xa_air_ra_xp_range_scan(tail(head(rs)), ipv, kv, xa_air_ra_vec_first_gt(ipv, head(head(rs)), 0, n), n, bits, acc)
        return xa_air_ra_xp_ranges(tail(rs), ipv, kv, n, head(r), tail(r))

# Builds the crossing context `(vec ipv kv)` (interesting positions and their kind bits) from the interval walk
# results, or nil when the function has no call, safepoint or clobbering instruction. Cold-safepoint positions
# (`csp-list`) get kind bit 4.
def xa_air_ra_xp_context(sp_list, call_list, clob_list, csp_list):
    sps = xa_air_ra_ensure_iset(sp_list)
    calls = xa_air_ra_ensure_iset(call_list)
    csps = xa_air_ra_ensure_iset(csp_list)
    ips = xa_air_ra_iset_union(xa_air_ra_xp_positions(sps, calls, clob_list), csps)
    if (ips is None):
        return None
    else:
        return [xa_air_list_to_vec(ips), xa_air_list_to_vec(xa_air_ra_xp_kinds(ips, sps, calls, csps, None))]

# Linear positions of the cold-safepoint instructions (MIR flag 256: GC and caller-saved clobbers only on an
# out-of-line slow path whose live caller-saved registers the backend saves per the RA save plan), ascending.
def xa_air_ra_csp_positions(ord, blks, blk_spans, acc):
    if (ord is None):
        return reverse(acc)
    else:
        bid = head(ord)
        bs = blk_spans.get(bid)
        minsts = (al_vec_ref(blks, bid))[4]
        return xa_air_ra_csp_positions(tail(ord), blks, blk_spans, (acc if (bs is None) else xa_air_ra_csp_insts(minsts, 0, al_len(minsts), head(bs), acc)))

# Prepends the positions of one block's cold-safepoint instructions (reversed accumulation).
def xa_air_ra_csp_insts(minsts, i, n, blk_start, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_ra_csp_insts(minsts, al_wrap((i + 1)), n, blk_start, (
            acc
            if al_num_eq(((al_vec_ref(minsts, i))[4] & 256), 0)
            else cons(al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1)))))), acc)
        ))

# Prepends the partner events of one edge-copy list (`(dst . src)` to `ein`, `(src . dst)` to `eout`; self-copies
# skipped).
def xa_air_ra_ec_partner_pairs(pairs, ein, eout):
    if (pairs is None):
        return cons(ein, eout)
    else:
        d = head(head(pairs))
        sv = tail(head(pairs))
        if al_num_eq(d, sv):
            return xa_air_ra_ec_partner_pairs(tail(pairs), ein, eout)
        else:
            return xa_air_ra_ec_partner_pairs(tail(pairs), cons(cons(d, sv), ein), cons(cons(sv, d), eout))

# Prepends the partner events of every pair of one block's outgoing edge-copy lists.
def xa_air_ra_ec_partner_ecs(ecs, ein, eout):
    if (ecs is None):
        return cons(ein, eout)
    else:
        r = xa_air_ra_ec_partner_pairs(nth(1, head(ecs)), ein, eout)
        return xa_air_ra_ec_partner_ecs(tail(ecs), head(r), tail(r))

# Edge-copy partner events over the block order, each list sorted by vid (program order kept per vid): `(ein . eout)`
# with `(param . vreg copied into it)` and `(vreg . param it is copied into)` events (copy-coalescing hints for linear
# scan, folded per vreg by xa-air-ra-ev-uniq).
def xa_air_ra_ec_partner_maps(ord, blks, ein, eout):
    if (ord is None):
        return cons(xa_air_ra_sort_car(reverse(ein)), xa_air_ra_sort_car(reverse(eout)))
    else:
        r = xa_air_ra_ec_partner_ecs((al_vec_ref(blks, head(ord)))[6], ein, eout)
        return xa_air_ra_ec_partner_maps(tail(ord), blks, head(r), tail(r))

# Prepends range [lo, hi] to the ascending ranges `rest` (all after it), merging when the first one starts at hi+1.
def xa_air_ra_rng_add(lo, hi, rest):
    if (pairp(rest) and (al_wrap((hi + 1)) >= head(head(rest)))):
        return cons(cons(lo, xa_air_ra_max2(hi, tail(head(rest)))), tail(rest))
    else:
        return cons(cons(lo, hi), rest)

# Opens a run of `vid` ending at `hi` (its last position in the current block).
def xa_air_ra_rng_open(vid, hi, rng):
    ent = rng.get(vid)
    if (ent is None):
        return map_put(rng, vid, [True, hi, None, hi])
    elif al_truthy(ent[0]):
        return rng
    else:
        return map_put(rng, vid, [True, hi, ent[2], ent[3]])

# Closes `vid`'s open run at `lo`; with no open run, adds [lo, hi0] (a dead def or parameter) unless already covered.
def xa_air_ra_rng_close(vid, lo, hi0, rng):
    ent = rng.get(vid)
    if (ent is None):
        return map_put(rng, vid, [None, 0, [cons(lo, hi0)], hi0])
    elif al_truthy(ent[0]):
        return map_put(rng, vid, [None, 0, xa_air_ra_rng_add(lo, ent[1], ent[2]), ent[3]])
    elif (pairp(ent[2]) and (head(head(ent[2])) <= lo) and (hi0 <= tail(head(ent[2])))):
        return rng
    else:
        return map_put(rng, vid, [None, 0, xa_air_ra_rng_add(lo, hi0, ent[2]), ent[3]])

# Removes key `k` from a small association list `al` (preserving order of remaining entries).
def xa_air_ra_alist_del_int(k, al, acc):
    if (al is None):
        return reverse(acc)
    elif al_num_eq(head(head(al)), k):
        return xa_rev_prepend(acc, tail(al))
    else:
        return xa_air_ra_alist_del_int(k, tail(al), cons(head(al), acc))

# Converts a small `(vid . pos)` association list into a map once local open runs exceed 16.
def xa_air_ra_lm_alist_to_map(al, m):
    if (al is None):
        return m
    else:
        return xa_air_ra_lm_alist_to_map(tail(al), map_put(m, head(head(al)), tail(head(al))))

# Looks up `vid` in hybrid block-local map `lm` (nil, small assoc list, or map).
def xa_air_ra_lm_get(lm, vid):
    if (lm is None):
        return None
    elif pairp(lm):
        return xa_air_ra_alist_get_int(vid, lm)
    else:
        return lm.get(vid)

# Inserts absent `vid -> pos` into hybrid block-local map `lm` (promoting to map past 16 entries).
def xa_air_ra_lm_put(lm, nlm, vid, pos):
    if ((lm is None) or pairp(lm)):
        if (nlm < 16):
            return cons(cons(vid, pos), lm)
        else:
            return map_put(xa_air_ra_lm_alist_to_map(lm, {}), vid, pos)
    else:
        return map_put(lm, vid, pos)

# Deletes `vid` from hybrid block-local map `lm`.
def xa_air_ra_lm_del(lm, vid):
    if (lm is None):
        return None
    elif pairp(lm):
        return xa_air_ra_alist_del_int(vid, lm, None)
    else:
        return map_del(lm, vid)

# Collects the vreg keys of the association-list form `al` of a hybrid block-local map onto `acc`.
def xa_air_ra_lm_keys_al(al, acc):
    if (al is None):
        return acc
    else:
        return xa_air_ra_lm_keys_al(tail(al), cons(head(head(al)), acc))

# Returns all keys currently held in hybrid block-local map `lm`.
def xa_air_ra_lm_keys(lm):
    if (lm is None):
        return None
    elif pairp(lm):
        return xa_air_ra_lm_keys_al(lm, None)
    else:
        return map_keys(lm)

# Backward walk over one block, closing defs before opening uses at each instruction. Keep both
# operand cursors to load each MIR instruction once. `i` counts instructions not yet loaded.
# local
def xa_air_ra_rngl_insts(minsts: list[Any], i: int, defs, uses, ipos: int, rng, lm, nlm, lout):
    if pairp(defs):
        d = head(defs)
        vid = d[1]
        p = (ipos if al_eq(d[2], sym("early")) else al_wrap((ipos + 1)))
        h = (None if al_num_eq(nlm, 0) else xa_air_ra_lm_get(lm, vid))
        if (h is None):
            return xa_air_ra_rngl_insts(minsts, i, tail(defs), uses, ipos, xa_air_ra_rng_close(vid, p, p, rng), lm, nlm, lout)
        else:
            return xa_air_ra_rngl_insts(minsts, i, tail(defs), uses, ipos, rng, xa_air_ra_lm_del(lm, vid), al_wrap((nlm - 1)), cons(cons(vid, cons(p, h)), lout))
    elif pairp(uses):
        vid = head(uses)[1]
        if ((nlm > 0) and (not (xa_air_ra_lm_get(lm, vid) is None))):
            return xa_air_ra_rngl_insts(minsts, i, None, tail(uses), ipos, rng, lm, nlm, lout)
        else:
            ent = rng.get(vid)
            if ((not (ent is None)) and al_truthy(ent[0])):
                return xa_air_ra_rngl_insts(minsts, i, None, tail(uses), ipos, rng, lm, nlm, lout)
            else:
                return xa_air_ra_rngl_insts(minsts, i, None, tail(uses), ipos, rng, xa_air_ra_lm_put(lm, nlm, vid, ipos), al_wrap((nlm + 1)), lout)
    elif (i <= 0):
        return [rng, lm, nlm, lout]
    else:
        j = al_wrap((i - 1))
        mi = al_vec_ref(minsts, j)
        return xa_air_ra_rngl_insts(minsts, j, mi[2], mi[1], al_wrap((ipos - 2)), rng, lm, nlm, lout)

# Closes the runs of the block parameters `ps` at block start `bs` (a never-sighted one covers [bs, bs+1]); returns
# `(vec rng lm nlm lout)`.
def xa_air_ra_rngl_params(ps, bs, rng, lm, nlm, lout):
    if (ps is None):
        return [rng, lm, nlm, lout]
    else:
        v = head(ps)
        h = (None if al_num_eq(nlm, 0) else xa_air_ra_lm_get(lm, v))
        if (h is None):
            return xa_air_ra_rngl_params(tail(ps), bs, xa_air_ra_rng_close(v, bs, al_wrap((bs + 1)), rng), lm, nlm, lout)
        else:
            return xa_air_ra_rngl_params(tail(ps), bs, rng, xa_air_ra_lm_del(lm, v), al_wrap((nlm - 1)), cons(cons(v, cons(bs, h)), lout))

# Moves the local run of `vid` opened at `h` into `rng` (it continues into the previous block).
def xa_air_ra_rngl_transfer(vid, h, rng):
    ent = rng.get(vid)
    if (ent is None):
        return map_put(rng, vid, [True, h, None, h])
    else:
        return map_put(rng, vid, [True, h, ent[2], xa_air_ra_max2(h, ent[3])])

# Closes at `bs` the runs of the live-in vregs `a` that are not live out of the previous block (local runs emit a
# segment; parameters are already closed); returns `(vec rng lout nloc)`, `nloc` counting the local runs closed.
def xa_air_ra_rngl_close_ins(a, bs, params, rng, lm, lout, nloc):
    if (a is None):
        return [rng, lout, nloc]
    else:
        v = head(a)
        h = (None if (lm is None) else xa_air_ra_lm_get(lm, v))
        if (not (h is None)):
            return xa_air_ra_rngl_close_ins(tail(a), bs, params, rng, lm, cons(cons(v, cons(bs, h)), lout), al_wrap((nloc + 1)))
        elif ((not (params is None)) and al_truthy(xa_air_ra_memq_int(v, params))):
            return xa_air_ra_rngl_close_ins(tail(a), bs, params, rng, lm, lout, nloc)
        else:
            return xa_air_ra_rngl_close_ins(tail(a), bs, params, xa_air_ra_rng_close(v, bs, bs, rng), lm, lout, nloc)

# Opens runs for every vreg of `vids` at `hi`.
def xa_air_ra_rng_open_vids(vids, hi, rng):
    if (vids is None):
        return rng
    else:
        return xa_air_ra_rng_open_vids(tail(vids), hi, xa_air_ra_rng_open(head(vids), hi, rng))

# Fast-path block boundary when `lm` is empty and the block has no parameters (zero `lm` or `params` checks).
def xa_air_ra_rngl_boundary_fast(a, b, bs, hi, rng):
    if (a is None):
        return xa_air_ra_rng_open_vids(b, hi, rng)
    elif (b is None):
        return xa_air_ra_rngl_close_ins_fast(a, bs, rng)
    elif al_num_eq(head(a), head(b)):
        return xa_air_ra_rngl_boundary_fast(tail(a), tail(b), bs, hi, rng)
    elif (head(a) < head(b)):
        return xa_air_ra_rngl_boundary_fast(tail(a), b, bs, hi, xa_air_ra_rng_close(head(a), bs, bs, rng))
    else:
        return xa_air_ra_rngl_boundary_fast(a, tail(b), bs, hi, xa_air_ra_rng_open(head(b), hi, rng))

# Fast-path close of live-in vregs `a` at `bs` when `lm` and `params` are both empty.
def xa_air_ra_rngl_close_ins_fast(a, bs, rng):
    if (a is None):
        return rng
    else:
        return xa_air_ra_rngl_close_ins_fast(tail(a), bs, xa_air_ra_rng_close(head(a), bs, bs, rng))

# Block boundary at `bs`: merges the sorted live-in set `a` of the block starting there (local runs `lm`) with the
# sorted live-out set `b` of the block before it (ending at `hi` + 1). A run in both stays open (a local one moves into
# `rng`), one only live-in closes at `bs`, a vreg only live-out opens a run at `hi`. Returns `(vec rng lout nloc)`.
def xa_air_ra_rngl_boundary(a, b, bs, hi, params, rng, lm, lout, nloc):
    if (a is None):
        return [xa_air_ra_rng_open_vids(b, hi, rng), lout, nloc]
    elif (b is None):
        return xa_air_ra_rngl_close_ins(a, bs, params, rng, lm, lout, nloc)
    elif al_num_eq(head(a), head(b)):
        v = head(a)
        h = (None if (lm is None) else xa_air_ra_lm_get(lm, v))
        if (not (h is None)):
            return xa_air_ra_rngl_boundary(tail(a), tail(b), bs, hi, params, xa_air_ra_rngl_transfer(v, h, rng), lm, lout, al_wrap((nloc + 1)))
        elif ((not (params is None)) and al_truthy(xa_air_ra_memq_int(v, params))):
            return xa_air_ra_rngl_boundary(tail(a), tail(b), bs, hi, params, xa_air_ra_rng_open(v, hi, rng), lm, lout, nloc)
        else:
            return xa_air_ra_rngl_boundary(tail(a), tail(b), bs, hi, params, rng, lm, lout, nloc)
    elif (head(a) < head(b)):
        v = head(a)
        h = (None if (lm is None) else xa_air_ra_lm_get(lm, v))
        if (not (h is None)):
            return xa_air_ra_rngl_boundary(tail(a), b, bs, hi, params, rng, lm, cons(cons(v, cons(bs, h)), lout), al_wrap((nloc + 1)))
        elif ((not (params is None)) and al_truthy(xa_air_ra_memq_int(v, params))):
            return xa_air_ra_rngl_boundary(tail(a), b, bs, hi, params, rng, lm, lout, nloc)
        else:
            return xa_air_ra_rngl_boundary(tail(a), b, bs, hi, params, xa_air_ra_rng_close(v, bs, bs, rng), lm, lout, nloc)
    else:
        return xa_air_ra_rngl_boundary(a, tail(b), bs, hi, params, xa_air_ra_rng_open(head(b), hi, rng), lm, lout, nloc)

# Local runs of `ks` (keys of `lm`) not in the sorted live-in set `ins` (only with inconsistent liveness): they stay
# open into the previous block (moved into `rng`), or close at position 0 after the entry block (`entry-p`, segments).
def xa_air_ra_rngl_leftovers(ks, ins, lm, entry_p, rng, lout):
    if (ks is None):
        return cons(rng, lout)
    elif al_truthy(xa_air_ra_memq_int(head(ks), ins)):
        return xa_air_ra_rngl_leftovers(tail(ks), ins, lm, entry_p, rng, lout)
    elif al_truthy(entry_p):
        return xa_air_ra_rngl_leftovers(tail(ks), ins, lm, entry_p, rng, cons(cons(head(ks), cons(0, xa_air_ra_lm_get(lm, head(ks)))), lout))
    else:
        return xa_air_ra_rngl_leftovers(tail(ks), ins, lm, entry_p, xa_air_ra_rngl_transfer(head(ks), xa_air_ra_lm_get(lm, head(ks)), rng), lout)

# Walks `rord`, the reversed linear block order (instructions, parameters, then the boundary with the block before),
# threading the range map `rng` and the local segments `lout`; returns `(rng . lout)`.
def xa_air_ra_rng_blks(rord, blks, live_in, live_out, blk_spans, rng, lout):
    if (rord is None):
        return cons(rng, lout)
    else:
        bid = head(rord)
        bs = head(blk_spans.get(bid))
        blk = al_vec_ref(blks, bid)
        minsts = blk[4]
        n = al_len(minsts)
        params = blk[3]
        r1 = (
            [rng, None, 0, lout]
            if al_num_eq(n, 0)
            else xa_air_ra_rngl_insts(minsts, n, None, None, al_wrap((bs + al_wrap((2 * al_wrap((n + 1)))))), rng, None, 0, lout)
        )
        r2 = (r1 if (params is None) else xa_air_ra_rngl_params(params, bs, r1[0], r1[1], r1[2], r1[3]))
        rng2 = r2[0]
        lm = r2[1]
        nlm = r2[2]
        lout2 = r2[3]
        ins = al_vec_ref(live_in, bid)
        nxt = tail(rord)
        if (al_num_eq(nlm, 0) and (params is None)):
            rng3 = (
                xa_air_ra_rngl_close_ins_fast(ins, bs, rng2)
                if (nxt is None)
                else xa_air_ra_rngl_boundary_fast(ins, al_vec_ref(live_out, head(nxt)), bs, al_wrap((bs - 1)), rng2)
            )
            return xa_air_ra_rng_blks(nxt, blks, live_in, live_out, blk_spans, rng3, lout2)
        else:
            r3 = (
                xa_air_ra_rngl_close_ins(ins, bs, params, rng2, lm, lout2, 0)
                if (nxt is None)
                else xa_air_ra_rngl_boundary(ins, al_vec_ref(live_out, head(nxt)), bs, al_wrap((bs - 1)), params, rng2, lm, lout2, 0)
            )
            r4 = (
                xa_air_ra_rngl_leftovers(xa_air_ra_lm_keys(lm), ins, lm, al_bool((nxt is None)), r3[0], r3[1])
                if (r3[2] < nlm)
                else cons(r3[0], r3[1])
            )
            return xa_air_ra_rng_blks(nxt, blks, live_in, live_out, blk_spans, head(r4), tail(r4))

# Live ranges of a multi-block function (see the section comment): `(rng . segs)`, the range map of the runs crossing
# a block boundary and the block-local segments `(vid lo . hi)` sorted by vid (ascending positions per vid).
def xa_air_ra_rng_build(rord, blks, live_in, live_out, blk_spans):
    b0 = head(rord)
    r = xa_air_ra_rng_blks(rord, blks, live_in, live_out, blk_spans, xa_air_ra_rng_open_vids(al_vec_ref(live_out, b0), al_wrap((tail(blk_spans.get(b0)) - 1)), {}), None)
    return cons(head(r), xa_air_ra_sort_car(tail(r)))

# Union of two ascending range lists, merging overlapping or adjacent (hi + 1 >= lo) ranges.
def xa_air_ra_rng_union(a, b, acc):
    if ((a is None) and (b is None)):
        return reverse(acc)
    else:
        take_a = (al_bool((b is None)) or (pairp(a) and al_bool((head(head(a)) <= head(head(b))))))
        r = (head(a) if al_truthy(take_a) else head(b))
        return xa_air_ra_rng_union((tail(a) if al_truthy(take_a) else a), (b if al_truthy(take_a) else tail(b)), (
            cons(cons(head(head(acc)), xa_air_ra_max2(tail(head(acc)), tail(r))), tail(acc))
            if (pairp(acc) and (al_wrap((tail(head(acc)) + 1)) >= head(r)))
            else cons(r, acc)
        ))

# The leading local segments of `vid` in `segs` as an ascending range list (in reverse in `acc` until done).
def xa_air_ra_lseg_take(segs, vid, acc):
    if (pairp(segs) and al_num_eq(head(head(segs)), vid)):
        return xa_air_ra_lseg_take(tail(segs), vid, cons(tail(head(segs)), acc))
    else:
        return reverse(acc)

# Largest end of the ranges `rs`, at least `m`.
def xa_air_ra_ranges_max_hi(rs, m):
    if (rs is None):
        return m
    else:
        return xa_air_ra_ranges_max_hi(tail(rs), xa_air_ra_max2(m, tail(head(rs))))

# Ranges and last position `(rs . emax)` of a vreg from its range map entry `rent` (or nil) and its block-local
# segments `locs` (an ascending range list, or nil).
def xa_air_ra_rng_join(rent, locs):
    if (locs is None):
        if (rent is None):
            return None
        else:
            return cons(xa_air_ra_rng_final(rent), rent[3])
    elif (rent is None):
        if (tail(locs) is None):
            return cons(locs, tail(head(locs)))
        else:
            u = xa_air_ra_rng_union(locs, None, None)
            return cons(u, xa_air_ra_ranges_max_hi(u, -1))
    else:
        return cons(
            xa_air_ra_rng_union(xa_air_ra_rng_final(rent), locs, None),
            xa_air_ra_ranges_max_hi(locs, rent[3])
        )

# Final ascending ranges of a range map entry (a still-open run closes at position 0).
def xa_air_ra_rng_final(ent):
    if al_truthy(ent[0]):
        return xa_air_ra_rng_add(0, ent[1], ent[2])
    else:
        return ent[2]

# True when some range of `rs` holds position `p` strictly inside it (the vreg is live across an instruction at `p`).
def xa_air_ra_ranges_across_p(rs, p):
    if (rs is None):
        return None
    elif (head(head(rs)) >= p):
        return None
    elif (tail(head(rs)) > p):
        return True
    else:
        return xa_air_ra_ranges_across_p(tail(rs), p)

# Initializes zero counts for both ends of every candidate copy in `ds` so `cc-count-list` uses one lookup per def.
def xa_air_ra_cc_want(ds, cand, m):
    if (ds is None):
        return m
    else:
        return xa_air_ra_cc_want(tail(ds), cand, map_put(map_put(m, head(ds), 0), cand.get(head(ds)), 0))

# Definition counts of the tracked vregs (pre-seeded to 0 in `cnt`) among the defined vregs `dlist`.
def xa_air_ra_cc_count_list(dlist, cnt):
    if (dlist is None):
        return cnt
    else:
        v = head(dlist)
        c = cnt.get(v)
        return xa_air_ra_cc_count_list(tail(dlist), (cnt if (c is None) else map_put(cnt, v, al_wrap((c + 1)))))

# Definition count of tracked vreg `v` in `cnt`, a map or a dense i64-vec (-1 for an untracked id); nil if untracked.
def xa_air_ra_cc_cnt(cnt, v):
    if isinstance(cnt, list):
        c = al_vec_ref(cnt, v)
        if (c < 0):
            return None
        else:
            return c
    else:
        return cnt.get(v)

# True when candidate `d` is a qualifying pure copy: it and its source are each defined exactly once.
def xa_air_ra_cc_valid_p(d, cand, cnt):
    u = cand.get(d)
    return (
        al_bool((not (u is None))) and
        (al_equal(xa_air_ra_cc_cnt(cnt, d), 1) and al_equal(xa_air_ra_cc_cnt(cnt, u), 1))
    )

# Class root of qualifying copy `v`: follows copy sources while they qualify, at most `k` hops (the checker's
# xa-air-ra-chk-cc-follow bound); nil when the chain is longer, which leaves the copy a class of its own.
def xa_air_ra_cc_follow(v, cand, cnt, k):
    if (not al_truthy(xa_air_ra_cc_valid_p(v, cand, cnt))):
        return v
    elif (k <= 0):
        return None
    else:
        return xa_air_ra_cc_follow(cand.get(v), cand, cnt, al_wrap((k - 1)))

# Prepends root events `(d . root)` for the qualifying copies among `ds` (copies whose root lies more than 64 hops away
# get none).
def xa_air_ra_cc_roots_loop(ds, cand, cnt, acc):
    if (ds is None):
        return acc
    elif al_truthy(xa_air_ra_cc_valid_p(head(ds), cand, cnt)):
        r = xa_air_ra_cc_follow(head(ds), cand, cnt, 64)
        return xa_air_ra_cc_roots_loop(tail(ds), cand, cnt, (acc if (r is None) else cons(cons(head(ds), r), acc)))
    else:
        return xa_air_ra_cc_roots_loop(tail(ds), cand, cnt, acc)

# True when every candidate copy def of `ds` and its source (`cand`) is a fixnum vreg id in `0..n-1`, so the
# definition counts fit a dense vector.
def xa_air_ra_ccd_ok_p(ds, cand, n):
    if (ds is None):
        return True
    else:
        d = head(ds)
        u = cand.get(head(ds))
        if (numberp(d) and (d >= 0) and (d < n) and numberp(u) and (u >= 0) and (u < n)):
            return xa_air_ra_ccd_ok_p(tail(ds), cand, n)
        else:
            return None

# Dense xa-air-ra-cc-want: seeds the counts of both ends of every candidate copy of `ds` to 0 (untracked ids hold -1).
# local
# !unique: cnt: !i64-vec, -> !i64-vec
def xa_air_ra_ccd_want(ds, cand, cnt: list[int]) -> list[int]:
    if (ds is None):
        return cnt
    else:
        return xa_air_ra_ccd_want(tail(ds), cand, i64_vec_set(i64_vec_set(cnt, head(ds), 0), cand.get(head(ds)), 0))

# Dense xa-air-ra-cc-count-list: counts the definitions in `dlist` of the tracked vreg ids below `n`, in place.
# local
# !unique: cnt: !i64-vec, -> !i64-vec
def xa_air_ra_ccd_count(dlist, n, cnt: list[int]) -> list[int]:
    if (dlist is None):
        return cnt
    else:
        v = head(dlist)
        if (numberp(v) and (v >= 0) and (v < n) and (al_vec_ref(cnt, v) >= 0)):
            return xa_air_ra_ccd_count(tail(dlist), n, i64_vec_set(cnt, v, al_wrap((al_vec_ref(cnt, v) + 1))))
        else:
            return xa_air_ra_ccd_count(tail(dlist), n, cnt)

# Materializes only the single-definition copy links. Subsequent walks need no map lookups or count checks.
# local
# !unique: links: !i64-vec, -> !i64-vec
def xa_air_ra_ccd_links(ds, cand, cnt: list[int], links: list[int]) -> list[int]:
    if (ds is None):
        return links
    else:
        d = head(ds)
        u = cand.get(d)
        return xa_air_ra_ccd_links(tail(ds), cand, cnt, (
            i64_vec_set(links, d, u)
            if (al_num_eq(al_vec_ref(cnt, d), 1) and al_num_eq(al_vec_ref(cnt, u), 1))
            else links
        ))

# Same 64-hop cutoff as the checker, including cycles and exactly-64-hop paths to a terminal root.
# local
def xa_air_ra_ccd_follow(v: int, links: list[int], k: int) -> int:
    u = al_vec_ref(links, v)
    if (u < 0):
        return v
    elif (k <= 0):
        return -1
    else:
        return xa_air_ra_ccd_follow(u, links, al_wrap((k - 1)))

# Looks up qualifying copy roots in the dense link table; emits events in the same order as the sparse walk.
# local
def xa_air_ra_ccd_roots(ds, links: list[int], acc):
    if (ds is None):
        return acc
    else:
        d = head(ds)
        u = al_vec_ref(links, d)
        r = (-1 if (u < 0) else xa_air_ra_ccd_follow(u, links, 63))
        return xa_air_ra_ccd_roots(tail(ds), links, (acc if (r < 0) else cons(cons(d, r), acc)))

# Copy-class roots as vid-sorted `(vid . root)` events from the candidate copies `cand` (`d -> u`: a copy op with one
# def and one use, collected by the interval walk with their defs in `cand-l`). Use dense tables only for in-range IDs
# and sufficiently many candidates to amortize initialization; preserve the sparse walk for all other cases.
def xa_air_ra_cc_roots(cand, cand_l, dlist, n):
    if (cand_l is None):
        return None
    else:
        return xa_air_ra_sort_car((
            (
                lambda cnt:
                    (
                        xa_air_ra_ccd_roots(cand_l, xa_air_ra_ccd_links(cand_l, cand, cnt, ([-1] * n)), None)
                        if pairp(tail(tail(tail(tail(cand_l)))))
                        else xa_air_ra_cc_roots_loop(cand_l, cand, cnt, None)
                    )
            )(xa_air_ra_ccd_count(dlist, n, xa_air_ra_ccd_want(cand_l, cand, ([-1] * n))))
            if ((n <= 4000) and al_truthy(xa_air_ra_ccd_ok_p(cand_l, cand, n)))
            else xa_air_ra_cc_roots_loop(cand_l, cand, xa_air_ra_cc_count_list(dlist, xa_air_ra_cc_want(cand_l, cand, {})), None)
        ))

# Next sparse-table level from `v`: `w[i] = v[i] | v[i + half]` for i in [0, n - half).
def xa_air_ra_st_level(v, half, i, n, acc):
    if (al_wrap((i + half)) >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_ra_st_level(v, half, al_wrap((i + 1)), n, cons((al_vec_ref(v, i) | al_vec_ref(v, al_wrap((i + half)))), acc))

# Remaining levels from `prev` (level j-1, `half` = 2^(j-1)) while the next one is non-empty.
def xa_air_ra_st_build_loop(prev, half, acc):
    if (half >= al_len(prev)):
        return reverse(acc)
    else:
        w = xa_air_ra_st_level(prev, half, 0, al_len(prev), None)
        return xa_air_ra_st_build_loop(w, al_wrap((half * 2)), cons(w, acc))

# Range-OR sparse table of fixnum vector `v`: a vector of levels, level j holding the OR of each window of 2^j elements.
def xa_air_ra_st_build(v):
    return xa_air_list_to_vec(xa_air_ra_st_build_loop(v, 1, [v]))

# floor(log2 n) for n >= 1.
def xa_air_ra_ilog2(n, acc):
    if (n <= 1):
        return acc
    else:
        return xa_air_ra_ilog2((n >> 1), al_wrap((acc + 1)))

# OR of the table's base elements [lo, hi) (lo < hi) from two overlapping power-of-two windows,
# fast-pathing lengths 1 and 2 without computing ilog2.
def xa_air_ra_st_query(st, lo, hi):
    d = al_wrap((hi - lo))
    if al_num_eq(d, 1):
        return al_vec_ref(st[0], lo)
    elif al_num_eq(d, 2):
        lv0 = st[0]
        return (al_vec_ref(lv0, lo) | al_vec_ref(lv0, al_wrap((lo + 1))))
    else:
        j = xa_air_ra_ilog2(d, 0)
        lv = al_vec_ref(st, j)
        return (al_vec_ref(lv, lo) | al_vec_ref(lv, al_wrap((hi - al_wrap((1 << (j & 63)))))))

# Packs kind bits (low 4 bits) and clobber register mask (bits 4..) per interesting position into one 61-bit fixnum.
def xa_air_ra_xq_packed_vals(ipv, kv, k, n, csp_v, pos_mask, caller, acc):
    if (k >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        p = al_vec_ref(ipv, k)
        m0 = (caller if al_truthy(xa_air_ra_vec_has_p(csp_v, p)) else 0)
        pm = (None if (pos_mask is None) else pos_mask.get(p))
        mk = (m0 if (pm is None) else (m0 | pm))
        return xa_air_ra_xq_packed_vals(ipv, kv, al_wrap((k + 1)), n, csp_v, pos_mask, caller, cons((al_wrap((mk << 4)) | al_vec_ref(kv, k)), acc))

# Clobber masks of the interesting positions `ipv[k..n)`: every caller-saved register at a call or default safepoint
# (`csp-v`), plus the registers explicitly clobbered there (`pos-mask`, nil when none).
def xa_air_ra_xq_pos_masks(ipv, k, n, csp_v, pos_mask, caller, acc):
    if (k >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        p = al_vec_ref(ipv, k)
        m0 = (caller if al_truthy(xa_air_ra_vec_has_p(csp_v, p)) else 0)
        pm = (None if (pos_mask is None) else pos_mask.get(p))
        return xa_air_ra_xq_pos_masks(ipv, al_wrap((k + 1)), n, csp_v, pos_mask, caller, cons((m0 if (pm is None) else (m0 | pm)), acc))

# Fills the next-position table in place for positions `p..maxp`: `nv[p]` is the index of the first interesting
# position of `ipv` above `p`.
# local
# !unique: nv: !i64-vec, -> !i64-vec
def xa_air_ra_xq_next_fill(nv: list[int], ipv, n, k, p, maxp) -> list[int]:
    if (p > maxp):
        return nv
    elif ((k < n) and (al_vec_ref(ipv, k) <= p)):
        return xa_air_ra_xq_next_fill(nv, ipv, n, al_wrap((k + 1)), p, maxp)
    else:
        return xa_air_ra_xq_next_fill(i64_vec_set(nv, p, k), ipv, n, k, al_wrap((p + 1)), maxp)

# Compact crossing context `(vec ipv n table-a table-b nil next-v)`, `next-v` an i64-vec: when the target has <= 56
# numbered registers (both x86-64 and AArch64), packs `(mask << 4) | kind` into one sparse table (`table-b = nil`) to
# halve build/query work.
def xa_air_ra_xq_context(xpc, clob_map, target, maxp):
    ipv = xpc[0]
    kv = xpc[1]
    n = al_len(ipv)
    exp_m = clob_map[2]
    pos_mask = (
        None
        if al_num_eq(al_len(exp_m), 0)
        else xa_air_ra_lx_pos_masks(map_keys(exp_m), exp_m, xa_air_ra_tgt_reg_idx_map(target), {})
    )
    csp_v = clob_map[1]
    caller = xa_air_ra_tgt_caller_mask(target)
    next_v = xa_air_ra_xq_next_fill(([0] * (0 if (maxp < 0) else al_wrap((maxp + 1)))), ipv, n, 0, 0, maxp)
    if (al_len(xa_air_ra_tgt_reg_names(target)) <= 56):
        return [
            ipv,
            n,
            xa_air_ra_st_build(xa_air_ra_xq_packed_vals(ipv, kv, 0, n, csp_v, pos_mask, caller, None)),
            None,
            None,
            next_v
        ]
    else:
        return [
            ipv,
            n,
            xa_air_ra_st_build(kv),
            xa_air_ra_st_build(xa_air_ra_xq_pos_masks(ipv, 0, n, csp_v, pos_mask, caller, None)),
            None,
            next_v
        ]

# Queries the packed `(mask << 4) | kind` sparse table over ascending live ranges, accumulating OR in `acc`.
def xa_air_ra_xq_ranges_packed(rs, nv, pt, acc):
    if (rs is None):
        if al_num_eq(acc, 0):
            return None
        else:
            return cons((acc & 15), (acc >> 4))
    else:
        r0 = head(rs)
        lo = head(r0)
        hi = tail(r0)
        if (al_wrap((hi - lo)) < 2):
            return xa_air_ra_xq_ranges_packed(tail(rs), nv, pt, acc)
        else:
            k0 = al_vec_ref(nv, lo)
            k1 = al_vec_ref(nv, al_wrap((hi - 1)))
            return xa_air_ra_xq_ranges_packed(tail(rs), nv, pt, ((acc | xa_air_ra_st_query(pt, k0, k1)) if (k0 < k1) else acc))

# Queries the kinds and clobber mask strictly inside the live ranges; returns `(bits . mask)` or nil.
# When `mt` is nil, `kt` is a single packed `(mask << 4) | kind` sparse table.
def xa_air_ra_xq_ranges(rs, nv, kt, mt, bits, mask):
    if (mt is None):
        if (pairp(rs) and (tail(rs) is None)):
            r0 = head(rs)
            lo = head(r0)
            hi = tail(r0)
            if (al_wrap((hi - lo)) < 2):
                return None
            else:
                k0 = al_vec_ref(nv, lo)
                k1 = al_vec_ref(nv, al_wrap((hi - 1)))
                if (k0 < k1):
                    pv = xa_air_ra_st_query(kt, k0, k1)
                    if al_num_eq(pv, 0):
                        return None
                    else:
                        return cons((pv & 15), (pv >> 4))
                else:
                    return None
        else:
            return xa_air_ra_xq_ranges_packed(rs, nv, kt, 0)
    elif (rs is None):
        if al_num_eq(bits, 0):
            return None
        else:
            return cons(bits, mask)
    else:
        lo = head(head(rs))
        hi = tail(head(rs))
        if (al_wrap((hi - lo)) < 2):
            return xa_air_ra_xq_ranges(tail(rs), nv, kt, mt, bits, mask)
        else:
            k0 = al_vec_ref(nv, lo)
            k1 = al_vec_ref(nv, al_wrap((hi - 1)))
            if (k0 < k1):
                return xa_air_ra_xq_ranges(tail(rs), nv, kt, mt, (bits | xa_air_ra_st_query(kt, k0, k1)), (mask | xa_air_ra_st_query(mt, k0, k1)))
            else:
                return xa_air_ra_xq_ranges(tail(rs), nv, kt, mt, bits, mask)

# Cold-safepoint positions of the sorted vector `cv` strictly inside the ascending ranges `rs`, ascending.
def xa_air_ra_xq_csps(rs, cv, acc):
    if (rs is None):
        return reverse(acc)
    else:
        return xa_air_ra_xq_csps(tail(rs), cv, xa_air_ra_xq_csps_scan(cv, xa_air_ra_vec_first_gt(cv, head(head(rs)), 0, al_len(cv)), tail(head(rs)), acc))

# Prepends the positions `cv[k..]` below `hi`.
def xa_air_ra_xq_csps_scan(cv, k, hi, acc):
    if ((k >= al_len(cv)) or (al_vec_ref(cv, k) >= hi)):
        return acc
    else:
        return xa_air_ra_xq_csps_scan(cv, al_wrap((k + 1)), hi, cons(al_vec_ref(cv, k), acc))

# True when the interval is live across some call, safepoint or clobbering instruction (compact, list or span form).
def xa_air_ra_iv_crosses_any_p(iv):
    return al_bool((not (xa_air_ra_iv_xp(iv) is None)))

# Folds vid-sorted hint events into a map `vid -> hint` (`kind`: 'first, 'tied, 'uniq or 'segs; the fallback for vregs
# whose ids are not their indices).
def xa_air_ra_ev_to_map(evs, kind, m):
    if (evs is None):
        return m
    else:
        vid = head(head(evs))
        v = (xa_air_ra_ev_tied(evs, vid, None) if al_eq(kind, sym("tied")) else (xa_air_ra_ev_uniq(evs, vid, None) if al_eq(kind, sym("uniq")) else (xa_air_ra_lseg_take(evs, vid, None) if al_eq(kind, sym("segs")) else xa_air_ra_ev_first(evs, vid))))
        return xa_air_ra_ev_to_map(xa_air_ra_ev_drop_eq(evs, vid), kind, (m if (v is None) else map_put(m, vid, v)))

# Materializes the final list of interval records with hole-aware safepoint/call crossing flags and crossed positions
# (compact form with a clobber mask when `xq-mode` is set: `xq` the compact context, or nil without interesting
# positions; such records also carry the secondary tie in slot 17). The fixed/tied/edge-copy/copy-root/secondary-tie
# hints `fe te ie oe ce t2e` and the local range segments `le` are vid-sorted event lists zipped in vreg order while
# `zip-p` (returning 'restart at the first vreg whose id is not its index), else maps of the folded hints.
# local
def xa_air_ra_iv_build_list_loop(vregs: list[Any], i: int, n: int, spans, arena_m, must_spill_m, xpc, rng, has_arena, has_ms, xq_mode, xq, zip_p, fe, te, ie, oe, ce, le, t2e, acc):
    if (i >= n):
        return reverse(acc)
    else:
        vr = al_vec_ref(vregs, i)
        vid = vr[0]
        rep = vr[2]
        rent = (None if (rng is None) else rng.get(vid))
        l_p = ((pairp(le) and al_bool(al_num_eq(head(head(le)), vid))) if al_truthy(zip_p) else None)
        locs = (xa_air_ra_lseg_take(le, vid, None) if al_truthy(l_p) else (None if al_truthy(zip_p) else le.get(vid)))
        rj = (None if (rng is None) else xa_air_ra_rng_join(rent, locs))
        rr = (None if (rj is None) else head(rj))
        sph = (spans.get(vid) if (rng is None) else None)
        s = (head(head(rr)) if pairp(rr) else (-1 if (sph is None) else head(sph)))
        e = (tail(rj) if pairp(rr) else (-1 if (sph is None) else tail(sph)))
        rs = (rr if pairp(rr) else (None if (s < 0) else [cons(s, e)]))
        xr = ((None if ((xq is None) or (s < 0)) else xa_air_ra_xq_ranges(rs, xq[5], xq[2], xq[3], 0, 0)) if al_truthy(xq_mode) else (cons(0, None) if ((xpc is None) or (s < 0)) else (lambda ipv: xa_air_ra_xp_ranges(rs, ipv, xpc[1], al_len(ipv), 0, None))(xpc[0])))
        kbits = (0 if (xr is None) else head(xr))
        cross_sp = al_bool((not al_num_eq((kbits & 1), 0)))
        cross_call = (
            al_bool((not al_num_eq((kbits & 2), 0))) or
            (al_bool((not al_num_eq((kbits & 4), 0))) and al_eq(xa_air_ra_rep_kind(rep), sym("simd")))
        )
        xp = (
            (None if (xr is None) else (sym("crossed") if al_num_eq((kbits & 4), 0) else sym("csp")))
            if al_truthy(xq_mode)
            else tail(xr)
        )
        f_p = ((pairp(fe) and al_bool(al_num_eq(head(head(fe)), vid))) if al_truthy(zip_p) else None)
        t_p = ((pairp(te) and al_bool(al_num_eq(head(head(te)), vid))) if al_truthy(zip_p) else None)
        i_p = ((pairp(ie) and al_bool(al_num_eq(head(head(ie)), vid))) if al_truthy(zip_p) else None)
        o_p = ((pairp(oe) and al_bool(al_num_eq(head(head(oe)), vid))) if al_truthy(zip_p) else None)
        c_p = ((pairp(ce) and al_bool(al_num_eq(head(head(ce)), vid))) if al_truthy(zip_p) else None)
        fh = (tail(head(fe)) if al_truthy(f_p) else (None if al_truthy(zip_p) else fe.get(vid)))
        th = (xa_air_ra_ev_tied(te, vid, None) if al_truthy(t_p) else (None if al_truthy(zip_p) else te.get(vid)))
        ah = (arena_m.get(vid) if al_truthy(has_arena) else None)
        msh = (al_bool((vid in must_spill_m)) if al_truthy(has_ms) else None)
        ein = (xa_air_ra_ev_uniq(ie, vid, None) if al_truthy(i_p) else (None if al_truthy(zip_p) else ie.get(vid)))
        eout = (xa_air_ra_ev_uniq(oe, vid, None) if al_truthy(o_p) else (None if al_truthy(zip_p) else oe.get(vid)))
        cr = (tail(head(ce)) if al_truthy(c_p) else (None if al_truthy(zip_p) else ce.get(vid)))
        t2_p = ((pairp(t2e) and al_bool(al_num_eq(head(head(t2e)), vid))) if al_truthy(zip_p) else None)
        t2 = (tail(head(t2e)) if al_truthy(t2_p) else (None if al_truthy(zip_p) else t2e.get(vid)))
        if (al_truthy(zip_p) and (not al_num_eq(vid, i))):
            return sym("restart")
        else:
            return xa_air_ra_iv_build_list_loop(vregs, al_wrap((i + 1)), n, spans, arena_m, must_spill_m, xpc, rng, has_arena, has_ms, xq_mode, xq, zip_p, (xa_air_ra_ev_drop_eq(tail(fe), vid) if al_truthy(f_p) else fe), (xa_air_ra_ev_drop_eq(tail(te), vid) if al_truthy(t_p) else te), (xa_air_ra_ev_drop_eq(tail(ie), vid) if al_truthy(i_p) else ie), (xa_air_ra_ev_drop_eq(tail(oe), vid) if al_truthy(o_p) else oe), (xa_air_ra_ev_drop_eq(tail(ce), vid) if al_truthy(c_p) else ce), (xa_air_ra_ev_drop_eq(tail(le), vid) if al_truthy(l_p) else le), (xa_air_ra_ev_drop_eq(tail(t2e), vid) if al_truthy(t2_p) else t2e), cons(
                (
                    [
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
                        (0 if (xr is None) else tail(xr)),
                        t2
                    ]
                    if al_truthy(xq_mode)
                    else [vid, rep, s, e, cross_sp, cross_call, fh, th, ah, msh, None, xp, ein, eout, rs, cr]
                ),
                acc
            ))

# Builds full `ra-ivinfo` (intervals, flag ranges, safepoints, calls, clobbers, arena exits), with a fast single-block bypass.
def xa_air_ra_build_intervals_core(mfn, order, live_in, live_out, single_blk_p):
    return xa_air_ra_build_intervals_tgt(mfn, order, live_in, live_out, single_blk_p, None)

# xa-air-ra-build-intervals-core for the allocator of `target` (nil: the checker's explicit records): the records get
# the compact crossing form with clobber masks and the bundle carries the clobber structure (slot 12).
# When `has-arena-p` is nil, skips the whole-function arena-CFG scan.
def xa_air_ra_build_intervals_tgt_opt(mfn, order, live_in, live_out, single_blk_p, target, has_arena_p):
    vregs = mfn[2]
    blks = mfn[3]
    acfg = (cons({}, {}) if (not al_truthy(has_arena_p)) else ((
        lambda minsts0:
            cons(tail(xa_air_ra_assign_arena_ids_insts(minsts0, 0, al_len(minsts0), 0, 1, {})), {})
    )(blks[0][4]) if al_truthy(single_blk_p) else xa_air_ra_compute_arena_cfg(blks, order)))
    id_map = head(acfg)
    arena_in = tail(acfg)
    must_spill_m = (
        {}
        if (al_truthy(single_blk_p) or (mfn[5] is None))
        else xa_air_ra_compute_must_spill_loop(blks, order, live_in, {})
    )
    x64_p = (al_bool((not (target is None))) and al_equal(xa_air_ra_tgt_name(target), "x86-64"))
    wres = xa_air_ra_iv_walk_blks(order, blks, live_in, live_out, id_map, arena_in, 0, single_blk_p, {}, None, None, {}, {}, None, None, None, None, None, None, {}, None, None, None, None, x64_p, None)
    arena_m = wres[3]
    fr_list = wres[4]
    sp_list = wres[5]
    call_list = wres[6]
    clob_list = wres[7]
    ae_list = wres[8]
    fclob_list = wres[9]
    blk_spans = wres[10]
    rngs = (
        None
        if al_truthy(single_blk_p)
        else xa_air_ra_rng_build(reverse(order), blks, live_in, live_out, blk_spans)
    )
    rng = (None if al_truthy(single_blk_p) else head(rngs))
    segs = (None if al_truthy(single_blk_p) else tail(rngs))
    spans1 = (
        xa_air_ra_iv_rev_blks(reverse(order), blks, live_in, live_out, blk_spans, wres[0], {})
        if al_truthy(single_blk_p)
        else None
    )
    csp_list = wres[12]
    xpc = xa_air_ra_xp_context(sp_list, call_list, clob_list, csp_list)
    clob_map = (None if (target is None) else xa_air_ra_build_clob_map(target, sp_list, call_list, clob_list))
    xq = (
        None
        if ((target is None) or (xpc is None))
        else xa_air_ra_xq_context(xpc, clob_map, target, wres[16])
    )
    ecp = (
        cons(None, None)
        if al_truthy(single_blk_p)
        else xa_air_ra_ec_partner_maps(order, blks, None, None)
    )
    fixed_ev = xa_air_ra_sort_car(reverse(wres[1]))
    tied_ev = xa_air_ra_sort_car(reverse(wres[2]))
    tied2_ev = xa_air_ra_sort_car(reverse(wres[17]))
    croots = xa_air_ra_cc_roots(wres[11], wres[15], wres[14], al_len(vregs))
    nv = al_len(vregs)
    has_arena = al_bool((al_len(arena_m) > 0))
    has_ms = al_bool((al_len(must_spill_m) > 0))
    ivs0 = xa_air_ra_iv_build_list_loop(vregs, 0, nv, spans1, arena_m, must_spill_m, xpc, rng, has_arena, has_ms, al_bool((not (target is None))), xq, True, fixed_ev, tied_ev, head(ecp), tail(ecp), croots, segs, tied2_ev, None)
    ivs = (
        xa_air_ra_iv_build_list_loop(vregs, 0, nv, spans1, arena_m, must_spill_m, xpc, rng, has_arena, has_ms, al_bool((not (target is None))), xq, None, xa_air_ra_ev_to_map(fixed_ev, sym("first"), {}), xa_air_ra_ev_to_map(tied_ev, sym("tied"), {}), xa_air_ra_ev_to_map(head(ecp), sym("uniq"), {}), xa_air_ra_ev_to_map(tail(ecp), sym("uniq"), {}), xa_air_ra_ev_to_map(croots, sym("first"), {}), xa_air_ra_ev_to_map(segs, sym("segs"), {}), xa_air_ra_ev_to_map(tied2_ev, sym("first"), {}), None)
        if al_eq(ivs0, sym("restart"))
        else ivs0
    )
    return [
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

# Compatibility wrapper for `xa-air-ra-build-intervals-tgt-opt` with arena scanning enabled.
def xa_air_ra_build_intervals_tgt(mfn, order, live_in, live_out, single_blk_p, target):
    return xa_air_ra_build_intervals_tgt_opt(mfn, order, live_in, live_out, single_blk_p, target, True)

# Multi-block interval-construction entry point wrapping `xa-air-ra-build-intervals-core`.
def xa_air_ra_build_intervals(mfn, order, live_in, live_out):
    return xa_air_ra_build_intervals_core(mfn, order, live_in, live_out, None)

# Returns true when a parallel-copy location is a stack/memory slot (`gc-slot`, `raw-slot`, `simd-slot`, or `scratch-slot`).
def xa_air_ra_parcopy_slot_p(loc):
    return (
        pairp(loc) and
        (
            al_eq(head(loc), sym("gc-slot")) or
            (
                al_eq(head(loc), sym("raw-slot")) or
                (al_eq(head(loc), sym("simd-slot")) or al_eq(head(loc), sym("scratch-slot")))
            )
        )
    )

# Prefix-matching helper used to classify FP and SIMD register names (non-allocating).
def xa_air_ra_parcopy_starts_with_p(s, pfx):
    return string_eq_at(s, 0, pfx)

# Checks whether an ASCII code point is a decimal digit `'0'..'9'`.
def xa_air_ra_parcopy_digit_p(cc):
    return (al_bool((cc >= 48)) and al_bool((cc <= 57)))

# Identifies scalar/vector FP register names (`xmm*` on x86-64, `d<digit>*` on AArch64).
def xa_air_ra_parcopy_fp_reg_p(loc):
    return (
        al_or(
            xa_air_ra_parcopy_starts_with_p(loc, "xmm"),
            lambda: (
                (xa_air_ra_parcopy_digit_p(al_at(loc, 1)) if al_num_eq(al_at(loc, 0), 100) else None)
                if (al_len(loc) >= 2)
                else None
            )
        )
        if stringp(loc)
        else None
    )

# Identifies 128-bit+ SIMD locations (tagged SIMD slots, `ymm*`/`zmm*`, or AArch64 `q*`/`v*` regs).
def xa_air_ra_parcopy_simd_loc_p(loc):
    if pairp(loc):
        return (
            al_eq(head(loc), sym("simd-slot")) or
            (
                al_eq(head(loc), sym("raw-slot")) and
                (pairp(tail(tail(loc))) and al_eq(nth(2, loc), sym("simd")))
            )
        )
    elif stringp(loc):
        return al_or(
            xa_air_ra_parcopy_starts_with_p(loc, "ymm"),
            lambda: al_or(
                xa_air_ra_parcopy_starts_with_p(loc, "zmm"),
                lambda: (
                    (
                        xa_air_ra_parcopy_digit_p(al_at(loc, 1))
                        if (al_num_eq(al_at(loc, 0), 113) or al_num_eq(al_at(loc, 0), 118))
                        else None
                    )
                    if (al_len(loc) >= 2)
                    else None
                )
            )
        )
    else:
        return None

# True when the list `xs` has at most `k` elements; walks at most k+1 cells.
def xa_air_ra_len_le_p(xs, k):
    if (xs is None):
        return True
    elif (k <= 0):
        return None
    else:
        return xa_air_ra_len_le_p(tail(xs), al_wrap((k - 1)))

# xa-air-ra-parcopy-validate for a short copy list: the destinations seen so far live in a list compared with `equal`,
# as the map keys compare, so the verdict and its order are unchanged without hashing every location.
def xa_air_ra_parcopy_validate_l(copies, tmp_reg, seen):
    if (copies is None):
        return None
    else:
        p = head(copies)
        d = head(p)
        s = tail(p)
        if (al_equal(d, tmp_reg) or al_equal(s, tmp_reg)):
            return [sym("err"), ("parcopy tmp-reg conflict: " + format_sexp(tmp_reg))]
        elif al_truthy(xa_air_ra_in_list_p(d, seen)):
            return [sym("err"), ("parcopy duplicate destination: " + format_sexp(d))]
        else:
            return xa_air_ra_parcopy_validate_l(tail(copies), tmp_reg, cons(d, seen))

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

# Classifies any location belonging to the unified FP/SIMD register-and-slot partition: SIMD slots and the register
# names `xmm*`/`ymm*`/`zmm*` and `d`/`q`/`v` followed by a digit (`simd-loc-p` or `fp-reg-p`, dispatched on the
# first character so general-purpose register names cost one test).
def xa_air_ra_parcopy_fp_simd_p(loc):
    if pairp(loc):
        return xa_air_ra_parcopy_simd_loc_p(loc)
    elif stringp(loc):
        n = al_len(loc)
        if al_num_eq(n, 0):
            return None
        else:
            c0 = al_at(loc, 0)
            if al_num_eq(c0, 120):
                return xa_air_ra_parcopy_starts_with_p(loc, "xmm")
            elif al_num_eq(c0, 121):
                return xa_air_ra_parcopy_starts_with_p(loc, "ymm")
            elif al_num_eq(c0, 122):
                return xa_air_ra_parcopy_starts_with_p(loc, "zmm")
            elif (al_num_eq(c0, 113) or al_num_eq(c0, 118) or al_num_eq(c0, 100)):
                return (xa_air_ra_parcopy_digit_p(al_at(loc, 1)) if (n >= 2) else None)
            else:
                return None
    else:
        return None

# Checks whether an FP/SIMD copy partition touches any 16-byte SIMD location to select wide scratch temporaries.
def xa_air_ra_parcopy_has_simd_p(copies):
    if (copies is None):
        return None
    elif (al_truthy(xa_air_ra_parcopy_simd_loc_p(head(head(copies)))) or
        al_truthy(xa_air_ra_parcopy_simd_loc_p(tail(head(copies))))):
        return True
    else:
        return xa_air_ra_parcopy_has_simd_p(tail(copies))

# Checks whether a copy partition names a 256-bit "ymm" register (x86-64 edges carrying AVX vectors), whose cycles
# must break through the 32-byte `ymm-tmp` rather than a 16-byte temp.
def xa_air_ra_parcopy_has_ymm_p(copies):
    if (copies is None):
        return None
    elif ((stringp(head(head(copies))) and
            al_truthy(xa_air_ra_parcopy_starts_with_p(head(head(copies)), "ymm"))) or
        (stringp(tail(head(copies))) and
            al_truthy(xa_air_ra_parcopy_starts_with_p(tail(head(copies)), "ymm")))):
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

# Partition GPR vs unified FP/SIMD moves (with transitive slot-closure so shared raw-slots stay together); without an
# FP/SIMD move no location can join that partition, so the closure is skipped.
def xa_air_ra_parcopy_partition(copies):
    seeded = xa_air_ra_parcopy_seed(copies, {}, None, None)
    if (nth(1, seeded) is None):
        return [nth(2, seeded), None]
    else:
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

# True when some pending copy of `rem` reads location `d`.
def xa_air_ra_parcopy_read_p(rem, d):
    if (rem is None):
        return None
    elif al_equal(tail(head(rem)), d):
        return True
    else:
        return xa_air_ra_parcopy_read_p(tail(rem), d)

# xa-air-ra-parcopy-find-ready for a short pending list `all`: a copy is ready when no pending copy reads its
# destination (a zero source count), found by scanning instead of building the count map; same pick and order.
def xa_air_ra_parcopy_find_ready_l(rem, all, prev_rev):
    if (rem is None):
        return None
    else:
        p = head(rem)
        if al_truthy(xa_air_ra_parcopy_read_p(all, head(p))):
            return xa_air_ra_parcopy_find_ready_l(tail(rem), all, cons(p, prev_rev))
        else:
            return cons(p, xa_rev_prepend(prev_rev, tail(rem)))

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

# Sequentializes a register-class copy partition by emitting ready moves and breaking remaining cycles with bounded steps.
def xa_air_ra_parcopy_loop(rem, cycle_tmp, mem_tmp, slot_cycle_tmp, steps, max_steps, acc):
    if (rem is None):
        return reverse(acc)
    elif (steps >= max_steps):
        return [sym("err"), "parcopy iteration cap exceeded"]
    else:
        ready = (
            xa_air_ra_parcopy_find_ready_l(rem, rem, None)
            if al_truthy(xa_air_ra_len_le_p(rem, 8))
            else xa_air_ra_parcopy_find_ready(rem, xa_air_ra_parcopy_src_counts(rem, {}), None)
        )
        if (not (ready is None)):
            p = head(ready)
            nrem = tail(ready)
            return xa_air_ra_parcopy_loop(nrem, cycle_tmp, mem_tmp, slot_cycle_tmp, al_wrap((steps + 1)), max_steps, xa_air_ra_parcopy_emit_mov(head(p), tail(p), mem_tmp, acc))
        else:
            slot_p = xa_air_ra_parcopy_find_slot_pair(rem)
            use_slot_break = (al_bool((not (slot_p is None))) and al_bool((not (slot_cycle_tmp is None))))
            p0 = (slot_p if al_truthy(use_slot_break) else head(rem))
            d0 = head(p0)
            ctmp = (slot_cycle_tmp if al_truthy(use_slot_break) else cycle_tmp)
            nrem = xa_air_ra_parcopy_rewrite_src(rem, d0, ctmp, None)
            acc1 = xa_air_ra_parcopy_emit_mov(ctmp, d0, mem_tmp, acc)
            return xa_air_ra_parcopy_loop(nrem, cycle_tmp, mem_tmp, slot_cycle_tmp, al_wrap((steps + 1)), max_steps, acc1)

# Runs the parallel-copy scheduler on one non-empty class partition with a `4*(N+1)` step bound.
def xa_air_ra_parcopy_run_part(part, cycle_tmp, mem_tmp, slot_cycle_tmp):
    if (part is None):
        return None
    else:
        return xa_air_ra_parcopy_loop(part, cycle_tmp, mem_tmp, slot_cycle_tmp, 0, al_wrap((4 * al_wrap((1 + xa_list_len(part))))), None)

# Top-level parallel-copy resolver validating inputs, partitioning GPR vs FP/SIMD copies, and emitting mem-to-mem-free moves.
def xa_air_ra_resolve_parcopy(copies, tmp_reg):
    verr = (
        xa_air_ra_parcopy_validate_l(copies, tmp_reg, None)
        if al_truthy(xa_air_ra_len_le_p(copies, 8))
        else xa_air_ra_parcopy_validate(copies, tmp_reg, {})
    )
    if (not (verr is None)):
        return verr
    else:
        filtered = xa_air_ra_parcopy_filter_self(copies, None)
        if (filtered is None):
            return None
        elif (tail(filtered) is None):
            d = head(head(filtered))
            s = tail(head(filtered))
            return reverse(xa_air_ra_parcopy_emit_mov(d, s, (("x17" if al_equal(tmp_reg, "x16") else tmp_reg) if (not (al_truthy(xa_air_ra_parcopy_fp_simd_p(d)) or al_truthy(xa_air_ra_parcopy_fp_simd_p(s)))) else ([sym("simd-tmp2")] if (al_truthy(xa_air_ra_parcopy_simd_loc_p(d)) or al_truthy(xa_air_ra_parcopy_simd_loc_p(s))) else [sym("fp-tmp2")])), None))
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

# Build compact clobber structure: (vec target call-sp-vec explicit-clob-map)
# Calls and default safepoints (safepoints without explicit clobbers) share one sorted vector
# for all scratch+fp regs instead of duplicating & sorting 24+ times per function.
def xa_air_ra_clob_add_regs(regs, pos, cmap):
    if (regs is None):
        return cmap
    else:
        r = head(regs)
        cur = cmap.get(r)
        return xa_air_ra_clob_add_regs(tail(regs), pos, map_put(cmap, r, cons(pos, cur)))

# Records instruction-specific clobber lists and tracks which positions supplied explicit clobbers.
def xa_air_ra_clob_add_explicit(clob_list, tgt_all, all_ptr, all_pos, cmap, pos_m):
    if (clob_list is None):
        return [cmap, pos_m, reverse(all_pos)]
    else:
        it = head(clob_list)
        pos = head(it)
        regs = tail(it)
        if ((not (all_ptr is None)) and al_eq(regs, all_ptr)):
            return xa_air_ra_clob_add_explicit(tail(clob_list), tgt_all, all_ptr, cons(pos, all_pos), cmap, map_put(pos_m, pos, True))
        elif al_equal(regs, tgt_all):
            return xa_air_ra_clob_add_explicit(tail(clob_list), tgt_all, regs, cons(pos, all_pos), cmap, map_put(pos_m, pos, True))
        else:
            return xa_air_ra_clob_add_explicit(tail(clob_list), tgt_all, all_ptr, all_pos, xa_air_ra_clob_add_regs(regs, pos, cmap), map_put(pos_m, pos, True))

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

# Checks whether an integer list is already strictly ascending after `prev`.
def xa_air_ra_strict_asc_loop(xs, prev):
    if (xs is None):
        return True
    elif (head(xs) <= prev):
        return None
    else:
        return xa_air_ra_strict_asc_loop(tail(xs), head(xs))

# Normalizes an integer list into a strictly ascending sorted set, returning it unchanged when already canonical.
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

# Builds the per-physical-register sorted clobber position table from calls, safepoints, and explicit clobbers.
def xa_air_ra_build_clob_map(target, safepoints, calls, clob_list):
    has_exp = al_bool((not (clob_list is None)))
    tgt_all = xa_air_ra_tgt_all_caller(target)
    er = (
        xa_air_ra_clob_add_explicit(clob_list, tgt_all, None, None, {}, {})
        if al_truthy(has_exp)
        else [{}, {}, None]
    )
    exp_raw = nth(0, er)
    exp_pos_m = nth(1, er)
    all_pos = nth(2, er)
    def_sps = (xa_air_ra_clob_filter_sps(safepoints, exp_pos_m, None) if al_truthy(has_exp) else safepoints)
    csp0 = xa_air_ra_iset_union(xa_air_ra_ensure_iset(calls), xa_air_ra_ensure_iset(def_sps))
    csp_list = (csp0 if (all_pos is None) else xa_air_ra_iset_union(csp0, xa_air_ra_ensure_iset(all_pos)))
    csp_vec = (None if (csp_list is None) else xa_air_list_to_vec(csp_list))
    exp_out = (
        {}
        if al_num_eq(al_len(exp_raw), 0)
        else xa_air_ra_clob_finalize_regs(map_keys(exp_raw), exp_raw, {})
    )
    return [target, csp_vec, exp_out]

# Groups soft fixed-operand uses `(reg pos . vid)` (latest first) into `reg -> ((pos . vid) ...)` lists in ascending
# position order.
def xa_air_ra_soft_group(evs, m):
    if (evs is None):
        return m
    else:
        ev = head(evs)
        r = head(ev)
        return xa_air_ra_soft_group(tail(evs), map_put(m, r, cons(tail(ev), m.get(r))))

# Extends a clobber structure with the soft fixed-operand map built from the interval walk's soft uses `soft-l`
# (element 3; unchanged when there is none).
def xa_air_ra_clob_map_with_soft(clob_map, soft_l):
    if (soft_l is None):
        return clob_map
    else:
        return [clob_map[0], clob_map[1], clob_map[2], xa_air_ra_soft_group(soft_l, {})]

# Tests via binary search whether physical register `preg` is clobbered strictly inside live interval `(s, e)`.
def xa_air_ra_reg_clobbered_p(preg, s, e, clob_map):
    if (s < 0):
        return None
    else:
        tgt = clob_map[0]
        csp_v = clob_map[1]
        exp_m = clob_map[2]
        if ((not (csp_v is None)) and
            (al_truthy(xa_air_ra_tgt_is_scratch_p(tgt, preg)) or
                al_truthy(xa_air_ra_tgt_is_fp_p(tgt, preg))) and
            al_truthy(xa_air_ra_vec_any_between_p(csp_v, s, e))):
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
        all_p = (
            al_or(xa_air_ra_tgt_is_scratch_p(tgt, preg), lambda: xa_air_ra_tgt_is_fp_p(tgt, preg))
            if (not (csp_v is None))
            else None
        )
        return xa_air_ra_reg_clobbered_at_loop(ps, all_p, csp_v, (None if al_num_eq(al_len(exp_m), 0) else exp_m.get(preg)))

# True when `preg` is clobbered by an instruction interval `iv` is live across: its hole-aware crossed positions when
# known, else any clobber strictly inside its linear span.
def xa_air_ra_iv_clobbered_p(preg, iv, clob_map):
    xp = xa_air_ra_iv_xp(iv)
    if al_eq(xp, sym("span")):
        return xa_air_ra_reg_clobbered_p(preg, iv[2], iv[3], clob_map)
    else:
        return xa_air_ra_reg_clobbered_at_p(preg, xp, clob_map)

# True when two ascending closed range lists `((lo . hi) ...)` share a position.
def xa_air_ra_ranges_meet_p(a, b):
    if ((a is None) or (b is None)):
        return None
    elif (tail(head(a)) < head(head(b))):
        return xa_air_ra_ranges_meet_p(tail(a), b)
    elif (tail(head(b)) < head(head(a))):
        return xa_air_ra_ranges_meet_p(a, tail(b))
    else:
        return True

# True when ascending range list `a` intersects single closed range `[lo, hi]`.
def xa_air_ra_ranges_meet1_p(a, lo, hi):
    if (a is None):
        return None
    elif (tail(head(a)) < lo):
        return xa_air_ra_ranges_meet1_p(tail(a), lo, hi)
    elif (head(head(a)) <= hi):
        return True
    else:
        return None

# Fast-path occupancy fit check for a single closed range `[lo, hi]`.
def xa_air_ra_lx_fits1_p(occ, lo, hi):
    if (occ is None):
        return True
    else:
        e0 = head(occ)
        oend = head(e0)
        if (oend < lo):
            return xa_air_ra_lx_fits1_p(tail(occ), lo, hi)
        else:
            ors = head(tail(e0))
            if (tail(ors) is None):
                if (head(head(ors)) <= hi):
                    return None
                else:
                    return xa_air_ra_lx_fits1_p(tail(occ), lo, hi)
            elif al_truthy(xa_air_ra_ranges_meet1_p(ors, lo, hi)):
                return None
            else:
                return xa_air_ra_lx_fits1_p(tail(occ), lo, hi)

# True when no unexpired occupant in `occ` has a live range meeting the ranges `rs` of an interval starting at `s`.
def xa_air_ra_lx_fits_p(occ, rs, s):
    if (occ is None):
        return True
    elif (pairp(rs) and (tail(rs) is None)):
        return xa_air_ra_lx_fits1_p(occ, head(head(rs)), tail(head(rs)))
    elif ((head(head(occ)) >= s) and al_truthy(xa_air_ra_ranges_meet_p(head(tail(head(occ))), rs))):
        return None
    else:
        return xa_air_ra_lx_fits_p(tail(occ), rs, s)

# True when every unexpired occupant of `occ` whose ranges meet `rs` belongs to copy class `cls` (it holds the same bits).
def xa_air_ra_lx_fits_class_p(occ, rs, s, cls):
    if (occ is None):
        return True
    elif ((head(head(occ)) >= s) and
        (not al_num_eq(xa_air_ra_iv_class(tail(tail(head(occ)))), cls)) and
        al_truthy(xa_air_ra_ranges_meet_p(head(tail(head(occ))), rs))):
        return None
    else:
        return xa_air_ra_lx_fits_class_p(tail(occ), rs, s, cls)

# True when pure copy `iv` may take its source's register (occupancy `occ`): it is live across no call, safepoint or
# clobber (so no save plan or scrub ever sees two co-located copies) and conflicts only with members of its copy class.
def xa_air_ra_lx_copy_fits_p(occ, iv, rs, s):
    r = xa_air_ra_iv_croot(iv)
    return (
        (
            xa_air_ra_lx_fits_class_p(occ, rs, s, r)
            if (not al_truthy(xa_air_ra_iv_crosses_any_p(iv)))
            else None
        )
        if (not (r is None))
        else None
    )

# Unexpired occupants (span end at or after `s`) of an occupancy list (reversed).
def xa_air_ra_occ_live(occ, s, acc):
    if (occ is None):
        return acc
    elif (head(head(occ)) < s):
        return xa_air_ra_occ_live(tail(occ), s, acc)
    elif ((acc is None) and (tail(occ) is None)):
        return occ
    else:
        return xa_air_ra_occ_live(tail(occ), s, cons(head(occ), acc))

# Returns nil for no conflict, the only conflicting occupancy record, or 'many. Eviction can never
# take a second conflicting occupant, so stop there instead of materializing and traversing a list.
# local
def xa_air_ra_lx_conflict(occ, rs, s, first):
    if (occ is None):
        return first
    elif ((head(head(occ)) >= s) and al_truthy(xa_air_ra_ranges_meet_p(head(tail(head(occ))), rs))):
        if (first is None):
            return xa_air_ra_lx_conflict(tail(occ), rs, s, head(occ))
        else:
            return sym("many")
    else:
        return xa_air_ra_lx_conflict(tail(occ), rs, s, first)

# Occupancy list without the entry `ent` (identity), reversed.
def xa_air_ra_occ_drop(occ, ent, acc):
    if (occ is None):
        return acc
    elif al_eq(head(occ), ent):
        return xa_air_ra_occ_drop(tail(occ), ent, acc)
    else:
        return xa_air_ra_occ_drop(tail(occ), ent, cons(head(occ), acc))

# True when an ascending `(pos . vid)` list holds a position strictly inside a range of `rs` that belongs to another vreg.
def xa_air_ra_soft_hit_p(ps, vid, rs):
    if ((ps is None) or (rs is None)):
        return None
    elif (tail(head(rs)) <= head(head(ps))):
        return xa_air_ra_soft_hit_p(ps, vid, tail(rs))
    elif (head(head(rs)) >= head(head(ps))):
        return xa_air_ra_soft_hit_p(tail(ps), vid, rs)
    elif al_num_eq(tail(head(ps)), vid):
        return xa_air_ra_soft_hit_p(tail(ps), vid, rs)
    else:
        return True

# First register of index list `cands` that interval `vid` (ranges `rs`, start `s`, clobber mask `cm`) fits in and is
# unclobbered at, skipping soft fixed-operand clobbers (a variable shift count in rcx: the backend saves and restores
# that register around the instruction) when `softv` (index -> ascending `(pos . vid)` list) is given; -1 if none.
def xa_air_ra_lx_free_pass(cands, active, rs, s, cm, softv, vid):
    if (cands is None):
        return -1
    else:
        i = head(cands)
        if (al_num_eq((cm & al_wrap((1 << (i & 63)))), 0) and
            al_truthy((
                lambda occ:
                    (True if (occ is None) else xa_air_ra_lx_fits_p(occ, rs, s))
            )(al_vec_ref(active, i))) and
            ((softv is None) or
                al_truthy((
                    lambda ps:
                        (al_bool((ps is None)) or al_bool((not al_truthy(xa_air_ra_soft_hit_p(ps, vid, rs)))))
                )(al_vec_ref(softv, i))))):
            return i
        else:
            return xa_air_ra_lx_free_pass(tail(cands), active, rs, s, cm, softv, vid)

# Free candidate register index for an interval, preferring one without soft fixed-operand clobbers; -1 if none.
def xa_air_ra_lx_pick_free(cands, active, rs, s, cm, softv, vid):
    if (softv is None):
        return xa_air_ra_lx_free_pass(cands, active, rs, s, cm, None, vid)
    else:
        i = xa_air_ra_lx_free_pass(cands, active, rs, s, cm, softv, vid)
        if (i < 0):
            return xa_air_ra_lx_free_pass(cands, active, rs, s, cm, None, vid)
        else:
            return i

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

# Linear scan records register locations immediately and queues spills for a separate, start-ordered slot pass.
# An eviction spills the occupant's whole interval, including its history before the current scan position.
# State: `(vec loc-map active spills wst used)`; only a weighted eviction materializes the lazy spill weights.
def xa_air_ra_ls_spill_iv(iv, st):
    return [st[0], st[1], cons(iv, st[2]), st[3], st[4]]

# Assigns a register to `iv`, spilling the one non-fixed interfering occupant when necessary.
def xa_air_ra_lx_evict_and_take(iv, rs, i, nm, st):
    s = iv[2]
    occ = al_vec_ref(st[1], i)
    ent = xa_air_ra_lx_conflict(occ, rs, s, None)
    if (ent is None):
        return xa_air_ra_lx_assign(iv, rs, i, nm, st)
    elif al_eq(ent, sym("many")):
        return None
    else:
        other = tail(tail(ent))
        if (not (other[6] is None)):
            return None
        else:
            active = map_put(st[1], i, xa_air_ra_occ_drop(occ, ent, None))
            evicted = [map_del(st[0], other[0]), active, st[2], st[3], st[4]]
            return xa_air_ra_ls_spill_iv(other, xa_air_ra_lx_assign(iv, rs, i, nm, evicted))

# Pack spill homes by closed intervals, never reusing a slot at a touching boundary. Keep traced and raw homes separate.
# Doing this after all evictions gives every spill the same reuse opportunities, regardless of discovery order.
def xa_air_ra_pack_spill_slots(ivs, allow_gc_p, locs, ga, gf, gn, ra, rf, rn, sizes):
    if (ivs is None):
        return [locs, gn, rn, sizes]
    else:
        iv = head(ivs)
        vid = iv[0]
        rk = xa_air_ra_rep_kind(iv[1])
        s = iv[2]
        e = iv[3]
        if (al_truthy(allow_gc_p) and al_eq(rk, sym("val"))):
            a = xa_air_ra_alloc_slot(ga, gf, gn, s, e)
            return xa_air_ra_pack_spill_slots(tail(ivs), allow_gc_p, map_put(locs, vid, [sym("gc-slot"), head(a)]), nth(1, a), nth(2, a), nth(3, a), ra, rf, rn, sizes)
        else:
            a = xa_air_ra_alloc_slot(ra, rf, rn, s, e)
            slot = head(a)
            return xa_air_ra_pack_spill_slots(tail(ivs), allow_gc_p, map_put(locs, vid, [sym("raw-slot"), slot]), ga, gf, gn, nth(1, a), nth(2, a), nth(3, a), (map_put(sizes, slot, 16) if al_eq(rk, sym("simd")) else sizes))

# Build the final spill map only after register choices are fixed; keep the no-spill path allocation-free.
def xa_air_ra_lx_spill_homes(st, allow_gc_p):
    spills = st[2]
    locs = st[0]
    if (spills is None):
        return [locs, 0, 0, {}]
    else:
        return xa_air_ra_pack_spill_slots(xa_air_ra_sort(spills, sym("iv-start")), allow_gc_p, locs, None, None, 0, None, None, 0, {})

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
        sr = xa_air_ra_be_succs_loop(blk[5], src_pos, ord_pos, be_acc, hdr_m)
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
        return xa_air_ra_w_opnds(tail(opnds), delta, xa_air_ra_w_add(head(opnds)[1], delta, wm))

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
        __th_2 = xa_air_ra_w_opnds(mi[1], bw, __th_1)
        __th_3 = xa_air_ra_w_opnds(mi[2], bw, __th_2)
        return xa_air_ra_w_insts(minsts, al_wrap((i + 1)), n, bw, __th_3)

# Loop-depth weight of block `blk` at RPO index `pos`: 1 when cold, else 8 / 128 / 2048 at depth 0 / 1 / 2+.
def xa_air_ra_w_blk_bw(blk, pos, backedges):
    if al_truthy(blk[2]):
        return 1
    elif (backedges is None):
        return 8
    else:
        d = xa_air_ra_loop_depth(pos, backedges, 0)
        if al_num_eq(d, 0):
            return 8
        elif al_num_eq(d, 1):
            return 128
        else:
            return 2048

# Accumulates loop-depth-weighted spill costs for all vregs across `order`.
def xa_air_ra_w_blks(ord, blks, ord_pos, backedges, hdr_m, wm):
    if (ord is None):
        return wm
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        bw = xa_air_ra_w_blk_bw(blk, ord_pos.get(bid), backedges)
        params = blk[3]
        wm0 = (
            xa_air_ra_w_vids(params, al_wrap((2 * bw)), wm)
            if (pairp(params) and (bid in hdr_m))
            else xa_air_ra_w_vids(params, bw, wm)
        )
        minsts = blk[4]
        __th_1 = wm0
        __th_2 = xa_air_ra_w_insts(minsts, 0, al_len(minsts), bw, __th_1)
        __th_3 = xa_air_ra_w_ecs(blk[6], bw, __th_2)
        return xa_air_ra_w_blks(tail(ord), blks, ord_pos, backedges, hdr_m, __th_3)

# Dense twin of xa-air-ra-w-add on a unique vid-indexed weight vector, updated in place. A vid outside the vector
# names no vreg record (the length covers every vreg id), so it owns no interval and its weight is never read.
# local
# !unique: wm: !i64-vec, -> !i64-vec
def xa_air_ra_wv_add(vid, delta, wm: list[int]) -> list[int]:
    if (numberp(vid) and (vid >= 0) and (vid < al_len(wm))):
        return i64_vec_set(wm, vid, al_wrap((al_vec_ref(wm, vid) + delta)))
    else:
        return wm

# Dense twin of xa-air-ra-w-opnds (operand vids read in place, each added as xa-air-ra-wv-add does).
# local
# !unique: wm: !i64-vec, -> !i64-vec
def xa_air_ra_wv_opnds(opnds, delta, wm: list[int]) -> list[int]:
    if (opnds is None):
        return wm
    else:
        vid = head(opnds)[1]
        if (numberp(vid) and (vid >= 0) and (vid < al_len(wm))):
            return xa_air_ra_wv_opnds(tail(opnds), delta, i64_vec_set(wm, vid, al_wrap((al_vec_ref(wm, vid) + delta))))
        else:
            return xa_air_ra_wv_opnds(tail(opnds), delta, wm)

# Dense twin of xa-air-ra-w-vids.
# local
# !unique: wm: !i64-vec, -> !i64-vec
def xa_air_ra_wv_vids(vids, delta, wm: list[int]) -> list[int]:
    if (vids is None):
        return wm
    else:
        return xa_air_ra_wv_vids(tail(vids), delta, xa_air_ra_wv_add(head(vids), delta, wm))

# Dense twin of xa-air-ra-w-ec-pairs.
# local
# !unique: wm: !i64-vec, -> !i64-vec
def xa_air_ra_wv_ec_pairs(pairs, delta, wm: list[int]) -> list[int]:
    if (pairs is None):
        return wm
    else:
        p = head(pairs)
        return xa_air_ra_wv_ec_pairs(tail(pairs), delta, xa_air_ra_wv_add(head(p), delta, xa_air_ra_wv_add(tail(p), delta, wm)))

# Dense twin of xa-air-ra-w-ecs.
# local
# !unique: wm: !i64-vec, -> !i64-vec
def xa_air_ra_wv_ecs(ecs, delta, wm: list[int]) -> list[int]:
    if (ecs is None):
        return wm
    else:
        return xa_air_ra_wv_ecs(tail(ecs), delta, xa_air_ra_wv_ec_pairs(nth(1, head(ecs)), delta, wm))

# Dense twin of xa-air-ra-w-insts (uses and defs of each MIR instruction).
# local
# !unique: wm: !i64-vec, -> !i64-vec
def xa_air_ra_wv_insts(minsts, i, n, bw, wm: list[int]) -> list[int]:
    if (i >= n):
        return wm
    else:
        mi = al_vec_ref(minsts, i)
        return xa_air_ra_wv_insts(minsts, al_wrap((i + 1)), n, bw, xa_air_ra_wv_opnds(mi[2], bw, xa_air_ra_wv_opnds(mi[1], bw, wm)))

# Dense twin of xa-air-ra-w-blks: the same sums (accumulation order is irrelevant) without a map update per operand.
# local
# !unique: wm: !i64-vec, -> !i64-vec
def xa_air_ra_wv_blks(ord, blks, ord_pos, backedges, hdr_m, wm: list[int]) -> list[int]:
    if (ord is None):
        return wm
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        bw = xa_air_ra_w_blk_bw(blk, ord_pos.get(bid), backedges)
        params = blk[3]
        minsts = blk[4]
        return xa_air_ra_wv_blks(tail(ord), blks, ord_pos, backedges, hdr_m, xa_air_ra_wv_ecs(blk[6], bw, xa_air_ra_wv_insts(minsts, 0, al_len(minsts), bw, xa_air_ra_wv_vids(params, (al_wrap((2 * bw)) if (pairp(params) and (bid in hdr_m)) else bw), wm))))

# Dense weight-vector length (one past the largest vreg id), or -1 when an id is not a non-negative fixnum or the ids
# are too sparse to index densely (the map-based weights then apply).
def xa_air_ra_w_dense_len(vregs, i, n, hi):
    if (i >= n):
        if (hi > al_wrap((al_wrap((4 * n)) + 1024))):
            return -1
        else:
            return hi
    else:
        vid = (al_vec_ref(vregs, i))[0]
        if (numberp(vid) and (vid >= 0)):
            return xa_air_ra_w_dense_len(vregs, al_wrap((i + 1)), n, (al_wrap((vid + 1)) if (vid >= hi) else hi))
        else:
            return -1

# Computes per-vreg loop-depth-weighted spill costs for multi-block linear-scan eviction: a dense vid-indexed vector
# when the vreg ids of `vregs` allow it (the normal case), else a map.
def xa_air_ra_compute_weights(order, blks, vregs):
    ord_pos = xa_air_ra_ord_pos_loop(order, 0, {})
    ber = xa_air_ra_collect_backedges(order, blks, ord_pos, None, {})
    n = (xa_air_ra_w_dense_len(vregs, 0, al_len(vregs), 0) if vecp(vregs) else -1)
    if (n < 0):
        return xa_air_ra_w_blks(order, blks, ord_pos, head(ber), tail(ber), {})
    else:
        return xa_air_ra_wv_blks(order, blks, ord_pos, head(ber), tail(ber), ([0] * n))

# Reads the accumulated spill weight for `vid` from a dense weight vector or map, defaulting to 0 when no weight
# table is active.
def xa_air_ra_iv_weight(vid, weight_m):
    if (weight_m is None):
        return 0
    elif isinstance(weight_m, list):
        if (numberp(vid) and (vid >= 0) and (vid < al_len(weight_m))):
            return al_vec_ref(weight_m, vid)
        else:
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
        w = xa_air_ra_iv_weight(iv[0], weight_m)
        if (w <= 0):
            return 0
        else:
            s = iv[2]
            e = iv[3]
            span = (al_wrap((16 + al_wrap((e - s)))) if (e > s) else 16)
            return al_wrap((al_wrap((w * 1024)) // span))

# Binds `iv` to register index `i` (name `nm`) in `loc-map` and adds it, with its live ranges `rs`, to the register's
# occupants (expired ones dropped; an unreferenced interval occupies nothing).
def xa_air_ra_lx_assign(iv, rs, i, nm, st):
    s = iv[2]
    active = st[1]
    ar1 = (
        active
        if (s < 0)
        else map_put(active, i, cons(cons(iv[3], cons(rs, iv)), xa_air_ra_occ_live(al_vec_ref(active, i), s, None)))
    )
    return [map_put(st[0], iv[0], nm), ar1, st[2], st[3], (st[4] | al_wrap((1 << (i & 63))))]

# Density of the sole non-fixed conflict `ent` when spilling it is worthwhile, or -1 when
# `ent` is nil, 'many, fixed, or too valuable to evict.
def xa_air_ra_evict_one_w(ent, e, iv_w, weight_m):
    if ((not pairp(ent)) or (not (tail(tail(ent))[6] is None))):
        return -1
    else:
        oend = head(ent)
        ow = xa_air_ra_iv_density(tail(tail(ent)), weight_m)
        if (((oend > e) and (ow <= iv_w)) or (al_wrap((ow * 2)) < iv_w)):
            return ow
        else:
            return -1

# Spill-density eviction heuristic: among unclobbered candidate registers where the interval conflicts with exactly one
# non-fixed occupant worth evicting (xa-air-ra-evict-one-w), the lowest occupant density (farthest end on ties); -1
# when none qualifies.
def xa_air_ra_lx_find_evict(cands, active, rs, s, cm, e, iv_w, weight_m, best, best_w, best_end):
    if (cands is None):
        return best
    else:
        i = head(cands)
        ent = (
            xa_air_ra_lx_conflict(al_vec_ref(active, i), rs, s, None)
            if al_num_eq((cm & al_wrap((1 << (i & 63)))), 0)
            else None
        )
        ow = xa_air_ra_evict_one_w(ent, e, iv_w, weight_m)
        if ((ow >= 0) and
            ((best < 0) or (ow < best_w) or (al_num_eq(ow, best_w) and (head(ent) > best_end)))):
            return xa_air_ra_lx_find_evict(tail(cands), active, rs, s, cm, e, iv_w, weight_m, i, ow, head(ent))
        else:
            return xa_air_ra_lx_find_evict(tail(cands), active, rs, s, cm, e, iv_w, weight_m, best, best_w, best_end)

# Spill weights of a linear-scan state, computed on first use from its lazy `(vec 'lazy order blks vregs)` marker
# (most functions never evict, so they never pay for the weights); nil when the state carries no weights.
def xa_air_ra_lx_weights(st):
    w = st[3]
    if vecp(w):
        return xa_air_ra_compute_weights(w[1], w[2], (w[3] if (al_len(w) > 3) else None))
    else:
        return w

# The state with its weight slot holding the materialized spill weight map.
def xa_air_ra_lx_with_weights(st, wm):
    if al_eq(wm, st[3]):
        return st
    else:
        return map_put(st, 3, wm)

# Accessor for an interval's soft register preference (an entry parameter's incoming ABI register), or `nil`.
def xa_air_ra_iv_pref(iv):
    return iv[10]

# Representation of vreg vid (vregs are indexed by their dense IDs), or nil when the vector disagrees.
def xa_air_ra_vid_rep(vregs, vid):
    if (numberp(vid) and (vid >= 0) and (vid < al_len(vregs))):
        vr = al_vec_ref(vregs, vid)
        if al_num_eq(vr[0], vid):
            return vr[2]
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
        p = pref_m.get(iv[0])
        if (p is None):
            return xa_air_ra_add_prefs(tail(ivs), pref_m, left, cons(iv, acc))
        else:
            return xa_air_ra_add_prefs(tail(ivs), pref_m, al_wrap((left - 1)), cons(map_put(iv, 10, p), acc))

# Attaches entry-parameter preferences so parameters stay in their incoming registers when those are free.
def xa_air_ra_prefer_entry_params(ivs, mfn, target):
    blks = mfn[3]
    params = (blks[0][3] if (al_len(blks) > 0) else None)
    pref_m = (None if (params is None) else xa_air_ra_param_prefs(params, mfn[2], target, 0, 0, {}))
    if ((pref_m is None) or al_num_eq(al_len(pref_m), 0)):
        return ivs
    else:
        return xa_air_ra_add_prefs(ivs, pref_m, al_len(pref_m), None)

# Copy-coalescing register hint (index) for `iv`: among the registers of its edge-copy partners (the sources copied
# into this block parameter, then the parameters it is copied into) that `iv` fits in, the one held by the most
# partners (each partner sharing it turns one edge copy into a self-move; a source live only up to its block's end-1
# never meets the parameter's ranges); -1 when none qualifies.
def xa_air_ra_lx_partner(iv, cmask, active, rs, s, cm, loc_map, idx_m):
    ein = xa_air_ra_iv_ein(iv)
    eout = xa_air_ra_iv_eout(iv)
    if ((ein is None) and (eout is None)):
        return -1
    else:
        locs = (
            xa_air_ra_lx_partner_idxs(ein, loc_map, idx_m, None)
            if (eout is None)
            else xa_air_ra_lx_partner_idxs(eout, loc_map, idx_m, (None if (ein is None) else xa_air_ra_lx_partner_idxs(ein, loc_map, idx_m, None)))
        )
        if (locs is None):
            return -1
        else:
            eligible = xa_air_ra_bm_andnot(cmask, cm)
            if al_num_eq(eligible, 0):
                return -1
            elif (tail(locs) is None):
                i = head(locs)
                if ((not al_num_eq((eligible & al_wrap((1 << (i & 63)))), 0)) and
                    al_truthy(xa_air_ra_lx_fits_p(al_vec_ref(active, i), rs, s))):
                    return i
                else:
                    return -1
            else:
                counts = (
                    locs
                    if (nth(8, locs) is None)
                    else (lambda a: xa_air_ra_lx_partner_hist(locs, a))(([0] * al_len(active)))
                )
                return xa_air_ra_lx_partner_best(reverse(locs), counts, eligible, active, rs, s, -1, 0)

# Prepends the register indices of the partners `ps` held in registers to `acc`.
def xa_air_ra_lx_partner_idxs(ps, loc_map, idx_m, acc):
    if (ps is None):
        return acc
    else:
        l = loc_map.get(head(ps))
        i = (idx_m.get(l) if stringp(l) else None)
        return xa_air_ra_lx_partner_idxs(tail(ps), loc_map, idx_m, (acc if (i is None) else cons(i, acc)))

# Number of occurrences of register index `x` in a short partner list.
def xa_air_ra_lx_count_eq(x, xs, k):
    if (xs is None):
        return k
    elif al_num_eq(x, head(xs)):
        return xa_air_ra_lx_count_eq(x, tail(xs), al_wrap((k + 1)))
    else:
        return xa_air_ra_lx_count_eq(x, tail(xs), k)

# Count a large fan-in once in a dense register-indexed histogram. The vector is unique while building it.
# local
# !unique: counts: !i64-vec, -> !i64-vec
def xa_air_ra_lx_partner_hist(ps, counts: list[int]) -> list[int]:
    if (ps is None):
        return counts
    else:
        i = head(ps)
        n = al_vec_ref(counts, i)
        return xa_air_ra_lx_partner_hist(tail(ps), i64_vec_set(counts, i, al_wrap((n + 1))))

# Visit only the first occurrence of each eligible register. A strict count comparison preserves
# the original edge order as the tie breaker, including when some candidate registers do not fit.
def xa_air_ra_lx_partner_best(ps, all, eligible, active, rs, s, best, best_k):
    if ((ps is None) or al_num_eq(eligible, 0)):
        return best
    else:
        i = head(ps)
        bit = al_wrap((1 << (i & 63)))
        if al_num_eq((eligible & bit), 0):
            return xa_air_ra_lx_partner_best(tail(ps), all, eligible, active, rs, s, best, best_k)
        else:
            k = (xa_air_ra_lx_count_eq(i, all, 0) if pairp(all) else al_vec_ref(all, i))
            rest_mask = al_wrap((eligible - bit))
            if ((k > best_k) and al_truthy(xa_air_ra_lx_fits_p(al_vec_ref(active, i), rs, s))):
                return xa_air_ra_lx_partner_best(tail(ps), all, rest_mask, active, rs, s, i, k)
            else:
                return xa_air_ra_lx_partner_best(tail(ps), all, rest_mask, active, rs, s, best, best_k)

# Linear-scan context `(vec target clob-map allow-gc-p allow-raw-root-p names idx-map pools pool-masks csp-v pos-mask
# caller-mask softv)`: the register numbering of `target`, the clobber structure's call/default-safepoint vector, its
# explicit clobbers as position -> register mask (nil when none, or when `masks-p`: every record carries its clobber
# mask) and its soft fixed-operand uses by register index (nil when none).
def xa_air_ra_lx_context(target, clob_map, allow_gc_p, allow_raw_root_p, masks_p):
    names = xa_air_ra_tgt_reg_names(target)
    idx_m = xa_air_ra_tgt_reg_idx_map(target)
    exp_m = clob_map[2]
    soft_m = (clob_map[3] if (al_len(clob_map) > 3) else None)
    return [
        target,
        clob_map,
        allow_gc_p,
        allow_raw_root_p,
        names,
        idx_m,
        xa_air_ra_tgt_idx_pools_vec(target),
        xa_air_ra_tgt_pool_mask_vec(target),
        clob_map[1],
        (
            None
            if (al_truthy(masks_p) or al_num_eq(al_len(exp_m), 0))
            else xa_air_ra_lx_pos_masks(map_keys(exp_m), exp_m, idx_m, {})
        ),
        xa_air_ra_tgt_caller_mask(target),
        (
            None
            if ((soft_m is None) or al_num_eq(al_len(soft_m), 0))
            else xa_air_ra_lx_soft_vec(0, al_len(names), names, soft_m, None)
        )
    ]

# Adds the register bit of every numbered register in `regs` at each of its explicit clobber positions (`exp-m`:
# register -> ascending position vector) to the position -> register mask map `m`.
def xa_air_ra_lx_pos_masks(regs, exp_m, idx_m, m):
    if (regs is None):
        return m
    else:
        i = idx_m.get(head(regs))
        return xa_air_ra_lx_pos_masks(tail(regs), exp_m, idx_m, (
            m
            if (i is None)
            else xa_air_ra_lx_pos_masks_v(exp_m.get(head(regs)), 0, al_wrap((1 << (i & 63))), m)
        ))

# Adds register bit `bit` at every position of vector `v` from index `k`.
def xa_air_ra_lx_pos_masks_v(v, k, bit, m):
    if (k >= al_len(v)):
        return m
    else:
        p = al_vec_ref(v, k)
        c = m.get(p)
        return xa_air_ra_lx_pos_masks_v(v, al_wrap((k + 1)), bit, map_put(m, p, (bit if (c is None) else (c | bit))))

# Vector of the soft fixed-operand `(pos . vid)` lists by register index (registers `names[i..n)`).
def xa_air_ra_lx_soft_vec(i, n, names, soft_m, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_ra_lx_soft_vec(al_wrap((i + 1)), n, names, soft_m, cons(soft_m.get(al_vec_ref(names, i)), acc))

# Fixnum mask of the registers clobbered where `iv` is live across an instruction: its hole-aware crossed positions
# against the calls and default safepoints (every caller-saved register) and the explicit per-position clobbers; a
# span-only record (xp = `span`) falls back to the per-register span test.
def xa_air_ra_lx_clob_mask(iv, cx):
    xp = xa_air_ra_iv_xp(iv)
    if (al_len(iv) > 16):
        return iv[16]
    elif (xp is None):
        return 0
    elif al_eq(xp, sym("span")):
        return xa_air_ra_lx_span_mask(iv, cx[1], cx[4], 0, 0)
    else:
        return xa_air_ra_lx_xp_mask(xp, cx[8], cx[9], cx[10], 0)

# Clobber mask over ascending crossed positions `xp` (`csp-v`: call/default-safepoint positions clobbering the caller
# mask `caller`; `pos-mask`: explicit clobbers by position, or nil).
def xa_air_ra_lx_xp_mask(xp, csp_v, pos_mask, caller, acc):
    if (xp is None):
        return acc
    else:
        p = head(xp)
        a1 = ((acc | caller) if al_truthy(xa_air_ra_vec_has_p(csp_v, p)) else acc)
        pm = (None if (pos_mask is None) else pos_mask.get(p))
        return xa_air_ra_lx_xp_mask(tail(xp), csp_v, pos_mask, caller, (a1 if (pm is None) else (a1 | pm)))

# Span-only clobber mask: bit i is set when xa-air-ra-reg-clobbered-p holds for register `names[i]` over the span.
def xa_air_ra_lx_span_mask(iv, clob_map, names, i, acc):
    if (i >= al_len(names)):
        return acc
    else:
        return xa_air_ra_lx_span_mask(iv, clob_map, names, al_wrap((i + 1)), (
            (acc | al_wrap((1 << (i & 63))))
            if al_truthy(xa_air_ra_reg_clobbered_p(al_vec_ref(names, i), iv[2], iv[3], clob_map))
            else acc
        ))

# Candidate pool number of an interval (nil: spill), indexing the target's pool vectors: 0 val crossing, 1 val, 2/3
# raw crossing (without/with the root registers), 4/5 raw (without/with the root registers), 6 fp crossing, 7 fp,
# 8 simd; must-spill intervals and SIMD values crossing a call or safepoint get none. Raw values crossing a call or
# safepoint never use scratch or fp; `allow-raw-root-p` (no safepoints, no staging) unlocks the root registers.
def xa_air_ra_lx_cand_code(iv, allow_raw_root_p):
    if al_truthy(iv[9]):
        return None
    else:
        rk = xa_air_ra_rep_kind(iv[1])
        protected_p = al_or(iv[4], lambda: iv[5])
        if al_eq(rk, sym("val")):
            if al_truthy(protected_p):
                return 0
            else:
                return 1
        elif al_eq(rk, sym("raw-int")):
            if al_truthy(protected_p):
                if al_truthy(allow_raw_root_p):
                    return 3
                else:
                    return 2
            elif al_truthy(allow_raw_root_p):
                return 5
            else:
                return 4
        elif al_eq(rk, sym("fp")):
            if al_truthy(protected_p):
                return 6
            else:
                return 7
        elif al_eq(rk, sym("simd")):
            if al_truthy(protected_p):
                return None
            else:
                return 8
        else:
            return None

# Register index of name `r` when it is a candidate (mask `cmask`), else -1.
def xa_air_ra_lx_cand_idx(r, idx_m, cmask):
    if (r is None):
        return -1
    else:
        i = idx_m.get(r)
        if ((not (i is None)) and (not al_num_eq((cmask & al_wrap((1 << (i & 63)))), 0))):
            return i
        else:
            return -1

# Evicts for `iv` into register index `ev` (xa-air-ra-lx-evict-and-take), spilling `iv` when `ev` is -1 or the eviction
# is refused.
def xa_air_ra_lx_evict_or_spill(iv, rs, ev, cx, st):
    if (ev < 0):
        return xa_air_ra_ls_spill_iv(iv, st)
    else:
        r = xa_air_ra_lx_evict_and_take(iv, rs, ev, al_vec_ref(cx[4], ev), st)
        if (r is None):
            return xa_air_ra_ls_spill_iv(iv, st)
        else:
            return r

# Linear-scan allocation step honoring must-spill, fixed hints, tied coalescing, edge-copy partners, entry-parameter
# preferences, free registers and density eviction, in that order.
def xa_air_ra_ls_step(iv, cx, st):
    s = iv[2]
    code = xa_air_ra_lx_cand_code(iv, cx[3])
    cands = (None if (code is None) else al_vec_ref(cx[6], code))
    if (cands is None):
        return xa_air_ra_ls_spill_iv(iv, st)
    elif (s < 0):
        return xa_air_ra_lx_assign(iv, None, head(cands), al_vec_ref(cx[4], head(cands)), st)
    else:
        return xa_air_ra_lx_step_live(iv, s, cands, al_vec_ref(cx[7], code), cx, st)

# ls-step for a referenced interval with candidate index list `cands` (mask `cmask`): the fixed hint first.
def xa_air_ra_lx_step_live(iv, s, cands, cmask, cx, st):
    e = iv[3]
    rs = xa_air_ra_iv_ranges(iv)
    cm = xa_air_ra_lx_clob_mask(iv, cx)
    active = st[1]
    names = cx[4]
    fi = xa_air_ra_lx_cand_idx(iv[6], cx[5], cmask)
    if ((fi >= 0) and al_num_eq((cm & al_wrap((1 << (fi & 63)))), 0)):
        if al_truthy(xa_air_ra_lx_fits_p(al_vec_ref(active, fi), rs, s)):
            return xa_air_ra_lx_assign(iv, rs, fi, al_vec_ref(names, fi), st)
        else:
            alt = xa_air_ra_lx_pick_free(cands, active, rs, s, cm, cx[11], iv[0])
            if (alt >= 0):
                return xa_air_ra_lx_assign(iv, rs, alt, al_vec_ref(names, alt), st)
            else:
                wm = xa_air_ra_lx_weights(st)
                st1 = xa_air_ra_lx_with_weights(st, wm)
                iv_w = xa_air_ra_iv_density(iv, wm)
                fconf = xa_air_ra_lx_conflict(al_vec_ref(active, fi), rs, s, None)
                ev = (
                    fi
                    if (xa_air_ra_evict_one_w(fconf, e, iv_w, wm) >= 0)
                    else xa_air_ra_lx_find_evict(cands, active, rs, s, cm, e, iv_w, wm, -1, 0, -1)
                )
                return xa_air_ra_lx_evict_or_spill(iv, rs, ev, cx, st1)
    else:
        return xa_air_ra_lx_step_hints(iv, s, e, rs, cm, cands, cmask, cx, st)

# Hint tiers after the fixed hint: the tied source's register (a pure copy may also share it), then the secondary tie's
# (x86-64 commutative ops), then xa-air-ra-lx-step-rest.
def xa_air_ra_lx_step_hints(iv, s, e, rs, cm, cands, cmask, cx, st):
    active = st[1]
    loc_map = st[0]
    names = cx[4]
    idx_m = cx[5]
    tied = iv[7]
    tloc = (None if (tied is None) else loc_map.get(tied))
    ti = (xa_air_ra_lx_cand_idx(tloc, idx_m, cmask) if stringp(tloc) else -1)
    if ((ti >= 0) and
        al_num_eq((cm & al_wrap((1 << (ti & 63)))), 0) and
        al_truthy((
            lambda tocc:
                al_or(xa_air_ra_lx_fits_p(tocc, rs, s), lambda: xa_air_ra_lx_copy_fits_p(tocc, iv, rs, s))
        )(al_vec_ref(active, ti)))):
        return xa_air_ra_lx_assign(iv, rs, ti, al_vec_ref(names, ti), st)
    else:
        t2 = xa_air_ra_iv_tied2(iv)
        t2loc = (None if (t2 is None) else loc_map.get(t2))
        t2i = (xa_air_ra_lx_cand_idx(t2loc, idx_m, cmask) if stringp(t2loc) else -1)
        if ((t2i >= 0) and
            al_num_eq((cm & al_wrap((1 << (t2i & 63)))), 0) and
            al_truthy(xa_air_ra_lx_fits_p(al_vec_ref(active, t2i), rs, s))):
            return xa_air_ra_lx_assign(iv, rs, t2i, al_vec_ref(names, t2i), st)
        else:
            return xa_air_ra_lx_step_rest(iv, s, e, rs, cm, cands, cmask, cx, st)

# Hint tiers after the ties: an edge-copy partner's register, the entry-parameter preference, then a free candidate,
# else density eviction or a spill.
def xa_air_ra_lx_step_rest(iv, s, e, rs, cm, cands, cmask, cx, st):
    active = st[1]
    names = cx[4]
    idx_m = cx[5]
    pp = xa_air_ra_lx_partner(iv, cmask, active, rs, s, cm, st[0], idx_m)
    if (pp >= 0):
        return xa_air_ra_lx_assign(iv, rs, pp, al_vec_ref(names, pp), st)
    else:
        pf = xa_air_ra_lx_cand_idx(iv[10], idx_m, cmask)
        if ((pf >= 0) and
            al_num_eq((cm & al_wrap((1 << (pf & 63)))), 0) and
            al_truthy(xa_air_ra_lx_fits_p(al_vec_ref(active, pf), rs, s))):
            return xa_air_ra_lx_assign(iv, rs, pf, al_vec_ref(names, pf), st)
        else:
            r = xa_air_ra_lx_pick_free(cands, active, rs, s, cm, cx[11], iv[0])
            if (r >= 0):
                return xa_air_ra_lx_assign(iv, rs, r, al_vec_ref(names, r), st)
            else:
                wm = xa_air_ra_lx_weights(st)
                st1 = xa_air_ra_lx_with_weights(st, wm)
                iv_w = xa_air_ra_iv_density(iv, wm)
                ev = xa_air_ra_lx_find_evict(cands, active, rs, s, cm, e, iv_w, wm, -1, 0, -1)
                return xa_air_ra_lx_evict_or_spill(iv, rs, ev, cx, st1)

# Drives the linear-scan allocator across all intervals sorted by start position.
def xa_air_ra_ls_loop(sorted_ivs, cx, st):
    if (sorted_ivs is None):
        return st
    else:
        return xa_air_ra_ls_loop(tail(sorted_ivs), cx, xa_air_ra_ls_step(head(sorted_ivs), cx, st))

# Initial linear-scan state for `target` (one empty occupancy list per numbered register) with weight slot `wst`.
def xa_air_ra_lx_init_st(target, wst):
    return [
        {},
        xa_air_list_to_vec(xa_air_ra_lx_nils(al_len(xa_air_ra_tgt_reg_names(target)), None)),
        None,
        wst,
        0
    ]

# A list of `n` nils.
def xa_air_ra_lx_nils(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_air_ra_lx_nils(al_wrap((n - 1)), cons(None, acc))

# Collects the set of all physical registers actually assigned to at least one vreg.
def xa_air_ra_collect_used_regs_map(vregs: list[Any], i: int, n: int, loc_map: dict[Any, Any], used_m: XaAirRaStrSet) -> XaAirRaStrSet:
    if (i >= n):
        return used_m
    else:
        vid = (al_vec_ref(vregs, i))[0]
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
        vid = (al_vec_ref(vregs, i))[0]
        loc = loc_map.get(vid)
        nloc = (
            [sym("gc-slot"), al_wrap((k + nth(1, loc)))]
            if ((k > 0) and al_truthy(xa_air_ra_gc_slot_p(loc)))
            else loc
        )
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
        vid = u[1]
        con = u[2]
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
        dvid = d[1]
        con = d[2]
        dpos = (ipos if al_eq(con, sym("early")) else al_wrap((ipos + 1)))
        dloc = loc_map.get(dvid)
        in_fl_post = xa_air_ra_in_flag_post_sorted_p(dpos, fr_cur)
        acc1 = (
            (
                lambda uidx:
                    (
                        (
                            lambda uvid:
                                (
                                    lambda uloc:
                                        (
                                            acc
                                            if al_equal(dloc, uloc)
                                            else cons([ipos, dvid, sym("tied-copy"), dloc, uloc, in_fl_pre, sym("mov-noflags")], acc)
                                        )
                                )(loc_map.get(uvid))
                        )((nth(uidx, uses))[1])
                        if (numberp(uidx) and (uidx >= 0) and (uidx < xa_list_len(uses)))
                        else acc
                    )
            )(nth(1, con))
            if (pairp(con) and al_eq(head(con), sym("tied")) and pairp(tail(con)))
            else acc
        )
        acc2 = ((
            lambda preg:
                (
                    acc1
                    if al_equal(dloc, preg)
                    else cons([dpos, dvid, sym("fixup-out"), dloc, preg, in_fl_post, sym("mov-noflags")], acc1)
                )
        )(nth(1, con)) if (pairp(con) and al_eq(head(con), sym("fixed"))) else (cons([dpos, dvid, sym("spill"), dloc, sym("scratch-tmp"), in_fl_post, sym("mov-noflags")], acc1) if al_truthy(xa_air_ra_any_slot_p(dloc)) else acc1))
        return xa_air_ra_lower_defs(tail(defs), uses, ipos, loc_map, fr_cur, in_fl_pre, acc2)

# Walks one block's instructions in order to lower use and def operand constraints while tracking flag liveness.
def xa_air_ra_lower_insts(minsts, i, n, bstart, loc_map, fr_cur, acc):
    if (i >= n):
        return cons(acc, fr_cur)
    else:
        ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))))
        fr_cur1 = xa_air_ra_advance_fr(ipos, fr_cur)
        mi = al_vec_ref(minsts, i)
        uses = mi[1]
        defs = mi[2]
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
        minsts = blk[4]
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
# - live-locs: ONLY locations of vregs truly live ACROSS ae-pos (inside one of their live ranges) (NEVER res-vids!)
# - scrub-locs: locations of ALL val vregs born in closing-rid (regardless of linear position!)
#               not live across ae-pos.
def xa_air_ra_live_across_ae_locs(ivs, ae_pos, loc_map, acc_m):
    if (ivs is None):
        return acc_m
    else:
        iv = head(ivs)
        vid = iv[0]
        rk = xa_air_ra_rep_kind(iv[1])
        s = iv[2]
        live_p = (
            (xa_air_ra_ranges_across_p(xa_air_ra_iv_ranges(iv), ae_pos) if (s < ae_pos) else None)
            if (s >= 0)
            else None
        )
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
        vid = iv[0]
        rk = xa_air_ra_rep_kind(iv[1])
        ab_rid = iv[8]
        matches_region = (
            al_bool((not (ab_rid is None))) and
            (al_bool((closing_rid is None)) or al_bool(al_num_eq(ab_rid, closing_rid)))
        )
        if (al_truthy(matches_region) and
            al_eq(rk, sym("val")) and
            (not al_truthy(xa_air_ra_in_list_p(vid, res_vids)))):
            loc = loc_map.get(vid)
            if (loc is None):
                return xa_air_ra_scrub_locs_for_ae(tail(ivs), closing_rid, res_vids, live_locs, loc_map, target, seen, acc)
            else:
                scrubbable = al_or(
                    xa_air_ra_gc_slot_p(loc),
                    lambda: (xa_air_ra_tgt_is_root_p(target, loc) if stringp(loc) else None)
                )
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

# Returns the suffix of `ord` whose first block's linear span `[lo, hi)` contains `pos` (nil when none does).
# Arena exits are visited in ascending position order, so each lookup resumes from the previous suffix (O(B + E)).
def xa_air_ra_find_pos_blk_rest(ord, blk_spans, pos):
    if (ord is None):
        return None
    else:
        sp = blk_spans.get(head(ord))
        if ((not (sp is None)) and (pos >= head(sp)) and (pos < tail(sp))):
            return ord
        else:
            return xa_air_ra_find_pos_blk_rest(tail(ord), blk_spans, pos)

# Moves the pending arena-exit candidates read by `opnds` from `pend` into `live`; returns `(vec pend live)`.
def xa_air_ra_ae_mark_uses(opnds, pend, live):
    if (opnds is None):
        return [pend, live]
    else:
        v = head(opnds)[1]
        if (v in pend):
            return xa_air_ra_ae_mark_uses(tail(opnds), map_del(pend, v), map_put(live, v, True))
        else:
            return xa_air_ra_ae_mark_uses(tail(opnds), pend, live)

# Drops the pending candidates redefined by `opnds` (block params or defs): they are dead on this path.
def xa_air_ra_ae_kill_vids(vids, pend):
    if (vids is None):
        return pend
    elif (head(vids) in pend):
        return xa_air_ra_ae_kill_vids(tail(vids), map_del(pend, head(vids)))
    else:
        return xa_air_ra_ae_kill_vids(tail(vids), pend)

# Scans `minsts[i..n-1]` once for every pending candidate (uses before defs, like the exact checker), stopping early
# when nothing is pending; returns `(vec pend live steps)`.
def xa_air_ra_ae_mscan(minsts, i, n, pend, live, steps):
    if ((i >= n) or al_num_eq(al_len(pend), 0)):
        return [pend, live, steps]
    else:
        mi = al_vec_ref(minsts, i)
        ul = xa_air_ra_ae_mark_uses(mi[1], pend, live)
        p1 = xa_air_ra_ae_kill_vids(xa_air_ra_liv_opnds_vids(mi[2], None), ul[0])
        return xa_air_ra_ae_mscan(minsts, al_wrap((i + 1)), n, p1, ul[1], al_wrap((steps + 1)))

# Moves pending candidates read as sources by the outgoing edge-copy pairs `pairs` into `live`; returns `(vec pend live)`.
def xa_air_ra_ae_mark_ec_pairs(pairs, pend, live):
    if (pairs is None):
        return [pend, live]
    else:
        v = tail(head(pairs))
        if (v in pend):
            return xa_air_ra_ae_mark_ec_pairs(tail(pairs), map_del(pend, v), map_put(live, v, True))
        else:
            return xa_air_ra_ae_mark_ec_pairs(tail(pairs), pend, live)

# Applies every outgoing edge-copy list of a block (they read at block end) to the pending set; returns `(vec pend live)`.
def xa_air_ra_ae_mark_ecs(ecs, pend, live):
    if (ecs is None):
        return [pend, live]
    else:
        r = xa_air_ra_ae_mark_ec_pairs(nth(1, head(ecs)), pend, live)
        return xa_air_ra_ae_mark_ecs(tail(ecs), r[0], r[1])

# Pushes `(succ . pend)` worklist entries for every successor of a block that still has pending candidates.
def xa_air_ra_ae_push_succs(succs, pend, wl):
    if (succs is None):
        return wl
    else:
        return xa_air_ra_ae_push_succs(tail(succs), pend, cons(cons(head(succs), pend), wl))

# Returns the keys `ks` of a pending set that were not yet propagated through a block entry (`seen-b` may be nil).
def xa_air_ra_ae_unseen(ks, seen_b, acc):
    if (ks is None):
        return acc
    elif ((not (seen_b is None)) and (head(ks) in seen_b)):
        return xa_air_ra_ae_unseen(tail(ks), seen_b, acc)
    else:
        return xa_air_ra_ae_unseen(tail(ks), seen_b, map_put(acc, head(ks), True))

# Adds the keys `ks` to the per-block seen set `seen-b` (nil when empty).
def xa_air_ra_ae_seen_add(ks, seen_b):
    if (ks is None):
        return seen_b
    else:
        return xa_air_ra_ae_seen_add(tail(ks), map_put(({} if (seen_b is None) else seen_b), head(ks), True))

# Forward worklist of one arena exit's liveness pass: each `(bid . pend)` entry only propagates candidates not yet seen
# at that block entry, so every (block, candidate) pair is scanned at most once. Returns `(vec live steps)`, or nil once
# `steps` exceeds `budget` (the caller then falls back to the linear-span check).
def xa_air_ra_ae_pass_loop(blks, wl, seen, live, ncand, steps, budget):
    if ((wl is None) or (al_len(live) >= ncand)):
        return [live, steps]
    elif (steps > budget):
        return None
    else:
        ent = head(wl)
        b = head(ent)
        seen_b = seen.get(b)
        new = xa_air_ra_ae_unseen(map_keys(tail(ent)), seen_b, {})
        if al_num_eq(al_len(new), 0):
            return xa_air_ra_ae_pass_loop(blks, tail(wl), seen, live, ncand, al_wrap((steps + 1)), budget)
        else:
            blk = al_vec_ref(blks, b)
            seen1 = map_put(seen, b, xa_air_ra_ae_seen_add(map_keys(new), seen_b))
            p0 = xa_air_ra_ae_kill_vids(blk[3], new)
            minsts = blk[4]
            sc = xa_air_ra_ae_mscan(minsts, 0, al_len(minsts), p0, live, al_wrap((steps + 1)))
            ec = xa_air_ra_ae_mark_ecs(blk[6], sc[0], sc[1])
            pend = ec[0]
            return xa_air_ra_ae_pass_loop(blks, (tail(wl) if al_num_eq(al_len(pend), 0) else xa_air_ra_ae_push_succs(blk[5], pend, tail(wl))), seen1, ec[1], ncand, sc[2], budget)

# Steps the active catch stack through `minsts[i..lim-1]` (before an arena exit) and returns `(cstk . ce-rem)`.
def xa_air_ra_ae_post_cstk_pre(minsts, i, lim, cstk, ce_rem):
    if (i >= lim):
        return cons(cstk, ce_rem)
    else:
        fl = xa_air_ra_minst_flags(al_vec_ref(minsts, i))
        ce_hit = (pairp(ce_rem) and al_bool(al_num_eq(head(head(ce_rem)), i)))
        ce_next = (tail(ce_rem) if al_truthy(ce_hit) else ce_rem)
        cstk1 = (cons(tail(head(ce_rem)), cstk) if al_truthy(ce_hit) else ((tail(cstk) if pairp(cstk) else None) if (not al_num_eq((fl & 128), 0)) else cstk))
        return xa_air_ra_ae_post_cstk_pre(minsts, al_wrap((i + 1)), lim, cstk1, ce_next)

# Collects abnormal handler targets reachable from `minsts[i..n-1]` (strictly after an arena exit).
def xa_air_ra_ae_post_abn_suf(minsts, i, n, cstk, ce_rem, abn_acc):
    if (i >= n):
        return abn_acc
    else:
        mi = al_vec_ref(minsts, i)
        fl = xa_air_ra_minst_flags(mi)
        ce_hit = (pairp(ce_rem) and al_bool(al_num_eq(head(head(ce_rem)), i)))
        ce_next = (tail(ce_rem) if al_truthy(ce_hit) else ce_rem)
        if al_truthy(ce_hit):
            hid = tail(head(ce_rem))
            return xa_air_ra_ae_post_abn_suf(minsts, al_wrap((i + 1)), n, cons(hid, cstk), ce_next, cons(hid, abn_acc))
        elif (not al_num_eq((fl & 128), 0)):
            return xa_air_ra_ae_post_abn_suf(minsts, al_wrap((i + 1)), n, (tail(cstk) if pairp(cstk) else None), ce_next, abn_acc)
        elif (pairp(cstk) and ((not al_num_eq((fl & 2), 0)) or al_equal(mi[0], "h.catch-ret"))):
            return xa_air_ra_ae_post_abn_suf(minsts, al_wrap((i + 1)), n, cstk, ce_next, xa_append_fast(cstk, abn_acc))
        else:
            return xa_air_ra_ae_post_abn_suf(minsts, al_wrap((i + 1)), n, cstk, ce_next, abn_acc)

# Exact successor list reachable strictly after instruction index `i0 - 1` (`h.arena.exit`) in a block carrying
# abnormal catch edges: all normal successors plus handlers active at calls or catches in `minsts[i0..n-1]`.
def xa_air_ra_ae_post_succs(blk, in_cstk, i0):
    minsts = xa_air_ra_mblk_minsts(blk)
    n = al_len(minsts)
    i_lim = (0 if (i0 < 0) else (n if (i0 > n) else i0))
    pre = xa_air_ra_ae_post_cstk_pre(minsts, 0, i_lim, in_cstk, xa_air_ra_mblk_catch_enters(blk))
    abn = xa_air_ra_ae_post_abn_suf(minsts, i_lim, n, head(pre), tail(pre), None)
    ns = xa_air_ra_mblk_norm_succs(blk)
    if (abn is None):
        return ns
    else:
        return xa_air_ra_iset_union(ns, xa_air_ra_iset_from_list(abn))

# Adds every vreg in `vids` not in `excl` to live map `m`.
def xa_air_ra_ae_add_live_vids(vids, excl, m):
    if (vids is None):
        return m
    elif (head(vids) in excl):
        return xa_air_ra_ae_add_live_vids(tail(vids), excl, m)
    else:
        return xa_air_ra_ae_add_live_vids(tail(vids), excl, map_put(m, head(vids), True))

# Adds edge-copy source vregs from `pairs` into live map `m`.
def xa_air_ra_ae_add_ec_pairs(pairs, m):
    if (pairs is None):
        return m
    else:
        return xa_air_ra_ae_add_ec_pairs(tail(pairs), map_put(m, tail(head(pairs)), True))

# Adds outgoing edge-copy sources for edges targeting any block in `ps-m` into live map `m`.
def xa_air_ra_ae_add_ecs(ecs, ps_m, m):
    if (ecs is None):
        return m
    else:
        e = head(ecs)
        return xa_air_ra_ae_add_ecs(tail(ecs), ps_m, (xa_air_ra_ae_add_ec_pairs(nth(1, e), m) if (nth(0, e) in ps_m) else m))

# Builds the exact live-out map for successors `succs` (excluding each successor's formal block parameters).
def xa_air_ra_ae_succs_live_out(succs, blks, nblks, live_in, m):
    if (succs is None):
        return m
    else:
        s = head(succs)
        if ((s >= 0) and (s < nblks) and (s < al_len(live_in))):
            lin = al_vec_ref(live_in, s)
            pm = xa_air_ra_wl_set_loop((al_vec_ref(blks, s))[3], {})
            return xa_air_ra_ae_succs_live_out(tail(succs), blks, nblks, live_in, xa_air_ra_ae_add_live_vids(lin, pm, m))
        else:
            return xa_air_ra_ae_succs_live_out(tail(succs), blks, nblks, live_in, m)

# Backward live-set scan over `minsts[i..stop]` (from block end down to `stop = i_ae + 1`).
def xa_air_ra_ae_bwd_scan(minsts, i, stop, live):
    if (i < stop):
        return live
    else:
        mi = al_vec_ref(minsts, i)
        __th_1 = live
        __th_2 = xa_air_ra_chk_live_kill(mi[2], __th_1)
        __th_3 = xa_air_ra_chk_live_gen(mi[1], __th_2)
        return xa_air_ra_ae_bwd_scan(minsts, al_wrap((i - 1)), stop, __th_3)

# Exact locations of `val` vregs truly live across `h.arena.exit` at index `i-ae` in a block carrying abnormal catch
# edges, excluding handlers that are no longer reachable from the block suffix `minsts[i-ae+1..n-1]`.
def xa_air_ra_ae_exact_live_locs(blks, bid, i_ae, live_in, cstk_in, loc_map, vrep_m):
    blk = al_vec_ref(blks, bid)
    minsts = blk[4]
    n = al_len(minsts)
    i0 = al_wrap((i_ae + 1))
    ps = xa_air_ra_ae_post_succs(blk, cstk_in.get(bid), i0)
    ps_m = xa_air_ra_wl_set_loop(ps, {})
    lo0 = xa_air_ra_ae_succs_live_out(ps, blks, al_len(blks), live_in, {})
    lo1 = xa_air_ra_ae_add_ecs(blk[6], ps_m, lo0)
    live_after = xa_air_ra_ae_bwd_scan(minsts, al_wrap((n - 1)), i0, lo1)
    dset = (
        xa_air_ra_chk_live_gen((al_vec_ref(minsts, i_ae))[2], {})
        if ((i_ae >= 0) and (i_ae < n))
        else {}
    )
    return xa_air_ra_chk_ae_live_locs(map_keys(live_after), dset, loc_map, vrep_m, {})

# True when any `h.arena.exit` in `ae-list` resides in a block carrying abnormal catch edges (slot 9 present).
def xa_air_ra_ae_any_abn_p(ae_list, blks, ord_rem, blk_spans):
    if (ae_list is None):
        return None
    else:
        ord1 = xa_air_ra_find_pos_blk_rest(ord_rem, blk_spans, nth(0, head(ae_list)))
        if (ord1 is None):
            return xa_air_ra_ae_any_abn_p(tail(ae_list), blks, ord_rem, blk_spans)
        elif al_truthy(xa_air_ra_mblk_has_norm_succs_p(al_vec_ref(blks, head(ord1)))):
            return True
        else:
            return xa_air_ra_ae_any_abn_p(tail(ae_list), blks, ord1, blk_spans)

# Builds the full-allocator scrub plan when at least one `h.arena.exit` shares a block with abnormal catch edges,
# using exact post-exit suffix liveness there so dead arena-born roots are scrubbed after an earlier `h.catch.exit`.
def xa_air_ra_build_scrub_plan_abn(ae_list, blks, ord_rem, blk_spans, ivs, loc_map, target, live_in, cstk_in, vrep_m, acc):
    if (ae_list is None):
        return reverse(acc)
    else:
        ae = head(ae_list)
        ae_pos = nth(0, ae)
        res_vids = nth(1, ae)
        closing_rid = nth(2, ae)
        ord1 = xa_air_ra_find_pos_blk_rest(ord_rem, blk_spans, ae_pos)
        ae_bid = (None if (ord1 is None) else head(ord1))
        live_locs = (
            xa_air_ra_ae_exact_live_locs(blks, ae_bid, al_wrap((al_wrap((al_wrap((ae_pos - head(blk_spans.get(ae_bid)))) // 2)) - 1)), live_in, cstk_in, loc_map, vrep_m)
            if ((not (ae_bid is None)) and
                al_truthy(xa_air_ra_mblk_has_norm_succs_p(al_vec_ref(blks, ae_bid))))
            else xa_air_ra_live_across_ae_locs(ivs, ae_pos, loc_map, {})
        )
        scrub_locs = xa_air_ra_scrub_locs_for_ae(ivs, closing_rid, res_vids, live_locs, loc_map, target, {}, None)
        return xa_air_ra_build_scrub_plan_abn(tail(ae_list), blks, (ord_rem if (ord1 is None) else ord1), blk_spans, ivs, loc_map, target, live_in, cstk_in, vrep_m, cons([ae_pos, scrub_locs], acc))

# One exact forward liveness pass for ALL candidates `cands` (vid -> t) of the arena exit at `ae-pos` in block `ae-bid`:
# scans the rest of the exit block from the instruction after the exit, then the reachable CFG (filtering abnormal
# catch edges that are no longer reachable from the block suffix). Returns `(vec live steps)`, or nil on budget exhaust.
def xa_air_ra_ae_live_pass(blks, ae_bid, ae_bs, ae_pos, cands, cstk_in, steps, budget):
    blk = al_vec_ref(blks, ae_bid)
    minsts = blk[4]
    n = al_len(minsts)
    i0 = al_wrap((al_wrap((ae_pos - ae_bs)) // 2))
    sc = xa_air_ra_ae_mscan(minsts, (0 if (i0 < 0) else i0), n, cands, {}, al_wrap((steps + 1)))
    ec = xa_air_ra_ae_mark_ecs(blk[6], sc[0], sc[1])
    pend = ec[0]
    if al_num_eq(al_len(pend), 0):
        return [ec[1], sc[2]]
    else:
        ps = (
            xa_air_ra_ae_post_succs(blk, cstk_in.get(ae_bid), i0)
            if al_truthy(xa_air_ra_mblk_has_norm_succs_p(blk))
            else blk[5]
        )
        if (ps is None):
            return [ec[1], sc[2]]
        else:
            return xa_air_ra_ae_pass_loop(blks, xa_air_ra_ae_push_succs(ps, pend, None), {}, ec[1], al_len(cands), sc[2], budget)

# Collects the `val` vregs whose linear span crosses `ae-pos` as `(vec cands vid->loc)` liveness candidates.
def xa_air_ra_ae_span_cands(ivs, ae_pos, loc_map, cands, locs):
    if (ivs is None):
        return [cands, locs]
    else:
        iv = head(ivs)
        vid = iv[0]
        s = iv[2]
        loc = loc_map.get(vid)
        if ((s >= 0) and
            (s < ae_pos) and
            al_eq(xa_air_ra_rep_kind(iv[1]), sym("val")) and
            (not (loc is None)) and
            al_truthy(xa_air_ra_ranges_across_p(xa_air_ra_iv_ranges(iv), ae_pos))):
            return xa_air_ra_ae_span_cands(tail(ivs), ae_pos, loc_map, map_put(cands, vid, True), map_put(locs, vid, loc))
        else:
            return xa_air_ra_ae_span_cands(tail(ivs), ae_pos, loc_map, cands, locs)

# Maps the live candidate vids `ks` to the set of their locations.
def xa_air_ra_ae_live_locs(ks, locs, acc):
    if (ks is None):
        return acc
    else:
        return xa_air_ra_ae_live_locs(tail(ks), locs, map_put(acc, locs.get(head(ks)), True))

# Total MIR instruction count of `blks[i..n-1]`, sizing the fast scrub-plan step budget.
def xa_air_ra_ae_count_insts(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_ra_ae_count_insts(blks, al_wrap((i + 1)), n, al_wrap((acc + al_wrap((1 + al_len((al_vec_ref(blks, i))[4]))))))

# Builds the `(ae-pos scrub-locs)` scrub plan for the fast allocator with exact forward liveness and catch-stack-aware
# abnormal edge filtering (`cstk-in`), sharing one O(N) step budget across all exits.
def xa_air_ra_build_scrub_plan_fast_cs(ae_list, blks, ord_rem, blk_spans, ivs, loc_map, target, cstk_in, steps, budget, acc):
    if (ae_list is None):
        return reverse(acc)
    else:
        ae = head(ae_list)
        ae_pos = nth(0, ae)
        res_vids = nth(1, ae)
        closing_rid = nth(2, ae)
        ord1 = xa_air_ra_find_pos_blk_rest(ord_rem, blk_spans, ae_pos)
        ae_bid = (None if (ord1 is None) else head(ord1))
        cl = xa_air_ra_ae_span_cands(ivs, ae_pos, loc_map, {}, {})
        cands = cl[0]
        pass_ = (
            None
            if ((ae_bid is None) or (steps > budget) or al_num_eq(al_len(cands), 0))
            else xa_air_ra_ae_live_pass(blks, ae_bid, head(blk_spans.get(ae_bid)), ae_pos, cands, cstk_in, steps, budget)
        )
        live_locs = (xa_air_ra_ae_live_locs(map_keys(pass_[0]), cl[1], {}) if (not (pass_ is None)) else ({} if al_num_eq(al_len(cands), 0) else xa_air_ra_live_across_ae_locs(ivs, ae_pos, loc_map, {})))
        steps1 = (pass_[1] if (not (pass_ is None)) else (steps if ((ae_bid is None) or al_num_eq(al_len(cands), 0)) else al_wrap((budget + 1))))
        scrub_locs = xa_air_ra_scrub_locs_for_ae(ivs, closing_rid, res_vids, live_locs, loc_map, target, {}, None)
        return xa_air_ra_build_scrub_plan_fast_cs(tail(ae_list), blks, (ord_rem if (ord1 is None) else ord1), blk_spans, ivs, loc_map, target, cstk_in, steps1, budget, cons([ae_pos, scrub_locs], acc))

# Builds the `(ae-pos scrub-locs)` scrub plan for the fast allocator with one exact forward liveness pass per arena exit,
# so cold/catch siblings laid out after an exit never suppress its scrubs. All passes share one step budget linear in the
# function size (keeping the fallback allocator strictly O(N)); exits left once it runs out use the linear-span check.
def xa_air_ra_build_scrub_plan_fast(ae_list, blks, ord_rem, blk_spans, ivs, loc_map, target, steps, budget, acc):
    return xa_air_ra_build_scrub_plan_fast_cs(ae_list, blks, ord_rem, blk_spans, ivs, loc_map, target, {}, steps, budget, acc)

# Resolve edge-copies on all blocks using loc-map, tagging SIMD slots for class-safe cycle breaking
# Re-tags raw stack slots belonging to `simd` vregs as `simd-slot` so parallel-copy resolution uses 16-byte temps.
def xa_air_ra_parcopy_tag_loc(vid, loc, vrep_m):
    if (al_truthy(xa_air_ra_raw_slot_p(loc)) and (not (vrep_m is None))):
        rep = xa_air_ra_vrep_get(vrep_m, vid)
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
            return xa_air_ra_map_ec_pairs(tail(pairs), loc_map, vrep_m, cons(
                cons(xa_air_ra_parcopy_tag_loc(dvid, dloc, vrep_m), xa_air_ra_parcopy_tag_loc(svid, sloc, vrep_m)),
                acc
            ))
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
        acc1 = xa_air_ra_resolve_blk_ecs(blk[6], bid, loc_map, vrep_m, tmp_reg, acc)
        return xa_air_ra_resolve_all_parcopies(tail(ord), blks, loc_map, vrep_m, tmp_reg, acc1)

# Shifts every `gc-slot` index in `loc-map` up by `k` to make room for saved-root GC slots.
def xa_air_ra_offset_gc_loc_only(vregs, i, n, k, loc_map):
    if (i >= n):
        return loc_map
    else:
        vid = (al_vec_ref(vregs, i))[0]
        loc = loc_map.get(vid)
        if al_truthy(xa_air_ra_gc_slot_p(loc)):
            return xa_air_ra_offset_gc_loc_only(vregs, al_wrap((i + 1)), n, k, map_put(loc_map, vid, [sym("gc-slot"), al_wrap((k + nth(1, loc)))]))
        else:
            return xa_air_ra_offset_gc_loc_only(vregs, al_wrap((i + 1)), n, k, loc_map)

# Builds a sparse vreg-ID map containing only `"simd"` entries for fast edge-copy slot tagging.
def xa_air_ra_build_simd_vrep_map(vregs, i, n, m):
    if (i >= n):
        return m
    else:
        vr = al_vec_ref(vregs, i)
        rep = vr[2]
        if al_equal(rep, "simd"):
            return xa_air_ra_build_simd_vrep_map(vregs, al_wrap((i + 1)), n, map_put(m, vr[0], rep))
        else:
            return xa_air_ra_build_simd_vrep_map(vregs, al_wrap((i + 1)), n, m)

# Returns true if any block in `ord` carries parallel edge copies requiring resolution.
def xa_air_ra_has_any_ecs_p(ord, blks):
    if (ord is None):
        return None
    elif (not ((al_vec_ref(blks, head(ord)))[6] is None)):
        return True
    else:
        return xa_air_ra_has_any_ecs_p(tail(ord), blks)

# Indexes each vreg ID to its normalized rep string for SIMD slot tagging during edge-copy resolution.
def xa_air_ra_build_vrep_map(vregs, i, n, m):
    if (i >= n):
        return m
    else:
        vr = al_vec_ref(vregs, i)
        return xa_air_ra_build_vrep_map(vregs, al_wrap((i + 1)), n, map_put(m, vr[0], vr[2]))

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

# Adds save entry `ent` under every cold-safepoint position of `ps` (`csp-m`: the cold-safepoint position set, or nil
# when every position of `ps` is known to be one).
def xa_air_ra_save_add(ps, csp_m, ent, m):
    if (ps is None):
        return m
    elif ((csp_m is None) or (head(ps) in csp_m)):
        return xa_air_ra_save_add(tail(ps), csp_m, ent, map_put(m, head(ps), cons(ent, m.get(head(ps)))))
    else:
        return xa_air_ra_save_add(tail(ps), csp_m, ent, m)

# Groups the intervals held in caller-saved registers (scratch or FP class) by the cold-safepoint positions they are
# live across (hole-aware crossed positions, else the linear span, kept only inside a live range so a register shared
# through lifetime holes is saved for the one vreg it holds there): `pos -> ((vid loc rk) ...)`. Span and compact
# (`csp`) records draw their positions from `csp-v` itself; only an explicit crossed-position list needs the position
# set `csp-m` of `csps`, built on first use (nil until then).
def xa_air_ra_save_group(ivs, csps, csp_m, csp_v, loc_map, target, m):
    if (ivs is None):
        return m
    else:
        iv = head(ivs)
        xp0 = xa_air_ra_iv_xp(iv)
        xp = (None if al_eq(xp0, sym("crossed")) else xp0)
        vid = iv[0]
        loc = (None if (xp is None) else loc_map.get(vid))
        if (stringp(loc) and
            (al_truthy(xa_air_ra_tgt_is_scratch_p(target, loc)) or
                al_truthy(xa_air_ra_tgt_is_fp_p(target, loc)))):
            list_p = (al_bool((not al_eq(xp, sym("span")))) and al_bool((not al_eq(xp, sym("csp")))))
            cm = (xa_air_ra_wl_set_loop(csps, {}) if (al_truthy(list_p) and (csp_m is None)) else csp_m)
            return xa_air_ra_save_group(tail(ivs), csps, cm, csp_v, loc_map, target, xa_air_ra_save_add(xa_air_ra_ranges_keep_across((xa_air_ra_span_csps(csp_v, iv[2], iv[3]) if al_eq(xp, sym("span")) else (xa_air_ra_xq_csps(xa_air_ra_iv_ranges(iv), csp_v, None) if al_eq(xp, sym("csp")) else xp)), xa_air_ra_iv_ranges(iv), None), (cm if al_truthy(list_p) else None), [vid, loc, xa_air_ra_rep_kind(iv[1])], m))
        else:
            return xa_air_ra_save_group(tail(ivs), csps, csp_m, csp_v, loc_map, target, m)

# The positions of ascending `ps` lying strictly inside some range of `rs`, in order.
def xa_air_ra_ranges_keep_across(ps, rs, acc):
    if ((ps is None) or (rs is None)):
        return reverse(acc)
    elif (tail(head(rs)) <= head(ps)):
        return xa_air_ra_ranges_keep_across(ps, tail(rs), acc)
    elif (head(head(rs)) >= head(ps)):
        return xa_air_ra_ranges_keep_across(tail(ps), rs, acc)
    else:
        return xa_air_ra_ranges_keep_across(tail(ps), rs, cons(head(ps), acc))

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
        grp = xa_air_ra_save_group(ivs, csps, None, xa_air_list_to_vec(csps), loc_map, target, {})
        if al_num_eq(al_len(grp), 0):
            return [None, 0, 0]
        else:
            return xa_air_ra_save_plan_loop(csps, grp, gc_base, raw_base, 0, 0, None)

# Callee-saved registers of `regs` (canonical order kept) set in the linear scan's used-register mask.
def xa_air_ra_filter_mask_used(regs, idx_m, mask, acc):
    if (regs is None):
        return reverse(acc)
    else:
        i = idx_m.get(head(regs))
        return xa_air_ra_filter_mask_used(tail(regs), idx_m, mask, (
            cons(head(regs), acc)
            if ((not (i is None)) and (not al_num_eq((mask & al_wrap((1 << (i & 63)))), 0)))
            else acc
        ))

# Computes final GC/raw frame layout, shifts GC slots past saved roots, lowers constraints, and builds scrub/parcopy plans.
def xa_air_ra_finalize_frame_and_res_opts(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p, need_moves_p):
    return xa_air_ra_finalize_frame_and_res_used(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p, need_moves_p, None)

# xa-air-ra-finalize-frame-and-res-opts with the linear scan's used-register mask `used-mask` (nil: derive the used
# registers from `loc-map`).
def xa_air_ra_finalize_frame_and_res_used(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p, need_moves_p, used_mask):
    return xa_air_ra_finalize_frame_and_res_live(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p, need_moves_p, used_mask, None)

# Frame finalizer with optional `live-in` table for exact post-`h.arena.exit` scrubbing in catch-bearing blocks.
def xa_air_ra_finalize_frame_and_res_live(mode, mfn, target, order, ivinfo, ivs, loc_map, gc_next, raw_next, raw_sizes, skip_parcopy_p, need_moves_p, used_mask, live_in):
    vregs = mfn[2]
    nv = al_len(vregs)
    blks = mfn[3]
    has_catch = al_bool((not (mfn[5] is None)))
    has_sp = (
        True
        if (not (mfn[4] is None))
        else (
            True
            if (not (xa_air_ra_ivinfo_safepoints(ivinfo) is None))
            else (
                True
                if (not (xa_air_ra_ivinfo_csps(ivinfo) is None))
                else (has_catch if al_truthy(has_catch) else al_bool((gc_next > 0)))
            )
        )
    )
    used_m = (
        None
        if (al_truthy(has_catch) or numberp(used_mask))
        else xa_air_ra_collect_used_regs_map(vregs, 0, nv, loc_map, {})
    )
    idx_m = xa_air_ra_tgt_reg_idx_map(target)
    saved_root_names = (xa_air_ra_tgt_root(target) if al_truthy(has_catch) else (xa_air_ra_filter_mask_used(xa_air_ra_tgt_root(target), idx_m, used_mask, None) if numberp(used_mask) else xa_air_ra_filter_ordered_used(xa_air_ra_tgt_root(target), used_m, None)))
    saved_rawsave = (xa_air_ra_tgt_rawsave(target) if al_truthy(has_catch) else (xa_air_ra_filter_mask_used(xa_air_ra_tgt_rawsave(target), idx_m, used_mask, None) if numberp(used_mask) else xa_air_ra_filter_ordered_used(xa_air_ra_tgt_rawsave(target), used_m, None)))
    saved_fpsave = (xa_air_ra_tgt_fpsave(target) if al_truthy(has_catch) else (xa_air_ra_filter_mask_used(xa_air_ra_tgt_fpsave(target), idx_m, used_mask, None) if numberp(used_mask) else xa_air_ra_filter_ordered_used(xa_air_ra_tgt_fpsave(target), used_m, None)))
    k_roots = xa_list_len(saved_root_names)
    counted_p = al_bool((not (has_sp is None)))
    k_shift = (k_roots if al_truthy(counted_p) else 0)
    splan = xa_air_ra_build_save_plan(xa_air_ra_ivinfo_csps(ivinfo), ivs, loc_map, target, al_wrap((k_shift + gc_next)), raw_next)
    _splan_ok = (
        raise_err("air-ra: cold-safepoint GC save slots need a counted frame")
        if ((not al_truthy(counted_p)) and (nth(1, splan) > 0))
        else None
    )
    gc_next_s = al_wrap((gc_next + nth(1, splan)))
    raw_next_s = al_wrap((raw_next + nth(2, splan)))
    loc_pair = (
        xa_air_ra_offset_gc_loc_map(vregs, 0, nv, k_shift, loc_map, {}, None)
        if al_truthy(need_moves_p)
        else cons(
            (
                xa_air_ra_offset_gc_loc_only(vregs, 0, nv, k_shift, loc_map)
                if ((k_shift > 0) and (gc_next > 0))
                else loc_map
            ),
            None
        )
    )
    final_loc_map = head(loc_pair)
    final_loc_vec = tail(loc_pair)
    align = xa_air_ra_tgt_stack_align(target)
    n_gc_raw = (al_wrap((k_roots + gc_next_s)) if al_truthy(counted_p) else 0)
    n_gc_slots = (
        al_wrap((n_gc_raw + 1))
        if (al_truthy(counted_p) and al_num_eq(align, 16) and al_num_eq((al_wrap((1 + n_gc_raw)) % 2), 1))
        else n_gc_raw
    )
    saved_roots = (
        xa_air_ra_mk_saved_root_slots(saved_root_names, 0, None)
        if al_truthy(counted_p)
        else saved_root_names
    )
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
    moves = (
        xa_air_ra_lower_constraints_blks(blks, order, blk_spans, final_loc_map, flag_ranges, None)
        if al_truthy(need_moves_p)
        else None
    )
    ae_list = xa_air_ra_ivinfo_arena_exits(ivinfo)
    scrub_plan = (None if (ae_list is None) else ((
        lambda cstk_in:
            xa_air_ra_build_scrub_plan_fast_cs(ae_list, blks, order, blk_spans, ivs, final_loc_map, target, cstk_in, 0, al_wrap((4096 + al_wrap((64 * xa_air_ra_ae_count_insts(blks, 0, al_len(blks), 0))))), None)
    )((
            nth(3, xa_air_ra_arena_cfg_probe(blks))
            if al_truthy(xa_air_ra_ae_any_abn_p(ae_list, blks, order, blk_spans))
            else {}
        )) if al_eq(mode, sym("fast")) else (xa_air_ra_build_scrub_plan_abn(ae_list, blks, order, blk_spans, ivs, final_loc_map, target, live_in, nth(3, xa_air_ra_arena_cfg_probe(blks)), xa_air_ra_build_vrep_map(vregs, 0, nv, {}), None) if ((not (live_in is None)) and al_truthy(xa_air_ra_ae_any_abn_p(ae_list, blks, order, blk_spans))) else xa_air_ra_build_scrub_plan(ae_list, ivs, final_loc_map, target, None))))
    parcopies = (
        None
        if (al_truthy(skip_parcopy_p) or (not al_truthy(xa_air_ra_has_any_ecs_p(order, blks))))
        else (
            lambda resv:
                (
                    lambda tmp_reg:
                        (
                            lambda vrep_m:
                                xa_air_ra_resolve_all_parcopies(order, blks, final_loc_map, vrep_m, tmp_reg, None)
                        )(xa_air_ra_build_simd_vrep_map(vregs, 0, nv, {}))
                )(("r11" if (resv is None) else head(resv)))
        )(xa_air_ra_tgt_reserved(target))
    )
    return [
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

# Finalizes frame layout and RA result with optional parcopy skipping while always building move lists.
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
            sz = (
                xa_air_v_op_arg1(a0)
                if ((not (a0 is None)) and al_eq(xa_air_v_op_tag(a0), sym("imm-i")))
                else 0
            )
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
    blks = mfn[3]
    if (not al_num_eq(al_len(blks), 1)):
        return None
    else:
        blk0 = blks[0]
        return (
            al_bool((blk0[5] is None)) and
            (
                al_bool((blk0[6] is None)) and
                (al_bool((mfn[5] is None)) and al_bool((not al_truthy(blk0[7]))))
            )
        )

# Returns true if a call has any overflow/unfixed use operand requiring backend staging slots.
def xa_air_ra_uses_has_unfixed_p(uses):
    if (uses is None):
        return None
    else:
        con = head(uses)[2]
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
        op = mi[0]
        fl = mi[4]
        if (al_equal(op, "tailcall.clo") or
            (al_equal(op, "tailcall.rt") and
                ((not al_num_eq((fl & 1), 0)) or al_truthy(xa_air_ra_uses_has_unfixed_p(mi[1])))) or
            (al_equal(op, "trap") and (not al_num_eq((fl & 1), 0))) or
            al_equal(op, "call.clo") or
            (al_equal(op, "call.rt") and al_truthy(xa_air_ra_uses_has_unfixed_p(mi[1]))) or
            al_equal(op, "h.mv.call") or
            al_equal(op, "h.arena.exit") or
            al_equal(op, "h.clo.new") or
            al_equal(op, "l.alloc") or
            al_equal(op, "l.alloc.fill")):
            return True
        else:
            return xa_air_ra_insts_may_stage_p(minsts, al_wrap((i + 1)), n)

# Scans all MIR blocks to detect whether any instruction requires backend argument/call staging.
def xa_air_ra_blks_may_stage_p(blks, i, n):
    if (i >= n):
        return None
    else:
        minsts = (al_vec_ref(blks, i))[4]
        if al_truthy(xa_air_ra_insts_may_stage_p(minsts, 0, al_len(minsts))):
            return True
        else:
            return xa_air_ra_blks_may_stage_p(blks, al_wrap((i + 1)), n)

# Returns true if the MIR function contains ops that may stage through root-reserved areas.
def xa_air_ra_mfn_may_stage_p(mfn):
    blks = mfn[3]
    return xa_air_ra_blks_may_stage_p(blks, 0, al_len(blks))

# True when no vreg used by minsts[i..n) is live into the block (each use reads a value defined earlier in it).
def xa_air_ra_minsts_no_live_in_p(minsts, i, n, defs):
    if (i >= n):
        return True
    else:
        mi = al_vec_ref(minsts, i)
        if al_truthy(xa_air_ra_opnds_defined_p(mi[1], defs)):
            return xa_air_ra_minsts_no_live_in_p(minsts, al_wrap((i + 1)), n, xa_air_ra_opnds_add_defs(mi[2], defs))
        else:
            return None

# True when every operand's vreg is in the `defs` set.
def xa_air_ra_opnds_defined_p(opnds, defs):
    if (opnds is None):
        return True
    elif (head(opnds)[1] in defs):
        return xa_air_ra_opnds_defined_p(tail(opnds), defs)
    else:
        return None

# Adds every operand's vreg to the `defs` set.
def xa_air_ra_opnds_add_defs(opnds, defs):
    if (opnds is None):
        return defs
    else:
        return xa_air_ra_opnds_add_defs(tail(opnds), map_put(defs, head(opnds)[1], True))

# A non-entry, non-handler cold block with no successors, parameters or live-in vregs (an error exit such as a
# never-returning runtime call then `ret nil`, or a bare `trap`): moving it to the end lengthens no live interval.
def xa_air_ra_sinkable_exit_p(blk, bid, cold_v):
    return (
        (
            (
                (
                    (
                        (lambda minsts: xa_air_ra_minsts_no_live_in_p(minsts, 0, al_len(minsts), {}))(blk[4])
                        if al_truthy(al_vec_ref(cold_v, bid))
                        else None
                    )
                    if (not al_truthy(blk[7]))
                    else None
                )
                if (blk[3] is None)
                else None
            )
            if (blk[5] is None)
            else None
        )
        if (not al_num_eq(bid, 0))
        else None
    )

# Stable partition of a block order into the kept blocks followed by the sinkable exit blocks.
def xa_air_ra_sink_exits_loop(ord, blks, cold_v, keep, sink):
    if (ord is None):
        if (sink is None):
            return reverse(keep)
        else:
            return xa_append_fast(reverse(keep), reverse(sink))
    else:
        bid = head(ord)
        if al_truthy(xa_air_ra_sinkable_exit_p(al_vec_ref(blks, bid), bid, cold_v)):
            return xa_air_ra_sink_exits_loop(tail(ord), blks, cold_v, keep, cons(bid, sink))
        else:
            return xa_air_ra_sink_exits_loop(tail(ord), blks, cold_v, cons(bid, keep), sink)

# RA/emission block order: reverse postorder with use-free cold exits last (their calls leave hot intervals) and cold
# traps reading live values right after their only predecessor (e.g. a failed parameter guard ends its live range).
def xa_air_ra_lin_order(mfn):
    blks = mfn[3]
    cold_v = xa_air_ra_rpo_cold_vec_loop(blks, 0, al_len(blks), None)
    ord0 = xa_air_ra_sink_exits_loop(xa_air_ra_rpo_order_cv(mfn, cold_v), blks, cold_v, None, None)
    cands = xa_air_ra_trap_cands(ord0, blks, cold_v, None)
    if (cands is None):
        return ord0
    else:
        nb = al_len(blks)
        want = xa_air_ra_liv_wl_init(cands, nb)
        preds = xa_air_ra_unique_preds_loop(blks, 0, nb, want, {})
        e0 = xa_air_ra_bset_new(nb)
        hm = xa_air_ra_trap_hoist_map(ord0, blks, want, preds, cold_v, e0, e0, {}, 0)
        if al_num_eq(hm[0], 0):
            return ord0
        else:
            return xa_air_ra_hoist_traps_loop(ord0, hm[1], hm[2], hm[3], None)

# Maps each block id of the block set `want` (xa-air-ra-bset-new) to its only predecessor, or -1 when it has several
# (from every block's successor list).
def xa_air_ra_unique_preds_loop(blks, i, n, want, m):
    if (i >= n):
        return m
    else:
        return xa_air_ra_unique_preds_loop(blks, al_wrap((i + 1)), n, want, xa_air_ra_unique_preds_succs((al_vec_ref(blks, i))[5], i, n, want, m))

# Records predecessor `p` for each successor in `succs` that is a block id below `n` in the block set `want` (a second
# distinct predecessor turns the entry into -1).
def xa_air_ra_unique_preds_succs(succs, p, n, want, m):
    if (succs is None):
        return m
    else:
        s = head(succs)
        if (not ((s >= 0) and (s < n) and al_truthy(xa_air_ra_bset_has(want, s)))):
            return xa_air_ra_unique_preds_succs(tail(succs), p, n, want, m)
        else:
            cur = m.get(s)
            return xa_air_ra_unique_preds_succs(tail(succs), p, n, want, (map_put(m, s, p) if (cur is None) else (m if al_num_eq(cur, p) else map_put(m, s, -1))))

# The blocks of `ord` passing the predecessor-independent tests of xa-air-ra-hoistable-trap-p (cold `trap` exits
# without successors, parameters or handler role), consed onto `acc`.
def xa_air_ra_trap_cands(ord, blks, cold_v, acc):
    if (ord is None):
        return acc
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        minsts = blk[4]
        nm = al_len(minsts)
        return xa_air_ra_trap_cands(tail(ord), blks, cold_v, (
            cons(bid, acc)
            if ((not al_num_eq(bid, 0)) and
                (nm > 0) and
                al_truthy(al_vec_ref(cold_v, bid)) and
                (blk[5] is None) and
                (blk[3] is None) and
                (not al_truthy(blk[7])) and
                al_equal((al_vec_ref(minsts, al_wrap((nm - 1))))[0], "trap"))
            else acc
        ))

# A cold `trap` exit reading live-in values, with one predecessor, no successors, parameters or handler role, and
# no call/safepoint/arena/catch op (flags 243): moving it after its predecessor makes no interval cross a call.
def xa_air_ra_hoistable_trap_p(blk, bid, preds, cold_v):
    minsts = blk[4]
    nm = al_len(minsts)
    tm = (al_vec_ref(minsts, al_wrap((nm - 1))) if (nm > 0) else None)
    p = preds.get(bid)
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    numberp(p) and
                                    (
                                        al_bool((p >= 0)) and
                                        (
                                            al_bool((not al_truthy(xa_air_ra_minsts_flag_p(minsts, 0, nm, 243)))) and
                                            al_bool((not al_truthy(xa_air_ra_minsts_no_live_in_p(minsts, 0, nm, {}))))
                                        )
                                    )
                                )
                                if al_truthy(al_vec_ref(cold_v, bid))
                                else None
                            )
                            if (not al_truthy(blk[7]))
                            else None
                        )
                        if (blk[3] is None)
                        else None
                    )
                    if (blk[5] is None)
                    else None
                )
                if al_equal(tm[0], "trap")
                else None
            )
            if (not (tm is None))
            else None
        )
        if (not al_num_eq(bid, 0))
        else None
    )

# True when some MIR instruction in minsts[i..n) has a bit of `mask` set in its flags.
def xa_air_ra_minsts_flag_p(minsts, i, n, mask):
    if (i >= n):
        return None
    elif (not al_num_eq(((al_vec_ref(minsts, i))[4] & mask), 0)):
        return True
    else:
        return xa_air_ra_minsts_flag_p(minsts, al_wrap((i + 1)), n, mask)

# Hoisted trap blocks of `ord` as `(vec k hs ps pm)`: their count `k`, their block set `hs`, the block set `ps` of the
# predecessors to place traps right after and, per such predecessor, the traps (`pm`); only the candidate blocks of the
# block set `want` (xa-air-ra-trap-cands) can pass xa-air-ra-hoistable-trap-p.
def xa_air_ra_trap_hoist_map(ord, blks, want, preds, cold_v, hs, ps, pm, k):
    if (ord is None):
        return [k, hs, ps, pm]
    else:
        bid = head(ord)
        if (al_truthy(xa_air_ra_bset_has(want, bid)) and
            al_truthy(xa_air_ra_hoistable_trap_p(al_vec_ref(blks, bid), bid, preds, cold_v))):
            p = preds.get(bid)
            return xa_air_ra_trap_hoist_map(tail(ord), blks, want, preds, cold_v, xa_air_ra_bset_add(hs, bid), (ps if al_truthy(xa_air_ra_bset_has(ps, p)) else xa_air_ra_bset_add(ps, p)), map_put(pm, p, cons(bid, pm.get(p))), al_wrap((k + 1)))
        else:
            return xa_air_ra_trap_hoist_map(tail(ord), blks, want, preds, cold_v, hs, ps, pm, k)

# Rebuilds the block order without the hoisted traps (block set `hs`), placing each predecessor's traps (`pm`, keyed
# by the block set `ps`) right after it.
def xa_air_ra_hoist_traps_loop(ord, hs, ps, pm, acc):
    if (ord is None):
        return reverse(acc)
    else:
        bid = head(ord)
        if al_truthy(xa_air_ra_bset_has(hs, bid)):
            return xa_air_ra_hoist_traps_loop(tail(ord), hs, ps, pm, acc)
        else:
            hl = (pm.get(bid) if al_truthy(xa_air_ra_bset_has(ps, bid)) else None)
            return xa_air_ra_hoist_traps_loop(tail(ord), hs, ps, pm, (cons(bid, acc) if (hl is None) else xa_append_fast(hl, cons(bid, acc))))

# Main full linear-scan register allocator: runs RPO, liveness (with fast-mode DoS fallback), intervals, allocation, and frame finalization.
def xa_air_ra_allocate_opts(mfn, target, need_moves_p):
    if al_truthy(xa_air_ra_single_blk_p(mfn)):
        order = [0]
        empty_v = xa_air_list_to_vec([None])
        ivinfo = xa_air_ra_build_intervals_tgt(mfn, order, empty_v, empty_v, True, target)
        ivs = xa_air_ra_prefer_entry_params(xa_air_ra_ivinfo_ivs(ivinfo), mfn, target)
        sorted_ivs = xa_air_ra_sort(ivs, sym("iv-start"))
        clob_map = xa_air_ra_clob_map_with_soft(xa_air_ra_ivinfo_clob_map(ivinfo), xa_air_ra_ivinfo_soft(ivinfo))
        allow_gc_p = (
            al_bool((not (mfn[4] is None))) or
            (
                al_bool((not (xa_air_ra_ivinfo_safepoints(ivinfo) is None))) or
                al_bool((not (xa_air_ra_ivinfo_csps(ivinfo) is None)))
            )
        )
        allow_raw_root_p = (
            al_bool((not al_truthy(allow_gc_p))) and
            al_bool((not al_truthy(xa_air_ra_mfn_may_stage_p(mfn))))
        )
        st = xa_air_ra_ls_loop(sorted_ivs, xa_air_ra_lx_context(target, clob_map, allow_gc_p, allow_raw_root_p, True), xa_air_ra_lx_init_st(target, None))
        homes = xa_air_ra_lx_spill_homes(st, allow_gc_p)
        return xa_air_ra_finalize_frame_and_res_used(sym("full"), mfn, target, order, ivinfo, ivs, homes[0], homes[1], homes[2], homes[3], True, need_moves_p, st[4])
    else:
        order = xa_air_ra_lin_order(mfn)
        liv = xa_air_ra_liveness(mfn, order, 0)
        if (not (nth(3, liv) is None)):
            return xa_air_ra_allocate_fast_opts(mfn, target, need_moves_p)
        else:
            live_in = nth(0, liv)
            live_out = nth(1, liv)
            has_arena_p = (nth(4, liv) if (xa_list_len(liv) > 4) else True)
            ivinfo = xa_air_ra_build_intervals_tgt_opt(mfn, order, live_in, live_out, None, target, has_arena_p)
            ivs = xa_air_ra_prefer_entry_params(xa_air_ra_ivinfo_ivs(ivinfo), mfn, target)
            sorted_ivs = xa_air_ra_sort(ivs, sym("iv-start"))
            clob_map = xa_air_ra_clob_map_with_soft(xa_air_ra_ivinfo_clob_map(ivinfo), xa_air_ra_ivinfo_soft(ivinfo))
            allow_gc_p = (
                al_bool((not (mfn[4] is None))) or
                (
                    al_bool((not (mfn[5] is None))) or
                    (
                        al_bool((not (xa_air_ra_ivinfo_safepoints(ivinfo) is None))) or
                        al_bool((not (xa_air_ra_ivinfo_csps(ivinfo) is None)))
                    )
                )
            )
            allow_raw_root_p = (
                al_bool((not al_truthy(allow_gc_p))) and
                al_bool((not al_truthy(xa_air_ra_mfn_may_stage_p(mfn))))
            )
            st = xa_air_ra_ls_loop(sorted_ivs, xa_air_ra_lx_context(target, clob_map, allow_gc_p, allow_raw_root_p, True), xa_air_ra_lx_init_st(target, [sym("lazy"), order, mfn[3], mfn[2]]))
            homes = xa_air_ra_lx_spill_homes(st, allow_gc_p)
            return xa_air_ra_finalize_frame_and_res_live(sym("full"), mfn, target, order, ivinfo, ivs, homes[0], homes[1], homes[2], homes[3], None, need_moves_p, st[4], live_in)

# Full linear-scan register allocator entry point with move-list generation enabled.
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
        vid = u[1]
        con = u[2]
        db = def_blk.get(vid)
        cross_p = (al_bool((db is None)) or al_bool((not al_num_eq(db, bid))))
        cm1 = (map_put(cross_m, vid, True) if al_truthy(cross_p) else cross_m)
        dsp = def_sp_m.get(vid)
        dc = def_call_m.get(vid)
        spm1 = (map_put(sp_cross_m, vid, True) if ((not (dsp is None)) and (sp_cnt > dsp)) else sp_cross_m)
        clm1 = (map_put(call_cross_m, vid, True) if ((not (dc is None)) and (call_cnt > dc)) else call_cross_m)
        fm1 = (
            map_put(fixed_m, vid, nth(1, con))
            if (pairp(con) and al_eq(head(con), sym("fixed")) and (not (vid in fixed_m)))
            else fixed_m
        )
        sp1 = xa_air_ra_iv_extend_span(vid, ipos, spans)
        return xa_air_ra_fast_scan_uses(tail(uses), ipos, bid, sp_cnt, call_cnt, def_blk, cm1, spm1, clm1, def_sp_m, def_call_m, fm1, sp1)

# Single-pass O(N) def scanner recording defining block, safepoint/call counters, arena region, and non-SSA redefinitions.
def xa_air_ra_fast_scan_defs(defs, ipos, bid, sp_cnt, call_cnt, cur_rid, def_blk, cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans):
    if (defs is None):
        return [def_blk, cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans]
    else:
        d = head(defs)
        vid = d[1]
        con = d[2]
        dpos = (ipos if al_eq(con, sym("early")) else al_wrap((ipos + 1)))
        cm1 = (map_put(cross_m, vid, True) if (vid in def_blk) else cross_m)
        db1 = map_put(def_blk, vid, bid)
        dsp1 = map_put(def_sp_m, vid, sp_cnt)
        dc1 = map_put(def_call_m, vid, call_cnt)
        am1 = (map_put(arena_m, vid, cur_rid) if (not (cur_rid is None)) else arena_m)
        fm1 = (
            map_put(fixed_m, vid, nth(1, con))
            if (pairp(con) and al_eq(head(con), sym("fixed")) and (not (vid in fixed_m)))
            else fixed_m
        )
        sp1 = xa_air_ra_iv_extend_span(vid, dpos, spans)
        return xa_air_ra_fast_scan_defs(tail(defs), ipos, bid, sp_cnt, call_cnt, cur_rid, db1, cm1, dsp1, dc1, am1, fm1, sp1)

# Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits.
def xa_air_ra_fast_scan_insts(minsts, i, n, blk_start, bid, id_map, sp_cnt, call_cnt, astk, flag_open, def_blk, cross_m, sp_cross_m, call_cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans, fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc):
    if (i >= n):
        blk_end = al_wrap((blk_start + al_wrap((2 * al_wrap((n + 1))))))
        fr_acc1 = (fr_acc if (flag_open is None) else cons(cons(flag_open, blk_end), fr_acc))
        return [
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
    else:
        ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))))
        mi = al_vec_ref(minsts, i)
        uses = mi[1]
        defs = mi[2]
        clobs = mi[3]
        fl = mi[4]
        tcall_p = (None if al_num_eq((fl & 3), 0) else xa_air_v_tailcall_op_p(mi[0]))
        sp_p = (al_bool((not al_truthy(tcall_p))) and al_bool((not al_num_eq((fl & 1), 0))))
        call_p = (al_bool((not al_truthy(tcall_p))) and al_bool((not al_num_eq((fl & 2), 0))))
        fdef_p = al_bool((not al_num_eq((fl & 4), 0)))
        fuse_p = al_bool((not al_num_eq((fl & 8), 0)))
        aenter_p = al_bool((not al_num_eq((fl & 16), 0)))
        aexit_p = al_bool((not al_num_eq((fl & 32), 0)))
        fclob_acc1 = (
            cons(ipos, fclob_acc)
            if ((not (flag_open is None)) and
                (not al_truthy(fuse_p)) and
                (al_truthy(fdef_p) or al_truthy(call_p) or al_truthy(xa_air_ra_in_list_p("flags", clobs))))
            else fclob_acc
        )
        fr_acc1 = (
            cons(cons(flag_open, ipos), fr_acc)
            if (al_truthy(fuse_p) and (not (flag_open is None)))
            else fr_acc
        )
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
        astk_next = (
            (
                lambda rid0:
                    (lambda rid: cons(rid, astk_after_exit))((1 if (rid0 is None) else rid0))
            )(id_map.get(xa_air_ra_arena_id_key(bid, i)))
            if al_truthy(aenter_p)
            else astk_after_exit
        )
        sp_acc1 = (cons(ipos, sp_acc) if al_truthy(sp_p) else sp_acc)
        call_acc1 = (cons(ipos, call_acc) if al_truthy(call_p) else call_acc)
        clob_acc1 = (clob_acc if (clobs is None) else cons(cons(ipos, clobs), clob_acc))
        ae_acc1 = (
            cons([ipos, xa_air_ra_liv_opnds_vids(defs, None), closing_rid], ae_acc)
            if al_truthy(aexit_p)
            else ae_acc
        )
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
        return [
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
    else:
        bid = head(ord)
        blk = al_vec_ref(blks, bid)
        blk_start = cur_pos
        astk = arena_in.get(bid)
        in_rid = (head(astk) if pairp(astk) else None)
        pr = xa_air_ra_fast_scan_params(blk[3], bid, 0, 0, blk_start, in_rid, def_blk, cross_m, def_sp_m, def_call_m, arena_m, spans)
        cm1 = xa_air_ra_fast_mark_ecs(blk[6], nth(1, pr))
        minsts = blk[4]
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
        vid = vr[0]
        rep = vr[2]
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
    blks = mfn[3]
    vregs = mfn[2]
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
    allow_gc_p = (
        al_bool((not (mfn[4] is None))) or
        (
            al_bool((not (mfn[5] is None))) or
            (al_bool((not (sp_list is None))) or al_bool((not (csps is None))))
        )
    )
    ares = xa_air_ra_fast_assign_safe(vregs, 0, al_len(vregs), target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, {}, 0, 0, {}, None, {})
    ivs = nth(4, ares)
    ivinfo = [
        sym("ra-ivinfo"),
        ivs,
        fr_list,
        sp_list,
        call_list,
        clob_list,
        ae_list,
        blk_spans,
        {},
        fclob_list,
        csps
    ]
    return xa_air_ra_finalize_frame_and_res_opts(sym("fast"), mfn, target, order, ivinfo, ivs, nth(0, ares), nth(1, ares), nth(2, ares), nth(3, ares), None, need_moves_p)

# Fast O(N) sandbox register allocator entry point with move-list generation enabled.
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
            return (
                al_eq(cls, sym("fp")) and
                (al_bool((not al_truthy(cross_sp))) and al_bool((not al_truthy(cross_call))))
            )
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
        vid = (al_vec_ref(vregs, i))[0]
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
        vid = iv[0]
        rk = xa_air_ra_rep_kind(iv[1])
        s = iv[2]
        e = iv[3]
        cross_sp = iv[4]
        cross_call = iv[5]
        must_spill = iv[9]
        loc = loc_map.get(vid)
        if (loc is None):
            return xa_air_ra_chk_ivs_loop(tail(ivs), loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, buckets, raw_sizes, cons(("missing allocation for vreg " + str(vid)), errs))
        else:
            errs1 = (
                cons(("pinned/reserved reg assigned to vreg " + (str(vid) + (": " + loc))), errs)
                if (stringp(loc) and
                    (al_truthy(xa_air_ra_tgt_is_pinned_p(target, loc)) or
                        al_truthy(xa_air_ra_tgt_is_reserved_p(target, loc))))
                else errs
            )
            errs2 = (
                cons(("R1/R2 violation on vreg " + (str(vid) + (" loc=" + format_sexp(loc)))), errs1)
                if (not al_truthy(xa_air_ra_chk_loc_allowed_p(rk, cross_sp, cross_call, counted_p, loc, target)))
                else errs1
            )
            errs3 = (
                cons(("catch handler live-in not spilled for vreg " + str(vid)), errs2)
                if (al_truthy(must_spill) and (not al_truthy(xa_air_ra_any_slot_p(loc))))
                else errs2
            )
            errs4 = (
                (cons(("R4 violation: used root reg not in saved-roots: " + loc), errs3) if (al_truthy(xa_air_ra_tgt_is_root_p(target, loc)) and (not (loc in saved_root_m))) else (cons(("used rawsave reg not in saved-rawsave: " + loc), errs3) if (al_truthy(xa_air_ra_tgt_is_rawsave_p(target, loc)) and (not (loc in saved_raw_m))) else (cons(("used fpsave reg not in saved-fpsave: " + loc), errs3) if (al_truthy(xa_air_ra_tgt_is_fpsave_p(target, loc)) and (not (loc in saved_fp_m))) else errs3)))
                if stringp(loc)
                else errs3
            )
            errs5 = (
                cons(
                    ("R4 violation: gc-slot out of range or collides with saved-roots: " + format_sexp(loc)),
                    errs4
                )
                if (al_truthy(xa_air_ra_gc_slot_p(loc)) and
                    ((not al_truthy(counted_p)) or (nth(1, loc) < k_roots) or (nth(1, loc) >= n_gc_slots)))
                else errs4
            )
            errs6 = (
                cons(("clobber violation on vreg " + (str(vid) + (" reg=" + loc))), errs5)
                if (stringp(loc) and (s >= 0) and al_truthy(xa_air_ra_iv_clobbered_p(loc, iv, clob_map)))
                else errs5
            )
            raw_sizes1 = (
                (
                    lambda slot:
                        (
                            lambda sz:
                                (
                                    lambda prev_sz0:
                                        (
                                            lambda prev_sz:
                                                (map_put(raw_sizes, slot, sz) if (sz > prev_sz) else raw_sizes)
                                        )((0 if (prev_sz0 is None) else prev_sz0))
                                )(raw_sizes.get(slot))
                        )((16 if al_eq(rk, sym("simd")) else 8))
                )(nth(1, loc))
                if al_truthy(xa_air_ra_raw_slot_p(loc))
                else raw_sizes
            )
            buckets1 = (
                (lambda cur: map_put(buckets, loc, cons(iv, cur)))(buckets.get(loc))
                if ((s >= 0) and (not stringp(loc)))
                else buckets
            )
            return xa_air_ra_chk_ivs_loop(tail(ivs), loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, buckets1, raw_sizes1, errs6)

# Checks a location's start-sorted interval list for any overlapping live intervals assigned to the same register or
# slot. The one tolerated touch: a block parameter starting exactly where an edge-copy source of it ends (`adj-m` holds
# `(param . source)` pairs), which shares the register by making that edge copy a self-move.
def xa_air_ra_chk_bucket_sorted(sorted_ivs, prev_iv, loc, adj_m, errs):
    if (sorted_ivs is None):
        return errs
    else:
        cur = head(sorted_ivs)
        if ((not (prev_iv is None)) and
            (cur[2] <= prev_iv[3]) and
            (not (al_num_eq(cur[2], prev_iv[3]) and (cons(cur[0], prev_iv[0]) in adj_m)))):
            return xa_air_ra_chk_bucket_sorted(tail(sorted_ivs), (cur if (cur[3] >= prev_iv[3]) else prev_iv), loc, adj_m, cons(
                ("overlap at loc " + (format_sexp(loc) + (" between vregs " + (str(prev_iv[0]) + (" and " + str(cur[0])))))),
                errs
            ))
        else:
            return xa_air_ra_chk_bucket_sorted(tail(sorted_ivs), (cur if ((prev_iv is None) or (cur[3] >= prev_iv[3])) else prev_iv), loc, adj_m, errs)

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
        return xa_air_ra_chk_adj_blks(blks, al_wrap((i + 1)), n, xa_air_ra_chk_adj_ecs((al_vec_ref(blks, i))[6], m))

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
        need_noflags = (
            xa_air_ra_in_flag_pre_p(pos, flag_ranges)
            if al_truthy(is_pre)
            else xa_air_ra_in_flag_post_p(pos, flag_ranges)
        )
        if (al_truthy(need_noflags) and
            ((not al_truthy(in_fl_flag)) or (not al_eq(flav, sym("mov-noflags"))))):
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
        vid = u[1]
        con = u[2]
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
        dvid = d[1]
        con = d[2]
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
                uvid = (nth(uidx, uses))[1]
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
        uses = mi[1]
        defs = mi[2]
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
        minsts = blk[4]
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
            return xa_air_ra_chk_ae_live(tail(scrub_locs), live_locs, ae_pos, cons(
                ("arena-exit scrub overwrites live loc " + (format_sexp(loc) + (" at pos " + str(ae_pos)))),
                errs
            ))
        else:
            return xa_air_ra_chk_ae_live(tail(scrub_locs), live_locs, ae_pos, errs)

# Verifies each `h.catch.enter` handler edge from `bid` agrees with the handler block's entry arena stack.
def xa_air_ra_chk_arena_h_edges(h_edges, bid, nblks, arena_in, errs):
    if (h_edges is None):
        return errs
    else:
        he = head(h_edges)
        hid = nth(0, he)
        h_stk = nth(1, he)
        if ((hid >= 0) and
            (hid < nblks) and
            ((not (hid in arena_in)) or (not al_equal(arena_in.get(hid), h_stk)))):
            return xa_air_ra_chk_arena_h_edges(tail(h_edges), bid, nblks, arena_in, cons(("arena-cfg handler stack mismatch from block " + (str(bid) + (" to " + str(hid)))), errs))
        else:
            return xa_air_ra_chk_arena_h_edges(tail(h_edges), bid, nblks, arena_in, errs)

# Verifies every normal successor edge from `bid` (xa-air-ra-mblk-norm-succs) agrees with `out-stk` on its target's
# entry arena stack, a jump into a handler included; abnormal catch edges are left to xa-air-ra-chk-arena-h-edges.
def xa_air_ra_chk_arena_succ_edges(succs, bid, out_stk, nblks, arena_in, errs):
    if (succs is None):
        return errs
    else:
        s = head(succs)
        if ((s >= 0) and
            (s < nblks) and
            ((not (s in arena_in)) or (not al_equal(arena_in.get(s), out_stk)))):
            return xa_air_ra_chk_arena_succ_edges(tail(succs), bid, out_stk, nblks, arena_in, cons(("arena-cfg edge stack mismatch from block " + (str(bid) + (" to " + str(s)))), errs))
        else:
            return xa_air_ra_chk_arena_succ_edges(tail(succs), bid, out_stk, nblks, arena_in, errs)

# Walks reachable blocks in `ord` to confirm every normal and `h.catch.enter` edge agrees on arena-region stacks.
def xa_air_ra_chk_arena_cfg_blks(ord, blks, nblks, id_map, arena_in, cstk_in, errs):
    if (ord is None):
        return errs
    else:
        bid = head(ord)
        if (not (bid in arena_in)):
            return xa_air_ra_chk_arena_cfg_blks(tail(ord), blks, nblks, id_map, arena_in, cstk_in, errs)
        else:
            blk = al_vec_ref(blks, bid)
            minsts = xa_air_ra_mblk_minsts(blk)
            step = xa_air_ra_arena_blk_step(minsts, 0, al_len(minsts), bid, id_map, arena_in.get(bid), cstk_in.get(bid), xa_air_ra_mblk_catch_enters(blk), None)
            __th_1 = errs
            __th_2 = xa_air_ra_chk_arena_h_edges(step[2], bid, nblks, arena_in, __th_1)
            __th_3 = xa_air_ra_chk_arena_succ_edges(xa_air_ra_mblk_norm_succs(blk), bid, step[0], nblks, arena_in, __th_2)
            return xa_air_ra_chk_arena_cfg_blks(tail(ord), blks, nblks, id_map, arena_in, cstk_in, __th_3)

# Independent region-based scrub verification
# Recomputes expected arena-exit scrub sets from the checker's precise live locations (`ae-m`: ae-pos -> locations of
# val vregs live across it) and checks every exit for missing scrubs and live-value clobbers.
def xa_air_ra_chk_arena_exits(ae_list, scrub_plan, ivs, loc_map, target, ae_m, errs):
    if (ae_list is None):
        return errs
    else:
        ae = head(ae_list)
        ae_pos = nth(0, ae)
        res_vids = nth(1, ae)
        closing_rid = nth(2, ae)
        lm0 = ae_m.get(ae_pos)
        live_locs = ({} if (lm0 is None) else lm0)
        expected = xa_air_ra_scrub_locs_for_ae(ivs, closing_rid, res_vids, live_locs, loc_map, target, {}, None)
        entry = xa_air_ra_chk_ae_find(ae_pos, scrub_plan)
        if (entry is None):
            return xa_air_ra_chk_arena_exits(tail(ae_list), scrub_plan, ivs, loc_map, target, ae_m, cons(("missing scrub-plan entry for arena-exit at pos " + str(ae_pos)), errs))
        else:
            slocs = nth(1, entry)
            sm = xa_air_ra_wl_set_loop(slocs, {})
            __th_1 = errs
            __th_2 = xa_air_ra_chk_ae_missing(expected, sm, ae_pos, __th_1)
            __th_3 = xa_air_ra_chk_ae_live(slocs, live_locs, ae_pos, __th_2)
            return xa_air_ra_chk_arena_exits(tail(ae_list), scrub_plan, ivs, loc_map, target, ae_m, __th_3)

# Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves.
def xa_air_ra_chk_parcopy_movs(movs, errs):
    if (movs is None):
        return errs
    else:
        m = head(movs)
        if (pairp(m) and
            al_eq(head(m), sym("mov")) and
            al_truthy(xa_air_ra_parcopy_slot_p(nth(1, m))) and
            al_truthy(xa_air_ra_parcopy_slot_p(nth(2, m)))):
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
        csave_p = (
            (
                al_or(xa_air_ra_tgt_is_scratch_p(target, loc), lambda: xa_air_ra_tgt_is_fp_p(target, loc))
                if stringp(loc)
                else None
            )
            if al_truthy(csp_p)
            else None
        )
        errs1 = (errs if ((loc is None) or (vid in defs)) else (cons(
            ("live-across violation on vreg " + (str(vid) + (" loc=" + (format_sexp(loc) + (" at pos " + str(ipos)))))),
            errs
        ) if ((al_truthy(sp_p) or al_truthy(call_p) or (al_truthy(csp_p) and (not al_truthy(csave_p)))) and
            (not al_truthy(xa_air_ra_chk_loc_allowed_p(rk, (sp_p if al_truthy(sp_p) else csp_p), call_p, counted_p, loc, target)))) else (cons(
            ("live-across clobber of vreg " + (str(vid) + (" reg=" + (loc + (" at pos " + str(ipos)))))),
            errs
        ) if (stringp(loc) and al_truthy(xa_air_ra_in_list_p(loc, clobs))) else (cons(
            ("cold-safepoint save missing for vreg " + (str(vid) + (" reg=" + (loc + (" at pos " + str(ipos)))))),
            errs
        ) if (al_truthy(csave_p) and
            (al_eq(rk, sym("simd")) or (not al_truthy(xa_air_ra_chk_plan_has_p(ents, loc, rk))))) else errs))))
        return xa_air_ra_chk_precise_vids(tail(vids), defs, sp_p, call_p, csp_p, clobs, ents, loc_map, vrep_m, target, counted_p, ipos, errs1)

# Removes the vregs of `opnds` from the live set map.
def xa_air_ra_chk_live_kill(opnds, live):
    if (opnds is None):
        return live
    else:
        return xa_air_ra_chk_live_kill(tail(opnds), map_del(live, head(opnds)[1]))

# Adds the vregs of `opnds` to the live set map.
def xa_air_ra_chk_live_gen(opnds, live):
    if (opnds is None):
        return live
    else:
        return xa_air_ra_chk_live_gen(tail(opnds), map_put(live, head(opnds)[1], True))

# Checker definition counts: adds one definition to the count of every operand vreg in `opnds`.
def xa_air_ra_chk_cc_count_opnds(opnds, m):
    if (opnds is None):
        return m
    else:
        v = head(opnds)[1]
        c = m.get(v)
        return xa_air_ra_chk_cc_count_opnds(tail(opnds), map_put(m, v, (1 if (c is None) else al_wrap((c + 1)))))

# Adds one definition to the count of every vreg in `vids` (block parameters).
def xa_air_ra_chk_cc_count_vids(vids, m):
    if (vids is None):
        return m
    else:
        c = m.get(head(vids))
        return xa_air_ra_chk_cc_count_vids(tail(vids), map_put(m, head(vids), (1 if (c is None) else al_wrap((c + 1)))))

# Definition counts of minsts[i..n).
def xa_air_ra_chk_cc_count_insts(minsts, i, n, m):
    if (i >= n):
        return m
    else:
        return xa_air_ra_chk_cc_count_insts(minsts, al_wrap((i + 1)), n, xa_air_ra_chk_cc_count_opnds((al_vec_ref(minsts, i))[2], m))

# Checker copy classes, computed independently of the allocator: definition counts over the blocks of the linear
# order `ord` (the blocks the allocator numbers).
def xa_air_ra_chk_cc_count(ord, blks, m):
    if (ord is None):
        return m
    else:
        blk = al_vec_ref(blks, head(ord))
        return xa_air_ra_chk_cc_count(tail(ord), blks, xa_air_ra_chk_cc_count_insts(blk[4], 0, al_len(blk[4]), xa_air_ra_chk_cc_count_vids(blk[3], m)))

# Direct sources `d -> u` of the pure copies (one def, one use, both vregs defined exactly once) in minsts[i..n).
def xa_air_ra_chk_cc_src_insts(minsts, i, n, cnt, m):
    if (i >= n):
        return m
    else:
        mi = al_vec_ref(minsts, i)
        defs = mi[2]
        uses = mi[1]
        d = (head(defs)[1] if (pairp(defs) and (tail(defs) is None)) else None)
        u = (head(uses)[1] if (pairp(uses) and (tail(uses) is None)) else None)
        return xa_air_ra_chk_cc_src_insts(minsts, al_wrap((i + 1)), n, cnt, (
            map_put(m, d, u)
            if ((not (d is None)) and
                (not (u is None)) and
                (not al_num_eq(d, u)) and
                al_equal(cnt.get(d), 1) and
                al_equal(cnt.get(u), 1) and
                al_truthy(xa_air_ra_copy_op_p(mi[0])))
            else m
        ))

# Direct copy sources over the blocks of `ord`.
def xa_air_ra_chk_cc_src(ord, blks, cnt, m):
    if (ord is None):
        return m
    else:
        minsts = (al_vec_ref(blks, head(ord)))[4]
        return xa_air_ra_chk_cc_src(tail(ord), blks, cnt, xa_air_ra_chk_cc_src_insts(minsts, 0, al_len(minsts), cnt, m))

# Follows copy sources from `v` to the class root (at most `k` hops; past that the copy `v0` is its own class).
def xa_air_ra_chk_cc_follow(v0, v, src, k):
    u = src.get(v)
    if (u is None):
        return v
    elif (k <= 0):
        return v0
    else:
        return xa_air_ra_chk_cc_follow(v0, u, src, al_wrap((k - 1)))

# Root map `vid -> root` for every copy in `ds`.
def xa_air_ra_chk_cc_roots_loop(ds, src, m):
    if (ds is None):
        return m
    else:
        return xa_air_ra_chk_cc_roots_loop(tail(ds), src, map_put(m, head(ds), xa_air_ra_chk_cc_follow(head(ds), head(ds), src, 64)))

# The checker's copy-class root map of `mfn` over its linear block order `ord`.
def xa_air_ra_chk_cc_roots(mfn, ord):
    blks = mfn[3]
    src = xa_air_ra_chk_cc_src(ord, blks, xa_air_ra_chk_cc_count(ord, blks, {}), {})
    return xa_air_ra_chk_cc_roots_loop(map_keys(src), src, {})

# Copy class of `v` (its root, or itself).
def xa_air_ra_chk_cls(v, ccm):
    r = ccm.get(v)
    if (r is None):
        return v
    else:
        return r

# A vreg among `ws` other than `v` that is live, not defined by the instruction and of another copy class, or nil.
def xa_air_ra_chk_occ_foe(ws, v, cls, live, dset, ccm):
    if (ws is None):
        return None
    elif ((not al_num_eq(head(ws), v)) and
        (head(ws) in live) and
        (not (head(ws) in dset)) and
        (not al_num_eq(xa_air_ra_chk_cls(head(ws), ccm), cls))):
        return head(ws)
    else:
        return xa_air_ra_chk_occ_foe(tail(ws), v, cls, live, dset, ccm)

# Number of live vregs among `ws`.
def xa_air_ra_chk_live_count(ws, live, k):
    if (ws is None):
        return k
    elif (head(ws) in live):
        return xa_air_ra_chk_live_count(tail(ws), live, al_wrap((k + 1)))
    else:
        return xa_air_ra_chk_live_count(tail(ws), live, k)

# Reports defs whose location holds another vreg (of another copy class) live after the instruction, or another def's
# location.
def xa_air_ra_chk_def_interf(defs, dset, live, occ, loc_map, ccm, seen, ipos, errs):
    if (defs is None):
        return errs
    else:
        d = head(defs)[1]
        loc = loc_map.get(d)
        w = (
            None
            if (loc is None)
            else xa_air_ra_chk_occ_foe(occ.get(loc), d, xa_air_ra_chk_cls(d, ccm), live, dset, ccm)
        )
        errs1 = (errs if (loc is None) else (cons(("interference: two defs share " + (format_sexp(loc) + (" at pos " + str(ipos)))), errs) if (loc in seen) else (cons(
            ("interference: def of vreg " + (str(d) + (" overwrites live vreg " + (str(w) + (" in " + (format_sexp(loc) + (" at pos " + str(ipos)))))))),
            errs
        ) if (not (w is None)) else errs)))
        return xa_air_ra_chk_def_interf(tail(defs), dset, live, occ, loc_map, ccm, (seen if (loc is None) else map_put(seen, loc, True)), ipos, errs1)

# Reports an early-clobber def sharing the location of another vreg the same instruction reads.
def xa_air_ra_chk_early_uses(d, dloc, uses, loc_map, ipos, errs):
    if (uses is None):
        return errs
    elif ((not al_num_eq(head(uses)[1], d)) and al_equal(loc_map.get(head(uses)[1]), dloc)):
        return xa_air_ra_chk_early_uses(d, dloc, tail(uses), loc_map, ipos, cons(
            ("interference: early-clobber def of vreg " + (str(d) + (" shares a use location at pos " + str(ipos)))),
            errs
        ))
    else:
        return xa_air_ra_chk_early_uses(d, dloc, tail(uses), loc_map, ipos, errs)

# Applies xa-air-ra-chk-early-uses to every early-clobber def.
def xa_air_ra_chk_early_interf(defs, uses, loc_map, ipos, errs):
    if (defs is None):
        return errs
    else:
        return xa_air_ra_chk_early_interf(tail(defs), uses, loc_map, ipos, (
            xa_air_ra_chk_early_uses(head(defs)[1], loc_map.get(head(defs)[1]), uses, loc_map, ipos, errs)
            if (al_eq(head(defs)[2], sym("early")) and (not (loc_map.get(head(defs)[1]) is None)))
            else errs
        ))

# List `ws` without `v`.
def xa_air_ra_chk_list_drop(ws, v, acc):
    if (ws is None):
        return acc
    elif al_num_eq(head(ws), v):
        return xa_air_ra_chk_list_drop(tail(ws), v, acc)
    else:
        return xa_air_ra_chk_list_drop(tail(ws), v, cons(head(ws), acc))

# Removes defs from the location occupancy map (going backward a def ends its vreg's liveness).
def xa_air_ra_chk_occ_kill(defs, occ, loc_map):
    if (defs is None):
        return occ
    else:
        d = head(defs)[1]
        loc = loc_map.get(d)
        ws = (None if (loc is None) else occ.get(loc))
        return xa_air_ra_chk_occ_kill(tail(defs), (
            occ
            if (ws is None)
            else (
                lambda ws1:
                    (map_del(occ, loc) if (ws1 is None) else map_put(occ, loc, ws1))
            )(xa_air_ra_chk_list_drop(ws, d, None))
        ), loc_map)

# Adds the vregs of `vids` (now live) to the occupancy map, reporting a location already held by a live vreg of another
# copy class; returns `(occ . errs)`.
def xa_air_ra_chk_occ_gen(vids, live, occ, loc_map, ccm, ipos, errs):
    if (vids is None):
        return cons(occ, errs)
    else:
        v = head(vids)
        loc = loc_map.get(v)
        if (loc is None):
            return xa_air_ra_chk_occ_gen(tail(vids), live, occ, loc_map, ccm, ipos, errs)
        else:
            ws = occ.get(loc)
            w = xa_air_ra_chk_occ_foe(ws, v, xa_air_ra_chk_cls(v, ccm), live, {}, ccm)
            occ1 = (occ if al_truthy(xa_air_ra_in_list_p(v, ws)) else map_put(occ, loc, cons(v, ws)))
            return xa_air_ra_chk_occ_gen(tail(vids), live, occ1, loc_map, ccm, ipos, (
                errs
                if (w is None)
                else cons(
                    ("interference: live vregs " + (str(w) + (" and " + (str(v) + (" share " + (format_sexp(loc) + (" at pos " + str(ipos)))))))),
                    errs
                )
            ))

# Use-operand vreg IDs of `opnds`.
def xa_air_ra_chk_opnd_vids(opnds, acc):
    if (opnds is None):
        return acc
    else:
        return xa_air_ra_chk_opnd_vids(tail(opnds), cons(head(opnds)[1], acc))

# Reports block parameters sharing a location with each other or with another vreg live at the block start.
def xa_air_ra_chk_param_interf(params, live, occ, loc_map, ccm, seen, bstart, errs):
    if (params is None):
        return errs
    else:
        p = head(params)
        loc = loc_map.get(p)
        w = (None if (loc is None) else xa_air_ra_chk_occ_foe(occ.get(loc), p, -1, live, {}, ccm))
        errs1 = (errs if (loc is None) else (cons(
            ("interference: two block parameters share " + (format_sexp(loc) + (" at pos " + str(bstart)))),
            errs
        ) if (loc in seen) else (cons(
            ("interference: block parameter " + (str(p) + (" overwrites live vreg " + (str(w) + (" in " + (format_sexp(loc) + (" at pos " + str(bstart)))))))),
            errs
        ) if (not (w is None)) else errs)))
        return xa_air_ra_chk_param_interf(tail(params), live, occ, loc_map, ccm, (seen if (loc is None) else map_put(seen, loc, True)), bstart, errs1)

# Reports locations holding two live vregs (pure copies of one value) across a call, safepoint, cold safepoint or
# clobbering instruction, where save plans, scrubs and GC root updates assume one vreg per location.
def xa_air_ra_chk_coloc(vids, live, occ, loc_map, ipos, errs):
    if (vids is None):
        return errs
    else:
        loc = loc_map.get(head(vids))
        return xa_air_ra_chk_coloc(tail(vids), live, occ, loc_map, ipos, (
            cons(
                ("interference: co-located copies live across pos " + (str(ipos) + (" in " + format_sexp(loc)))),
                errs
            )
            if ((not (loc is None)) and (xa_air_ra_chk_live_count(occ.get(loc), live, 0) > 1))
            else errs
        ))

# Checks one cold safepoint's save entries `((reg save-loc rk) ...)`: each register saved once and holding exactly one
# vreg live across the instruction (live after, not defined by it), of kind `rk`, so no save slot gets a stale value.
def xa_air_ra_chk_plan_ents(ents, dset, live, occ, vrep_m, seen, ipos, errs):
    if (ents is None):
        return errs
    else:
        reg = nth(0, head(ents))
        rk = nth(2, head(ents))
        ws = occ.get(reg)
        w = (head(ws) if pairp(ws) else None)
        bad = ("register saved twice" if (reg in seen) else ("saved register holds no single live-across vreg" if ((w is None) or (not (tail(ws) is None)) or (not (w in live)) or (w in dset)) else ("save kind differs from the live vreg's" if (not al_eq(xa_air_ra_rep_kind(vrep_m.get(w)), rk)) else None)))
        return xa_air_ra_chk_plan_ents(tail(ents), dset, live, occ, vrep_m, map_put(seen, reg, True), ipos, (
            errs
            if (bad is None)
            else cons(("cold-safepoint plan: " + (bad + (" (" + (str(reg) + (") at pos " + str(ipos)))))), errs)
        ))

# Locations of the `val` vregs among `vids` that are not defined by the instruction (live across an arena exit).
def xa_air_ra_chk_ae_live_locs(vids, dset, loc_map, vrep_m, m):
    if (vids is None):
        return m
    else:
        v = head(vids)
        loc = loc_map.get(v)
        return xa_air_ra_chk_ae_live_locs(tail(vids), dset, loc_map, vrep_m, (
            map_put(m, loc, True)
            if ((not (loc is None)) and
                (not (v in dset)) and
                al_eq(xa_air_ra_rep_kind(vrep_m.get(v)), sym("val")))
            else m
        ))

# Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
# non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
# caller-saved register; `plan-m` maps cold-safepoint positions to their save entries), precise interference, the
# save entries, and recording `ae-pos -> live val locations` at arena exits (using `abn-ctx` for exact suffix
# liveness when the block carries abnormal catch edges). Returns `(vec errs live occ ae-m)`.
def xa_air_ra_chk_precise_insts(minsts, i, blk_start, live, occ, loc_map, vrep_m, target, counted_p, all_caller, plan_m, ccm, ae_m, abn_ctx, errs):
    if (i < 0):
        return [errs, live, occ, ae_m]
    else:
        mi = al_vec_ref(minsts, i)
        ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))))
        fl = mi[4]
        tcall_p = (None if al_num_eq((fl & 3), 0) else xa_air_v_tailcall_op_p(mi[0]))
        csp_p = al_bool((not al_num_eq((fl & 256), 0)))
        sp_p = (
            al_bool((not al_truthy(tcall_p))) and
            (al_bool((not al_truthy(csp_p))) and al_bool((not al_num_eq((fl & 1), 0))))
        )
        call_p = (al_bool((not al_truthy(tcall_p))) and al_bool((not al_num_eq((fl & 2), 0))))
        clobs0 = mi[3]
        clobs = (all_caller if (al_truthy(call_p) or (al_truthy(sp_p) and (clobs0 is None))) else clobs0)
        defs = mi[2]
        uses = mi[1]
        dset = xa_air_ra_chk_live_gen(defs, {})
        special_p = (
            True
            if (not (clobs is None))
            else (
                sp_p
                if al_truthy(sp_p)
                else (
                    call_p
                    if al_truthy(call_p)
                    else (csp_p if al_truthy(csp_p) else al_bool((not al_num_eq((fl & 32), 0))))
                )
            )
        )
        errs1 = (
            errs
            if (not al_truthy(special_p))
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_air_ra_chk_coloc(map_keys(live), xa_air_ra_chk_live_kill(defs, live), occ, loc_map, ipos, __th_2)
                    )(xa_air_ra_chk_precise_vids(map_keys(live), dset, sp_p, call_p, csp_p, clobs, (plan_m.get(ipos) if al_truthy(csp_p) else None), loc_map, vrep_m, target, counted_p, ipos, __th_1))
            )(errs)
        )
        errs2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_air_ra_chk_early_interf(defs, uses, loc_map, ipos, __th_2)
                )(xa_air_ra_chk_def_interf(defs, dset, live, occ, loc_map, ccm, {}, ipos, __th_1))
        )(errs1)
        errs3 = (
            xa_air_ra_chk_plan_ents(plan_m.get(ipos), dset, live, occ, vrep_m, {}, ipos, errs2)
            if al_truthy(csp_p)
            else errs2
        )
        ae_m1 = (
            ae_m
            if al_num_eq((fl & 32), 0)
            else map_put(ae_m, ipos, (
                xa_air_ra_ae_exact_live_locs(nth(0, abn_ctx), nth(1, abn_ctx), i, nth(2, abn_ctx), nth(3, abn_ctx), loc_map, vrep_m)
                if (not (abn_ctx is None))
                else xa_air_ra_chk_ae_live_locs(map_keys(live), dset, loc_map, vrep_m, {})
            ))
        )
        live1 = xa_air_ra_chk_live_kill(defs, live)
        live2 = xa_air_ra_chk_live_gen(uses, live1)
        og = xa_air_ra_chk_occ_gen(xa_air_ra_chk_opnd_vids(uses, None), live2, xa_air_ra_chk_occ_kill(defs, occ, loc_map), loc_map, ccm, ipos, errs3)
        return xa_air_ra_chk_precise_insts(minsts, al_wrap((i - 1)), blk_start, live2, head(og), loc_map, vrep_m, target, counted_p, all_caller, plan_m, ccm, ae_m1, abn_ctx, tail(og))

# Independent hole-aware crossing and interference check over every block (live-in/live-out sets from the shared
# liveness solver and `cstk-in` for exact post-arena-exit suffix liveness); returns `(errs . ae-m)`.
def xa_air_ra_chk_precise_blks(ord, blks, blk_spans, live_in, live_out, cstk_in, loc_map, vrep_m, target, counted_p, plan_m, ccm, ae_m, errs):
    if (ord is None):
        return cons(errs, ae_m)
    else:
        bid = head(ord)
        bs = blk_spans.get(bid)
        blk = al_vec_ref(blks, bid)
        minsts = blk[4]
        lo = (al_vec_ref(live_out, bid) if (bid < al_len(live_out)) else None)
        if (bs is None):
            return xa_air_ra_chk_precise_blks(tail(ord), blks, blk_spans, live_in, live_out, cstk_in, loc_map, vrep_m, target, counted_p, plan_m, ccm, ae_m, errs)
        else:
            live0 = xa_air_ra_wl_set_loop(lo, {})
            og = xa_air_ra_chk_occ_gen(lo, live0, {}, loc_map, ccm, tail(bs), errs)
            abn_ctx = ([blks, bid, live_in, cstk_in] if al_truthy(xa_air_ra_mblk_has_norm_succs_p(blk)) else None)
            r = xa_air_ra_chk_precise_insts(minsts, al_wrap((al_len(minsts) - 1)), head(bs), live0, head(og), loc_map, vrep_m, target, counted_p, xa_air_ra_tgt_all_caller(target), plan_m, ccm, ae_m, abn_ctx, tail(og))
            errs1 = xa_air_ra_chk_param_interf(blk[3], r[1], r[2], loc_map, ccm, {}, head(bs), r[0])
            return xa_air_ra_chk_precise_blks(tail(ord), blks, blk_spans, live_in, live_out, cstk_in, loc_map, vrep_m, target, counted_p, plan_m, ccm, r[3], errs1)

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
        bad = ("saved register not caller-saved" if (not (stringp(reg) and
            (al_truthy(xa_air_ra_tgt_is_scratch_p(target, reg)) or
                al_truthy(xa_air_ra_tgt_is_fp_p(target, reg))))) else ("shared save slot" if (sl in seen) else ("save slot owned by a vreg" if (sl in owned_m) else ((
            None
            if (al_truthy(xa_air_ra_gc_slot_p(sl)) and (nth(1, sl) >= gc_floor) and (nth(1, sl) < n_gc_slots))
            else "val save outside the GC save area"
        ) if al_eq(rk, sym("val")) else (None if (al_truthy(xa_air_ra_raw_slot_p(sl)) and (nth(1, sl) >= 0)) else "raw save not in a raw slot")))))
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
    elif (al_truthy(xa_air_ra_raw_slot_p(nth(1, head(pairs)))) and
        (not (nth(1, nth(1, head(pairs))) in m))):
        return xa_air_ra_chk_pairs_raw_sizes(tail(pairs), map_put(m, nth(1, nth(1, head(pairs))), 8))
    else:
        return xa_air_ra_chk_pairs_raw_sizes(tail(pairs), m)

# Collects every stack slot location assigned to a vreg.
def xa_air_ra_chk_owned_slots(vregs, i, n, loc_map, m):
    if (i >= n):
        return m
    else:
        loc = loc_map.get((al_vec_ref(vregs, i))[0])
        return xa_air_ra_chk_owned_slots(vregs, al_wrap((i + 1)), n, loc_map, (map_put(m, loc, True) if al_truthy(xa_air_ra_any_slot_p(loc)) else m))

# One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index).
def xa_air_ra_chk_gc_floor(vregs, i, n, loc_map, floor):
    if (i >= n):
        return floor
    else:
        loc = loc_map.get((al_vec_ref(vregs, i))[0])
        return xa_air_ra_chk_gc_floor(vregs, al_wrap((i + 1)), n, loc_map, (
            al_wrap((nth(1, loc) + 1))
            if (al_truthy(xa_air_ra_gc_slot_p(loc)) and (nth(1, loc) >= floor))
            else floor
        ))

# Indexes a save plan by position.
def xa_air_ra_chk_plan_map(plan, m):
    if (plan is None):
        return m
    else:
        return xa_air_ra_chk_plan_map(tail(plan), map_put(m, head(head(plan)), tail(head(plan))))

# Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs.
# Post-RA soundness checker entry point. The arena region pass refuses an ambiguous function by raising, which
# must not escape a verifier whose contract is `(ok-p errs)`, so that case is reported here as an ordinary error.
def xa_air_ra_check_result(mfn, target, res):
    pr = xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(mfn))
    bid = nth(2, pr)
    if (bid is None):
        return xa_air_ra_check_result_core(mfn, target, res, pr)
    else:
        return [None, [("arena-cfg ambiguous region stack at block " + str(bid))]]

# Full post-RA soundness check of one allocation, reached once the arena region CFG probe `pr` is unambiguous.
def xa_air_ra_check_result_core(mfn, target, res, pr):
    order = xa_air_ra_lin_order(mfn)
    liv = xa_air_ra_liveness(mfn, order, 0)
    errs0 = (["liveness worklist truncated before fixpoint"] if (not (nth(3, liv) is None)) else None)
    ivinfo = xa_air_ra_build_intervals(mfn, order, nth(0, liv), nth(1, liv))
    ivs = xa_air_ra_ivinfo_ivs(ivinfo)
    clob_map = xa_air_ra_build_clob_map(target, xa_air_ra_ivinfo_safepoints(ivinfo), xa_air_ra_ivinfo_calls(ivinfo), xa_air_ra_ivinfo_clobbers(ivinfo))
    vregs = mfn[2]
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
    has_catch = al_bool((not (mfn[5] is None)))
    has_sp = (
        True
        if (not (mfn[4] is None))
        else (
            True
            if (not (xa_air_ra_ivinfo_safepoints(ivinfo) is None))
            else (True if (not (xa_air_ra_ivinfo_csps(ivinfo) is None)) else has_catch)
        )
    )
    errs1 = (xa_air_ra_chk_saved_root_slots_order(saved_roots, 0, errs0) if al_truthy(counted_p) else (cons("uncounted frame must have n-gc-slots = 0", errs0) if (not al_num_eq(n_gc_slots, 0)) else errs0))
    errs2 = (
        cons("safepointing/catch function must have counted frame", errs1)
        if (al_truthy(has_sp) and (not al_truthy(counted_p)))
        else errs1
    )
    errs3 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_air_ra_chk_all_present(xa_air_ra_tgt_fpsave(target), saved_fp_m, "has-catch fpsave", __th_3)
                        )(xa_air_ra_chk_all_present(xa_air_ra_tgt_rawsave(target), saved_raw_m, "has-catch rawsave", __th_2))
                )(xa_air_ra_chk_all_present(xa_air_ra_tgt_root(target), saved_root_m, "has-catch root", __th_1))
        )(errs2)
        if al_truthy(has_catch)
        else errs2
    )
    errs4 = (
        cons("loc-vec length mismatch", errs3)
        if ((not vecp(loc_vec)) or (not al_num_eq(al_len(loc_vec), nv)))
        else xa_air_ra_chk_loc_vec(vregs, 0, nv, loc_vec, loc_map, errs3)
    )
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
    errs6 = (
        cons(("raw-bytes not aligned to " + str(eff_align)), errs5)
        if (not al_num_eq((raw_bytes % eff_align), 0))
        else errs5
    )
    errs7 = (
        cons(("raw-bytes too small: " + (str(raw_bytes) + (" < " + str(req_raw)))), errs6)
        if (raw_bytes < req_raw)
        else errs6
    )
    errs8 = (
        cons("total-frame-bytes smaller than hdr+gc+raw", errs7)
        if (tot_bytes < al_wrap((hdr_gc_bytes + raw_bytes)))
        else errs7
    )
    errs9 = (
        cons("A64 total frame bytes not 16-byte aligned", errs8)
        if (al_num_eq(align, 16) and (not al_num_eq((tot_bytes % 16), 0)))
        else errs8
    )
    errs10 = (
        cons("A64 counted GC area not 16-byte aligned", errs9)
        if (al_num_eq(align, 16) and al_truthy(counted_p) and (not al_num_eq((hdr_gc_bytes % 16), 0)))
        else errs9
    )
    errs11 = xa_air_ra_chk_all_buckets(map_keys(buckets), buckets, xa_air_ra_chk_adj_blks(mfn[3], 0, al_len(mfn[3]), {}), errs10)
    errs12 = xa_air_ra_chk_moves_flags(xa_air_ra_res_moves(res), xa_air_ra_ivinfo_flag_ranges(ivinfo), errs11)
    errs13 = xa_air_ra_chk_flag_clobs(xa_air_ra_ivinfo_flag_clobs(ivinfo), errs12)
    mv_map = xa_air_ra_chk_index_moves(xa_air_ra_res_moves(res), {})
    errs14 = xa_air_ra_chk_constraints_blks(mfn[3], order, xa_air_ra_ivinfo_blk_spans(ivinfo), loc_map, mv_map, errs13)
    errs15 = xa_air_ra_chk_parcopies(xa_air_ra_res_parcopies(res), errs14)
    plan = xa_air_ra_res_save_plan(res)
    owned_m = xa_air_ra_chk_owned_slots(vregs, 0, nv, loc_map, {})
    gc_floor = xa_air_ra_chk_gc_floor(vregs, 0, nv, loc_map, k_roots)
    acfg_id_map = nth(0, pr)
    acfg_arena_in = nth(1, pr)
    acfg_cstk_in = nth(3, pr)
    prec = xa_air_ra_chk_precise_blks(order, mfn[3], xa_air_ra_ivinfo_blk_spans(ivinfo), nth(0, liv), nth(1, liv), acfg_cstk_in, loc_map, xa_air_ra_build_vrep_map(vregs, 0, nv, {}), target, counted_p, xa_air_ra_chk_plan_map(plan, {}), xa_air_ra_chk_cc_roots(mfn, order), {}, errs15)
    errs16a = xa_air_ra_chk_arena_exits(xa_air_ra_ivinfo_arena_exits(ivinfo), xa_air_ra_res_scrub_plan(res), ivs, loc_map, target, tail(prec), head(prec))
    errs16 = (
        errs16a
        if al_num_eq(al_len(acfg_id_map), 0)
        else xa_air_ra_chk_arena_cfg_blks(order, xa_air_ra_mfn_blks(mfn), al_len(xa_air_ra_mfn_blks(mfn)), acfg_id_map, acfg_arena_in, acfg_cstk_in, errs16a)
    )
    errs18 = xa_air_ra_chk_save_plan(plan, -1, xa_air_ra_wl_set_loop(xa_air_ra_csp_positions(order, mfn[3], xa_air_ra_ivinfo_blk_spans(ivinfo), None), {}), gc_floor, n_gc_slots, owned_m, target, errs16)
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
            return xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, None, cons(
                xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(live_val, sym("any"))], [xa_air_ra_mk_def(vid, sym("any"))], None, 33),
                acc
            ))
        elif ((not al_truthy(in_arena)) and (acc is None) and al_num_eq((bid % 10), 4)):
            return xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, True, cons(
                xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(live_val, sym("any"))], [xa_air_ra_mk_def(vid, sym("any"))], None, 1),
                cons(xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16), acc)
            ))
        elif al_equal(rep, "val"):
            is_call = al_bool(al_num_eq((idx % 5), 0))
            is_sp = al_bool(al_num_eq((idx % 3), 0))
            return xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, in_arena, cons(
                xa_air_ra_mk_minst(("call" if al_truthy(is_call) else ("h.cons" if al_truthy(is_sp) else "h.car")), [xa_air_ra_mk_use(live_val, sym("any"))], [xa_air_ra_mk_def(vid, sym("any"))], None, (3 if al_truthy(is_call) else (1 if al_truthy(is_sp) else 0))),
                acc
            ))
        elif al_equal(rep, "i64"):
            is_fdef = (al_bool(al_num_eq((bid % 10), 4)) if al_truthy(is_last) else None)
            return xa_air_ra_gen_blk_insts(rest, live_val, vid, live_f64, live_simd, bid, in_arena, cons(
                xa_air_ra_mk_minst(("l.add.ovf" if al_truthy(is_fdef) else "l.add"), [xa_air_ra_mk_use(live_i64, sym("any"))], [xa_air_ra_mk_def(vid, sym("any"))], None, (4 if al_truthy(is_fdef) else 0)),
                acc
            ))
        elif al_equal(rep, "f64"):
            return xa_air_ra_gen_blk_insts(rest, live_val, live_i64, vid, live_simd, bid, in_arena, cons(
                xa_air_ra_mk_minst("l.fadd", [xa_air_ra_mk_use(live_f64, sym("fp"))], [xa_air_ra_mk_def(vid, sym("fp"))], None, 0),
                acc
            ))
        else:
            return xa_air_ra_gen_blk_insts(rest, live_val, live_i64, live_f64, vid, bid, in_arena, cons(
                xa_air_ra_mk_minst("v.add", [xa_air_ra_mk_use(live_simd, sym("fp"))], [xa_air_ra_mk_def(vid, sym("fp"))], None, 0),
                acc
            ))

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
        is_loop_hdr = (
            al_bool((not al_truthy(is_entry))) and
            (al_bool(al_num_eq(mod10, 2)) and al_bool((rem_blks >= 3)))
        )
        is_loop_body = (al_bool((not al_truthy(is_entry))) and (al_bool(al_num_eq(mod10, 3)) and al_bool((bid >= 3))))
        is_diamond_split = (
            al_bool((not al_truthy(is_entry))) and
            (al_bool(al_num_eq(mod10, 4)) and al_bool((rem_blks >= 4)))
        )
        is_diamond_join = (al_bool((not al_truthy(is_entry))) and al_bool(al_num_eq(mod10, 7)))
        is_cold = (
            al_bool((not al_truthy(is_entry))) and
            (al_bool(al_num_eq(mod10, 9)) and al_bool((al_wrap((bid + 1)) < n_blks)))
        )
        n_params = (4 if al_truthy(is_entry) else (2 if (al_truthy(is_loop_hdr) or al_truthy(is_diamond_join)) else 0))
        n_body = xa_air_ra_max2(2, al_wrap((vpb - n_params)))
        pvids = xa_air_ra_gen_vid_list(next_vid, n_params, None)
        bvids = xa_air_ra_gen_vid_list(al_wrap((next_vid + n_params)), n_body, None)
        p_vregs = ([
            xa_air_ra_mk_vreg(nth(0, pvids), "p_val", "val"),
            xa_air_ra_mk_vreg(nth(1, pvids), "p_i64", "i64"),
            xa_air_ra_mk_vreg(nth(2, pvids), "p_f64", "f64"),
            xa_air_ra_mk_vreg(nth(3, pvids), "p_simd", "simd")
        ] if al_truthy(is_entry) else ([
            xa_air_ra_mk_vreg(nth(0, pvids), ("p" + str(nth(0, pvids))), "val"),
            xa_air_ra_mk_vreg(nth(1, pvids), ("p" + str(nth(1, pvids))), "val")
        ] if al_num_eq(n_params, 2) else None))
        b_vregs = xa_air_ra_gen_blk_vregs(al_wrap((next_vid + n_params)), n_body, bid, None)
        lv0 = (nth(0, pvids) if al_truthy(is_entry) else (nth(0, pvids) if al_num_eq(n_params, 2) else live_val))
        li0 = (nth(1, pvids) if al_truthy(is_entry) else live_i64)
        lf0 = (nth(2, pvids) if al_truthy(is_entry) else live_f64)
        ls0 = (nth(3, pvids) if al_truthy(is_entry) else live_simd)
        in_arena0 = al_bool(al_num_eq(mod10, 7))
        body_insts = xa_air_ra_gen_blk_insts(bvids, lv0, li0, lf0, ls0, bid, in_arena0, None)
        last_bvid = nth(al_wrap((n_body - 1)), bvids)
        ret_inst = (
            [xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(lv0, sym("any"))], None, None, 0)]
            if al_num_eq(al_wrap((bid + 1)), n_blks)
            else [xa_air_ra_mk_minst(("br" if al_truthy(is_diamond_split) else "jump"), [xa_air_ra_mk_use(last_bvid, sym("any"))], None, None, (8 if al_truthy(is_diamond_split) else 0))]
        )
        minsts = xa_append_fast(body_insts, ret_inst)
        next_bid = al_wrap((bid + 1))
        succs = (None if al_num_eq(next_bid, n_blks) else ([al_wrap((bid - 1)), next_bid] if al_truthy(is_loop_body) else ([next_bid, al_wrap((bid + 2))] if al_truthy(is_diamond_split) else ([al_wrap((bid + 2))] if (al_num_eq(mod10, 5) and (al_wrap((bid + 2)) < n_blks)) else [next_bid]))))
        ecs = ((
            lambda hdr_p0:
                (
                    lambda hdr_p1:
                        [[al_wrap((bid - 1)), [cons(hdr_p0, hdr_p1), cons(hdr_p1, hdr_p0)]]]
                )(al_wrap((hdr_p0 + 1)))
        )(al_wrap((next_vid - vpb))) if al_truthy(is_loop_body) else ((
            lambda np0:
                (lambda np1: [[next_bid, [cons(np0, lv0), cons(np1, lv0)]]])(al_wrap((np0 + 1)))
        )(al_wrap((next_vid + al_wrap((n_params + n_body))))) if (al_num_eq((next_bid % 10), 2) and (al_wrap((next_bid + 3)) <= n_blks)) else ((
            lambda np0:
                (lambda np1: [[next_bid, [cons(np0, lv0), cons(np1, lv0)]]])(al_wrap((np0 + 1)))
        )(al_wrap((next_vid + al_wrap((n_params + n_body))))) if (al_num_eq((next_bid % 10), 7) and (next_bid < n_blks)) else ((
            lambda np0:
                (lambda np1: [[al_wrap((bid + 2)), [cons(np0, lv0), cons(np1, lv0)]]])(al_wrap((np0 + 1)))
        )(al_wrap((next_vid + al_wrap((n_params + al_wrap((n_body + vpb))))))) if (al_num_eq(mod10, 5) and
            (al_wrap((bid + 2)) < n_blks) and
            al_num_eq((al_wrap((bid + 2)) % 10), 7)) else None))))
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

# `v[i] = l.val.bits v[i-1]` for i in [i, n] (the copy chain of xa-air-ra-cc-chain-mfn), in order.
def xa_air_ra_cc_chain_insts(i, n, acc):
    if (i > n):
        return reverse(acc)
    else:
        return xa_air_ra_cc_chain_insts(al_wrap((i + 1)), n, cons(
            xa_air_ra_mk_minst("l.val.bits", [xa_air_ra_mk_use(al_wrap((i - 1)), sym("any"))], [xa_air_ra_mk_def(i, sym("any"))], None, 0),
            acc
        ))

# Vregs `0..n` of the copy-chain test function.
def xa_air_ra_cc_chain_vregs(i, n, acc):
    if (i > n):
        return reverse(acc)
    else:
        return xa_air_ra_cc_chain_vregs(al_wrap((i + 1)), n, cons(xa_air_ra_mk_vreg(i, ("c" + number_to_string(i)), "i64"), acc))

# Two-block function whose entry chains `n` pure copies off parameter 0 (each copy's class root lies one hop further
# away), the exit returning the last copy and the parameter: copy classes deeper than 64 hops must fall back to
# singletons in both the allocator and the checker.
def xa_air_ra_cc_chain_mfn(n):
    return xa_air_ra_mk_mfn("cc_chain", xa_air_list_to_vec(xa_air_ra_cc_chain_vregs(0, n, None)), xa_air_list_to_vec(
        [
            xa_air_ra_mk_mblk(0, "entry", None, [0], xa_air_list_to_vec(
                xa_append_fast(
                    xa_air_ra_cc_chain_insts(1, n, None),
                    [xa_air_ra_mk_minst("jump", None, None, None, 0)]
                )
            ), [1], None),
            xa_air_ra_mk_mblk(1, "exit", None, None, xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(n, sym("any")), xa_air_ra_mk_use(0, sym("any"))], None, None, 0)]), None, None)
        ]
    ), None, None, None)

# True when the full allocation of the `n`-copy chain passes the checker on `target`.
def xa_air_ra_cc_chain_ok_p(n, target):
    mfn = xa_air_ra_cc_chain_mfn(n)
    return al_bool((not (nth(0, xa_air_ra_check_result(mfn, target, xa_air_ra_allocate(mfn, target))) is None)))

# Compare both root walkers directly so the test cannot take the sparse dispatch in both arms.
# local
def xa_air_ra_ccd_parity_p(cand, ds, defs, n, expected):
    cnt = xa_air_ra_ccd_count(defs, n, xa_air_ra_ccd_want(ds, cand, ([-1] * n)))
    links = xa_air_ra_ccd_links(ds, cand, cnt, ([-1] * n))
    dense = xa_air_ra_sort_car(xa_air_ra_ccd_roots(ds, links, None))
    sparse_cnt = xa_air_ra_cc_count_list(defs, xa_air_ra_cc_want(ds, cand, {}))
    sparse = xa_air_ra_sort_car(xa_air_ra_cc_roots_loop(ds, cand, sparse_cnt, None))
    return (al_equal(dense, sparse) and al_equal(dense, expected))

# Build a chain rooted at 0. The 64th copy qualifies and the 65th must not get a root event.
# local
def xa_air_ra_ccd_test_chain(d: int, cand, ds, expected):
    if al_num_eq(d, 0):
        return xa_air_ra_ccd_parity_p(cand, ds, cons(0, ds), 66, expected)
    else:
        return xa_air_ra_ccd_test_chain(al_wrap((d - 1)), map_put(cand, d, al_wrap((d - 1))), cons(d, ds), (cons(cons(d, 0), expected) if (d <= 64) else expected))

# Exercise the hop boundary, a cycle, and links with redefined or missing sources.
# local
def xa_air_ra_ccd_test_p():
    return (
        xa_air_ra_ccd_parity_p({0: 1, 1: 2, 2: 3, 3: 4, 4: 5, 6: 7, 7: 6, 8: 9}, [0, 1, 2, 3, 4, 6, 7, 8], [0, 1, 2, 3, 4, 5, 5, 6, 7, 8], 10, [cons(0, 4), cons(1, 4), cons(2, 4), cons(3, 4)])
        if al_truthy(xa_air_ra_ccd_test_chain(65, {}, None, None))
        else None
    )

# Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics.
def xa_air_ra_bench_run(mfn, target):
    r_full = xa_air_ra_allocate(mfn, target)
    c_full = xa_air_ra_check_result(mfn, target, r_full)
    r_fast = xa_air_ra_allocate_fast(mfn, target)
    c_fast = xa_air_ra_check_result(mfn, target, r_fast)
    return [
        nth(0, c_full),
        nth(0, c_fast),
        al_len(mfn[2]),
        al_len(mfn[3]),
        xa_air_ra_res_n_gc_slots(r_full),
        xa_air_ra_res_n_gc_slots(r_fast),
        xa_air_ra_res_raw_bytes(r_full),
        xa_air_ra_count_parcopy_movs(xa_air_ra_res_parcopies(r_full), 0),
        nth(1, c_full),
        nth(1, c_fast)
    ]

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
    elif (pairp(head(movs)) and
        al_eq(head(head(movs)), sym("mov")) and
        al_truthy(xa_air_ra_parcopy_slot_p(nth(1, head(movs)))) and
        al_truthy(xa_air_ra_parcopy_slot_p(nth(2, head(movs))))):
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
        return (
            xa_air_ra_sim_verify_copies(copies, init_env, end_env)
            if al_truthy(xa_air_ra_sim_no_mem2mem(movs))
            else None
        )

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

# Self-test: the chain links c1..cN (l.i64.to.ptr / l.ptr.to.i64 alternately, each copying the previous) from `i`.
def xa_air_ra_chain_insts(i, n, acc):
    if (i > n):
        return acc
    else:
        return xa_air_ra_chain_insts(al_wrap((i + 1)), n, (acc + ("(= (c" + (str(i) + ((" ptr) (l.i64.to.ptr " if al_num_eq((i & 1), 1) else " i64) (l.ptr.to.i64 ") + (("x" if al_num_eq(i, 1) else ("c" + str(al_wrap((i - 1))))) + ")) "))))))

# Self-test: AIR source of a function chaining `n` pure re-typing copies of its parameter `x`, with `x` and the last
# link both live at the end (every link overlaps `x`, so copy classes decide whether a link may share its register).
def xa_air_ra_chain_src(n):
    return ("(func copy_chain ((x i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((x i64)) " + (xa_air_ra_chain_insts(1, n, "") + ((
        ("(= (s i64) (l.add x c" + (str(n) + ")) "))
        if al_num_eq((n & 1), 0)
        else ("(= (r i64) (l.load (type i64) c" + (str(n) + " (i 0))) (= (s i64) (l.add x r)) "))
    ) + "(ret s)))")))

# Self-test: true when every interval's copy class (allocator) equals the checker's class of its vreg.
def xa_air_ra_chain_cls_agree_p(ivs, ccm):
    if (ivs is None):
        return True
    elif al_num_eq(xa_air_ra_iv_class(head(ivs)), xa_air_ra_chk_cls(head(ivs)[0], ccm)):
        return xa_air_ra_chain_cls_agree_p(tail(ivs), ccm)
    else:
        return None

# Self-test: a copy chain of `n` links allocates and passes the post-RA check on `target` (full and fast allocators),
# and the allocator's copy classes equal the checker's (both stop a chain at 64 hops).
def xa_air_ra_chain_check(n, target):
    fn = tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_air_ra_chain_src(n)))))
    mfn = xa_air_ra_from_air_fn(fn, target)
    res = xa_air_ra_allocate(mfn, target)
    fast = xa_air_ra_allocate_fast(mfn, target)
    return (
        (
            xa_air_ra_chain_cls_agree_p(xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(res)), xa_air_ra_chk_cc_roots(mfn, xa_air_ra_res_order(res)))
            if al_truthy(nth(0, xa_air_ra_check_result(mfn, target, fast)))
            else None
        )
        if al_truthy(nth(0, xa_air_ra_check_result(mfn, target, res)))
        else None
    )

# Reuses a spill home for disjoint intervals but not for a touching interval; traced and raw homes never alias.
def xa_air_ra_spill_homes_test():
    gc0 = [0, "val", 0, 2]
    raw0 = [1, "i64", 1, 2]
    gc1 = [2, "val", 2, 4]
    gc2 = [3, "val", 3, 4]
    simd0 = [4, "simd", 3, 4]
    st = [{}, None, [gc1, simd0, gc2, raw0, gc0], None, 0]
    homes = xa_air_ra_lx_spill_homes(st, True)
    locs = homes[0]
    return (
        al_bool(al_num_eq(homes[1], 2)) and
        (
            al_bool(al_num_eq(homes[2], 1)) and
            (
                al_bool(al_num_eq(homes[3].get(0), 16)) and
                (
                    al_equal(locs.get(0), locs.get(3)) and
                    (
                        al_bool((not al_equal(locs.get(0), locs.get(2)))) and
                        (al_equal(locs.get(1), locs.get(4)) and al_bool((not al_equal(locs.get(0), locs.get(1)))))
                    )
                )
            )
        )
    )

# Builds a synthetic `nv`-vreg 3-block diamond/loop MIR function to verify multi-word bitmask liveness equals general.
def xa_air_ra_mk_liv_test_vregs(i, nv, acc):
    if (i >= nv):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_ra_mk_liv_test_vregs(al_wrap((i + 1)), nv, cons(xa_air_ra_mk_vreg(i, ("v" + str(i)), "i64"), acc))

# Verifies `xa-air-ra-liveness` matches `xa-air-ra-liveness-general` identically for `nv` vregs (covering 120- and 240-bit paths).
def xa_air_ra_liv_multi_ok_p(nv):
    hi = al_wrap((nv - 1))
    mid = al_wrap((nv // 2))
    b0 = xa_air_ra_mk_mblk(0, "entry", None, [0], xa_air_list_to_vec(
        [
            xa_air_ra_mk_minst("l.add", [xa_air_ra_mk_use(0, sym("any"))], [xa_air_ra_mk_def(mid, sym("any"))], None, 0),
            xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(mid, sym("any"))], None, None, 0)
        ]
    ), [1, 2], None)
    b1 = xa_air_ra_mk_mblk(1, "loop", None, [1], xa_air_list_to_vec(
        [
            xa_air_ra_mk_minst("l.add", [xa_air_ra_mk_use(1, sym("any")), xa_air_ra_mk_use(mid, sym("any"))], [xa_air_ra_mk_def(hi, sym("any"))], None, 0),
            xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(hi, sym("any"))], None, None, 0)
        ]
    ), [1, 2], [[1, [cons(1, hi)]]])
    b2 = xa_air_ra_mk_mblk(2, "done", None, None, xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(hi, sym("any"))], None, None, 0)]), None, None)
    mfn = xa_air_ra_mk_mfn("liv_multi", xa_air_ra_mk_liv_test_vregs(0, nv, None), [b0, b1, b2], None, None, None)
    ord = [0, 1, 2]
    lbm = xa_air_ra_liveness(mfn, ord, 0)
    lgn = xa_air_ra_liveness_general(mfn, ord, 0)
    return (al_equal(nth(0, lbm), nth(0, lgn)) and al_equal(nth(1, lbm), nth(1, lgn)))

# A clobber-only point inside a range is still interesting even when it clobbers only a reserved register.
def xa_air_ra_compact_crossing_test(target):
    clobs = [cons(2, xa_air_ra_tgt_reserved(target))]
    xpc = xa_air_ra_xp_context(None, None, clobs, None)
    xq = xa_air_ra_xq_context(xpc, xa_air_ra_build_clob_map(target, None, None, clobs), target, 4)
    next = xq[5]
    kinds = xq[2]
    masks = xq[3]
    return (
        al_equal(xa_air_ra_xq_ranges([cons(0, 4)], next, kinds, masks, 0, 0), cons(8, 0)) and
        al_bool((xa_air_ra_xq_ranges([cons(2, 4)], next, kinds, masks, 0, 0) is None))
    )

# The `(ae-pos res-vids closing-rid)` descriptor of the arena exit that closes region `rid`, for self-tests.
def xa_air_ra_ae_with_rid(aes, rid):
    if (aes is None):
        return None
    elif al_equal(nth(2, head(aes)), rid):
        return head(aes)
    else:
        return xa_air_ra_ae_with_rid(tail(aes), rid)

# True when the scrub plan of arena exit `ae` covers the allocated location of every vreg id in `vids`, which is
# how a self-test asserts that a dead arena-born root is actually zeroed before the region is rewound.
def xa_air_ra_ae_scrubs_p(res, ae, vids):
    entry = xa_air_ra_chk_ae_find(nth(0, ae), xa_air_ra_res_scrub_plan(res))
    if (entry is None):
        return None
    else:
        return xa_air_ra_ae_scrubs_locs_p(xa_air_ra_res_loc_map(res), nth(1, entry), vids)

# Tail-recursive membership half of the arena-exit scrub assertion over a vreg id list.
def xa_air_ra_ae_scrubs_locs_p(loc_map, locs, vids):
    if (vids is None):
        return True
    elif (loc_map.get(head(vids)) is None):
        return None
    elif (not al_truthy(xa_air_ra_in_list_p(loc_map.get(head(vids)), locs))):
        return None
    else:
        return xa_air_ra_ae_scrubs_locs_p(loc_map, locs, tail(vids))

# The cold handler block `hnd` (id `bid`) of the arena-edge fixtures, jumping to block `succ`.
def xa_air_ra_arena_edge_hnd(bid, succ):
    return xa_air_ra_mk_mblk_h(bid, "hnd", True, True, None, [xa_air_ra_mk_minst("jump", None, None, None, 0)], [succ], None)

# The returning exit block (id `bid`) of the arena-edge fixtures.
def xa_air_ra_arena_edge_ret(bid):
    return xa_air_ra_mk_mblk(bid, "exit", None, None, [xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None)

# An arena-edge fixture `(mfn . blamed-block)` over `blocks`, with two spare val vregs.
def xa_air_ra_arena_edge_mfn(nm, blocks, blame):
    return cons(
        xa_air_ra_mk_mfn(nm, xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "ev0", "val"), xa_air_ra_mk_vreg(1, "ev1", "val")]), xa_air_list_to_vec(blocks), True, True, None),
        blame
    )

# Hand-built MIR functions probing which edges into a snapshot-seeded handler `hnd` the region checks compare, as
# `(mfn . blamed-block)` (nil: accepted); each block lists its normal successors, the rest of its successors being
# abnormal catch edges. `"diamond"` and `"loop"` jump into `hnd` normally (one arm, one back edge) after its frame
# closed, `"open"` jumps in from inside the frame from a block with no call, `"reenter"` unwinds to `hnd` and then
# jumps there after closing the frame and opening a region, `"unreached"` merges two stacks into a handler only an
# unreachable `h.catch.enter` names, and `"m3"` / `"m4"` jump into `hnd` from inside its own open frame after
# opening a region (with and without a call). Accepted: `"closed"` unwinds from a block that closes the frame with
# the handler's stack restored, `"m1"` opens a region around the whole frame in one block, and `"m2"` opens a region
# after closing the frame, so each unwind edge's block exit stack differs from the handler's snapshot.
def xa_air_ra_arena_edge_fixture(which):
    ce = xa_air_ra_mk_minst("h.catch.enter", None, None, None, 65)
    cx = xa_air_ra_mk_minst("h.catch.exit", None, None, None, 129)
    ae = xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16)
    ax = xa_air_ra_mk_minst("h.arena.exit", None, None, None, 33)
    call = xa_air_ra_mk_minst("call", None, None, None, 3)
    jmp = xa_air_ra_mk_minst("jump", None, None, None, 0)
    br = xa_air_ra_mk_minst("br", None, None, None, 0)
    if al_equal(which, "diamond"):
        return xa_air_ra_arena_edge_mfn("arena_edge_diamond", [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, [ce, call, cx, br], [1, 2, 3], [1, 2], None, [cons(0, 3)]),
            xa_air_ra_mk_mblk(1, "left", None, None, [ae, jmp], [3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, [jmp], [4], None),
            xa_air_ra_arena_edge_hnd(3, 4),
            xa_air_ra_arena_edge_ret(4)
        ], 3)
    elif al_equal(which, "loop"):
        return xa_air_ra_arena_edge_mfn("arena_edge_loop", [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, [ce, call, cx, jmp], [1, 2], [2], None, [cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_mk_mblk(2, "body", None, None, [ae, call, br], [1, 3], None),
            xa_air_ra_arena_edge_ret(3)
        ], 1)
    elif al_equal(which, "open"):
        return xa_air_ra_arena_edge_mfn("arena_edge_open", [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, [ce, br], [1, 2, 3], [1, 2], None, [cons(0, 3)]),
            xa_air_ra_mk_mblk(1, "left", None, None, [ae, jmp], [3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, [cx, jmp], [4], None),
            xa_air_ra_arena_edge_hnd(3, 4),
            xa_air_ra_arena_edge_ret(4)
        ], 3)
    elif al_equal(which, "reenter"):
        return xa_air_ra_arena_edge_mfn("arena_edge_reenter", [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, [ce, call, cx, ae, jmp], [1], [1], None, [cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_arena_edge_ret(2)
        ], 1)
    elif al_equal(which, "unreached"):
        return xa_air_ra_arena_edge_mfn("arena_edge_unreached", [
            xa_air_ra_mk_mblk(0, "entry", None, None, [br], [1, 2], None),
            xa_air_ra_mk_mblk(1, "left", None, None, [ae, jmp], [3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, [jmp], [3], None),
            xa_air_ra_mk_mblk_h(3, "hnd", True, True, None, [xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None),
            xa_air_ra_mk_mblk_hn(4, "dead", None, None, None, [ce, jmp], [3], [3], None, [cons(0, 3)])
        ], 3)
    elif al_equal(which, "m3"):
        return xa_air_ra_arena_edge_mfn("arena_edge_m3", [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, [ce, ae, call, jmp], [1], [1], None, [cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_arena_edge_ret(2)
        ], 1)
    elif al_equal(which, "m4"):
        return xa_air_ra_arena_edge_mfn("arena_edge_m4", [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, [ce, ae, jmp], [1], [1], None, [cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_arena_edge_ret(2)
        ], 1)
    elif al_equal(which, "m1"):
        return xa_air_ra_arena_edge_mfn("arena_edge_m1", [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, [ae, ce, call, cx, ax, jmp], [1, 2], [2], None, [cons(1, 1)]),
            xa_air_ra_mk_mblk_h(1, "hnd", True, True, None, [ax, jmp], [2], None),
            xa_air_ra_arena_edge_ret(2)
        ], None)
    elif al_equal(which, "m2"):
        return xa_air_ra_arena_edge_mfn("arena_edge_m2", [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, [ce, call, cx, ae, jmp], [1, 2], [2], None, [cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 3),
            xa_air_ra_mk_mblk(2, "b1", None, None, [ax, jmp], [3], None),
            xa_air_ra_arena_edge_ret(3)
        ], None)
    else:
        return xa_air_ra_arena_edge_mfn("arena_edge_closed", [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, [
                ce,
                ae,
                xa_air_ra_mk_minst("call", None, [xa_air_ra_mk_def(0, sym("any"))], None, 3),
                xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, sym("any"))], [xa_air_ra_mk_def(1, sym("any"))], None, 33),
                cx,
                jmp
            ], [1, 2], [2], None, [cons(0, 1)]),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_mk_mblk(2, "join", None, None, [xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None)
        ], None)

# AIR source of arena-edge shape `which` (`"m1"` .. `"m4"` of xa-air-ra-arena-edge-fixture, and `"m5"`: a block
# inside the handler's open frame, with no catch edge of its own, opening a region and jumping into the handler) for
# the AIR-to-MIR bridge and the backend MIR builders, which derive each block's exact normal successors themselves.
def xa_air_ra_arena_edge_air(which):
    hd = "(func f ((x val)) -> (val) (attrs (effects alloc move hp trap) (caps)) (block entry ((x val)) "
    tl = " (block hnd () (attrs handler) (jump join)) (block join () (ret x)))"
    if al_equal(which, "m1"):
        return (hd + "(h.arena.enter) (h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit)" + " (= (z val) (h.arena.exit y)) (jump join))" + " (block hnd () (attrs handler) (= (w val) (h.arena.exit x)) (jump join)) (block join () (ret x)))")
    elif al_equal(which, "m2"):
        return (hd + "(h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit) (h.arena.enter) (jump b1))" + " (block b1 () (= (z val) (h.arena.exit x)) (jump join))" + tl)
    elif al_equal(which, "m3"):
        return (hd + "(h.catch.enter (blk hnd)) (h.arena.enter) (= (y val) (call.clo x)) (jump hnd))" + tl)
    elif al_equal(which, "m5"):
        return (hd + "(h.catch.enter (blk hnd)) (jump b1)) (block b1 () (h.arena.enter) (jump hnd))" + tl)
    else:
        return (hd + "(h.catch.enter (blk hnd)) (h.arena.enter) (jump hnd))" + tl)

# Allocates fixture `which` of xa-air-ra-arena-edge-fixture (prefix `fast-`: the fast allocator, `a64-`: AArch64,
# `air-`: the AIR form of xa-air-ra-arena-edge-air through the AIR-to-MIR bridge, else linear scan for x86-64) and
# returns the post-RA checker's `(ok-p errs)`; a fixture whose regions disagree raises the allocator's ambiguous
# arena-CFG refusal instead, which a regression test observes through `--call`.
def xa_air_ra_arena_edge_refusal(which):
    fast_p = (string_eq_at(which, 0, "fast-") if (al_len(which) > 5) else None)
    a64_p = (string_eq_at(which, 0, "a64-") if (al_len(which) > 4) else None)
    n0 = (al_sub(which, 5, al_len(which)) if al_truthy(fast_p) else (al_sub(which, 4, al_len(which)) if al_truthy(a64_p) else which))
    air_p = (string_eq_at(n0, 0, "air-") if (al_len(n0) > 4) else None)
    name = (al_sub(n0, 4, al_len(n0)) if al_truthy(air_p) else n0)
    tgt = (xa_air_ra_target_a64() if al_truthy(a64_p) else xa_air_ra_target_x64())
    mfn = (
        xa_air_ra_from_air_fn(tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_air_ra_arena_edge_air(name))))), tgt)
        if al_truthy(air_p)
        else head(xa_air_ra_arena_edge_fixture(name))
    )
    res = (xa_air_ra_allocate_fast(mfn, tgt) if al_truthy(fast_p) else xa_air_ra_allocate(mfn, tgt))
    return xa_air_ra_check_result(mfn, tgt, res)

# The block the region probe blames for AIR arena-edge shape `which` (xa-air-ra-arena-edge-air) built by the
# AIR-to-MIR bridge for `target`, or nil when every edge agrees on its target's region stack.
def xa_air_ra_arena_edge_air_blame(which, target):
    return nth(
        2,
        xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(xa_air_ra_from_air_fn(tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_air_ra_arena_edge_air(which))))), target)))
    )

# True when the region probe blames fixture `which`'s handler and the post-RA checker reports that ambiguity as an
# ordinary error; the allocator raises on the probe's verdict (xa-air-ra-compute-arena-cfg).
def xa_air_ra_arena_edge_refused_p(which, target):
    fx = xa_air_ra_arena_edge_fixture(which)
    chk = xa_air_ra_check_result(head(fx), target, None)
    return (
        al_bool((not (tail(fx) is None))) and
        (
            al_equal(nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(head(fx)))), tail(fx)) and
            (
                al_bool((nth(0, chk) is None)) and
                al_equal(nth(1, chk), [("arena-cfg ambiguous region stack at block " + str(tail(fx)))])
            )
        )
    )

# Self-test suite verifying arena-CFG conflict detection (unreachable catch-enter, normal edge to snapshotted
# handler in both BFS orders, same-block catch+branch into handler, exact target block reporting) and post-`h.catch.exit`
# arena-exit root scrubbing across x86-64 and AArch64 (both full and fast allocators).
def xa_air_ra_arena_audit_tests(tx64, ta64):
    vregs = xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "av0", "val"),
            xa_air_ra_mk_vreg(1, "av1", "val"),
            xa_air_ra_mk_vreg(2, "av2", "val"),
            xa_air_ra_mk_vreg(3, "av3", "val")
        ]
    )
    m_dead_ce = xa_air_ra_mk_mfn("audit_dead_ce", vregs, xa_air_list_to_vec(
        [
            xa_air_ra_mk_mblk(0, "entry", None, None, [xa_air_ra_mk_minst("br", None, None, None, 0)], [1, 2], None),
            xa_air_ra_mk_mblk(1, "left", None, None, [
                xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                xa_air_ra_mk_minst("jump", None, None, None, 0)
            ], [3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, [
                xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                xa_air_ra_mk_minst("jump", None, None, None, 0)
            ], [3], None),
            xa_air_ra_mk_mblk_h(3, "hjoin", None, True, None, [
                xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, sym("any"))], [xa_air_ra_mk_def(1, sym("any"))], None, 33),
                xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(1, sym("any"))], None, None, 0)
            ], None, None),
            xa_air_ra_mk_mblk_hn(4, "dead_ce", None, None, None, [
                xa_air_ra_mk_minst("h.catch.enter", None, None, None, 64),
                xa_air_ra_mk_minst("ret", None, None, None, 0)
            ], [3], None, None, [cons(0, 3)])
        ]
    ), True, True, None)
    dead_ce_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_dead_ce)))
    b_ce = xa_air_ra_mk_mblk_hn(1, "ce_blk", None, None, None, [
        xa_air_ra_mk_minst("h.catch.enter", None, None, None, 64),
        xa_air_ra_mk_minst("call", None, [xa_air_ra_mk_def(0, sym("any"))], None, 3),
        xa_air_ra_mk_minst("h.catch.exit", None, None, None, 128),
        xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any"))], None, None, 0)
    ], [3], None, None, [cons(0, 3)])
    b_bad = xa_air_ra_mk_mblk(2, "bad_norm", None, None, [
        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
        xa_air_ra_mk_minst("jump", None, None, None, 0)
    ], [3], None)
    b_hnd = xa_air_ra_mk_mblk_h(3, "hblk", None, True, None, [xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None)
    m_ord12 = xa_air_ra_mk_mfn("audit_ord12", vregs, xa_air_list_to_vec(
        [
            xa_air_ra_mk_mblk(0, "entry", None, None, [xa_air_ra_mk_minst("br", None, None, None, 0)], [1, 2], None),
            b_ce,
            b_bad,
            b_hnd
        ]
    ), True, True, None)
    m_ord21 = xa_air_ra_mk_mfn("audit_ord21", vregs, xa_air_list_to_vec(
        [
            xa_air_ra_mk_mblk(0, "entry", None, None, [xa_air_ra_mk_minst("br", None, None, None, 0)], [2, 1], None),
            b_ce,
            b_bad,
            b_hnd
        ]
    ), True, True, None)
    ord12_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_ord12)))
    ord21_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_ord21)))
    air_norm = "(func audit_inner_norm ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (h.catch.enter (blk hblk))\n                        (h.arena.enter)\n                        (br c nout hblk))\n                      (block nout ()\n                        (= x (h.const (i 1)))\n                        (= ev (h.arena.exit x))\n                        (h.catch.exit)\n                        (ret ev))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 2)))\n                        (ret r)))"
    air_jump = "(func audit_jump_to_h ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (br c ce_blk bad_jmp))\n                      (block ce_blk ()\n                        (h.catch.enter (blk hblk))\n                        (= x (h.const (i 1)))\n                        (h.catch.exit)\n                        (ret x))\n                      (block bad_jmp ()\n                        (h.arena.enter)\n                        (= y (h.const (i 2)))\n                        (jump hblk))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 3)))\n                        (ret r)))"
    m_norm = xa_air_ra_from_air_fn(tail(xa_air_parse_func(head(xa_std_parse_lisp(air_norm)))), tx64)
    m_jump = xa_air_ra_from_air_fn(tail(xa_air_parse_func(head(xa_std_parse_lisp(air_jump)))), tx64)
    norm_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_norm)))
    jump_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_jump)))
    chk_norm = xa_air_ra_check_result(m_norm, tx64, None)
    chk_jump = xa_air_ra_check_result(m_jump, tx64, None)
    air_ce_ae = "(func audit_ce_then_ae ((x val)) -> (val)\n                       (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                       (block entry ((x val))\n                         (h.arena.enter)\n                         (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p0 (i 8) x)\n                         (l.store (type val) p0 (i 16) x)\n                         (= (v0 val) (l.tag p0 (i 1)))\n                         (h.catch.enter (blk hblk))\n                         (= (v1 val) (call.clo x v0))\n                         (h.catch.exit)\n                         (= (v2 val) (h.arena.exit v1))\n                         (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p3 (i 8) v2)\n                         (l.store (type val) p3 (i 16) v2)\n                         (= (v3 val) (l.tag p3 (i 1)))\n                         (ret v3))\n                       (block hblk () (attrs handler)\n                         (= (pr ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) pr (i 8) v0)\n                         (l.store (type val) pr (i 16) v0)\n                         (= (r0 val) (l.tag pr (i 1)))\n                         (= (r1 val) (h.arena.exit r0))\n                         (ret r1)))"
    af_ca = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_ce_ae))))
    mx_ca = xa_air_ra_from_air_fn(af_ca, tx64)
    ma_ca = xa_air_ra_from_air_fn(af_ca, ta64)
    rx_f = xa_air_ra_allocate(mx_ca, tx64)
    rx_q = xa_air_ra_allocate_fast(mx_ca, tx64)
    ra_f = xa_air_ra_allocate(ma_ca, ta64)
    ra_q = xa_air_ra_allocate_fast(ma_ca, ta64)
    aex_f = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(rx_f)))
    aex_q = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(rx_q)))
    aea_f = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(ra_f)))
    aea_q = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(ra_q)))
    sp0 = xa_air_ra_res_scrub_plan(rx_f)
    bad_sp = cons([nth(0, head(sp0)), None], tail(sp0))
    bad_rx = [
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
    ]
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    xa_air_ra_ae_scrubs_p(ra_q, aea_q, [2, 3])
                                                                    if al_truthy(xa_air_ra_ae_scrubs_p(ra_f, aea_f, [2, 3]))
                                                                    else None
                                                                )
                                                                if al_truthy(xa_air_ra_ae_scrubs_p(rx_q, aex_q, [2, 3]))
                                                                else None
                                                            )
                                                            if al_truthy(xa_air_ra_ae_scrubs_p(rx_f, aex_f, [2, 3]))
                                                            else None
                                                        )
                                                        if (nth(0, xa_air_ra_check_result(mx_ca, tx64, bad_rx)) is None)
                                                        else None
                                                    )
                                                    if al_truthy(nth(0, xa_air_ra_check_result(ma_ca, ta64, ra_q)))
                                                    else None
                                                )
                                                if al_truthy(nth(0, xa_air_ra_check_result(ma_ca, ta64, ra_f)))
                                                else None
                                            )
                                            if al_truthy(nth(0, xa_air_ra_check_result(mx_ca, tx64, rx_q)))
                                            else None
                                        )
                                        if al_truthy(nth(0, xa_air_ra_check_result(mx_ca, tx64, rx_f)))
                                        else None
                                    )
                                    if al_truthy(head(xa_air_verify_fn(af_ca, None, {})))
                                    else None
                                )
                                if (nth(0, chk_jump) is None)
                                else None
                            )
                            if (nth(0, chk_norm) is None)
                            else None
                        )
                        if al_equal(jump_bid, 3)
                        else None
                    )
                    if al_equal(norm_bid, 2)
                    else None
                )
                if al_equal(ord21_bid, 3)
                else None
            )
            if al_equal(ord12_bid, 3)
            else None
        )
        if al_equal(dead_ce_bid, 3)
        else None
    )

# Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, copy chains, and 100-block stress.
def xa_air_ra_bench_suite():
    tx64 = xa_air_ra_target_x64()
    ta64 = xa_air_ra_target_a64()
    pc1 = xa_air_ra_sim_parcopy_check_p([cons("rax", "rbx"), cons("rbx", "rax"), cons("rcx", "rax"), cons("rdx", "rdx")], "r11")
    pc2 = xa_air_ra_sim_parcopy_check_p([
        cons("x0", "x1"),
        cons("x1", "x2"),
        cons("x2", "x0"),
        cons([sym("gc-slot"), 0], [sym("gc-slot"), 1]),
        cons([sym("gc-slot"), 1], [sym("gc-slot"), 0])
    ], "x16")
    pc3 = xa_air_ra_sim_parcopy_check_p([
        cons([sym("gc-slot"), 0], [sym("gc-slot"), 1]),
        cons([sym("gc-slot"), 1], [sym("gc-slot"), 0]),
        cons("xmm0", "xmm1"),
        cons("xmm1", "xmm0"),
        cons([sym("simd-slot"), 0], [sym("simd-slot"), 1]),
        cons([sym("simd-slot"), 1], [sym("simd-slot"), 0])
    ], "r11")
    pc_a64_simd_fp_movs = xa_air_ra_resolve_parcopy([cons([sym("simd-slot"), 0], "d0"), cons("d0", "d1")], "x16")
    pc_a64_simd_fp_ok = (
        (
            (
                al_equal(xa_air_ra_resolve_parcopy([cons([sym("simd-slot"), 0], "xmm0"), cons("xmm0", "xmm1")], "r11"), [[sym("mov"), [sym("simd-slot"), 0], "xmm0"], [sym("mov"), "xmm0", "xmm1"]])
                if al_truthy(xa_air_ra_sim_parcopy_check_p([cons("d0", [sym("raw-slot"), 0]), cons([sym("raw-slot"), 0], [sym("raw-slot"), 1])], "x16"))
                else None
            )
            if al_truthy(xa_air_ra_sim_parcopy_check_p([cons([sym("simd-slot"), 0], "d0"), cons("d0", "d1"), cons("d1", "d0")], "x16"))
            else None
        )
        if al_equal(pc_a64_simd_fp_movs, [[sym("mov"), [sym("simd-slot"), 0], "d0"], [sym("mov"), "d0", "d1"]])
        else None
    )
    pc_err_tmp = al_eq(head(xa_air_ra_resolve_parcopy([cons("rax", "r11")], "r11")), sym("err"))
    pc_err_dup = al_eq(head(xa_air_ra_resolve_parcopy([cons("rax", "rbx"), cons("rax", "rcx")], "r11")), sym("err"))
    air_src = "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))"
    air_fn = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_src))))
    mfn_x64 = xa_air_ra_from_air_fn(air_fn, tx64)
    mfn_a64 = xa_air_ra_from_air_fn(air_fn, ta64)
    b_air_x64 = xa_air_ra_bench_run(mfn_x64, tx64)
    b_air_a64 = xa_air_ra_bench_run(mfn_a64, ta64)
    avregs = xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "v_outer", "val"),
            xa_air_ra_mk_vreg(1, "v_a1", "val"),
            xa_air_ra_mk_vreg(2, "v_a2_cold", "val"),
            xa_air_ra_mk_vreg(3, "v_res2", "val"),
            xa_air_ra_mk_vreg(4, "v_res1", "val")
        ]
    )
    ab0 = xa_air_ra_mk_mblk(0, "entry", None, [0], [
        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
        xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(0, sym("any"))], [xa_air_ra_mk_def(1, sym("any"))], None, 1),
        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
        xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(1, sym("any"))], None, None, 0)
    ], [2, 1], None)
    ab1 = xa_air_ra_mk_mblk(1, "inner_cold", True, None, [
        xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(1, sym("any"))], [xa_air_ra_mk_def(2, sym("any"))], None, 1),
        xa_air_ra_mk_minst("call", None, None, None, 3),
        xa_air_ra_mk_minst("h.car", [xa_air_ra_mk_use(2, sym("any"))], None, None, 0),
        xa_air_ra_mk_minst("jump", None, None, None, 0)
    ], [2], None)
    ab2 = xa_air_ra_mk_mblk(2, "exits", None, None, [
        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, sym("any"))], [xa_air_ra_mk_def(3, sym("any"))], None, 33),
        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(3, sym("any"))], [xa_air_ra_mk_def(4, sym("any"))], None, 33),
        xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(4, sym("any"))], [xa_air_ra_mk_def(4, sym("any"))], None, 1),
        xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(4, sym("any"))], None, None, 0)
    ], None, None)
    amfn = xa_air_ra_mk_mfn("nested_arena_cold", avregs, xa_air_list_to_vec([ab0, ab1, ab2]), True, None, None)
    ar_x64 = xa_air_ra_allocate(amfn, tx64)
    ac_x64 = xa_air_ra_check_result(amfn, tx64, ar_x64)
    ar_fast = xa_air_ra_allocate_fast(amfn, tx64)
    ac_fast = xa_air_ra_check_result(amfn, tx64, ar_fast)
    v2_loc = xa_air_ra_res_loc_map(ar_x64).get(2)
    v0_loc = xa_air_ra_res_loc_map(ar_x64).get(0)
    v1_loc = xa_air_ra_res_loc_map(ar_x64).get(1)
    ae0_scrubs = nth(1, nth(0, xa_air_ra_res_scrub_plan(ar_x64)))
    arena_nested_ok = (
        (
            (
                (
                    al_bool((not al_truthy(xa_air_ra_in_list_p(v0_loc, ae0_scrubs)))) and
                    al_bool((not al_truthy(xa_air_ra_in_list_p(v1_loc, ae0_scrubs))))
                )
                if al_truthy(xa_air_ra_in_list_p(v2_loc, ae0_scrubs))
                else None
            )
            if al_truthy(nth(0, ac_fast))
            else None
        )
        if al_truthy(nth(0, ac_x64))
        else None
    )
    hvregs = xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "hv0", "val"),
            xa_air_ra_mk_vreg(1, "hv_in", "val"),
            xa_air_ra_mk_vreg(2, "hvd", "val"),
            xa_air_ra_mk_vreg(3, "hv_t", "val"),
            xa_air_ra_mk_vreg(4, "hv_h", "val"),
            xa_air_ra_mk_vreg(5, "hv_c", "val"),
            xa_air_ra_mk_vreg(6, "hv_e", "val")
        ]
    )
    hb0_insts = [
        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
        xa_air_ra_mk_minst("call", None, [xa_air_ra_mk_def(0, sym("any"))], None, 3),
        xa_air_ra_mk_minst("h.catch.enter", None, None, None, 64),
        xa_air_ra_mk_minst("call", None, [xa_air_ra_mk_def(5, sym("any"))], None, 3),
        xa_air_ra_mk_minst("call", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(5, sym("any"))], [xa_air_ra_mk_def(1, sym("any"))], None, 3),
        xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(1, sym("any"))], None, None, 0)
    ]
    hb1 = xa_air_ra_mk_mblk_h(1, "hblk", None, True, [4], [
        xa_air_ra_mk_minst("call", None, [xa_air_ra_mk_def(2, sym("any"))], None, 3),
        xa_air_ra_mk_minst("call", [xa_air_ra_mk_use(4, sym("any"))], [xa_air_ra_mk_def(3, sym("any"))], None, 3),
        xa_air_ra_mk_minst("call", [xa_air_ra_mk_use(2, sym("any")), xa_air_ra_mk_use(3, sym("any"))], [xa_air_ra_mk_def(1, sym("any"))], None, 3),
        xa_air_ra_mk_minst("jump", [xa_air_ra_mk_use(1, sym("any"))], None, None, 0)
    ], [2], None)
    hb2 = xa_air_ra_mk_mblk(2, "join", None, [1], [
        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, sym("any"))], [xa_air_ra_mk_def(6, sym("any"))], None, 33),
        xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(6, sym("any"))], None, None, 0)
    ], None, None)
    hmfn_ce = xa_air_ra_mk_mfn("arena_handler_def_ce", hvregs, xa_air_list_to_vec(
        [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, hb0_insts, [1, 2], [2], None, [cons(2, 1)]),
            hb1,
            hb2
        ]
    ), True, True, None)
    hmfn_no = xa_air_ra_mk_mfn("arena_handler_def_no_ce", hvregs, xa_air_list_to_vec([xa_air_ra_mk_mblk_h(0, "entry", None, None, None, hb0_insts, [1, 2], None), hb1, hb2]), True, True, None)
    hr_ce = xa_air_ra_allocate(hmfn_ce, tx64)
    hr_no = xa_air_ra_allocate(hmfn_no, tx64)
    hae_ce = xa_air_ra_ae_with_rid(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(hr_ce)), 1)
    hae_no = xa_air_ra_ae_with_rid(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(hr_no)), 1)
    arena_handler_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        xa_air_ra_arena_audit_tests(tx64, ta64)
                                        if al_equal(nth(
                                            2,
                                            xa_air_ra_arena_cfg_probe(xa_air_list_to_vec(
                                                [
                                                    xa_air_ra_mk_mblk(0, "entry", None, None, [xa_air_ra_mk_minst("br", None, None, None, 0)], [1, 2], None),
                                                    xa_air_ra_mk_mblk(1, "left", None, None, [
                                                        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                                                        xa_air_ra_mk_minst("jump", None, None, None, 0)
                                                    ], [3], None),
                                                    xa_air_ra_mk_mblk(2, "right", None, None, [
                                                        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                                                        xa_air_ra_mk_minst("jump", None, None, None, 0)
                                                    ], [3], None),
                                                    xa_air_ra_mk_mblk(3, "join", None, [1], [
                                                        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, sym("any"))], [xa_air_ra_mk_def(6, sym("any"))], None, 33),
                                                        xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(6, sym("any"))], None, None, 0)
                                                    ], None, None)
                                                ]
                                            ))
                                        ), 3)
                                        else None
                                    )
                                    if (nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(hmfn_no))) is None)
                                    else None
                                )
                                if (nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(hmfn_ce))) is None)
                                else None
                            )
                            if al_truthy(xa_air_ra_ae_scrubs_p(hr_no, hae_no, [0, 2]))
                            else None
                        )
                        if al_truthy(xa_air_ra_ae_scrubs_p(hr_ce, hae_ce, [0, 2]))
                        else None
                    )
                    if (not (hae_no is None))
                    else None
                )
                if (not (hae_ce is None))
                else None
            )
            if al_truthy(nth(0, xa_air_ra_check_result(hmfn_no, tx64, hr_no)))
            else None
        )
        if al_truthy(nth(0, xa_air_ra_check_result(hmfn_ce, tx64, hr_ce)))
        else None
    )
    arena_edge_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_equal(xa_air_ra_arena_edge_air_blame("m5", tx64), 2) and
                                    (
                                        al_equal(xa_air_ra_arena_edge_air_blame("m5", ta64), 2) and
                                        (
                                            al_bool((xa_air_ra_arena_edge_air_blame("m2", tx64) is None)) and
                                            (
                                                al_equal(xa_air_ra_arena_edge_refusal("closed"), [True, None]) and
                                                (
                                                    al_equal(xa_air_ra_arena_edge_refusal("fast-closed"), [True, None]) and
                                                    (
                                                        al_equal(xa_air_ra_arena_edge_refusal("a64-closed"), [True, None]) and
                                                        (
                                                            al_equal(xa_air_ra_arena_edge_refusal("m1"), [True, None]) and
                                                            (
                                                                al_equal(xa_air_ra_arena_edge_refusal("fast-m2"), [True, None]) and
                                                                (
                                                                    al_equal(xa_air_ra_arena_edge_refusal("air-m1"), [True, None]) and
                                                                    al_equal(xa_air_ra_arena_edge_refusal("a64-air-m2"), [True, None])
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                                if al_truthy(xa_air_ra_arena_edge_refused_p("m4", ta64))
                                else None
                            )
                            if al_truthy(xa_air_ra_arena_edge_refused_p("m3", tx64))
                            else None
                        )
                        if al_truthy(xa_air_ra_arena_edge_refused_p("unreached", ta64))
                        else None
                    )
                    if al_truthy(xa_air_ra_arena_edge_refused_p("reenter", tx64))
                    else None
                )
                if al_truthy(xa_air_ra_arena_edge_refused_p("open", ta64))
                else None
            )
            if al_truthy(xa_air_ra_arena_edge_refused_p("loop", tx64))
            else None
        )
        if al_truthy(xa_air_ra_arena_edge_refused_p("diamond", tx64))
        else None
    )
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
    catch_ok = (
        (
            (
                (
                    (
                        (
                            (
                                xa_air_ra_gc_slot_p(xa_air_ra_res_loc_map(rc_x64).get(0))
                                if al_num_eq(xa_list_len(xa_air_ra_res_saved_fpsave(rc_a64)), 8)
                                else None
                            )
                            if al_num_eq(xa_list_len(xa_air_ra_res_saved_rawsave(rc_a64)), 3)
                            else None
                        )
                        if al_num_eq(xa_list_len(xa_air_ra_res_saved_roots(rc_a64)), 4)
                        else None
                    )
                    if al_truthy(xa_air_ra_res_counted_p(rc_x64))
                    else None
                )
                if al_truthy(nth(0, cc_fast))
                else None
            )
            if al_truthy(nth(0, cc_a64))
            else None
        )
        if al_truthy(nth(0, cc_x64))
        else None
    )
    lvregs = xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "a", "val"),
            xa_air_ra_mk_vreg(1, "b", "i64"),
            xa_air_ra_mk_vreg(2, "c", "f64")
        ]
    )
    linsts = xa_air_list_to_vec(
        [
            xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(0, sym("any"))], [xa_air_ra_mk_def(0, sym("any"))], None, 1),
            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("any")), xa_air_ra_mk_use(2, sym("fp"))], None, None, 0)
        ]
    )
    raw_sp_mfn = xa_air_ra_mk_mfn("raw_across_sp", lvregs, xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", None, [0, 1, 2], linsts, None, None)]), True, None, None)
    rsp_x64 = xa_air_ra_allocate(raw_sp_mfn, tx64)
    rsp_a64 = xa_air_ra_allocate(raw_sp_mfn, ta64)
    raw_sp_ok = (
        (
            (
                xa_air_ra_raw_slot_p(xa_air_ra_res_loc_map(rsp_x64).get(2))
                if al_truthy(xa_air_ra_raw_slot_p(xa_air_ra_res_loc_map(rsp_x64).get(1)))
                else None
            )
            if al_truthy(nth(0, xa_air_ra_check_result(raw_sp_mfn, ta64, rsp_a64)))
            else None
        )
        if al_truthy(nth(0, xa_air_ra_check_result(raw_sp_mfn, tx64, rsp_x64)))
        else None
    )
    unr_mfn = xa_air_ra_mk_mfn("unreach", xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "v0", "val")]), xa_air_list_to_vec(
        [
            xa_air_ra_mk_mblk(0, "entry", None, [0], [xa_air_ra_mk_minst("jump", None, None, None, 0)], [2], None),
            xa_air_ra_mk_mblk(1, "dead", None, None, [xa_air_ra_mk_minst("ret", None, None, None, 0)], None, None),
            xa_air_ra_mk_mblk(2, "exit", None, None, [xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any"))], None, None, 0)], None, None)
        ]
    ), None, None, None)
    unr_ord = xa_air_ra_rpo_order(unr_mfn)
    rpo_ok = al_equal(unr_ord, [0, 2, 1])
    r_x64 = xa_air_ra_allocate(mfn_x64, tx64)
    bad_lm = map_put(xa_air_ra_res_loc_map(r_x64), 1, "rax")
    bad_res = [
        sym("ra-result"),
        sym("full"),
        "x86-64",
        bad_lm,
        xa_air_ra_res_loc_vec(r_x64),
        True,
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
    ]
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
    alloca_ok = (
        (
            (
                (
                    (
                        (
                            ((nth(1, ba_a64) if al_truthy(nth(0, ba_a64)) else None) if al_truthy(nth(1, ba_x64)) else None)
                            if al_truthy(nth(0, ba_x64))
                            else None
                        )
                        if al_num_eq(al_m.get("b1"), 32)
                        else None
                    )
                    if ("b1" in al_m)
                    else None
                )
                if al_num_eq(al_m.get("b0"), 0)
                else None
            )
            if ("b0" in al_m)
            else None
        )
        if al_num_eq(al_tot, 48)
        else None
    )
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
    tc_ok = (
        (
            al_equal(tc_ord, [0, 2, 1]) and
            (
                al_bool((xa_air_ra_ivinfo_calls(xa_air_ra_res_ivinfo(rtc_x64)) is None)) and
                al_bool(((nth(1, tc_ivs))[5] is None))
            )
        )
        if al_truthy(nth(0, ctc_x64))
        else None
    )
    ng_vregs = xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "a", "i64"), xa_air_ra_mk_vreg(1, "b", "i64")])
    ng_insts = xa_air_list_to_vec(
        [
            xa_air_ra_mk_minst("call.rt", [xa_air_ra_mk_use(0, [sym("fixed"), "rdi"])], [xa_air_ra_mk_def(0, [sym("fixed"), "rax"])], xa_air_ra_tgt_all_caller(tx64), 2),
            xa_air_ra_mk_minst("l.add", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("any"))], [xa_air_ra_mk_def(0, sym("any"))], None, 0),
            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, [sym("fixed"), "rax"])], None, None, 0)
        ]
    )
    ng_mfn = xa_air_ra_mk_mfn("nogc_raw_root", ng_vregs, xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", None, [0, 1], ng_insts, None, None)]), None, None, None)
    rng_x64 = xa_air_ra_allocate(ng_mfn, tx64)
    cng_x64 = xa_air_ra_check_result(ng_mfn, tx64, rng_x64)
    loc_b = xa_air_ra_res_loc_map(rng_x64).get(1)
    bad_ng_res = [
        sym("ra-result"),
        sym("full"),
        "x86-64",
        xa_air_ra_res_loc_map(rng_x64),
        xa_air_ra_res_loc_vec(rng_x64),
        True,
        1,
        [cons(0, loc_b)],
        None,
        None,
        0,
        16,
        None,
        None,
        None,
        xa_air_ra_res_order(rng_x64),
        xa_air_ra_res_ivinfo(rng_x64)
    ]
    neg_raw_root = xa_air_ra_check_result(ng_mfn, tx64, bad_ng_res)
    raw_root_ok = (
        (
            (
                (
                    (
                        al_bool((nth(0, neg_raw_root) is None))
                        if al_truthy(xa_air_ra_in_list_p(loc_b, xa_air_ra_res_saved_roots(rng_x64)))
                        else None
                    )
                    if al_truthy(xa_air_ra_tgt_is_root_p(tx64, loc_b))
                    else None
                )
                if stringp(loc_b)
                else None
            )
            if (not al_truthy(xa_air_ra_res_counted_p(rng_x64)))
            else None
        )
        if al_truthy(nth(0, cng_x64))
        else None
    )
    liv_bm = xa_air_ra_liveness(mtc_x64, tc_ord, 0)
    liv_gen = xa_air_ra_liveness_general(mtc_x64, tc_ord, 0)
    liv_eq_ok = (
        (
            (xa_air_ra_liv_multi_ok_p(180) if al_truthy(xa_air_ra_liv_multi_ok_p(90)) else None)
            if al_equal(nth(1, liv_bm), nth(1, liv_gen))
            else None
        )
        if al_equal(nth(0, liv_bm), nth(0, liv_gen))
        else None
    )
    cs_mfn = xa_air_ra_mk_mfn("csp_neg", xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "x", "i64"), xa_air_ra_mk_vreg(1, "p", "ptr")]), xa_air_list_to_vec(
        [
            xa_air_ra_mk_mblk(0, "entry", None, [0], xa_air_list_to_vec(
                [
                    xa_air_ra_mk_minst("l.alloc", None, [xa_air_ra_mk_def(1, sym("any"))], ["rax", "rcx"], 257),
                    xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any"))], None, None, 0)
                ]
            ), None, None)
        ]
    ), True, None, None)
    cs_res = xa_air_ra_allocate(cs_mfn, tx64)
    cs_reg = xa_air_ra_res_loc_map(cs_res).get(0)
    cs_bad = [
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
        [cons(2, [[cs_reg, [sym("raw-slot"), -5], sym("raw-int")]])]
    ]
    bs_mfn = xa_air_ra_mk_mfn("csp_bare", xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "v", "val"),
            xa_air_ra_mk_vreg(1, "n", "i64"),
            xa_air_ra_mk_vreg(2, "p", "ptr")
        ]
    ), xa_air_list_to_vec(
        [
            xa_air_ra_mk_mblk(0, "entry", None, [0, 1], xa_air_list_to_vec(
                [
                    xa_air_ra_mk_minst("l.alloc", None, [xa_air_ra_mk_def(2, sym("any"))], ["rax", "rcx"], 256),
                    xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("any"))], None, None, 0)
                ]
            ), None, None)
        ]
    ), None, None, None)
    bs_res = xa_air_ra_allocate(bs_mfn, tx64)
    bs_bad = [
        sym("ra-result"),
        sym("full"),
        "x86-64",
        map_put(map_put(map_put({}, 0, [sym("raw-slot"), 0]), 1, "rbx"), 2, "rax"),
        [[sym("raw-slot"), 0], "rbx", "rax"],
        None,
        0,
        ["rbx"],
        None,
        None,
        16,
        16,
        None,
        None,
        None,
        [0],
        xa_air_ra_build_intervals_core(bs_mfn, [0], [None], [None], True),
        None
    ]
    csp_ok = (
        (
            (
                (
                    (
                        al_bool((nth(0, xa_air_ra_check_result(bs_mfn, tx64, bs_bad)) is None))
                        if al_truthy(xa_air_ra_res_counted_p(bs_res))
                        else None
                    )
                    if al_truthy(nth(0, xa_air_ra_check_result(bs_mfn, tx64, bs_res)))
                    else None
                )
                if (nth(0, xa_air_ra_check_result(cs_mfn, tx64, cs_bad)) is None)
                else None
            )
            if stringp(cs_reg)
            else None
        )
        if al_truthy(nth(0, xa_air_ra_check_result(cs_mfn, tx64, cs_res)))
        else None
    )
    cc_chain_ok = (
        (
            (
                (xa_air_ra_cc_chain_ok_p(65, ta64) if al_truthy(xa_air_ra_cc_chain_ok_p(64, ta64)) else None)
                if al_truthy(xa_air_ra_cc_chain_ok_p(65, tx64))
                else None
            )
            if al_truthy(xa_air_ra_cc_chain_ok_p(64, tx64))
            else None
        )
        if al_truthy(xa_air_ra_ccd_test_p())
        else None
    )
    fast_ae_mfn = xa_air_ra_mk_mfn("fast_ae_cold", xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "a", "val"),
            xa_air_ra_mk_vreg(1, "b", "val"),
            xa_air_ra_mk_vreg(2, "r", "val")
        ]
    ), xa_air_list_to_vec(
        [
            xa_air_ra_mk_mblk(0, "entry", None, None, xa_air_list_to_vec(
                [
                    xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                    xa_air_ra_mk_minst("l.alloc", None, [xa_air_ra_mk_def(0, sym("any"))], None, 257),
                    xa_air_ra_mk_minst("l.alloc", None, [xa_air_ra_mk_def(1, sym("any"))], None, 257),
                    xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(0, sym("any"))], None, None, 0)
                ]
            ), [1, 2], None),
            xa_air_ra_mk_mblk(1, "mid", None, None, xa_air_list_to_vec(
                [
                    xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, sym("any"))], [xa_air_ra_mk_def(2, sym("any"))], None, 33),
                    xa_air_ra_mk_minst("jmp", None, None, None, 0)
                ]
            ), [3], None),
            xa_air_ra_mk_mblk(2, "cold", True, None, xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(1, sym("any"))], None, None, 0)]), None, None),
            xa_air_ra_mk_mblk(3, "exit", None, None, xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(2, sym("any"))], None, None, 0)]), None, None)
        ]
    ), True, None, None)
    fast_ae_x64 = xa_air_ra_allocate_fast(fast_ae_mfn, tx64)
    fast_ae_a64 = xa_air_ra_allocate_fast(fast_ae_mfn, ta64)
    fast_ae_chk_x64 = xa_air_ra_check_result(fast_ae_mfn, tx64, fast_ae_x64)
    fast_ae_chk_a64 = xa_air_ra_check_result(fast_ae_mfn, ta64, fast_ae_a64)
    fast_ae_iv = xa_air_ra_res_ivinfo(fast_ae_x64)
    fast_ae_lin_plan = xa_air_ra_build_scrub_plan(xa_air_ra_ivinfo_arena_exits(fast_ae_iv), xa_air_ra_ivinfo_ivs(fast_ae_iv), xa_air_ra_res_loc_map(fast_ae_x64), tx64, None)
    fast_ae_b0_plan = xa_air_ra_build_scrub_plan_fast(xa_air_ra_ivinfo_arena_exits(fast_ae_iv), fast_ae_mfn[3], xa_air_ra_res_order(fast_ae_x64), xa_air_ra_ivinfo_blk_spans(fast_ae_iv), xa_air_ra_ivinfo_ivs(fast_ae_iv), xa_air_ra_res_loc_map(fast_ae_x64), tx64, 0, 0, None)
    fast_ae_ok = (
        (
            (
                (
                    (
                        al_equal(fast_ae_b0_plan, fast_ae_lin_plan) and
                        al_bool((not al_equal(xa_air_ra_res_scrub_plan(fast_ae_x64), fast_ae_lin_plan)))
                    )
                    if al_truthy(nth(0, fast_ae_chk_a64))
                    else None
                )
                if al_truthy(nth(0, fast_ae_chk_x64))
                else None
            )
            if al_equal(xa_air_ra_res_order(fast_ae_a64), [0, 1, 3, 2])
            else None
        )
        if al_equal(xa_air_ra_res_order(fast_ae_x64), [0, 1, 3, 2])
        else None
    )
    ce_ar_mfn = xa_air_ra_mk_mfn("catch_arena_snap", xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "d0", "val"),
            xa_air_ra_mk_vreg(1, "in_r", "val"),
            xa_air_ra_mk_vreg(2, "out_r", "val")
        ]
    ), xa_air_list_to_vec(
        [
            xa_air_ra_mk_mblk_hn(0, "entry", None, None, None, [
                xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                xa_air_ra_mk_minst("l.alloc", None, [xa_air_ra_mk_def(0, sym("any"))], None, 257),
                xa_air_ra_mk_minst("h.catch.enter", None, None, None, 65),
                xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                xa_air_ra_mk_minst("jump", None, None, None, 0)
            ], [1, 4], [1], None, [cons(2, 4)]),
            xa_air_ra_mk_mblk_hn(1, "inner_a", None, None, None, [xa_air_ra_mk_minst("call", None, None, None, 3), xa_air_ra_mk_minst("jump", None, None, None, 0)], [2, 4], [2], None, None),
            xa_air_ra_mk_mblk_hn(2, "inner_b", None, None, None, [
                xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, sym("any"))], [xa_air_ra_mk_def(1, sym("any"))], None, 33),
                xa_air_ra_mk_minst("h.catch.exit", None, None, None, 129),
                xa_air_ra_mk_minst("jump", None, None, None, 0)
            ], [3], [3], None, None),
            xa_air_ra_mk_mblk_hn(3, "join_exit", None, None, None, [
                xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, sym("any"))], [xa_air_ra_mk_def(2, sym("any"))], None, 33),
                xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(2, sym("any"))], None, None, 0)
            ], None, None, None, None),
            xa_air_ra_mk_mblk_hn(4, "catch_h", True, True, None, [xa_air_ra_mk_minst("jump", None, None, None, 0)], [3], [3], None, None)
        ]
    ), True, True, None)
    ce_ar_cfg = xa_air_ra_compute_arena_cfg(xa_air_ra_mfn_blks(ce_ar_mfn), xa_air_ra_lin_order(ce_ar_mfn))
    ce_ar_x64 = xa_air_ra_allocate(ce_ar_mfn, tx64)
    ce_ar_a64 = xa_air_ra_allocate(ce_ar_mfn, ta64)
    ce_ar_fx64 = xa_air_ra_allocate_fast(ce_ar_mfn, tx64)
    ce_ar_fa64 = xa_air_ra_allocate_fast(ce_ar_mfn, ta64)
    ce_ar_ok = (
        (
            (
                (
                    (
                        (
                            (
                                xa_air_ra_in_list_p(xa_air_ra_res_loc_map(ce_ar_a64).get(0), nth(1, nth(1, xa_air_ra_res_scrub_plan(ce_ar_a64))))
                                if al_truthy(xa_air_ra_in_list_p(xa_air_ra_res_loc_map(ce_ar_x64).get(0), nth(1, nth(1, xa_air_ra_res_scrub_plan(ce_ar_x64)))))
                                else None
                            )
                            if al_truthy(nth(0, xa_air_ra_check_result(ce_ar_mfn, ta64, ce_ar_fa64)))
                            else None
                        )
                        if al_truthy(nth(0, xa_air_ra_check_result(ce_ar_mfn, tx64, ce_ar_fx64)))
                        else None
                    )
                    if al_truthy(nth(0, xa_air_ra_check_result(ce_ar_mfn, ta64, ce_ar_a64)))
                    else None
                )
                if al_truthy(nth(0, xa_air_ra_check_result(ce_ar_mfn, tx64, ce_ar_x64)))
                else None
            )
            if al_equal(tail(ce_ar_cfg).get(3), [1])
            else None
        )
        if al_equal(tail(ce_ar_cfg).get(4), [1])
        else None
    )
    return [
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (nth(1, b_stress_a64) if al_truthy(nth(0, b_stress_a64)) else None)
                                                                                                                                if al_truthy(nth(1, b_stress_x64))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(nth(0, b_stress_x64))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if (nth(0, neg_chk) is None)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xa_air_ra_compact_crossing_test(ta64))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xa_air_ra_compact_crossing_test(tx64))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xa_air_ra_spill_homes_test())
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(ce_ar_ok)
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(fast_ae_ok)
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(cc_chain_ok)
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(csp_ok)
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(liv_eq_ok)
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(raw_root_ok)
                                                                                    else None
                                                                                )
                                                                                if al_truthy(tc_ok)
                                                                                else None
                                                                            )
                                                                            if al_truthy(alloca_ok)
                                                                            else None
                                                                        )
                                                                        if al_truthy(rpo_ok)
                                                                        else None
                                                                    )
                                                                    if al_truthy(raw_sp_ok)
                                                                    else None
                                                                )
                                                                if al_truthy(catch_ok)
                                                                else None
                                                            )
                                                            if al_truthy(arena_edge_ok)
                                                            else None
                                                        )
                                                        if al_truthy(arena_handler_ok)
                                                        else None
                                                    )
                                                    if al_truthy(arena_nested_ok)
                                                    else None
                                                )
                                                if al_truthy(nth(1, b_air_a64))
                                                else None
                                            )
                                            if al_truthy(nth(0, b_air_a64))
                                            else None
                                        )
                                        if al_truthy(nth(1, b_air_x64))
                                        else None
                                    )
                                    if al_truthy(nth(0, b_air_x64))
                                    else None
                                )
                                if al_truthy(pc_err_dup)
                                else None
                            )
                            if al_truthy(pc_err_tmp)
                            else None
                        )
                        if al_truthy(pc_a64_simd_fp_ok)
                        else None
                    )
                    if al_truthy(pc3)
                    else None
                )
                if al_truthy(pc2)
                else None
            )
            if al_truthy(pc1)
            else None
        ),
        [sym("parcopy"), pc1, pc2, pc3, pc_a64_simd_fp_ok, pc_err_tmp, pc_err_dup],
        [sym("air-x64"), nth(0, b_air_x64), nth(1, b_air_x64), nth(4, b_air_x64)],
        [sym("air-a64"), nth(0, b_air_a64), nth(1, b_air_a64), nth(4, b_air_a64)],
        [sym("nested-arena"), arena_nested_ok],
        [sym("arena-handler"), arena_handler_ok],
        [sym("arena-edge"), arena_edge_ok],
        [sym("catch"), catch_ok],
        [sym("raw-sp"), raw_sp_ok],
        [sym("rpo"), rpo_ok],
        [sym("alloca"), alloca_ok],
        [sym("tailcall-rpo"), tc_ok],
        [sym("raw-root"), raw_root_ok],
        [sym("liv-bm-eq"), liv_eq_ok],
        [sym("cc-chain"), cc_chain_ok],
        [sym("fast-ae"), fast_ae_ok, fast_ae_chk_x64, fast_ae_chk_a64],
        [sym("catch-arena-snap"), ce_ar_ok],
        [sym("neg-caught"), al_bool((nth(0, neg_chk) is None))],
        [sym("stress-x64"), b_stress_x64],
        [sym("stress-a64"), b_stress_a64]
    ]

