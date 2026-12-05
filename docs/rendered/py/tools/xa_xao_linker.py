# [Alien pure view (python) | 748 fns, 0 structs | 200 effectful]
# effects: sys-exec=37, spawn=8, pmap=2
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default
    if not isinstance(v, list): raise TypeError("vec-get-or: expected vec")
    if type(i) is not int: raise TypeError("index must be an integer")
    k = i + len(v) if i < 0 else i
    return v[k] if 0 <= k < len(v) else d
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

type XalStrList = list[str]

type XalIntList = list[int]

type XalVecList = list[list[Any]]

type XalIntMap = dict[str, int]

type XalStrSet = dict[str, bool]

type XalVecMap = dict[str, list[Any]]

type XalIdxIntMap = dict[int, int]

type XalIdxSet = dict[int, bool]

type XalIdxStrMap = dict[int, str]

type XalIdxVecMap = dict[int, list[Any]]

type XalUniqStrSet = dict[str, bool]

type XalUniqIntMap = dict[str, int]

type XalUniqVecMap = dict[str, list[Any]]

type XalUniqAnyMap = dict[str, Any]

type XalOwnerMaskMap = dict[str, tuple[int, int]]

type XalUniqOwnerMaskMap = dict[str, tuple[int, int]]

type XalStrPair = tuple[str, str]

type XalStrIntPair = tuple[str, int]

type XalIntStrPair = tuple[int, str]

type XalIntPair = tuple[int, int]

type XalIdxObjPair = tuple[int, list[Any]]

type XalStrAnyPair = tuple[str, Any]

type XalStrV256 = list[list[str]]

# Return the smaller of two fixnum integers.
def xal_min2(a: int, b: int) -> int:
    if (a < b):
        return a
    else:
        return b

# Return the larger of two fixnum integers.
def xal_max2(a: int, b: int) -> int:
    if (a > b):
        return a
    else:
        return b

# Tail-recursive accumulator helper counting elements in a list.
def xal_list_len_acc[A](xs: list[A], acc: int) -> int:
    if (xs is None):
        return acc
    else:
        return xal_list_len_acc(tail(xs), al_wrap((acc + 1)))

# Compute list length in O(1) stack space.
def xal_list_len[A](xs: list[A]) -> int:
    return xal_list_len_acc(xs, 0)

# Reverse-append a list onto an accumulator in O(n) tail-recursive steps.
def xal_rev_append[A](xs: list[A], acc: list[A]) -> list[A]:
    if (xs is None):
        return acc
    else:
        return xal_rev_append(tail(xs), cons(head(xs), acc))

# Compute the byte padding needed to round offset n up to a multiple of align.
def xal_align_pad(n: int, align: int) -> int:
    rem = (n % align)
    if al_num_eq(rem, 0):
        return 0
    else:
        return al_wrap((align - rem))

# Round a byte offset or size up to the next 4 KiB ELF page boundary.
def xal_page_align_4096(n: int) -> int:
    return (al_wrap((n + 4095)) & -4096)

# Slice bytes [p0, p1) from a binary string, returning empty string when p0 >= p1.
def xal_slice_opt(s: str, p0: int, p1: int) -> str:
    if (p0 >= p1):
        return ""
    else:
        return al_sub(s, p0, p1)

# Repeat a byte chunk cnt times via exponentiation-by-squaring for fast padding generation.
def xal_repeat_chunk(chunk: str, cnt: int, acc: XalStrList) -> str:
    if (cnt <= 0):
        return bytes_concat(acc)
    else:
        nacc = (cons(chunk, acc) if al_num_eq((cnt & 1), 1) else acc)
        nh = (cnt >> 1)
        if (nh <= 0):
            return bytes_concat(nacc)
        else:
            return xal_repeat_chunk((chunk + chunk), nh, nacc)

# Allocate a zero-filled binary string of n bytes using 8-byte word chunks plus tail bytes.
def xal_zeros(n: int) -> str:
    if (n <= 0):
        return ""
    else:
        q = (n >> 3)
        r = (n & 7)
        qstr = (xal_repeat_chunk(bytes_u64(0), q, None) if (q > 0) else "")
        rstr = (xal_repeat_chunk(bytes_byte(0), r, None) if (r > 0) else "")
        if al_num_eq(q, 0):
            return rstr
        elif al_num_eq(r, 0):
            return qstr
        else:
            return (qstr + rstr)

# Generate n bytes of x86-64 single-byte NOP (0x90) instructions for .text alignment padding.
def xal_nops(n: int) -> str:
    if (n <= 0):
        return ""
    else:
        return xal_repeat_chunk(bytes_byte(144), n, None)

# Generate n bytes of 4-byte AArch64 NOP (0xD503201F) instructions for .text alignment padding.
def xal_a64_nops(n: int) -> str:
    if (n <= 0):
        return ""
    elif (not al_num_eq((n & 3), 0)):
        raise RuntimeError("AArch64 NOP padding must be a multiple of 4")
    else:
        return xal_repeat_chunk(bytes_u32(3573751839), (n >> 2), None)

# Tail-recursively convert a list of byte values into a binary string.
def xal_bytes_of_loop(bs: XalIntList, acc: XalStrList) -> str:
    if (bs is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_bytes_of_loop(tail(bs), cons(bytes_byte(head(bs)), acc))

# Pack a list of unsigned byte integers into a binary string.
def xal_bytes_of(bs: XalIntList) -> str:
    return xal_bytes_of_loop(bs, None)

# Sign-extend a 32-bit unsigned integer into a signed fixnum.
def xal_u32_to_i32(u: int) -> int:
    if (u >= 2147483648):
        return al_wrap((u - 4294967296))
    else:
        return u

# Bounds-check a binary slice [pos, pos+rlen) against buffer length and the 256 MiB section cap.
def xal_check_range(buf: str, pos: int, rlen: int, what: str):
    n = al_len(buf)
    if ((pos < 0) or (pos > n) or (rlen < 0) or (rlen > 268435456) or (rlen > al_wrap((n - pos)))):
        raise RuntimeError(("Truncated or malformed binary " + what))
    else:
        return None

# Validate that a decoded XAO7 section length is non-negative and within the 256 MiB cap.
def xal_check_sec_len(v: int, what: str) -> int:
    if ((v < 0) or (v > 268435456)):
        raise RuntimeError(("Invalid or oversized section length: " + what))
    else:
        return v

# Bounds-check and read a little-endian u32 from a binary buffer at pos.
def xal_read_u32_at(buf: str, pos: int) -> int:
    xal_check_range(buf, pos, 4, "u32")
    return bytes_u32_at(buf, pos)

# Bounds-check and read a little-endian u64 from a binary buffer at pos (returns BigInt for values >= 2^60).
def xal_read_u64_at(buf: str, pos: int):
    xal_check_range(buf, pos, 8, "u64")
    return bytes_u64_at(buf, pos)

# Bounds-check and extract a binary slice of length rlen starting at pos.
def xal_read_slice_at(buf: str, pos: int, rlen: int, what: str) -> str:
    xal_check_range(buf, pos, rlen, what)
    return xal_slice_opt(buf, pos, al_wrap((pos + rlen)))

# Decode a length-prefixed string and its next offset, checking both fields against one buffer length.
# local
def xal_read_str_at(buf: str, pos: int):
    n = al_len(buf)
    if ((pos < 0) or (pos > al_wrap((n - 4)))):
        raise RuntimeError("Truncated or malformed binary u32")
    else:
        slen = bytes_u32_at(buf, pos)
        s0 = al_wrap((pos + 4))
        if ((slen > 268435456) or (slen > al_wrap((n - s0)))):
            raise RuntimeError("Truncated or malformed binary string")
        else:
            s1 = al_wrap((s0 + slen))
            return (("" if al_num_eq(slen, 0) else al_sub(buf, s0, s1)), s1)

# 2-level 256-way vector (O(1) lookup, <= 2KB stack for any size!)
# Split up to remaining elements off the front of a list for 256-way vector chunking.
def xal_split_prefix[A](xs: list[A], remaining: int, acc: list[A]):
    if ((xs is None) or (remaining <= 0)):
        return (reverse(acc), xs)
    else:
        return xal_split_prefix(tail(xs), al_wrap((remaining - 1)), cons(head(xs), acc))

# Partition a flat list into 256-element vector blocks to build a bounded-stack 2-level vector.
def xal_v256_chunks[A](xs: list[A], acc: list[list[A]]) -> list[list[A]]:
    if (xs is None):
        return vec(*reverse(acc))
    else:
        blk, rem = xal_split_prefix(xs, 256, None)
        return xal_v256_chunks(rem, cons(vec(*blk), acc))

# Convert a list into a 2-level 256-way vector for O(1) indexed relocation lookup.
def xal_list_to_v256[A](xs: list[A]) -> list[list[A]]:
    if (xs is None):
        return []
    else:
        return xal_v256_chunks(xs, None)

# Bounds-checked O(1) lookup into a 2-level 256-way vector by flat index.
def xal_v256_ref[A](v: list[list[A]], idx: int) -> A:
    hi = (idx >> 8)
    lo = (idx & 255)
    if ((idx < 0) or (hi >= al_len(v))):
        raise RuntimeError("Relocation symbol index out of bounds")
    else:
        blk = al_at(v, hi)
        if (lo >= al_len(blk)):
            raise RuntimeError("Relocation symbol index out of bounds")
        else:
            return al_at(blk, lo)

# String comparison & 100% tail-recursive natural bottom-up merge sort
# Compare bytes from the first nonmatching word or the remaining short suffix.
def xal_str_cmp_byte_loop(a: str, b: str, i: int, lim: int) -> int:
    if (i >= lim):
        return 0
    else:
        ca = al_at(a, i)
        cb = al_at(b, i)
        if al_num_eq(ca, cb):
            return xal_str_cmp_byte_loop(a, b, al_wrap((i + 1)), lim)
        elif (ca < cb):
            return -1
        else:
            return 1

# Skip equal four-byte chunks of shared prefixes without changing byte order on a mismatch.
def xal_str_cmp_loop(a: str, b: str, i: int, lim: int) -> int:
    if ((al_wrap((i + 4)) <= lim) and al_num_eq(bytes_u32_at(a, i), bytes_u32_at(b, i))):
        return xal_str_cmp_loop(a, b, al_wrap((i + 4)), lim)
    else:
        return xal_str_cmp_byte_loop(a, b, i, lim)

# Return true if string a is lexicographically less than string b.
def xal_str_lt_(a: str, b: str) -> bool:
    la = al_len(a)
    lb = al_len(b)
    lim = (la if (la < lb) else lb)
    c = xal_str_cmp_loop(a, b, 0, lim)
    if al_num_eq(c, 0):
        return al_bool((la < lb))
    else:
        return al_bool((c < 0))

# Merge two sorted lists of (string . value) pairs in ascending car order.
def xal_merge_str_car[V](a: list[tuple[str, V]], b: list[tuple[str, V]], acc: list[tuple[str, V]]) -> list[tuple[str, V]]:
    if (a is None):
        return xal_rev_append(acc, b)
    elif (b is None):
        return xal_rev_append(acc, a)
    elif al_truthy(xal_str_lt_(caar(b), caar(a))):
        return xal_merge_str_car(a, tail(b), cons(head(b), acc))
    else:
        return xal_merge_str_car(tail(a), b, cons(head(a), acc))

# Pairwise-merge adjacent sorted runs of (string . value) pairs.
def xal_merge_str_pass[V](runs: list[list[tuple[str, V]]], acc: list[list[tuple[str, V]]]) -> list[list[tuple[str, V]]]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xal_merge_str_pass(tail(tail(runs)), cons(xal_merge_str_car(head(runs), head(tail(runs)), None), acc))

# Extract ascending natural runs from a list of (string . value) pairs for bottom-up merge sort.
def xal_runs_str_car[V](xs: list[tuple[str, V]], cur_rev: list[tuple[str, V]], runs: list[list[tuple[str, V]]]) -> list[list[tuple[str, V]]]:
    if (xs is None):
        return reverse((runs if (cur_rev is None) else cons(reverse(cur_rev), runs)))
    else:
        x = head(xs)
        if ((cur_rev is None) or (not al_truthy(xal_str_lt_(head(x), caar(cur_rev))))):
            return xal_runs_str_car(tail(xs), cons(x, cur_rev), runs)
        else:
            return xal_runs_str_car(tail(xs), [x], cons(reverse(cur_rev), runs))

# Repeatedly merge sorted (string . value) runs until a single sorted list remains.
def xal_msort_str_runs[V](runs: list[list[tuple[str, V]]]) -> list[tuple[str, V]]:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xal_msort_str_runs(xal_merge_str_pass(runs, None))

# Tail-recursively sort an association list by ascending string key for deterministic output.
def xal_sort_by_car_str[V](xs: list[tuple[str, V]]) -> list[tuple[str, V]]:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xal_msort_str_runs(xal_runs_str_car(xs, None, None))

# Merge two sorted lists of strings in ascending lexicographical order.
def xal_merge_str_list(a: XalStrList, b: XalStrList, acc: XalStrList) -> XalStrList:
    if (a is None):
        return xal_rev_append(acc, b)
    elif (b is None):
        return xal_rev_append(acc, a)
    elif al_truthy(xal_str_lt_(head(b), head(a))):
        return xal_merge_str_list(a, tail(b), cons(head(b), acc))
    else:
        return xal_merge_str_list(tail(a), b, cons(head(a), acc))

# Pairwise-merge adjacent sorted runs of strings.
def xal_merge_str_list_pass(runs: list[XalStrList], acc: list[XalStrList]) -> list[XalStrList]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xal_merge_str_list_pass(tail(tail(runs)), cons(xal_merge_str_list(head(runs), head(tail(runs)), None), acc))

# Extract ascending natural runs from a string list for bottom-up merge sort.
def xal_runs_str_list(xs: XalStrList, cur_rev: XalStrList, runs: list[XalStrList]) -> list[XalStrList]:
    if (xs is None):
        return reverse((runs if (cur_rev is None) else cons(reverse(cur_rev), runs)))
    else:
        x = head(xs)
        if ((cur_rev is None) or (not al_truthy(xal_str_lt_(x, head(cur_rev))))):
            return xal_runs_str_list(tail(xs), cons(x, cur_rev), runs)
        else:
            return xal_runs_str_list(tail(xs), [x], cons(reverse(cur_rev), runs))

# Repeatedly merge sorted string runs until one sorted list remains.
def xal_msort_str_list_runs(runs: list[XalStrList]) -> XalStrList:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xal_msort_str_list_runs(xal_merge_str_list_pass(runs, None))

# Tail-recursively sort a list of strings lexicographically for canonical cache/table hashing.
def xal_sort_str_list(xs: XalStrList) -> XalStrList:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xal_msort_str_list_runs(xal_runs_str_list(xs, None, None))

# Merge two sorted lists of (fixnum . value) pairs in ascending car order.
def xal_merge_fx_car[V](a: list[tuple[int, V]], b: list[tuple[int, V]], acc: list[tuple[int, V]]) -> list[tuple[int, V]]:
    if (a is None):
        return xal_rev_append(acc, b)
    elif (b is None):
        return xal_rev_append(acc, a)
    elif (caar(b) < caar(a)):
        return xal_merge_fx_car(a, tail(b), cons(head(b), acc))
    else:
        return xal_merge_fx_car(tail(a), b, cons(head(a), acc))

# Pairwise-merge adjacent sorted runs of (fixnum . value) pairs.
def xal_merge_fx_pass[V](runs: list[list[tuple[int, V]]], acc: list[list[tuple[int, V]]]) -> list[list[tuple[int, V]]]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xal_merge_fx_pass(tail(tail(runs)), cons(xal_merge_fx_car(head(runs), head(tail(runs)), None), acc))

# Extract ascending natural runs from a list of (fixnum . value) pairs.
def xal_runs_fx_car[V](xs: list[tuple[int, V]], cur_rev: list[tuple[int, V]], runs: list[list[tuple[int, V]]]) -> list[list[tuple[int, V]]]:
    if (xs is None):
        return reverse((runs if (cur_rev is None) else cons(reverse(cur_rev), runs)))
    else:
        x = head(xs)
        if ((cur_rev is None) or (head(x) >= caar(cur_rev))):
            return xal_runs_fx_car(tail(xs), cons(x, cur_rev), runs)
        else:
            return xal_runs_fx_car(tail(xs), [x], cons(reverse(cur_rev), runs))

# Repeatedly merge sorted (fixnum . value) runs until one sorted list remains.
def xal_msort_fx_runs[V](runs: list[list[tuple[int, V]]]) -> list[tuple[int, V]]:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xal_msort_fx_runs(xal_merge_fx_pass(runs, None))

# Sort relocation or offset pairs in ascending fixnum order for single-pass binary patching.
def xal_sort_by_car_fx[V](xs: list[tuple[int, V]]) -> list[tuple[int, V]]:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xal_msort_fx_runs(xal_runs_fx_car(xs, None, None))

# Sort job vectors descending by slot `slot` (for LPT scheduling)
# Merge two descending-sorted lists of vectors keyed by fixnum element at slot.
def xal_merge_vdesc(a: XalVecList, b: XalVecList, slot: int, acc: XalVecList) -> XalVecList:
    if (a is None):
        return xal_rev_append(acc, b)
    elif (b is None):
        return xal_rev_append(acc, a)
    elif (al_at(head(b), slot) > al_at(head(a), slot)):
        return xal_merge_vdesc(a, tail(b), slot, cons(head(b), acc))
    else:
        return xal_merge_vdesc(tail(a), b, slot, cons(head(a), acc))

# Pairwise-merge adjacent descending-sorted vector runs by slot.
def xal_merge_vdesc_pass(runs: list[XalVecList], slot: int, acc: list[XalVecList]) -> list[XalVecList]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xal_merge_vdesc_pass(tail(tail(runs)), slot, cons(xal_merge_vdesc(head(runs), head(tail(runs)), slot, None), acc))

# Extract descending natural runs of job vectors by slot for Longest-Processing-Time scheduling.
def xal_runs_vdesc(xs: XalVecList, slot: int, cur_rev: XalVecList, runs: list[XalVecList]) -> list[XalVecList]:
    if (xs is None):
        return reverse((runs if (cur_rev is None) else cons(reverse(cur_rev), runs)))
    else:
        x = head(xs)
        if ((cur_rev is None) or (al_at(x, slot) <= al_at(head(cur_rev), slot))):
            return xal_runs_vdesc(tail(xs), slot, cons(x, cur_rev), runs)
        else:
            return xal_runs_vdesc(tail(xs), slot, [x], cons(reverse(cur_rev), runs))

# Repeatedly merge descending vector runs until a single sorted list remains.
def xal_msort_vdesc_runs(runs: list[XalVecList], slot: int) -> XalVecList:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xal_msort_vdesc_runs(xal_merge_vdesc_pass(runs, slot, None), slot)

# Sort parallel compile job vectors descending by estimated cost (size) for LPT load balancing.
def xal_sort_vdesc(xs: XalVecList, slot: int) -> XalVecList:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xal_msort_vdesc_runs(xal_runs_vdesc(xs, slot, None, None), slot)

# Path Helpers
# Scan backward from index i to find the last occurrence of byte b, or -1 if absent.
def xal_rfind_byte(s: str, b: int, i: int) -> int:
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), b):
        return i
    else:
        return xal_rfind_byte(s, b, al_wrap((i - 1)))

# Return the parent directory portion of a POSIX path.
def xal_path_dirname(p: str) -> str:
    n = al_len(p)
    idx = xal_rfind_byte(p, 47, al_wrap((n - 1)))
    if (idx < 0):
        return "."
    elif al_num_eq(idx, 0):
        return "/"
    else:
        return al_sub(p, 0, idx)

# Return the final filename component of a POSIX path.
def xal_path_basename(p: str) -> str:
    n = al_len(p)
    idx = xal_rfind_byte(p, 47, al_wrap((n - 1)))
    if (idx < 0):
        return p
    else:
        return al_sub(p, al_wrap((idx + 1)), n)

# Join two path components with a single slash, omitting empty or '.' prefixes.
def xal_path_join(a: str, b: str) -> str:
    la = al_len(a)
    if (al_num_eq(la, 0) or al_equal(a, ".")):
        return b
    elif al_num_eq(al_at(a, al_wrap((la - 1))), 47):
        return (a + b)
    else:
        return (a + "/" + b)

# Strip the trailing '.ext' suffix from a filename when a dot appears after index 0.
def xal_strip_ext(name: str) -> str:
    n = al_len(name)
    idx = xal_rfind_byte(name, 46, al_wrap((n - 1)))
    if (idx > 0):
        return al_sub(name, 0, idx)
    else:
        return name

# Check whether a byte is safe for sanitized cache filenames (alphanumeric, '_', '-', '.').
def xal_is_stem_ok(c: int) -> bool:
    return (
        (al_bool((c >= 48)) and al_bool((c <= 57))) or
        (
            (al_bool((c >= 65)) and al_bool((c <= 90))) or
            (
                (al_bool((c >= 97)) and al_bool((c <= 122))) or
                (al_bool(al_num_eq(c, 95)) or (al_bool(al_num_eq(c, 45)) or al_bool(al_num_eq(c, 46))))
            )
        )
    )

# Collapse runs of unsafe path characters into single underscores to form a safe cache stem.
def xal_safe_stem_loop(s: str, i: int, n: int, in_bad: bool, acc: XalStrList) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        if al_truthy(xal_is_stem_ok(c)):
            return xal_safe_stem_loop(s, al_wrap((i + 1)), n, None, cons(bytes_byte(c), acc))
        elif al_truthy(in_bad):
            return xal_safe_stem_loop(s, al_wrap((i + 1)), n, True, acc)
        else:
            return xal_safe_stem_loop(s, al_wrap((i + 1)), n, True, cons("_", acc))

# Sanitize a source filename stem for cache artifact naming, using fallback if empty.
def xal_safe_stem(raw: str, fallback: str) -> str:
    res = xal_safe_stem_loop(raw, 0, al_len(raw), None, None)
    if al_num_eq(al_len(res), 0):
        return fallback
    else:
        return res

# Create each missing directory prefix along dir using sys-mkdir.
# !caps: !fs-rw
def xal_mkdir_p_loop(dir: str, pos: int, n: int) -> bool:
    if (pos >= n):
        return sys_mkdir(dir)
    else:
        sl = string_find(dir, "/", pos)
        if (sl < 0):
            return sys_mkdir(dir)
        else:
            if (sl > 0):
                sys_mkdir(al_sub(dir, 0, sl))
            return xal_mkdir_p_loop(dir, al_wrap((sl + 1)), n)

# Ensure a directory and all its parents exist on disk.
# !caps: !fs
def xal_mkdir_p(dir: str) -> bool:
    if (al_equal(dir, "") or al_equal(dir, ".") or al_equal(dir, "/")):
        return True
    else:
        st = sys_stat(dir)
        if (al_truthy(st) and al_truthy(nth(3, st))):
            return True
        else:
            return xal_mkdir_p_loop(dir, 1, al_len(dir))

# Write bytes to a timestamped temp file beside path and atomically rename into place.
# !caps: (!io !fs)
def xal_atomic_write_ts(data: str, path: str, mode: int, tag: str, ts: str) -> bool:
    dir = xal_path_dirname(path)
    base = xal_path_basename(path)
    tmp = xal_path_join(dir, (".tmp_" + tag + "_" + ts + "_" + base))
    xal_mkdir_p(dir)
    bytes_write_file(data, tmp, mode)
    if al_truthy(sys_rename(tmp, path)):
        return True
    else:
        sys_unlink(tmp)
        return None

# Atomically write a file using the current nanosecond clock to disambiguate temp names.
# !caps: (!io !fs)
def xal_atomic_write(data: str, path: str, mode: int, tag: str) -> bool:
    return xal_atomic_write_ts(data, path, mode, tag, str(sys_time_ns()))

# Construct the domain-separated HMAC-SHA256 input binding an artifact's basename and exact bytes.
def xal_mac_msg(path: str, data: str) -> str:
    base = xal_path_basename(path)
    return bytes_concat(["alien-xao-cache-v1\n", str(al_len(base)), ":", base, "\n", data])

# Derive the sidecar HMAC-SHA256 tag path ('<path>.mac') for a cached artifact.
def xal_mac_path(path: str) -> str:
    return (path + ".mac")

# sys-lstat under xa-try: the stat record, nil when the path is missing, or 'err when the probe itself traps
# (EACCES, ENOTDIR, ELOOP, ENAMETOOLONG), so native path walkers fail closed instead of dying with a raw LispError.
# !caps: (!fs-ro !try)
def xal_lstat_or_err(p: str):
    r = xa_try((lambda : sys_lstat(p)))
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return sym("err")

# sys-stat under xa-try that reports an inaccessible path (EACCES, ENOTDIR, ELOOP) like a missing one (nil).
# !caps: (!fs-ro !try)
def xal_stat_quiet(p: str):
    r = xa_try((lambda : sys_stat(p)))
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return None

# sys-lstat under xa-try that reports an inaccessible path like a missing one (nil).
# !caps: (!fs-ro !try)
def xal_lstat_quiet(p: str):
    r = xal_lstat_or_err(p)
    if al_eq(r, sym("err")):
        return None
    else:
        return r

# sys-readlink under xa-try, returning nil when the link cannot be read.
# !caps: (!fs-ro !try)
def xal_readlink_quiet(p: str):
    r = xa_try((lambda : sys_readlink(p)))
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return None

# Read a non-directory file under xa-try, returning nil if missing or unreadable.
# !caps: (!fs-ro !try)
def xal_read_regular(path: str):
    st = xal_stat_quiet(path)
    if ((st is None) or al_truthy(nth(3, st))):
        return None
    else:
        return xal_read_input(path)

# Returns the file bytes only if a valid tag for exactly these bytes exists; else nil.
# !caps: (!fs-ro !try)
def xal_read_authentic(key: str, path: str):
    data = xal_read_regular(path)
    mac = xal_read_regular(xal_mac_path(path))
    if ((not (data is None)) and
        (not (mac is None)) and
        al_num_eq(al_len(mac), 32) and
        al_equal(mac, hmac_sha256(key, xal_mac_msg(path, data)))):
        return data
    else:
        return None

# Verify an artifact's 32-byte HMAC-SHA256 sidecar without !try, returning its bytes or nil on mismatch.
# !caps: !fs-ro
def xal_read_authentic_notry(key: str, path: str):
    data = xal_read_input_notry(path)
    mac = xal_read_input_notry(xal_mac_path(path))
    if ((not (data is None)) and
        (not (mac is None)) and
        al_num_eq(al_len(mac), 32) and
        al_equal(mac, hmac_sha256(key, xal_mac_msg(path, data)))):
        return data
    else:
        return None

# Return true if a cached file exists and passes HMAC-SHA256 authentication under key.
# !caps: (!fs-ro !try)
def xal_authentic_p(key: str, path: str) -> bool:
    return al_bool((not (xal_read_authentic(key, path) is None)))

# Keep the authenticated object bytes for decoding after the entire plan has passed validation.
# !caps: (!fs-ro !try)
def xal_read_plan_objects(key: str, paths: XalStrList, acc: XalStrList):
    if (paths is None):
        return (reverse(acc), True)
    else:
        raw = xal_read_authentic(key, head(paths))
        if (raw is None):
            return (None, None)
        else:
            return xal_read_plan_objects(key, tail(paths), cons(raw, acc))

# Actor worker authenticating plan .xao2 object files in parallel until receiving nil shutdown (catching I/O traps cleanly).
# !caps: (!fs-ro !actors !try)
def xal_plan_obj_worker(parent, key):
    cont = (
        lambda __xar_m:
            (
                None
                if (__xar_m is None)
                else (lambda job: (
                    lambda r:
                        (
                            lambda raw:
                                (send(parent, [sym("ok"), self(), head(job), raw]), True)[-1]
                        )((al_at(r, 1) if al_eq(al_at(r, 0), sym("ok")) else None))
                )(xa_try((lambda : xal_read_authentic_notry(key, tail(job))))))(__xar_m)
            )
    )(recv())
    if al_truthy(cont):
        return xal_plan_obj_worker(parent, key)
    else:
        return None

# Spawn n actor workers for parallel plan-object HMAC authentication.
# !caps: (!fs-ro !actors !try)
def xal_spawn_plan_workers(parent, key, n, acc):
    if (n <= 0):
        return acc
    else:
        return xal_spawn_plan_workers(parent, key, al_wrap((n - 1)), cons(spawn(xal_plan_obj_worker, [parent, key]), acc))

# Coordinator loop feeding indexed plan object paths to workers and collecting authenticated byte buffers.
# !caps: !actors
def xal_plan_pool_loop(rem_jobs, pending, res_map):
    if (pending <= 0):
        return res_map
    else:
        msg = (
            lambda __xar_m:
                (
                    (lambda wpid, idx, raw: [wpid, idx, raw])(__xar_m[1], __xar_m[2], __xar_m[3])
                    if (isinstance(__xar_m, list) and len(__xar_m) == 4 and al_equal(__xar_m[0], sym("ok")) and True and True and True)
                    else None
                )
        )(recv())
        wpid = al_at(msg, 0)
        idx = al_at(msg, 1)
        raw = al_at(msg, 2)
        nmap = map_put(res_map, idx, raw)
        if (rem_jobs is None):
            send(wpid, None)
            return xal_plan_pool_loop(None, al_wrap((pending - 1)), nmap)
        else:
            send(wpid, head(rem_jobs))
            return xal_plan_pool_loop(tail(rem_jobs), pending, nmap)

# Build indexed `(idx . path)` jobs for parallel plan-object authentication.
def xal_mk_idx_path_jobs(paths, idx, acc):
    if (paths is None):
        return reverse(acc)
    else:
        return xal_mk_idx_path_jobs(tail(paths), al_wrap((idx + 1)), cons(cons(idx, head(paths)), acc))

# Reassemble indexed plan-object byte buffers in exact order, returning `(values nil nil)` if any failed auth.
def xal_collect_plan_raws(res_map, i, n, acc):
    if (i >= n):
        return (reverse(acc), True)
    else:
        raw = res_map.get(i)
        if (raw is None):
            return (None, None)
        else:
            return xal_collect_plan_raws(res_map, al_wrap((i + 1)), n, cons(raw, acc))

# Authenticate every plan object. Only dispatch actors when count and byte volume justify copying results.
# local
# !caps: (!fs-ro !actors !try)
def xal_read_plan_objects_par(key: str, paths: XalStrList, workers: int, parallel_work: bool):
    n = xal_list_len(paths)
    if ((not al_truthy(parallel_work)) or (workers <= 1) or (n < 16)):
        return xal_read_plan_objects(key, paths, None)
    else:
        jobs = xal_mk_idx_path_jobs(paths, 0, None)
        nw = xal_min2(workers, n)
        pids = xal_spawn_plan_workers(self(), key, nw, None)
        rem, pend = xal_dispatch_init(pids, jobs, 0)
        res_map = xal_plan_pool_loop(rem, pend, {})
        return xal_collect_plan_raws(res_map, 0, n, None)

# Atomically write a cached artifact and its mode-0600 HMAC-SHA256 sidecar tag.
# !caps: (!io !fs)
def xal_atomic_write_auth_ts(key: str, data: str, path: str, mode: int, tag: str, ts: str) -> bool:
    if al_truthy(xal_atomic_write_ts(data, path, mode, tag, ts)):
        return xal_atomic_write_ts(hmac_sha256(key, xal_mac_msg(path, data)), xal_mac_path(path), 384, (tag + "m"), ts)
    else:
        return None

# Atomically write an authenticated cache artifact and sidecar tag using a fresh timestamp.
# !caps: (!io !fs)
def xal_atomic_write_auth(key: str, data: str, path: str, mode: int, tag: str) -> bool:
    return xal_atomic_write_auth_ts(key, data, path, mode, tag, str(sys_time_ns()))

# Return a POSIX shell snippet setting $me to effective UID via /proc/self/status with /usr/bin/id fallback.
def xal_sh_me_script() -> str:
    return "me=; if [ -r /proc/self/status ]; then while IFS= read -r _sl; do case $_sl in Uid:*) set -- $_sl; me=$3; break;; esac; done < /proc/self/status; fi; [ -n \"$me\" ] || me=$(/usr/bin/id -u); "

# Return the POSIX shell definitions of pgdecide() and pgsafe() (single source of truth audited by xat-pg-fixtures-script).
def xal_pgsafe_defs_script() -> str:
    return ("pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; " + "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; " + "")

# Return the POSIX shell guard validating ancestor ownership and non-world/group-writable permissions (with UPG check) using one batched stat call.
def xal_check_ancestors_script():
    return (xal_pgsafe_defs_script() + "set --; parent=$directory; while :; do " + "if [ -e \"$parent\" ]; then set -- \"$@\" \"$parent\"; fi; " + "[ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; " + "if [ $# -gt 0 ]; then _st=$(/usr/bin/stat -c '%u %a' -- \"$@\"); _nl=$(printf '\\n_'); _nl=${_nl%_}; " + "for _p do _ln=${_st%%\"$_nl\"*}; _st=${_st#*\"$_nl\"}; owner=${_ln%% *}; mode=${_ln#* }; " + "[ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; " + "[ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pgsafe \"$_p\" \"$mode\"; done; fi; ")

# Return the shell script that verifies/generates the per-user 0600 XAO HMAC key outside the cache directory.
def xal_cache_secret_script() -> str:
    return ("set -eu; PATH=/usr/bin:/bin; umask 077; " + xal_sh_me_script() + "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; kd=${kf%/*}; kd=${kd:-/}; " + "else kd=${XDG_CONFIG_HOME:-${HOME:?HOME not set}/.config}/alien; kf=$kd/xao-cache.key; fi; " + "case $kf in /*) ;; *) exit 1;; esac; while [ \"${kd%/}\" != \"$kd\" ] && [ \"$kd\" != / ]; do kd=${kd%/}; done; [ ! -L \"$kd\" ]; directory=$(/usr/bin/realpath -m -- \"$kd\"); " + xal_check_ancestors_script() + "if [ -z \"${ALIEN_XAO_KEY_FILE:-}\" ] && [ ! -d \"$directory\" ]; then /usr/bin/mkdir -p -- \"$directory\"; fi; kd=$directory; kf=$kd/${kf##*/}; " + "[ -d \"$kd\" ] && [ ! -L \"$kd\" ]; " + "if [ ! -e \"$kf\" ] && [ ! -L \"$kf\" ]; then t=$(/usr/bin/mktemp -- \"$kd/.key.XXXXXX\"); " + "head -c 32 /dev/urandom | od -An -v -tx1 | tr -d ' \\n' > \"$t\"; { mv -n -- \"$t\" \"$kf\" || true; }; rm -f -- \"$t\"; fi; " + "[ -f \"$kf\" ] && [ ! -L \"$kf\" ]; " + "_ks=$(/usr/bin/stat -c '%u %a %h' -- \"$kd\" \"$kf\"); _nl=$(printf '\\n_'); _nl=${_nl%_}; " + "_l1=${_ks%%\"$_nl\"*}; _l2=${_ks#*\"$_nl\"}; " + "set -- $_l1; [ \"$1\" = \"$me\" ]; [ $((0$2 & 022)) -eq 0 ]; " + "set -- $_l2; [ \"$1\" = \"$me\" ]; [ $((0$2 & 077)) -eq 0 ]; [ \"$3\" = 1 ]; " + "k=$(/usr/bin/cat -- \"$kf\"); [ ${#k} -ge 32 ]; printf '%s\\0%s' \"$kf\" \"$k\"")

# Returns (values secret-or-nil key-path-or-nil err-or-nil)
# Establish or load the private per-user HMAC cache key and return both the secret and its file path.
# !caps: !exec
def xal_resolve_cache_secret_with_path():
    res = sys_exec(["/bin/sh", "-c", xal_cache_secret_script()], "")
    out = head(tail(res))
    nul = (bytes_find_byte(out, 0, 0) if al_num_eq(head(res), 0) else -1)
    if (al_num_eq(head(res), 0) and (nul > 0) and (al_wrap((al_len(out) - al_wrap((nul + 1)))) >= 32)):
        return (al_sub(out, al_wrap((nul + 1)), al_len(out)), al_sub(out, 0, nul), None)
    else:
        return (None, None, ("Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory): " + xal_tail_str(nth(2, res), 300)))

# Returns (values secret-or-nil err-or-nil)
# Establish or load the private per-user HMAC cache key, discarding its file path.
# !caps: !exec
def xal_resolve_cache_secret():
    secret, _kp, err = xal_resolve_cache_secret_with_path()
    return (secret, err)

# Verify output ancestor permissions and create a private 0700 staging directory beside the final ELF path.
# !caps: (!fs !exec)
def xal_output_staging(path: str):
    dir = xal_path_dirname(path)
    check = ("set -eu; umask 077; directory=$(/usr/bin/realpath -m -- \"$1\"); " + xal_sh_me_script() + xal_check_ancestors_script() + "[ -d \"$directory\" ] || /usr/bin/mkdir -p -- \"$directory\"; " + "exec /usr/bin/mktemp -d -- \"$directory/.alien-xao.XXXXXXXX\"")
    res = sys_exec(["/bin/sh", "-c", check, "_", dir], "")
    out = head(tail(res))
    if ((not al_num_eq(head(res), 0)) or (al_len(out) < 2)):
        return (None, "Cannot stage XAO output under an untrusted or inaccessible directory")
    else:
        return (al_sub(out, 0, al_wrap((al_len(out) - 1))), None)

# Remove an empty staging directory via /bin/rmdir (falling back to /bin/rm -rf if files remain).
# !caps: !exec
def xal_rm_empty_stage(dir):
    if (al_truthy(dir) and (al_len(dir) > 0)):
        r = sys_exec(["/bin/rmdir", "--", dir], "")
        if al_num_eq(head(r), 0):
            return None
        else:
            return xal_rm_temp_dir(dir)
    else:
        return None

# Write the linked ELF64 executable (mode 0755) into a trusted staging dir and atomically rename it into place.
# !caps: (!fs !exec !try)
def xal_publish_elf(data: str, path: str) -> bool:
    staging, err = xal_output_staging(path)
    if al_truthy(err):
        return None
    else:
        file = xal_path_join(staging, "elf")
        destination = xal_path_join(xal_path_dirname(staging), xal_path_basename(path))
        written = xa_try((lambda : bytes_write_file(data, file, 493)))
        published = (sys_rename(file, destination) if al_eq(al_at(written, 0), sym("ok")) else None)
        xal_rm_empty_stage(staging)
        return published

# Publish a linked ELF64 binary using preflight-verified private dir (zero forks) or pre-created staging dir.
# !caps: (!fs !exec !try)
def xal_publish_elf_with_stage(data, path, stage_info):
    if (stage_info is None):
        return xal_publish_elf(data, path)
    elif al_eq(al_at(stage_info, 0), sym("priv")):
        odir = al_at(stage_info, 1)
        ts = al_at(stage_info, 2)
        base = xal_path_basename(path)
        dest = xal_path_join(odir, base)
        tmp = xal_path_join(odir, (".tmp_elf_" + ts + "_" + al_sub(xal_hash16(base), 0, 8)))
        written = xa_try((lambda : bytes_write_file(data, tmp, 493)))
        if (al_eq(al_at(written, 0), sym("ok")) and al_truthy(sys_rename(tmp, dest))):
            return True
        else:
            sys_unlink(tmp)
            return None
    else:
        staging = al_at(stage_info, 1)
        file = xal_path_join(staging, "elf")
        destination = xal_path_join(xal_path_dirname(staging), xal_path_basename(path))
        written = xa_try((lambda : bytes_write_file(data, file, 493)))
        published = (sys_rename(file, destination) if al_eq(al_at(written, 0), sym("ok")) else None)
        xal_rm_empty_stage(staging)
        return published

# Map a 4-bit nibble (0..15) to its lowercase hexadecimal digit string.
def xal_hex_ch(n: int) -> str:
    __xar_case_k = n
    if al_equal(__xar_case_k, 0):
        return "0"
    elif al_equal(__xar_case_k, 1):
        return "1"
    elif al_equal(__xar_case_k, 2):
        return "2"
    elif al_equal(__xar_case_k, 3):
        return "3"
    elif al_equal(__xar_case_k, 4):
        return "4"
    elif al_equal(__xar_case_k, 5):
        return "5"
    elif al_equal(__xar_case_k, 6):
        return "6"
    elif al_equal(__xar_case_k, 7):
        return "7"
    elif al_equal(__xar_case_k, 8):
        return "8"
    elif al_equal(__xar_case_k, 9):
        return "9"
    elif al_equal(__xar_case_k, 10):
        return "a"
    elif al_equal(__xar_case_k, 11):
        return "b"
    elif al_equal(__xar_case_k, 12):
        return "c"
    elif al_equal(__xar_case_k, 13):
        return "d"
    elif al_equal(__xar_case_k, 14):
        return "e"
    else:
        return "f"

# Format a 32-bit unsigned integer as an 8-character lowercase hexadecimal string.
def xal_u32_hex8(u: int) -> str:
    return bytes_concat(
        [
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

# Pack one byte's two lowercase hex digits into a little-endian 16-bit word.
# local
def xal_hex_pair_word(b: int) -> int:
    digits = "0123456789abcdef"
    hi = al_at(digits, (b >> 4))
    lo = al_at(digits, (b & 15))
    return (hi | al_wrap((lo << 8)))

# Encode pairs of digest bytes with a single string allocation per four hex digits.
# local
def xal_digest_hex_loop(d: str, i: int, n: int, acc: XalStrList) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        a = xal_hex_pair_word(al_at(d, i))
        b = xal_hex_pair_word(al_at(d, al_wrap((i + 1))))
        four = bytes_u32((a | al_wrap((b << 16))))
        return xal_digest_hex_loop(d, al_wrap((i + 2)), n, cons(four, acc))

# Compute the full 64-character lowercase SHA-256 hex digest of a byte string.
def xal_hash16(s: str) -> str:
    return xal_digest_hex_loop(sha256(s), 0, 32, None)

# Return the 8-hex-char prefix of a string's SHA-256 digest for compact artifact naming.
def xal_hash8(s: str) -> str:
    return xal_digest_hex_loop(sha256(s), 0, 4, None)

# SHA-256 over an unambiguous (u64 length-prefixed) encoding of the parts.
def xal_hash16_multi_loop(xs: XalStrList, acc: XalStrList) -> str:
    if (xs is None):
        return xal_hash16(bytes_concat(reverse(acc)))
    else:
        return xal_hash16_multi_loop(tail(xs), cons(head(xs), cons(bytes_u64(al_len(head(xs))), acc)))

# Compute a length-prefixed SHA-256 content identity over a list of byte strings.
def xal_hash16_multi(xs: XalStrList) -> str:
    return xal_hash16_multi_loop(xs, None)

# Hash a string with SHA-256 and return its lowercase hex digest.
def xal_sha256_hex(s: str) -> str:
    return xal_hash16(s)

# Encode a list of strings with '<len>:<bytes>\n' framing for unambiguous multi-part hashing.
def xal_frame_parts_loop(xs: XalStrList, acc: XalStrList) -> str:
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        x = head(xs)
        return xal_frame_parts_loop(tail(xs), cons("\n", cons(x, cons(":", cons(str(al_len(x)), acc)))))

# Compute an unambiguous SHA-256 hex digest over framed multi-part inputs.
def xal_sha256_multi_hex(xs: XalStrList) -> str:
    return xal_sha256_hex(xal_frame_parts_loop(xs, None))

# Decode one ASCII hex digit byte to 0..15, or -1 if invalid.
def xal_hex_nib(c: int) -> int:
    if ((c >= 48) and (c <= 57)):
        return al_wrap((c - 48))
    elif ((c >= 97) and (c <= 102)):
        return al_wrap((c - 87))
    elif ((c >= 65) and (c <= 70)):
        return al_wrap((c - 55))
    else:
        return -1

# Decode the remaining (<8 hex chars) byte pairs at the end of a hex-encoded XAO1 section.
def xal_hex_dec_tail(s: str, i: int, end: int, acc: XalStrList):
    if (i >= end):
        return (bytes_concat(reverse(acc)), None)
    else:
        hi = xal_hex_nib(al_at(s, i))
        lo = xal_hex_nib(al_at(s, al_wrap((i + 1))))
        if ((hi < 0) or (lo < 0)):
            return (None, "Invalid hex digit")
        else:
            return xal_hex_dec_tail(s, al_wrap((i + 2)), end, cons(bytes_byte((al_wrap((hi << 4)) | lo)), acc))

# Fast-path decode 8 hex digits (4 bytes) per iteration into little-endian u32 chunks.
def xal_hex_dec_u32(s: str, i: int, lim: int, end: int, acc: XalStrList):
    if (i > lim):
        return xal_hex_dec_tail(s, i, end, acc)
    else:
        n0 = xal_hex_nib(al_at(s, i))
        n1 = xal_hex_nib(al_at(s, al_wrap((i + 1))))
        n2 = xal_hex_nib(al_at(s, al_wrap((i + 2))))
        n3 = xal_hex_nib(al_at(s, al_wrap((i + 3))))
        n4 = xal_hex_nib(al_at(s, al_wrap((i + 4))))
        n5 = xal_hex_nib(al_at(s, al_wrap((i + 5))))
        n6 = xal_hex_nib(al_at(s, al_wrap((i + 6))))
        n7 = xal_hex_nib(al_at(s, al_wrap((i + 7))))
        if ((((n0 | n1) | (n2 | n3)) | ((n4 | n5) | (n6 | n7))) < 0):
            return (None, "Invalid hex digit")
        else:
            b0 = (al_wrap((n0 << 4)) | n1)
            b1 = (al_wrap((n2 << 4)) | n3)
            b2 = (al_wrap((n4 << 4)) | n5)
            b3 = (al_wrap((n6 << 4)) | n7)
            w = (b0 | (al_wrap((b1 << 8)) | (al_wrap((b2 << 16)) | al_wrap((b3 << 24)))))
            return xal_hex_dec_u32(s, al_wrap((i + 8)), lim, end, cons(bytes_u32(w), acc))

# Decode an even-length hex slice [start, end) into raw section bytes.
def xal_hex_decode(s: str, start: int, end: int):
    len_2 = al_wrap((end - start))
    if al_num_eq(len_2, 0):
        return ("", None)
    elif (not al_num_eq((len_2 & 1), 0)):
        return (None, "Odd-length hex string")
    else:
        return xal_hex_dec_u32(s, start, al_wrap((end - 8)), end, None)

# Tail-recursively encode raw section bytes into lowercase hexadecimal.
def xal_hex_enc_loop(s: str, i: int, n: int, acc: XalStrList) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        b = al_at(s, i)
        return xal_hex_enc_loop(s, al_wrap((i + 1)), n, cons(xal_hex_ch((b & 15)), cons(xal_hex_ch((b >> 4)), acc)))

# Encode a binary string into lowercase hexadecimal for XAO1 ASCII serialization.
def xal_hex_encode(s: str) -> str:
    return xal_hex_enc_loop(s, 0, al_len(s), None)

# Parse unsigned decimal digits within a slice, guarding against fixnum overflow.
def xal_parse_int_digits(s: str, i: int, end: int, acc: int):
    if (i >= end):
        return (acc, True)
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            if (acc > 100000000000000):
                return (0, None)
            else:
                return xal_parse_int_digits(s, al_wrap((i + 1)), end, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
        else:
            return (0, None)

# Parse an optional-sign decimal integer directly from a string slice without allocating substrings.
def xal_parse_int_slice(s: str, start: int, end: int):
    if (start >= end):
        return (0, None)
    elif al_num_eq(al_at(s, start), 45):
        if al_num_eq(al_wrap((start + 1)), end):
            return (0, None)
        else:
            v, ok = xal_parse_int_digits(s, al_wrap((start + 1)), end, 0)
            if al_truthy(ok):
                return (al_wrap((0 - v)), True)
            else:
                return (0, None)
    else:
        return xal_parse_int_digits(s, start, end, 0)

# Check that every byte in [i, end) is an ASCII decimal digit.
def xal_all_digits_slice(s: str, i: int, end: int) -> bool:
    if (i >= end):
        return True
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xal_all_digits_slice(s, al_wrap((i + 1)), end)
        else:
            return None

# Test whether slice [start, end) syntactically represents an optional-sign decimal integer.
def xal_is_int_slice(s: str, start: int, end: int) -> bool:
    if (start >= end):
        return None
    elif al_num_eq(al_at(s, start), 45):
        return (xal_all_digits_slice(s, al_wrap((start + 1)), end) if (al_wrap((start + 1)) < end) else None)
    else:
        return xal_all_digits_slice(s, start, end)

# Parse unsigned decimal digits up to the signed 61-bit fixnum maximum for capability/uniqueness masks.
def xal_parse_u60_digits(s: str, i: int, end: int, acc: int):
    if (i >= end):
        return (acc, True)
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            d = al_wrap((c - 48))
            if ((acc > 115292150460684697) or (al_num_eq(acc, 115292150460684697) and (d > 5))):
                return (0, None)
            else:
                return xal_parse_u60_digits(s, al_wrap((i + 1)), end, al_wrap((al_wrap((acc * 10)) + d)))
        else:
            return (0, None)

# Parse a non-negative 60-bit mask integer directly from a string slice.
def xal_parse_u60_slice(s: str, start: int, end: int):
    if (start >= end):
        return (0, None)
    else:
        return xal_parse_u60_digits(s, start, end, 0)

# Detect whether obj-id uses the per-unit local symbol prefix ('o..._') separating private symbols from globals.
def xal_obj_has_local_pfx(obj_id: str) -> bool:
    n = al_len(obj_id)
    return (
        al_bool((n >= 3)) and
        (
            al_bool((not al_equal(obj_id, "_runtime"))) and
            (
                al_bool(al_num_eq(al_at(obj_id, 0), 111)) and
                al_bool(al_num_eq(al_at(obj_id, al_wrap((n - 1))), 95))
            )
        )
    )

# Check whether a symbol name ends with '_body' (used to identify internal tail-entry labels).
def xal_body_suffix_p(sym_2: str) -> bool:
    n = al_len(sym_2)
    return (string_eq_at(sym_2, al_wrap((n - 5)), "_body") if (n >= 5) else None)

# Every compiler-emitted public function has a corresponding closure.
# Older XAO1 compilers also emitted tail entries under xfn:*_body.
def xal_body_name_closures(defs: list[XalStrIntPair], acc: XalStrSet) -> XalStrSet:
    if (defs is None):
        return acc
    else:
        sym_2 = head(head(defs))
        return xal_body_name_closures(tail(defs), (
            map_put(acc, sym_2, True)
            if (al_truthy(string_eq_at(sym_2, 0, "xclo:")) and al_truthy(xal_body_suffix_p(sym_2)))
            else acc
        ))

# Test whether a symbol belongs exclusively to this object unit via its obj-id prefix.
def xal_is_private_sym(sym_2: str, obj_id: str, has_pfx: bool) -> bool:
    return (string_eq_at(sym_2, 0, obj_id) if al_truthy(has_pfx) else None)

# Identify unit-private .text labels (xbody:* and unexported xfn:*_body tail entries).
def xal_is_private_text_sym(sym_2: str, body_closures: XalStrSet) -> bool:
    return al_or(
        string_eq_at(sym_2, 0, "xbody:"),
        lambda: (
            (
                al_bool((not (("xclo:" + xal_slice_opt(sym_2, 4, al_len(sym_2))) in body_closures)))
                if al_truthy(xal_body_suffix_p(sym_2))
                else None
            )
            if al_truthy(string_eq_at(sym_2, 0, "xfn:"))
            else None
        )
    )

# Split defs into (global-defs-bin, updated-loc-map) where loc-map[sym] = 0x80000000 | (sec<<29) | off
def xal_split_defs_loop(defs: list[XalStrIntPair], obj_id: str, has_pfx: bool, sec: int, sec_len: int, loc_map: XalIntMap, body_closures, gacc: XalStrList) -> list[Any]:
    if (defs is None):
        return [("" if (gacc is None) else bytes_concat(reverse(gacc))), loc_map]
    else:
        d = head(defs)
        sym_2 = head(d)
        off = tail(d)
        if ((off < 0) or
            (off > sec_len) or
            (off >= 536870912) or
            ((al_num_eq(sec, 1) or al_num_eq(sec, 2)) and al_num_eq(sec_len, 0))):
            raise RuntimeError(("Object " + obj_id + ": def " + sym_2 + " offset " + str(off) + " out of range"))
        elif (al_truthy(xal_is_private_sym(sym_2, obj_id, has_pfx)) or
            (al_num_eq(sec, 0) and al_truthy(xal_is_private_text_sym(sym_2, body_closures)))):
            code = (2147483648 | (al_wrap((sec << 29)) | off))
            return xal_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, map_put(loc_map, sym_2, code), body_closures, gacc)
        else:
            return xal_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, loc_map, body_closures, cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(off), gacc))))

# Partition section definitions into packed global defs binary and a local target-code map.
def xal_split_defs(defs: list[XalStrIntPair], obj_id: str, has_pfx: bool, sec: int, sec_len: int, loc_map: XalIntMap, body_closures):
    r = xal_split_defs_loop(defs, obj_id, has_pfx, sec, sec_len, loc_map, body_closures, None)
    return (al_at(r, 0), al_at(r, 1))

# Split cdata defs into (other-global-defs-bin, xclo-defs-bin, updated-loc-map, local-xclo-map)
def xal_split_cdata_defs_loop(defs: list[XalStrIntPair], obj_id: str, has_pfx: bool, clen: int, loc_map: XalIntMap, xclo_map: XalIntMap, gacc: XalStrList, xacc: XalStrList) -> list[Any]:
    if (defs is None):
        return [
            ("" if (gacc is None) else bytes_concat(reverse(gacc))),
            ("" if (xacc is None) else bytes_concat(reverse(xacc))),
            loc_map,
            xclo_map
        ]
    else:
        d = head(defs)
        sym_2 = head(d)
        off = tail(d)
        if ((off < 0) or (off > clen) or (off >= 536870912) or al_num_eq(clen, 0)):
            raise RuntimeError(("Object " + obj_id + ": CDATA_DEF " + sym_2 + " offset " + str(off) + " out of range"))
        elif al_truthy(xal_is_private_sym(sym_2, obj_id, has_pfx)):
            code = (2147483648 | (1610612736 | off))
            return xal_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, map_put(loc_map, sym_2, code), xclo_map, gacc, xacc)
        elif ((al_len(sym_2) >= 5) and al_truthy(string_eq_at(sym_2, 0, "xclo:"))):
            return xal_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, map_put(xclo_map, sym_2, off), gacc, cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(off), xacc))))
        else:
            return xal_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, xclo_map, cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(off), gacc))), xacc)

# Partition .cdata defs into global defs, deferred xclo:* closure defs, and unit-local offset maps.
def xal_split_cdata_defs(defs: list[XalStrIntPair], meta: list[Any], loc_map: XalIntMap):
    r = xal_split_cdata_defs_loop(defs, al_at(meta, 0), al_at(meta, 1), al_at(meta, 2), loc_map, {}, None, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Resolve relocations against local target codes or intern external symbol names into dense indices.
def xal_intern_rels_loop(rels: list[XalIntStrPair], loc_map: XalIntMap, smap: XalIntMap, srev: XalStrList, cnt: int, out: list[XalIntPair]) -> list[Any]:
    if (rels is None):
        return [reverse(out), smap, srev, cnt]
    else:
        r = head(rels)
        off = head(r)
        sym_2 = tail(r)
        lv = loc_map.get(sym_2)
        if al_truthy(lv):
            return xal_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, lv), out))
        else:
            sv = smap.get(sym_2)
            if al_truthy(sv):
                return xal_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, sv), out))
            else:
                return xal_intern_rels_loop(tail(rels), loc_map, map_put(smap, sym_2, cnt), cons(sym_2, srev), al_wrap((cnt + 1)), cons(cons(off, cnt), out))

# Intern a section's relocations into local target codes and external symbol table indices.
def xal_intern_rels(rels: list[XalIntStrPair], loc_map: XalIntMap, smap: XalIntMap, srev: XalStrList, cnt: int):
    r = xal_intern_rels_loop(rels, loc_map, smap, srev, cnt, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Serialize sorted (offset . target_code) relocation pairs into packed 8-byte binary records.
def xal_pack_rel_pairs_loop(rps: list[XalIntPair], acc: XalStrList) -> str:
    if (rps is None):
        return bytes_concat(reverse(acc))
    else:
        p = head(rps)
        return xal_pack_rel_pairs_loop(tail(rps), cons(bytes_u32(tail(p)), cons(bytes_u32(head(p)), acc)))

# Sort x86-64 relocations by offset and pack them into the XAO7 binary relocation table.
def xal_pack_rel_pairs(rps: list[XalIntPair]) -> str:
    if (rps is None):
        return ""
    else:
        return xal_pack_rel_pairs_loop(xal_sort_by_car_fx(rps), None)

# Pair each AArch64 relocation with its low 29-bit byte offset so sorting ignores the 3-bit kind tag.
def xal_tag_off29[V](rps: list[tuple[int, V]], acc: list[tuple[int, tuple[int, V]]]) -> list[tuple[int, tuple[int, V]]]:
    if (rps is None):
        return reverse(acc)
    else:
        p = head(rps)
        return xal_tag_off29(tail(rps), cons(cons((head(p) & 536870911), p), acc))

# Strip temporary 29-bit sort keys after ordering AArch64 relocations by byte offset.
def xal_untag_rel_pairs[V](tagged: list[tuple[int, V]], acc: list[V]) -> list[V]:
    if (tagged is None):
        return reverse(acc)
    else:
        return xal_untag_rel_pairs(tail(tagged), cons(tail(head(tagged)), acc))

# Sort AArch64 relocations by low-29-bit offset and pack them into the XAO7 relocation table.
def xal_pack_rel_pairs_a64(rps: list[XalIntPair]) -> str:
    if (rps is None):
        return ""
    else:
        return xal_pack_rel_pairs_loop(xal_untag_rel_pairs(xal_sort_by_car_fx(xal_tag_off29(rps, None)), None), None)

# Serialize interned external symbol names into u32-length-prefixed binary records.
def xal_pack_syms_loop(syms: XalStrList, acc: XalStrList) -> str:
    if (syms is None):
        return bytes_concat(reverse(acc))
    else:
        s = head(syms)
        return xal_pack_syms_loop(tail(syms), cons(s, cons(bytes_u32(al_len(s)), acc)))

# Parse an '@cdata+<off>' reference into a validated .cdata byte offset (or nil if sym is not an @cdata+ token).
def xal_parse_cdata_ref(sym_2: str, clen: int, need: int):
    if ((al_len(sym_2) >= 7) and al_truthy(string_eq_at(sym_2, 0, "@cdata+"))):
        off, ok = xal_parse_int_slice(sym_2, 7, al_len(sym_2))
        if (al_truthy(ok) and (off >= 0) and (al_wrap((off + need)) <= clen)):
            return off
        else:
            raise RuntimeError(("Malformed @cdata offset: " + sym_2))
    else:
        return None

# Pack EXPORT entries, replacing local xclo/cstr symbols (and @cdata+<off> refs) with validated direct .cdata offsets.
def xal_pack_exports_loop(exps: XalVecList, loc_map: XalIntMap, xclo_map: XalIntMap, clen: int, acc: XalStrList) -> str:
    if (exps is None):
        return bytes_concat(reverse(acc))
    else:
        e = head(exps)
        fn = al_at(e, 0)
        clo = al_at(e, 1)
        cstr = al_at(e, 2)
        ar = al_at(e, 3)
        a0 = cons(fn, cons(bytes_u32(al_len(fn)), acc))
        xoff0 = xal_parse_cdata_ref(clo, clen, 16)
        xoff = (xclo_map.get(clo) if (xoff0 is None) else xoff0)
        a1 = (cons(clo, cons(bytes_u32(al_len(clo)), cons(bytes_u32(4294967295), a0))) if (xoff is None) else (cons(bytes_u32(xoff), a0) if ((xoff >= 0) and (al_wrap((xoff + 16)) <= clen)) else raise_err(("Malformed EXPORT local closure offset: " + clo))))
        coff0 = xal_parse_cdata_ref(cstr, clen, 8)
        lv = (loc_map.get(cstr) if (coff0 is None) else None)
        if (not (coff0 is None)):
            return xal_pack_exports_loop(tail(exps), loc_map, xclo_map, clen, cons(bytes_u32(ar), cons(bytes_u32(coff0), a1)))
        elif (al_truthy(lv) and al_num_eq(((lv >> 29) & 3), 3)):
            coff = (lv & 536870911)
            if ((coff >= 0) and (al_wrap((coff + 8)) <= clen)):
                return xal_pack_exports_loop(tail(exps), loc_map, xclo_map, clen, cons(bytes_u32(ar), cons(bytes_u32(coff), a1)))
            else:
                raise RuntimeError(("Malformed EXPORT local cstring offset: " + cstr))
        else:
            return xal_pack_exports_loop(tail(exps), loc_map, xclo_map, clen, cons(bytes_u32(ar), cons(cstr, cons(bytes_u32(al_len(cstr)), cons(bytes_u32(4294967295), a1)))))

# Check whether a .text definition list defines '_start', identifying the runtime object.
def xal_has_start_def(defs: list[XalStrIntPair]) -> bool:
    if (defs is None):
        return None
    elif al_equal(caar(defs), "_start"):
        return True
    else:
        return xal_has_start_def(tail(defs))

# Serialize a sorted string->u64 map into packed binary [u32 slen, name, u64 val] entries.
def xal_pack_u64_map_loop(keys: XalStrList, mp: XalIntMap, acc: XalStrList) -> str:
    if (keys is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        k = head(keys)
        return xal_pack_u64_map_loop(tail(keys), mp, cons(bytes_u64(al_map_get_or(mp, k, 0)), cons(k, cons(bytes_u32(al_len(k)), acc))))

# Deterministically pack a uniqueness or capability bitmask map into canonical XAO7 binary form.
def xal_pack_u64_map(mp: XalIntMap) -> str:
    keys = map_keys(mp)
    if (keys is None):
        return ""
    else:
        return xal_pack_u64_map_loop(xal_sort_str_list(keys), mp, None)

# Tail-recursively unpack [u32 slen, name, u64 val] entries into a HAMT map.
def xal_unpack_u64_map_loop(bin: str, pos: int, n: int, mp: XalIntMap) -> XalIntMap:
    if (pos >= n):
        return mp
    else:
        nm, p1 = xal_read_str_at(bin, pos)
        val = xal_read_u64_at(bin, p1)
        return xal_unpack_u64_map_loop(bin, al_wrap((p1 + 8)), n, map_put(mp, nm, val))

# Unpack a binary uniqueness or capability bitmask table from an XAO7 object.
def xal_unpack_u64_map(bin: str) -> XalIntMap:
    if al_num_eq(al_len(bin), 0):
        return {}
    else:
        return xal_unpack_u64_map_loop(bin, 0, al_len(bin), {})

# Build a lookup map from every .cdata label to its local byte offset for compact XAO7 BTBL packing.
def xal_build_cdata_off_map(defs: list[XalStrIntPair], mp: XalIntMap) -> XalIntMap:
    if (defs is None):
        return mp
    else:
        d = head(defs)
        return xal_build_cdata_off_map(tail(defs), map_put(mp, head(d), tail(d)))

# Pack one BTBL closure or cstring field as a direct .cdata u32 offset (rejecting out-of-bounds local defs) or external symbol name.
def xal_pack_btbl_field(sym_2: str, cmap: XalIntMap, clen: int, need: int, acc: XalStrList) -> XalStrList:
    if ((al_len(sym_2) >= 7) and al_truthy(string_eq_at(sym_2, 0, "@cdata+"))):
        off, ok = xal_parse_int_slice(sym_2, 7, al_len(sym_2))
        if (al_truthy(ok) and (off >= 0) and (al_wrap((off + need)) <= clen)):
            return cons(bytes_u32(off), acc)
        else:
            raise RuntimeError(("Malformed BTBL @cdata offset: " + sym_2))
    else:
        off = cmap.get(sym_2)
        if (not (off is None)):
            if ((off >= 0) and (al_wrap((off + need)) <= clen)):
                return cons(bytes_u32(off), acc)
            else:
                raise RuntimeError(("Malformed BTBL local .cdata offset: " + sym_2))
        else:
            return cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(4294967295), acc)))

# Pack BTBL (clo . cstr) pairs into compact XAO7 binary records.
def xal_pack_btbl_loop(btbl: list[XalStrPair], cmap: XalIntMap, clen: int, acc: XalStrList) -> str:
    if (btbl is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        e = head(btbl)
        __th_1 = acc
        __th_2 = xal_pack_btbl_field(head(e), cmap, clen, 16, __th_1)
        __th_3 = xal_pack_btbl_field(tail(e), cmap, clen, 1, __th_2)
        return xal_pack_btbl_loop(tail(btbl), cmap, clen, __th_3)

# Assemble the 25-slot packed XaoObject vector from raw parsed sections, pre-resolving local relocs, exports, and BTBL.
def xal_build_obj_full(obj_id: str, init_sym, is_rt: bool, text_b: str, text_defs: list[XalStrIntPair], text_rel32: list[XalIntStrPair], gdata_b: str, gdata_defs: list[XalStrIntPair], mdata_b: str, mdata_defs: list[XalStrIntPair], cdata_b: str, cdata_defs: list[XalStrIntPair], cdata_rel64: list[XalIntStrPair], exports: XalVecList, is_a64: bool, btbl: list[XalStrPair], user_text_end) -> list[Any]:
    rt = (
        is_rt
        if al_truthy(is_rt)
        else (
            True
            if al_equal(obj_id, "_runtime")
            else (
                True
                if al_equal(obj_id, "rt")
                else (True if al_equal(obj_id, "runtime") else xal_has_start_def(text_defs))
            )
        )
    )
    has_pfx = (xal_obj_has_local_pfx(obj_id) if (not al_truthy(rt)) else None)
    clen = al_len(cdata_b)
    cmap = ({} if (btbl is None) else xal_build_cdata_off_map(cdata_defs, {}))
    td_bin, lm1 = xal_split_defs(text_defs, obj_id, has_pfx, 0, al_len(text_b), {}, xal_body_name_closures(cdata_defs, {}))
    gd_bin, lm2 = xal_split_defs(gdata_defs, obj_id, has_pfx, 1, al_len(gdata_b), lm1, None)
    md_bin, lm3 = xal_split_defs(mdata_defs, obj_id, has_pfx, 2, al_len(mdata_b), lm2, None)
    cd_bin, xc_bin, lm4, xclo_map = xal_split_cdata_defs(cdata_defs, [obj_id, has_pfx, clen], lm3)
    tr_idx, smap1, srev1, cnt1 = xal_intern_rels(text_rel32, lm4, {}, None, 0)
    cr_idx, _smap2, srev2, _cnt2 = xal_intern_rels(cdata_rel64, lm4, smap1, srev1, cnt1)
    return [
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
        (xal_pack_rel_pairs_a64(tr_idx) if al_truthy(is_a64) else xal_pack_rel_pairs(tr_idx)),
        xal_pack_rel_pairs(cr_idx),
        ("" if (srev2 is None) else xal_pack_syms_loop(reverse(srev2), None)),
        ("" if (exports is None) else xal_pack_exports_loop(exports, lm4, xclo_map, clen, None)),
        xc_bin,
        "",
        "",
        "",
        "",
        None,
        None,
        (True if al_truthy(is_a64) else None),
        ("" if (btbl is None) else xal_pack_btbl_loop(btbl, cmap, clen, None)),
        user_text_end
    ]

# Assemble a 25-slot packed XaoObject vector with no BTBL or user-text-end metadata.
def xal_build_obj_arch(obj_id: str, init_sym, is_rt: bool, text_b: str, text_defs: list[XalStrIntPair], text_rel32: list[XalIntStrPair], gdata_b: str, gdata_defs: list[XalStrIntPair], mdata_b: str, mdata_defs: list[XalStrIntPair], cdata_b: str, cdata_defs: list[XalStrIntPair], cdata_rel64: list[XalIntStrPair], exports: XalVecList, is_a64: bool) -> list[Any]:
    return xal_build_obj_full(obj_id, init_sym, is_rt, text_b, text_defs, text_rel32, gdata_b, gdata_defs, mdata_b, mdata_defs, cdata_b, cdata_defs, cdata_rel64, exports, is_a64, None, None)

# Assemble an x86-64 XaoObject vector from raw parsed XAO1 sections.
def xal_build_obj(obj_id: str, init_sym, is_rt: bool, text_b: str, text_defs: list[XalStrIntPair], text_rel32: list[XalIntStrPair], gdata_b: str, gdata_defs: list[XalStrIntPair], mdata_b: str, mdata_defs: list[XalStrIntPair], cdata_b: str, cdata_defs: list[XalStrIntPair], cdata_rel64: list[XalIntStrPair], exports: XalVecList) -> list[Any]:
    return xal_build_obj_full(obj_id, init_sym, is_rt, text_b, text_defs, text_rel32, gdata_b, gdata_defs, mdata_b, mdata_defs, cdata_b, cdata_defs, cdata_rel64, exports, None, None, None)

# XAO2 (wire magic "XAO7" with pre-resolved local relocs, local export clo/cstr offsets, lazy xclo defs, !unique & effect cap tables, arch flag, BTBL & user_text_end)
def xal_encode_xao2(obj: list[Any]) -> str:
    obj_id = al_at(obj, 0)
    init_sym = al_at(obj, 1)
    init_s = (init_sym if al_truthy(init_sym) else "")
    is_a64 = al_vec_get_or(obj, 22, None)
    flags = ((1 if al_truthy(al_at(obj, 2)) else 0) | ((2 if al_truthy(init_sym) else 0) | ((4 if al_truthy(al_at(obj, 20)) else 0) | ((8 if al_truthy(al_at(obj, 21)) else 0) | (16 if al_truthy(is_a64) else 0)))))
    tb = al_at(obj, 3)
    gb = al_at(obj, 4)
    mb = al_at(obj, 5)
    cb = al_at(obj, 6)
    td = al_at(obj, 7)
    gd = al_at(obj, 8)
    md = al_at(obj, 9)
    cd = al_at(obj, 10)
    tr = al_at(obj, 11)
    cr = al_at(obj, 12)
    rs = al_at(obj, 13)
    ex = al_at(obj, 14)
    xc = al_at(obj, 15)
    ue = al_at(obj, 16)
    uc = al_at(obj, 17)
    ce = al_at(obj, 18)
    cc = al_at(obj, 19)
    bt = (al_at(obj, 23) if (al_len(obj) > 23) else "")
    ute = (al_at(obj, 24) if (al_len(obj) > 24) else None)
    ute_u32 = (4294967295 if (ute is None) else ute)
    return bytes_concat(
        [
            "XAO7",
            bytes_u32(flags),
            bytes_u32(al_len(obj_id)),
            bytes_u32(al_len(init_s)),
            bytes_u32(al_len(tb)),
            bytes_u32(al_len(gb)),
            bytes_u32(al_len(mb)),
            bytes_u32(al_len(cb)),
            bytes_u32(al_len(td)),
            bytes_u32(al_len(gd)),
            bytes_u32(al_len(md)),
            bytes_u32(al_len(cd)),
            bytes_u32(al_len(tr)),
            bytes_u32(al_len(cr)),
            bytes_u32(al_len(rs)),
            bytes_u32(al_len(ex)),
            bytes_u32(al_len(xc)),
            bytes_u32(al_len(ue)),
            bytes_u32(al_len(uc)),
            bytes_u32(al_len(ce)),
            bytes_u32(al_len(cc)),
            bytes_u32(al_len(bt)),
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

# Return the next packed BTBL field offset, or -1 for truncated or out-of-bounds data.
def xal_btbl_field_end(bin: str, pos: int, n: int, clen: int, need: int) -> int:
    p1 = al_wrap((pos + 4))
    if (p1 > n):
        return -1
    else:
        off = bytes_u32_at(bin, pos)
        if al_num_eq(off, 4294967295):
            p2 = al_wrap((p1 + 4))
            if (p2 > n):
                return -1
            else:
                end = al_wrap((p2 + bytes_u32_at(bin, p1)))
                if (end <= n):
                    return end
                else:
                    return -1
        elif (al_wrap((off + need)) <= clen):
            return p1
        else:
            return -1

# Validate packed BTBL framing and local .cdata bounds before exposing an XAO7 payload.
def xal_validate_btbl_bin(bin: str, pos: int, n: int, clen: int) -> bool:
    if al_num_eq(pos, n):
        return True
    elif (al_wrap((pos + 8)) > n):
        return None
    else:
        clo = bytes_u32_at(bin, pos)
        name = bytes_u32_at(bin, al_wrap((pos + 4)))
        if ((not al_num_eq(clo, 4294967295)) and (not al_num_eq(name, 4294967295))):
            return (
                (xal_validate_btbl_bin(bin, al_wrap((pos + 8)), n, clen) if (name < clen) else None)
                if (al_wrap((clo + 16)) <= clen)
                else None
            )
        else:
            p1 = xal_btbl_field_end(bin, pos, n, clen, 16)
            if (p1 < 0):
                return None
            else:
                p2 = xal_btbl_field_end(bin, p1, n, clen, 1)
                return (xal_validate_btbl_bin(bin, p2, n, clen) if (p2 >= 0) else None)

# Accept only CAP_CHECKED masks built from defined capability bits (0..9 = 1023) plus optional verified
# effect-poly closure bit 16, which is meaningless without a non-zero capability mask. BigInt-safe range
# guards run first so a forged 64-bit word can never reach `fxand`.
def xal_cchk_mask_valid_p(v) -> bool:
    return (
        al_bool((v >= 0)) and
        (
            al_bool((v <= 131071)) and
            (
                al_bool(al_num_eq((v & 66559), v)) and
                (al_bool(al_num_eq((v & 65536), 0)) or al_bool(((v & 1023) > 0)))
            )
        )
    )

# Walk a packed CAP_CHECKED section ([u32 slen, name, u64 cmask]*) rejecting bad framing, a non-zero mask
# high word, and any mask bit the linker never validated, so a stale or forged .xao2 cannot smuggle one in.
def xal_validate_cchk_bin(bin: str, pos: int, end: int) -> bool:
    if (pos >= end):
        return al_bool(al_num_eq(pos, end))
    elif (al_wrap((pos + 4)) > end):
        return None
    else:
        slen = bytes_u32_at(bin, pos)
        if ((slen > 268435456) or (slen > al_wrap((end - al_wrap((pos + 4)))))):
            return None
        else:
            vpos = al_wrap((al_wrap((pos + 4)) + slen))
            npos = al_wrap((vpos + 8))
            if (npos > end):
                return None
            else:
                return (
                    (
                        xal_validate_cchk_bin(bin, npos, end)
                        if al_truthy(xal_cchk_mask_valid_p(bytes_u32_at(bin, vpos)))
                        else None
                    )
                    if al_num_eq(bytes_u32_at(bin, al_wrap((vpos + 4))), 0)
                    else None
                )

# Validate XAO7 magic, section lengths, user_text_end, and alignment, and slice a cached binary into a 25-slot XaoObject.
def xal_decode_xao2(raw: str):
    n = al_len(raw)
    if ((n < 92) or (not al_truthy(string_eq_at(raw, 0, "XAO7")))):
        raise RuntimeError("Invalid XAO7 magic or truncated header")
    else:
        flags = bytes_u32_at(raw, 4)
        is_a64 = al_bool((not al_num_eq((flags & 16), 0)))
        l_id = xal_check_sec_len(bytes_u32_at(raw, 8), "obj_id")
        l_in = xal_check_sec_len(bytes_u32_at(raw, 12), "init_sym")
        l_tb = xal_check_sec_len(bytes_u32_at(raw, 16), "text")
        l_gb = xal_check_sec_len(bytes_u32_at(raw, 20), "gdata")
        l_mb = xal_check_sec_len(bytes_u32_at(raw, 24), "mdata")
        l_cb = xal_check_sec_len(bytes_u32_at(raw, 28), "cdata")
        l_td = xal_check_sec_len(bytes_u32_at(raw, 32), "text_defs")
        l_gd = xal_check_sec_len(bytes_u32_at(raw, 36), "gdata_defs")
        l_md = xal_check_sec_len(bytes_u32_at(raw, 40), "mdata_defs")
        l_cd = xal_check_sec_len(bytes_u32_at(raw, 44), "cdata_defs")
        l_tr = xal_check_sec_len(bytes_u32_at(raw, 48), "text_rel32")
        l_cr = xal_check_sec_len(bytes_u32_at(raw, 52), "cdata_rel64")
        l_rs = xal_check_sec_len(bytes_u32_at(raw, 56), "rel_syms")
        l_ex = xal_check_sec_len(bytes_u32_at(raw, 60), "exports")
        l_xc = xal_check_sec_len(bytes_u32_at(raw, 64), "xclo_defs")
        l_ue = xal_check_sec_len(bytes_u32_at(raw, 68), "uexp")
        l_uc = xal_check_sec_len(bytes_u32_at(raw, 72), "uchk")
        l_ce = xal_check_sec_len(bytes_u32_at(raw, 76), "cexp")
        l_cc = xal_check_sec_len(bytes_u32_at(raw, 80), "cchk")
        l_bt = xal_check_sec_len(bytes_u32_at(raw, 84), "btbl")
        ute_raw = bytes_u32_at(raw, 88)
        ute = (None if al_num_eq(ute_raw, 4294967295) else ute_raw)
        p0 = 92
        p1 = al_wrap((p0 + l_id))
        p2 = al_wrap((p1 + l_in))
        p3 = al_wrap((p2 + l_tb))
        p4 = al_wrap((p3 + l_gb))
        p5 = al_wrap((p4 + l_mb))
        p6 = al_wrap((p5 + l_cb))
        p7 = al_wrap((p6 + l_td))
        p8 = al_wrap((p7 + l_gd))
        p9 = al_wrap((p8 + l_md))
        p10 = al_wrap((p9 + l_cd))
        p11 = al_wrap((p10 + l_tr))
        p12 = al_wrap((p11 + l_cr))
        p13 = al_wrap((p12 + l_rs))
        p14 = al_wrap((p13 + l_ex))
        p15 = al_wrap((p14 + l_xc))
        p16 = al_wrap((p15 + l_ue))
        p17 = al_wrap((p16 + l_uc))
        p18 = al_wrap((p17 + l_ce))
        p19 = al_wrap((p18 + l_cc))
        p20 = al_wrap((p19 + l_bt))
        if (not al_num_eq((flags & -32), 0)):
            raise RuntimeError("Malformed XAO7 flags")
        elif al_num_eq(l_id, 0):
            raise RuntimeError("Malformed XAO7 empty obj_id")
        elif (al_truthy(is_a64) and (not al_num_eq((l_tb & 3), 0))):
            raise RuntimeError("Malformed XAO7 AArch64 .text length (not a multiple of 4)")
        elif ((not al_num_eq((l_tr & 7), 0)) or (not al_num_eq((l_cr & 7), 0))):
            raise RuntimeError("Malformed XAO7 relocation table length")
        elif (not al_num_eq(p20, n)):
            raise RuntimeError("Corrupted XAO7 payload length mismatch")
        elif ((not (ute is None)) and
            ((ute < 0) or (ute > l_tb) or (al_truthy(is_a64) and (not al_num_eq((ute & 3), 0))))):
            raise RuntimeError("Malformed XAO7 user_text_end")
        elif (not al_truthy(xal_validate_cchk_bin(raw, p18, p19))):
            raise RuntimeError("Malformed XAO7 cchk section")
        elif (not al_truthy(xal_validate_btbl_bin(raw, p19, p20, l_cb))):
            raise RuntimeError("Malformed XAO7 btbl section")
        else:
            return ([
                xal_slice_opt(raw, p0, p1),
                (None if al_num_eq((flags & 2), 0) else xal_slice_opt(raw, p1, p2)),
                al_bool((not al_num_eq((flags & 1), 0))),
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
                al_bool((not al_num_eq((flags & 4), 0))),
                al_bool((not al_num_eq((flags & 8), 0))),
                is_a64,
                xal_slice_opt(raw, p19, p20),
                ute
            ], None)

# Decode an XAO7 binary payload, converting decoder errors into `(values nil err)` instead of raising.
# !caps: !try
def xal_decode_xao2_safe(raw: str):
    r = xa_try((lambda : (lambda o, e: cons(o, e))(*(xal_decode_xao2(raw)))))
    if al_eq(al_at(r, 0), sym("ok")):
        return (head(al_at(r, 1)), tail(al_at(r, 1)))
    else:
        return (None, str(al_at(r, 1)))

# Authenticate a cached .xao2 file via HMAC-SHA256 and decode its XAO7 payload.
# !caps: (!fs-ro !try)
def xal_load_xao2_file(key: str, path: str):
    raw = xal_read_authentic(key, path)
    if (raw is None):
        return (None, ("Missing or unauthenticated XAO2 cache file: " + path))
    else:
        return xal_decode_xao2_safe(raw)

# XAO1 ASCII Serializer (canonical format matching xa_xao_builder)
# Unpack length-prefixed external relocation symbol strings into a 2-level 256-way vector.
def xal_unpack_syms_v256_loop(bin: str, pos: int, n: int, acc: XalStrList) -> XalStrV256:
    if (pos >= n):
        return xal_list_to_v256(reverse(acc))
    else:
        s, npos = xal_read_str_at(bin, pos)
        return xal_unpack_syms_v256_loop(bin, npos, n, cons(s, acc))

# Build an O(1) 256-way symbol lookup vector from an XAO7 object's rel-syms binary.
def xal_unpack_syms_v256(bin: str) -> XalStrV256:
    return xal_unpack_syms_v256_loop(bin, 0, al_len(bin), None)

# XAO1 name escaping (see xa-xao-esc in src/xa_comp_mod.aln): \\ \s \t \n \r for backslash/space/TAB/LF/CR, \e for "".
# Map a special byte (backslash, space, tab, LF, CR) to its XAO1 ASCII escape sequence.
def xal_esc_rep(c: int):
    if al_num_eq(c, 92):
        return "\\\\"
    elif al_num_eq(c, 32):
        return "\\s"
    elif al_num_eq(c, 9):
        return "\\t"
    elif al_num_eq(c, 10):
        return "\\n"
    elif al_num_eq(c, 13):
        return "\\r"
    else:
        return None

# Tail-recursively escape special characters in a symbol name for XAO1 ASCII serialization.
def xal_esc_loop(s: str, i: int, n: int, start: int, acc: XalStrList) -> str:
    if (i >= n):
        return bytes_concat(reverse(cons(al_sub(s, start, n), acc)))
    else:
        r = xal_esc_rep(al_at(s, i))
        if (r is None):
            return xal_esc_loop(s, al_wrap((i + 1)), n, start, acc)
        else:
            return xal_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(r, cons(al_sub(s, start, i), acc)))

# Escape an arbitrary symbol name into a single whitespace-free XAO1 ASCII token (empty -> \e).
def xal_esc(s: str) -> str:
    if al_num_eq(al_len(s), 0):
        return "\\e"
    else:
        return xal_esc_loop(s, 0, al_len(s), 0, None)

# Reverse of xal-esc on text[a,b): returns the name, or nil when the token holds a malformed escape.
def xal_unesc_loop(s: str, i: int, b: int, start: int, acc: XalStrList):
    if (i >= b):
        return bytes_concat(reverse(cons(al_sub(s, start, b), acc)))
    elif (not al_num_eq(al_at(s, i), 92)):
        return xal_unesc_loop(s, al_wrap((i + 1)), b, start, acc)
    elif (al_wrap((i + 1)) >= b):
        return None
    else:
        c = al_at(s, al_wrap((i + 1)))
        rep = ("\\" if al_num_eq(c, 92) else (" " if al_num_eq(c, 115) else ("\t" if al_num_eq(c, 116) else ("\n" if al_num_eq(c, 110) else ("\r" if al_num_eq(c, 114) else None)))))
        if (rep is None):
            return None
        else:
            return xal_unesc_loop(s, al_wrap((i + 2)), b, al_wrap((i + 2)), cons(rep, cons(al_sub(s, start, i), acc)))

# Unescape an XAO1 symbol token slice (decoding \e to empty string), returning nil on malformed escapes.
def xal_unesc_slice(s: str, a: int, b: int):
    if (al_num_eq(al_wrap((b - a)), 2) and
        al_num_eq(al_at(s, a), 92) and
        al_num_eq(al_at(s, al_wrap((a + 1))), 101)):
        return ""
    else:
        return xal_unesc_loop(s, a, b, a, None)

# Serialize packed binary section definitions into XAO1 '<TAG> <sym> <off>' lines.
def xal_ser_defs_loop(tag: str, bin: str, pos: int, n: int, acc: XalStrList) -> XalStrList:
    if (pos >= n):
        return acc
    else:
        off = xal_read_u32_at(bin, pos)
        slen = xal_read_u32_at(bin, al_wrap((pos + 4)))
        s0 = al_wrap((pos + 8))
        sym_2 = xal_read_slice_at(bin, s0, slen, "def sym")
        s1 = al_wrap((s0 + slen))
        ln = bytes_concat([tag, " ", xal_esc(sym_2), " ", str(off), "\n"])
        return xal_ser_defs_loop(tag, bin, s1, n, cons(ln, acc))

# Serialize packed x86-64 relocations into XAO1 '<TAG> <off> <sym>' lines.
def xal_ser_rels_loop(tag: str, bin: str, pos: int, n: int, sv256: XalStrV256, acc: XalStrList) -> XalStrList:
    if (pos >= n):
        return acc
    else:
        off = xal_read_u32_at(bin, pos)
        idx = xal_read_u32_at(bin, al_wrap((pos + 4)))
        sym_2 = xal_v256_ref(sv256, idx)
        ln = bytes_concat([tag, " ", str(off), " ", xal_esc(sym_2), "\n"])
        return xal_ser_rels_loop(tag, bin, al_wrap((pos + 8)), n, sv256, cons(ln, acc))

# Read an EXPORT closure/cstring field as either an external symbol name or '@cdata+<off>'.
def xal_read_exp_field_str(bin: str, pos: int):
    off = xal_read_u32_at(bin, pos)
    if al_num_eq(off, 4294967295):
        return xal_read_str_at(bin, al_wrap((pos + 4)))
    else:
        return (("@cdata+" + str(off)), al_wrap((pos + 4)))

# Serialize packed binary EXPORT records into XAO1 ASCII lines.
def xal_ser_exports_loop(bin: str, pos: int, n: int, acc: XalStrList) -> XalStrList:
    if (pos >= n):
        return acc
    else:
        fn, p1 = xal_read_str_at(bin, pos)
        clo, p2 = xal_read_exp_field_str(bin, p1)
        cstr, p3 = xal_read_exp_field_str(bin, p2)
        ar = xal_u32_to_i32(xal_read_u32_at(bin, p3))
        ln = bytes_concat(["EXPORT ", xal_esc(fn), " ", xal_esc(clo), " ", xal_esc(cstr), " ", str(ar), "\n"])
        return xal_ser_exports_loop(bin, al_wrap((p3 + 4)), n, cons(ln, acc))

# Serialize packed binary BTBL records into XAO1 'BTBL <clo> <cstr>' lines.
def xal_ser_btbl_loop(bin: str, pos: int, n: int, acc: XalStrList) -> XalStrList:
    if (pos >= n):
        return acc
    else:
        clo, p1 = xal_read_exp_field_str(bin, pos)
        cstr, p2 = xal_read_exp_field_str(bin, p1)
        ln = bytes_concat(["BTBL ", xal_esc(clo), " ", xal_esc(cstr), "\n"])
        return xal_ser_btbl_loop(bin, p2, n, cons(ln, acc))

# Serialize packed uniqueness/capability u64 mask tables into XAO1 ASCII lines.
def xal_ser_uniq_lines_loop(tag: str, bin: str, pos: int, n: int, acc: XalStrList) -> XalStrList:
    if (pos >= n):
        return acc
    else:
        nm, p1 = xal_read_str_at(bin, pos)
        um = xal_read_u64_at(bin, p1)
        ln = bytes_concat([tag, " ", xal_esc(nm), " ", str(um), "\n"])
        return xal_ser_uniq_lines_loop(tag, bin, al_wrap((p1 + 8)), n, cons(ln, acc))

# Map an AArch64 3-bit relocation kind (0..3) to its XAO1 directive name.
def xal_a64_rel_tag(kind: int) -> str:
    __xar_case_k = kind
    if al_equal(__xar_case_k, 0):
        return "TEXT_REL_A64_CALL26"
    elif al_equal(__xar_case_k, 1):
        return "TEXT_REL_A64_JUMP26"
    elif al_equal(__xar_case_k, 2):
        return "TEXT_REL_A64_ADR21"
    elif al_equal(__xar_case_k, 3):
        return "TEXT_REL_A64_ABS64"
    else:
        raise RuntimeError("Invalid AArch64 relocation kind")

# Serialize packed AArch64 relocations (unpacking kind and 29-bit offset) into XAO1 ASCII lines.
def xal_ser_a64_rels_loop(bin: str, pos: int, n: int, sv256: XalStrV256, acc: XalStrList) -> XalStrList:
    if (pos >= n):
        return acc
    else:
        raw_off = xal_read_u32_at(bin, pos)
        kind = ((raw_off >> 29) & 7)
        off = (raw_off & 536870911)
        idx = xal_read_u32_at(bin, al_wrap((pos + 4)))
        sym_2 = xal_v256_ref(sv256, idx)
        tag = xal_a64_rel_tag(kind)
        ln = bytes_concat([tag, " ", str(off), " ", xal_esc(sym_2), "\n"])
        return xal_ser_a64_rels_loop(bin, al_wrap((pos + 8)), n, sv256, cons(ln, acc))

# Serialize an in-memory XaoObject back into canonical XAO1 ASCII format.
def xal_serialize_xao1(obj: list[Any]) -> str:
    obj_id = al_at(obj, 0)
    init_sym = al_at(obj, 1)
    tb = al_at(obj, 3)
    gb = al_at(obj, 4)
    mb = al_at(obj, 5)
    cb = al_at(obj, 6)
    td = al_at(obj, 7)
    gd = al_at(obj, 8)
    md = al_at(obj, 9)
    cd = al_at(obj, 10)
    tr = al_at(obj, 11)
    cr = al_at(obj, 12)
    sv = xal_unpack_syms_v256(al_at(obj, 13))
    ex = al_at(obj, 14)
    xc = al_at(obj, 15)
    ue = al_at(obj, 16)
    uc = al_at(obj, 17)
    ce = al_at(obj, 18)
    cc = al_at(obj, 19)
    ee = al_at(obj, 20)
    pi = al_at(obj, 21)
    is_a64 = al_vec_get_or(obj, 22, None)
    bt = (al_at(obj, 23) if (al_len(obj) > 23) else "")
    ute = (al_at(obj, 24) if (al_len(obj) > 24) else None)
    a0 = [("XAO1 " + obj_id + "\n")]
    a0a = (cons("ARCH aarch64\n", a0) if al_truthy(is_a64) else a0)
    a1 = cons(("INIT " + (init_sym if al_truthy(init_sym) else "NONE") + "\n"), a0a)
    a2 = cons(("TEXT_LEN " + str(al_len(tb)) + "\n"), a1)
    a3 = cons(("TEXT_HEX " + xal_hex_encode(tb) + "\n"), a2)
    a4 = xal_ser_defs_loop("TEXT_DEF", td, 0, al_len(td), a3)
    a5 = (
        xal_ser_a64_rels_loop(tr, 0, al_len(tr), sv, a4)
        if al_truthy(is_a64)
        else xal_ser_rels_loop("TEXT_REL32", tr, 0, al_len(tr), sv, a4)
    )
    a6 = cons(("GDATA_LEN " + str(al_len(gb)) + "\n"), a5)
    a7 = cons(("GDATA_HEX " + xal_hex_encode(gb) + "\n"), a6)
    a8 = xal_ser_defs_loop("GDATA_DEF", gd, 0, al_len(gd), a7)
    a9 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xal_ser_defs_loop("MDATA_DEF", md, 0, al_len(md), __th_3)
                        )(cons(("MDATA_HEX " + xal_hex_encode(mb) + "\n"), __th_2))
                )(cons(("MDATA_LEN " + str(al_len(mb)) + "\n"), __th_1))
        )(a8)
        if ((al_len(mb) > 0) or (al_len(md) > 0))
        else a8
    )
    a10 = cons(("CDATA_LEN " + str(al_len(cb)) + "\n"), a9)
    a11 = cons(("CDATA_HEX " + xal_hex_encode(cb) + "\n"), a10)
    a12 = xal_ser_defs_loop("CDATA_DEF", cd, 0, al_len(cd), a11)
    a12b = xal_ser_defs_loop("CDATA_DEF", xc, 0, al_len(xc), a12)
    a13 = xal_ser_rels_loop("CDATA_REL64", cr, 0, al_len(cr), sv, a12b)
    a14 = xal_ser_exports_loop(ex, 0, al_len(ex), a13)
    a14b = xal_ser_btbl_loop(bt, 0, al_len(bt), a14)
    a14t = (a14b if (ute is None) else cons(("USER_TEXT_END " + str(ute) + "\n"), a14b))
    a14u = xal_ser_uniq_lines_loop("UNIQ_EXPORT", ue, 0, al_len(ue), a14t)
    a14c = xal_ser_uniq_lines_loop("UNIQ_CHECKED", uc, 0, al_len(uc), a14u)
    a14ce = xal_ser_uniq_lines_loop("CAP_EXPORT", ce, 0, al_len(ce), a14c)
    a14cc = xal_ser_uniq_lines_loop("CAP_CHECKED", cc, 0, al_len(cc), a14ce)
    a14ee = (cons("EFF_ESCAPE 1\n", a14cc) if al_truthy(ee) else a14cc)
    __th_1 = (cons("PURE_IND_CALL 1\n", a14ee) if al_truthy(pi) else a14ee)
    __th_2 = cons("END\n", __th_1)
    __th_3 = reverse(__th_2)
    return bytes_concat(__th_3)

# XAO1 ASCII Parser (zero-line-copy fast path using string-find)
# Check whether a byte is horizontal/CR line whitespace inside an XAO1 line (space, tab, CR).
def xal_is_line_ws(c: int) -> bool:
    return (al_bool(al_num_eq(c, 32)) or (al_bool(al_num_eq(c, 9)) or al_bool(al_num_eq(c, 13))))

# Advance past leading horizontal whitespace within an XAO1 line slice.
def xal_skip_ws_l(s: str, i: int, end: int) -> int:
    if ((i < end) and al_truthy(xal_is_line_ws(al_at(s, i)))):
        return xal_skip_ws_l(s, al_wrap((i + 1)), end)
    else:
        return i

# Retreat past trailing horizontal whitespace within an XAO1 line slice.
def xal_trim_ws_r(s: str, start: int, i: int) -> int:
    if ((i > start) and al_truthy(xal_is_line_ws(al_at(s, al_wrap((i - 1)))))):
        return xal_trim_ws_r(s, start, al_wrap((i - 1)))
    else:
        return i

# Scan forward to the next whitespace byte or line end to delimit an XAO1 token.
def xal_scan_nonws(s: str, i: int, end: int) -> int:
    if ((i < end) and (not al_truthy(xal_is_line_ws(al_at(s, i))))):
        return xal_scan_nonws(s, al_wrap((i + 1)), end)
    else:
        return i

# Return the [start, end) bounds of the next whitespace-separated token in an XAO1 line.
def xal_next_tok(s: str, i: int, end: int):
    t0 = xal_skip_ws_l(s, i, end)
    if (t0 >= end):
        return (-1, -1)
    else:
        return (t0, xal_scan_nonws(s, t0, end))

# Parse '<sym> <offset>' arguments from an XAO1 *_DEF directive.
def xal_parse_def_args(s: str, p0: int, end: int):
    a0, a1 = xal_next_tok(s, p0, end)
    if (a0 < 0):
        return (None, 0, None)
    else:
        b0, b1 = xal_next_tok(s, a1, end)
        if (b0 < 0):
            return (None, 0, None)
        else:
            c0, _c1 = xal_next_tok(s, b1, end)
            if (c0 >= 0):
                return (None, 0, None)
            else:
                off, ok = xal_parse_int_slice(s, b0, b1)
                nm = xal_unesc_slice(s, a0, a1)
                if (al_truthy(ok) and (not (nm is None))):
                    return (nm, off, True)
                else:
                    return (None, 0, None)

# Parse '<offset> <sym>' arguments from an XAO1 *_REL* directive.
def xal_parse_rel_args(s: str, p0: int, end: int):
    a0, a1 = xal_next_tok(s, p0, end)
    if (a0 < 0):
        return (0, None, None)
    else:
        b0, b1 = xal_next_tok(s, a1, end)
        if (b0 < 0):
            return (0, None, None)
        else:
            c0, _c1 = xal_next_tok(s, b1, end)
            if (c0 >= 0):
                return (0, None, None)
            else:
                off, ok = xal_parse_int_slice(s, a0, a1)
                nm = xal_unesc_slice(s, b0, b1)
                if (al_truthy(ok) and (not (nm is None))):
                    return (off, nm, True)
                else:
                    return (0, None, None)

# Parse '<fn> <clo> <cstr> <arity>' arguments from an XAO1 EXPORT directive.
def xal_parse_exp_args(s: str, p0: int, end: int):
    a0, a1 = xal_next_tok(s, p0, end)
    if (a0 < 0):
        return (None, None)
    else:
        b0, b1 = xal_next_tok(s, a1, end)
        if (b0 < 0):
            return (None, None)
        else:
            c0, c1 = xal_next_tok(s, b1, end)
            if (c0 < 0):
                return (None, None)
            else:
                d0, d1 = xal_next_tok(s, c1, end)
                if (d0 < 0):
                    return (None, None)
                else:
                    e0, _e1 = xal_next_tok(s, d1, end)
                    if (e0 >= 0):
                        return (None, None)
                    else:
                        ar, ok = xal_parse_int_slice(s, d0, d1)
                        n1 = xal_unesc_slice(s, a0, a1)
                        n2 = xal_unesc_slice(s, b0, b1)
                        n3 = xal_unesc_slice(s, c0, c1)
                        if (al_truthy(ok) and
                            (ar >= 0) and
                            (not (n1 is None)) and
                            (not (n2 is None)) and
                            (not (n3 is None))):
                            return ([n1, n2, n3, ar], True)
                        else:
                            return (None, None)

# Parse '<clo> <cstr>' arguments from an XAO1 BTBL directive.
def xal_parse_btbl_args(s: str, p0: int, end: int):
    a0, a1 = xal_next_tok(s, p0, end)
    if (a0 < 0):
        return (None, None)
    else:
        b0, b1 = xal_next_tok(s, a1, end)
        if (b0 < 0):
            return (None, None)
        else:
            c0, _c1 = xal_next_tok(s, b1, end)
            if (c0 >= 0):
                return (None, None)
            else:
                n1 = xal_unesc_slice(s, a0, a1)
                n2 = xal_unesc_slice(s, b0, b1)
                if ((not (n1 is None)) and (not (n2 is None))):
                    return (cons(n1, n2), True)
                else:
                    return (None, None)

# Validate '@cdata+<off>' and local CDATA_DEF symbol refs in parsed XAO1 EXPORT or BTBL entries against .cdata length.
def xal_check_btbl_field_bounds(sym_2: str, cmap: XalIntMap, clen: int, need: int, obj_id: str, tag: str):
    if ((al_len(sym_2) >= 7) and al_truthy(string_eq_at(sym_2, 0, "@cdata+"))):
        off, ok = xal_parse_int_slice(sym_2, 7, al_len(sym_2))
        if (al_truthy(ok) and (off >= 0) and (al_wrap((off + need)) <= clen)):
            return None
        else:
            return ("Object " + (obj_id + (": " + (tag + (" @cdata offset out of range: " + sym_2)))))
    else:
        off = cmap.get(sym_2)
        if ((not (off is None)) and ((off < 0) or (al_wrap((off + need)) > clen))):
            return ("Object " + (obj_id + (": " + (tag + (" local symbol offset out of range: " + sym_2)))))
        else:
            return None

# Validate all parsed XAO1 EXPORT entries for in-bounds '@cdata+<off>' and local CDATA_DEF offsets before packing.
def xal_check_exports_bounds(exps: XalVecList, cmap: XalIntMap, clen: int, obj_id: str):
    if (exps is None):
        return None
    else:
        e = head(exps)
        e1 = xal_check_btbl_field_bounds(al_at(e, 1), cmap, clen, 16, obj_id, "EXPORT")
        if al_truthy(e1):
            return e1
        else:
            e2 = xal_check_btbl_field_bounds(al_at(e, 2), cmap, clen, 8, obj_id, "EXPORT")
            if al_truthy(e2):
                return e2
            else:
                return xal_check_exports_bounds(tail(exps), cmap, clen, obj_id)

# Validate all parsed XAO1 BTBL entries for in-bounds '@cdata+<off>' and local CDATA_DEF offsets before packing.
def xal_check_btbl_bounds(btbl: list[XalStrPair], cmap: XalIntMap, clen: int, obj_id: str):
    if (btbl is None):
        return None
    else:
        e = head(btbl)
        e1 = xal_check_btbl_field_bounds(head(e), cmap, clen, 16, obj_id, "BTBL")
        if al_truthy(e1):
            return e1
        else:
            e2 = xal_check_btbl_field_bounds(tail(e), cmap, clen, 1, obj_id, "BTBL")
            if al_truthy(e2):
                return e2
            else:
                return xal_check_btbl_bounds(tail(btbl), cmap, clen, obj_id)

# Parse '<name> <u60-mask>' arguments from XAO1 UNIQ_* or CAP_* directives.
def xal_parse_uniq_args(s: str, p0: int, end: int):
    a0, a1 = xal_next_tok(s, p0, end)
    if (a0 < 0):
        return (None, 0, None)
    else:
        b0, b1 = xal_next_tok(s, a1, end)
        if (b0 < 0):
            return (None, 0, None)
        else:
            c0, _c1 = xal_next_tok(s, b1, end)
            if (c0 >= 0):
                return (None, 0, None)
            else:
                um, ok = xal_parse_u60_slice(s, b0, b1)
                nm = xal_unesc_slice(s, a0, a1)
                if (al_truthy(ok) and (not (nm is None))):
                    return (nm, um, True)
                else:
                    return (None, 0, None)

# Parse a strict 0/1 boolean flag argument from EFF_ESCAPE or PURE_IND_CALL directives.
def xal_parse_flag_arg(s: str, p0: int, end: int):
    a0, a1 = xal_next_tok(s, p0, end)
    if (a0 < 0):
        return (None, None)
    else:
        b0, _b1 = xal_next_tok(s, a1, end)
        if (b0 >= 0):
            return (None, None)
        else:
            v, ok = xal_parse_int_slice(s, a0, a1)
            if (al_truthy(ok) and (al_num_eq(v, 0) or al_num_eq(v, 1))):
                return (al_bool(al_num_eq(v, 1)), True)
            else:
                return (None, None)

# Parse state vec (30 slots):
#  0:obj-id 1:init-sym 2:tlen 3:tb 4:tdefs 5:trels
#  6:glen 7:gb 8:gdefs 9:mlen 10:mb 11:mdefs
# 12:clen 13:cb 14:cdefs 15:crels 16:exps 17:uexp-map 18:uchk-map
# 19:cexp-map 20:cchk-map 21:eff-escape 22:pure-ind-call
# 23:is-a64 24:saw-a64-rel 25:saw-x64-rel 26:seen-arch
# 27:btbl 28:user-text-end 29:seen-ute
# Verify every section definition offset is within [0, sec-len] and below the 29-bit local-reloc limit.
def xal_check_defs_bounds(defs: list[XalStrIntPair], sec_len: int, disallow_empty: bool, kind: str, obj_id: str):
    if (defs is None):
        return None
    else:
        d = head(defs)
        sym_2 = head(d)
        off = tail(d)
        if ((off < 0) or
            (off > sec_len) or
            (off >= 536870912) or
            (al_truthy(disallow_empty) and al_num_eq(sec_len, 0))):
            return ("Object " + obj_id + ": " + kind + " " + sym_2 + " offset " + str(off) + " out of range")
        else:
            return xal_check_defs_bounds(tail(defs), sec_len, disallow_empty, kind, obj_id)

# Verify every parsed XAO1 text/cdata relocation offset lies within the section bounds (preventing 32-bit wraparound).
def xal_check_rels_bounds(rels: list[XalIntStrPair], sec_len: int, is_a64: bool, is_cdata: bool, obj_id: str):
    if (rels is None):
        return None
    else:
        r = head(rels)
        raw = head(r)
        kind = ((raw >> 29) if (al_truthy(is_a64) and (not al_truthy(is_cdata))) else 0)
        off = ((raw & 536870911) if (al_truthy(is_a64) and (not al_truthy(is_cdata))) else raw)
        need = (8 if al_truthy(is_cdata) else (8 if (al_truthy(is_a64) and al_num_eq(kind, 3)) else 4))
        tag = ("CDATA_REL64" if al_truthy(is_cdata) else ("TEXT_REL_A64" if al_truthy(is_a64) else "TEXT_REL32"))
        if ((off < 0) or (al_wrap((off + need)) > sec_len)):
            return ("Object " + obj_id + ": " + tag + " offset out of range")
        else:
            return xal_check_rels_bounds(tail(rels), sec_len, is_a64, is_cdata, obj_id)

# Validate section sizes, arch/reloc consistency, and def/reloc bounds, then build the packed XaoObject.
def xal_xao1_finish(st: list[Any], saw_end: bool):
    obj_id = al_at(st, 0)
    init_sym = al_at(st, 1)
    tlen = al_at(st, 2)
    tb = al_at(st, 3)
    glen = al_at(st, 6)
    gb = al_at(st, 7)
    mlen = al_at(st, 9)
    mb = al_at(st, 10)
    clen = al_at(st, 12)
    cb = al_at(st, 13)
    is_a64 = al_at(st, 23)
    saw_a64_rel = al_at(st, 24)
    saw_x64_rel = al_at(st, 25)
    tdefs = reverse(al_at(st, 4))
    trels = reverse(al_at(st, 5))
    gdefs = reverse(al_at(st, 8))
    mdefs = reverse(al_at(st, 11))
    cdefs = reverse(al_at(st, 14))
    crels = reverse(al_at(st, 15))
    exps = reverse(al_at(st, 16))
    btbl = reverse(al_at(st, 27))
    ute = al_at(st, 28)
    def_err = (None if (obj_id is None) else (
        lambda e1:
            (
                e1
                if al_truthy(e1)
                else (
                    lambda e2:
                        (
                            e2
                            if al_truthy(e2)
                            else (
                                lambda e3:
                                    (
                                        e3
                                        if al_truthy(e3)
                                        else (
                                            lambda e4:
                                                (
                                                    e4
                                                    if al_truthy(e4)
                                                    else (
                                                        lambda cmap:
                                                            (
                                                                lambda e5:
                                                                    (
                                                                        e5
                                                                        if al_truthy(e5)
                                                                        else (
                                                                            lambda e6:
                                                                                (
                                                                                    e6
                                                                                    if al_truthy(e6)
                                                                                    else (
                                                                                        lambda e7:
                                                                                            (e7 if al_truthy(e7) else xal_check_rels_bounds(crels, al_len(cb), is_a64, True, obj_id))
                                                                                    )(xal_check_rels_bounds(trels, al_len(tb), is_a64, None, obj_id))
                                                                                )
                                                                        )(xal_check_btbl_bounds(btbl, cmap, al_len(cb), obj_id))
                                                                    )
                                                            )(xal_check_exports_bounds(exps, cmap, al_len(cb), obj_id))
                                                    )(({} if ((exps is None) and (btbl is None)) else xal_build_cdata_off_map(cdefs, {})))
                                                )
                                        )(xal_check_defs_bounds(cdefs, al_len(cb), True, "CDATA_DEF", obj_id))
                                    )
                            )(xal_check_defs_bounds(mdefs, al_len(mb), True, "MDATA_DEF", obj_id))
                        )
                )(xal_check_defs_bounds(gdefs, al_len(gb), True, "GDATA_DEF", obj_id))
            )
    )(xal_check_defs_bounds(tdefs, al_len(tb), None, "TEXT_DEF", obj_id)))
    if (obj_id is None):
        return (None, "Missing XAO1 header")
    elif (saw_end is None):
        return (None, ("Object " + obj_id + ": missing END directive"))
    elif ((al_len(tb) > 268435456) or
        (al_len(gb) > 268435456) or
        (al_len(mb) > 268435456) or
        (al_len(cb) > 268435456)):
        return (None, ("Object " + obj_id + ": section exceeds 256 MiB limit"))
    elif ((tlen >= 0) and (not al_num_eq(al_len(tb), tlen))):
        return (None, ("Object " + obj_id + ": TEXT_LEN mismatch"))
    elif (al_truthy(is_a64) and (not al_num_eq((al_len(tb) & 3), 0))):
        return (None, ("Object " + obj_id + ": malformed AArch64 .text length (not a multiple of 4)"))
    elif ((not (ute is None)) and
        ((ute < 0) or (ute > al_len(tb)) or (al_truthy(is_a64) and (not al_num_eq((ute & 3), 0))))):
        return (None, ("Object " + obj_id + ": malformed USER_TEXT_END"))
    elif (al_truthy(is_a64) and al_truthy(saw_x64_rel)):
        return (None, ("Object " + obj_id + ": TEXT_REL32 not valid in ARCH aarch64 object"))
    elif ((not al_truthy(is_a64)) and al_truthy(saw_a64_rel)):
        return (None, ("Object " + obj_id + ": AArch64 text relocations require ARCH aarch64"))
    elif ((glen >= 0) and (not al_num_eq(al_len(gb), glen))):
        return (None, ("Object " + obj_id + ": GDATA_LEN mismatch"))
    elif ((mlen >= 0) and (not al_num_eq(al_len(mb), mlen))):
        return (None, ("Object " + obj_id + ": MDATA_LEN mismatch"))
    elif ((clen >= 0) and (not al_num_eq(al_len(cb), clen))):
        return (None, ("Object " + obj_id + ": CDATA_LEN mismatch"))
    elif al_truthy(def_err):
        return (None, def_err)
    else:
        obj0 = xal_build_obj_full(obj_id, init_sym, None, tb, tdefs, trels, gb, gdefs, mb, mdefs, cb, cdefs, crels, exps, is_a64, btbl, ute)
        obj1 = map_put(map_put(map_put(map_put(map_put(map_put(obj0, 16, xal_pack_u64_map(al_at(st, 17))), 17, xal_pack_u64_map(al_at(st, 18))), 18, xal_pack_u64_map(al_at(st, 19))), 19, xal_pack_u64_map(al_at(st, 20))), 20, al_at(st, 21)), 21, al_at(st, 22))
        return (obj1, None)

# Check that a parsed XAO1 *_LEN value succeeded and lies within [0, 256 MiB].
def xal_xao1_sec_len_ok(v: int, ok: bool) -> bool:
    return ((al_bool((v >= 0)) and al_bool((v <= 268435456))) if al_truthy(ok) else None)

# Parse and alignment-check an AArch64 relocation line, packing (kind<<29 | off) into parse state.
def xal_parse_a64_rel_line(text: str, r0: int, l1: int, lineno: int, st: list[Any], kind: int, tag: str):
    off, sym_2, ok = xal_parse_rel_args(text, r0, l1)
    if (al_truthy(ok) and
        (off >= 0) and
        (off < 536870912) and
        (al_num_eq(kind, 3) or al_num_eq((off & 3), 0))):
        packed = (al_wrap((kind << 29)) | off)
        st1 = map_put(st, 5, cons(cons(packed, sym_2), al_at(st, 5)))
        return (map_put(st1, 24, True), None, None)
    else:
        return (None, None, ("Line " + str(lineno) + ": malformed " + tag))

# Dispatch and parse a single non-empty XAO1 directive line into the 30-slot parser state vector.
def xal_xao1_line(text: str, l0: int, l1: int, lineno: int, st: list[Any]):
    k0, k1 = xal_next_tok(text, l0, l1)
    tag = al_sub(text, k0, k1)
    r0 = xal_skip_ws_l(text, k1, l1)
    if al_equal(tag, "TEXT_REL32"):
        off, sym_2, ok = xal_parse_rel_args(text, r0, l1)
        if (al_truthy(ok) and (off >= 0) and (off <= 268435456)):
            return (map_put(map_put(st, 5, cons(cons(off, sym_2), al_at(st, 5))), 25, True), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed TEXT_REL32"))
    elif al_equal(tag, "TEXT_REL_A64_CALL26"):
        return xal_parse_a64_rel_line(text, r0, l1, lineno, st, 0, tag)
    elif al_equal(tag, "TEXT_REL_A64_JUMP26"):
        return xal_parse_a64_rel_line(text, r0, l1, lineno, st, 1, tag)
    elif al_equal(tag, "TEXT_REL_A64_ADR21"):
        return xal_parse_a64_rel_line(text, r0, l1, lineno, st, 2, tag)
    elif al_equal(tag, "TEXT_REL_A64_ABS64"):
        return xal_parse_a64_rel_line(text, r0, l1, lineno, st, 3, tag)
    elif al_equal(tag, "ARCH"):
        if al_truthy(al_at(st, 26)):
            return (None, None, ("Line " + str(lineno) + ": Duplicate ARCH directive in XAO1"))
        else:
            a0, a1 = xal_next_tok(text, r0, l1)
            if (a0 < 0):
                return (None, None, ("Line " + str(lineno) + ": missing ARCH value"))
            else:
                b0, _b1 = xal_next_tok(text, a1, l1)
                if (b0 >= 0):
                    return (None, None, ("Line " + str(lineno) + ": malformed ARCH"))
                else:
                    arch = al_sub(text, a0, a1)
                    st1 = map_put(st, 26, True)
                    if al_equal(arch, "aarch64"):
                        return (map_put(st1, 23, True), None, None)
                    elif al_equal(arch, "x86_64"):
                        return (map_put(st1, 23, None), None, None)
                    else:
                        return (None, None, ("Line " + str(lineno) + ": unknown ARCH " + arch))
    elif al_equal(tag, "TEXT_DEF"):
        sym_2, off, ok = xal_parse_def_args(text, r0, l1)
        if al_truthy(ok):
            return (map_put(st, 4, cons(cons(sym_2, off), al_at(st, 4))), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed TEXT_DEF"))
    elif al_equal(tag, "CDATA_DEF"):
        sym_2, off, ok = xal_parse_def_args(text, r0, l1)
        if al_truthy(ok):
            return (map_put(st, 14, cons(cons(sym_2, off), al_at(st, 14))), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed CDATA_DEF"))
    elif al_equal(tag, "CDATA_REL64"):
        off, sym_2, ok = xal_parse_rel_args(text, r0, l1)
        if (al_truthy(ok) and (off >= 0) and (off <= 268435456)):
            return (map_put(st, 15, cons(cons(off, sym_2), al_at(st, 15))), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed CDATA_REL64"))
    elif al_equal(tag, "GDATA_DEF"):
        sym_2, off, ok = xal_parse_def_args(text, r0, l1)
        if al_truthy(ok):
            return (map_put(st, 8, cons(cons(sym_2, off), al_at(st, 8))), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed GDATA_DEF"))
    elif al_equal(tag, "MDATA_DEF"):
        sym_2, off, ok = xal_parse_def_args(text, r0, l1)
        if al_truthy(ok):
            return (map_put(st, 11, cons(cons(sym_2, off), al_at(st, 11))), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed MDATA_DEF"))
    elif al_equal(tag, "EXPORT"):
        exp, ok = xal_parse_exp_args(text, r0, l1)
        if al_truthy(ok):
            return (map_put(st, 16, cons(exp, al_at(st, 16))), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed EXPORT"))
    elif al_equal(tag, "BTBL"):
        bt, ok = xal_parse_btbl_args(text, r0, l1)
        if al_truthy(ok):
            return (map_put(st, 27, cons(bt, al_at(st, 27))), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed BTBL"))
    elif al_equal(tag, "USER_TEXT_END"):
        if al_truthy(al_at(st, 29)):
            return (None, None, ("Line " + str(lineno) + ": Duplicate USER_TEXT_END directive in XAO1"))
        else:
            a0, a1 = xal_next_tok(text, r0, l1)
            if (a0 < 0):
                return (None, None, ("Line " + str(lineno) + ": missing USER_TEXT_END value"))
            else:
                b0, _b1 = xal_next_tok(text, a1, l1)
                if (b0 >= 0):
                    return (None, None, ("Line " + str(lineno) + ": malformed USER_TEXT_END"))
                else:
                    v, ok = xal_parse_int_slice(text, a0, a1)
                    if al_truthy(xal_xao1_sec_len_ok(v, ok)):
                        return (map_put(map_put(st, 28, v), 29, True), None, None)
                    else:
                        return (None, None, ("Line " + str(lineno) + ": bad USER_TEXT_END"))
    elif al_equal(tag, "UNIQ_EXPORT"):
        nm, um, ok = xal_parse_uniq_args(text, r0, l1)
        if al_truthy(ok):
            return ((map_put(st, 17, map_put(al_at(st, 17), string_downcase(nm), um)) if (um > 0) else st), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed UNIQ_EXPORT"))
    elif al_equal(tag, "UNIQ_CHECKED"):
        nm, um, ok = xal_parse_uniq_args(text, r0, l1)
        if al_truthy(ok):
            return (map_put(st, 18, map_put(al_at(st, 18), string_downcase(nm), um)), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed UNIQ_CHECKED"))
    elif al_equal(tag, "CAP_EXPORT"):
        nm, cm, ok = xal_parse_uniq_args(text, r0, l1)
        if al_truthy(ok):
            return ((map_put(st, 19, map_put(al_at(st, 19), string_downcase(nm), cm)) if (cm > 0) else st), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed CAP_EXPORT"))
    elif al_equal(tag, "CAP_CHECKED"):
        nm, cm, ok = xal_parse_uniq_args(text, r0, l1)
        if (al_truthy(ok) and al_truthy(xal_cchk_mask_valid_p(cm))):
            return (map_put(st, 20, map_put(al_at(st, 20), string_downcase(nm), cm)), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed CAP_CHECKED"))
    elif al_equal(tag, "EFF_ESCAPE"):
        flg, ok = xal_parse_flag_arg(text, r0, l1)
        if al_truthy(ok):
            return (map_put(st, 21, flg), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed EFF_ESCAPE"))
    elif al_equal(tag, "PURE_IND_CALL"):
        flg, ok = xal_parse_flag_arg(text, r0, l1)
        if al_truthy(ok):
            return (map_put(st, 22, flg), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": malformed PURE_IND_CALL"))
    elif al_equal(tag, "END"):
        return (st, True, None)
    elif al_equal(tag, "XAO1"):
        if (not (al_at(st, 0) is None)):
            return (None, None, ("Line " + str(lineno) + ": Duplicate XAO1 directive"))
        elif (r0 >= l1):
            return (None, None, ("Line " + str(lineno) + ": XAO1 missing obj_id"))
        else:
            return (map_put(st, 0, al_sub(text, r0, l1)), None, None)
    elif al_equal(tag, "INIT"):
        v = ("" if (r0 >= l1) else al_sub(text, r0, l1))
        return (map_put(st, 1, (None if (al_equal(v, "") or al_equal(v, "NONE")) else v)), None, None)
    elif al_equal(tag, "TEXT_LEN"):
        v, ok = xal_parse_int_slice(text, r0, l1)
        if al_truthy(xal_xao1_sec_len_ok(v, ok)):
            return (map_put(st, 2, v), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": bad TEXT_LEN"))
    elif al_equal(tag, "TEXT_HEX"):
        if (al_wrap((l1 - r0)) > 536870912):
            return (None, None, ("Line " + str(lineno) + ": TEXT_HEX exceeds 256 MiB limit"))
        else:
            b, err = xal_hex_decode(text, r0, l1)
            if al_truthy(err):
                return (None, None, ("Line " + str(lineno) + ": " + err))
            else:
                return (map_put(st, 3, b), None, None)
    elif al_equal(tag, "GDATA_LEN"):
        v, ok = xal_parse_int_slice(text, r0, l1)
        if al_truthy(xal_xao1_sec_len_ok(v, ok)):
            return (map_put(st, 6, v), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": bad GDATA_LEN"))
    elif al_equal(tag, "GDATA_HEX"):
        if (al_wrap((l1 - r0)) > 536870912):
            return (None, None, ("Line " + str(lineno) + ": GDATA_HEX exceeds 256 MiB limit"))
        else:
            b, err = xal_hex_decode(text, r0, l1)
            if al_truthy(err):
                return (None, None, ("Line " + str(lineno) + ": " + err))
            else:
                return (map_put(st, 7, b), None, None)
    elif al_equal(tag, "MDATA_LEN"):
        v, ok = xal_parse_int_slice(text, r0, l1)
        if al_truthy(xal_xao1_sec_len_ok(v, ok)):
            return (map_put(st, 9, v), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": bad MDATA_LEN"))
    elif al_equal(tag, "MDATA_HEX"):
        if (al_wrap((l1 - r0)) > 536870912):
            return (None, None, ("Line " + str(lineno) + ": MDATA_HEX exceeds 256 MiB limit"))
        else:
            b, err = xal_hex_decode(text, r0, l1)
            if al_truthy(err):
                return (None, None, ("Line " + str(lineno) + ": " + err))
            else:
                return (map_put(st, 10, b), None, None)
    elif al_equal(tag, "CDATA_LEN"):
        v, ok = xal_parse_int_slice(text, r0, l1)
        if al_truthy(xal_xao1_sec_len_ok(v, ok)):
            return (map_put(st, 12, v), None, None)
        else:
            return (None, None, ("Line " + str(lineno) + ": bad CDATA_LEN"))
    elif al_equal(tag, "CDATA_HEX"):
        if (al_wrap((l1 - r0)) > 536870912):
            return (None, None, ("Line " + str(lineno) + ": CDATA_HEX exceeds 256 MiB limit"))
        else:
            b, err = xal_hex_decode(text, r0, l1)
            if al_truthy(err):
                return (None, None, ("Line " + str(lineno) + ": " + err))
            else:
                return (map_put(st, 13, b), None, None)
    else:
        return (None, None, ("Line " + str(lineno) + ": unknown XAO1 directive " + tag))

# Stream through XAO1 text line by line without copying lines until END or EOF.
def xal_parse_xao1_loop(text: str, pos: int, n: int, lineno: int, st: list[Any]):
    if (pos >= n):
        return xal_xao1_finish(st, None)
    else:
        nl = bytes_find_byte(text, pos, 10)
        raw_end = (n if (nl < 0) else nl)
        nxt = (n if (nl < 0) else al_wrap((nl + 1)))
        l0 = xal_skip_ws_l(text, pos, raw_end)
        l1 = xal_trim_ws_r(text, l0, raw_end)
        if (l0 >= l1):
            return xal_parse_xao1_loop(text, nxt, n, al_wrap((lineno + 1)), st)
        else:
            st2, done, err = xal_xao1_line(text, l0, l1, lineno, st)
            if al_truthy(err):
                return (None, err)
            elif al_truthy(done):
                return xal_xao1_finish(st2, True)
            else:
                return xal_parse_xao1_loop(text, nxt, n, al_wrap((lineno + 1)), st2)

# Parse XAO1 ASCII compiler output inside a temporary arena into a packed XaoObject.
def xal_parse_xao1(text: str):
    r = (
        lambda obj, err:
            [obj, err]
    )(*(xal_parse_xao1_loop(text, 0, al_len(text), 1, [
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
            {},
            {},
            {},
            {},
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            None
        ])))
    return (al_at(r, 0), al_at(r, 1))

# Check whether a byte is Lisp whitespace recognized by the signature scanner (matches parse-lisp).
def xal_is_lisp_ws(c: int) -> bool:
    return (
        al_bool(al_num_eq(c, 32)) or
        (al_bool(al_num_eq(c, 10)) or (al_bool(al_num_eq(c, 9)) or al_bool(al_num_eq(c, 13))))
    )

# Check whether a byte delimits a Lisp atom token in the signature scanner.
def xal_is_lisp_delim(c: int) -> bool:
    return al_or(
        xal_is_lisp_ws(c),
        lambda: (
            al_bool(al_num_eq(c, 40)) or
            (
                al_bool(al_num_eq(c, 41)) or
                (
                    al_bool(al_num_eq(c, 34)) or
                    (
                        al_bool(al_num_eq(c, 39)) or
                        (al_bool(al_num_eq(c, 59)) or (al_bool(al_num_eq(c, 44)) or al_bool(al_num_eq(c, 96))))
                    )
                )
            )
        )
    )

# Skip a double-quoted Lisp string literal while respecting backslash escapes.
def xal_skip_lisp_str(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    else:
        c = al_at(s, i)
        if al_num_eq(c, 34):
            return al_wrap((i + 1))
        elif al_num_eq(c, 92):
            return xal_skip_lisp_str(s, al_wrap((i + 2)), n)
        else:
            return xal_skip_lisp_str(s, al_wrap((i + 1)), n)

# |...| symbol token (only at a token start, like the compiler's reader): runs to the matching unescaped `|`
# (backslash escapes the next byte); an unterminated one runs to the end of the text.
def xal_skip_bar_sym(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    else:
        c = al_at(s, i)
        if al_num_eq(c, 124):
            return al_wrap((i + 1))
        elif al_num_eq(c, 92):
            return xal_skip_bar_sym(s, al_wrap((i + 2)), n)
        else:
            return xal_skip_bar_sym(s, al_wrap((i + 1)), n)

# Symbol name of a |...| token, decoded by the compiler's own reader (case folding and escapes included).
# An unreadable token (unterminated) keeps its raw text.
def xal_bar_name(raw: str) -> str:
    r = try_parse_lisp(raw)
    if (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)) and symbolp(head(al_at(r, 1)))):
        return str(head(al_at(r, 1)))
    else:
        return raw

# Scan to the end of a Lisp atom and track whether any uppercase ASCII letter requires downcasing.
def xal_scan_lisp_atom(s: str, i: int, n: int, has_up: bool):
    if (i >= n):
        return (i, has_up)
    else:
        c = al_at(s, i)
        if al_truthy(xal_is_lisp_delim(c)):
            return (i, has_up)
        else:
            return xal_scan_lisp_atom(s, al_wrap((i + 1)), n, (has_up if al_truthy(has_up) else (al_bool((c >= 65)) and al_bool((c <= 90)))))

# Map a capability name string (io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, dyn, ffi) to its bitmask.
def xal_cap_name_mask(c: str) -> int:
    if al_equal(c, "io"):
        return 1
    elif al_equal(c, "fs-ro"):
        return 2
    elif al_equal(c, "fs-rw"):
        return 4
    elif al_equal(c, "fs"):
        return 6
    elif al_equal(c, "net"):
        return 8
    elif al_equal(c, "exec"):
        return 16
    elif al_equal(c, "actors"):
        return 32
    elif al_equal(c, "jit"):
        return 64
    elif al_equal(c, "try"):
        return 128
    elif al_equal(c, "dyn"):
        return 256
    elif al_equal(c, "ffi"):
        return 512
    else:
        return 0

# Convert a '!cap' token into its capability bitmask, or 0 if not a capability annotation.
def xal_cap_tok_mask(tok: str) -> int:
    n = al_len(tok)
    if ((n >= 2) and al_num_eq(al_at(tok, 0), 33)):
        return xal_cap_name_mask(al_sub(tok, 1, n))
    else:
        return 0

# Store a positive uniqueness/capability bitmask for name, deleting any stale zero entry.
def xal_put_nonzero_mask(mp: XalIntMap, nm: str, mask: int) -> XalIntMap:
    if (mask > 0):
        return map_put(mp, nm, mask)
    elif (nm in mp):
        return map_del(mp, nm)
    else:
        return mp

# Record a top-level public or private defun signature and its uniqueness/capability masks.
def xal_rec_defun(meta: list[Any], umask: int, cmask: int, defuns: XalIntMap, ldefuns: XalIntMap, top_ord: list[XalStrIntPair], mst: list[Any]):
    kind = al_at(meta, 0)
    name = al_at(meta, 1)
    pc = al_at(meta, 2)
    if al_num_eq(kind, 1):
        uq1 = xal_put_nonzero_mask(al_at(mst, 9), name, umask)
        cp1 = xal_put_nonzero_mask(al_at(mst, 11), name, cmask)
        return (map_put(defuns, name, pc), ldefuns, cons(cons(name, pc), top_ord), map_put(map_put(mst, 9, uq1), 11, cp1))
    else:
        return (defuns, map_put(ldefuns, name, pc), top_ord, mst)

# Qualify module-local definitions as '<mod>/<name>' and promote exported defs to public signatures.
def xal_finalize_mod_defs_loop(cur_mod: str, mexp: XalStrSet, mdefs: XalVecList, defuns: XalIntMap, ldefuns: XalIntMap, top_ord: list[XalStrIntPair], uniqs: XalIntMap, caps: XalIntMap):
    if (mdefs is None):
        return (defuns, ldefuns, top_ord, uniqs, caps)
    else:
        ent = head(mdefs)
        kind = al_at(ent, 0)
        raw = al_at(ent, 1)
        ar = al_at(ent, 2)
        umask = al_at(ent, 3)
        cmask = al_at(ent, 4)
        mangled = (cur_mod + "/" + raw)
        is_exp = (al_bool((raw in mexp)) or (al_bool(("*" in mexp)) or al_bool((":all" in mexp))))
        if (al_num_eq(kind, 1) and al_truthy(is_exp)):
            return xal_finalize_mod_defs_loop(cur_mod, mexp, tail(mdefs), map_put(defuns, mangled, ar), ldefuns, cons(cons(mangled, ar), top_ord), xal_put_nonzero_mask(uniqs, mangled, umask), xal_put_nonzero_mask(caps, mangled, cmask))
        else:
            return xal_finalize_mod_defs_loop(cur_mod, mexp, tail(mdefs), defuns, map_put(ldefuns, mangled, ar), top_ord, uniqs, caps)

# Build a set of raw unqualified function names defined inside the current (module ...) block.
def xal_mdefs_raw_map(mdefs: XalVecList, acc: XalUniqStrSet) -> XalUniqStrSet:
    if (mdefs is None):
        return acc
    else:
        return xal_mdefs_raw_map(tail(mdefs), map_put(acc, al_at(head(mdefs), 1), True))

# Propagate unresolved module-body symbol references to top-level refs after excluding module-local defs.
def xal_flush_mod_refs_loop(ks: XalStrList, mraw: XalStrSet, tr: XalStrSet) -> XalStrSet:
    if (ks is None):
        return tr
    else:
        k = head(ks)
        return xal_flush_mod_refs_loop(tail(ks), mraw, (tr if (k in mraw) else map_put(tr, k, True)))

# Flush deferred symbol references recorded inside a closed (module ...) block into unit-level references.
def xal_flush_mod_refs(mst: list[Any]) -> XalStrSet:
    mrefs = al_at(mst, 13)
    if al_num_eq(al_len(mrefs), 0):
        return al_at(mst, 12)
    else:
        return xal_flush_mod_refs_loop(map_keys(mrefs), xal_mdefs_raw_map(al_at(mst, 2), {}), al_at(mst, 12))

# Record a parsed defun signature either at file scope or inside the active (module ...) accumulator.
def xal_rec_form_def(kind: int, name: str, pc: int, umask: int, cmask: int, mst: list[Any], defuns: XalIntMap, ldefuns: XalIntMap, top_ord: list[XalStrIntPair]):
    cur_mod = al_at(mst, 0)
    mst0 = map_put(map_put(map_put(mst, 7, 0), 8, 0), 10, 0)
    if al_num_eq(al_len(cur_mod), 0):
        return xal_rec_defun([kind, name, pc], umask, cmask, defuns, ldefuns, top_ord, mst0)
    else:
        nm2 = map_put(map_put(mst0, 2, cons([kind, name, pc, umask, cmask], al_at(mst0, 2))), 3, map_put(al_at(mst0, 3), name, True))
        return (defuns, ldefuns, top_ord, nm2)

# Append a length-prefixed token to the structural declaration fingerprint stream for cache invalidation.
def xal_push_decl_tok(mst: list[Any], tok: str) -> list[Any]:
    acc = al_at(mst, 6)
    return map_put(mst, 6, cons(tok, cons(bytes_u32(al_len(tok)), acc)))

# Append sorted '<pfx><name>:<mask>' tokens into the declaration hash stream so mask changes invalidate caches.
def xal_push_mask_decls_loop(pfx: str, keys: XalStrList, mp: XalIntMap, acc: XalStrList) -> XalStrList:
    if (keys is None):
        return acc
    else:
        k = head(keys)
        tok = (pfx + k + ":" + str(al_map_get_or(mp, k, 0)))
        return xal_push_mask_decls_loop(pfx, tail(keys), mp, cons(tok, cons(bytes_u32(al_len(tok)), acc)))

# Mark the start of a structural top-level declaration (macro/struct/data/import/export) in the fingerprint stream.
def xal_decl_start(mst: list[Any], kind: str) -> list[Any]:
    cur_mod = al_at(mst, 0)
    return xal_push_decl_tok(xal_push_decl_tok(mst, ("@" + cur_mod)), ("(" + kind))

# Append sorted uniqueness and capability mask tokens to the declaration stream and return its SHA-256 hash.
def xal_finish_scan_decls(u2: XalIntMap, c2: XalIntMap, mst: list[Any]) -> str:
    ukeys = map_keys(u2)
    drev1 = (
        al_at(mst, 6)
        if (ukeys is None)
        else xal_push_mask_decls_loop("!u:", xal_sort_str_list(ukeys), u2, al_at(mst, 6))
    )
    ckeys = map_keys(c2)
    drev2 = (
        drev1
        if (ckeys is None)
        else xal_push_mask_decls_loop("!c:", xal_sort_str_list(ckeys), c2, drev1)
    )
    if (drev2 is None):
        return ""
    else:
        return xal_hash16(bytes_concat(reverse(drev2)))

# Check whether the signature scanner state is currently inspecting a defun's return-type or capability header.
def xal_scan_in_hdr_p(hst: int) -> bool:
    return (
        al_bool(al_num_eq(hst, 9)) or
        (
            al_bool(al_num_eq(hst, 10)) or
            (
                al_bool(al_num_eq(hst, 12)) or
                (al_bool(al_num_eq(hst, 13)) or (al_bool(al_num_eq(hst, 14)) or al_bool(al_num_eq(hst, 17))))
            )
        )
    )

# Single-pass tail-recursive Lisp scanner collecting defun arities, module exports, imports, refs, decl hashes, and !unique/cap masks.
def xal_scan_loop(s: str, i: int, n: int, depth: int, tq: bool, hst: int, hkind: int, hname: str, pc: int, defuns: XalIntMap, ldefuns: XalIntMap, top_ord: list[XalStrIntPair], refs: XalUniqStrSet, mst: list[Any]) -> list[Any]:
    cur_mod = al_at(mst, 0)
    in_mod = al_bool((not al_num_eq(al_len(cur_mod), 0)))
    bdepth = (1 if al_truthy(in_mod) else 0)
    if (i >= n):
        if al_truthy(in_mod):
            d2, ld2, to2, u2, c2 = xal_finalize_mod_defs_loop(cur_mod, al_at(mst, 1), reverse(al_at(mst, 2)), defuns, ldefuns, top_ord, al_at(mst, 9), al_at(mst, 11))
            dh16 = xal_finish_scan_decls(u2, c2, mst)
            tr2 = xal_flush_mod_refs(mst)
            return [d2, ld2, reverse(to2), refs, al_at(mst, 4), al_at(mst, 5), al_at(mst, 3), dh16, u2, c2, tr2]
        else:
            u2 = al_at(mst, 9)
            c2 = al_at(mst, 11)
            dh16 = xal_finish_scan_decls(u2, c2, mst)
            return [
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
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 10) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xal_scan_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, tq, hst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, mst)
        elif al_num_eq(c, 59):
            nl = bytes_find_byte(s, al_wrap((i + 1)), 10)
            ni = (n if (nl < 0) else al_wrap((nl + 1)))
            return xal_scan_loop(s, ni, n, depth, tq, hst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, mst)
        elif al_num_eq(c, 34):
            ni = xal_skip_lisp_str(s, al_wrap((i + 1)), n)
            if al_num_eq(depth, bdepth):
                return xal_scan_loop(s, ni, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, refs, mst)
            elif al_num_eq(hst, 10):
                return xal_scan_loop(s, ni, n, depth, None, 12, hkind, hname, pc, defuns, ldefuns, top_ord, refs, mst)
            elif al_truthy(xal_scan_in_hdr_p(hst)):
                d2, ld2, to2, nmst = xal_rec_form_def(hkind, hname, pc, al_at(mst, 7), (al_at(mst, 10) if (al_num_eq(hst, 14) or al_num_eq(hst, 17)) else 0), mst, defuns, ldefuns, top_ord)
                return xal_scan_loop(s, ni, n, depth, None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            else:
                nmst0 = (xal_push_decl_tok(mst, al_sub(s, i, ni)) if (al_num_eq(hst, 8) or al_num_eq(hst, 7)) else mst)
                nmst = (
                    (
                        lambda ptok:
                            (
                                lambda k:
                                    (
                                        lambda is_bang:
                                            (
                                                lambda um0:
                                                    (
                                                        lambda um1:
                                                            map_put(map_put(nmst0, 7, um1), 8, al_wrap((ptok + 1)))
                                                    )((
                                                            (um0 | al_wrap((1 << (k & 63))))
                                                            if (al_truthy(is_bang) and al_num_eq((um0 & al_wrap((1 << (k & 63)))), 0))
                                                            else um0
                                                        ))
                                            )(al_at(nmst0, 7))
                                    )((
                                            al_bool(al_num_eq(ptok, 1)) and
                                            (
                                                al_bool((al_wrap((ni - i)) >= 4)) and
                                                (
                                                    al_bool(al_num_eq(al_at(s, al_wrap((i + 1))), 33)) and
                                                    (al_bool((k >= 0)) and al_bool((k < 60)))
                                                )
                                            )
                                        ))
                            )(al_wrap((pc - 1)))
                    )(al_at(nmst0, 8))
                    if (al_num_eq(hst, 4) and al_num_eq(depth, al_wrap((bdepth + 3))))
                    else nmst0
                )
                nhst = (
                    hst
                    if (al_num_eq(hst, 4) or al_num_eq(hst, 7) or al_num_eq(hst, 8) or al_num_eq(hst, 11))
                    else 0
                )
                return xal_scan_loop(s, ni, n, depth, None, nhst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, nmst)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96) or al_num_eq(c, 44)):
            is_spl = (
                al_bool(al_num_eq(c, 44)) and
                (al_bool((al_wrap((i + 1)) < n)) and al_bool(al_num_eq(al_at(s, al_wrap((i + 1))), 64)))
            )
            ni = (al_wrap((i + 2)) if al_truthy(is_spl) else al_wrap((i + 1)))
            nrefs: XalUniqStrSet = (map_put(refs, "xa-std-proper-list-p", True) if al_truthy(is_spl) else refs)
            mst_s = (
                (
                    map_put(mst, 13, map_put(al_at(mst, 13), "xa-std-proper-list-p", True))
                    if al_truthy(in_mod)
                    else map_put(mst, 12, map_put(al_at(mst, 12), "xa-std-proper-list-p", True))
                )
                if al_truthy(is_spl)
                else mst
            )
            if al_num_eq(depth, bdepth):
                return xal_scan_loop(s, ni, n, depth, (al_bool(al_num_eq(c, 39)) or al_bool(al_num_eq(c, 96))), 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_s)
            elif al_truthy(xal_scan_in_hdr_p(hst)):
                d2, ld2, to2, nmst = xal_rec_form_def(hkind, hname, pc, al_at(mst_s, 7), (al_at(mst_s, 10) if (al_num_eq(hst, 14) or al_num_eq(hst, 17)) else 0), mst_s, defuns, ldefuns, top_ord)
                return xal_scan_loop(s, ni, n, depth, None, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
            else:
                nmst0 = (
                    xal_push_decl_tok(mst_s, al_sub(s, i, ni))
                    if (al_num_eq(hst, 8) or al_num_eq(hst, 7))
                    else mst_s
                )
                nmst = (
                    map_put(nmst0, 8, al_wrap((al_at(nmst0, 8) + 1)))
                    if (al_num_eq(hst, 4) and al_num_eq(depth, al_wrap((bdepth + 3))))
                    else nmst0
                )
                nhst = (
                    hst
                    if (al_num_eq(hst, 4) or al_num_eq(hst, 7) or al_num_eq(hst, 8) or al_num_eq(hst, 11))
                    else 0
                )
                return xal_scan_loop(s, ni, n, depth, None, nhst, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, nmst)
        elif (al_num_eq(c, 35) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 40)):
            if al_num_eq(depth, bdepth):
                return xal_scan_loop(s, al_wrap((i + 2)), n, al_wrap((depth + 1)), None, 0, 0, "", 0, defuns, ldefuns, top_ord, refs, mst)
            elif al_truthy(xal_scan_in_hdr_p(hst)):
                d2, ld2, to2, nmst = xal_rec_form_def(hkind, hname, pc, al_at(mst, 7), (al_at(mst, 10) if al_num_eq(hst, 17) else 0), mst, defuns, ldefuns, top_ord)
                return xal_scan_loop(s, al_wrap((i + 2)), n, al_wrap((depth + 1)), None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            else:
                nmst0 = (xal_push_decl_tok(mst, "#(") if (al_num_eq(hst, 7) or al_num_eq(hst, 8)) else mst)
                nmst = (
                    map_put(nmst0, 8, al_wrap((al_at(nmst0, 8) + 1)))
                    if (al_num_eq(hst, 4) and al_num_eq(depth, al_wrap((bdepth + 3))))
                    else nmst0
                )
                nhst = (
                    hst
                    if (al_num_eq(hst, 4) or al_num_eq(hst, 7) or al_num_eq(hst, 8) or al_num_eq(hst, 11))
                    else 0
                )
                return xal_scan_loop(s, al_wrap((i + 2)), n, al_wrap((depth + 1)), None, nhst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, nmst)
        elif al_num_eq(c, 40):
            if al_num_eq(depth, bdepth):
                if al_truthy(tq):
                    return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 0, 0, "", 0, defuns, ldefuns, top_ord, refs, mst)
                else:
                    return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 1, 0, "", 0, defuns, ldefuns, top_ord, refs, mst)
            elif (al_num_eq(depth, al_wrap((bdepth + 1))) and al_num_eq(hst, 2)):
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 15, hkind, "", 0, defuns, ldefuns, top_ord, refs, map_put(map_put(map_put(mst, 7, 0), 8, 0), 10, 0))
            elif (al_num_eq(depth, al_wrap((bdepth + 2))) and al_num_eq(hst, 16)):
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 18, hkind, hname, 0, defuns, ldefuns, top_ord, refs, mst)
            elif (al_num_eq(depth, al_wrap((bdepth + 1))) and al_num_eq(hst, 3)):
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 4, hkind, hname, 0, defuns, ldefuns, top_ord, refs, map_put(map_put(map_put(mst, 7, 0), 8, 0), 10, 0))
            elif (al_num_eq(depth, al_wrap((bdepth + 2))) and al_num_eq(hst, 4)):
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 4, hkind, hname, al_wrap((pc + 1)), defuns, ldefuns, top_ord, refs, map_put(mst, 8, 0))
            elif (al_num_eq(depth, al_wrap((bdepth + 1))) and (al_num_eq(hst, 9) or al_num_eq(hst, 12))):
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 13, hkind, hname, pc, defuns, ldefuns, top_ord, refs, map_put(mst, 10, 0))
            elif (al_num_eq(depth, al_wrap((bdepth + 1))) and al_num_eq(hst, 10)):
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 11, hkind, hname, pc, defuns, ldefuns, top_ord, refs, mst)
            elif (al_num_eq(hst, 13) or al_num_eq(hst, 14) or al_num_eq(hst, 17)):
                d2, ld2, to2, nmst = xal_rec_form_def(hkind, hname, pc, al_at(mst, 7), (al_at(mst, 10) if al_num_eq(hst, 17) else 0), mst, defuns, ldefuns, top_ord)
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            else:
                nmst0 = (xal_push_decl_tok(mst, "(") if (al_num_eq(hst, 7) or al_num_eq(hst, 8)) else mst)
                nmst = (
                    map_put(nmst0, 8, al_wrap((al_at(nmst0, 8) + 1)))
                    if (al_num_eq(hst, 4) and al_num_eq(depth, al_wrap((bdepth + 3))))
                    else nmst0
                )
                nhst = (
                    hst
                    if (al_num_eq(hst, 4) or al_num_eq(hst, 7) or al_num_eq(hst, 8) or al_num_eq(hst, 11))
                    else 0
                )
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), None, nhst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, nmst)
        elif al_num_eq(c, 41):
            if al_num_eq(depth, 0):
                return xal_scan_loop(s, al_wrap((i + 1)), n, 0, None, 0, 0, "", 0, defuns, ldefuns, top_ord, refs, mst)
            elif (al_num_eq(depth, 1) and al_truthy(in_mod)):
                d2, ld2, to2, u2, c2 = xal_finalize_mod_defs_loop(cur_mod, al_at(mst, 1), reverse(al_at(mst, 2)), defuns, ldefuns, top_ord, al_at(mst, 9), al_at(mst, 11))
                tr2 = xal_flush_mod_refs(mst)
                nmst = map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(mst, 0, ""), 1, {}), 2, None), 7, 0), 8, 0), 9, u2), 10, 0), 11, c2), 12, tr2), 13, {})
                return xal_scan_loop(s, al_wrap((i + 1)), n, 0, None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            elif (al_num_eq(depth, al_wrap((bdepth + 2))) and al_num_eq(hst, 16)):
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 3, hkind, hname, 0, defuns, ldefuns, top_ord, refs, map_put(map_put(map_put(mst, 7, 0), 8, 0), 10, 0))
            elif (al_num_eq(depth, al_wrap((bdepth + 3))) and al_num_eq(hst, 18)):
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 16, hkind, hname, 0, defuns, ldefuns, top_ord, refs, mst)
            elif (al_num_eq(depth, al_wrap((bdepth + 2))) and al_num_eq(hst, 4)):
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 9, hkind, hname, pc, defuns, ldefuns, top_ord, refs, map_put(mst, 10, 0))
            elif (al_num_eq(depth, al_wrap((bdepth + 1))) and
                (al_num_eq(hst, 9) or al_num_eq(hst, 10) or al_num_eq(hst, 12) or al_num_eq(hst, 17))):
                d2, ld2, to2, nmst = xal_rec_form_def(hkind, hname, pc, al_at(mst, 7), 0, mst, defuns, ldefuns, top_ord)
                return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            elif (al_num_eq(depth, al_wrap((bdepth + 2))) and (al_num_eq(hst, 13) or al_num_eq(hst, 14))):
                cm = (al_at(mst, 10) if al_num_eq(hst, 14) else 0)
                if (cm > 0):
                    return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 17, hkind, hname, pc, defuns, ldefuns, top_ord, refs, map_put(mst, 10, cm))
                else:
                    d2, ld2, to2, nmst = xal_rec_form_def(hkind, hname, pc, al_at(mst, 7), 0, mst, defuns, ldefuns, top_ord)
                    return xal_scan_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), None, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
            else:
                nd = al_wrap((depth - 1))
                in_decl = (al_bool(al_num_eq(hst, 6)) or (al_bool(al_num_eq(hst, 7)) or al_bool(al_num_eq(hst, 8))))
                nmst = (xal_push_decl_tok(mst, ")") if al_truthy(in_decl) else mst)
                nhst = (4 if (al_num_eq(hst, 4) and (nd >= al_wrap((bdepth + 2)))) else ((11 if (nd >= al_wrap((bdepth + 2))) else 12) if al_num_eq(hst, 11) else (7 if (al_num_eq(hst, 7) and (nd >= al_wrap((bdepth + 1)))) else (8 if (al_num_eq(hst, 8) and (nd >= al_wrap((bdepth + 1)))) else 0))))
                return xal_scan_loop(s, al_wrap((i + 1)), n, nd, None, nhst, hkind, hname, pc, defuns, ldefuns, top_ord, refs, nmst)
        else:
            e, has_up = (
    (xal_skip_bar_sym(s, al_wrap((i + 1)), n), None)
    if al_num_eq(c, 124)
    else xal_scan_lisp_atom(s, al_wrap((i + 1)), n, (al_bool((c >= 65)) and al_bool((c <= 90))))
)
            is_dot = (al_bool(al_num_eq(al_wrap((e - i)), 1)) and al_bool(al_num_eq(c, 46)))
            is_int = (
                (xal_is_int_slice(s, i, e) if (al_num_eq(c, 45) or ((c >= 48) and (c <= 57))) else None)
                if (not al_truthy(is_dot))
                else None
            )
            is_sym = (al_bool((not al_truthy(is_dot))) and al_bool((not al_truthy(is_int))))
            raw_tok = (
                (xal_bar_name(al_sub(s, i, e)) if al_num_eq(c, 124) else al_sub(s, i, e))
                if (al_truthy(is_sym) or (not al_num_eq(hst, 0)))
                else ""
            )
            tok = (string_downcase(raw_tok) if al_truthy(has_up) else raw_tok)
            is_uspl = (al_equal(tok, "unquote-splicing") if al_truthy(is_sym) else None)
            nrefs0: XalUniqStrSet = (map_put(refs, tok, True) if al_truthy(is_sym) else refs)
            nrefs: XalUniqStrSet = (map_put(nrefs0, "xa-std-proper-list-p", True) if al_truthy(is_uspl) else nrefs0)
            mst_tr0 = (
                (
                    map_put(mst, 13, map_put(al_at(mst, 13), tok, True))
                    if al_truthy(in_mod)
                    else map_put(mst, 12, map_put(al_at(mst, 12), tok, True))
                )
                if al_truthy(is_sym)
                else mst
            )
            mst_tr = (
                (
                    map_put(mst_tr0, 13, map_put(al_at(mst_tr0, 13), "xa-std-proper-list-p", True))
                    if al_truthy(in_mod)
                    else map_put(mst_tr0, 12, map_put(al_at(mst_tr0, 12), "xa-std-proper-list-p", True))
                )
                if al_truthy(is_uspl)
                else mst_tr0
            )
            if al_num_eq(depth, bdepth):
                return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
            elif al_num_eq(hst, 1):
                if (al_equal(tok, "defun") or al_equal(tok, "def")):
                    return xal_scan_loop(s, e, n, depth, None, 2, 1, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                elif (al_equal(tok, "defun-local") or al_equal(tok, "def-")):
                    return xal_scan_loop(s, e, n, depth, None, 2, 2, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                elif ((not al_truthy(in_mod)) and al_equal(tok, "module")):
                    return xal_scan_loop(s, e, n, depth, None, 5, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                elif al_equal(tok, "import"):
                    return xal_scan_loop(s, e, n, depth, None, 6, 0, "", 0, defuns, ldefuns, top_ord, nrefs, xal_decl_start(mst_tr, "import"))
                elif (al_truthy(in_mod) and al_equal(tok, "export")):
                    return xal_scan_loop(s, e, n, depth, None, 7, 0, "", 0, defuns, ldefuns, top_ord, nrefs, xal_decl_start(mst_tr, "export"))
                elif (al_equal(tok, "struct") or
                    al_equal(tok, "defstruct") or
                    al_equal(tok, "data") or
                    al_equal(tok, "type") or
                    al_equal(tok, "trait") or
                    al_equal(tok, "impl") or
                    al_equal(tok, "defmacro") or
                    al_equal(tok, "extern-c") or
                    al_equal(tok, "export-c")):
                    return xal_scan_loop(s, e, n, depth, None, 8, 0, "", 0, defuns, ldefuns, top_ord, nrefs, xal_decl_start(mst_tr, tok))
                else:
                    return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
            elif al_num_eq(hst, 2):
                if al_truthy(is_int):
                    return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                else:
                    return xal_scan_loop(s, e, n, depth, None, 3, hkind, tok, 0, defuns, ldefuns, top_ord, nrefs, map_put(map_put(map_put(mst_tr, 7, 0), 8, 0), 10, 0))
            elif al_num_eq(hst, 3):
                if ((not al_num_eq(c, 124)) and al_equal(tok, "nil")):
                    return xal_scan_loop(s, e, n, depth, None, 9, hkind, hname, 0, defuns, ldefuns, top_ord, nrefs, map_put(map_put(map_put(mst_tr, 7, 0), 8, 0), 10, 0))
                else:
                    return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
            elif al_num_eq(hst, 4):
                if al_num_eq(depth, al_wrap((bdepth + 2))):
                    npc = (al_wrap((pc + 1)) if (al_truthy(is_sym) and (not al_equal(tok, "&rest"))) else pc)
                    return xal_scan_loop(s, e, n, depth, None, 4, hkind, hname, npc, defuns, ldefuns, top_ord, nrefs, mst_tr)
                else:
                    nmst = ((
                        lambda ptok:
                            (
                                lambda k:
                                    (
                                        lambda is_bang:
                                            (
                                                lambda um0:
                                                    (
                                                        lambda um1:
                                                            map_put(map_put(mst_tr, 7, um1), 8, al_wrap((ptok + 1)))
                                                    )((
                                                            (um0 | al_wrap((1 << (k & 63))))
                                                            if (al_truthy(is_bang) and al_num_eq((um0 & al_wrap((1 << (k & 63)))), 0))
                                                            else um0
                                                        ))
                                            )(al_at(mst_tr, 7))
                                    )((
                                            (
                                                (
                                                    al_bool((al_len(tok) >= 2)) and
                                                    (al_bool(al_num_eq(al_at(tok, 0), 33)) and (al_bool((k >= 0)) and al_bool((k < 60))))
                                                )
                                                if al_truthy(is_sym)
                                                else None
                                            )
                                            if al_num_eq(ptok, 1)
                                            else None
                                        ))
                            )(al_wrap((pc - 1)))
                    )(al_at(mst_tr, 8)) if al_num_eq(depth, al_wrap((bdepth + 3))) else ((
                        lambda k:
                            (
                                lambda um0:
                                    (
                                        lambda um1:
                                            map_put(mst_tr, 7, um1)
                                    )((
                                            (um0 | al_wrap((1 << (k & 63))))
                                            if ((k >= 0) and (k < 60) and al_num_eq((um0 & al_wrap((1 << (k & 63)))), 0))
                                            else um0
                                        ))
                            )(al_at(mst_tr, 7))
                    )(al_wrap((pc - 1))) if (al_num_eq(depth, al_wrap((bdepth + 4))) and
                        al_truthy(is_sym) and
                        (al_equal(tok, "!unique") or
                            al_equal(tok, "!vec") or
                            al_equal(tok, "!map") or
                            al_equal(tok, "!i64-vec") or
                            al_equal(tok, "!f64-vec") or
                            al_equal(tok, "!f32-vec") or
                            al_equal(tok, "!i32-vec") or
                            al_equal(tok, "!u8-vec")) and
                        al_num_eq(al_at(mst_tr, 8), 2)) else mst_tr))
                    return xal_scan_loop(s, e, n, depth, None, 4, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, nmst)
            elif al_num_eq(hst, 5):
                if (al_truthy(is_sym) and (not al_equal(tok, "nil")) and (not al_equal(tok, "t"))):
                    nmst = map_put(map_put(map_put(map_put(map_put(mst_tr, 0, tok), 1, {}), 2, None), 5, map_put(al_at(mst_tr, 5), tok, True)), 13, {})
                    return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, nmst)
                else:
                    return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
            elif al_num_eq(hst, 6):
                nmst0 = xal_push_decl_tok(mst_tr, tok)
                nmst = (
                    map_put(nmst0, 4, map_put(al_at(nmst0, 4), tok, True))
                    if (al_truthy(is_sym) and (not al_equal(tok, "nil")) and (not al_equal(tok, "t")))
                    else nmst0
                )
                return xal_scan_loop(s, e, n, depth, None, 8, 0, "", 0, defuns, ldefuns, top_ord, nrefs, nmst)
            elif al_num_eq(hst, 7):
                nmst0 = xal_push_decl_tok(mst_tr, tok)
                nmst = (
                    map_put(nmst0, 1, map_put(al_at(nmst0, 1), tok, True))
                    if (al_truthy(is_sym) and
                        al_num_eq(depth, al_wrap((bdepth + 1))) and
                        (not al_equal(tok, "nil")) and
                        (not al_equal(tok, "t")))
                    else nmst0
                )
                return xal_scan_loop(s, e, n, depth, None, 7, 0, "", 0, defuns, ldefuns, top_ord, nrefs, nmst)
            elif al_num_eq(hst, 8):
                return xal_scan_loop(s, e, n, depth, None, 8, 0, "", 0, defuns, ldefuns, top_ord, nrefs, xal_push_decl_tok(mst_tr, tok))
            elif al_num_eq(hst, 9):
                if (al_truthy(is_sym) and al_equal(tok, "->")):
                    return xal_scan_loop(s, e, n, depth, None, 10, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, mst_tr)
                else:
                    cm = (xal_cap_tok_mask(tok) if al_truthy(is_sym) else 0)
                    if (cm > 0):
                        return xal_scan_loop(s, e, n, depth, None, 17, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, map_put(mst_tr, 10, cm))
                    else:
                        d2, ld2, to2, nmst = xal_rec_form_def(hkind, hname, pc, al_at(mst_tr, 7), 0, mst_tr, defuns, ldefuns, top_ord)
                        return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
            elif al_num_eq(hst, 10):
                return xal_scan_loop(s, e, n, depth, None, 12, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, mst_tr)
            elif al_num_eq(hst, 11):
                return xal_scan_loop(s, e, n, depth, None, 11, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, mst_tr)
            elif al_num_eq(hst, 12):
                cm = (xal_cap_tok_mask(tok) if al_truthy(is_sym) else 0)
                if (cm > 0):
                    return xal_scan_loop(s, e, n, depth, None, 17, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, map_put(mst_tr, 10, cm))
                else:
                    d2, ld2, to2, nmst = xal_rec_form_def(hkind, hname, pc, al_at(mst_tr, 7), 0, mst_tr, defuns, ldefuns, top_ord)
                    return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
            elif al_num_eq(hst, 13):
                cm = (
                    xal_cap_tok_mask(tok)
                    if (al_truthy(is_sym) and (al_len(tok) >= 2) and al_num_eq(al_at(tok, 0), 33))
                    else -1
                )
                if (cm >= 0):
                    return xal_scan_loop(s, e, n, depth, None, 14, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, map_put(mst_tr, 10, cm))
                else:
                    d2, ld2, to2, nmst = xal_rec_form_def(hkind, hname, pc, al_at(mst_tr, 7), 0, mst_tr, defuns, ldefuns, top_ord)
                    return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
            elif al_num_eq(hst, 14):
                cm = ((al_at(mst_tr, 10) | xal_cap_tok_mask(tok)) if al_truthy(is_sym) else al_at(mst_tr, 10))
                return xal_scan_loop(s, e, n, depth, None, 14, hkind, hname, pc, defuns, ldefuns, top_ord, nrefs, map_put(mst_tr, 10, cm))
            elif al_num_eq(hst, 15):
                if (not al_truthy(is_sym)):
                    return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                else:
                    return xal_scan_loop(s, e, n, depth, None, 16, hkind, tok, 0, defuns, ldefuns, top_ord, nrefs, map_put(map_put(map_put(mst_tr, 7, 0), 8, 0), 10, 0))
            elif al_num_eq(hst, 16):
                if al_truthy(is_sym):
                    return xal_scan_loop(s, e, n, depth, None, 16, hkind, hname, 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                else:
                    return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
            elif al_num_eq(hst, 18):
                if al_truthy(is_sym):
                    return xal_scan_loop(s, e, n, depth, None, 18, hkind, hname, 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
                else:
                    return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)
            elif al_num_eq(hst, 17):
                d2, ld2, to2, nmst = xal_rec_form_def(hkind, hname, pc, al_at(mst_tr, 7), al_at(mst_tr, 10), mst_tr, defuns, ldefuns, top_ord)
                return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
            else:
                return xal_scan_loop(s, e, n, depth, None, 0, 0, "", 0, defuns, ldefuns, top_ord, nrefs, mst_tr)

# Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
def xal_skip_shebang(s: str, n: int) -> int:
    if ((n >= 2) and al_num_eq(al_at(s, 0), 35) and al_num_eq(al_at(s, 1), 33)):
        nl = bytes_find_byte(s, 2, 10)
        if (nl < 0):
            return n
        else:
            return al_wrap((nl + 1))
    else:
        return 0

# Run the single-pass signature scanner over a source string to produce module/signature metadata.
def xal_scan_sigs(src: str) -> list[Any]:
    n = al_len(src)
    return xal_scan_loop(src, xal_skip_shebang(src, n), n, 0, None, 0, 0, "", 0, {}, {}, None, {}, ["", {}, None, {}, {}, {}, None, 0, 0, {}, 0, {}, {}, {}])

# Pack ordered (name . arity) public definitions into binary [u32 slen, name, u32 arity] records.
def xal_pack_top_ord_loop(xs: list[XalStrIntPair], acc: XalStrList) -> str:
    if (xs is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        p = head(xs)
        nm = head(p)
        ar = tail(p)
        return xal_pack_top_ord_loop(tail(xs), cons(bytes_u32(ar), cons(nm, cons(bytes_u32(al_len(nm)), acc))))

# Pack candidate external symbol references (excluding locally defined functions) for dependency resolution.
def xal_pack_ext_cands_loop(keys: XalStrList, defuns: XalIntMap, ldefuns: XalIntMap, mod_raw: XalStrSet, top_refs: XalStrSet, acc: XalStrList) -> str:
    if (keys is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        k = head(keys)
        if ((k in defuns) or (k in ldefuns) or ((k in mod_raw) and (not (k in top_refs)))):
            return xal_pack_ext_cands_loop(tail(keys), defuns, ldefuns, mod_raw, top_refs, acc)
        else:
            return xal_pack_ext_cands_loop(tail(keys), defuns, ldefuns, mod_raw, top_refs, cons(k, cons(bytes_u32(al_len(k)), acc)))

# Pack referenced symbols pruned by local defuns/module-locals so XIF meta lookup still sees sibling type names.
def xal_pack_pruned_refs_loop(keys: XalStrList, defuns: XalIntMap, ldefuns: XalIntMap, mod_raw: XalStrSet, top_refs: XalStrSet, acc: XalStrList) -> str:
    if (keys is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        k = head(keys)
        if ((k in defuns) or (k in ldefuns) or ((k in mod_raw) and (not (k in top_refs)))):
            return xal_pack_pruned_refs_loop(tail(keys), defuns, ldefuns, mod_raw, top_refs, cons(k, cons(bytes_u32(al_len(k)), acc)))
        else:
            return xal_pack_pruned_refs_loop(tail(keys), defuns, ldefuns, mod_raw, top_refs, acc)

# Pack external module import names (excluding inline-defined modules) into binary records.
def xal_pack_imports_loop(keys: XalStrList, self_mods: XalStrSet, acc: XalStrList) -> str:
    if (keys is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        k = head(keys)
        if (k in self_mods):
            return xal_pack_imports_loop(tail(keys), self_mods, acc)
        else:
            return xal_pack_imports_loop(tail(keys), self_mods, cons(k, cons(bytes_u32(al_len(k)), acc)))

# Compact cached signature summary vec (11 slots: top-ord, ext-cands, imports, decls-h16, uniq-bin, cap-bin, pruned-refs):
# 0:size 1:mtime 2:sig-entry-hash 3:has-std-parse 4:top-ord-bin 5:ext-cands-bin 6:imports-bin 7:decls-h16 8:uniq-bin 9:cap-bin 10:pruned-refs-bin
# Scanner-semantics version mixed into XSG8 entry hashes and XPL2 plan keys; bump whenever xal-scan-sigs changes.
def xal_sig_scanner_ver() -> str:
    return "xsg8-scan-v5"

# Mix the active signature scanner version with a source file's SHA-256 so scanner upgrades invalidate stale _sigs_v8.bin entries.
def xal_sig_entry_hash(src_hash16: str) -> str:
    return xal_hash16_multi([xal_sig_scanner_ver(), src_hash16])

# Scan a source file inside a temporary arena and pack its 11-slot XSG8 cached signature summary vector.
def xal_scan_summary(src: str, sz: Any, mt: Any, hash16: str) -> list[Any]:
    # with-arena
    sig = xal_scan_sigs(src)
    defuns = al_at(sig, 0)
    ldefuns = al_at(sig, 1)
    top_ord = al_at(sig, 2)
    refs = al_at(sig, 3)
    imports = al_at(sig, 4)
    self_mods = al_at(sig, 5)
    mod_raw = al_at(sig, 6)
    dbin = al_at(sig, 7)
    ubin = xal_pack_u64_map(al_at(sig, 8))
    cbin_caps = xal_pack_u64_map(al_at(sig, 9))
    has_std = (al_bool(("xa-std-parse-lisp" in defuns)) or al_bool(("xa-std-parse-lisp" in ldefuns)))
    tbin = xal_pack_top_ord_loop(top_ord, None)
    ref_keys = xal_sort_str_list(map_keys(refs))
    cbin = xal_pack_ext_cands_loop(ref_keys, defuns, ldefuns, mod_raw, al_at(sig, 10), None)
    pbin = xal_pack_pruned_refs_loop(ref_keys, defuns, ldefuns, mod_raw, al_at(sig, 10), None)
    ibin = xal_pack_imports_loop(xal_sort_str_list(map_keys(imports)), self_mods, None)
    return [sz, mt, xal_sig_entry_hash(hash16), has_std, tbin, cbin, ibin, dbin, ubin, cbin_caps, pbin]

# Binary Sig Cache (_sigs_v8.bin, magic "XSG8": zero-decode-loop O(1) entry slicing!)
# Serialize sorted signature cache map entries into the XSG8 binary blob.
def xal_enc_sig_entries(keys: XalStrList, cmap: XalVecMap, acc: XalStrList) -> str:
    if (keys is None):
        return bytes_concat(reverse(acc))
    else:
        p = head(keys)
        ent = cmap.get(p)
        sz = al_at(ent, 0)
        mt = al_at(ent, 1)
        h16 = al_at(ent, 2)
        hstd = (1 if al_truthy(al_at(ent, 3)) else 0)
        tbin = al_at(ent, 4)
        cbin = al_at(ent, 5)
        ibin = al_at(ent, 6)
        dbin = al_at(ent, 7)
        ubin = al_at(ent, 8)
        cpbin = al_at(ent, 9)
        pbin = al_at(ent, 10)
        a1 = cons(p, cons(bytes_u32(al_len(p)), acc))
        __th_1 = cons(bytes_u32(hstd), cons(h16, cons(bytes_u64(mt), cons(bytes_u64(sz), a1))))
        __th_2 = cons(bytes_u32(al_len(tbin)), __th_1)
        __th_3 = cons(tbin, __th_2)
        __th_4 = cons(bytes_u32(al_len(cbin)), __th_3)
        __th_5 = cons(cbin, __th_4)
        __th_6 = cons(bytes_u32(al_len(ibin)), __th_5)
        __th_7 = cons(ibin, __th_6)
        __th_8 = cons(bytes_u32(al_len(dbin)), __th_7)
        __th_9 = cons(dbin, __th_8)
        __th_10 = cons(bytes_u32(al_len(ubin)), __th_9)
        __th_11 = cons(ubin, __th_10)
        __th_12 = cons(bytes_u32(al_len(cpbin)), __th_11)
        __th_13 = cons(cpbin, __th_12)
        __th_14 = cons(bytes_u32(al_len(pbin)), __th_13)
        __th_15 = cons(pbin, __th_14)
        return xal_enc_sig_entries(tail(keys), cmap, __th_15)

# Atomically write and HMAC-sign the _sigs_v8.bin (XSG8) signature cache file.
# !caps: (!io !fs)
def xal_save_sig_cache(key: str, cache_path: str, cmap: XalVecMap) -> bool:
    keys = xal_sort_str_list(map_keys(cmap))
    hdr = [bytes_u32(xal_list_len(keys)), "XSG8"]
    blob = xal_enc_sig_entries(keys, cmap, hdr)
    return xal_atomic_write_auth(key, blob, cache_path, 420, "sigs")

# Decode XSG8 binary signature cache entries into a path->summary-vector map with strict bounds checking.
def xal_dec_sig_entries(buf: str, pos: int, n: int, rem: int, cmap: XalUniqVecMap) -> XalUniqVecMap:
    if (rem <= 0):
        if al_num_eq(pos, n):
            return cmap
        else:
            raise RuntimeError("Trailing bytes in XSG8 sig cache")
    elif (pos >= n):
        raise RuntimeError("Truncated XSG8 sig cache")
    else:
        p, p1 = xal_read_str_at(buf, pos)
        sz = xal_read_u64_at(buf, p1)
        mt = xal_read_u64_at(buf, al_wrap((p1 + 8)))
        h16 = xal_read_slice_at(buf, al_wrap((p1 + 16)), 64, "XSG8 hash16")
        hstd = al_bool((not al_num_eq(xal_read_u32_at(buf, al_wrap((p1 + 80))), 0)))
        tl = xal_read_u32_at(buf, al_wrap((p1 + 84)))
        t0 = al_wrap((p1 + 88))
        tbin = xal_read_slice_at(buf, t0, tl, "XSG8 top-ord")
        t1 = al_wrap((t0 + tl))
        cl = xal_read_u32_at(buf, t1)
        c0 = al_wrap((t1 + 4))
        cbin = xal_read_slice_at(buf, c0, cl, "XSG8 ext-cands")
        c1 = al_wrap((c0 + cl))
        il = xal_read_u32_at(buf, c1)
        i0 = al_wrap((c1 + 4))
        ibin = xal_read_slice_at(buf, i0, il, "XSG8 imports")
        i1 = al_wrap((i0 + il))
        dl = xal_read_u32_at(buf, i1)
        d0 = al_wrap((i1 + 4))
        dbin = xal_read_slice_at(buf, d0, dl, "XSG8 decls")
        d1 = al_wrap((d0 + dl))
        ul = xal_read_u32_at(buf, d1)
        u0 = al_wrap((d1 + 4))
        ubin = xal_read_slice_at(buf, u0, ul, "XSG8 uniqs")
        u1 = al_wrap((u0 + ul))
        cpl = xal_read_u32_at(buf, u1)
        cp0 = al_wrap((u1 + 4))
        cpbin = xal_read_slice_at(buf, cp0, cpl, "XSG8 caps")
        cp1 = al_wrap((cp0 + cpl))
        pl = xal_read_u32_at(buf, cp1)
        p0 = al_wrap((cp1 + 4))
        pbin = xal_read_slice_at(buf, p0, pl, "XSG8 pruned-refs")
        p2 = al_wrap((p0 + pl))
        return xal_dec_sig_entries(buf, p2, n, al_wrap((rem - 1)), map_put(cmap, p, [sz, mt, h16, hstd, tbin, cbin, ibin, dbin, ubin, cpbin, pbin]))

# Authenticate via HMAC-SHA256 and decode the XSG8 signature cache, returning an empty map on miss.
# !caps: (!fs-ro !try)
def xal_load_sig_cache(key: str, cache_path: str) -> XalVecMap:
    buf = xal_read_authentic(key, cache_path)
    if (buf is None):
        return {}
    elif (al_len(buf) < 8):
        raise RuntimeError("Truncated XSG8 sig cache header")
    elif (not al_truthy(string_eq_at(buf, 0, "XSG8"))):
        raise RuntimeError("Invalid XSG8 sig cache header")
    else:
        cnt = xal_read_u32_at(buf, 4)
        if ((cnt < 0) or (cnt > 1000000)):
            raise RuntimeError("Invalid XSG8 sig cache entry count")
        else:
            return xal_dec_sig_entries(buf, 8, al_len(buf), cnt, {})

# Format externs alist
# Format extern signature alist entries (arity plus optional uniqueness and capability masks) as safely quoted S-expression strings.
def xal_fmt_extern_items(xs: list[XalStrAnyPair], acc: XalStrList) -> XalStrList:
    if (xs is None):
        return reverse(acc)
    else:
        e = head(xs)
        nm = format_sexp(head(e))
        v = tail(e)
        item = (
            (
                lambda ar, rest:
                    (
                        bytes_concat(["(", nm, " ", str(ar), " ", str(head(rest)), " . ", str(tail(rest)), ")"])
                        if pairp(rest)
                        else bytes_concat(["(", nm, " ", str(ar), " . ", str(rest), ")"])
                    )
            )(head(v), tail(v))
            if pairp(v)
            else bytes_concat(["(", nm, " . ", str(v), ")"])
        )
        return xal_fmt_extern_items(tail(xs), cons(item, acc))

# Render the externs signature list written to temporary compiler externs files.
def xal_format_externs(externs: list[XalStrAnyPair]) -> str:
    if (externs is None):
        return "()\n"
    else:
        return bytes_concat(["(", string_join(xal_fmt_extern_items(externs, None), " "), ")\n"])

# Parse non-comment manifest lines, resolving each entry relative to CWD or the manifest directory.
# !caps: (!fs-ro !try)
def xal_read_manifest_loop(text: str, pos: int, n: int, man_dir: str, acc: XalStrList):
    if (pos >= n):
        return (reverse(acc), None)
    else:
        nl = bytes_find_byte(text, pos, 10)
        raw_end = (n if (nl < 0) else nl)
        nxt = (n if (nl < 0) else al_wrap((nl + 1)))
        l0 = xal_skip_ws_l(text, pos, raw_end)
        l1 = xal_trim_ws_r(text, l0, raw_end)
        if ((l0 >= l1) or al_num_eq(al_at(text, l0), 35)):
            return xal_read_manifest_loop(text, nxt, n, man_dir, acc)
        else:
            line = al_sub(text, l0, l1)
            if al_truthy(xal_stat_quiet(line)):
                return xal_read_manifest_loop(text, nxt, n, man_dir, cons(line, acc))
            else:
                rel = xal_path_join(man_dir, line)
                if al_truthy(xal_stat_quiet(rel)):
                    return xal_read_manifest_loop(text, nxt, n, man_dir, cons(rel, acc))
                else:
                    return (None, ("Manifest entry not found: " + line))

# Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
# `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
# their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
# The linker gives each file its own scope for `def-`/`defun-local` helpers (a private helper may shadow a public name of
# another file inside its own unit), so only two PUBLIC definitions of one name in different files are an error here
# (the whole-program CLI path rejects private collisions too, since it has one flat scope).
# Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil otherwise.
def xal_dup_def_name(f):
    if (pairp(f) and
        pairp(tail(f)) and
        symbolp(head(f)) and
        (al_equal(str(head(f)), "def") or
            al_equal(str(head(f)), "defun") or
            al_equal(str(head(f)), "def-") or
            al_equal(str(head(f)), "defun-local"))):
        hdr = nth(1, f)
        nm = (hdr if symbolp(hdr) else (head(hdr) if (pairp(hdr) and symbolp(head(hdr))) else None))
        if al_truthy(nm):
            return cons(str(nm), (al_equal(str(head(f)), "def") or al_equal(str(head(f)), "defun")))
        else:
            return None
    else:
        return None

# Scan one parsed file's top-level forms for cross-file duplicate definitions under strict or public-only rules.
def xal_dup_scan_forms(forms: list[Any], path: str, seen: dict[str, tuple[str, Any]], strict: bool):
    if (forms is None):
        return seen
    else:
        d = xal_dup_def_name(head(forms))
        nm = (head(d) if al_truthy(d) else None)
        prev = (seen.get(nm) if al_truthy(nm) else None)
        pub_path = (tail(prev) if al_truthy(prev) else None)
        if (nm is None):
            return xal_dup_scan_forms(tail(forms), path, seen, strict)
        elif (string_find(string_downcase(nm), "__xat_", 0) >= 0):
            return ("Link error: forbidden internal compiler name " + string_downcase(nm) + " in " + path + ": the __xat_ prefix is reserved for trait lowering")
        elif (al_truthy(strict) and al_truthy(prev) and (not al_equal(head(prev), path))):
            return ("Duplicate definition of " + nm + " (in " + head(prev) + " and " + path + ")")
        elif (al_truthy(tail(d)) and al_truthy(pub_path) and (not al_equal(pub_path, path))):
            return ("Duplicate definition of " + nm + " (in " + pub_path + " and " + path + ")")
        else:
            return xal_dup_scan_forms(tail(forms), path, map_put(seen, nm, cons(
                (head(prev) if al_truthy(prev) else path),
                ((pub_path if al_truthy(pub_path) else path) if al_truthy(tail(d)) else pub_path)
            )), strict)

# Parse and check a list of manifest source files for cross-file duplicate definitions.
# !caps: !fs-ro
def xal_dup_scan_files(paths: XalStrList, seen: dict[str, tuple[str, Any]], strict: bool):
    if (paths is None):
        return None
    else:
        pr = xal_dup_parse(read_file(head(paths)))
        r = (xal_dup_scan_forms(tail(pr), head(paths), seen, strict) if al_truthy(head(pr)) else seen)
        if stringp(r):
            return r
        else:
            return xal_dup_scan_files(tail(paths), r, strict)

# Parse Alien source via pure try-parse-lisp for duplicate-definition checking, returning (nil . nil) on parse error.
def xal_dup_parse(src: str) -> tuple[bool, list[Any]]:
    r = try_parse_lisp(src)
    if al_eq(al_at(r, 0), sym("ok")):
        return cons(True, al_at(r, 1))
    else:
        return cons(None, None)

# Extract `(name . is-pub)` top-level definition entries from parsed forms in source order.
def xal_dup_extract_defs(forms, acc):
    if (forms is None):
        return reverse(acc)
    else:
        d = xal_dup_def_name(head(forms))
        return xal_dup_extract_defs(tail(forms), (cons(d, acc) if al_truthy(d) else acc))

# Skip a double-quoted string returning the index after its closing quote, or -1 if unterminated.
def xal_dup_skip_str(s, i, n):
    if (i >= n):
        return -1
    else:
        c = al_at(s, i)
        if al_num_eq(c, 34):
            return al_wrap((i + 1))
        elif al_num_eq(c, 92):
            if (al_wrap((i + 1)) >= n):
                return -1
            else:
                return xal_dup_skip_str(s, al_wrap((i + 2)), n)
        else:
            return xal_dup_skip_str(s, al_wrap((i + 1)), n)

# Skip a '|...|' escaped symbol returning the index after its closing bar, or -1 if unterminated.
def xal_dup_skip_bar(s, i, n):
    if (i >= n):
        return -1
    else:
        c = al_at(s, i)
        if al_num_eq(c, 124):
            return al_wrap((i + 1))
        elif al_num_eq(c, 92):
            if (al_wrap((i + 1)) >= n):
                return -1
            else:
                return xal_dup_skip_bar(s, al_wrap((i + 2)), n)
        else:
            return xal_dup_skip_bar(s, al_wrap((i + 1)), n)

# Fast zero-AST depth-0 scanner extracting top-level `(def|defun|def-|defun-local name ...)` entries,
# returning `(t . defs)` or `(nil . nil)` when rare escapes, `#(`, dotted pairs, dangling quotes, or syntax require full `parse-lisp` fallback.
def xal_dup_fast_loop(s, i, n, depth, st, is_pub, qp, acc):
    if (i >= n):
        if (al_num_eq(depth, 0) and (not al_truthy(qp))):
            return cons(True, reverse(acc))
        else:
            return cons(None, None)
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 10) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xal_dup_fast_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, st, is_pub, qp, acc)
        elif (c < 32):
            return cons(None, None)
        elif al_num_eq(c, 59):
            nl = bytes_find_byte(s, al_wrap((i + 1)), 10)
            return xal_dup_fast_loop(s, (n if (nl < 0) else al_wrap((nl + 1))), n, depth, st, is_pub, qp, acc)
        elif al_num_eq(c, 34):
            ni = xal_dup_skip_str(s, al_wrap((i + 1)), n)
            if (ni < 0):
                return cons(None, None)
            else:
                return xal_dup_fast_loop(s, ni, n, depth, (0 if (al_num_eq(st, 1) or al_num_eq(st, 2)) else st), (None if (al_num_eq(st, 1) or al_num_eq(st, 2)) else is_pub), None, acc)
        elif al_num_eq(c, 124):
            if (al_num_eq(st, 1) or al_num_eq(st, 2)):
                return cons(None, None)
            else:
                ni = xal_dup_skip_bar(s, al_wrap((i + 1)), n)
                if (ni < 0):
                    return cons(None, None)
                else:
                    return xal_dup_fast_loop(s, ni, n, depth, st, is_pub, None, acc)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96)):
            if (al_num_eq(st, 1) or al_num_eq(st, 2) or al_num_eq(depth, 0)):
                return cons(None, None)
            else:
                return xal_dup_fast_loop(s, al_wrap((i + 1)), n, depth, st, is_pub, True, acc)
        elif al_num_eq(c, 44):
            if (al_num_eq(st, 1) or al_num_eq(st, 2) or al_num_eq(depth, 0)):
                return cons(None, None)
            else:
                ni = (
                    al_wrap((i + 2))
                    if ((al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 64))
                    else al_wrap((i + 1))
                )
                return xal_dup_fast_loop(s, ni, n, depth, st, is_pub, True, acc)
        elif (al_num_eq(c, 35) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 40)):
            return cons(None, None)
        elif al_num_eq(c, 40):
            if al_num_eq(depth, 0):
                return xal_dup_fast_loop(s, al_wrap((i + 1)), n, 1, 1, None, None, acc)
            elif al_num_eq(st, 2):
                return cons(None, None)
            else:
                return xal_dup_fast_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 0, None, None, acc)
        elif al_num_eq(c, 41):
            if ((depth <= 0) or al_truthy(qp)):
                return cons(None, None)
            else:
                return xal_dup_fast_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), 0, None, None, acc)
        else:
            e = bytes_scan_atom(s, al_wrap((i + 1)))
            if (al_num_eq(al_wrap((e - i)), 1) and al_num_eq(c, 46)):
                return cons(None, None)
            elif al_num_eq(st, 1):
                tok = string_downcase(al_sub(s, i, e))
                if (al_equal(tok, "def") or al_equal(tok, "defun")):
                    return xal_dup_fast_loop(s, e, n, depth, 2, True, None, acc)
                elif (al_equal(tok, "def-") or al_equal(tok, "defun-local")):
                    return xal_dup_fast_loop(s, e, n, depth, 2, None, None, acc)
                else:
                    return xal_dup_fast_loop(s, e, n, depth, 0, None, None, acc)
            elif al_num_eq(st, 2):
                nm = string_downcase(al_sub(s, i, e))
                if (al_num_eq(al_len(nm), 0) or
                    al_num_eq(c, 35) or
                    al_equal(nm, ".") or
                    al_equal(nm, "nil") or
                    ((c >= 48) and (c <= 57)) or
                    ((al_num_eq(c, 45) or al_num_eq(c, 43)) and
                        (al_len(nm) > 1) and
                        (al_num_eq(al_at(s, al_wrap((i + 1))), 46) or
                            ((al_at(s, al_wrap((i + 1))) >= 48) and (al_at(s, al_wrap((i + 1))) <= 57))))):
                    return cons(None, None)
                else:
                    return xal_dup_fast_loop(s, e, n, depth, 0, None, None, cons(cons(nm, is_pub), acc))
            else:
                return xal_dup_fast_loop(s, e, n, depth, 0, None, None, acc)

# Extract top-level def entries using the zero-AST fast scanner, falling back to full `parse-lisp` on rare syntax.
# !caps: !try
def xal_dup_defs_for_src(src):
    n = al_len(src)
    start = xal_skip_shebang(src, n)
    fr = xal_dup_fast_loop(src, start, n, 0, 0, None, None, None)
    if al_truthy(head(fr)):
        return tail(fr)
    else:
        pr = xal_dup_parse(src)
        if al_truthy(head(pr)):
            return xal_dup_extract_defs(tail(pr), None)
        else:
            return None

# Actor worker scanning manifest source files in parallel to extract top-level definition lists (catching I/O errors cleanly).
# !caps: (!fs-ro !actors !try)
def xal_dup_worker_loop(parent):
    cont = (
        lambda __xar_m:
            (
                None
                if (__xar_m is None)
                else (lambda job: (
                    lambda src:
                        ((
                            send(parent, [sym("err"), self(), head(job), ("Cannot read " + tail(job))])
                            if (src is None)
                            else send(parent, [sym("ok"), self(), head(job), xal_dup_defs_for_src(src)])
                        ), True)[-1]
                )(xal_read_input(tail(job))))(__xar_m)
            )
    )(recv())
    if al_truthy(cont):
        return xal_dup_worker_loop(parent)
    else:
        return None

# Spawn n actor workers for parallel duplicate-definition parsing.
# !caps: (!fs-ro !actors !try)
def xal_spawn_dup_workers(parent, n, acc):
    if (n <= 0):
        return acc
    else:
        return xal_spawn_dup_workers(parent, al_wrap((n - 1)), cons(spawn(xal_dup_worker_loop, [parent]), acc))

# Coordinator loop feeding indexed file paths to duplicate-scan workers, draining cleanly on worker errors.
# !caps: !actors
def xal_dup_pool_loop(rem_jobs, pending, res_map, first_err):
    if (pending <= 0):
        return (res_map, first_err)
    else:
        msg = (
            lambda __xar_m:
                (
                    (lambda wpid, idx, defs: [sym("ok"), wpid, idx, defs])(__xar_m[1], __xar_m[2], __xar_m[3])
                    if (isinstance(__xar_m, list) and len(__xar_m) == 4 and al_equal(__xar_m[0], sym("ok")) and True and True and True)
                    else (
                        (lambda wpid, idx, err: [sym("err"), wpid, idx, err])(__xar_m[1], __xar_m[2], __xar_m[3])
                        if (isinstance(__xar_m, list) and len(__xar_m) == 4 and al_equal(__xar_m[0], sym("err")) and True and True and True)
                        else None
                    )
                )
        )(recv())
        tag = al_at(msg, 0)
        wpid = al_at(msg, 1)
        idx = al_at(msg, 2)
        val = al_at(msg, 3)
        nerr = (
            (val if stringp(val) else format_sexp(val))
            if ((first_err is None) and al_eq(tag, sym("err")))
            else first_err
        )
        nmap = (map_put(res_map, idx, val) if al_eq(tag, sym("ok")) else res_map)
        if ((rem_jobs is None) or (not (nerr is None))):
            send(wpid, None)
            return xal_dup_pool_loop(None, al_wrap((pending - 1)), nmap, nerr)
        else:
            send(wpid, head(rem_jobs))
            return xal_dup_pool_loop(tail(rem_jobs), pending, nmap, nerr)

# Merge one file's extracted `(name . is-pub)` list into `seen`, returning an error string on collision. A source
# definition taking the `__xat_` namespace the trait lowering owns is refused outright: it would stand in for an
# impl helper or specialization another unit links against.
def xal_dup_merge_one(defs, path, seen, strict):
    if (defs is None):
        return seen
    else:
        d = head(defs)
        nm = head(d)
        prev = seen.get(nm)
        pub_path = (tail(prev) if al_truthy(prev) else None)
        if (string_find(string_downcase(nm), "__xat_", 0) >= 0):
            return ("Link error: forbidden internal compiler name " + string_downcase(nm) + " in " + path + ": the __xat_ prefix is reserved for trait lowering")
        elif (al_truthy(strict) and al_truthy(prev) and (not al_equal(head(prev), path))):
            return ("Duplicate definition of " + nm + " (in " + head(prev) + " and " + path + ")")
        elif (al_truthy(tail(d)) and al_truthy(pub_path) and (not al_equal(pub_path, path))):
            return ("Duplicate definition of " + nm + " (in " + pub_path + " and " + path + ")")
        else:
            return xal_dup_merge_one(tail(defs), path, map_put(seen, nm, cons(
                (head(prev) if al_truthy(prev) else path),
                ((pub_path if al_truthy(pub_path) else path) if al_truthy(tail(d)) else pub_path)
            )), strict)

# Merge per-file extracted definition lists in deterministic manifest order to detect cross-file duplicates.
def xal_dup_merge_all(paths, idx, res_map, seen, strict):
    if (paths is None):
        return None
    else:
        r = xal_dup_merge_one(res_map.get(idx), head(paths), seen, strict)
        if stringp(r):
            return r
        else:
            return xal_dup_merge_all(tail(paths), al_wrap((idx + 1)), res_map, r, strict)

# Check manifest source files for cross-file duplicate public definitions, reusing preloaded src-map and avoiding actor overhead on small manifests.
# !caps: (!fs-ro !try)
def xal_dup_scan_srcs_seq(paths, idx, src_map, seen, strict):
    if (paths is None):
        return None
    else:
        p = head(paths)
        cached = (src_map.get(idx) if al_truthy(src_map) else None)
        src = (cached if al_truthy(cached) else xal_read_input(p))
        if (src is None):
            return ("Cannot read source during duplicate check: " + p)
        else:
            r = xal_dup_merge_one(xal_dup_defs_for_src(src), p, seen, strict)
            if stringp(r):
                return r
            else:
                return xal_dup_scan_srcs_seq(tail(paths), al_wrap((idx + 1)), src_map, r, strict)

# Check manifest source files for cross-file duplicate public definitions, fast-pathing in-memory src-map sequentially.
# !caps: (!fs-ro !actors !try)
def xal_manifest_dup_err_with_srcs(paths, workers, src_map):
    if ((not (src_map is None)) or (workers <= 1) or (paths is None) or (tail(paths) is None)):
        return xal_dup_scan_srcs_seq(paths, 0, src_map, {}, None)
    else:
        return xal_manifest_dup_err_par(paths, workers)

# Check manifest source files for cross-file duplicate public definitions in parallel when workers > 1.
# !caps: (!fs-ro !actors !try)
def xal_manifest_dup_err_par(paths, workers):
    if ((workers <= 1) or (paths is None) or (tail(paths) is None)):
        return xal_dup_scan_files(paths, {}, None)
    else:
        jobs = xal_mk_idx_path_jobs(paths, 0, None)
        nw = xal_min2(workers, xal_list_len(jobs))
        pids = xal_spawn_dup_workers(self(), nw, None)
        rem, pend = xal_dispatch_init(pids, jobs, 0)
        res_map, werr = xal_dup_pool_loop(rem, pend, {}, None)
        if (not (werr is None)):
            return ("Cannot read source during duplicate check: " + werr)
        else:
            return xal_dup_merge_all(paths, 0, res_map, {}, None)

# Check manifest source files for cross-file duplicate public definitions (private helpers are unit-scoped in XAO).
# !caps: !fs-ro
def xal_manifest_dup_err(paths: XalStrList):
    return xal_dup_scan_files(paths, {}, None)

# Read and resolve all source file paths from an Alien manifest file.
# !caps: (!fs-ro !try)
def xal_read_manifest(manifest_path: str):
    text = (None if (xal_stat_quiet(manifest_path) is None) else xal_read_input(manifest_path))
    if (text is None):
        return (None, ("Manifest file not found or unreadable: " + manifest_path))
    else:
        return xal_read_manifest_loop(text, 0, al_len(text), xal_path_dirname(manifest_path), None)

# Construct the 64-byte ELF64 ET_EXEC header for x86-64 (EM_X86_64) or AArch64 (EM_AARCH64).
def xal_pack_ehdr_arch(entry_va: int, is_a64: bool) -> str:
    return bytes_concat(
        [
            bytes_byte(127),
            "ELF",
            bytes_byte(2),
            bytes_byte(1),
            bytes_byte(1),
            bytes_byte(0),
            bytes_u64(0),
            bytes_u32((11993090 if al_truthy(is_a64) else 4063234)),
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

# Construct the default x86-64 64-byte ELF64 executable header.
def xal_pack_ehdr(entry_va: int) -> str:
    return xal_pack_ehdr_arch(entry_va, None)

# Construct a 56-byte PT_LOAD ELF64 program header with explicit alignment (4 KiB x86-64, 64 KiB AArch64).
def xal_pack_phdr_align(flags: int, off: int, vaddr: int, filesz: int, memsz: int, palign: int) -> str:
    return bytes_concat(
        [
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

# Construct a 4 KiB-aligned PT_LOAD ELF64 program header.
def xal_pack_phdr(flags: int, off: int, vaddr: int, filesz: int, memsz: int) -> str:
    return xal_pack_phdr_align(flags, off, vaddr, filesz, memsz, 4096)

# Register packed definitions into the symbol map, preserving wire order and offset diagnostics.
def xal_reg_defs_loop(defs_bin: str, pos: int, n: int, base_va: int, sec_len: int, obj_id: str, kind: str, sym_va: XalIntMap) -> list[Any]:
    if (pos >= n):
        return [sym_va, None]
    elif (al_wrap((pos + 8)) > n):
        raise RuntimeError("Truncated or malformed binary u32")
    else:
        def_off = bytes_u32_at(defs_bin, pos)
        slen = bytes_u32_at(defs_bin, al_wrap((pos + 4)))
        s0 = al_wrap((pos + 8))
        s1 = al_wrap((s0 + slen))
        if ((s1 > n) or (slen > 268435456)):
            raise RuntimeError("Truncated or malformed binary def sym")
        else:
            sym_2 = al_sub(defs_bin, s0, s1)
            if (def_off > sec_len):
                return [
                    None,
                    bytes_concat(["Object ", obj_id, ": ", kind, " ", sym_2, " offset ", str(def_off), " out of range"])
                ]
            else:
                return xal_reg_defs_loop(defs_bin, s1, n, base_va, sec_len, obj_id, kind, map_put(sym_va, sym_2, al_wrap((base_va + def_off))))

# Register a section's packed global definitions into the global symbol-to-VA map.
def xal_reg_defs(defs_bin: str, base_va: int, sec_len: int, meta: list[Any], sym_va: XalIntMap):
    r = xal_reg_defs_loop(defs_bin, 0, al_len(defs_bin), base_va, sec_len, al_at(meta, 0), al_at(meta, 1), sym_va)
    return (al_at(r, 0), al_at(r, 1))

# Index objects as (idx . obj)
def xal_idx_list[A](xs: list[A], idx: int, acc: list[tuple[int, A]]) -> list[tuple[int, A]]:
    if (xs is None):
        return reverse(acc)
    else:
        return xal_idx_list(tail(xs), al_wrap((idx + 1)), cons(cons(idx, head(xs)), acc))

# Detect and validate homogeneous target architecture across input objects
def xal_detect_arch_loop(objs: XalVecList, seen_x64: bool, seen_a64: bool):
    if (objs is None):
        if (al_truthy(seen_x64) and al_truthy(seen_a64)):
            return (None, "Cannot link mixed x86-64 and aarch64 objects")
        else:
            return (seen_a64, None)
    else:
        obj = head(objs)
        a64 = al_vec_get_or(obj, 22, None)
        nx64 = (seen_x64 if al_truthy(seen_x64) else al_bool((not al_truthy(a64))))
        na64 = (seen_a64 if al_truthy(seen_a64) else a64)
        if (al_truthy(nx64) and al_truthy(na64)):
            return (None, "Cannot link mixed x86-64 and aarch64 objects")
        else:
            return xal_detect_arch_loop(tail(objs), nx64, na64)

# Verify all input XaoObjects share one target architecture (x86-64 or aarch64), rejecting mixed links.
def xal_detect_arch(objs: XalVecList):
    return xal_detect_arch_loop(objs, None, None)

# Collect matching `xa_top_<suffix>` symbols present in `sym-va` for each `xa_init_<suffix>` entry in object order.
def xal_collect_top_syms(init_syms, sym_va, acc):
    if (init_syms is None):
        return reverse(acc)
    else:
        isym = head(init_syms)
        n = al_len(isym)
        if ((n >= 8) and al_truthy(string_eq_at(isym, 0, "xa_init_"))):
            tsym = ("xa_top_" + al_sub(isym, 8, n))
            return xal_collect_top_syms(tail(init_syms), sym_va, (cons(tsym, acc) if al_truthy(sym_va.get(tsym)) else acc))
        else:
            return xal_collect_top_syms(tail(init_syms), sym_va, acc)

# Pass 1a: Lay out .text & register global text_defs, recording per-idx text-off
def xal_p1_text(iobjs: list[XalIdxObjPair], cur_off: int, sym_va: XalIntMap, toffs_map: XalIdxIntMap, init_syms_rev: XalStrList, rt_rev: list[XalIdxObjPair], nonrt_rev: list[XalIdxObjPair], is_a64: bool, ven_counts) -> list[Any]:
    if (iobjs is None):
        pad = xal_align_pad(cur_off, 16)
        init_off = al_wrap((cur_off + pad))
        base_init_syms = reverse(init_syms_rev)
        top_syms = xal_collect_top_syms(base_init_syms, sym_va, None)
        init_syms = (base_init_syms if (top_syms is None) else (append(base_init_syms, cons("rt_freeze_const_globals", top_syms)) if al_truthy(sym_va.get("rt_freeze_const_globals")) else append(base_init_syms, top_syms)))
        n_init = xal_list_len(init_syms)
        sym_va2 = map_put(sym_va, "xa_init_program", al_wrap((4194304 + init_off)))
        init_end = (
            al_wrap((init_off + al_wrap((28 + al_wrap((n_init * 4))))))
            if al_truthy(is_a64)
            else al_wrap((init_off + al_wrap((10 + al_wrap((n_init * 5))))))
        )
        n_init_ven = (al_map_get_or(ven_counts, -1, 0) if (al_truthy(is_a64) and al_truthy(ven_counts)) else 0)
        codeend = al_wrap((init_end + al_wrap((n_init_ven * 16))))
        if (al_truthy(is_a64) and (al_wrap((codeend - init_off)) > 134217724)):
            return [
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
        else:
            return [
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
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        obj_id = al_at(obj, 0)
        init_sym = al_at(obj, 1)
        is_rt = al_at(obj, 2)
        tlen = al_len(al_at(obj, 3))
        tdefs = al_at(obj, 7)
        n_ven = (al_map_get_or(ven_counts, idx, 0) if (al_truthy(is_a64) and al_truthy(ven_counts)) else 0)
        vbytes = al_wrap((n_ven * 16))
        if (al_truthy(is_a64) and (not al_num_eq((tlen & 3), 0))):
            return [
                None,
                None,
                0,
                0,
                None,
                None,
                None,
                ("Object " + obj_id + ": malformed AArch64 .text length (not a multiple of 4)"),
                0
            ]
        elif (al_truthy(is_a64) and (al_wrap((tlen + vbytes)) > 134217724)):
            return [
                None,
                None,
                0,
                0,
                None,
                None,
                None,
                ("Object " + obj_id + ": AArch64 .text + veneers exceeds 134217724 bytes"),
                0
            ]
        else:
            pad = xal_align_pad(cur_off, 16)
            obj_off = al_wrap((cur_off + pad))
            sym_va2, err = xal_reg_defs(tdefs, al_wrap((4194304 + obj_off)), tlen, [obj_id, "TEXT_DEF"], sym_va)
            if al_truthy(err):
                return [None, None, 0, 0, None, None, None, err, 0]
            else:
                n_inits = (
                    cons(init_sym, init_syms_rev)
                    if (al_truthy(init_sym) and
                        (not al_equal(init_sym, "")) and
                        (not al_equal(init_sym, "NONE")) and
                        (not al_equal(init_sym, "_start")))
                    else init_syms_rev
                )
                n_rt = (cons(pair, rt_rev) if al_truthy(is_rt) else rt_rev)
                n_nrt = (nonrt_rev if al_truthy(is_rt) else cons(pair, nonrt_rev))
                return xal_p1_text(tail(iobjs), al_wrap((obj_off + al_wrap((tlen + vbytes)))), sym_va2, map_put(toffs_map, idx, obj_off), n_inits, n_rt, n_nrt, is_a64, ven_counts)

# Start Pass 1a .text layout immediately after the 176-byte ELF64 header and two program headers.
def xal_p1_text_start(iobjs: list[XalIdxObjPair], is_a64: bool, ven_counts) -> list[Any]:
    return xal_p1_text(iobjs, 176, {}, {}, None, None, None, is_a64, ven_counts)

# AArch64 per-object x16 veneer island planner (deduplicated by target VA per object)
# Reserve a 16-byte deduplicated x16 branch veneer slot when an AArch64 branch target exceeds threshold distance.
def xal_a64_add_veneer(tva: int, vmap: XalIdxIntMap, vlist_rev: XalIntList, next_voff: int):
    if al_truthy(vmap.get(tva)):
        return (vmap, vlist_rev, next_voff)
    else:
        vva = al_wrap((4194304 + next_voff))
        return (map_put(vmap, tva, vva), cons(tva, vlist_rev), al_wrap((next_voff + 16)))

# Test the inclusive veneer threshold in either direction without taking an absolute value.
def xal_a64_outside_thresh(delta: int, thresh: int) -> bool:
    return (al_bool((delta >= thresh)) or al_bool((delta <= al_wrap((0 - thresh)))))

# Pack the current text addresses for an object's external symbols. Zero means unresolved at layout time.
def xal_a64_text_vas_loop(bin: str, pos: int, n: int, sym_va: XalIntMap, chunks: XalStrList) -> str:
    if (pos >= n):
        return bytes_concat(reverse(chunks))
    else:
        sym_2, next = xal_read_str_at(bin, pos)
        va = sym_va.get(sym_2)
        return xal_a64_text_vas_loop(bin, next, n, sym_va, cons(bytes_u64((va if al_truthy(va) else 0)), chunks))

# Plan out-of-range CALL26/JUMP26 veneer slots using one packed text-address lookup per branch.
def xal_a64_scan_obj_rels(tr: str, pos: int, rlen: int, text_va: int, text_vas: str, thresh: int, vmap: XalIdxIntMap, vlist_rev: XalIntList, next_voff: int):
    if (pos >= rlen):
        return (vmap, vlist_rev, next_voff)
    else:
        raw_off = bytes_u32_at(tr, pos)
        if (raw_off < 1073741824):
            tc = bytes_u32_at(tr, al_wrap((pos + 4)))
            tva = (0 if (tc >= 2684354560) else (al_wrap((text_va + (tc & 536870911))) if (tc >= 2147483648) else (bytes_u64_at(text_vas, al_wrap((tc << 3))) if (tc < (al_len(text_vas) >> 3)) else raise_err("Relocation symbol index out of bounds"))))
            pc = al_wrap((text_va + (raw_off & 536870911)))
            if ((not al_num_eq(tva, 0)) and al_truthy(xal_a64_outside_thresh(al_wrap((tva - pc)), thresh))):
                vm2, vl2, nv2 = xal_a64_add_veneer(tva, vmap, vlist_rev, next_voff)
                return xal_a64_scan_obj_rels(tr, al_wrap((pos + 8)), rlen, text_va, text_vas, thresh, vm2, vl2, nv2)
            else:
                return xal_a64_scan_obj_rels(tr, al_wrap((pos + 8)), rlen, text_va, text_vas, thresh, vmap, vlist_rev, next_voff)
        else:
            return xal_a64_scan_obj_rels(tr, al_wrap((pos + 8)), rlen, text_va, text_vas, thresh, vmap, vlist_rev, next_voff)

# Compute per-object AArch64 veneer tables and slot counts across all linked objects.
def xal_a64_scan_objs(iobjs: list[XalIdxObjPair], toffs_map: XalIdxIntMap, sym_va: XalIntMap, thresh: int, obj_vmaps: dict[int, XalIdxIntMap], obj_vlists: dict[int, XalIntList], ven_counts: XalIdxIntMap):
    if (iobjs is None):
        return (obj_vmaps, obj_vlists, ven_counts)
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        tr = al_at(obj, 11)
        rlen = al_len(tr)
        if al_num_eq(rlen, 0):
            return xal_a64_scan_objs(tail(iobjs), toffs_map, sym_va, thresh, obj_vmaps, obj_vlists, ven_counts)
        else:
            rs = al_at(obj, 13)
            text_vas = xal_a64_text_vas_loop(rs, 0, al_len(rs), sym_va, None)
            obj_off = toffs_map.get(idx)
            ven_start = al_wrap((obj_off + al_len(al_at(obj, 3))))
            vm2, vl_rev, _nv2 = xal_a64_scan_obj_rels(tr, 0, rlen, al_wrap((4194304 + obj_off)), text_vas, thresh, {}, None, ven_start)
            if (vl_rev is None):
                return xal_a64_scan_objs(tail(iobjs), toffs_map, sym_va, thresh, obj_vmaps, obj_vlists, ven_counts)
            else:
                vl = reverse(vl_rev)
                return xal_a64_scan_objs(tail(iobjs), toffs_map, sym_va, thresh, map_put(obj_vmaps, idx, vm2), map_put(obj_vlists, idx, vl), map_put(ven_counts, idx, xal_list_len(vl)))

# Scan synthesized xa_init_program AArch64 BL calls and reserve veneer slots for out-of-range init targets.
def xal_a64_scan_inits(init_syms: XalStrList, cur_off: int, sym_va: XalIntMap, thresh: int, vmap: XalIdxIntMap, vlist_rev: XalIntList, next_voff: int):
    if (init_syms is None):
        return (vmap, vlist_rev, next_voff)
    else:
        tva = sym_va.get(head(init_syms))
        pc = al_wrap((4194304 + cur_off))
        if (al_truthy(tva) and al_truthy(xal_a64_outside_thresh(al_wrap((tva - pc)), thresh))):
            vm2, vl2, nv2 = xal_a64_add_veneer(tva, vmap, vlist_rev, next_voff)
            return xal_a64_scan_inits(tail(init_syms), al_wrap((cur_off + 4)), sym_va, thresh, vm2, vl2, nv2)
        else:
            return xal_a64_scan_inits(tail(init_syms), al_wrap((cur_off + 4)), sym_va, thresh, vmap, vlist_rev, next_voff)

# Plan all per-object and xa_init_program AArch64 veneers for the current .text layout iteration.
def xal_collect_a64_veneers(iobjs: list[XalIdxObjPair], toffs_map: XalIdxIntMap, sym_va: XalIntMap, init_off: int, init_syms: XalStrList, init_end: int, thresh: int) -> list[Any]:
    obj_vmaps, obj_vlists, vc1 = xal_a64_scan_objs(iobjs, toffs_map, sym_va, thresh, {}, {}, {})
    init_vmap, init_vl_rev, codeend = xal_a64_scan_inits(init_syms, al_wrap((init_off + 16)), sym_va, thresh, {}, None, init_end)
    init_vl = reverse(init_vl_rev)
    vc2 = (vc1 if (init_vl is None) else map_put(vc1, -1, xal_list_len(init_vl)))
    return [obj_vmaps, obj_vlists, init_vmap, init_vl, codeend, vc2]

# Check whether two fixnum-keyed maps hold equal values for every listed key.
def xal_map_fx_keys_eq(ks: XalIntList, m1: XalIdxIntMap, m2: XalIdxIntMap) -> bool:
    if (ks is None):
        return True
    else:
        k = head(ks)
        if al_equal(m1.get(k), m2.get(k)):
            return xal_map_fx_keys_eq(tail(ks), m1, m2)
        else:
            return None

# Test structural equality of two per-object veneer-count maps for fixed-point convergence.
def xal_map_fx_eq(m1: XalIdxIntMap, m2: XalIdxIntMap) -> bool:
    return (xal_map_fx_keys_eq(map_keys(m1), m1, m2) if al_num_eq(al_len(m1), al_len(m2)) else None)

# Iterate AArch64 .text layout and veneer planning (up to 64 rounds) until veneer counts reach a fixed point.
def xal_p1_layout_a64_loop(iobjs: list[XalIdxObjPair], thresh: int, ven_counts: XalIdxIntMap, iter: int) -> list[Any]:
    if (iter >= 64):
        return [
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
    else:
        r = xal_p1_text_start(iobjs, True, ven_counts)
        err1 = al_at(r, 7)
        if al_truthy(err1):
            return [None, None, 0, 0, None, None, None, None, None, None, None, 0, err1]
        else:
            toffs_map = al_at(r, 0)
            init_syms = al_at(r, 1)
            init_off = al_at(r, 2)
            init_end = al_at(r, 3)
            sym_va1 = al_at(r, 4)
            rt_iobjs = al_at(r, 5)
            nonrt_iobjs = al_at(r, 6)
            codeend0 = al_at(r, 8)
            vres = xal_collect_a64_veneers(iobjs, toffs_map, sym_va1, init_off, init_syms, init_end, thresh)
            new_vc = al_at(vres, 5)
            if al_truthy(xal_map_fx_eq(ven_counts, new_vc)):
                return [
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
            else:
                return xal_p1_layout_a64_loop(iobjs, thresh, new_vc, al_wrap((iter + 1)))

# Execute Pass 1a .text layout, running iterative veneer convergence on AArch64 or a single pass on x86-64.
def xal_p1_layout_text(iobjs: list[XalIdxObjPair], is_a64: bool, veneer_thresh: int) -> list[Any]:
    if al_truthy(is_a64):
        return xal_p1_layout_a64_loop(iobjs, veneer_thresh, {}, 0)
    else:
        r = xal_p1_text_start(iobjs, None, None)
        return [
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

# Pass 1b: Lay out cdata sections (registers ONLY non-xclo cdata defs; xclo defs resolve lazily!)
def xal_p1_cdata_loop(iobjs: list[XalIdxObjPair], cur_dlen: int, datavaddr: int, sym_va: XalIntMap, cva_map: XalIdxIntMap) -> list[Any]:
    if (iobjs is None):
        return [cur_dlen, sym_va, cva_map, None]
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        obj_id = al_at(obj, 0)
        clen = al_len(al_at(obj, 6))
        cdefs = al_at(obj, 10)
        crels = al_at(obj, 12)
        xdefs = al_at(obj, 15)
        if (al_num_eq(clen, 0) and
            al_num_eq(al_len(cdefs), 0) and
            al_num_eq(al_len(xdefs), 0) and
            al_num_eq(al_len(crels), 0)):
            return xal_p1_cdata_loop(tail(iobjs), cur_dlen, datavaddr, sym_va, map_put(cva_map, idx, 0))
        else:
            base = al_wrap((cur_dlen + xal_align_pad(cur_dlen, 8)))
            cva = al_wrap((datavaddr + base))
            sym_va2, err = xal_reg_defs(cdefs, cva, clen, [obj_id, "CDATA_DEF"], sym_va)
            if al_truthy(err):
                return [0, None, None, err]
            else:
                return xal_p1_cdata_loop(tail(iobjs), al_wrap((base + clen)), datavaddr, sym_va2, map_put(cva_map, idx, cva))

# Lay out a group of objects' .cdata sections (8-byte aligned) and register non-xclo global symbols.
def xal_p1_cdata(iobjs: list[XalIdxObjPair], cur_dlen: int, datavaddr: int, sym_va: XalIntMap, cva_map: XalIdxIntMap):
    r = xal_p1_cdata_loop(iobjs, cur_dlen, datavaddr, sym_va, cva_map)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Pass 1c: Lay out GDATA or MDATA sections, recording base VA per idx
def xal_p1_gmdata_loop(iobjs: list[XalIdxObjPair], byte_slot: int, def_slot: int, kind: str, cur_dlen: int, datavaddr: int, sym_va: XalIntMap, va_map: XalIdxIntMap) -> list[Any]:
    if (iobjs is None):
        return [cur_dlen, sym_va, va_map, None]
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        obj_id = al_at(obj, 0)
        slen = al_len(al_at(obj, byte_slot))
        defs = al_at(obj, def_slot)
        if (al_num_eq(slen, 0) and al_num_eq(al_len(defs), 0)):
            return xal_p1_gmdata_loop(tail(iobjs), byte_slot, def_slot, kind, cur_dlen, datavaddr, sym_va, map_put(va_map, idx, 0))
        else:
            base = al_wrap((cur_dlen + xal_align_pad(cur_dlen, 8)))
            bva = al_wrap((datavaddr + base))
            sym_va2, err = xal_reg_defs(defs, bva, slen, [obj_id, kind], sym_va)
            if al_truthy(err):
                return [0, None, None, err]
            else:
                return xal_p1_gmdata_loop(tail(iobjs), byte_slot, def_slot, kind, al_wrap((base + slen)), datavaddr, sym_va2, map_put(va_map, idx, bva))

# Lay out contiguous .gdata or .mdata sections across all objects and register their global symbol VAs.
def xal_p1_gmdata_start(iobjs: list[XalIdxObjPair], spec: list[Any], cur_dlen: int, datavaddr: int, sym_va: XalIntMap):
    r = xal_p1_gmdata_loop(iobjs, al_at(spec, 0), al_at(spec, 1), al_at(spec, 2), cur_dlen, datavaddr, sym_va, {})
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Pass 1d: Single-pass direct exports collector (ZERO exp-map HAMT & ZERO sym-va lookups on local exports!)
# Decode an EXPORT closure/cstring field into a resolved .cdata VA (requiring at least need bytes) or an external symbol string.
def xal_read_exp_va_or_sym(bin: str, pos: int, cdata_va: int, cdata_len: int, need: int):
    off = xal_read_u32_at(bin, pos)
    if al_num_eq(off, 4294967295):
        return xal_read_str_at(bin, al_wrap((pos + 4)))
    elif ((off < 0) or (al_wrap((off + need)) > cdata_len)):
        raise RuntimeError("export cdata offset out of range")
    else:
        return (al_wrap((cdata_va + off)), al_wrap((pos + 4)))

# Scan one object's packed EXPORT table, emitting fast-path 24-byte entries unless duplicates or external refs appear.
def xal_collect_exps_obj(bin: str, pos: int, n: int, cinfo: XalIntPair, seen: XalStrSet, dups: XalVecMap, has_ext: bool, n_exps: int, chunks: XalStrList) -> list[Any]:
    if (pos >= n):
        return [seen, dups, has_ext, n_exps, chunks]
    else:
        cdata_va = head(cinfo)
        cdata_len = tail(cinfo)
        fn, p1 = xal_read_str_at(bin, pos)
        clo_v, p2 = xal_read_exp_va_or_sym(bin, p1, cdata_va, cdata_len, 16)
        cstr_v, p3 = xal_read_exp_va_or_sym(bin, p2, cdata_va, cdata_len, 8)
        ar = xal_u32_to_i32(xal_read_u32_at(bin, p3))
        np = al_wrap((p3 + 4))
        ext_now = (has_ext if al_truthy(has_ext) else (stringp(clo_v) or stringp(cstr_v)))
        if al_truthy(seen.get(fn)):
            return xal_collect_exps_obj(bin, np, n, cinfo, seen, map_put(dups, fn, [clo_v, cstr_v, ar]), ext_now, n_exps, None)
        else:
            nseen = map_put(seen, fn, True)
            nch = (
                None
                if (al_truthy(ext_now) or (al_len(dups) > 0))
                else cons(bytes_u64(ar), cons(bytes_u64(clo_v), cons(bytes_u64(cstr_v), chunks)))
            )
            return xal_collect_exps_obj(bin, np, n, cinfo, nseen, dups, ext_now, al_wrap((n_exps + 1)), nch)

# Build the 24-byte public xa_exports_table terminator (carrying BTBL magic 1112817986 when BTBL follows).
def xal_exports_term_bytes(has_btbl: bool) -> str:
    if al_truthy(has_btbl):
        return bytes_concat([bytes_u64(0), bytes_u64(1112817986), bytes_u64(0)])
    else:
        return xal_zeros(24)

# Collect all objects' exports in a single pass, producing finished xa_exports_table bytes on the fast path.
def xal_collect_exps_all(iobjs: list[XalIdxObjPair], cva_map: XalIdxIntMap, has_btbl: bool, seen: XalStrSet, dups: XalVecMap, has_ext: bool, n_exps: int, chunks: XalStrList) -> list[Any]:
    if (iobjs is None):
        fast_bytes = (
            None
            if (al_truthy(has_ext) or (al_len(dups) > 0))
            else bytes_concat(reverse(cons(xal_exports_term_bytes(has_btbl), chunks)))
        )
        return [n_exps, dups, has_ext, fast_bytes]
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        ebin = al_at(obj, 14)
        elen = al_len(ebin)
        if al_num_eq(elen, 0):
            return xal_collect_exps_all(tail(iobjs), cva_map, has_btbl, seen, dups, has_ext, n_exps, chunks)
        else:
            r = xal_collect_exps_obj(ebin, 0, elen, cons(cva_map.get(idx), al_len(al_at(obj, 6))), seen, dups, has_ext, n_exps, chunks)
            return xal_collect_exps_all(tail(iobjs), cva_map, has_btbl, al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))

# Run the fast single-pass export collector and report duplicate/external flags for slow-path fallback.
def xal_collect_exps_fast(iobjs: list[XalIdxObjPair], cva_map: XalIdxIntMap, has_btbl: bool):
    r = xal_collect_exps_all(iobjs, cva_map, has_btbl, {}, {}, None, 0, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Decode a BTBL closure/cstring field into a resolved .cdata VA (requiring at least need bytes) or an external symbol string.
def xal_read_btbl_va_or_sym(bin: str, pos: int, cdata_va: int, cdata_len: int, need: int):
    off = xal_read_u32_at(bin, pos)
    if al_num_eq(off, 4294967295):
        return xal_read_str_at(bin, al_wrap((pos + 4)))
    elif ((off < 0) or (al_wrap((off + need)) > cdata_len)):
        raise RuntimeError("btbl cdata offset out of range")
    else:
        return (al_wrap((cdata_va + off)), al_wrap((pos + 4)))

# Compute the non-user code barrier VA for one object (covering runtime, init/top/hooks, and veneers), or nil if none.
def xal_obj_barrier_va(obj: list[Any], idx: int, toffs_map: XalIdxIntMap, is_a64: bool, obj_vlists):
    tlen = al_len(al_at(obj, 3))
    vlist = (obj_vlists.get(idx) if (al_truthy(is_a64) and al_truthy(obj_vlists)) else None)
    vbytes = (0 if (vlist is None) else al_wrap((xal_list_len(vlist) * 16)))
    tot_tlen = al_wrap((tlen + vbytes))
    ute = (al_at(obj, 24) if (al_len(obj) > 24) else None)
    eff_ute = (ute if (not (ute is None)) else (0 if al_truthy(al_at(obj, 2)) else (tlen if (vbytes > 0) else None)))
    if ((not (eff_ute is None)) and (eff_ute < tot_tlen)):
        return al_wrap((4194304 + al_wrap((toffs_map.get(idx) + eff_ute))))
    else:
        return None

# Emit fixed-width local BTBL rows directly and fall back to the symbolic decoder for external fields.
def xal_collect_btbl_bin(bin: str, pos: int, n: int, cinfo: XalIntPair, has_ext: bool, n_bt: int, chunks: XalStrList, zero: str) -> list[Any]:
    if (pos >= n):
        return [has_ext, n_bt, chunks]
    elif (al_wrap((pos + 8)) > n):
        raise RuntimeError("Truncated or malformed binary u32")
    else:
        clo = bytes_u32_at(bin, pos)
        name = bytes_u32_at(bin, al_wrap((pos + 4)))
        cva = head(cinfo)
        clen = tail(cinfo)
        if ((not al_num_eq(clo, 4294967295)) and (not al_num_eq(name, 4294967295))):
            if ((al_wrap((clo + 16)) > clen) or (name >= clen)):
                raise RuntimeError("btbl cdata offset out of range")
            else:
                nch = (
                    None
                    if al_truthy(has_ext)
                    else cons(zero, cons(bytes_u64(al_wrap((cva + clo))), cons(bytes_u64(al_wrap((cva + name))), chunks)))
                )
                return xal_collect_btbl_bin(bin, al_wrap((pos + 8)), n, cinfo, has_ext, al_wrap((n_bt + 1)), nch, zero)
        else:
            _clo, p1 = xal_read_btbl_va_or_sym(bin, pos, cva, clen, 16)
            _name, p2 = xal_read_btbl_va_or_sym(bin, p1, cva, clen, 1)
            return xal_collect_btbl_bin(bin, p2, n, cinfo, True, al_wrap((n_bt + 1)), None, zero)

# Scan a legacy non-runtime object's EXPORT table as fallback BTBL entries when the object carries no BTBL section.
def xal_collect_btbl_exp_fallback(bin: str, pos: int, n: int, cinfo: XalIntPair, has_ext: bool, n_bt: int, chunks: XalStrList) -> list[Any]:
    if (pos >= n):
        return [has_ext, n_bt, chunks]
    else:
        cdata_va = head(cinfo)
        cdata_len = tail(cinfo)
        _fn, p1 = xal_read_str_at(bin, pos)
        clo_v, p2 = xal_read_btbl_va_or_sym(bin, p1, cdata_va, cdata_len, 16)
        cstr_v, p3 = xal_read_btbl_va_or_sym(bin, p2, cdata_va, cdata_len, 1)
        _chk = xal_check_range(bin, p3, 4, "btbl fallback arity")
        ext_now = (has_ext if al_truthy(has_ext) else (stringp(clo_v) or stringp(cstr_v)))
        nch = (
            None
            if al_truthy(ext_now)
            else cons(bytes_u64(0), cons(bytes_u64(clo_v), cons(bytes_u64(cstr_v), chunks)))
        )
        return xal_collect_btbl_exp_fallback(bin, al_wrap((p3 + 4)), n, cinfo, ext_now, al_wrap((n_bt + 1)), nch)

# Collect all objects' BTBL entries and non-user code barriers in a single pass, building finished BTBL bytes on the fast path.
def xal_collect_btbl_all(iobjs: list[XalIdxObjPair], cva_map: XalIdxIntMap, toffs_map: XalIdxIntMap, is_a64: bool, obj_vlists, has_ext: bool, n_bt: int, chunks: XalStrList) -> list[Any]:
    if (iobjs is None):
        fast_bytes = ("" if al_num_eq(n_bt, 0) else (None if al_truthy(has_ext) else bytes_concat(reverse(cons(xal_zeros(24), chunks)))))
        return [n_bt, has_ext, fast_bytes]
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        cinfo = cons(cva_map.get(idx), al_len(al_at(obj, 6)))
        btbin = (al_at(obj, 23) if (al_len(obj) > 23) else "")
        btlen = al_len(btbin)
        ebin = al_at(obj, 14)
        elen = al_len(ebin)
        r = (xal_collect_btbl_bin(btbin, 0, btlen, cinfo, has_ext, n_bt, chunks, bytes_u64(0)) if (btlen > 0) else (xal_collect_btbl_exp_fallback(ebin, 0, elen, cinfo, has_ext, n_bt, chunks) if ((not al_truthy(al_at(obj, 2))) and (elen > 0)) else [has_ext, n_bt, chunks]))
        ext1 = al_at(r, 0)
        n1 = al_at(r, 1)
        ch1 = al_at(r, 2)
        bar_va = xal_obj_barrier_va(obj, idx, toffs_map, is_a64, obj_vlists)
        n2 = (al_wrap((n1 + 1)) if al_truthy(bar_va) else n1)
        ch2 = (
            ch1
            if ((bar_va is None) or al_truthy(ext1))
            else cons(bytes_u64(bar_va), cons(bytes_u64(0), cons(bytes_u64(1), ch1)))
        )
        return xal_collect_btbl_all(tail(iobjs), cva_map, toffs_map, is_a64, obj_vlists, ext1, n2, ch2)

# Run the fast single-pass BTBL collector across all objects, returning entry count, external-ref flag, and optional finished bytes.
def xal_collect_btbl_fast(iobjs: list[XalIdxObjPair], cva_map: XalIdxIntMap, toffs_map: XalIdxIntMap, is_a64: bool, obj_vlists):
    r = xal_collect_btbl_all(iobjs, cva_map, toffs_map, is_a64, obj_vlists, None, 0, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2))

# Pass 2a: Resolve external rel-syms-bin -> flat u64 VA string, with lazy xclo:* fallback!
# Resolve one object's interned external symbols into a packed u64 VA table, recording any missing symbols.
def xal_resolve_obj_syms_loop(bin: str, pos: int, n: int, sym_va: XalIntMap, miss_map: XalStrSet, miss_rev: XalStrList, vas_rev: XalStrList, had_miss: bool) -> list[Any]:
    if (pos >= n):
        return [("" if (vas_rev is None) else bytes_concat(reverse(vas_rev))), miss_map, miss_rev, had_miss]
    else:
        sym_2, npos = xal_read_str_at(bin, pos)
        va = sym_va.get(sym_2)
        if al_truthy(va):
            return xal_resolve_obj_syms_loop(bin, npos, n, sym_va, miss_map, miss_rev, cons(bytes_u64(va), vas_rev), had_miss)
        elif al_truthy(miss_map.get(sym_2)):
            return xal_resolve_obj_syms_loop(bin, npos, n, sym_va, miss_map, miss_rev, cons(bytes_u64(0), vas_rev), True)
        else:
            return xal_resolve_obj_syms_loop(bin, npos, n, sym_va, map_put(miss_map, sym_2, True), cons(sym_2, miss_rev), cons(bytes_u64(0), vas_rev), True)

# Resolve an object's rel-syms binary against global sym-va and accumulate unresolved symbol names.
def xal_resolve_obj(rbin: str, sym_va: XalIntMap, miss_map: XalStrSet, miss_rev: XalStrList):
    r = xal_resolve_obj_syms_loop(rbin, 0, al_len(rbin), sym_va, miss_map, miss_rev, None, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Resolve external symbol VA tables for all objects, tracking which objects had unresolved symbols.
def xal_resolve_all_objs_loop(iobjs: list[XalIdxObjPair], sym_va: XalIntMap, miss_map: XalStrSet, miss_rev: XalStrList, vas_map: XalIdxStrMap, miss_iobjs: list[XalIdxObjPair]) -> list[Any]:
    if (iobjs is None):
        return [vas_map, miss_map, miss_rev, reverse(miss_iobjs)]
    else:
        pair = head(iobjs)
        idx = head(pair)
        rbin = al_at(tail(pair), 13)
        if al_num_eq(al_len(rbin), 0):
            return xal_resolve_all_objs_loop(tail(iobjs), sym_va, miss_map, miss_rev, map_put(vas_map, idx, ""), miss_iobjs)
        else:
            vbin, mm2, mr2, hmiss = xal_resolve_obj(rbin, sym_va, miss_map, miss_rev)
            return xal_resolve_all_objs_loop(tail(iobjs), sym_va, mm2, mr2, map_put(vas_map, idx, vbin), (cons(pair, miss_iobjs) if al_truthy(hmiss) else miss_iobjs))

# Run Pass 2a symbol resolution across all objects to produce per-object VA tables and missing-symbol lists.
def xal_resolve_all_objs(iobjs: list[XalIdxObjPair], sym_va: XalIntMap):
    r = xal_resolve_all_objs_loop(iobjs, sym_va, {}, None, {}, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Check whether any unresolved symbol starts with 'xclo:', triggering lazy closure symbol registration.
def xal_has_xclo_sym(syms: XalStrList) -> bool:
    if (syms is None):
        return None
    else:
        s = head(syms)
        if ((al_len(s) >= 5) and al_truthy(string_eq_at(s, 0, "xclo:"))):
            return True
        else:
            return xal_has_xclo_sym(tail(syms))

# Scan xclo-defs-bin in forward object order (last-defun-wins), inserting ONLY syms needed in need-map!
def xal_scan_xclo_defs_loop(xbin: str, pos: int, n: int, cva: int, cdata_len: int, need_map: XalStrSet, sym_va: XalIntMap) -> XalIntMap:
    if (pos >= n):
        return sym_va
    else:
        off = xal_read_u32_at(xbin, pos)
        slen = xal_read_u32_at(xbin, al_wrap((pos + 4)))
        s0 = al_wrap((pos + 8))
        sym_2 = xal_read_slice_at(xbin, s0, slen, "xclo def sym")
        s1 = al_wrap((s0 + slen))
        if ((off < 0) or (al_wrap((off + 16)) > cdata_len)):
            raise RuntimeError("xclo def offset out of range")
        elif al_truthy(need_map.get(sym_2)):
            return xal_scan_xclo_defs_loop(xbin, s1, n, cva, cdata_len, need_map, map_put(sym_va, sym_2, al_wrap((cva + off))))
        else:
            return xal_scan_xclo_defs_loop(xbin, s1, n, cva, cdata_len, need_map, sym_va)

# Lazily register only the deferred xclo:* closure VAs actually referenced by relocations or exports.
def xal_resolve_lazy_xclo(iobjs: list[XalIdxObjPair], cva_map: XalIdxIntMap, need_map: XalStrSet, sym_va: XalIntMap) -> XalIntMap:
    if (iobjs is None):
        return sym_va
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        xbin = al_at(obj, 15)
        xlen = al_len(xbin)
        if al_num_eq(xlen, 0):
            return xal_resolve_lazy_xclo(tail(iobjs), cva_map, need_map, sym_va)
        else:
            return xal_resolve_lazy_xclo(tail(iobjs), cva_map, need_map, xal_scan_xclo_defs_loop(xbin, 0, xlen, cva_map.get(idx), al_len(al_at(obj, 6)), need_map, sym_va))

# Re-resolve only objects that previously missed symbols after lazy xclo:* registration populates sym-va.
def xal_reresolve_missed_objs(miss_iobjs: list[XalIdxObjPair], sym_va: XalIntMap, vas_map: XalIdxStrMap, mm: XalStrSet, mr: XalStrList):
    if (miss_iobjs is None):
        return (vas_map, mm, mr)
    else:
        pair = head(miss_iobjs)
        idx = head(pair)
        rbin = al_at(tail(pair), 13)
        vbin, mm2, mr2, _hm = xal_resolve_obj(rbin, sym_va, mm, mr)
        return xal_reresolve_missed_objs(tail(miss_iobjs), sym_va, map_put(vas_map, idx, vbin), mm2, mr2)

# Verify every symbol in a list (such as init_syms) is defined in sym-va, recording any missing entries.
def xal_check_sym_list(syms: XalStrList, sym_va: XalIntMap, miss_map: XalStrSet, miss_rev: XalStrList):
    if (syms is None):
        return (miss_map, miss_rev)
    else:
        s = head(syms)
        if (al_truthy(sym_va.get(s)) or al_truthy(miss_map.get(s))):
            return xal_check_sym_list(tail(syms), sym_va, miss_map, miss_rev)
        else:
            return xal_check_sym_list(tail(syms), sym_va, map_put(miss_map, s, True), cons(s, miss_rev))

# Collect any external string symbols referenced by exports (only called when has-ext=t)
def xal_collect_ext_exp_obj(bin: str, pos: int, n: int, cinfo: XalIntPair, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList) -> list[Any]:
    if (pos >= n):
        return [mm, mr]
    else:
        cdata_va = head(cinfo)
        cdata_len = tail(cinfo)
        _fn, p1 = xal_read_str_at(bin, pos)
        clo_v, p2 = xal_read_exp_va_or_sym(bin, p1, cdata_va, cdata_len, 16)
        cstr_v, p3 = xal_read_exp_va_or_sym(bin, p2, cdata_va, cdata_len, 8)
        _chk = xal_check_range(bin, p3, 4, "export arity")
        mm1 = (
            map_put(mm, clo_v, True)
            if (stringp(clo_v) and (not al_truthy(sym_va.get(clo_v))) and (not al_truthy(mm.get(clo_v))))
            else mm
        )
        mr1 = (
            cons(clo_v, mr)
            if (stringp(clo_v) and (not al_truthy(sym_va.get(clo_v))) and (not al_truthy(mm.get(clo_v))))
            else mr
        )
        mm2 = (
            map_put(mm1, cstr_v, True)
            if (stringp(cstr_v) and (not al_truthy(sym_va.get(cstr_v))) and (not al_truthy(mm1.get(cstr_v))))
            else mm1
        )
        mr2 = (
            cons(cstr_v, mr1)
            if (stringp(cstr_v) and (not al_truthy(sym_va.get(cstr_v))) and (not al_truthy(mm1.get(cstr_v))))
            else mr1
        )
        return xal_collect_ext_exp_obj(bin, al_wrap((p3 + 4)), n, cinfo, sym_va, mm2, mr2)

# Collect unresolved external closure/cstring symbols referenced by EXPORT tables across all objects.
def xal_collect_ext_exp_all(iobjs: list[XalIdxObjPair], cva_map: XalIdxIntMap, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList):
    if (iobjs is None):
        return (mm, mr)
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        ebin = al_at(obj, 14)
        elen = al_len(ebin)
        if al_num_eq(elen, 0):
            return xal_collect_ext_exp_all(tail(iobjs), cva_map, sym_va, mm, mr)
        else:
            r = xal_collect_ext_exp_obj(ebin, 0, elen, cons(cva_map.get(idx), al_len(al_at(obj, 6))), sym_va, mm, mr)
            return xal_collect_ext_exp_all(tail(iobjs), cva_map, sym_va, al_at(r, 0), al_at(r, 1))

# Slow-path export table builder (only used when duplicate exports OR external export syms exist!)
# Preserves EXACT first-seen insertion order with last-defun-wins via tiny dups & dup-done maps!
def xal_build_exps_slow_obj(bin: str, pos: int, n: int, cinfo: XalIntPair, dups: XalVecMap, dup_done: XalStrSet, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList, chunks: XalStrList) -> list[Any]:
    if (pos >= n):
        return [dup_done, mm, mr, chunks]
    else:
        cdata_va = head(cinfo)
        cdata_len = tail(cinfo)
        fn, p1 = xal_read_str_at(bin, pos)
        clo_v, p2 = xal_read_exp_va_or_sym(bin, p1, cdata_va, cdata_len, 16)
        cstr_v, p3 = xal_read_exp_va_or_sym(bin, p2, cdata_va, cdata_len, 8)
        ar = xal_u32_to_i32(xal_read_u32_at(bin, p3))
        np = al_wrap((p3 + 4))
        drec = dups.get(fn)
        if (al_truthy(drec) and al_truthy(dup_done.get(fn))):
            return xal_build_exps_slow_obj(bin, np, n, cinfo, dups, dup_done, sym_va, mm, mr, chunks)
        else:
            ndone = (map_put(dup_done, fn, True) if al_truthy(drec) else dup_done)
            cv = (al_at(drec, 0) if al_truthy(drec) else clo_v)
            sv = (al_at(drec, 1) if al_truthy(drec) else cstr_v)
            av = (al_at(drec, 2) if al_truthy(drec) else ar)
            clo_va = (sym_va.get(cv) if stringp(cv) else cv)
            cstr_va = (sym_va.get(sv) if stringp(sv) else sv)
            if (al_truthy(clo_va) and al_truthy(cstr_va)):
                return xal_build_exps_slow_obj(bin, np, n, cinfo, dups, ndone, sym_va, mm, mr, (
                    chunks
                    if al_truthy(mr)
                    else cons(bytes_u64(av), cons(bytes_u64(clo_va), cons(bytes_u64(cstr_va), chunks)))
                ))
            else:
                mm1 = (mm if (al_truthy(cstr_va) or al_truthy(mm.get(sv))) else map_put(mm, sv, True))
                mr1 = (mr if (al_truthy(cstr_va) or al_truthy(mm.get(sv))) else cons(sv, mr))
                mm2 = (mm1 if (al_truthy(clo_va) or al_truthy(mm1.get(cv))) else map_put(mm1, cv, True))
                mr2 = (mr1 if (al_truthy(clo_va) or al_truthy(mm1.get(cv))) else cons(cv, mr1))
                return xal_build_exps_slow_obj(bin, np, n, cinfo, dups, ndone, sym_va, mm2, mr2, chunks)

# Build the null-terminated xa_exports_table on the slow path when duplicate exports or external refs exist.
def xal_build_exps_slow_all(iobjs: list[XalIdxObjPair], cva_map: XalIdxIntMap, has_btbl: bool, dups: XalVecMap, dup_done: XalStrSet, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList, chunks: XalStrList) -> list[Any]:
    if (iobjs is None):
        return [
            ("" if al_truthy(mr) else bytes_concat(reverse(cons(xal_exports_term_bytes(has_btbl), chunks)))),
            mm,
            mr
        ]
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        ebin = al_at(obj, 14)
        elen = al_len(ebin)
        if al_num_eq(elen, 0):
            return xal_build_exps_slow_all(tail(iobjs), cva_map, has_btbl, dups, dup_done, sym_va, mm, mr, chunks)
        else:
            r = xal_build_exps_slow_obj(ebin, 0, elen, cons(cva_map.get(idx), al_len(al_at(obj, 6))), dups, dup_done, sym_va, mm, mr, chunks)
            return xal_build_exps_slow_all(tail(iobjs), cva_map, has_btbl, dups, al_at(r, 0), sym_va, al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Entrypoint for slow-path xa_exports_table construction preserving first-seen order with last-definition-wins.
def xal_build_exps_slow(iobjs: list[XalIdxObjPair], cfg: list[Any], sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList):
    r = xal_build_exps_slow_all(iobjs, al_at(cfg, 0), al_at(cfg, 2), al_at(cfg, 1), {}, sym_va, mm, mr, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2))

# Collect unresolved external closure/cstring symbols from one object's packed BTBL section.
def xal_collect_ext_btbl_bin(bin: str, pos: int, n: int, cinfo: XalIntPair, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList) -> list[Any]:
    if (pos >= n):
        return [mm, mr]
    else:
        cdata_va = head(cinfo)
        cdata_len = tail(cinfo)
        clo_v, p1 = xal_read_btbl_va_or_sym(bin, pos, cdata_va, cdata_len, 16)
        cstr_v, p2 = xal_read_btbl_va_or_sym(bin, p1, cdata_va, cdata_len, 1)
        mm1 = (
            map_put(mm, clo_v, True)
            if (stringp(clo_v) and (not al_truthy(sym_va.get(clo_v))) and (not al_truthy(mm.get(clo_v))))
            else mm
        )
        mr1 = (
            cons(clo_v, mr)
            if (stringp(clo_v) and (not al_truthy(sym_va.get(clo_v))) and (not al_truthy(mm.get(clo_v))))
            else mr
        )
        mm2 = (
            map_put(mm1, cstr_v, True)
            if (stringp(cstr_v) and (not al_truthy(sym_va.get(cstr_v))) and (not al_truthy(mm1.get(cstr_v))))
            else mm1
        )
        mr2 = (
            cons(cstr_v, mr1)
            if (stringp(cstr_v) and (not al_truthy(sym_va.get(cstr_v))) and (not al_truthy(mm1.get(cstr_v))))
            else mr1
        )
        return xal_collect_ext_btbl_bin(bin, p2, n, cinfo, sym_va, mm2, mr2)

# Collect unresolved external closure/cstring symbols referenced by BTBL entries across all objects.
def xal_collect_ext_btbl_all(iobjs: list[XalIdxObjPair], cva_map: XalIdxIntMap, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList):
    if (iobjs is None):
        return (mm, mr)
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        cinfo = cons(cva_map.get(idx), al_len(al_at(obj, 6)))
        btbin = (al_at(obj, 23) if (al_len(obj) > 23) else "")
        btlen = al_len(btbin)
        ebin = al_at(obj, 14)
        elen = al_len(ebin)
        if (btlen > 0):
            r = xal_collect_ext_btbl_bin(btbin, 0, btlen, cinfo, sym_va, mm, mr)
            return xal_collect_ext_btbl_all(tail(iobjs), cva_map, sym_va, al_at(r, 0), al_at(r, 1))
        elif ((not al_truthy(al_at(obj, 2))) and (elen > 0)):
            r = xal_collect_ext_exp_obj(ebin, 0, elen, cinfo, sym_va, mm, mr)
            return xal_collect_ext_btbl_all(tail(iobjs), cva_map, sym_va, al_at(r, 0), al_at(r, 1))
        else:
            return xal_collect_ext_btbl_all(tail(iobjs), cva_map, sym_va, mm, mr)

# Resolve and emit one object's packed BTBL records on the slow path (when external symbol refs exist).
def xal_build_btbl_slow_bin(bin: str, pos: int, n: int, cinfo: XalIntPair, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList, chunks: XalStrList) -> list[Any]:
    if (pos >= n):
        return [mm, mr, chunks]
    else:
        cdata_va = head(cinfo)
        cdata_len = tail(cinfo)
        clo_v, p1 = xal_read_btbl_va_or_sym(bin, pos, cdata_va, cdata_len, 16)
        cstr_v, p2 = xal_read_btbl_va_or_sym(bin, p1, cdata_va, cdata_len, 1)
        clo_va = (sym_va.get(clo_v) if stringp(clo_v) else clo_v)
        cstr_va = (sym_va.get(cstr_v) if stringp(cstr_v) else cstr_v)
        if (al_truthy(clo_va) and al_truthy(cstr_va)):
            return xal_build_btbl_slow_bin(bin, p2, n, cinfo, sym_va, mm, mr, (
                chunks
                if al_truthy(mr)
                else cons(bytes_u64(0), cons(bytes_u64(clo_va), cons(bytes_u64(cstr_va), chunks)))
            ))
        else:
            mm1 = (mm if (al_truthy(cstr_va) or al_truthy(mm.get(cstr_v))) else map_put(mm, cstr_v, True))
            mr1 = (mr if (al_truthy(cstr_va) or al_truthy(mm.get(cstr_v))) else cons(cstr_v, mr))
            mm2 = (mm1 if (al_truthy(clo_va) or al_truthy(mm1.get(clo_v))) else map_put(mm1, clo_v, True))
            mr2 = (mr1 if (al_truthy(clo_va) or al_truthy(mm1.get(clo_v))) else cons(clo_v, mr1))
            return xal_build_btbl_slow_bin(bin, p2, n, cinfo, sym_va, mm2, mr2, chunks)

# Resolve and emit a legacy non-runtime object's EXPORT records as BTBL entries on the slow path.
def xal_build_btbl_slow_exp(bin: str, pos: int, n: int, cinfo: XalIntPair, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList, chunks: XalStrList) -> list[Any]:
    if (pos >= n):
        return [mm, mr, chunks]
    else:
        cdata_va = head(cinfo)
        cdata_len = tail(cinfo)
        _fn, p1 = xal_read_str_at(bin, pos)
        clo_v, p2 = xal_read_btbl_va_or_sym(bin, p1, cdata_va, cdata_len, 16)
        cstr_v, p3 = xal_read_btbl_va_or_sym(bin, p2, cdata_va, cdata_len, 1)
        _chk = xal_check_range(bin, p3, 4, "btbl slow fallback arity")
        np = al_wrap((p3 + 4))
        clo_va = (sym_va.get(clo_v) if stringp(clo_v) else clo_v)
        cstr_va = (sym_va.get(cstr_v) if stringp(cstr_v) else cstr_v)
        if (al_truthy(clo_va) and al_truthy(cstr_va)):
            return xal_build_btbl_slow_exp(bin, np, n, cinfo, sym_va, mm, mr, (
                chunks
                if al_truthy(mr)
                else cons(bytes_u64(0), cons(bytes_u64(clo_va), cons(bytes_u64(cstr_va), chunks)))
            ))
        else:
            mm1 = (mm if (al_truthy(cstr_va) or al_truthy(mm.get(cstr_v))) else map_put(mm, cstr_v, True))
            mr1 = (mr if (al_truthy(cstr_va) or al_truthy(mm.get(cstr_v))) else cons(cstr_v, mr))
            mm2 = (mm1 if (al_truthy(clo_va) or al_truthy(mm1.get(clo_v))) else map_put(mm1, clo_v, True))
            mr2 = (mr1 if (al_truthy(clo_va) or al_truthy(mm1.get(clo_v))) else cons(clo_v, mr1))
            return xal_build_btbl_slow_exp(bin, np, n, cinfo, sym_va, mm2, mr2, chunks)

# Build the null-terminated BTBL section across all objects on the slow path when external BTBL symbol refs exist.
def xal_build_btbl_slow_all(iobjs: list[XalIdxObjPair], cva_map: XalIdxIntMap, toffs_map: XalIdxIntMap, is_a64: bool, obj_vlists, sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList, chunks: XalStrList) -> list[Any]:
    if (iobjs is None):
        return [("" if al_truthy(mr) else bytes_concat(reverse(cons(xal_zeros(24), chunks)))), mm, mr]
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        cinfo = cons(cva_map.get(idx), al_len(al_at(obj, 6)))
        btbin = (al_at(obj, 23) if (al_len(obj) > 23) else "")
        btlen = al_len(btbin)
        ebin = al_at(obj, 14)
        elen = al_len(ebin)
        r = (xal_build_btbl_slow_bin(btbin, 0, btlen, cinfo, sym_va, mm, mr, chunks) if (btlen > 0) else (xal_build_btbl_slow_exp(ebin, 0, elen, cinfo, sym_va, mm, mr, chunks) if ((not al_truthy(al_at(obj, 2))) and (elen > 0)) else [mm, mr, chunks]))
        mm1 = al_at(r, 0)
        mr1 = al_at(r, 1)
        ch1 = al_at(r, 2)
        bar_va = xal_obj_barrier_va(obj, idx, toffs_map, is_a64, obj_vlists)
        ch2 = (
            ch1
            if ((bar_va is None) or al_truthy(mr1))
            else cons(bytes_u64(bar_va), cons(bytes_u64(0), cons(bytes_u64(1), ch1)))
        )
        return xal_build_btbl_slow_all(tail(iobjs), cva_map, toffs_map, is_a64, obj_vlists, sym_va, mm1, mr1, ch2)

# Entrypoint for slow-path BTBL construction resolving external symbol references and appending per-object barriers.
def xal_build_btbl_slow(iobjs: list[XalIdxObjPair], cfg: list[Any], sym_va: XalIntMap, mm: XalStrSet, mr: XalStrList):
    r = xal_build_btbl_slow_all(iobjs, al_at(cfg, 0), al_at(cfg, 1), al_at(cfg, 2), al_at(cfg, 3), sym_va, mm, mr, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2))

# Take at most the first k elements from a list (used to bound missing-symbol diagnostics).
def xal_take_n[A](xs: list[A], k: int, acc: list[A]) -> list[A]:
    if ((xs is None) or (k <= 0)):
        return reverse(acc)
    else:
        return xal_take_n(tail(xs), al_wrap((k - 1)), cons(head(xs), acc))

# Format up to 20 unresolved symbol names (plus remaining count) into a link error message.
def xal_format_missing(miss_list: XalStrList) -> str:
    tot = xal_list_len(miss_list)
    prev = string_join(xal_take_n(miss_list, 20, None), ", ")
    more = ((" (+" + str(al_wrap((tot - 20))) + " more)") if (tot > 20) else "")
    return bytes_concat(["Unresolved symbols (", str(tot), "): ", prev, more])

# Pass 2b: Per-object and split-slice relocation patching (local bit31 or packed external VA index)
# Resolve a local relocation from its section VA, or index the packed external VA table directly.
def xal_resolve_target(tc: int, base_vas: list[int], vas_bin: str):
    if (tc >= 2147483648):
        bva = al_at(base_vas, ((tc >> 29) & 3))
        if al_num_eq(bva, 0):
            return None
        else:
            return al_wrap((bva + (tc & 536870911)))
    elif (tc < (al_len(vas_bin) >> 3)):
        return bytes_u64_at(vas_bin, al_wrap((tc << 3)))
    else:
        raise RuntimeError("Relocation symbol index out of bounds")

# Apply sorted x86-64 PC-relative relocations. The bias translates object offsets into a job's text slice.
def xal_patch_text_loop(tbytes: str, tlim: int, pc_base: int, rel_bin: str, pos: int, rend: int, base_vas: list[int], vas_bin: str, bias: int, prev: int, chunks: XalStrList, obj_id: str) -> list[Any]:
    if (pos >= rend):
        c2 = (cons(al_sub(tbytes, prev, tlim), chunks) if (prev < tlim) else chunks)
        return [bytes_concat(reverse(c2)), None]
    else:
        rel_off = al_wrap((bytes_u32_at(rel_bin, pos) - bias))
        end = al_wrap((rel_off + 4))
        if (end > tlim):
            return [None, ("Object " + obj_id + ": TEXT_REL32 offset out of range")]
        elif (rel_off < prev):
            return [None, ("Object " + obj_id + ": overlapping or unsorted TEXT_REL32")]
        else:
            tc = bytes_u32_at(rel_bin, al_wrap((pos + 4)))
            tva = xal_resolve_target(tc, base_vas, vas_bin)
            if (tva is None):
                return [None, ("Object " + obj_id + ": local relocation targets unallocated section")]
            else:
                rel = al_wrap((tva - al_wrap((pc_base + rel_off))))
                if ((rel < -2147483648) or (rel > 2147483647)):
                    return [None, ("Object " + obj_id + ": TEXT_REL32 overflow")]
                else:
                    c1 = (cons(al_sub(tbytes, prev, rel_off), chunks) if (rel_off > prev) else chunks)
                    c2 = cons(bytes_u32(rel), c1)
                    return xal_patch_text_loop(tbytes, tlim, pc_base, rel_bin, al_wrap((pos + 8)), rend, base_vas, vas_bin, bias, end, c2, obj_id)

# Apply sorted AArch64 relocations (CALL26/JUMP26 with veneers, ADRP+ADD ADR21, and ABS64) to a .text slice.
def xal_patch_text_a64_loop(tbytes: str, tlim: int, text_va: int, rel_bin: str, pos: int, rend: int, base_vas: list[int], vas_bin: str, veneer_map, thresh: int, bias: int, prev: int, chunks: XalStrList, obj_id: str) -> list[Any]:
    if (pos >= rend):
        c2 = (cons(al_sub(tbytes, prev, tlim), chunks) if (prev < tlim) else chunks)
        return [bytes_concat(reverse(c2)), None]
    else:
        raw_off = bytes_u32_at(rel_bin, pos)
        kind = (raw_off >> 29)
        rel_off = al_wrap(((raw_off & 536870911) - bias))
        end = al_wrap((rel_off + (8 if (kind >= 2) else 4)))
        if (kind > 3):
            return [None, ("Object " + obj_id + ": unknown AArch64 relocation kind")]
        elif ((kind < 3) and (not al_num_eq(((raw_off & 536870911) & 3), 0))):
            return [None, ("Object " + obj_id + ": unaligned AArch64 text relocation")]
        elif (end > tlim):
            return [None, ("Object " + obj_id + ": AArch64 text relocation offset out of range")]
        elif (rel_off < prev):
            return [None, ("Object " + obj_id + ": overlapping or unsorted AArch64 text relocation")]
        else:
            tc = bytes_u32_at(rel_bin, al_wrap((pos + 4)))
            tva = xal_resolve_target(tc, base_vas, vas_bin)
            if (tva is None):
                return [None, ("Object " + obj_id + ": local relocation targets unallocated section")]
            else:
                pc = al_wrap((text_va + rel_off))
                c1 = (cons(al_sub(tbytes, prev, rel_off), chunks) if (rel_off > prev) else chunks)
                if (kind < 2):
                    raw_d = al_wrap((tva - pc))
                    use_v = xal_a64_outside_thresh(raw_d, thresh)
                    eff_tva = ((veneer_map.get(tva) if al_truthy(veneer_map) else None) if al_truthy(use_v) else tva)
                    if (eff_tva is None):
                        return [None, ("Object " + obj_id + ": missing AArch64 veneer for target")]
                    else:
                        delta = (al_wrap((eff_tva - pc)) if al_truthy(use_v) else raw_d)
                        if ((not al_num_eq((delta & 3), 0)) or (delta < -134217728) or (delta > 134217724)):
                            return [None, ("Object " + obj_id + ": AArch64 CALL26/JUMP26 overflow")]
                        else:
                            base_op = (2483027968 if al_num_eq(kind, 0) else 335544320)
                            word = (base_op | ((delta >> 2) & 67108863))
                            c2 = cons(bytes_u32(word), c1)
                            return xal_patch_text_a64_loop(tbytes, tlim, text_va, rel_bin, al_wrap((pos + 8)), rend, base_vas, vas_bin, veneer_map, thresh, bias, end, c2, obj_id)
                elif al_num_eq(kind, 2):
                    w0 = bytes_u32_at(tbytes, rel_off)
                    w1 = bytes_u32_at(tbytes, al_wrap((rel_off + 4)))
                    rd = (w0 & 31)
                    if (not (al_num_eq((w0 & 2667577344), 2415919104) and
                        al_num_eq((w1 & 4290772992), 2432696320) and
                        al_num_eq((w1 & 31), rd) and
                        al_num_eq(((w1 >> 5) & 31), rd) and
                        (not al_num_eq(rd, 31)))):
                        return [None, ("Object " + obj_id + ": invalid AArch64 ADR21 template or rd=31")]
                    else:
                        pdelta = al_wrap(((tva >> 12) - (pc >> 12)))
                        if ((pdelta < -1048576) or (pdelta > 1048575)):
                            return [None, ("Object " + obj_id + ": AArch64 ADR21 overflow")]
                        else:
                            immlo = (pdelta & 3)
                            immhi = ((pdelta >> 2) & 524287)
                            adrp_w = (2415919104 | (al_wrap((immlo << 29)) | (al_wrap((immhi << 5)) | rd)))
                            lo12 = (tva & 4095)
                            add_w = (2432696320 | (al_wrap((lo12 << 10)) | (al_wrap((rd << 5)) | rd)))
                            c2 = cons((bytes_u32(adrp_w) + bytes_u32(add_w)), c1)
                            return xal_patch_text_a64_loop(tbytes, tlim, text_va, rel_bin, al_wrap((pos + 8)), rend, base_vas, vas_bin, veneer_map, thresh, bias, end, c2, obj_id)
                else:
                    c2 = cons(bytes_u64(tva), c1)
                    return xal_patch_text_a64_loop(tbytes, tlim, text_va, rel_bin, al_wrap((pos + 8)), rend, base_vas, vas_bin, veneer_map, thresh, bias, end, c2, obj_id)

# Apply sorted 64-bit absolute relocations (CDATA_REL64) to a .cdata buffer.
def xal_patch_cdata_loop(cbytes: str, clen: int, rel_bin: str, pos: int, rlen: int, base_vas: list[int], vas_bin: str, prev: int, chunks: XalStrList, obj_id: str) -> list[Any]:
    if (pos >= rlen):
        c2 = (cons(al_sub(cbytes, prev, clen), chunks) if (prev < clen) else chunks)
        return [bytes_concat(reverse(c2)), None]
    else:
        rel_off = bytes_u32_at(rel_bin, pos)
        tc = bytes_u32_at(rel_bin, al_wrap((pos + 4)))
        if ((rel_off < 0) or (al_wrap((rel_off + 8)) > clen)):
            return [None, ("Object " + obj_id + ": CDATA_REL64 offset out of range")]
        elif (rel_off < prev):
            return [None, ("Object " + obj_id + ": overlapping or unsorted CDATA_REL64")]
        else:
            tva = xal_resolve_target(tc, base_vas, vas_bin)
            if (tva is None):
                return [None, ("Object " + obj_id + ": local relocation targets unallocated section")]
            else:
                c1 = (cons(al_sub(cbytes, prev, rel_off), chunks) if (rel_off > prev) else chunks)
                c2 = cons(bytes_u64(tva), c1)
                return xal_patch_cdata_loop(cbytes, clen, rel_bin, al_wrap((pos + 8)), rlen, base_vas, vas_bin, al_wrap((rel_off + 8)), c2, obj_id)

# Patch a job's private .text slice using object-relative relocation offsets and the original section bases.
def xal_patch_job_text(tb: str, tr: str, rstart: int, rend: int, bias: int, bvas: list[int], vas_bin: str, a64_cfg, oid: str) -> list[Any]:
    if al_num_eq(rstart, rend):
        return [tb, None]
    else:
        text_va = al_wrap((al_at(bvas, 0) + bias))
        tlim = al_len(tb)
        if al_truthy(a64_cfg):
            return xal_patch_text_a64_loop(tb, tlim, text_va, tr, rstart, rend, bvas, vas_bin, al_at(a64_cfg, 0), al_at(a64_cfg, 1), bias, 0, None, oid)
        else:
            return xal_patch_text_loop(tb, tlim, al_wrap((text_va + 4)), tr, rstart, rend, bvas, vas_bin, bias, 0, None, oid)

# Patch job vec (11 slots):
# kind=0 (whole obj): #(0 idx tb tr cb cr bvas vbin oid work-size a64-cfg)
# kind=1 (text slice): #(1 key tb tr (vec text-bias r0 r1) nil bvas vbin oid work-size a64-cfg)
# kind=2 (cdata only): #(2 key nil nil cb cr bvas vbin oid work-size a64-cfg)
# Execute one relocation-patching job (whole object, split .text slice, or .cdata-only) inside a temporary arena.
def xal_exec_patch_job(job: list[Any]) -> list[Any]:
    # with-arena
    kind = al_at(job, 0)
    key = al_at(job, 1)
    bvas = al_at(job, 6)
    vas_bin = al_at(job, 7)
    _vas_check = (None if al_num_eq((al_len(vas_bin) & 7), 0) else raise_err("Truncated u64 table"))
    oid = al_at(job, 8)
    a64_cfg = al_vec_get_or(job, 10, None)
    if al_num_eq(kind, 0):
        tb = al_at(job, 2)
        tr = al_at(job, 3)
        cb = al_at(job, 4)
        cr = al_at(job, 5)
        pt_res = xal_patch_job_text(tb, tr, 0, al_len(tr), 0, bvas, vas_bin, a64_cfg, oid)
        if al_truthy(al_at(pt_res, 1)):
            return [sym("err"), key, al_at(pt_res, 1)]
        else:
            pc_res = (
                [cb, None]
                if al_num_eq(al_len(cr), 0)
                else xal_patch_cdata_loop(cb, al_len(cb), cr, 0, al_len(cr), bvas, vas_bin, 0, None, oid)
            )
            if al_truthy(al_at(pc_res, 1)):
                return [sym("err"), key, al_at(pc_res, 1)]
            else:
                return [sym("ok"), key, cons(al_at(pt_res, 0), al_at(pc_res, 0))]
    elif al_num_eq(kind, 1):
        tb = al_at(job, 2)
        tr = al_at(job, 3)
        rng = al_at(job, 4)
        pt_res = xal_patch_job_text(tb, tr, al_at(rng, 1), al_at(rng, 2), al_at(rng, 0), bvas, vas_bin, a64_cfg, oid)
        if al_truthy(al_at(pt_res, 1)):
            return [sym("err"), key, al_at(pt_res, 1)]
        else:
            return [sym("ok"), key, al_at(pt_res, 0)]
    else:
        cb = al_at(job, 4)
        cr = al_at(job, 5)
        pc_res = xal_patch_cdata_loop(cb, al_len(cb), cr, 0, al_len(cr), bvas, vas_bin, 0, None, oid)
        if al_truthy(al_at(pc_res, 1)):
            return [sym("err"), key, al_at(pc_res, 1)]
        else:
            return [sym("ok"), key, al_at(pc_res, 0)]

# Actor worker loop receiving relocation patch jobs and returning tagged patched byte chunks until nil shutdown.
# !caps: !actors
def xal_patch_worker_loop(parent: Pid):
    cont = (
        lambda __xar_m:
            (
                None
                if (__xar_m is None)
                else (lambda job: (send(parent, cons(self(), xal_exec_patch_job(job))), True)[-1])(__xar_m)
            )
    )(recv())
    if al_truthy(cont):
        return xal_patch_worker_loop(parent)
    else:
        return None

# Coordinator loop collecting parallel relocation patch results and draining workers cleanly on completion or error.
# !caps: !actors
def xal_patch_pool_loop(rem_jobs: XalVecList, pending: int, pmap: dict[int, Any], first_err):
    if (pending <= 0):
        return (pmap, first_err)
    else:
        wrap = recv()
        wpid = head(wrap)
        res = tail(wrap)
        tag = al_at(res, 0)
        key = al_at(res, 1)
        npmap = (map_put(pmap, key, al_at(res, 2)) if al_eq(tag, sym("ok")) else pmap)
        nerr = (al_at(res, 2) if (al_eq(tag, sym("err")) and (first_err is None)) else first_err)
        if ((rem_jobs is None) or al_truthy(nerr)):
            send(wpid, None)
            return xal_patch_pool_loop(rem_jobs, al_wrap((pending - 1)), npmap, nerr)
        else:
            send(wpid, head(rem_jobs))
            return xal_patch_pool_loop(tail(rem_jobs), pending, npmap, nerr)

# Run relocation patch jobs sequentially when workers <= 1 or only one job exists.
def xal_patch_seq_loop(jobs: XalVecList, pmap: dict[int, Any]):
    if (jobs is None):
        return (pmap, None)
    else:
        res = xal_exec_patch_job(head(jobs))
        if al_eq(al_at(res, 0), sym("err")):
            return (None, al_at(res, 2))
        else:
            return xal_patch_seq_loop(tail(jobs), map_put(pmap, al_at(res, 1), al_at(res, 2)))

# Spawn n actor workers for parallel relocation patching.
# !caps: !actors
def xal_spawn_patch_workers(parent: Pid, n: int, acc: list[Pid]) -> list[Pid]:
    if (n <= 0):
        return acc
    else:
        return xal_spawn_patch_workers(parent, al_wrap((n - 1)), cons(spawn(xal_patch_worker_loop, [parent]), acc))

# Sum relocation work bytes across patch jobs to avoid actor-spawn overhead on small links.
def xal_sum_patch_work(jobs: XalVecList, acc: int) -> int:
    if (jobs is None):
        return acc
    else:
        return xal_sum_patch_work(tail(jobs), al_wrap((acc + al_at(head(jobs), 9))))

# Execute relocation patch jobs sequentially for small links (<256 KiB reloc work) or across a work-stealing LPT actor pool.
# !caps: !actors
def xal_run_patch_jobs(jobs: XalVecList, workers: int):
    if (jobs is None):
        return ({}, None)
    elif ((workers <= 1) or (tail(jobs) is None) or (xal_sum_patch_work(jobs, 0) < 262144)):
        return xal_patch_seq_loop(jobs, {})
    else:
        sorted = xal_sort_vdesc(jobs, 9)
        nw = xal_min2(workers, xal_list_len(sorted))
        pids = xal_spawn_patch_workers(self(), nw, None)
        rem, pend = xal_dispatch_init(pids, sorted, 0)
        return xal_patch_pool_loop(rem, pend, {}, None)

# Split huge .text (>= 32KB rel32 = 4096 relocs) into 4 parallel slices across workers!
def xal_build_patch_jobs(iobjs: list[XalIdxObjPair], toffs_map: XalIdxIntMap, gva_map: XalIdxIntMap, mva_map: XalIdxIntMap, cva_map: XalIdxIntMap, vas_map: XalIdxStrMap, workers: int, a64_cfg, acc: XalVecList) -> XalVecList:
    if (iobjs is None):
        return reverse(acc)
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        tr = al_at(obj, 11)
        cr = al_at(obj, 12)
        trlen = al_len(tr)
        crlen = al_len(cr)
        work = al_wrap((trlen + crlen))
        if al_num_eq(work, 0):
            return xal_build_patch_jobs(tail(iobjs), toffs_map, gva_map, mva_map, cva_map, vas_map, workers, a64_cfg, acc)
        else:
            bvas = [al_wrap((4194304 + toffs_map.get(idx))), gva_map.get(idx), mva_map.get(idx), cva_map.get(idx)]
            tb = al_at(obj, 3)
            cb = al_at(obj, 6)
            vbin = vas_map.get(idx)
            oid = al_at(obj, 0)
            basek = al_wrap((idx << 3))
            job_a64 = ([(al_at(a64_cfg, 0)).get(idx), al_at(a64_cfg, 1)] if al_truthy(a64_cfg) else None)
            if ((workers > 1) and (trlen >= 32768)):
                tlen = al_len(tb)
                q1 = ((trlen >> 2) & -8)
                q2 = ((trlen >> 1) & -8)
                q3 = (al_wrap((q2 + q1)) & -8)
                r1 = xal_read_u32_at(tr, q1)
                r2 = xal_read_u32_at(tr, q2)
                r3 = xal_read_u32_at(tr, q3)
                o1 = ((r1 & 536870911) if al_truthy(a64_cfg) else r1)
                o2 = ((r2 & 536870911) if al_truthy(a64_cfg) else r2)
                o3 = ((r3 & 536870911) if al_truthy(a64_cfg) else r3)
                if ((o1 <= o2) and (o2 <= o3) and (o3 <= tlen)):
                    j0 = [
                        1,
                        al_wrap((basek + 1)),
                        al_sub(tb, 0, o1),
                        al_sub(tr, 0, q1),
                        [0, 0, q1],
                        None,
                        bvas,
                        vbin,
                        oid,
                        q1,
                        job_a64
                    ]
                    j1 = [
                        1,
                        al_wrap((basek + 2)),
                        al_sub(tb, o1, o2),
                        al_sub(tr, q1, q2),
                        [o1, 0, al_wrap((q2 - q1))],
                        None,
                        bvas,
                        vbin,
                        oid,
                        al_wrap((q2 - q1)),
                        job_a64
                    ]
                    j2 = [
                        1,
                        al_wrap((basek + 3)),
                        al_sub(tb, o2, o3),
                        al_sub(tr, q2, q3),
                        [o2, 0, al_wrap((q3 - q2))],
                        None,
                        bvas,
                        vbin,
                        oid,
                        al_wrap((q3 - q2)),
                        job_a64
                    ]
                    j3 = [
                        1,
                        al_wrap((basek + 4)),
                        al_sub(tb, o3, tlen),
                        al_sub(tr, q3, trlen),
                        [o3, 0, al_wrap((trlen - q3))],
                        None,
                        bvas,
                        vbin,
                        oid,
                        al_wrap((trlen - q3)),
                        job_a64
                    ]
                    a1 = cons(j3, cons(j2, cons(j1, cons(j0, acc))))
                    a2 = (
                        cons([2, al_wrap((basek + 5)), None, None, cb, cr, bvas, vbin, oid, crlen, job_a64], a1)
                        if (crlen > 0)
                        else a1
                    )
                    return xal_build_patch_jobs(tail(iobjs), toffs_map, gva_map, mva_map, cva_map, vas_map, workers, a64_cfg, a2)
                else:
                    job = [0, basek, tb, tr, cb, cr, bvas, vbin, oid, work, job_a64]
                    return xal_build_patch_jobs(tail(iobjs), toffs_map, gva_map, mva_map, cva_map, vas_map, workers, a64_cfg, cons(job, acc))
            else:
                job = [0, basek, tb, tr, cb, cr, bvas, vbin, oid, work, job_a64]
                return xal_build_patch_jobs(tail(iobjs), toffs_map, gva_map, mva_map, cva_map, vas_map, workers, a64_cfg, cons(job, acc))

# Final chunk assembly helpers (only ~250 whole-section chunks!)
# Assemble aligned patched .text buffers (reassembling 4-way split slices) and AArch64 veneer islands in order.
def xal_emit_texts_patched(iobjs: list[XalIdxObjPair], toffs_map: XalIdxIntMap, cur_off: int, pmap: dict[int, Any], is_a64: bool, obj_vlists, chunks: XalStrList):
    if (iobjs is None):
        return (cur_off, chunks)
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        obj_off = toffs_map.get(idx)
        pad = al_wrap((obj_off - cur_off))
        c0 = (
            cons((xal_a64_nops(pad) if al_truthy(is_a64) else xal_nops(pad)), chunks)
            if (pad > 0)
            else chunks
        )
        basek = al_wrap((idx << 3))
        s0 = pmap.get(al_wrap((basek + 1)))
        tlen = al_len(al_at(obj, 3))
        c1 = (
            (
                lambda s1, s2, s3:
                    cons(s3, cons(s2, cons(s1, cons(s0, c0))))
            )(pmap.get(al_wrap((basek + 2))), pmap.get(al_wrap((basek + 3))), pmap.get(al_wrap((basek + 4))))
            if al_truthy(s0)
            else (
                lambda pr:
                    (
                        lambda tb:
                            (cons(tb, c0) if (tlen > 0) else c0)
                    )((head(pr) if al_truthy(pr) else al_at(obj, 3)))
            )(pmap.get(basek))
        )
        end_off = al_wrap((obj_off + tlen))
        vlist = ((obj_vlists.get(idx) if al_truthy(obj_vlists) else None) if al_truthy(is_a64) else None)
        if al_truthy(vlist):
            toff_v, c2 = xal_emit_a64_veneers(vlist, end_off, c1)
            return xal_emit_texts_patched(tail(iobjs), toffs_map, toff_v, pmap, is_a64, obj_vlists, c2)
        else:
            return xal_emit_texts_patched(tail(iobjs), toffs_map, end_off, pmap, is_a64, obj_vlists, c1)

# Emit x86-64 relative CALL instructions for each unit init routine followed by leave/ret in xa_init_program.
def xal_emit_init_calls(init_syms: XalStrList, cur_off: int, sym_va: XalIntMap, chunks: XalStrList):
    if (init_syms is None):
        return (al_wrap((cur_off + 2)), cons(xal_bytes_of([201, 195]), chunks), None)
    else:
        isym = head(init_syms)
        tva = sym_va.get(isym)
        rel = al_wrap((tva - al_wrap((4194304 + al_wrap((cur_off + 5))))))
        if ((rel < -2147483648) or (rel > 2147483647)):
            return (0, None, ("xa_init_program TEXT_REL32 overflow for " + isym))
        else:
            return xal_emit_init_calls(tail(init_syms), al_wrap((cur_off + 5)), sym_va, cons(bytes_u32(rel), cons(bytes_byte(232), chunks)))

# Emit AArch64 BL calls (via veneers when out of range) for each unit init routine plus epilogue in xa_init_program.
def xal_emit_init_calls_a64(init_syms: XalStrList, cur_off: int, sym_va: XalIntMap, veneer_map, veneer_thresh: int, chunks: XalStrList):
    if (init_syms is None):
        c1 = cons(bytes_u32(3596551104), cons(bytes_u32(2831252477), cons(bytes_u32(2432697279), chunks)))
        return (al_wrap((cur_off + 12)), c1, None)
    else:
        isym = head(init_syms)
        tva = sym_va.get(isym)
        pc = al_wrap((4194304 + cur_off))
        raw_d = al_wrap((tva - pc))
        abs_d = (al_wrap((0 - raw_d)) if (raw_d < 0) else raw_d)
        use_v = al_bool((abs_d >= veneer_thresh))
        eff_tva = ((veneer_map.get(tva) if al_truthy(veneer_map) else None) if al_truthy(use_v) else tva)
        if (eff_tva is None):
            return (0, None, ("xa_init_program AArch64 veneer missing for " + isym))
        else:
            delta = al_wrap((eff_tva - pc))
            if ((not al_num_eq((delta & 3), 0)) or (delta < -134217728) or (delta > 134217724)):
                return (0, None, ("xa_init_program AArch64 CALL26 overflow for " + isym))
            else:
                word = (2483027968 | ((delta >> 2) & 67108863))
                return xal_emit_init_calls_a64(tail(init_syms), al_wrap((cur_off + 4)), sym_va, veneer_map, veneer_thresh, cons(bytes_u32(word), chunks))

# Emit 16-byte AArch64 x16 absolute-branch veneer trampolines (movz/movk/movk/br x16) for each target VA.
def xal_emit_a64_veneers(tvas: XalIntList, cur_off: int, chunks: XalStrList):
    if (tvas is None):
        return (cur_off, chunks)
    else:
        tva = head(tvas)
        w0 = (3531603984 | al_wrap(((tva & 65535) << 5)))
        w1 = (4070572048 | al_wrap((((tva >> 16) & 65535) << 5)))
        w2 = (4072669200 | al_wrap((((tva >> 32) & 65535) << 5)))
        w3 = 3592356352
        c1 = cons(bytes_u32(w3), cons(bytes_u32(w2), cons(bytes_u32(w1), cons(bytes_u32(w0), chunks))))
        return xal_emit_a64_veneers(tail(tvas), al_wrap((cur_off + 16)), c1)

# Assemble 8-byte-aligned patched .cdata sections into the ELF data segment chunk list.
def xal_emit_cdatas_patched(iobjs: list[XalIdxObjPair], cur_dlen: int, pmap: dict[int, Any], chunks: XalStrList):
    if (iobjs is None):
        return (cur_dlen, chunks)
    else:
        pair = head(iobjs)
        idx = head(pair)
        obj = tail(pair)
        basek = al_wrap((idx << 3))
        c_only = pmap.get(al_wrap((basek + 5)))
        pr = (None if al_truthy(c_only) else pmap.get(basek))
        cb = (c_only if al_truthy(c_only) else (tail(pr) if al_truthy(pr) else al_at(obj, 6)))
        clen = al_len(cb)
        cdefs = al_at(obj, 10)
        crels = al_at(obj, 12)
        xdefs = al_at(obj, 15)
        if (al_num_eq(clen, 0) and
            al_num_eq(al_len(cdefs), 0) and
            al_num_eq(al_len(xdefs), 0) and
            al_num_eq(al_len(crels), 0)):
            return xal_emit_cdatas_patched(tail(iobjs), cur_dlen, pmap, chunks)
        else:
            pad = xal_align_pad(cur_dlen, 8)
            c0 = (cons(xal_zeros(pad), chunks) if (pad > 0) else chunks)
            c1 = (cons(cb, c0) if (clen > 0) else c0)
            return xal_emit_cdatas_patched(tail(iobjs), al_wrap((cur_dlen + al_wrap((pad + clen)))), pmap, c1)

# Assemble 8-byte-aligned .gdata or .mdata sections into the ELF data segment chunk list.
def xal_emit_gmdatas(iobjs: list[XalIdxObjPair], byte_slot: int, def_slot: int, cur_dlen: int, chunks: XalStrList):
    if (iobjs is None):
        return (cur_dlen, chunks)
    else:
        obj = tail(head(iobjs))
        b = al_at(obj, byte_slot)
        blen = al_len(b)
        defs = al_at(obj, def_slot)
        if (al_num_eq(blen, 0) and al_num_eq(al_len(defs), 0)):
            return xal_emit_gmdatas(tail(iobjs), byte_slot, def_slot, cur_dlen, chunks)
        else:
            pad = xal_align_pad(cur_dlen, 8)
            c0 = (cons(xal_zeros(pad), chunks) if (pad > 0) else chunks)
            c1 = (cons(b, c0) if (blen > 0) else c0)
            return xal_emit_gmdatas(tail(iobjs), byte_slot, def_slot, al_wrap((cur_dlen + al_wrap((pad + blen)))), c1)

# Sum total packed 8-byte relocation entries across all objects for link statistics.
def xal_count_rels_loop(objs: XalVecList, slot: int, acc: int) -> int:
    if (objs is None):
        return acc
    else:
        return xal_count_rels_loop(tail(objs), slot, al_wrap((acc + (al_len(al_at(head(objs), slot)) >> 3))))

# Unpack one object's UNIQ_EXPORT or CAP_EXPORT binary table into a global fn -> (owner-idx . mask) map.
def xal_collect_all_uexp_bin(bin: str, pos: int, n: int, oi: int, mp: XalUniqOwnerMaskMap) -> XalUniqOwnerMaskMap:
    if (pos >= n):
        return mp
    else:
        nm, p1 = xal_read_str_at(bin, pos)
        um = xal_read_u64_at(bin, p1)
        return xal_collect_all_uexp_bin(bin, al_wrap((p1 + 8)), n, oi, map_put(mp, nm, cons(oi, um)))

# Collect all exported !unique parameter bitmasks across all linked objects.
def xal_collect_all_uexp(iobjs: list[XalIdxObjPair], mp: XalUniqOwnerMaskMap) -> XalUniqOwnerMaskMap:
    if (iobjs is None):
        return mp
    else:
        pair = head(iobjs)
        oi = head(pair)
        ue = al_at(tail(pair), 16)
        ulen = al_len(ue)
        return xal_collect_all_uexp(tail(iobjs), (mp if al_num_eq(ulen, 0) else xal_collect_all_uexp_bin(ue, 0, ulen, oi, mp)))

# Return the base name without a trailing '$u' unchecked-entry suffix, or nil if absent.
def xal_opt_strip_u(s: str):
    n = al_len(s)
    if ((n >= 3) and al_truthy(string_eq_at(s, al_wrap((n - 2)), "$u"))):
        return al_sub(s, 0, al_wrap((n - 2)))
    else:
        return None

# Classify a relocation symbol as #(kind raw stripped-or-nil); closures never strip '$u' so '*$u' names cannot evade checks.
def xal_parse_rel_sym(sym_2: str):
    n = al_len(sym_2)
    if ((n >= 5) and al_truthy(string_eq_at(sym_2, 0, "xfn:"))):
        raw = string_downcase(al_sub(sym_2, 4, n))
        return [sym("fn"), raw, xal_opt_strip_u(raw)]
    elif ((n >= 7) and al_truthy(string_eq_at(sym_2, 0, "xa_fn_"))):
        raw = string_downcase(al_sub(sym_2, 6, n))
        return [sym("fn"), raw, xal_opt_strip_u(raw)]
    elif ((n >= 6) and al_truthy(string_eq_at(sym_2, 0, "xclo:"))):
        return [sym("clo"), string_downcase(al_sub(sym_2, 5, n)), None]
    elif ((n >= 8) and al_truthy(string_eq_at(sym_2, 0, "xa_clo_"))):
        return [sym("clo"), string_downcase(al_sub(sym_2, 7, n)), None]
    else:
        return None

# Verify one candidate function name against global UNIQ_EXPORT masks and the caller's UNIQ_CHECKED set.
def xal_check_one_uniq(kind: str, fn: str, oi: int, obj_uchk: XalIntMap, all_uexp: XalOwnerMaskMap):
    exp = all_uexp.get(fn)
    if (exp is None):
        return None
    elif al_eq(kind, sym("clo")):
        return ("Link error: !unique function " + fn + " cannot escape as closure across .xao2")
    elif (not al_num_eq(head(exp), oi)):
        want = tail(exp)
        got = obj_uchk.get(fn)
        if (al_truthy(got) and al_num_eq(got, want)):
            return None
        else:
            return ("Link error: cross-unit !unique contract mismatch for " + fn)
    else:
        return None

# Enforce that no !unique function escapes as a cross-unit closure and that every cross-unit caller matches UNIQ_EXPORT.
def xal_check_obj_uniq_rels(rbin: str, pos: int, n: int, oi: int, obj_uchk: XalIntMap, all_uexp: XalOwnerMaskMap):
    if (pos >= n):
        return None
    else:
        sym_2, npos = xal_read_str_at(rbin, pos)
        parsed = xal_parse_rel_sym(sym_2)
        if (parsed is None):
            return xal_check_obj_uniq_rels(rbin, npos, n, oi, obj_uchk, all_uexp)
        else:
            kind = al_at(parsed, 0)
            raw = al_at(parsed, 1)
            alt = al_at(parsed, 2)
            e1 = xal_check_one_uniq(kind, raw, oi, obj_uchk, all_uexp)
            if al_truthy(e1):
                return e1
            else:
                e2 = (xal_check_one_uniq(kind, alt, oi, obj_uchk, all_uexp) if al_truthy(alt) else None)
                if al_truthy(e2):
                    return e2
                else:
                    return xal_check_obj_uniq_rels(rbin, npos, n, oi, obj_uchk, all_uexp)

# Verify !unique contract consistency for every object's external relocations.
def xal_verify_uniq_links_loop(iobjs: list[XalIdxObjPair], all_uexp: XalOwnerMaskMap):
    if (iobjs is None):
        return None
    else:
        pair = head(iobjs)
        oi = head(pair)
        obj = tail(pair)
        rbin = al_at(obj, 13)
        rlen = al_len(rbin)
        if al_num_eq(rlen, 0):
            return xal_verify_uniq_links_loop(tail(iobjs), all_uexp)
        else:
            obj_uchk = xal_unpack_u64_map(al_at(obj, 17))
            err = xal_check_obj_uniq_rels(rbin, 0, rlen, oi, obj_uchk, all_uexp)
            if al_truthy(err):
                return err
            else:
                return xal_verify_uniq_links_loop(tail(iobjs), all_uexp)

# Run cross-unit !unique contract and non-escaping closure verification across all linked XaoObjects.
def xal_verify_uniq_links(iobjs: list[XalIdxObjPair]):
    # with-arena
    all_uexp = xal_collect_all_uexp(iobjs, {})
    if al_num_eq(al_len(all_uexp), 0):
        return None
    else:
        return xal_verify_uniq_links_loop(iobjs, all_uexp)

# Aggregate all CAP_EXPORT masks plus global EFF_ESCAPE and PURE_IND_CALL flags across all linked objects.
def xal_collect_cap_info(iobjs: list[XalIdxObjPair], all_cexp: XalUniqOwnerMaskMap, any_ee: bool, any_pic: bool) -> list[Any]:
    if (iobjs is None):
        return [all_cexp, any_ee, any_pic]
    else:
        pair = head(iobjs)
        oi = head(pair)
        obj = tail(pair)
        ce = al_at(obj, 18)
        clen = al_len(ce)
        nce: XalUniqOwnerMaskMap = (all_cexp if al_num_eq(clen, 0) else xal_collect_all_uexp_bin(ce, 0, clen, oi, all_cexp))
        nee = (any_ee if al_truthy(any_ee) else al_at(obj, 20))
        npic = (any_pic if al_truthy(any_pic) else al_at(obj, 21))
        return xal_collect_cap_info(tail(iobjs), nce, nee, npic)

# Verify one external call or closure reference against the global CAP_EXPORT masks. A cross-unit reference must
# carry the target's exact mask in CAP_CHECKED (the unit was compiled against it, so the effect was charged), and a
# CAP_CHECKED word built from undefined bits fails closed before any ownership test. Whether a closure escapes is
# the compiler's per-unit decision, exported as EFF_ESCAPE for the global EFF_ESCAPE/PURE_IND_CALL rule: a closure
# passed to a typed-effect `(fn ... eff)` parameter or used as a `spawn` target is charged to its caller like a
# direct call (the callee flags any escape of it), so it needs neither EFF_ESCAPE nor !dyn, exactly as in a
# whole-program build. An effectful closure taken without a CAP_CHECKED entry or EFF_ESCAPE flag is an unaccounted
# escape and fails closed.
def xal_check_one_cap(kind: str, fn: str, oi: int, obj_ee: bool, obj_cchk: XalIntMap, all_cexp: XalOwnerMaskMap):
    exp = all_cexp.get(fn)
    raw = obj_cchk.get(fn)
    if ((not (raw is None)) and (not al_truthy(xal_cchk_mask_valid_p(raw)))):
        return ("Link error: invalid CAP_CHECKED mask for " + fn)
    elif ((exp is None) or al_num_eq(head(exp), oi)):
        return None
    else:
        cmask = tail(exp)
        got = (None if (raw is None) else (raw & 65535))
        if al_equal(got, cmask):
            return None
        elif (al_eq(kind, sym("clo")) and (got is None) and (not al_truthy(obj_ee)) and (cmask > 0)):
            return ("Link error: effectful function " + fn + " cannot escape as closure across .xao2 without !dyn")
        else:
            return ("Link error: cross-unit capability mismatch for " + fn)

# Verify cross-unit capability masks and reject effectful closure escapes without !dyn.
def xal_check_obj_cap_rels(rbin: str, pos: int, n: int, oi: int, obj_ee: bool, obj_cchk: XalIntMap, all_cexp: XalOwnerMaskMap):
    if (pos >= n):
        return None
    else:
        sym_2, npos = xal_read_str_at(rbin, pos)
        parsed = xal_parse_rel_sym(sym_2)
        if (parsed is None):
            return xal_check_obj_cap_rels(rbin, npos, n, oi, obj_ee, obj_cchk, all_cexp)
        else:
            kind = al_at(parsed, 0)
            raw = al_at(parsed, 1)
            alt = al_at(parsed, 2)
            e1 = xal_check_one_cap(kind, raw, oi, obj_ee, obj_cchk, all_cexp)
            if al_truthy(e1):
                return e1
            else:
                e2 = (xal_check_one_cap(kind, alt, oi, obj_ee, obj_cchk, all_cexp) if al_truthy(alt) else None)
                if al_truthy(e2):
                    return e2
                else:
                    return xal_check_obj_cap_rels(rbin, npos, n, oi, obj_ee, obj_cchk, all_cexp)

# Verify capability contract consistency for every object's external relocations.
def xal_verify_cap_links_loop(iobjs: list[XalIdxObjPair], all_cexp: XalOwnerMaskMap):
    if (iobjs is None):
        return None
    else:
        pair = head(iobjs)
        oi = head(pair)
        obj = tail(pair)
        rbin = al_at(obj, 13)
        rlen = al_len(rbin)
        if al_num_eq(rlen, 0):
            return xal_verify_cap_links_loop(tail(iobjs), all_cexp)
        else:
            obj_ee = al_at(obj, 20)
            obj_cchk = xal_unpack_u64_map(al_at(obj, 19))
            err = xal_check_obj_cap_rels(rbin, 0, rlen, oi, obj_ee, obj_cchk, all_cexp)
            if al_truthy(err):
                return err
            else:
                return xal_verify_cap_links_loop(tail(iobjs), all_cexp)

# Enforce cross-unit static capability safety, rejecting pure dynamic closure calls combined with escaping effectful closures.
def xal_verify_cap_links(iobjs: list[XalIdxObjPair]):
    # with-arena
    info = xal_collect_cap_info(iobjs, {}, None, None)
    all_cexp = al_at(info, 0)
    any_ee = al_at(info, 1)
    any_pic = al_at(info, 2)
    if (al_truthy(any_ee) and al_truthy(any_pic)):
        return "Link error: cannot link pure dynamic closure call with escaping effectful closure"
    elif al_num_eq(al_len(all_cexp), 0):
        return None
    else:
        return xal_verify_cap_links_loop(iobjs, all_cexp)

# Main Linker Entry: returns (values stats-vec err-or-nil)
# stats-vec: #(out-elf elf-bytes code-bytes data-bytes bss-bytes symbols exports rel32 rel64)
# Link XaoObjects into an ELF64 executable using explicit veneer threshold and optional preflight output staging info.
# !caps: (!fs !exec !actors !try)
def xal_link_xao_objects_with_thresh_staged(objs: XalVecList, out_elf: str, bss_size: int, workers: int, veneer_thresh: int, stage_info):
    if (objs is None):
        return (None, "Cannot link empty object list")
    elif ((bss_size < 0) or (bss_size > 268435456)):
        return (None, "Invalid bss-size (must be 0..268435456)")
    elif ((workers < 0) or (workers > 64)):
        return (None, "Invalid workers (must be 0..64)")
    else:
        is_a64, arch_err = xal_detect_arch(objs)
        if al_truthy(arch_err):
            return (None, arch_err)
        else:
            iobjs = xal_idx_list(objs, 0, None)
            uerr = xal_verify_uniq_links(iobjs)
            cerr = (uerr if al_truthy(uerr) else xal_verify_cap_links(iobjs))
            if al_truthy(cerr):
                return (None, cerr)
            else:
                tlay = xal_p1_layout_text(iobjs, is_a64, veneer_thresh)
                err1 = al_at(tlay, 12)
                if al_truthy(err1):
                    return (None, err1)
                else:
                    toffs_map = al_at(tlay, 0)
                    init_syms = al_at(tlay, 1)
                    init_off = al_at(tlay, 2)
                    sym_va1 = al_at(tlay, 4)
                    rt_iobjs = al_at(tlay, 5)
                    nonrt_iobjs = al_at(tlay, 6)
                    obj_vmaps = al_at(tlay, 7)
                    obj_vlists = al_at(tlay, 8)
                    init_vmap = al_at(tlay, 9)
                    init_vlist = al_at(tlay, 10)
                    codeend = al_at(tlay, 11)
                    dataoff = ((al_wrap((codeend + 65535)) & -65536) if al_truthy(is_a64) else xal_page_align_4096(codeend))
                    datavaddr = al_wrap((4194304 + dataoff))
                    a64_cfg = ([obj_vmaps, veneer_thresh] if al_truthy(is_a64) else None)
                    d1, sym_va2, cva_map1, err2 = xal_p1_cdata(rt_iobjs, 0, datavaddr, sym_va1, {})
                    if al_truthy(err2):
                        return (None, err2)
                    else:
                        d1a = al_wrap((d1 + xal_align_pad(d1, 8)))
                        const_start_va = al_wrap((datavaddr + d1a))
                        sv2b = map_put(map_put(sym_va2, "xa_user_globals_start", const_start_va), "xa_const_globals_start", const_start_va)
                        d2, sym_va3, gva_map, err3 = xal_p1_gmdata_start(iobjs, [4, 8, "GDATA_DEF"], d1a, datavaddr, sv2b)
                        if al_truthy(err3):
                            return (None, err3)
                        else:
                            d2a = al_wrap((d2 + xal_align_pad(d2, 8)))
                            const_end_va = al_wrap((datavaddr + d2a))
                            sv3b = map_put(map_put(sym_va3, "xa_const_globals_end", const_end_va), "xa_mut_globals_start", const_end_va)
                            d3, sym_va4, mva_map, err4 = xal_p1_gmdata_start(iobjs, [5, 9, "MDATA_DEF"], d2a, datavaddr, sv3b)
                            if al_truthy(err4):
                                return (None, err4)
                            else:
                                d3a = al_wrap((d3 + xal_align_pad(d3, 8)))
                                mut_end_va = al_wrap((datavaddr + d3a))
                                sv4b = map_put(map_put(sym_va4, "xa_mut_globals_end", mut_end_va), "xa_user_globals_end", mut_end_va)
                                d4, sym_va5, cva_map, err5 = xal_p1_cdata(nonrt_iobjs, d3a, datavaddr, sv4b, cva_map1)
                                if al_truthy(err5):
                                    return (None, err5)
                                else:
                                    n_btbl, has_bt_ext, fast_bt_bytes = xal_collect_btbl_fast(iobjs, cva_map, toffs_map, is_a64, obj_vlists)
                                    has_btbl = al_bool((n_btbl > 0))
                                    n_exps, dups, has_ext, fast_exp_bytes = xal_collect_exps_fast(iobjs, cva_map, has_btbl)
                                    d4a = al_wrap((d4 + xal_align_pad(d4, 8)))
                                    sv5b = map_put(sym_va5, "xa_exports_table", al_wrap((datavaddr + d4a)))
                                    exp_tbl_bytes = al_wrap((al_wrap((al_wrap((n_exps + 1)) * 24)) + (al_wrap((al_wrap((n_btbl + 1)) * 24)) if al_truthy(has_btbl) else 0)))
                                    d5 = al_wrap((d4a + exp_tbl_bytes))
                                    d5a = al_wrap((d5 + xal_align_pad(d5, 8)))
                                    need_prof = al_bool((not al_truthy(sv5b.get("xa_prof_table"))))
                                    sv5c = (map_put(sv5b, "xa_prof_table", al_wrap((datavaddr + d5a))) if al_truthy(need_prof) else sv5b)
                                    datasz = (al_wrap((d5a + 8)) if al_truthy(need_prof) else d5a)
                                    bsspad = xal_align_pad(datasz, 8)
                                    sym_va0 = map_put(sv5c, "xa_bss_base", al_wrap((datavaddr + al_wrap((datasz + bsspad)))))
                                    dmemsz = al_wrap((datasz + al_wrap((bsspad + bss_size))))
                                    start_va = sym_va0.get("_start")
                                    if (start_va is None):
                                        return (None, "Missing entry symbol '_start'")
                                    else:
                                        vas_map0, mm1, mr1, miss_iobjs = xal_resolve_all_objs(iobjs, sym_va0)
                                        mm1e0, mr1e0 = (
    xal_collect_ext_exp_all(iobjs, cva_map, sym_va0, mm1, mr1)
    if al_truthy(has_ext)
    else (mm1, mr1)
)
                                        mm1e, mr1e = (
    xal_collect_ext_btbl_all(iobjs, cva_map, sym_va0, mm1e0, mr1e0)
    if al_truthy(has_bt_ext)
    else (mm1e0, mr1e0)
)
                                        need_lazy = (xal_has_xclo_sym(mr1e) if (not (mr1e is None)) else None)
                                        sym_va = (xal_resolve_lazy_xclo(iobjs, cva_map, mm1e, sym_va0) if al_truthy(need_lazy) else sym_va0)
                                        vas_map, mm2, mr2 = (
    xal_reresolve_missed_objs(miss_iobjs, sym_va, vas_map0, {}, None)
    if al_truthy(need_lazy)
    else (vas_map0, mm1, mr1)
)
                                        mm3, mr3 = xal_check_sym_list(init_syms, sym_va, mm2, mr2)
                                        pub_exp_bytes, mm4a, mr4a = (
    (fast_exp_bytes, mm3, mr3)
    if al_truthy(fast_exp_bytes)
    else xal_build_exps_slow(iobjs, [cva_map, dups, has_btbl], sym_va, mm3, mr3)
)
                                        bt_bytes, _mm4, mr4 = (("", mm4a, mr4a) if (not al_truthy(has_btbl)) else ((fast_bt_bytes, mm4a, mr4a) if al_truthy(fast_bt_bytes) else xal_build_btbl_slow(iobjs, [cva_map, toffs_map, is_a64, obj_vlists], sym_va, mm4a, mr4a)))
                                        if al_truthy(mr4):
                                            return (None, xal_format_missing(reverse(mr4)))
                                        else:
                                            elf_tables = cons(pub_exp_bytes, bt_bytes)
                                            pjobs = xal_build_patch_jobs(iobjs, toffs_map, gva_map, mva_map, cva_map, vas_map, workers, a64_cfg, None)
                                            pmap, perr = xal_run_patch_jobs(pjobs, workers)
                                            if al_truthy(perr):
                                                return (None, perr)
                                            else:
                                                return xal_link_emit_elf64([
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

# Link XaoObjects into an ELF64 executable (verify arch/!unique/caps, Pass 1 layout, lazy xclo, Pass 2 parallel patch, emit).
# !caps: (!fs !exec !actors !try)
def xal_link_xao_objects_with_thresh(objs, out_elf, bss_size, workers, veneer_thresh):
    return xal_link_xao_objects_with_thresh_staged(objs, out_elf, bss_size, workers, veneer_thresh, None)

# Link XaoObjects into an ELF64 executable using the default 128 MiB AArch64 veneer threshold and optional preflight staging.
# !caps: (!fs !exec !actors !try)
def xal_link_xao_objects_staged(objs, out_elf, bss_size, workers, stage_info):
    return xal_link_xao_objects_with_thresh_staged(objs, out_elf, bss_size, workers, 134217728, stage_info)

# Link XaoObjects into an ELF64 executable using the default 128 MiB AArch64 veneer threshold.
# !caps: (!fs !exec !actors !try)
def xal_link_xao_objects(objs: XalVecList, out_elf: str, bss_size: int, workers: int):
    return xal_link_xao_objects_with_thresh_staged(objs, out_elf, bss_size, workers, 134217728, None)

# Concatenate ELF64 headers, patched .text, synthesized xa_init_program, .data segments, and atomically publish the binary.
# !caps: (!fs !exec !try)
def xal_link_emit_elf64(st: list[Any]):
    start_va = al_at(st, 0)
    codeend = al_at(st, 1)
    dataoff = al_at(st, 2)
    datavaddr = al_at(st, 3)
    datasz = al_at(st, 4)
    dmemsz = al_at(st, 5)
    iobjs = al_at(st, 6)
    toffs_map = al_at(st, 7)
    pmap = al_at(st, 8)
    init_off = al_at(st, 9)
    init_syms = al_at(st, 10)
    sym_va = al_at(st, 11)
    rt_iobjs = al_at(st, 12)
    nonrt_iobjs = al_at(st, 13)
    tables = al_at(st, 14)
    n_exps = al_at(st, 15)
    need_prof = al_at(st, 16)
    objs = al_at(st, 17)
    bss_size = al_at(st, 18)
    out_elf = al_at(st, 19)
    is_a64 = al_at(st, 20)
    obj_vlists = al_at(st, 21)
    init_vmap = al_at(st, 22)
    init_vlist = al_at(st, 23)
    veneer_thresh = al_at(st, 24)
    stage_info = (al_at(st, 25) if (al_len(st) > 25) else None)
    palign = (65536 if al_truthy(is_a64) else 4096)
    ehdr = xal_pack_ehdr_arch(start_va, is_a64)
    pht = xal_pack_phdr_align(5, 0, 4194304, codeend, codeend, palign)
    phd = xal_pack_phdr_align(6, dataoff, datavaddr, datasz, dmemsz, palign)
    ch0 = [phd, pht, ehdr]
    toff1, ch1 = xal_emit_texts_patched(iobjs, toffs_map, 176, pmap, is_a64, obj_vlists, ch0)
    ipad = al_wrap((init_off - toff1))
    ch2 = (
        cons((xal_a64_nops(ipad) if al_truthy(is_a64) else xal_nops(ipad)), ch1)
        if (ipad > 0)
        else ch1
    )
    ch3 = (
        cons(
            bytes_u32(2835382271),
            cons(bytes_u32(3506455551), cons(bytes_u32(2432697341), cons(bytes_u32(2847898621), ch2)))
        )
        if al_truthy(is_a64)
        else cons(xal_bytes_of([85, 72, 137, 229, 106, 0, 106, 0]), ch2)
    )
    toff2a, ch4a, err_i = (
    xal_emit_init_calls_a64(init_syms, al_wrap((init_off + 16)), sym_va, init_vmap, veneer_thresh, ch3)
    if al_truthy(is_a64)
    else xal_emit_init_calls(init_syms, al_wrap((init_off + 8)), sym_va, ch3)
)
    if al_truthy(err_i):
        return (None, err_i)
    else:
        toff2, ch4 = (
    xal_emit_a64_veneers(init_vlist, toff2a, ch4a)
    if (al_truthy(is_a64) and al_truthy(init_vlist))
    else (toff2a, ch4a)
)
        ppad = al_wrap((dataoff - toff2))
        ch5 = (cons(xal_zeros(ppad), ch4) if (ppad > 0) else ch4)
        dl1, ch6 = xal_emit_cdatas_patched(rt_iobjs, 0, pmap, ch5)
        gp0 = xal_align_pad(dl1, 8)
        ch6a = (cons(xal_zeros(gp0), ch6) if (gp0 > 0) else ch6)
        dl2, ch7 = xal_emit_gmdatas(iobjs, 4, 8, al_wrap((dl1 + gp0)), ch6a)
        mp0 = xal_align_pad(dl2, 8)
        ch7a = (cons(xal_zeros(mp0), ch7) if (mp0 > 0) else ch7)
        dl3, ch8 = xal_emit_gmdatas(iobjs, 5, 9, al_wrap((dl2 + mp0)), ch7a)
        np0 = xal_align_pad(dl3, 8)
        ch8a = (cons(xal_zeros(np0), ch8) if (np0 > 0) else ch8)
        dl4, ch9 = xal_emit_cdatas_patched(nonrt_iobjs, al_wrap((dl3 + np0)), pmap, ch8a)
        ep0 = xal_align_pad(dl4, 8)
        ch9a = (cons(xal_zeros(ep0), ch9) if (ep0 > 0) else ch9)
        ch10 = cons(tail(tables), cons(head(tables), ch9a))
        dl5 = al_wrap((dl4 + al_wrap((ep0 + al_wrap((al_len(head(tables)) + al_len(tail(tables))))))))
        pp1 = xal_align_pad(dl5, 8)
        ch10a = (cons(xal_zeros(pp1), ch10) if (pp1 > 0) else ch10)
        ch11 = (cons(bytes_u64(0), ch10a) if al_truthy(need_prof) else ch10a)
        elf_bytes = bytes_concat(reverse(ch11))
        n_rel32 = al_wrap((xal_count_rels_loop(objs, 11, 0) + xal_list_len(init_syms)))
        n_rel64 = al_wrap((xal_count_rels_loop(objs, 12, 0) + al_wrap((n_exps * 2))))
        if (not al_num_eq(al_len(elf_bytes), al_wrap((dataoff + datasz)))):
            return (None, "Internal ELF64 size mismatch")
        elif al_truthy(xal_publish_elf_with_stage(elf_bytes, out_elf, stage_info)):
            return ([
                out_elf,
                al_len(elf_bytes),
                al_wrap((codeend - 176)),
                datasz,
                bss_size,
                al_len(sym_va),
                n_exps,
                n_rel32,
                n_rel64
            ], None)
        else:
            return (None, ("Failed to write ELF64 atomically to " + out_elf))

# Send one initial job to each spawned actor worker and return remaining queued jobs plus active count.
# !caps: !actors
def xal_dispatch_init[A](pids: list[Pid], jobs: list[A], pending: int):
    if ((pids is None) or (jobs is None)):
        return (jobs, pending)
    else:
        send(head(pids), head(jobs))
        return xal_dispatch_init(tail(pids), tail(jobs), al_wrap((pending + 1)))

# 8a. Parallel Source Content Hashing (keeps 3.5MB+ source strings OFF main thread GC heap!)
# Read a source file under xa-try, returning nil on I/O error.
# !caps: (!fs-ro !try)
def xal_read_input(path: str):
    result = xa_try((lambda : read_file(path)))
    if al_eq(al_at(result, 0), sym("ok")):
        return al_at(result, 1)
    else:
        return None

# Stat and read a non-directory file without !try for worker actor contexts.
# !caps: !fs-ro
def xal_read_input_notry(path: str):
    st = sys_stat(path)
    if ((st is None) or al_truthy(nth(3, st))):
        return None
    else:
        return read_file(path)

# Stat, read, and SHA-256 hash a worker's assigned batch of source files off the main heap.
# !caps: (!fs-ro !try)
def xal_hash_batch_loop(items: list[XalIntStrPair], acc: XalVecList) -> list[Any]:
    if (items is None):
        return [sym("ok"), reverse(acc)]
    else:
        it = head(items)
        idx = head(it)
        p = tail(it)
        st = xal_stat_quiet(p)
        if (st is None):
            return [sym("err"), ("Source file not found or inaccessible: " + p)]
        else:
            sz = head(st)
            mt = head(tail(st))
            src = xal_read_input(p)
            if (src is None):
                return [sym("err"), ("Cannot read source file: " + p)]
            else:
                return xal_hash_batch_loop(tail(items), cons([idx, p, sz, mt, xal_hash16(src)], acc))

# Actor worker entrypoint that hashes a batch of source files and replies to the coordinator.
# !caps: (!fs-ro !actors !try)
def xal_hash_worker_fn(parent: Pid, batch: list[XalIntStrPair]):
    return send(parent, xal_hash_batch_loop(batch, None))

# Prepend an item into bucket bi of a round-robin worker batch vector.
def xal_bucket_add[A](bvec: list[list[A]], bi: int, item: A) -> list[list[A]]:
    return map_put(bvec, bi, cons(item, al_at(bvec, bi)))

# Partition manifest paths round-robin across nw worker buckets for parallel content hashing.
def xal_split_batches_loop(paths: XalStrList, idx: int, nw: int, bvec: list[list[XalIntStrPair]]) -> list[list[XalIntStrPair]]:
    if (paths is None):
        return bvec
    else:
        bi = (idx % nw)
        return xal_split_batches_loop(tail(paths), al_wrap((idx + 1)), nw, xal_bucket_add(bvec, bi, cons(idx, head(paths))))

# Allocate a vector of n nil slots to hold worker job buckets.
def xal_make_nil_vec_loop(n: int, acc: list[list[XalIntStrPair]]) -> list[list[XalIntStrPair]]:
    if (n <= 0):
        return vec(*acc)
    else:
        return xal_make_nil_vec_loop(al_wrap((n - 1)), cons(None, acc))

# Spawn one content-hashing actor per populated bucket.
# !caps: (!fs-ro !actors !try)
def xal_spawn_hash_batches(bvec: list[list[XalIntStrPair]], i: int, nw: int, parent: Pid):
    if (i >= nw):
        return None
    else:
        spawn(xal_hash_worker_fn, [parent, reverse(al_at(bvec, i))])
        return xal_spawn_hash_batches(bvec, al_wrap((i + 1)), nw, parent)

# Merge a worker's returned (idx, path, size, mtime, hash16) records into the index map.
def xal_insert_hash_batch(ents: XalVecList, hmap: XalIdxVecMap) -> XalIdxVecMap:
    if (ents is None):
        return hmap
    else:
        e = head(ents)
        return xal_insert_hash_batch(tail(ents), map_put(hmap, al_at(e, 0), e))

# Collect results from all spawned hashing workers, preserving the first I/O error if any.
# !caps: !actors
def xal_recv_hash_batches(rem: int, hmap: XalIdxVecMap, first_err):
    if (rem <= 0):
        return (hmap, first_err)
    else:
        res = (
            lambda __xar_m:
                (
                    (lambda msg: cons(None, msg))(__xar_m[1])
                    if (isinstance(__xar_m, list) and len(__xar_m) == 2 and al_equal(__xar_m[0], sym("err")) and True)
                    else (
                        (lambda items: cons(True, items))(__xar_m[1])
                        if (isinstance(__xar_m, list) and len(__xar_m) == 2 and al_equal(__xar_m[0], sym("ok")) and True)
                        else None
                    )
                )
        )(recv())
        if al_truthy(head(res)):
            return xal_recv_hash_batches(al_wrap((rem - 1)), xal_insert_hash_batch(tail(res), hmap), first_err)
        else:
            return xal_recv_hash_batches(al_wrap((rem - 1)), hmap, (first_err if al_truthy(first_err) else tail(res)))

# Reconstruct the manifest-ordered fstats list from the index-keyed hash result map.
def xal_collect_ordered_fstats(hmap: XalIdxVecMap, i: int, n: int, acc: XalVecList) -> XalVecList:
    if (i >= n):
        return reverse(acc)
    else:
        return xal_collect_ordered_fstats(hmap, al_wrap((i + 1)), n, cons(hmap.get(i), acc))

# Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total.
# !caps: (!fs-ro !try)
def xal_hash_seq_fstats_srcs(paths: XalStrList, idx: int, acc: XalVecList, src_map, tot_sz: int):
    if (paths is None):
        return (reverse(acc), src_map, None)
    else:
        p = head(paths)
        st = xal_stat_quiet(p)
        if (st is None):
            return (None, None, ("Source file not found or inaccessible: " + p))
        else:
            sz = head(st)
            mt = head(tail(st))
            src = xal_read_input(p)
            if (src is None):
                return (None, None, ("Cannot read source file: " + p))
            else:
                ntot = al_wrap((tot_sz + al_len(src)))
                nsmap = (map_put(src_map, idx, src) if ((not (src_map is None)) and (ntot <= 4194304)) else None)
                return xal_hash_seq_fstats_srcs(tail(paths), al_wrap((idx + 1)), cons([idx, p, sz, mt, xal_hash16(src)], acc), nsmap, ntot)

# Stat, read, and SHA-256 hash manifest source files sequentially when workers <= 1 or < 16 files.
# !caps: (!fs-ro !try)
def xal_hash_seq_fstats(paths: XalStrList, idx: int, acc: XalVecList):
    fstats, _sm, err = xal_hash_seq_fstats_srcs(paths, idx, acc, None, 0)
    return (fstats, err)

# Estimate source work without reading bytes; an inconclusive stat keeps the existing parallel path.
# local
# !caps: (!fs-ro !try)
def xal_source_work_at_least_p(paths: XalStrList, remaining: int) -> bool:
    if (paths is None):
        return None
    else:
        st = xal_stat_quiet(head(paths))
        if ((st is None) or (head(st) >= remaining)):
            return True
        else:
            return xal_source_work_at_least_p(tail(paths), al_wrap((remaining - head(st))))

# Keep low-volume sources in RAM to avoid reading and hashing them again after a plan miss.
# !caps: (!fs-ro !actors !try)
def xal_hash_all_sources_with_srcs(paths: XalStrList, workers: int):
    n = xal_list_len(paths)
    if ((workers <= 1) or
        (n < 16) or
        ((n <= 64) and (not al_truthy(xal_source_work_at_least_p(paths, 1048576))))):
        return xal_hash_seq_fstats_srcs(paths, 0, None, {}, 0)
    else:
        nw = xal_min2(workers, n)
        bvec = xal_split_batches_loop(paths, 0, nw, xal_make_nil_vec_loop(nw, None))
        xal_spawn_hash_batches(bvec, 0, nw, self())
        hmap, err = xal_recv_hash_batches(nw, {}, None)
        if al_truthy(err):
            return (None, None, err)
        else:
            return (xal_collect_ordered_fstats(hmap, 0, n, None), None, None)

# Content-hash all manifest source files (in parallel via actors for >= 16 files) to drive plan and sig caching.
# !caps: (!fs-ro !actors !try)
def xal_hash_all_sources(paths, workers):
    fstats, _sm, err = xal_hash_all_sources_with_srcs(paths, workers)
    return (fstats, err)

# 8a2. Parallel Signature Scanning (workers read their own file path, zero main-heap src garbage!)
# Re-read a source file under xa-try and verify its SHA-256 still matches the pre-hashed expected digest (TOCTOU guard).
# !caps: (!fs-ro !try)
def xal_read_matching_source(path: str, expected: str):
    source = xal_read_input(path)
    if (al_truthy(source) and al_equal(xal_hash16(source), expected)):
        return source
    else:
        return None

# Re-read a source file without !try and verify its SHA-256 matches the expected digest (TOCTOU guard).
# !caps: !fs-ro
def xal_read_matching_source_notry(path: str, expected: str):
    source = xal_read_input_notry(path)
    if (al_truthy(source) and al_equal(xal_hash16(source), expected)):
        return source
    else:
        return None

# Verify a job's source file has not changed (or reuse pre-verified src-map entry) and run the signature scanner.
# !caps: (!fs-ro !try)
def xal_scan_matching_source_with(job, src_map):
    cached = (src_map.get(al_at(job, 0)) if al_truthy(src_map) else None)
    source = (cached if al_truthy(cached) else xal_read_matching_source(al_at(job, 1), al_at(job, 4)))
    if (source is None):
        return None
    else:
        return xal_scan_summary(source, al_at(job, 2), al_at(job, 3), al_at(job, 4))

# Verify a job's source file has not changed and run the signature scanner to build its XSG8 summary.
# !caps: (!fs-ro !try)
def xal_scan_matching_source(job: list[Any]):
    return xal_scan_matching_source_with(job, None)

# Actor worker loop receiving signature-scan jobs and replying with scanned summaries until nil shutdown.
# !caps: (!fs-ro !actors !try)
def xal_scan_worker_loop(parent: Pid):
    cont = (
        lambda __xar_m:
            (
                None
                if (__xar_m is None)
                else (lambda job: (send(parent, [sym("ok"), self(), al_at(job, 0), xal_scan_matching_source(job)]), True)[-1])(__xar_m)
            )
    )(recv())
    if al_truthy(cont):
        return xal_scan_worker_loop(parent)
    else:
        return None

# Coordinator loop feeding signature-scan misses to workers and collecting indexed scan results.
# !caps: !actors
def xal_scan_pool_loop(rem_jobs: XalVecList, pending: int, res_map: dict[int, Any]) -> dict[int, Any]:
    if (pending <= 0):
        return res_map
    else:
        msg = (
            lambda __xar_m:
                (
                    (lambda wpid, idx, sum_2: [wpid, idx, sum_2])(__xar_m[1], __xar_m[2], __xar_m[3])
                    if (isinstance(__xar_m, list) and len(__xar_m) == 4 and al_equal(__xar_m[0], sym("ok")) and True and True and True)
                    else None
                )
        )(recv())
        wpid = al_at(msg, 0)
        idx = al_at(msg, 1)
        sum_2 = al_at(msg, 2)
        nmap = map_put(res_map, idx, sum_2)
        if (rem_jobs is None):
            send(wpid, None)
            return xal_scan_pool_loop(None, al_wrap((pending - 1)), nmap)
        else:
            send(wpid, head(rem_jobs))
            return xal_scan_pool_loop(tail(rem_jobs), pending, nmap)

# Scan signature-cache misses sequentially, reusing in-memory src-map entries when available.
# !caps: (!fs-ro !try)
def xal_run_scan_seq_with(misses: XalVecList, src_map, acc: dict[int, Any]) -> dict[int, Any]:
    if (misses is None):
        return acc
    else:
        job = head(misses)
        sum_2 = xal_scan_matching_source_with(job, src_map)
        return xal_run_scan_seq_with(tail(misses), src_map, map_put(acc, al_at(job, 0), sum_2))

# Scan signature-cache misses sequentially when workers <= 1 or only one miss exists.
# !caps: (!fs-ro !try)
def xal_run_scan_seq(misses, acc):
    return xal_run_scan_seq_with(misses, None, acc)

# Spawn n actor workers for parallel Lisp signature scanning.
# !caps: (!fs-ro !actors !try)
def xal_spawn_scan_workers(parent: Pid, n: int, acc: list[Pid]) -> list[Pid]:
    if (n <= 0):
        return acc
    else:
        return xal_spawn_scan_workers(parent, al_wrap((n - 1)), cons(spawn(xal_scan_worker_loop, [parent]), acc))

# Scan all signature-cache misses sequentially (when src-map is available or small) or via an LPT-sorted actor pool.
# !caps: (!fs-ro !actors !try)
def xal_run_scan_misses_with(misses: XalVecList, workers: int, src_map) -> dict[int, Any]:
    if (misses is None):
        return {}
    elif ((not (src_map is None)) or (workers <= 1) or (tail(misses) is None)):
        return xal_run_scan_seq_with(misses, src_map, {})
    else:
        sorted = xal_sort_vdesc(misses, 2)
        nw = xal_min2(workers, xal_list_len(sorted))
        pids = xal_spawn_scan_workers(self(), nw, None)
        rem, pend = xal_dispatch_init(pids, sorted, 0)
        return xal_scan_pool_loop(rem, pend, {})

# Scan all signature-cache misses either sequentially or via an LPT-sorted actor pool.
# !caps: (!fs-ro !actors !try)
def xal_run_scan_misses(misses, workers):
    return xal_run_scan_misses_with(misses, workers, None)

# 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
# Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
def xal_tail_str(s: str, maxn: int) -> str:
    n = al_len(s)
    if (n <= maxn):
        return s
    else:
        return al_sub(s, al_wrap((n - maxn)), n)

# Map an XAO1 text compiler entrypoint name to its direct binary XAO7 counterpart.
def xal_xao6_entry_name(fn: str):
    if al_equal(fn, "xa-compile-xao-a64"):
        return "xa-compile-xao7-a64"
    elif al_equal(fn, "xa-compile-xao-air-x64"):
        return "xa-compile-xao7-air-x64"
    elif al_equal(fn, "xa-compile-stdlib-xao-a64"):
        return "xa-compile-stdlib-xao7-a64"
    elif al_equal(fn, "xa-compile-stdlib-xao-air-x64"):
        return "xa-compile-stdlib-xao7-air-x64"
    elif al_equal(fn, "xa-compile-rt-xao-a64"):
        return "xa-compile-rt-xao7-a64"
    elif al_equal(fn, "xa-compile-rt-xao-air-x64"):
        return "xa-compile-rt-xao7-air-x64"
    else:
        return None

# Return whether a compiler argv token consumes the following argument as its value.
# local
def xal_xao6_val_flag_p(a: str) -> bool:
    return (
        al_equal(a, "--arg") or
        (
            al_equal(a, "--args") or
            (
                al_equal(a, "--int-arg") or
                (
                    al_equal(a, "--file-arg") or
                    (
                        al_equal(a, "--file-arg2") or
                        (
                            al_equal(a, "--aln-file-arg") or
                            (
                                al_equal(a, "--aln-manifest") or
                                (
                                    al_equal(a, "--out") or
                                    (
                                        al_equal(a, "--out-elf") or
                                        (
                                            al_equal(a, "--out-elf-hex") or
                                            (
                                                al_equal(a, "--out-elf-raw") or
                                                (
                                                    al_equal(a, "--jit-aln") or
                                                    (
                                                        al_equal(a, "--gc-size") or
                                                        (al_equal(a, "--gc-thresh") or (al_equal(a, "-s") or al_equal(a, "--bench")))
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

# Scan compiler argv tokens after argv[0] for `--call <fn>` and rewrite `<fn>` to its direct XAO7 entrypoint.
# local
def xal_xao6_cmd_loop(args: XalStrList, rev_pfx: XalStrList) -> XalStrList:
    if (args is None):
        return None
    else:
        a = head(args)
        rest = tail(args)
        if al_equal(a, "--"):
            return None
        elif (al_equal(a, "--call") and pairp(rest)):
            x6 = xal_xao6_entry_name(head(rest))
            if al_truthy(x6):
                return append(reverse(rev_pfx), cons("--call", cons(x6, tail(rest))))
            else:
                return None
        elif (al_truthy(xal_xao6_val_flag_p(a)) and pairp(rest)):
            return xal_xao6_cmd_loop(tail(rest), cons(head(rest), cons(a, rev_pfx)))
        else:
            return xal_xao6_cmd_loop(rest, cons(a, rev_pfx))

# Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available.
def xal_xao6_cmd(cmd: XalStrList) -> XalStrList:
    if (pairp(cmd) is None):
        return None
    else:
        tail_2 = xal_xao6_cmd_loop(tail(cmd), None)
        if al_truthy(tail_2):
            return cons(head(cmd), tail_2)
        else:
            return None

# Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints.
def xal_xao6_missing_err_p(out_s: str, err_s: str) -> bool:
    return (
        al_bool((string_find(err_s, "Unknown exported function", 0) >= 0)) or
        (
            al_bool((string_find(out_s, "Unknown exported function", 0) >= 0)) or
            (
                al_bool((string_find(err_s, "Unknown --call function", 0) >= 0)) or
                al_bool((string_find(out_s, "Unknown --call function", 0) >= 0))
            )
        )
    )

# Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1.
# !caps: (!io !fs !exec)
def xal_compile_one_xao_exec(cmd: XalStrList, tmp_xao1: str):
    x6_cmd = xal_xao6_cmd(cmd)
    if (x6_cmd is None):
        return sys_exec(append(cmd, ["--raw", "--out", tmp_xao1]), "")
    else:
        r6 = sys_exec(append(x6_cmd, ["--raw", "--out", tmp_xao1]), "")
        rc6 = head(r6)
        if al_num_eq(rc6, 0):
            return r6
        elif al_truthy(xal_xao6_missing_err_p(head(tail(r6)), nth(2, r6))):
            sys_unlink(tmp_xao1)
            return sys_exec(append(cmd, ["--raw", "--out", tmp_xao1]), "")
        else:
            return r6

# Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2.
# !caps: (!io !fs !exec)
def xal_compile_one_xao_nt(cmd: XalStrList, out_xao2: str, label: str, cache_dir: str, tag: str, key: str, ts: str):
    tmp_xao1 = xal_path_join(cache_dir, (".tmp_x1_" + tag + "_" + ts + ".xao"))
    res = xal_compile_one_xao_exec(cmd, tmp_xao1)
    rc = head(res)
    out_s = head(tail(res))
    err_s = nth(2, res)
    if (not al_num_eq(rc, 0)):
        sys_unlink(tmp_xao1)
        return bytes_concat(
            [
                "Compiler failed for ",
                label,
                " (rc=",
                str(rc),
                "):\nstdout: ",
                xal_tail_str(out_s, 800),
                "\nstderr: ",
                xal_tail_str(err_s, 800)
            ]
        )
    else:
        st = sys_stat(tmp_xao1)
        if ((st is None) or (head(st) <= 0)):
            sys_unlink(tmp_xao1)
            return ("Compiler produced empty .xao for " + label)
        else:
            raw = read_file(tmp_xao1)
            if ((al_len(raw) >= 92) and al_truthy(string_eq_at(raw, 0, "XAO7"))):
                xal_decode_xao2(raw)
                if (al_truthy(sys_rename(tmp_xao1, out_xao2)) and
                    al_truthy(xal_atomic_write_ts(hmac_sha256(key, xal_mac_msg(out_xao2, raw)), xal_mac_path(out_xao2), 384, (tag + "m"), ts))):
                    return None
                else:
                    sys_unlink(tmp_xao1)
                    return ("Failed writing XAO2 for " + label)
            else:
                sys_unlink(tmp_xao1)
                obj, perr = xal_parse_xao1(raw)
                if al_truthy(perr):
                    return ("Failed parsing XAO1 for " + label + ": " + perr)
                else:
                    x2 = xal_encode_xao2(obj)
                    if al_truthy(xal_atomic_write_auth_ts(key, x2, out_xao2, 420, tag, ts)):
                        return None
                    else:
                        return ("Failed writing XAO2 for " + label)

# Compile one XAO object with a fresh nanosecond timestamp tag.
# !caps: (!io !fs !exec)
def xal_compile_one_xao(cmd: XalStrList, out_xao2: str, label: str, cache_dir: str, tag: str, key: str):
    return xal_compile_one_xao_nt(cmd, out_xao2, label, cache_dir, tag, key, str(sys_time_ns()))

# Compile job vec (7 slots): #(kind arg1 arg2 arg3 arg4 out-xao2 sort-size)
# Execute an 'iface' job: TOCTOU-verify source, run xa-xao-iface (or, when slot 3 carries phase-2 sibling
# `(xif-meta ...)` items, xa-xao-iface-with), and atomically write an HMAC-signed .xif file.
# !caps: (!io !fs !exec)
def xal_exec_iface_job_nt(job: list[Any], ts: str):
    comp = al_at(job, 1)
    src_path = al_at(job, 2)
    items = al_at(job, 3)
    meta = al_at(job, 4)
    out = al_at(job, 5)
    cdir = al_at(meta, 0)
    idx = al_at(meta, 1)
    orig_path = al_vec_get_or(meta, 3, src_path)
    source = xal_read_matching_source_notry(src_path, al_at(meta, 2))
    suffix = ("i" + str(idx) + "_" + ts + ".aln")
    src_tmp = xal_path_join(cdir, (".tmp_isrc_" + suffix))
    itm_tmp = xal_path_join(cdir, (".tmp_iitm_" + suffix))
    out_tmp = xal_path_join(cdir, (".tmp_xif_" + suffix))
    if (source is None):
        return ("Source changed during XAO build: " + orig_path)
    else:
        bytes_write_file(source, src_tmp, 420)
        if al_truthy(items):
            bytes_write_file(items, itm_tmp, 420)
        argv = (
            [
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
            if al_truthy(items)
            else [comp, "--call", "xa-xao-iface", "--aln-file-arg", src_tmp, "--raw", "--out", out_tmp]
        )
        res = sys_exec(argv, "")
        rc = head(res)
        sys_unlink(src_tmp)
        if al_truthy(items):
            sys_unlink(itm_tmp)
        if (not al_num_eq(rc, 0)):
            sys_unlink(out_tmp)
            return bytes_concat(
                [
                    "Compiler failed for ",
                    orig_path,
                    " (interface, rc=",
                    str(rc),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            )
        else:
            st = sys_stat(out_tmp)
            if ((st is None) or (head(st) <= 0)):
                sys_unlink(out_tmp)
                return ("Compiler produced empty interface for " + orig_path)
            else:
                txt = read_file(out_tmp)
                sys_unlink(out_tmp)
                _rec, perr = xal_xif_parse(txt)
                if al_truthy(perr):
                    return ("Compiler produced malformed interface for " + orig_path + ": " + perr)
                elif al_truthy(xal_atomic_write_auth_ts(al_at(job, 7), txt, out, 420, ("xif" + str(idx)), ts)):
                    return None
                else:
                    return ("Failed writing interface for " + orig_path)

# Execute an 'mexp' job: verify source and HMAC-authenticated macro prelude, run xa-xao-expand-unit, and cache .xme.
# !caps: (!io !fs !exec)
def xal_exec_mexp_job_nt(job: list[Any], ts: str):
    comp = al_at(job, 1)
    src_path = al_at(job, 2)
    pre_path = al_at(job, 3)
    meta = al_at(job, 4)
    out = al_at(job, 5)
    secret = al_at(job, 7)
    cdir = al_at(meta, 0)
    idx = al_at(meta, 1)
    src_h16 = al_at(meta, 2)
    src_sha = al_at(meta, 3)
    pre_sha = al_at(meta, 4)
    comp_key = al_at(meta, 5)
    source = xal_read_matching_source_notry(src_path, src_h16)
    pre_src = xal_read_authentic_notry(secret, pre_path)
    suffix = ("m" + str(idx) + "_" + ts + ".aln")
    src_tmp = xal_path_join(cdir, (".tmp_msrc_" + suffix))
    pre_tmp = xal_path_join(cdir, (".tmp_mpre_" + suffix))
    out_tmp = xal_path_join(cdir, (".tmp_xme_" + suffix))
    if ((source is None) or (not al_equal(xal_sha256_hex(source), src_sha))):
        return ("Source changed during XAO build: " + src_path)
    elif ((pre_src is None) or
        (not al_equal(xal_sha256_multi_hex([comp_key, "xmac2", pre_src]), pre_sha))):
        return ("Macro prelude authentication failed: " + pre_path)
    else:
        bytes_write_file(source, src_tmp, 420)
        bytes_write_file(pre_src, pre_tmp, 420)
        res = sys_exec(
            [
                comp,
                "--call",
                "xa-xao-expand-unit-xme",
                "--aln-file-arg",
                src_tmp,
                "--aln-file-arg",
                pre_tmp,
                "--arg",
                str(idx),
                "--raw",
                "--out",
                out_tmp
            ],
            ""
        )
        rc = head(res)
        sys_unlink(src_tmp)
        sys_unlink(pre_tmp)
        if (not al_num_eq(rc, 0)):
            sys_unlink(out_tmp)
            return bytes_concat(
                [
                    "Compiler failed for ",
                    src_path,
                    " (macro expansion, rc=",
                    str(rc),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            )
        else:
            st = sys_stat(out_tmp)
            if ((st is None) or (head(st) < 0)):
                sys_unlink(out_tmp)
                return ("Compiler produced no macro expansion output for " + src_path)
            else:
                txt = ("" if al_num_eq(head(st), 0) else read_file(out_tmp))
                sys_unlink(out_tmp)
                if ((xal_parse_xme_meta(txt) is None) or (not al_eq(al_at(try_parse_lisp(txt), 0), sym("ok")))):
                    return ("Compiler produced malformed macro expansion for " + src_path)
                elif al_truthy(xal_atomic_write_auth_ts(secret, txt, out, 420, ("xme" + str(idx)), ts)):
                    return None
                else:
                    return ("Failed writing macro expansion for " + src_path)

# Execute a base (_runtime/_stdlib) or user-unit XAO compilation job with TOCTOU-checked temp inputs.
# !caps: (!io !fs !exec)
def xal_exec_compile_job_xao_nt(job: list[Any], ts: str):
    kind = al_at(job, 0)
    comp = al_at(job, 1)
    out_xao2 = al_at(job, 5)
    if al_eq(kind, sym("base")):
        call_fn = al_at(job, 2)
        label = al_at(job, 3)
        cdir = al_at(job, 4)
        return xal_compile_one_xao_nt([comp, "--call", call_fn], out_xao2, label, cdir, label, al_at(job, 7), ts)
    else:
        src_path = al_at(job, 2)
        obj_id = al_at(job, 3)
        meta = al_at(job, 4)
        stem = al_at(meta, 0)
        ext_b = al_at(meta, 1)
        cdir = al_at(meta, 2)
        idx = al_at(meta, 3)
        orig_path = al_vec_get_or(meta, 5, src_path)
        mode_tag = al_vec_get_or(meta, 6, None)
        tc_mode = al_vec_get_or(meta, 7, "")
        call_fn = ("xa-compile-xao-a64" if (al_eq(mode_tag, True) or al_equal(mode_tag, "aarch64-linux")) else "xa-compile-xao-air-x64")
        source = xal_read_matching_source_notry(src_path, al_at(meta, 4))
        tag = ("u" + str(idx))
        suffix = (tag + "_" + ts + "_" + obj_id + stem + ".aln")
        ext_tmp = xal_path_join(cdir, (".tmp_ext_" + suffix))
        src_tmp = xal_path_join(cdir, (".tmp_source_" + suffix))
        tc_argv = ([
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
        ] if al_equal(tc_mode, "strict") else ([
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
        ] if al_equal(tc_mode, "notc") else [comp, "--call", call_fn, "--aln-file-arg", src_tmp, "--arg", obj_id, "--aln-file-arg", ext_tmp]))
        if (source is None):
            return ("Source changed during XAO build: " + orig_path)
        else:
            bytes_write_file(ext_b, ext_tmp, 420)
            bytes_write_file(source, src_tmp, 420)
            err = xal_compile_one_xao_nt(tc_argv, out_xao2, (stem + " (" + orig_path + ")"), cdir, tag, al_at(job, 7), ts)
            sys_unlink(ext_tmp)
            sys_unlink(src_tmp)
            return err

# Unlink any leftover temporary data or .mac sidecar files from an aborted atomic cache write.
# !caps: !fs
def xal_cleanup_atomic_tmps(out_path: str, tag: str, ts: str):
    dir = xal_path_dirname(out_path)
    base = xal_path_basename(out_path)
    mpath = xal_mac_path(out_path)
    mdir = xal_path_dirname(mpath)
    mbase = xal_path_basename(mpath)
    sys_unlink(xal_path_join(dir, (".tmp_" + tag + "_" + ts + "_" + base)))
    sys_unlink(xal_path_join(mdir, (".tmp_" + tag + "m_" + ts + "_" + mbase)))
    return None

# Clean up all temporary input/output/atomic files created by a failed or aborted compile/iface/mexp job.
# !caps: !fs
def xal_cleanup_job_tmps(job: list[Any], ts: str):
    kind = al_at(job, 0)
    out = al_at(job, 5)
    if al_eq(kind, sym("iface")):
        meta = al_at(job, 4)
        cdir = al_at(meta, 0)
        idx = al_at(meta, 1)
        suffix = ("i" + str(idx) + "_" + ts + ".aln")
        sys_unlink(xal_path_join(cdir, (".tmp_isrc_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_iitm_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_xif_" + suffix)))
        return xal_cleanup_atomic_tmps(out, ("xif" + str(idx)), ts)
    elif al_eq(kind, sym("mexp")):
        meta = al_at(job, 4)
        cdir = al_at(meta, 0)
        idx = al_at(meta, 1)
        suffix = ("m" + str(idx) + "_" + ts + ".aln")
        sys_unlink(xal_path_join(cdir, (".tmp_msrc_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_mpre_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_xme_" + suffix)))
        return xal_cleanup_atomic_tmps(out, ("xme" + str(idx)), ts)
    elif al_eq(kind, sym("base")):
        label = al_at(job, 3)
        cdir = al_at(job, 4)
        sys_unlink(xal_path_join(cdir, (".tmp_x1_" + label + "_" + ts + ".xao")))
        return xal_cleanup_atomic_tmps(out, label, ts)
    else:
        obj_id = al_at(job, 3)
        meta = al_at(job, 4)
        stem = al_at(meta, 0)
        cdir = al_at(meta, 2)
        idx = al_at(meta, 3)
        tag = ("u" + str(idx))
        suffix = (tag + "_" + ts + "_" + obj_id + stem + ".aln")
        sys_unlink(xal_path_join(cdir, (".tmp_ext_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_source_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_x1_" + tag + "_" + ts + ".xao")))
        return xal_cleanup_atomic_tmps(out, tag, ts)

# Dispatch a tagged compile job ('iface, 'mexp, 'base, or 'user) without !try.
# !caps: (!io !fs !exec)
def xal_exec_compile_job_nt(job: list[Any], ts: str):
    if al_eq(al_at(job, 0), sym("iface")):
        return xal_exec_iface_job_nt(job, ts)
    elif al_eq(al_at(job, 0), sym("mexp")):
        return xal_exec_mexp_job_nt(job, ts)
    else:
        return xal_exec_compile_job_xao_nt(job, ts)

# Run a compile job under xa-try, cleaning up all temporary files if an exception occurs.
# !caps: (!io !fs !exec !try)
def xal_exec_compile_job(job: list[Any]):
    ts = str(sys_time_ns())
    tr = xa_try((lambda : xal_exec_compile_job_nt(job, ts)))
    if al_eq(al_at(tr, 0), sym("ok")):
        return al_at(tr, 1)
    else:
        xal_cleanup_job_tmps(job, ts)
        return al_at(tr, 1)

# Actor worker loop executing compile/iface/mexp jobs under xa-try and reporting ok/err until nil shutdown.
# !caps: (!io !fs !exec !actors !try)
def xal_comp_worker_loop(parent: Pid):
    cont = (
        lambda __xar_m:
            (
                None
                if (__xar_m is None)
                else (lambda job: (
                    lambda ts:
                        (
                            lambda tr:
                                (
                                    lambda err:
                                        ((
                                            send(parent, [sym("err"), self(), err])
                                            if al_truthy(err)
                                            else send(parent, [sym("ok"), self(), None])
                                        ), True)[-1]
                                )((
                                        al_at(tr, 1)
                                        if al_eq(al_at(tr, 0), sym("ok"))
                                        else (xal_cleanup_job_tmps(job, ts), al_at(tr, 1))[-1]
                                    ))
                        )(xa_try((lambda : xal_exec_compile_job_nt(job, ts))))
                )(str(sys_time_ns())))(__xar_m)
            )
    )(recv())
    if al_truthy(cont):
        return xal_comp_worker_loop(parent)
    else:
        return None

# Coordinator loop feeding compile jobs to workers and stopping dispatch on the first error while draining in-flight jobs.
# !caps: !actors
def xal_comp_pool_loop(rem_jobs: XalVecList, pending: int, first_err):
    if (pending <= 0):
        return first_err
    else:
        msg = (
            lambda __xar_m:
                (
                    (lambda wpid, err: cons(wpid, err))(__xar_m[1], __xar_m[2])
                    if (isinstance(__xar_m, list) and len(__xar_m) == 3 and al_equal(__xar_m[0], sym("err")) and True and True)
                    else (
                        (lambda wpid, _ok: cons(wpid, None))(__xar_m[1], __xar_m[2])
                        if (isinstance(__xar_m, list) and len(__xar_m) == 3 and al_equal(__xar_m[0], sym("ok")) and True and True)
                        else None
                    )
                )
        )(recv())
        wpid = head(msg)
        nerr = (tail(msg) if (al_truthy(tail(msg)) and (first_err is None)) else first_err)
        if ((rem_jobs is None) or al_truthy(nerr)):
            send(wpid, None)
            return xal_comp_pool_loop(rem_jobs, al_wrap((pending - 1)), nerr)
        else:
            send(wpid, head(rem_jobs))
            return xal_comp_pool_loop(tail(rem_jobs), pending, nerr)

# Execute compile jobs sequentially, stopping on the first error.
# !caps: (!io !fs !exec !try)
def xal_run_compile_seq(jobs: XalVecList):
    if (jobs is None):
        return None
    else:
        err = xal_exec_compile_job(head(jobs))
        if al_truthy(err):
            return err
        else:
            return xal_run_compile_seq(tail(jobs))

# Spawn n actor workers for parallel XAO/interface/macro-expansion compilation.
# !caps: (!io !fs !exec !actors !try)
def xal_spawn_comp_workers(parent: Pid, n: int, acc: list[Pid]) -> list[Pid]:
    if (n <= 0):
        return acc
    else:
        return xal_spawn_comp_workers(parent, al_wrap((n - 1)), cons(spawn(xal_comp_worker_loop, [parent]), acc))

# Run compile jobs sequentially or across an LPT-sorted multicore actor pool.
# !caps: (!io !fs !exec !actors !try)
def xal_run_compile_jobs(jobs: XalVecList, workers: int):
    if (jobs is None):
        return None
    elif ((workers <= 1) or (tail(jobs) is None)):
        return xal_run_compile_seq(jobs)
    else:
        sorted = xal_sort_vdesc(jobs, 6)
        nw = xal_min2(workers, xal_list_len(sorted))
        pids = xal_spawn_comp_workers(self(), nw, None)
        rem, pend = xal_dispatch_init(pids, sorted, 0)
        return xal_comp_pool_loop(rem, pend, None)

# 8c. Fast Zero-Copy Direct XAO2 Loading (O(1) per file, zero actor msg copy overhead!)
# Decode cached objects in manifest order, reusing authenticated bytes from a plan-hit list or an incremental path->bytes map.
# !caps: (!fs-ro !try)
def xal_load_xao2_seq_map(key: str, paths: XalStrList, verified_raws: XalStrList, raws_map, acc: XalVecList):
    if (paths is None):
        return (reverse(acc), None)
    else:
        p = head(paths)
        raw = (head(verified_raws) if al_truthy(verified_raws) else (raws_map.get(p) if al_truthy(raws_map) else None))
        obj, err = (xal_decode_xao2_safe(raw) if al_truthy(raw) else xal_load_xao2_file(key, p))
        if al_truthy(err):
            return (None, err)
        else:
            return xal_load_xao2_seq_map(key, tail(paths), (tail(verified_raws) if al_truthy(verified_raws) else None), raws_map, cons(obj, acc))

# Decode cached objects in manifest order, reusing the authenticated bytes when a plan hit supplied them.
# !caps: (!fs-ro !try)
def xal_load_xao2_seq(key, paths, verified_raws, acc):
    return xal_load_xao2_seq_map(key, paths, verified_raws, None, acc)

# Manifest-level content-verified plan key: hashes comp-key + every (path, src-hash16)
# Return the default x86-64 binary plan cache filename (_plan_v2.bin).
def xal_plan_file_name() -> str:
    return "_plan_v2.bin"

# Return the default x86-64 binary signature cache filename (_sigs_v8.bin).
def xal_sig_file_name() -> str:
    return "_sigs_v8.bin"

# Return the target-qualified binary plan cache filename so x86-64 and AArch64 caches stay isolated.
def xal_plan_file_name_for(target) -> str:
    if ((target is None) or al_equal(target, "x86_64-linux")):
        return "_plan_v2.bin"
    else:
        return ("_plan_v2_" + target + ".bin")

# Return the target-qualified binary signature cache filename for the active target architecture.
def xal_sig_file_name_for(target) -> str:
    if ((target is None) or al_equal(target, "x86_64-linux")):
        return "_sigs_v8.bin"
    else:
        return ("_sigs_v8_" + target + ".bin")

# Single source of truth for the .xao2 cache format version; bump whenever cached object metadata changes
# meaning (CAP_CHECKED bit 9 !ffi and bit 16 did), so every pre-existing cached object and plan misses instead of being reused.
def xal_cache_format_ver() -> str:
    return "private-xao-v9"

# Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy).
def xal_compiler_cache_key(target: str, comp_bytes: str) -> str:
    return xal_hash16_multi([xal_cache_format_ver(), target, sha256(comp_bytes)])

# Derive the compiler coherence key with optional typecheck mode isolation (`""`, `"strict"`, `"notc"`).
def xal_compiler_cache_key_tc(target: str, tc_mode: str, comp_bytes: str) -> str:
    if ((tc_mode is None) or al_equal(tc_mode, "")):
        return xal_compiler_cache_key(target, comp_bytes)
    else:
        return xal_hash16_multi([xal_cache_format_ver(), target, ("tc:" + tc_mode), sha256(comp_bytes)])

# Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash.
def xal_manifest_key_loop(fstats: XalVecList, acc: XalStrList) -> str:
    if (fstats is None):
        return xal_hash16_multi(reverse(acc))
    else:
        fs = head(fstats)
        return xal_manifest_key_loop(tail(fstats), cons(al_at(fs, 4), cons(al_at(fs, 1), acc)))

# Compute the XPL2 manifest-level cache key over the scanner version, compiler key, and every source path and content hash.
def xal_manifest_key(comp_key: str, fstats: XalVecList) -> str:
    return xal_manifest_key_loop(fstats, ["xpl2", xal_sig_scanner_ver(), comp_key])

# Binary Plan Cache (_plan_v2.bin, magic "XPL2")
# Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
def xal_pack_str_list(xs: XalStrList, acc: XalStrList) -> str:
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        s = head(xs)
        return xal_pack_str_list(tail(xs), cons(s, cons(bytes_u32(al_len(s)), acc)))

# Atomically write and HMAC-sign the XPL2 manifest plan cache (_plan_v2*.bin).
# !caps: (!io !fs)
def xal_save_plan(key: str, plan_path: str, mkey: str, include_stdlib: bool, all_x2_paths: XalStrList) -> bool:
    hdr = [
        bytes_u32(xal_list_len(all_x2_paths)),
        bytes_u32((1 if al_truthy(include_stdlib) else 0)),
        mkey,
        "XPL2"
    ]
    blob = xal_pack_str_list(all_x2_paths, hdr)
    return xal_atomic_write_auth(key, blob, plan_path, 420, "plan")

# Check whether a decoded cache path string contains an embedded NUL byte.
def xal_has_nul_p(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return None
    elif al_num_eq(al_at(s, i), 0):
        return True
    else:
        return xal_has_nul_p(s, al_wrap((i + 1)), n)

# Compare a segment by length and bytes so validation never copies the path.
# local
def xal_bad_plan_segment_p(s: str, start: int, end: int) -> bool:
    width = al_wrap((end - start))
    return (
        al_bool(al_num_eq(width, 0)) or
        (
            al_bool((width <= 2)) and
            (
                al_bool(al_num_eq(al_at(s, start), 46)) and
                (al_bool(al_num_eq(width, 1)) or al_bool(al_num_eq(al_at(s, al_wrap((start + 1))), 46)))
            )
        )
    )

# Reject empty, '.', or '..' path segments by jumping from separator to separator.
# local
def xal_bad_rel_segs_p(s: str, n: int, start: int) -> bool:
    slash = bytes_find_byte(s, start, 47)
    if (slash < 0):
        return xal_bad_plan_segment_p(s, start, n)
    else:
        return al_or(
            xal_bad_plan_segment_p(s, start, slash),
            lambda: xal_bad_rel_segs_p(s, n, al_wrap((slash + 1)))
        )

# Validate plan paths without building a prefix or copying the basename out of the packed path.
# local
def xal_valid_plan_path_p(p: str, cache_dir: str) -> bool:
    pn = al_len(p)
    cn = al_len(cache_dir)
    if (al_num_eq(pn, 0) or (bytes_find_byte(p, 0, 0) >= 0)):
        return None
    elif (al_num_eq(cn, 0) or al_equal(cache_dir, ".")):
        return al_bool((not al_truthy(xal_bad_rel_segs_p(p, pn, 0))))
    else:
        start = (cn if al_num_eq(al_at(cache_dir, al_wrap((cn - 1))), 47) else al_wrap((cn + 1)))
        return (
            (
                (
                    al_bool(al_num_eq(al_at(p, al_wrap((start - 1))), 47)) and
                    (
                        al_bool((bytes_find_byte(p, start, 47) < 0)) and
                        al_bool((not al_truthy(xal_bad_plan_segment_p(p, start, pn))))
                    )
                )
                if al_truthy(string_eq_at(p, 0, cache_dir))
                else None
            )
            if (start < pn)
            else None
        )

# Decode and validate each object path, rejecting plans copied outside their original cache directory.
# Stat only while estimating parallel work; the authenticated reader handles absence on either path.
# local
# !caps: (!fs-ro !try)
def xal_dec_plan_paths(buf: str, pos: int, n: int, rem: int, cache_dir: str, acc: XalStrList, bytes_left: int):
    if (rem <= 0):
        if al_num_eq(pos, n):
            return (reverse(acc), True, al_bool(al_num_eq(bytes_left, 0)))
        else:
            return (None, None, None)
    elif (pos >= n):
        return (None, None, None)
    else:
        p, np = xal_read_str_at(buf, pos)
        if (not al_truthy(xal_valid_plan_path_p(p, cache_dir))):
            return (None, None, None)
        elif al_num_eq(bytes_left, 0):
            return xal_dec_plan_paths(buf, np, n, al_wrap((rem - 1)), cache_dir, cons(p, acc), 0)
        else:
            st = xal_stat_quiet(p)
            if (st is None):
                return (None, None, None)
            else:
                size = head(st)
                left = (0 if (size >= bytes_left) else al_wrap((bytes_left - size)))
                return xal_dec_plan_paths(buf, np, n, al_wrap((rem - 1)), cache_dir, cons(p, acc), left)

# Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification in parallel.
# !caps: (!fs-ro !actors !try)
def xal_try_load_plan_par(key, plan_path, mkey, cache_dir, workers):
    buf = xal_read_authentic(key, plan_path)
    if (buf is None):
        return (None, None, None, None)
    elif (al_len(buf) < 76):
        raise RuntimeError("Truncated _plan_v2.bin header")
    else:
        if ((al_len(buf) < 76) or (not al_truthy(string_eq_at(buf, 0, "XPL2")))):
            raise RuntimeError("Invalid _plan_v2.bin header")
        elif (not al_truthy(string_eq_at(buf, 4, mkey))):
            return (None, None, None, None)
        else:
            inc_std = al_bool((not al_num_eq(xal_read_u32_at(buf, 68), 0)))
            cnt = xal_read_u32_at(buf, 72)
            if ((cnt < 0) or (cnt > 1000000)):
                raise RuntimeError("Invalid _plan_v2.bin entry count")
            else:
                paths, ok, parallel_work = xal_dec_plan_paths(buf, 76, al_len(buf), cnt, cache_dir, None, (4194304 if ((workers > 1) and (cnt >= 16)) else 0))
                if (not al_truthy(ok)):
                    return (None, None, None, None)
                else:
                    raws, authentic = xal_read_plan_objects_par(key, paths, workers, parallel_work)
                    if al_truthy(authentic):
                        return (True, inc_std, paths, raws)
                    else:
                        return (None, None, None, None)

# Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification.
# !caps: (!fs-ro !try)
def xal_try_load_plan(key: str, plan_path: str, mkey: str, cache_dir: str):
    buf = xal_read_authentic(key, plan_path)
    if (buf is None):
        return (None, None, None, None)
    elif (al_len(buf) < 76):
        raise RuntimeError("Truncated _plan_v2.bin header")
    else:
        if ((al_len(buf) < 76) or (not al_truthy(string_eq_at(buf, 0, "XPL2")))):
            raise RuntimeError("Invalid _plan_v2.bin header")
        elif (not al_truthy(string_eq_at(buf, 4, mkey))):
            return (None, None, None, None)
        else:
            inc_std = al_bool((not al_num_eq(xal_read_u32_at(buf, 68), 0)))
            cnt = xal_read_u32_at(buf, 72)
            if ((cnt < 0) or (cnt > 1000000)):
                raise RuntimeError("Invalid _plan_v2.bin entry count")
            else:
                paths, ok, _parallel_work = xal_dec_plan_paths(buf, 76, al_len(buf), cnt, cache_dir, None, 0)
                if (not al_truthy(ok)):
                    return (None, None, None, None)
                else:
                    raws, authentic = xal_read_plan_objects(key, paths, None)
                    if al_truthy(authentic):
                        return (True, inc_std, paths, raws)
                    else:
                        return (None, None, None, None)

# Stage 1 helper: check precomputed (idx, read-path, sz, mt, h16) against sig cache keyed by orig-path
def xal_prep_sources(orig_paths: XalStrList, fstats: XalVecList, sig_cache: XalVecMap, hashes_rev: XalStrList, sizes_rev: XalIntList, hits_map: XalIdxVecMap, misses_rev: XalVecList) -> list[Any]:
    if (fstats is None):
        return [reverse(hashes_rev), reverse(sizes_rev), hits_map, reverse(misses_rev)]
    else:
        orig_p = head(orig_paths)
        fs = head(fstats)
        idx = al_at(fs, 0)
        read_p = al_at(fs, 1)
        sz = al_at(fs, 2)
        mt = al_at(fs, 3)
        h16 = al_at(fs, 4)
        sig_h16 = xal_sig_entry_hash(h16)
        ent = sig_cache.get(orig_p)
        if (al_truthy(ent) and
            al_equal(al_at(ent, 0), sz) and
            al_equal(al_at(ent, 1), mt) and
            al_equal(al_at(ent, 2), sig_h16)):
            return xal_prep_sources(tail(orig_paths), tail(fstats), sig_cache, cons(h16, hashes_rev), cons(sz, sizes_rev), map_put(hits_map, idx, ent), misses_rev)
        else:
            return xal_prep_sources(tail(orig_paths), tail(fstats), sig_cache, cons(h16, hashes_rev), cons(sz, sizes_rev), hits_map, cons([idx, read_p, sz, mt, h16, orig_p], misses_rev))

# Split manifest sources into signature-cache hits and scan misses using size, mtime, and SHA-256 hash16.
def xal_prep_all_sources(orig_paths: XalStrList, fstats: XalVecList, sig_cache: XalVecMap):
    r = xal_prep_sources(orig_paths, fstats, sig_cache, None, None, {}, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Combine signature-cache hits and newly scanned summaries in manifest order, updating the sig cache and stdlib flag.
def xal_merge_summaries(paths: XalStrList, idx: int, hit_map: XalIdxVecMap, miss_map: dict[int, Any], sig_cache: XalVecMap, sums_rev: XalVecList, has_std: bool) -> list[Any]:
    if (paths is None):
        return [reverse(sums_rev), sig_cache, has_std]
    else:
        p = head(paths)
        h = hit_map.get(idx)
        sum_2 = (h if al_truthy(h) else miss_map.get(idx))
        ncache = (sig_cache if al_truthy(h) else map_put(sig_cache, p, sum_2))
        nhstd = (has_std if al_truthy(has_std) else al_at(sum_2, 3))
        return xal_merge_summaries(tail(paths), al_wrap((idx + 1)), hit_map, miss_map, ncache, cons(sum_2, sums_rev), nhstd)

# Merge all unit signature summaries and detect whether any user file defines xa-std-parse-lisp.
def xal_merge_all_summaries(paths: XalStrList, hit_map: XalIdxVecMap, miss_map: dict[int, Any], sig_cache: XalVecMap):
    r = xal_merge_summaries(paths, 0, hit_map, miss_map, sig_cache, None, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2))

# Return the first source path whose parallel signature scan failed (e.g., source modified mid-build), or nil.
def xal_first_missing_scan(jobs: XalVecList, scans: dict[int, Any]):
    if (jobs is None):
        return None
    else:
        job = head(jobs)
        if al_truthy(scans.get(al_at(job, 0))):
            return xal_first_missing_scan(tail(jobs), scans)
        else:
            return al_vec_get_or(job, 5, al_at(job, 1))

# Advance past one packed EXPORT closure or cstring field (either local u32 offset or length-prefixed symbol).
def xal_skip_exp_field(ebin: str, pos: int) -> int:
    off = xal_read_u32_at(ebin, pos)
    if al_num_eq(off, 4294967295):
        slen = xal_read_u32_at(ebin, al_wrap((pos + 4)))
        xal_check_range(ebin, al_wrap((pos + 8)), slen, "export field")
        return al_wrap((pos + al_wrap((8 + slen))))
    else:
        return al_wrap((pos + 4))

# Seed the global function-arity map from the compiled _stdlib .xao2 object's packed EXPORT table.
def xal_seed_stdlib_sigs(ebin: str, pos: int, n: int, gmap: XalUniqIntMap) -> XalUniqIntMap:
    if (pos >= n):
        return gmap
    else:
        fn, p1 = xal_read_str_at(ebin, pos)
        p2 = xal_skip_exp_field(ebin, p1)
        p3 = xal_skip_exp_field(ebin, p2)
        ar = xal_u32_to_i32(xal_read_u32_at(ebin, p3))
        return xal_seed_stdlib_sigs(ebin, al_wrap((p3 + 4)), n, map_put(gmap, string_downcase(fn), ar))

# Merge one unit's ordered public definitions into global arity, uniqueness, and capability maps (last-def-wins).
def xal_merge_top_ord_bin(tbin: str, pos: int, n: int, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap):
    if (pos >= n):
        return (gmap, umap, cmap)
    else:
        nm, p1 = xal_read_str_at(tbin, pos)
        ar = xal_u32_to_i32(xal_read_u32_at(tbin, p1))
        return xal_merge_top_ord_bin(tbin, al_wrap((p1 + 4)), n, map_put(gmap, nm, ar), (map_del(umap, nm) if (nm in umap) else umap), (map_del(cmap, nm) if (nm in cmap) else cmap))

# Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps.
def xal_merge_all_sigs_loop(sums: XalVecList, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap):
    if (sums is None):
        return (gmap, umap, cmap)
    else:
        sum_2 = head(sums)
        tbin = al_at(sum_2, 4)
        ubin = al_at(sum_2, 8)
        cpbin = al_at(sum_2, 9)
        gm1, um1, cm1 = xal_merge_top_ord_bin(tbin, 0, al_len(tbin), gmap, umap, cmap)
        um2 = (um1 if al_num_eq(al_len(ubin), 0) else xal_unpack_u64_map_loop(ubin, 0, al_len(ubin), um1))
        cm2 = (cm1 if al_num_eq(al_len(cpbin), 0) else xal_unpack_u64_map_loop(cpbin, 0, al_len(cpbin), cm1))
        return xal_merge_all_sigs_loop(tail(sums), gm1, um2, cm2)

# Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries.
def xal_merge_all_sigs(sums: XalVecList, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap):
    return xal_merge_all_sigs_loop(sums, gmap, umap, cmap)

# Encode an extern signature entry as arity, (arity . umask), or (arity umask . cmask) depending on nonzero masks.
def xal_ext_sig_val(sym_2: str, ar: int, umap: XalIntMap, cmap: XalIntMap):
    um = (lambda u: (u if (u > 0) else 0))(al_map_get_or(umap, sym_2, 0))
    cm = (lambda c: (c if (c > 0) else 0))(al_map_get_or(cmap, sym_2, 0))
    if (cm > 0):
        return cons(ar, cons(um, cm))
    elif (um > 0):
        return cons(ar, um)
    else:
        return ar

# Resolve a unit's external candidate symbols against global signature maps into an externs alist.
def xal_collect_externs_bin(cbin: str, pos: int, n: int, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap, acc: list[XalStrAnyPair]) -> list[XalStrAnyPair]:
    if (pos >= n):
        return acc
    else:
        sym_2, npos = xal_read_str_at(cbin, pos)
        v = gmap.get(sym_2)
        if al_truthy(v):
            return xal_collect_externs_bin(cbin, npos, n, gmap, umap, cmap, cons(cons(sym_2, xal_ext_sig_val(sym_2, v, umap, cmap)), acc))
        else:
            return xal_collect_externs_bin(cbin, npos, n, gmap, umap, cmap, acc)

# Check whether any manifest unit declares external (import ...) dependencies.
def xal_any_imports_p(sums: XalVecList) -> bool:
    if (sums is None):
        return None
    elif (al_len(al_at(head(sums), 6)) > 0):
        return True
    else:
        return xal_any_imports_p(tail(sums))

# Index '<module>/<fn>' global definitions by module prefix (supporting hierarchical modules a/b/fn) for fast import extern expansion.
def xal_build_mod_sig_map_loop(keys: XalStrList, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap, msm: dict[str, list[XalStrAnyPair]]) -> dict[str, list[XalStrAnyPair]]:
    if (keys is None):
        return msm
    else:
        k = head(keys)
        sl = xal_xif_last_slash(k, 0, al_len(k), -1)
        if (sl <= 0):
            return xal_build_mod_sig_map_loop(tail(keys), gmap, umap, cmap, msm)
        else:
            mname = al_sub(k, 0, sl)
            ent = cons(k, xal_ext_sig_val(k, al_map_get_or(gmap, k, 0), umap, cmap))
            cur = al_map_get_or(msm, mname, None)
            return xal_build_mod_sig_map_loop(tail(keys), gmap, umap, cmap, map_put(msm, mname, cons(ent, cur)))

# Build the module->signatures index when at least one unit uses (import ...).
def xal_build_mod_sig_map(sums: XalVecList, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap) -> dict[str, list[XalStrAnyPair]]:
    if al_truthy(xal_any_imports_p(sums)):
        return xal_build_mod_sig_map_loop(map_keys(gmap), gmap, umap, cmap, {})
    else:
        return {}

# Build a set of a unit's own public definition names so imported module signatures never shadow self definitions.
def xal_collect_tbin_set(tbin: str, pos: int, n: int, acc: XalUniqStrSet) -> XalUniqStrSet:
    if (pos >= n):
        return acc
    else:
        nm, p1 = xal_read_str_at(tbin, pos)
        return xal_collect_tbin_set(tbin, al_wrap((p1 + 4)), n, map_put(acc, nm, True))

# Resolve a unit's candidate symbol references into a deduplicated externs HAMT map.
def xal_collect_externs_map(cbin: str, pos: int, n: int, gmap: XalIntMap, umap: XalIntMap, cmap: XalIntMap, acc: XalUniqAnyMap) -> XalUniqAnyMap:
    if (pos >= n):
        return acc
    else:
        sym_2, npos = xal_read_str_at(cbin, pos)
        v = gmap.get(sym_2)
        if al_truthy(v):
            return xal_collect_externs_map(cbin, npos, n, gmap, umap, cmap, map_put(acc, sym_2, xal_ext_sig_val(sym_2, v, umap, cmap)))
        else:
            return xal_collect_externs_map(cbin, npos, n, gmap, umap, cmap, acc)

# Add an imported module's exported signatures to a unit's externs map, skipping names defined by the unit itself.
def xal_add_mod_sigs(ents: list[XalStrAnyPair], self_sigs: XalStrSet, acc: XalUniqAnyMap) -> XalUniqAnyMap:
    if (ents is None):
        return acc
    else:
        e = head(ents)
        k = head(e)
        if (k in self_sigs):
            return xal_add_mod_sigs(tail(ents), self_sigs, acc)
        else:
            return xal_add_mod_sigs(tail(ents), self_sigs, map_put(acc, k, tail(e)))

# Expand all (import <mod>) declarations in a unit into its externs map.
def xal_collect_import_externs(ibin: str, pos: int, n: int, mod_sig_map: dict[str, list[XalStrAnyPair]], self_sigs: XalStrSet, acc: XalUniqAnyMap) -> XalUniqAnyMap:
    if (pos >= n):
        return acc
    else:
        imp_mod, npos = xal_read_str_at(ibin, pos)
        ents = al_map_get_or(mod_sig_map, imp_mod, None)
        return xal_collect_import_externs(ibin, npos, n, mod_sig_map, self_sigs, xal_add_mod_sigs(ents, self_sigs, acc))

# Convert a HAMT map into an association list over the given key list.
def xal_map_to_alist[K, V](keys: list[K], mp: dict[K, V], acc: list[tuple[K, V]]) -> list[tuple[K, V]]:
    if (keys is None):
        return acc
    else:
        key = head(keys)
        return xal_map_to_alist(tail(keys), mp, cons(cons(key, mp.get(key)), acc))

# The compiler itself derives each module's interface (`xa-xao-iface`, run once
# per distinct source+compiler and cached as an authenticated xif_<key>.xif
# file). Line protocol: "XIF1" / "T trig..." / "M <meta>" / "S <name> <ar> <stub>".
# A dependent module receives (xif-meta ..)/(xif-sig ..) items for exactly the
# sibling names it references; they are part of its object cache key, so a
# changed interface recompiles precisely the dependents that use it.
# Find the offset of the next LF byte or end-of-text in an XIF1 interface buffer.
def xal_xif_line_end(text: str, pos: int, n: int) -> int:
    nl = string_find(text, "\n", pos)
    if (nl < 0):
        return n
    else:
        return nl

# Split an XIF1 'T' trigger line on ASCII spaces and unescape each token, failing closed on malformed escapes.
def xal_xif_split_sp(s: str, i: int, n: int, start: int, acc: XalStrList):
    if (i >= n):
        if (start < n):
            u = xal_unesc_slice(s, start, n)
            if (u is None):
                return (None, "Malformed interface trigger line")
            else:
                return (reverse(cons(u, acc)), None)
        else:
            return (reverse(acc), None)
    elif al_num_eq(al_at(s, i), 32):
        if (start < i):
            u = xal_unesc_slice(s, start, i)
            if (u is None):
                return (None, "Malformed interface trigger line")
            else:
                return xal_xif_split_sp(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(u, acc))
        else:
            return xal_xif_split_sp(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc)
    else:
        return xal_xif_split_sp(s, al_wrap((i + 1)), n, start, acc)

# Reverse single-line XIF1 payload escapes (\\, \n, \r) on s[a,b), returning nil on malformed escapes or raw CR/LF.
def xal_xif_unesc_line_loop(s: str, i: int, b: int, start: int, acc: XalStrList):
    if (i >= b):
        return bytes_concat(reverse(cons(al_sub(s, start, b), acc)))
    elif (al_num_eq(al_at(s, i), 10) or al_num_eq(al_at(s, i), 13)):
        return None
    elif (not al_num_eq(al_at(s, i), 92)):
        return xal_xif_unesc_line_loop(s, al_wrap((i + 1)), b, start, acc)
    elif (al_wrap((i + 1)) >= b):
        return None
    else:
        c = al_at(s, al_wrap((i + 1)))
        rep = ("\\" if al_num_eq(c, 92) else ("\n" if al_num_eq(c, 110) else ("\r" if al_num_eq(c, 114) else None)))
        if (rep is None):
            return None
        else:
            return xal_xif_unesc_line_loop(s, al_wrap((i + 2)), b, al_wrap((i + 2)), cons(rep, cons(al_sub(s, start, i), acc)))

# Decode an escaped XIF1 'M' or 'S' payload slice, returning nil if framing escapes are malformed.
def xal_xif_unesc_line(s: str, a: int, b: int):
    if (a >= b):
        return None
    else:
        return xal_xif_unesc_line_loop(s, a, b, a, None)

# Check that xs is a proper list of non-empty strings (for validating __xa_mod_meta export/nullary/macro lists).
def xal_xif_str_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and stringp(head(xs)) and (al_len(head(xs)) > 0)):
        return xal_xif_str_list_p(tail(xs))
    else:
        return None

# Check that xs is a proper list of (non-empty-string . non-neg-int) pairs (for validating __xa_mod_meta type lists).
def xal_xif_typ_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif pairp(xs):
        e = head(xs)
        if (pairp(e) and
            stringp(head(e)) and
            (al_len(head(e)) > 0) and
            numberp(tail(e)) and
            (tail(e) >= 0)):
            return xal_xif_typ_list_p(tail(xs))
        else:
            return None
    else:
        return None

# Check the parameter list of one Wave-T9C trait method: `(("<param>" <type>) ...)`, never dotted pairs, so a
# record stays readable by the one reader every tool shares.
def xal_xif_trait_params_p(ps) -> bool:
    if (ps is None):
        return True
    elif pairp(ps):
        p = head(ps)
        if (pairp(p) and
            al_truthy(xal_xif_proper_list_p(p)) and
            al_num_eq(xal_list_len(p), 2) and
            stringp(head(p)) and
            (al_len(head(p)) > 0)):
            return xal_xif_trait_params_p(tail(ps))
        else:
            return None
    else:
        return None

# Check the optional contract slot of a trait method: a non-empty proper list of `(requires e ...)` /
# `(ensures e ...)` / `(decreases e ...)` clauses, mirroring the compiler's `xa-tr-valid-ctrs-p`.
def xal_xif_trait_ctrs_p(cs) -> bool:
    if (cs is None):
        return True
    elif pairp(cs):
        c = head(cs)
        if (pairp(c) and
            al_truthy(xal_xif_proper_list_p(c)) and
            symbolp(head(c)) and
            (not (head(c) is None)) and
            pairp(tail(c)) and
            al_truthy((
                lambda h:
                    (al_equal(h, "requires") or (al_equal(h, "ensures") or al_equal(h, "decreases")))
            )(string_downcase(str(head(c)))))):
            return xal_xif_trait_ctrs_p(tail(cs))
        else:
            return None
    else:
        return None

# Check the method list of a __xa_trait_meta record: each entry is
# `("<Method>" (("<param>" <type>) ...) <ret> ("<eff>" ...) [((requires ...) (ensures ...) ...)])` with a declared
# return type; the fifth slot carries the method's contracts to impls in sibling units.
def xal_xif_trait_methods_p(ms) -> bool:
    if (ms is None):
        return True
    elif pairp(ms):
        m = head(ms)
        if (pairp(m) and
            al_truthy(xal_xif_proper_list_p(m)) and
            (al_num_eq(xal_list_len(m), 4) or
                (al_num_eq(xal_list_len(m), 5) and
                    pairp(nth(4, m)) and
                    al_truthy(xal_xif_trait_ctrs_p(nth(4, m))))) and
            stringp(nth(0, m)) and
            (al_len(nth(0, m)) > 0) and
            al_truthy(xal_xif_trait_params_p(nth(1, m))) and
            (not (nth(2, m) is None)) and
            al_truthy(xal_xif_str_list_p(nth(3, m)))):
            return xal_xif_trait_methods_p(tail(ms))
        else:
            return None
    else:
        return None

# Check the method list of a __xa_impl_meta record: each entry is `("<method>" "<mangled>")`, pairing a trait
# method with the impl helper name the shared mangling contract gives it.
def xal_xif_impl_methods_p(ms) -> bool:
    if (ms is None):
        return True
    elif pairp(ms):
        m = head(ms)
        if (pairp(m) and
            al_truthy(xal_xif_proper_list_p(m)) and
            al_num_eq(xal_list_len(m), 2) and
            stringp(nth(0, m)) and
            (al_len(nth(0, m)) > 0) and
            stringp(nth(1, m)) and
            (al_len(nth(1, m)) > 0)):
            return xal_xif_impl_methods_p(tail(ms))
        else:
            return None
    else:
        return None

# Validate that an unescaped XIF1 'M' payload parses as one well-formed __xa_struct_meta, __xa_data_meta, __xa_data_base, __xa_type_meta, or __xa_mod_meta form.
# A __xa_type_meta record must carry its type-parameter list (effect parameters included, as "!e") in slot
# 3 with exactly `arity` entries, so a record with tparams and target swapped is rejected here rather than
# reaching the compiler's own interface validation.
def xal_xif_valid_meta_p(m: str) -> bool:
    r = try_parse_lisp(m)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return None
    else:
        fs = al_at(r, 1)
        return (
            (
                (
                    lambda f:
                        (
                            (
                                (
                                    (
                                        lambda h:
                                            ((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (xal_xif_proper_list_p(nth(3, f)) if (nth(2, f) >= 0) else None)
                                                                if (not f64p(nth(2, f)))
                                                                else None
                                                            )
                                                            if numberp(nth(2, f))
                                                            else None
                                                        )
                                                        if (al_len(nth(1, f)) > 0)
                                                        else None
                                                    )
                                                    if stringp(nth(1, f))
                                                    else None
                                                )
                                                if (xal_list_len(f) >= 4)
                                                else None
                                            ) if al_equal(h, "__xa_struct_meta") else ((
                                                (
                                                    (
                                                        (
                                                            (xal_xif_proper_list_p(nth(3, f)) if (not f64p(nth(2, f))) else None)
                                                            if numberp(nth(2, f))
                                                            else None
                                                        )
                                                        if (al_len(nth(1, f)) > 0)
                                                        else None
                                                    )
                                                    if stringp(nth(1, f))
                                                    else None
                                                )
                                                if (xal_list_len(f) >= 4)
                                                else None
                                            ) if al_equal(h, "__xa_data_meta") else ((
                                                al_bool(al_num_eq(xal_list_len(f), 3)) and
                                                (
                                                    stringp(nth(1, f)) and
                                                    (
                                                        al_bool((al_len(nth(1, f)) > 0)) and
                                                        (
                                                            numberp(nth(2, f)) and
                                                            (
                                                                al_bool((not f64p(nth(2, f)))) and
                                                                (
                                                                    al_bool((nth(2, f) >= 1000)) and
                                                                    (al_bool((nth(2, f) < 6401000)) and al_bool(al_num_eq((al_wrap((nth(2, f) - 1000)) % 64), 0)))
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            ) if al_equal(h, "__xa_data_base") else ((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        al_bool(al_num_eq(xal_list_len(nth(3, f)), nth(2, f)))
                                                                        if al_truthy(xal_xif_str_list_p(nth(3, f)))
                                                                        else None
                                                                    )
                                                                    if (nth(2, f) >= 0)
                                                                    else None
                                                                )
                                                                if (not f64p(nth(2, f)))
                                                                else None
                                                            )
                                                            if numberp(nth(2, f))
                                                            else None
                                                        )
                                                        if (al_len(nth(1, f)) > 0)
                                                        else None
                                                    )
                                                    if stringp(nth(1, f))
                                                    else None
                                                )
                                                if al_num_eq(xal_list_len(f), 5)
                                                else None
                                            ) if al_equal(h, "__xa_type_meta") else ((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (xal_xif_trait_methods_p(nth(4, f)) if pairp(nth(4, f)) else None)
                                                                            if al_truthy(xal_xif_proper_list_p(nth(4, f)))
                                                                            else None
                                                                        )
                                                                        if (al_len(nth(3, f)) > 0)
                                                                        else None
                                                                    )
                                                                    if stringp(nth(3, f))
                                                                    else None
                                                                )
                                                                if (al_len(nth(2, f)) > 0)
                                                                else None
                                                            )
                                                            if stringp(nth(2, f))
                                                            else None
                                                        )
                                                        if (al_len(nth(1, f)) > 0)
                                                        else None
                                                    )
                                                    if stringp(nth(1, f))
                                                    else None
                                                )
                                                if al_num_eq(xal_list_len(f), 5)
                                                else None
                                            ) if al_equal(h, "__xa_trait_meta") else ((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (xal_xif_impl_methods_p(nth(3, f)) if pairp(nth(3, f)) else None)
                                                                    if al_truthy(xal_xif_proper_list_p(nth(3, f)))
                                                                    else None
                                                                )
                                                                if (al_len(nth(2, f)) > 0)
                                                                else None
                                                            )
                                                            if stringp(nth(2, f))
                                                            else None
                                                        )
                                                        if (al_len(nth(1, f)) > 0)
                                                        else None
                                                    )
                                                    if stringp(nth(1, f))
                                                    else None
                                                )
                                                if al_num_eq(xal_list_len(f), 4)
                                                else None
                                            ) if al_equal(h, "__xa_impl_meta") else ((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (xal_xif_str_list_p(nth(5, f)) if al_truthy(xal_xif_str_list_p(nth(4, f))) else None)
                                                                if al_truthy(xal_xif_typ_list_p(nth(3, f)))
                                                                else None
                                                            )
                                                            if al_truthy(xal_xif_str_list_p(nth(2, f)))
                                                            else None
                                                        )
                                                        if (al_len(nth(1, f)) > 0)
                                                        else None
                                                    )
                                                    if stringp(nth(1, f))
                                                    else None
                                                )
                                                if al_num_eq(xal_list_len(f), 6)
                                                else None
                                            ) if al_equal(h, "__xa_mod_meta") else None)))))))
                                    )(string_downcase(str(head(f))))
                                    if symbolp(head(f))
                                    else None
                                )
                                if al_truthy(xal_xif_proper_list_p(f))
                                else None
                            )
                            if pairp(f)
                            else None
                        )
                )(head(fs))
                if (tail(fs) is None)
                else None
            )
            if pairp(fs)
            else None
        )

# Check that xs is a proper list of non-nil symbols (generic/effect-polymorphic def header params).
def xal_xif_sym_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and symbolp(head(xs)) and (not (head(xs) is None))):
        return xal_xif_sym_list_p(tail(xs))
    else:
        return None

# Check one def header type-parameter entry: a bare `a`/`!e` symbol or a Wave-T9C `(a Trait ...)` constraint.
def xal_xif_hdr_tparam_p(x) -> bool:
    return (
        True
        if (symbolp(x) and (not (x is None)))
        else (
            (
                (xal_xif_sym_list_p(x) if pairp(tail(x)) else None)
                if al_truthy(xal_xif_proper_list_p(x))
                else None
            )
            if pairp(x)
            else None
        )
    )

# Check a def header's type-parameter list, accepting trait-constrained entries beside plain tparams.
def xal_xif_hdr_tparam_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(xal_xif_hdr_tparam_p(head(xs)))):
        return xal_xif_hdr_tparam_list_p(tail(xs))
    else:
        return None

# Check that xs is a proper nil-terminated list (rejecting dotted tails on XIF1 stubs).
def xal_xif_proper_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif pairp(xs):
        return xal_xif_proper_list_p(tail(xs))
    else:
        return None

# Count bound parameters in an XIF1 stub parameter list, excluding the `&rest` variadic marker.
def xal_xif_param_count(ps, acc: int) -> int:
    if (ps is None):
        return acc
    elif (symbolp(head(ps)) and
        (not (head(ps) is None)) and
        al_equal(string_downcase(str(head(ps))), "&rest")):
        return xal_xif_param_count(tail(ps), acc)
    else:
        return xal_xif_param_count(tail(ps), al_wrap((acc + 1)))

# Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name, with optional expected arity (`< 0` skips arity match).
def xal_xif_valid_stub_ar_p(name: str, ar: int, stub: str) -> bool:
    r = try_parse_lisp(stub)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return None
    else:
        fs = al_at(r, 1)
        return (
            (
                (
                    lambda f:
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
                                                                lambda hdr:
                                                                    (al_equal(string_downcase(str(hdr)), string_downcase(name)) if (symbolp(hdr) and (not (hdr is None))) else (al_equal(string_downcase(str(head(hdr))), string_downcase(name)) if (pairp(hdr) and
                                                                        symbolp(head(hdr)) and
                                                                        (not (head(hdr) is None)) and
                                                                        pairp(tail(hdr)) and
                                                                        al_truthy(xal_xif_hdr_tparam_list_p(tail(hdr)))) else None))
                                                            )(nth(1, f))
                                                            if ((ar < 0) or al_num_eq(xal_xif_param_count(nth(2, f), 0), ar))
                                                            else None
                                                        )
                                                        if al_truthy(xal_xif_proper_list_p(nth(2, f)))
                                                        else None
                                                    )
                                                    if pairp(tail(tail(tail(f))))
                                                    else None
                                                )
                                                if pairp(tail(tail(f)))
                                                else None
                                            )
                                            if pairp(tail(f))
                                            else None
                                        )
                                        if al_truthy((lambda h: (al_equal(h, "def") or al_equal(h, "defun")))(string_downcase(str(head(f)))))
                                        else None
                                    )
                                    if symbolp(head(f))
                                    else None
                                )
                                if al_truthy(xal_xif_proper_list_p(f))
                                else None
                            )
                            if pairp(f)
                            else None
                        )
                )(head(fs))
                if (tail(fs) is None)
                else None
            )
            if pairp(fs)
            else None
        )

# Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name with proper parameter list.
def xal_xif_valid_stub_p(name: str, stub: str) -> bool:
    return xal_xif_valid_stub_ar_p(name, -1, stub)

# S line body "name arity stub": returns (vec name arity stub-text) or nil
def xal_xif_parse_sig(body: str):
    n = al_len(body)
    s1 = string_find(body, " ", 0)
    if (s1 <= 0):
        return None
    else:
        s2 = string_find(body, " ", al_wrap((s1 + 1)))
        if (s2 <= al_wrap((s1 + 1))):
            return None
        elif (not al_truthy(xal_is_int_slice(body, al_wrap((s1 + 1)), s2))):
            return None
        else:
            nm = xal_unesc_slice(body, 0, s1)
            stub = xal_xif_unesc_line(body, al_wrap((s2 + 1)), n)
            if ((nm is None) or (stub is None)):
                return None
            else:
                ar, ok = xal_parse_int_slice(body, al_wrap((s1 + 1)), s2)
                if (al_truthy(ok) and (ar >= 0) and al_truthy(xal_xif_valid_stub_ar_p(nm, ar, stub))):
                    return [nm, ar, stub]
                else:
                    return None

# Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order.
def xal_xif_parse_loop(text: str, pos: int, n: int, seen_t: bool, trigs: XalStrList, metas: XalStrList, sigs: XalVecList):
    if (pos >= n):
        return ([trigs, reverse(metas), reverse(sigs)], None)
    else:
        e = xal_xif_line_end(text, pos, n)
        nxt = al_wrap((e + 1))
        if al_num_eq(e, pos):
            return xal_xif_parse_loop(text, nxt, n, seen_t, trigs, metas, sigs)
        else:
            c = al_at(text, pos)
            if ((al_wrap((e - pos)) > 1) and al_num_eq(al_at(text, al_wrap((pos + 1))), 32)):
                if al_num_eq(c, 84):
                    if al_truthy(seen_t):
                        return (None, "Duplicate interface trigger line")
                    else:
                        ts, terr = xal_xif_split_sp(text, al_wrap((pos + 2)), e, al_wrap((pos + 2)), None)
                        if al_truthy(terr):
                            return (None, terr)
                        else:
                            return xal_xif_parse_loop(text, nxt, n, True, ts, metas, sigs)
                elif al_num_eq(c, 77):
                    m = xal_xif_unesc_line(text, al_wrap((pos + 2)), e)
                    if (al_truthy(m) and al_truthy(xal_xif_valid_meta_p(m))):
                        return xal_xif_parse_loop(text, nxt, n, seen_t, trigs, cons(m, metas), sigs)
                    else:
                        return (None, "Malformed interface metadata line")
                elif al_num_eq(c, 83):
                    sg = xal_xif_parse_sig(al_sub(text, al_wrap((pos + 2)), e))
                    if al_truthy(sg):
                        return xal_xif_parse_loop(text, nxt, n, seen_t, trigs, metas, cons(sg, sigs))
                    else:
                        return (None, "Malformed interface signature line")
                else:
                    return (None, "Unknown interface line")
            elif (al_num_eq(c, 84) and al_num_eq(al_wrap((e - pos)), 1)):
                if al_truthy(seen_t):
                    return (None, "Duplicate interface trigger line")
                else:
                    return xal_xif_parse_loop(text, nxt, n, True, None, metas, sigs)
            else:
                return (None, "Unknown interface line")

# Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures.
def xal_xif_parse(text: str):
    if (not al_truthy(string_eq_at(text, 0, "XIF1\n"))):
        return (None, "Invalid interface header")
    else:
        return xal_xif_parse_loop(text, 5, al_len(text), None, None, None, None)

# Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file.
def xal_xif_path(cache_dir: str, comp_key: str, h16: str) -> str:
    return xal_path_join(cache_dir, ("xif_" + xal_hash16_multi([comp_key, "xif5", h16]) + ".xif"))

# Check whether a byte is a true parse-lisp delimiter (whitespace 9/10/13/32 or syntax delimiters).
def xal_prescan_delim_p(c: int) -> bool:
    return (
        al_bool(al_num_eq(c, 32)) or
        (
            al_bool(al_num_eq(c, 10)) or
            (
                al_bool(al_num_eq(c, 9)) or
                (
                    al_bool(al_num_eq(c, 13)) or
                    (
                        al_bool(al_num_eq(c, 40)) or
                        (
                            al_bool(al_num_eq(c, 41)) or
                            (
                                al_bool(al_num_eq(c, 59)) or
                                (
                                    al_bool(al_num_eq(c, 34)) or
                                    (al_bool(al_num_eq(c, 39)) or (al_bool(al_num_eq(c, 44)) or al_bool(al_num_eq(c, 96))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Scan end index of an unescaped Lisp atom token starting at i, stopping on true parse-lisp delimiters, escapes, or non-WS control bytes.
def xal_prescan_atom_end(s: str, i: int, n: int) -> int:
    if (i >= n):
        return i
    else:
        c = al_at(s, i)
        if (al_truthy(xal_prescan_delim_p(c)) or (c < 32) or al_num_eq(c, 124) or al_num_eq(c, 92)):
            return i
        else:
            return xal_prescan_atom_end(s, al_wrap((i + 1)), n)

# Test whether a top-level form head keyword requires XIF1 interface extraction.
def xal_iface_head_kw_p(tok: str) -> bool:
    return (
        al_equal(tok, "defmacro") or
        (
            al_equal(tok, "module") or
            (
                al_equal(tok, "struct") or
                (
                    al_equal(tok, "defstruct") or
                    (
                        al_equal(tok, "data") or
                        (
                            al_equal(tok, "trait") or
                            (
                                al_equal(tok, "impl") or
                                (al_equal(tok, "type") or (al_equal(tok, "extern-c") or al_equal(tok, "export-c")))
                            )
                        )
                    )
                )
            )
        )
    )

# Conservatively scan source text to test whether xa-xao-iface could emit any non-empty triggers, metas, or sigs.
def xal_unit_may_have_iface_loop(s: str, i: int, n: int, depth: int, hst: int) -> bool:
    if (i >= n):
        return al_bool((not al_num_eq(depth, 0)))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 10) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xal_unit_may_have_iface_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, hst)
        elif (c < 32):
            return True
        elif al_num_eq(c, 59):
            nl = bytes_find_byte(s, al_wrap((i + 1)), 10)
            return xal_unit_may_have_iface_loop(s, (n if (nl < 0) else al_wrap((nl + 1))), n, depth, hst)
        elif al_num_eq(c, 34):
            if ((hst >= 1) and (hst <= 4)):
                return True
            else:
                return xal_unit_may_have_iface_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, depth, (0 if (al_num_eq(hst, 5) or al_num_eq(hst, 6)) else hst))
        elif al_num_eq(c, 124):
            if ((hst >= 1) and (hst <= 6)):
                return True
            else:
                res = xal_mac_scan_bar(s, al_wrap((i + 1)), n, 0, True)
                if al_truthy(head(res)):
                    return True
                else:
                    return xal_unit_may_have_iface_loop(s, tail(res), n, depth, 0)
        elif al_num_eq(c, 92):
            if ((hst >= 1) and (hst <= 6)):
                return True
            else:
                return xal_unit_may_have_iface_loop(s, bytes_scan_atom(s, al_wrap((i + 1))), n, depth, 0)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96) or al_num_eq(c, 44)):
            if ((hst >= 1) and (hst <= 4)):
                return True
            else:
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, depth, 0)
        elif (al_num_eq(c, 35) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 40)):
            if ((hst >= 1) and (hst <= 4)):
                return True
            else:
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, depth, 0)
        elif al_num_eq(c, 40):
            if al_num_eq(depth, 0):
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 1, 1)
            elif al_num_eq(hst, 1):
                return True
            elif al_num_eq(hst, 2):
                return True
            elif al_num_eq(hst, 3):
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 4)
            elif al_num_eq(hst, 4):
                return True
            elif al_num_eq(hst, 5):
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 6)
            else:
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 0)
        elif al_num_eq(c, 41):
            if (depth <= 0):
                return True
            elif (al_num_eq(depth, 2) and al_num_eq(hst, 4)):
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 1, 5)
            elif al_num_eq(depth, 1):
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 0, 0)
            else:
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), 0)
        else:
            e = bytes_scan_atom(s, al_wrap((i + 1)))
            if ((al_num_eq(c, 100) or al_num_eq(c, 68)) and al_truthy(xal_mac_match_at_p(s, i, n))):
                return True
            elif (al_num_eq(al_wrap((e - i)), 6) and
                (al_num_eq(c, 118) or al_num_eq(c, 86)) and
                al_equal(string_downcase(al_sub(s, i, e)), "values")):
                return True
            elif al_num_eq(hst, 1):
                tok = string_downcase(al_sub(s, i, e))
                if al_truthy(xal_iface_head_kw_p(tok)):
                    return True
                elif (al_equal(tok, "def") or al_equal(tok, "defun")):
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 2)
                else:
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 0)
            elif al_num_eq(hst, 2):
                return xal_unit_may_have_iface_loop(s, e, n, depth, 3)
            elif al_num_eq(hst, 3):
                if al_equal(string_downcase(al_sub(s, i, e)), "nil"):
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 5)
                else:
                    return True
            elif al_num_eq(hst, 4):
                if al_num_eq(c, 33):
                    return True
                else:
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 4)
            elif al_num_eq(hst, 5):
                if ((al_num_eq(al_wrap((e - i)), 2) and
                        al_num_eq(c, 45) and
                        al_num_eq(al_at(s, al_wrap((i + 1))), 62)) or
                    (al_num_eq(c, 33) and (al_wrap((e - i)) >= 2))):
                    return True
                else:
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 0)
            elif al_num_eq(hst, 6):
                if (al_num_eq(c, 33) and (al_wrap((e - i)) >= 2)):
                    return True
                else:
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 0)
            else:
                return xal_unit_may_have_iface_loop(s, e, n, depth, 0)

# Conservative fast check deciding whether a unit's source may have a non-empty XIF1 interface.
def xal_unit_may_have_iface_p(src) -> bool:
    if (src is None):
        return True
    else:
        n = al_len(src)
        return xal_unit_may_have_iface_loop(src, xal_skip_shebang(src, n), n, 0, 0)

# Append a length-prefixed token onto the XIF header fingerprint accumulator.
def xal_xif_push_tok(acc, tok):
    return cons(tok, cons(bytes_u32(al_len(tok)), acc))

# Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/type/module/export/import + def/defun headers & caps),
# skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
# A bare `&rest` parameter marker counts as interface, even with no typed parameter and no return type: the
# marker is what tells a dependent unit to pack its call sites, so a unit that gains or loses one must
# produce a different header key instead of being written off as interface-free.
# Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def header start, 5=def params start,
# 6=def params body, 7=after def params (expect -> or !cap or skip), 8=return-type start, 9=return-type list body,
# 10=after return-type (expect !cap or skip), 11=tentative cap list start, 12=generic def header body, 13=cap list body.
def xal_iface_hdr_loop(s, i, n, depth, bdepth, mode, may_if, acc):
    if (i >= n):
        if (al_num_eq(depth, 0) and al_num_eq(bdepth, 0)):
            return ((xal_hash16(bytes_concat(reverse(acc))) if al_truthy(may_if) else ""), may_if)
        else:
            return (None, True)
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 10) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xal_iface_hdr_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, bdepth, mode, may_if, acc)
        elif (c < 32):
            return (None, True)
        elif al_num_eq(c, 59):
            nl = bytes_find_byte(s, al_wrap((i + 1)), 10)
            return xal_iface_hdr_loop(s, (n if (nl < 0) else al_wrap((nl + 1))), n, depth, bdepth, mode, may_if, acc)
        elif (al_num_eq(c, 124) or al_num_eq(c, 92)):
            return (None, True)
        elif al_num_eq(c, 34):
            ni = xal_mac_skip_str(s, al_wrap((i + 1)), n)
            if al_num_eq(depth, bdepth):
                return (None, True)
            elif (al_num_eq(mode, 1) or
                al_num_eq(mode, 3) or
                al_num_eq(mode, 4) or
                al_num_eq(mode, 5) or
                al_num_eq(mode, 12) or
                al_num_eq(mode, 13)):
                return (None, True)
            elif (al_num_eq(mode, 2) or al_num_eq(mode, 6) or al_num_eq(mode, 9)):
                return xal_iface_hdr_loop(s, ni, n, depth, bdepth, mode, may_if, xal_xif_push_tok(acc, al_sub(s, i, ni)))
            elif al_num_eq(mode, 8):
                return xal_iface_hdr_loop(s, ni, n, depth, bdepth, 10, True, xal_xif_push_tok(acc, al_sub(s, i, ni)))
            else:
                return xal_iface_hdr_loop(s, ni, n, depth, bdepth, 0, may_if, acc)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96) or al_num_eq(c, 44)):
            if al_num_eq(depth, bdepth):
                return (None, True)
            elif (al_num_eq(mode, 1) or
                al_num_eq(mode, 3) or
                al_num_eq(mode, 4) or
                al_num_eq(mode, 5) or
                al_num_eq(mode, 8) or
                al_num_eq(mode, 12) or
                al_num_eq(mode, 13)):
                return (None, True)
            elif (al_num_eq(mode, 2) or al_num_eq(mode, 6) or al_num_eq(mode, 9)):
                ni = (
                    al_wrap((i + 2))
                    if (al_num_eq(c, 44) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 64))
                    else al_wrap((i + 1))
                )
                return xal_iface_hdr_loop(s, ni, n, depth, bdepth, mode, may_if, xal_xif_push_tok(acc, al_sub(s, i, ni)))
            else:
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, depth, bdepth, 0, may_if, acc)
        elif (al_num_eq(c, 35) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 40)):
            if (al_num_eq(depth, bdepth) or
                al_num_eq(mode, 1) or
                al_num_eq(mode, 2) or
                al_num_eq(mode, 3) or
                al_num_eq(mode, 4) or
                al_num_eq(mode, 5) or
                al_num_eq(mode, 6) or
                al_num_eq(mode, 8) or
                al_num_eq(mode, 9) or
                al_num_eq(mode, 12) or
                al_num_eq(mode, 13)):
                return (None, True)
            else:
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, depth, bdepth, 0, may_if, acc)
        elif al_num_eq(c, 40):
            if al_num_eq(depth, bdepth):
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 1, may_if, acc)
            elif (al_num_eq(mode, 1) or al_num_eq(mode, 3) or al_num_eq(mode, 12) or al_num_eq(mode, 13)):
                return (None, True)
            elif al_num_eq(mode, 4):
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 12, True, xal_xif_push_tok(acc, "("))
            elif al_num_eq(mode, 2):
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 2, may_if, xal_xif_push_tok(acc, "("))
            elif al_num_eq(mode, 5):
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 6, may_if, xal_xif_push_tok(acc, "("))
            elif al_num_eq(mode, 6):
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 6, True, xal_xif_push_tok(acc, "("))
            elif (al_num_eq(mode, 7) or al_num_eq(mode, 10)):
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 11, may_if, acc)
            elif (al_num_eq(mode, 8) or al_num_eq(mode, 9)):
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 9, True, xal_xif_push_tok(acc, "("))
            else:
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 0, may_if, acc)
        elif al_num_eq(c, 41):
            if (depth <= 0):
                return (None, True)
            elif (al_num_eq(depth, 1) and al_num_eq(bdepth, 1)):
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, 0, 0, 0, may_if, xal_xif_push_tok(acc, ")mod"))
            elif (al_num_eq(mode, 1) or
                al_num_eq(mode, 3) or
                al_num_eq(mode, 4) or
                al_num_eq(mode, 5) or
                al_num_eq(mode, 8)):
                return (None, True)
            elif al_num_eq(mode, 12):
                nd = al_wrap((depth - 1))
                if al_num_eq(nd, al_wrap((bdepth + 1))):
                    return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 5, True, xal_xif_push_tok(acc, ")"))
                else:
                    return (None, True)
            elif al_num_eq(mode, 13):
                nd = al_wrap((depth - 1))
                if al_num_eq(nd, al_wrap((bdepth + 1))):
                    return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 0, True, xal_xif_push_tok(acc, ")!cap"))
                else:
                    return (None, True)
            elif al_num_eq(mode, 2):
                nd = al_wrap((depth - 1))
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, (0 if al_num_eq(nd, bdepth) else 2), may_if, xal_xif_push_tok(acc, ")"))
            elif al_num_eq(mode, 6):
                nd = al_wrap((depth - 1))
                if al_num_eq(nd, al_wrap((bdepth + 1))):
                    return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 7, may_if, xal_xif_push_tok(acc, ")"))
                else:
                    return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 6, may_if, xal_xif_push_tok(acc, ")"))
            elif al_num_eq(mode, 9):
                nd = al_wrap((depth - 1))
                if al_num_eq(nd, al_wrap((bdepth + 1))):
                    return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 10, may_if, xal_xif_push_tok(acc, ")"))
                else:
                    return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 9, may_if, xal_xif_push_tok(acc, ")"))
            else:
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), bdepth, 0, may_if, acc)
        else:
            e = xal_prescan_atom_end(s, i, n)
            if ((e < n) and
                (al_num_eq(al_at(s, e), 124) or
                    al_num_eq(al_at(s, e), 92) or
                    ((al_at(s, e) < 32) and
                        (not (al_num_eq(al_at(s, e), 9) or al_num_eq(al_at(s, e), 10) or al_num_eq(al_at(s, e), 13)))))):
                return (None, True)
            elif ((al_num_eq(c, 100) or al_num_eq(c, 68)) and al_truthy(xal_mac_match_at_p(s, i, n))):
                return (None, True)
            elif (al_num_eq(al_wrap((e - i)), 6) and
                (al_num_eq(c, 118) or al_num_eq(c, 86)) and
                al_equal(string_downcase(al_sub(s, i, e)), "values")):
                return (None, True)
            elif al_num_eq(depth, bdepth):
                return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
            elif al_num_eq(mode, 1):
                tok = string_downcase(al_sub(s, i, e))
                if al_equal(tok, "defmacro"):
                    return (None, True)
                elif (al_equal(tok, "struct") or
                    al_equal(tok, "defstruct") or
                    al_equal(tok, "data") or
                    al_equal(tok, "type") or
                    al_equal(tok, "export") or
                    al_equal(tok, "import") or
                    al_equal(tok, "extern-c") or
                    al_equal(tok, "export-c") or
                    al_equal(tok, "trait") or
                    al_equal(tok, "impl")):
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 2, True, xal_xif_push_tok(xal_xif_push_tok(acc, "("), tok))
                elif al_equal(tok, "module"):
                    if (bdepth > 0):
                        return (None, True)
                    else:
                        return xal_iface_hdr_loop(s, e, n, depth, bdepth, 3, True, xal_xif_push_tok(xal_xif_push_tok(acc, "("), tok))
                elif (al_equal(tok, "def") or al_equal(tok, "defun")):
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 4, may_if, xal_xif_push_tok(xal_xif_push_tok(acc, "("), "def"))
                else:
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
            elif al_num_eq(mode, 2):
                return xal_iface_hdr_loop(s, e, n, depth, bdepth, 2, may_if, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
            elif al_num_eq(mode, 3):
                return xal_iface_hdr_loop(s, e, n, depth, 1, 0, True, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
            elif al_num_eq(mode, 4):
                return xal_iface_hdr_loop(s, e, n, depth, bdepth, 5, may_if, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
            elif al_num_eq(mode, 5):
                tok = string_downcase(al_sub(s, i, e))
                if al_equal(tok, "nil"):
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 7, may_if, xal_xif_push_tok(acc, "nil"))
                else:
                    return (None, True)
            elif al_num_eq(mode, 6):
                ptok = string_downcase(al_sub(s, i, e))
                return xal_iface_hdr_loop(s, e, n, depth, bdepth, 6, (may_if if al_truthy(may_if) else (al_bool(al_num_eq(c, 33)) or al_equal(ptok, "&rest"))), xal_xif_push_tok(acc, ptok))
            elif al_num_eq(mode, 7):
                if (al_num_eq(al_wrap((e - i)), 2) and
                    al_num_eq(c, 45) and
                    al_num_eq(al_at(s, al_wrap((i + 1))), 62)):
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 8, True, xal_xif_push_tok(acc, "->"))
                elif (al_num_eq(c, 33) and (al_wrap((e - i)) >= 2)):
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, True, xal_xif_push_tok(acc, ("!cap:" + string_downcase(al_sub(s, i, e)))))
                else:
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
            elif al_num_eq(mode, 8):
                return xal_iface_hdr_loop(s, e, n, depth, bdepth, 10, True, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
            elif al_num_eq(mode, 9):
                return xal_iface_hdr_loop(s, e, n, depth, bdepth, 9, True, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
            elif al_num_eq(mode, 10):
                if (al_num_eq(c, 33) and (al_wrap((e - i)) >= 2)):
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, True, xal_xif_push_tok(acc, ("!cap:" + string_downcase(al_sub(s, i, e)))))
                else:
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
            elif al_num_eq(mode, 11):
                if (al_num_eq(c, 33) and (al_wrap((e - i)) >= 2)):
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 13, True, xal_xif_push_tok(xal_xif_push_tok(acc, "(!cap"), string_downcase(al_sub(s, i, e))))
                else:
                    return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
            elif al_num_eq(mode, 12):
                return xal_iface_hdr_loop(s, e, n, depth, bdepth, 12, True, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
            elif al_num_eq(mode, 13):
                return xal_iface_hdr_loop(s, e, n, depth, bdepth, 13, True, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
            else:
                return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)

# Compute a conservative XIF1 header cache key (falling back to full-h16 on defmacro/escapes) plus may-have-iface flag.
def xal_iface_header_key(src, full_h16):
    if (src is None):
        return (full_h16, True)
    else:
        n = al_len(src)
        hdr_h16, may_if = xal_iface_hdr_loop(src, xal_skip_shebang(src, n), n, 0, 0, 0, None, None)
        if (not al_truthy(may_if)):
            return ("", None)
        elif (hdr_h16 is None):
            return (full_h16, True)
        else:
            return (hdr_h16, True)

# Probe HMAC-authenticated .xif interface files (using header-key to skip body-only edits and keeping hit bytes) and enqueue 'iface' jobs for misses.
# !caps: (!fs-ro !try)
def xal_xif_collect_loop_with(orig_paths, paths, hashes, sizes, idx, comp_key, cache_dir, compiler_bin, secret, src_map, jobs_rev, out_rev):
    if (paths is None):
        return (reverse(jobs_rev), reverse(out_rev))
    else:
        p = head(paths)
        h16 = head(hashes)
        cached_src = (src_map.get(idx) if al_truthy(src_map) else None)
        src = (cached_src if al_truthy(cached_src) else xal_read_matching_source(p, h16))
        xif_key, may_if = xal_iface_header_key(src, h16)
        if ((not (src is None)) and (not al_truthy(may_if))):
            return xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, jobs_rev, cons(None, out_rev))
        else:
            xp = xal_xif_path(cache_dir, comp_key, xif_key)
            txt = xal_read_authentic(secret, xp)
            if al_truthy(txt):
                return xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, jobs_rev, cons(cons(sym("hit"), txt), out_rev))
            else:
                job = [
                    sym("iface"),
                    compiler_bin,
                    p,
                    None,
                    [cache_dir, idx, h16, head(orig_paths)],
                    xp,
                    head(sizes),
                    secret
                ]
                return xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, cons(job, jobs_rev), cons(cons(sym("miss"), xp), out_rev))

# Probe HMAC-authenticated .xif interface files (skipping provably empty interfaces) and enqueue 'iface' jobs for misses.
# !caps: (!fs-ro !try)
def xal_xif_collect_loop(orig_paths, paths, hashes, sizes, idx, comp_key, cache_dir, compiler_bin, secret, jobs_rev, out_rev):
    return xal_xif_collect_loop_with(orig_paths, paths, hashes, sizes, idx, comp_key, cache_dir, compiler_bin, secret, None, jobs_rev, out_rev)

# Authenticate and parse every unit's .xif interface file (reusing already-authenticated hit bytes) into an index->interface map.
# !caps: (!fs-ro !try)
def xal_xif_load_all(xps, secret, idx, acc):
    if (xps is None):
        return (acc, None)
    else:
        xp = head(xps)
        if (xp is None):
            return xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, [None, None, None]))
        elif (pairp(xp) and al_eq(head(xp), sym("hit"))):
            rec, perr = xal_xif_parse(tail(xp))
            if al_truthy(perr):
                return (None, (perr + ": cached interface"))
            else:
                return xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, rec))
        else:
            path = (tail(xp) if pairp(xp) else xp)
            txt = xal_read_authentic(secret, path)
            if (txt is None):
                return (None, ("Cannot read module interface: " + path))
            else:
                rec, perr = xal_xif_parse(txt)
                if al_truthy(perr):
                    return (None, (perr + ": " + path))
                else:
                    return xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, rec))

# Test whether `s` occurs in a list of strings (used to skip a generic struct/data's own type parameters).
def xal_xif_str_in_list(s: str, xs) -> bool:
    if (not pairp(xs)):
        return None
    elif (stringp(head(xs)) and al_equal(s, head(xs))):
        return True
    else:
        return xal_xif_str_in_list(s, tail(xs))

# Test whether trigger owner list `idxs` includes any sibling unit index other than `self`.
def xal_xif_has_sib_idx(idxs: XalIntList, self: int) -> bool:
    if (idxs is None):
        return None
    elif (not al_num_eq(head(idxs), self)):
        return True
    else:
        return xal_xif_has_sib_idx(tail(idxs), self)

# Test whether any non-type-parameter symbol in `syms` triggers a sibling unit's metas in `tmap`.
def xal_xif_syms_hit_sib(syms: XalStrList, tparams, self: int, tmap: dict[str, XalIntList]) -> bool:
    if (syms is None):
        return None
    else:
        tok = head(syms)
        if ((not al_truthy(xal_xif_str_in_list(tok, tparams))) and
            al_truthy(xal_xif_has_sib_idx(xal_xif_trig_idxs(tok, tmap), self))):
            return True
        else:
            return xal_xif_syms_hit_sib(tail(syms), tparams, self, tmap)

# Find the byte index of the last `/` in `s` (or -1 when absent) to derive generated constructor names.
def xal_xif_last_slash(s: str, i: int, n: int, last: int) -> int:
    if (i >= n):
        return last
    else:
        return xal_xif_last_slash(s, al_wrap((i + 1)), n, (i if al_num_eq(al_at(s, i), 47) else last))

# Derive the generated constructor name (`make-<s>` or `<mod>/make-<s>`) for struct name `nstr`.
def xal_xif_struct_ctor_name(nstr: str) -> str:
    sl = xal_xif_last_slash(nstr, 0, al_len(nstr), -1)
    if (sl < 0):
        return ("make-" + nstr)
    else:
        return (al_sub(nstr, 0, al_wrap((sl + 1))) + "make-" + al_sub(nstr, al_wrap((sl + 1)), al_len(nstr)))

# Find the 2-arity constructor stub text for `ctor` in a unit's parsed XIF1 `S` records, or nil.
def xal_xif_find_ctor2_stub(sigs: XalVecList, ctor: str):
    if (sigs is None):
        return None
    else:
        sg = head(sigs)
        if (al_equal(al_at(sg, 0), ctor) and al_num_eq(al_at(sg, 1), 2)):
            return al_at(sg, 2)
        else:
            return xal_xif_find_ctor2_stub(tail(sigs), ctor)

# Detect a 1-field struct `(struct S (x T))` that phase 1 misparsed as 2 untyped fields because `T` is a sibling type:
# its generated 2-arg constructor stub `(def make-s (x t) ...)` carries the candidate type name `t` as its 2nd param.
def xal_xif_one_field_hit_sib(nstr: str, sigs: XalVecList, tparams, self: int, tmap: dict[str, XalIntList]) -> bool:
    stub = xal_xif_find_ctor2_stub(sigs, xal_xif_struct_ctor_name(nstr))
    if (stub is None):
        return None
    else:
        r = try_parse_lisp(stub)
        if (not al_eq(al_at(r, 0), sym("ok"))):
            return None
        else:
            fs = al_at(r, 1)
            f = (head(fs) if pairp(fs) else None)
            ps = (nth(2, f) if (pairp(f) and pairp(tail(f)) and pairp(tail(tail(f)))) else None)
            p2 = (head(tail(ps)) if (pairp(ps) and pairp(tail(ps))) else None)
            if (symbolp(p2) and (not (p2 is None))):
                tok = string_downcase(str(p2))
                return (
                    xal_xif_has_sib_idx(xal_xif_trig_idxs(tok, tmap), self)
                    if (not al_truthy(xal_xif_str_in_list(tok, tparams)))
                    else None
                )
            else:
                return None

# Test whether one `__xa_struct_meta` or `__xa_data_meta` string references any sibling meta trigger in `tmap`.
def xal_xif_sd_meta_needs_p(m: str, sigs: XalVecList, self: int, tmap: dict[str, XalIntList]) -> bool:
    if al_truthy(string_eq_at(m, 0, "(__xa_struct_meta")):
        r = try_parse_lisp(m)
        if (not al_eq(al_at(r, 0), sym("ok"))):
            return True
        else:
            fs = al_at(r, 1)
            f = (head(fs) if pairp(fs) else None)
            nstr = (nth(1, f) if (pairp(f) and pairp(tail(f)) and stringp(nth(1, f))) else "")
            nf = (nth(2, f) if (pairp(f) and pairp(tail(tail(f))) and numberp(nth(2, f))) else 0)
            ftypes = (nth(3, f) if (pairp(f) and pairp(tail(tail(tail(f))))) else None)
            rawftypes = (nth(5, f) if (pairp(f) and pairp(tail(tail(tail(tail(tail(f))))))) else None)
            tparams = (nth(6, f) if (pairp(f) and pairp(tail(tail(tail(tail(tail(tail(f)))))))) else None)
            if al_truthy(xal_xif_syms_hit_sib(xal_xif_syms_loop([rawftypes], None), tparams, self, tmap)):
                return True
            else:
                return (
                    (
                        (
                            xal_xif_one_field_hit_sib(nstr, sigs, tparams, self, tmap)
                            if al_equal(rawftypes, [0, 0])
                            else None
                        )
                        if al_equal(ftypes, [0, 0])
                        else None
                    )
                    if al_num_eq(nf, 2)
                    else None
                )
    elif al_truthy(string_eq_at(m, 0, "(__xa_data_meta")):
        r = try_parse_lisp(m)
        if (not al_eq(al_at(r, 0), sym("ok"))):
            return True
        else:
            fs = al_at(r, 1)
            f = (head(fs) if pairp(fs) else None)
            tparams = (nth(5, f) if (pairp(f) and pairp(tail(tail(tail(tail(tail(f))))))) else None)
            rawvars = (nth(6, f) if (pairp(f) and pairp(tail(tail(tail(tail(tail(tail(f)))))))) else None)
            return xal_xif_syms_hit_sib(xal_xif_syms_loop([rawvars], None), tparams, self, tmap)
    else:
        return None

# Scan a unit's phase-1 metas to decide whether any own struct/data meta depends on a sibling meta trigger.
def xal_xif_sd_needs_refine_loop(metas: XalStrList, sigs: XalVecList, self: int, tmap: dict[str, XalIntList]) -> bool:
    if (metas is None):
        return None
    elif al_truthy(xal_xif_sd_meta_needs_p(head(metas), sigs, self, tmap)):
        return True
    else:
        return xal_xif_sd_needs_refine_loop(tail(metas), sigs, self, tmap)

# Gate interface phase 2: true only when unit `self` defines a struct/data whose field types mention a sibling trigger.
def xal_xif_sd_needs_refine_p(self: int, rec: list[Any], ictx: list[Any]) -> bool:
    return xal_xif_sd_needs_refine_loop(al_at(rec, 1), al_at(rec, 2), self, al_at(ictx, 1))

# Polynomial ADT name hash mod 100000 seeded with 7, mirroring the compiler's xa-data-str-hash over the name bytes.
def xal_dbase_hash(s: str, i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    else:
        return xal_dbase_hash(s, al_wrap((i + 1)), n, (al_wrap((al_wrap((acc * 31)) + al_at(s, i))) % 100000))

# First free 64-tag slot base at or after hash slot `h` (wrapping), mirroring xa-data-alloc-base-loop; -1 if exhausted.
def xal_dbase_alloc(h: int, cnt: int, taken: XalIdxSet) -> int:
    if (cnt >= 100000):
        return -1
    else:
        base = al_wrap((1000 + al_wrap((h * 64))))
        if (base in taken):
            return xal_dbase_alloc((al_wrap((h + 1)) % 100000), al_wrap((cnt + 1)), taken)
        else:
            return base

# (name . base) of an XIF1 `__xa_data_meta` or private `__xa_data_base` metadata text, or nil for any other meta.
def xal_dbase_meta_nb(m: str):
    if (not (al_truthy(string_eq_at(m, 0, "(__xa_data_meta")) or
        al_truthy(string_eq_at(m, 0, "(__xa_data_base")))):
        return None
    else:
        r = try_parse_lisp(m)
        if (not al_eq(al_at(r, 0), sym("ok"))):
            return None
        else:
            fs = al_at(r, 1)
            f = (head(fs) if pairp(fs) else None)
            if (pairp(f) and
                pairp(tail(f)) and
                pairp(tail(tail(f))) and
                stringp(nth(1, f)) and
                numberp(nth(2, f))):
                return cons(nth(1, f), nth(2, f))
            else:
                return None

# Allocate one unit's data metas (declaration order) against the bases already taken; returns
# (vec taken pin-items-rev mismatch) where mismatch is true when any allocated base differs from the interface's.
def xal_dbase_unit(metas: XalStrList, taken: XalIdxSet, items: XalStrList, mismatch: bool) -> list[Any]:
    if (metas is None):
        return [taken, items, mismatch]
    else:
        nb = xal_dbase_meta_nb(head(metas))
        if (nb is None):
            return xal_dbase_unit(tail(metas), taken, items, mismatch)
        else:
            nm = string_downcase(head(nb))
            cb = xal_dbase_alloc(xal_dbase_hash(nm, 0, al_len(nm), 7), 0, taken)
            return xal_dbase_unit(tail(metas), map_put(taken, cb, True), cons(("(xif-meta (__xa_data_base " + format_sexp(nm) + " " + str(cb) + "))"), items), (mismatch if al_truthy(mismatch) else al_bool((not al_equal(cb, tail(nb))))))

# Replay the whole-program tag-base allocation over units 0..n-1 in manifest order; a unit whose isolated interface
# bases differ gets pins for ALL its data types.
def xal_dbase_pins_loop(i: int, n: int, imap: XalIdxVecMap, taken: XalIdxSet, pins: XalIdxStrMap) -> XalIdxStrMap:
    if (i >= n):
        return pins
    else:
        rec = imap.get(i)
        r = xal_dbase_unit((None if (rec is None) else al_at(rec, 1)), taken, None, None)
        return xal_dbase_pins_loop(al_wrap((i + 1)), n, imap, al_at(r, 0), (map_put(pins, i, string_join(reverse(al_at(r, 1)), " ")) if al_truthy(al_at(r, 2)) else pins))

# Unit index -> space-joined `(xif-meta (__xa_data_base ...))` pin items for every unit whose phase-1 interface bases
# are not the whole-program ones (empty map in the common no-collision case).
def xal_dbase_pins(imap: XalIdxVecMap, n: int) -> XalIdxStrMap:
    return xal_dbase_pins_loop(0, n, imap, {}, {})

# Splice pin items into a "(item ...)\n" interface item list (creating the list when it is empty).
def xal_xif_items_with_pins(txt: str, pin: str) -> str:
    if al_num_eq(al_len(pin), 0):
        return txt
    elif al_num_eq(al_len(txt), 0):
        return ("(" + pin + ")\n")
    else:
        return (al_sub(txt, 0, al_wrap((al_len(txt) - 2))) + " " + pin + ")\n")

# Interface context extended with the unit index -> pin items map (slot 5) for object compiles.
def xal_xif_with_pins(ictx: list[Any], pins: XalIdxStrMap) -> list[Any]:
    return [al_at(ictx, 0), al_at(ictx, 1), al_at(ictx, 2), al_at(ictx, 3), al_at(ictx, 4), pins]

# Pin items of unit `idx` from an interface context ("" when the context carries none).
def xal_xif_pin_for(ictx: list[Any], idx: int) -> str:
    pm = al_vec_get_or(ictx, 5, None)
    if (pm is None):
        return ""
    else:
        return al_map_get_or(pm, idx, "")

# Plan one interface re-derivation round. Mode 'pin re-derives every pinned unit from its pins alone (its isolated
# phase-1 interface with whole-program ADT tag bases, never sibling metas); mode 'rest re-derives every unit whose
# struct/data metas reference a sibling trigger or that imports sibling modules and publishes an interface, skipping
# units whose effective item string is unchanged from `prev-items`. Returns (values jobs plan next-prev-items).
# !caps: (!fs-ro !try)
def xal_xif_refine_plan(idx, mode, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, jobs, plan):
    if (paths is None):
        return (reverse(jobs), reverse(plan), prev_items)
    else:
        rec = imap.get(idx)
        sum_2 = head(sums)
        pin = al_map_get_or(pins, idx, "")
        has_iface = (
            (al_bool((not (al_at(rec, 1) is None))) or al_bool((not (al_at(rec, 2) is None))))
            if al_truthy(rec)
            else None
        )
        needs_sib = (
            (
                al_or(
                    xal_xif_sd_needs_refine_p(idx, rec, ictx),
                    lambda: (al_bool((al_len(al_at(sum_2, 6)) > 0)) if al_truthy(has_iface) else None)
                )
                if al_truthy(rec)
                else None
            )
            if (not al_eq(mode, sym("pin")))
            else None
        )
        sib = (
            xal_xif_meta_text_for(idx, al_at(sum_2, 5), al_at(sum_2, 10), al_at(sum_2, 6), ictx)
            if al_truthy(needs_sib)
            else ""
        )
        items = (xal_xif_items_with_pins("", pin) if al_eq(mode, sym("pin")) else ("" if al_num_eq(al_len(sib), 0) else xal_xif_items_with_pins(sib, pin)))
        unchanged = (
            al_bool((not al_eq(mode, sym("pin")))) and
            (al_bool((al_len(items) > 0)) and al_equal(al_map_get_or(prev_items, idx, ""), items))
        )
        if (al_num_eq(al_len(items), 0) or al_truthy(unchanged)):
            return xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, jobs, plan)
        else:
            p = head(paths)
            h16 = head(hashes)
            cached_src = (src_map.get(idx) if al_truthy(src_map) else None)
            src = (cached_src if al_truthy(cached_src) else xal_read_matching_source(p, h16))
            nprev = (prev_items if al_eq(mode, sym("pin")) else map_put(prev_items, idx, items))
            hkey, _may = xal_iface_header_key(src, h16)
            xp = xal_xif_path(cache_dir, comp_key, xal_hash16_multi(["xifr3", hkey, items]))
            txt = xal_read_authentic(secret, xp)
            if al_truthy(txt):
                return xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, nprev, jobs, cons(cons(idx, cons(sym("hit"), txt)), plan))
            else:
                return xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, nprev, cons(
                    [
                        sym("iface"),
                        compiler_bin,
                        p,
                        items,
                        [cache_dir, idx, h16, head(orig_paths)],
                        xp,
                        head(sizes),
                        secret
                    ],
                    jobs
                ), cons(cons(idx, cons(sym("miss"), xp)), plan))

# Parse every planned refined interface (authenticating misses just written) into the index->interface map,
# tracking whether any unit's parsed interface changed.
# !caps: (!fs-ro !try)
def xal_xif_refine_load(plan, imap, secret, changed):
    if (plan is None):
        return (imap, None, changed)
    else:
        idx = head(head(plan))
        ent = tail(head(plan))
        txt = (tail(ent) if al_eq(head(ent), sym("hit")) else xal_read_authentic(secret, tail(ent)))
        if (txt is None):
            return (None, ("Cannot read refined module interface: " + tail(ent)), None)
        else:
            rec, perr = xal_xif_parse(txt)
            if al_truthy(perr):
                return (None, (perr + ": refined interface"), None)
            else:
                old = imap.get(idx)
                return xal_xif_refine_load(tail(plan), map_put(imap, idx, rec), secret, (changed if al_truthy(changed) else al_bool((not al_equal(old, rec)))))

# Run one planned interface re-derivation round (`mode` 'pin or 'rest) and load its interfaces into `imap`.
# !caps: (!io !fs !exec !actors !try)
def xal_xif_refine_round(mode, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, nw):
    jobs, plan, nprev = xal_xif_refine_plan(0, mode, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, None, None)
    if (plan is None):
        return (imap, None, None, nprev)
    else:
        jerr = xal_run_compile_jobs(jobs, nw)
        if al_truthy(jerr):
            return (None, jerr, None, nprev)
        else:
            imap2, lerr, changed = xal_xif_refine_load(plan, imap, secret, None)
            return (imap2, lerr, changed, nprev)

# Fixed-point sibling-interface refinement loop converging multi-hop cross-unit imports and alias chains; fails closed if max-rounds is reached while still changing.
# !caps: (!io !fs !exec !actors !try)
def xal_xif_refine_fp(round, max_rounds, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, nw):
    if (round >= max_rounds):
        return (None, ("Link error: XIF1 interface refinement did not converge within " + str(max_rounds) + " rounds"))
    else:
        imap1, err, changed, nprev = xal_xif_refine_round(sym("rest"), pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, nw)
        if al_truthy(err):
            return (None, err)
        elif (not al_truthy(changed)):
            return (imap1, None)
        else:
            return xal_xif_refine_fp(al_wrap((round + 1)), max_rounds, pins, imap1, xal_xif_context(imap1, xal_list_len(paths), {}), sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, nprev, nw)

# Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields and sibling imports without
# sibling `type` aliases, struct names, or module interfaces, while its compile sees them; re-derive such interfaces to
# a fixed point with exactly the sibling metas the unit's compile receives so dependents get the same raw-f64/raw-i64
# layout, single-field arity, and qualified imported types. When some unit's isolated ADT tag bases are not the
# whole-program ones, a pins-only round first gives every unit its whole-program bases, so refinement never collides.
# !caps: (!io !fs !exec !actors !try)
def xal_xif_refine(imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, nw):
    n = xal_list_len(paths)
    max_rounds = (12 if (n < 8) else al_wrap((n + 4)))
    pins = xal_dbase_pins(imap, n)
    if al_num_eq(al_len(pins), 0):
        return xal_xif_refine_fp(0, max_rounds, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, {}, nw)
    else:
        imap1, perr, _ch, _np = xal_xif_refine_round(sym("pin"), pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, {}, nw)
        if al_truthy(perr):
            return (None, perr)
        else:
            return xal_xif_refine_fp(0, max_rounds, pins, imap1, xal_xif_context(imap1, n, {}), sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, {}, nw)

# Ensure every module's interface exists (compile misses in parallel) and load them: (values imap err)
# !caps: (!io !fs !exec !actors !try)
def xal_ensure_ifaces(orig_paths: XalStrList, paths: XalStrList, hashes: XalStrList, sizes: XalIntList, comp_key: str, cache_dir: str, compiler_bin: str, secret: str, workers: int):
    jobs, xps = xal_xif_collect_loop(orig_paths, paths, hashes, sizes, 0, comp_key, cache_dir, compiler_bin, secret, None, None)
    jerr = xal_run_compile_jobs(jobs, workers)
    if al_truthy(jerr):
        return (None, jerr)
    else:
        imap, lerr = xal_xif_load_all(xps, secret, 0, {})
        if al_truthy(lerr):
            return (None, lerr)
        else:
            derr = xal_xif_dup_check(0, al_len(xps), imap, orig_paths, {})
            if al_truthy(derr):
                return (None, derr)
            else:
                return (imap, None)

# A struct/data type name may be defined by exactly one module: two modules
# defining the same name with different layouts would silently share the type
# tag and confuse every cross-module accessor. Modules that only USE a type
# carry no meta for it, so they are unaffected.
# Unescape the first double-quoted string literal in an XIF1 'M' metadata S-expression.
def xal_xif_meta_name_loop(m: str, i: int, n: int, start: int, acc: XalStrList):
    if (i >= n):
        return None
    elif al_num_eq(al_at(m, i), 34):
        return bytes_concat(reverse(cons(al_sub(m, start, i), acc)))
    elif al_num_eq(al_at(m, i), 92):
        if (al_wrap((i + 1)) >= n):
            return None
        else:
            c = al_at(m, al_wrap((i + 1)))
            rep = ("\n" if al_num_eq(c, 110) else ("\t" if al_num_eq(c, 116) else ("\r" if al_num_eq(c, 114) else ("\"" if al_num_eq(c, 34) else ("\\" if al_num_eq(c, 92) else al_sub(m, al_wrap((i + 1)), al_wrap((i + 2))))))))
            return xal_xif_meta_name_loop(m, al_wrap((i + 2)), n, al_wrap((i + 2)), cons(rep, cons(al_sub(m, start, i), acc)))
    else:
        return xal_xif_meta_name_loop(m, al_wrap((i + 1)), n, start, acc)

# Extract the double-quoted struct/data type name from an XIF1 'M' metadata S-expression.
def xal_xif_meta_name(m: str):
    q1 = string_find(m, "\"", 0)
    if (q1 >= 0):
        return xal_xif_meta_name_loop(m, al_wrap((q1 + 1)), al_len(m), al_wrap((q1 + 1)), None)
    else:
        return None

# Duplicate-detection kind and display name of one XIF1 'M' metadata record: a module, a struct/data/trait type
# name, or a (trait, type) impl pair, which two units must never both provide.
def xal_xif_meta_dup_key(m: str):
    if al_truthy(string_eq_at(m, 0, "(__xa_impl_meta")):
        r = try_parse_lisp(m)
        if (not al_eq(al_at(r, 0), sym("ok"))):
            return None
        else:
            fs = al_at(r, 1)
            if (not pairp(fs)):
                return None
            else:
                f = head(fs)
                if (pairp(f) and (xal_list_len(f) >= 3) and stringp(nth(1, f)) and stringp(nth(2, f))):
                    return cons("impl", (nth(1, f) + " for " + nth(2, f)))
                else:
                    return None
    else:
        nm = xal_xif_meta_name(m)
        if (nm is None):
            return None
        else:
            return cons(("mod" if al_truthy(string_eq_at(m, 0, "(__xa_mod_meta")) else "typ"), nm)

# Message prefix naming what a cross-unit metadata collision duplicates.
def xal_xif_dup_kind_msg(kind: str) -> str:
    if al_equal(kind, "mod"):
        return "Link error: duplicate module "
    elif al_equal(kind, "impl"):
        return "Link error: duplicate impl of trait "
    else:
        return "Link error: duplicate struct/data type "

# Check one unit's module, struct/data/trait type, and impl metadata entries against previously seen owners to
# reject cross-file module, type, or (trait, type) impl collisions.
def xal_xif_dup_metas(ms: XalStrList, idx: int, paths: XalStrList, seen: XalIntMap) -> tuple[Any, XalIntMap]:
    if (ms is None):
        return cons(None, seen)
    else:
        m = head(ms)
        kn = xal_xif_meta_dup_key(m)
        if (kn is None):
            return xal_xif_dup_metas(tail(ms), idx, paths, seen)
        else:
            key = (head(kn) + ":" + tail(kn))
            prev = seen.get(key)
            if ((not (prev is None)) and (not al_num_eq(prev, idx))):
                return cons(
                    (xal_xif_dup_kind_msg(head(kn)) + tail(kn) + " defined in both " + nth(prev, paths) + " and " + nth(idx, paths)),
                    seen
                )
            else:
                return xal_xif_dup_metas(tail(ms), idx, paths, map_put(seen, key, idx))

# `((method . trait) ...)` of every method the `__xa_trait_meta` records of one unit declare.
def xal_xif_trait_methods_of(ms: XalStrList, acc: list[Any]) -> list[Any]:
    if (ms is None):
        return acc
    else:
        m = head(ms)
        r = (try_parse_lisp(m) if al_truthy(string_eq_at(m, 0, "(__xa_trait_meta")) else None)
        f = (
            head(al_at(r, 1))
            if ((not (r is None)) and al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)))
            else None
        )
        return xal_xif_trait_methods_of(tail(ms), (
            xal_xif_trait_meth_names(nth(4, f), nth(1, f), acc)
            if (pairp(f) and al_num_eq(xal_list_len(f), 5) and stringp(nth(1, f)))
            else acc
        ))

# Pairs each method name of one trait record's method list with the trait name.
def xal_xif_trait_meth_names(ms, tname: str, acc: list[Any]) -> list[Any]:
    if (not pairp(ms)):
        return acc
    else:
        return xal_xif_trait_meth_names(tail(ms), tname, (
            cons(cons(head(head(ms)), tname), acc)
            if (pairp(head(ms)) and stringp(head(head(ms))))
            else acc
        ))

# Names of a unit's packed public top-level definitions (an XSG8 summary's u32-length-prefixed name and u32 arity
# pairs), untyped functions included.
def xal_top_ord_names(tbin: str, pos: int, n: int, acc: XalStrList) -> XalStrList:
    if (pos >= n):
        return acc
    else:
        nm, p1 = xal_read_str_at(tbin, pos)
        return xal_top_ord_names(tbin, al_wrap((p1 + 4)), n, cons(nm, acc))

# Records unit `idx` as an owner of every name in `names`.
def xal_xif_add_owners(names: XalStrList, idx: int, owners: dict[str, XalIntList]) -> dict[str, XalIntList]:
    if (names is None):
        return owners
    else:
        return xal_xif_add_owners(tail(names), idx, map_put(owners, head(names), cons(idx, al_map_get_or(owners, head(names), None))))

# Names of the XIF1 `S` signatures of one unit: its typed functions and the generated struct / ADT helpers
# (`make-foo`, `foo-p`, `foo-x`, `foo-with-x`, constructors and accessors).
def xal_xif_sig_names(sigs: XalVecList, acc: XalStrList) -> XalStrList:
    if (sigs is None):
        return acc
    else:
        return xal_xif_sig_names(tail(sigs), cons(al_at(head(sigs), 0), acc))

# Owner map of every name some unit defines for its siblings: XIF1 `S` signatures and, from the XSG8 summaries,
# every public top-level definition.
def xal_xif_owner_map(i: int, n: int, imap: XalIdxVecMap, sums: XalVecList, owners: dict[str, XalIntList]):
    if (i >= n):
        return owners
    else:
        o1 = xal_xif_add_owners(xal_xif_sig_names(al_at(imap.get(i), 2), None), i, owners)
        tbin = (al_at(head(sums), 4) if pairp(sums) else "")
        o2 = (
            o1
            if al_num_eq(al_len(tbin), 0)
            else xal_xif_add_owners(xal_top_ord_names(tbin, 0, al_len(tbin), None), i, o1)
        )
        return xal_xif_owner_map(al_wrap((i + 1)), n, imap, (tail(sums) if pairp(sums) else None), o2)

# First owner of `nm` other than unit `self`, or -1.
def xal_xif_other_owner(ixs: XalIntList, self: int) -> int:
    if (ixs is None):
        return -1
    elif (not al_num_eq(head(ixs), self)):
        return head(ixs)
    else:
        return xal_xif_other_owner(tail(ixs), self)

# Checks the trait methods of unit `i` against every definition of the other units, every user macro (macros
# expand across all units through the shared macro prelude and per-unit wave expansion), and every unqualified
# top-level import (`iowners`, which binds a module member in unqualified call position and captures the method).
def xal_xif_trait_collide_unit(ms: list[Any], i: int, owners: dict[str, XalIntList], mowners: dict[str, int], iowners: dict[str, int], paths: XalStrList):
    if (ms is None):
        return None
    else:
        m = head(head(ms))
        k = al_map_get_or(mowners, m, -1)
        q = al_map_get_or(iowners, m, -1)
        j = xal_xif_other_owner(al_map_get_or(owners, m, None), i)
        if (k >= 0):
            return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with the definition of macro " + m + " in " + nth(k, paths))
        elif (q >= 0):
            return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with imported name " + m + " in " + nth(q, paths))
        elif (j >= 0):
            return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with the definition of " + m + " in " + nth(j, paths))
        else:
            return xal_xif_trait_collide_unit(tail(ms), i, owners, mowners, iowners, paths)

# Trait methods resolve by head name in every unit that sees the trait, so a method named like a function another
# unit defines (a struct or ADT helper, a typed or untyped public function), like a user macro of any wave in any
# unit (`mowners`), or like an unqualified top-level import (`iowners`) would capture calls. Rejects every such pair
# across the whole manifest, independent of which interfaces each unit pulls.
def xal_xif_trait_collide_check_with(imap: XalIdxVecMap, sums: XalVecList, n: int, paths: XalStrList, mowners: dict[str, int], iowners: dict[str, int]):
    owners = xal_xif_owner_map(0, n, imap, sums, {})
    return xal_xif_trait_collide_loop(0, n, imap, owners, mowners, iowners, paths)

# Wrapper for `xal-xif-trait-collide-check-with` with no unqualified import owners.
def xal_xif_trait_collide_check(imap: XalIdxVecMap, sums: XalVecList, n: int, paths: XalStrList, mowners: dict[str, int]):
    return xal_xif_trait_collide_check_with(imap, sums, n, paths, mowners, {})

# Walks every unit's trait records for `xal-xif-trait-collide-check-with`.
def xal_xif_trait_collide_loop(i: int, n: int, imap: XalIdxVecMap, owners: dict[str, XalIntList], mowners: dict[str, int], iowners: dict[str, int], paths: XalStrList):
    if (i >= n):
        return None
    else:
        e = xal_xif_trait_collide_unit(xal_xif_trait_methods_of(al_at(imap.get(i), 1), None), i, owners, mowners, iowners, paths)
        if al_truthy(e):
            return e
        else:
            return xal_xif_trait_collide_loop(al_wrap((i + 1)), n, imap, owners, mowners, iowners, paths)

# Tests whether any unit's interface declares a trait.
def xal_xif_any_trait_p(i: int, n: int, imap: XalIdxVecMap) -> bool:
    if (i >= n):
        return None
    elif (not (xal_xif_trait_methods_of(al_at(imap.get(i), 1), None) is None)):
        return True
    else:
        return xal_xif_any_trait_p(al_wrap((i + 1)), n, imap)

# Lowercase names of the top-level `defmacro` forms of parsed source forms.
def xal_macro_names_loop(forms: list[Any], acc: XalStrList) -> XalStrList:
    if (not pairp(forms)):
        return acc
    elif (pairp(head(forms)) and
        symbolp(head(head(forms))) and
        (not (head(head(forms)) is None)) and
        al_equal(string_downcase(str(head(head(forms)))), "defmacro") and
        pairp(tail(head(forms))) and
        symbolp(head(tail(head(forms)))) and
        (not (head(tail(head(forms))) is None))):
        return xal_macro_names_loop(tail(forms), cons(string_downcase(str(head(tail(head(forms))))), acc))
    else:
        return xal_macro_names_loop(tail(forms), acc)

# Top-level `defmacro` names of one unit source (nil when it mentions none or does not parse: its compile reports
# that), after any `#!` line; uses `xal-may-have-defmacro-p` so uppercase and `|...|`-escaped spellings are caught.
def xal_src_macro_names(src: str) -> XalStrList:
    if (not al_truthy(xal_may_have_defmacro_p(src))):
        return None
    else:
        n = al_len(src)
        r = try_parse_lisp(al_sub(src, xal_skip_shebang(src, n), n))
        if al_eq(al_at(r, 0), sym("ok")):
            return xal_macro_names_loop(al_at(r, 1), None)
        else:
            return None

# Records unit `i` as the owner of every name in `names`.
def xal_put_owner(names: XalStrList, i: int, acc: dict[str, int]) -> dict[str, int]:
    if (names is None):
        return acc
    else:
        return xal_put_owner(tail(names), i, map_put(acc, head(names), i))

# Copies `(name -> unit-idx)` entries for `ks` from `src` into `dst`.
def xal_merge_owner_keys(ks: XalStrList, src: dict[str, int], dst: dict[str, int]) -> dict[str, int]:
    if (ks is None):
        return dst
    else:
        return xal_merge_owner_keys(tail(ks), src, map_put(dst, head(ks), src.get(head(ks))))

# Merges all `(name -> unit-idx)` entries from `src` into `dst`.
def xal_merge_owner_map(src: dict[str, int], dst: dict[str, int]) -> dict[str, int]:
    if al_num_eq(al_len(src), 0):
        return dst
    else:
        return xal_merge_owner_keys(map_keys(src), src, dst)

# Parses the authenticated leading `;; xao-xme-meta: ((macs...) (imps...))` line of an `.xme` file, returning
# `(macs . imps)` or `nil` when missing or malformed.
def xal_parse_xme_meta(txt: str):
    if (not al_truthy(string_eq_at(txt, 0, ";; xao-xme-meta: "))):
        return None
    else:
        nl = bytes_find_byte(txt, 17, 10)
        if (nl < 0):
            return None
        else:
            r = try_parse_lisp(al_sub(txt, 17, nl))
            if (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)) and (tail(al_at(r, 1)) is None)):
                hdr = head(al_at(r, 1))
                if (pairp(hdr) and
                    pairp(tail(hdr)) and
                    (tail(tail(hdr)) is None) and
                    al_truthy(xal_xif_str_list_p(head(hdr))) and
                    al_truthy(xal_xif_str_list_p(head(tail(hdr))))):
                    return cons(head(hdr), head(tail(hdr)))
                else:
                    return None
            else:
                return None

# Records each `(xao-pre-item <uid> (defmacro <name> ...))` of a parsed macro prelude into `acc`.
def xal_prelude_macro_owners_loop(items: list[Any], n_units: int, acc: dict[str, int]) -> dict[str, int]:
    if (not pairp(items)):
        return acc
    else:
        it = head(items)
        if (pairp(it) and
            symbolp(head(it)) and
            (not (head(it) is None)) and
            al_equal(string_downcase(str(head(it))), "xao-pre-item") and
            pairp(tail(it)) and
            numberp(head(tail(it))) and
            (head(tail(it)) >= 0) and
            (head(tail(it)) < n_units) and
            pairp(tail(tail(it))) and
            (tail(tail(tail(it))) is None)):
            form = nth(2, it)
            if (pairp(form) and
                symbolp(head(form)) and
                (not (head(form) is None)) and
                al_equal(string_downcase(str(head(form))), "defmacro") and
                pairp(tail(form)) and
                symbolp(nth(1, form)) and
                (not (nth(1, form) is None))):
                return xal_prelude_macro_owners_loop(tail(items), n_units, map_put(acc, string_downcase(str(nth(1, form))), head(tail(it))))
            else:
                return xal_prelude_macro_owners_loop(tail(items), n_units, acc)
        else:
            return xal_prelude_macro_owners_loop(tail(items), n_units, acc)

# Adds every macro from the extracted manifest prelude `pre-txt` (wave-generated macros included) to `acc`.
def xal_prelude_macro_owners(pre_txt: str, n_units: int, acc: dict[str, int]) -> dict[str, int]:
    if al_num_eq(al_len(pre_txt), 0):
        return acc
    else:
        r = try_parse_lisp(pre_txt)
        if al_eq(al_at(r, 0), sym("ok")):
            return xal_prelude_macro_owners_loop(al_at(r, 1), n_units, acc)
        else:
            return acc

# Macro owner map of the unit sources: each top-level `defmacro` name to the index of a unit defining it. Read only
# when some unit declares a trait.
# !caps: !fs-ro
def xal_macro_owner_map(paths: XalStrList, i: int, acc: dict[str, int]):
    if (paths is None):
        return acc
    else:
        src = read_file(head(paths))
        return xal_macro_owner_map(tail(paths), al_wrap((i + 1)), (xal_put_owner(xal_src_macro_names(src), i, acc) if stringp(src) else acc))

# Records every `(__xa_mod_meta mname exps ...)` export list from one unit's XIF1 metas into `acc`.
def xal_xif_mod_exps_of(ms: XalStrList, acc: dict[str, XalStrList]) -> dict[str, XalStrList]:
    if (ms is None):
        return acc
    else:
        m = head(ms)
        r = (try_parse_lisp(m) if al_truthy(string_eq_at(m, 0, "(__xa_mod_meta")) else None)
        f = (
            head(al_at(r, 1))
            if ((not (r is None)) and al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)))
            else None
        )
        return xal_xif_mod_exps_of(tail(ms), (
            map_put(acc, string_downcase(nth(1, f)), nth(2, f))
            if (pairp(f) and
                al_num_eq(xal_list_len(f), 6) and
                stringp(nth(1, f)) and
                al_truthy(xal_xif_str_list_p(nth(2, f))))
            else acc
        ))

# Collects `module-name -> exported-names` from all units' XIF1 metas in `imap`.
def xal_imap_mod_exports(i: int, n: int, imap: XalIdxVecMap, acc: dict[str, XalStrList]) -> dict[str, XalStrList]:
    if (i >= n):
        return acc
    else:
        return xal_imap_mod_exports(al_wrap((i + 1)), n, imap, xal_xif_mod_exps_of(al_at(imap.get(i), 1), acc))

# Records every `(mname exps ...)` entry of `(xao-pre-mods (...))` into `acc`.
def xal_pre_mod_entries(ents: list[Any], acc: dict[str, XalStrList]) -> dict[str, XalStrList]:
    if (not pairp(ents)):
        return acc
    else:
        e = head(ents)
        return xal_pre_mod_entries(tail(ents), (
            map_put(acc, string_downcase(nth(0, e)), nth(1, e))
            if (pairp(e) and
                al_num_eq(xal_list_len(e), 5) and
                stringp(nth(0, e)) and
                al_truthy(xal_xif_str_list_p(nth(1, e))))
            else acc
        ))

# Adds module export lists carried in `(xao-pre-mods ...)` of a parsed macro prelude into `acc`.
def xal_prelude_mod_exports_loop(items: list[Any], acc: dict[str, XalStrList]) -> dict[str, XalStrList]:
    if (not pairp(items)):
        return acc
    else:
        it = head(items)
        if (pairp(it) and
            symbolp(head(it)) and
            (not (head(it) is None)) and
            al_equal(string_downcase(str(head(it))), "xao-pre-mods") and
            pairp(tail(it)) and
            (tail(tail(it)) is None) and
            pairp(head(tail(it)))):
            return xal_prelude_mod_exports_loop(tail(items), xal_pre_mod_entries(head(tail(it)), acc))
        else:
            return xal_prelude_mod_exports_loop(tail(items), acc)

# Collects module export lists from `pre-txt` (covering macro-only modules omitted from `.xme` XIFs).
def xal_prelude_mod_exports(pre_txt: str, acc: dict[str, XalStrList]) -> dict[str, XalStrList]:
    if al_num_eq(al_len(pre_txt), 0):
        return acc
    else:
        r = try_parse_lisp(pre_txt)
        if al_eq(al_at(r, 0), sym("ok")):
            return xal_prelude_mod_exports_loop(al_at(r, 1), acc)
        else:
            return acc

# Lowercases symbol elements of an `(import m :only (...))` list onto `acc`.
def xal_sym_names_lower(xs: list[Any], acc: XalStrList) -> XalStrList:
    if (not pairp(xs)):
        return acc
    elif (symbolp(head(xs)) and (not (head(xs) is None))):
        return xal_sym_names_lower(tail(xs), cons(string_downcase(str(head(xs))), acc))
    else:
        return xal_sym_names_lower(tail(xs), acc)

# Prepends all elements of `xs` onto `acc`.
def xal_str_prepend(xs: XalStrList, acc: XalStrList) -> XalStrList:
    if (xs is None):
        return acc
    else:
        return xal_str_prepend(tail(xs), cons(head(xs), acc))

# Scans `(import <mod> ...)` options, returning `(has-as has-only . only-syms)`.
def xal_import_opts(opts: list[Any], has_as: bool, has_only: bool, only_syms: list[Any]):
    if (not pairp(opts)):
        return cons(has_as, cons(has_only, only_syms))
    elif (symbolp(head(opts)) and (not (head(opts) is None)) and pairp(tail(opts))):
        k = string_downcase(str(head(opts)))
        if al_equal(k, ":as"):
            return xal_import_opts(tail(tail(opts)), True, has_only, only_syms)
        elif al_equal(k, ":only"):
            return xal_import_opts(tail(tail(opts)), has_as, True, head(tail(opts)))
        else:
            return xal_import_opts(tail(opts), has_as, has_only, only_syms)
    else:
        return xal_import_opts(tail(opts), has_as, has_only, only_syms)

# Collects unqualified names bound by top-level `(import ...)` forms using `mod-exps`.
def xal_import_names_loop(forms: list[Any], mod_exps: dict[str, XalStrList], acc: XalStrList) -> XalStrList:
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (not (head(f) is None)) and
            al_equal(string_downcase(str(head(f))), "import") and
            pairp(tail(f)) and
            symbolp(head(tail(f))) and
            (not (head(tail(f)) is None))):
            tname = string_downcase(str(head(tail(f))))
            op = xal_import_opts(tail(tail(f)), None, None, None)
            has_as = head(op)
            has_only = head(tail(op))
            only_syms = tail(tail(op))
            if al_truthy(has_as):
                return xal_import_names_loop(tail(forms), mod_exps, acc)
            elif al_truthy(has_only):
                return xal_import_names_loop(tail(forms), mod_exps, xal_sym_names_lower(only_syms, acc))
            else:
                return xal_import_names_loop(tail(forms), mod_exps, xal_str_prepend(al_map_get_or(mod_exps, tname, None), acc))
        else:
            return xal_import_names_loop(tail(forms), mod_exps, acc)

# Unqualified imported names of one unit source (handles uppercase `IMPORT` and `|...|`-escaped spellings).
def xal_src_unqual_import_names(src: str, mod_exps: dict[str, XalStrList]) -> XalStrList:
    if (not ((bytes_find_byte(src, 0, 124) >= 0) or (string_find(string_downcase(src), "import", 0) >= 0))):
        return None
    else:
        n = al_len(src)
        r = try_parse_lisp(al_sub(src, xal_skip_shebang(src, n), n))
        if al_eq(al_at(r, 0), sym("ok")):
            return xal_import_names_loop(al_at(r, 1), mod_exps, None)
        else:
            return None

# Owner map of unqualified top-level imported names across all unit sources. Read only when some unit declares a trait.
# !caps: !fs-ro
def xal_import_owner_map(paths: XalStrList, mod_exps: dict[str, XalStrList], i: int, acc: dict[str, int]):
    if (paths is None):
        return acc
    else:
        src = read_file(head(paths))
        return xal_import_owner_map(tail(paths), mod_exps, al_wrap((i + 1)), (xal_put_owner(xal_src_unqual_import_names(src, mod_exps), i, acc) if stringp(src) else acc))

# Enforce that every module and struct/data/type name across the manifest is defined by at most one unit.
def xal_xif_dup_check(i: int, n: int, imap: XalIdxVecMap, paths: XalStrList, seen: XalIntMap):
    if (i >= n):
        return None
    else:
        r = xal_xif_dup_metas(al_at(imap.get(i), 1), i, paths, seen)
        if al_truthy(head(r)):
            return head(r)
        else:
            return xal_xif_dup_check(al_wrap((i + 1)), n, imap, paths, tail(r))

# Index XIF1 trigger tokens to the list of unit indices that provide matching struct/data metadata.
def xal_xif_index_trigs(trigs: XalStrList, idx: int, tmap: dict[str, XalIntList]) -> dict[str, XalIntList]:
    if (trigs is None):
        return tmap
    else:
        return xal_xif_index_trigs(tail(trigs), idx, map_put(tmap, head(trigs), cons(idx, al_map_get_or(tmap, head(trigs), None))))

# Index XIF1 typed/unique function signatures by full name and by module prefix (supporting hierarchical modules a/b/fn).
def xal_xif_index_sigs(sigs: XalVecList, idx: int, smap: XalVecMap, msmap: dict[str, XalStrList]) -> list[Any]:
    if (sigs is None):
        return [smap, msmap]
    else:
        sg = head(sigs)
        nm = al_at(sg, 0)
        sl = xal_xif_last_slash(nm, 0, al_len(nm), -1)
        nms = (
            map_put(msmap, al_sub(nm, 0, sl), cons(nm, al_map_get_or(msmap, al_sub(nm, 0, sl), None)))
            if (sl > 0)
            else msmap
        )
        return xal_xif_index_sigs(tail(sigs), idx, map_put(smap, nm, [idx, al_at(sg, 1), al_at(sg, 2)]), nms)

# Build the cross-module trigger, signature, and module-prefix maps across all loaded XIF1 interfaces.
def xal_xif_index_loop(i: int, n: int, imap: XalIdxVecMap, tmap: dict[str, XalIntList], smap: XalVecMap, msmap: dict[str, XalStrList]) -> list[Any]:
    if (i >= n):
        return [tmap, smap, msmap]
    else:
        rec = imap.get(i)
        tm2 = xal_xif_index_trigs(al_at(rec, 0), i, tmap)
        sm = xal_xif_index_sigs(al_at(rec, 2), i, smap, msmap)
        return xal_xif_index_loop(al_wrap((i + 1)), n, imap, tm2, al_at(sm, 0), al_at(sm, 1))

# Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set
def xal_xif_context(imap: XalIdxVecMap, n: int, ovr: XalStrSet) -> list[Any]:
    ix = xal_xif_index_loop(0, n, imap, {}, {}, {})
    return [imap, al_at(ix, 0), al_at(ix, 1), al_at(ix, 2), ovr]

# Lowercased user top-level definition names that shadow a stdlib export (`std` = gmap0 keys), so callers in
# other units stop treating them as the read-only builtin borrows (`xif-ustd` items, U4).
def xal_stdlib_overrides(sums: XalVecList, std: XalIntMap, acc: XalStrSet) -> XalStrSet:
    if (sums is None):
        return acc
    else:
        tbin = al_at(head(sums), 4)
        return xal_stdlib_overrides(tail(sums), std, xal_stdlib_overrides_bin(tbin, 0, al_len(tbin), std, acc))

# Add every name of one packed `top-ord` table (u32-length name + u32 arity) that is also a stdlib export.
def xal_stdlib_overrides_bin(tbin: str, pos: int, n: int, std: XalIntMap, acc: XalStrSet) -> XalStrSet:
    if (pos >= n):
        return acc
    else:
        nm, p1 = xal_read_str_at(tbin, pos)
        low = string_downcase(nm)
        return xal_stdlib_overrides_bin(tbin, al_wrap((p1 + 4)), n, std, (map_put(acc, low, True) if (low in std) else acc))

# Arity map of generated/typed names so unqualified siblings resolve as externs
def xal_xif_seed_gmap(names: XalStrList, smap: XalVecMap, gmap: XalIntMap) -> XalIntMap:
    if (names is None):
        return gmap
    else:
        nm = head(names)
        return xal_xif_seed_gmap(tail(names), smap, (gmap if (nm in gmap) else map_put(gmap, nm, al_at(smap.get(nm), 1))))

# Collect the set of signature names defined by the current unit so it never imports its own XIF stubs.
def xal_xif_self_names(sigs: XalVecList, acc: XalStrSet) -> XalStrSet:
    if (sigs is None):
        return acc
    else:
        return xal_xif_self_names(tail(sigs), map_put(acc, al_at(head(sigs), 0), True))

# Record all sibling unit indices (excluding self) triggered by a referenced symbol.
def xal_xif_add_idxs(idxs: XalIntList, self: int, mods: XalIdxSet) -> XalIdxSet:
    if (idxs is None):
        return mods
    else:
        return xal_xif_add_idxs(tail(idxs), self, (mods if al_num_eq(head(idxs), self) else map_put(mods, head(idxs), True)))

# Record a referenced sibling XIF1 signature name when owned by a different unit.
def xal_xif_add_sig(nm: str, self: int, smap: XalVecMap, sigs: XalStrSet) -> XalStrSet:
    rec = smap.get(nm)
    if (al_truthy(rec) and (not al_num_eq(al_at(rec, 0), self))):
        return map_put(sigs, nm, True)
    else:
        return sigs

# Record all sibling XIF1 signature names exported by an imported module.
def xal_xif_add_sig_names(names: XalStrList, self: int, smap: XalVecMap, sigs: XalStrSet) -> XalStrSet:
    if (names is None):
        return sigs
    else:
        return xal_xif_add_sig_names(tail(names), self, smap, xal_xif_add_sig(head(names), self, smap, sigs))

# Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` uniqueness prefix).
def xal_xif_trig_idxs(tok: str, tmap: dict[str, XalIntList]) -> XalIntList:
    hit = al_map_get_or(tmap, tok, None)
    if ((hit is None) and (al_len(tok) > 1) and al_num_eq(al_at(tok, 0), 33)):
        return al_map_get_or(tmap, al_sub(tok, 1, al_len(tok)), None)
    else:
        return hit

# Scan a unit's external candidate tokens to find which sibling XIF1 metas and typed signatures it depends on.
def xal_xif_scan_cands(cbin: str, pos: int, n: int, self: int, ictx: list[Any], mods: XalIdxSet, sigs: XalStrSet) -> list[Any]:
    if (pos >= n):
        return [mods, sigs]
    else:
        tok, np = xal_read_str_at(cbin, pos)
        return xal_xif_scan_cands(cbin, np, n, self, ictx, xal_xif_add_idxs(xal_xif_trig_idxs(tok, al_at(ictx, 1)), self, mods), xal_xif_add_sig(tok, self, al_at(ictx, 2), sigs))

# Scan locally-defined symbol tokens against the XIF1 trigger map only so sibling type/struct/data metas stay visible.
def xal_xif_scan_meta_trigs(pbin: str, pos: int, n: int, self: int, tmap: dict[str, XalIntList], mods: XalIdxSet) -> XalIdxSet:
    if (pos >= n):
        return mods
    else:
        tok, np = xal_read_str_at(pbin, pos)
        return xal_xif_scan_meta_trigs(pbin, np, n, self, tmap, xal_xif_add_idxs(xal_xif_trig_idxs(tok, tmap), self, mods))

# Scan a unit's imported module names to include their 'mod:<m>' metadata triggers and exported XIF1 signatures.
def xal_xif_scan_imports(ibin: str, pos: int, n: int, self: int, ictx: list[Any], mods: XalIdxSet, sigs: XalStrSet) -> list[Any]:
    if (pos >= n):
        return [mods, sigs]
    else:
        m, np = xal_read_str_at(ibin, pos)
        return xal_xif_scan_imports(ibin, np, n, self, ictx, xal_xif_add_idxs(al_map_get_or(al_at(ictx, 1), ("mod:" + m), None), self, mods), xal_xif_add_sig_names(al_map_get_or(al_at(ictx, 3), m, None), self, al_at(ictx, 2), sigs))

# Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries.
def xal_xif_meta_items(idxs: XalIntList, imap: XalIdxVecMap, acc: XalStrList) -> XalStrList:
    if (idxs is None):
        return acc
    else:
        return xal_xif_meta_items(tail(idxs), imap, xal_xif_meta_items_one(al_at(imap.get(head(idxs)), 1), acc))

# Wrap each public raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form, skipping linker-only private __xa_data_base reservations.
def xal_xif_meta_items_one(metas: XalStrList, acc: XalStrList) -> XalStrList:
    if (metas is None):
        return acc
    elif al_truthy(string_eq_at(head(metas), 0, "(__xa_data_base")):
        return xal_xif_meta_items_one(tail(metas), acc)
    else:
        return xal_xif_meta_items_one(tail(metas), cons(("(xif-meta " + head(metas) + ")\n"), acc))

# Format sorted referenced sibling signatures into '(xif-sig "<name>" <arity> <stub>)' entries with escaped string literals.
def xal_xif_sig_items(names: XalStrList, smap: XalVecMap, acc: XalStrList) -> XalStrList:
    if (names is None):
        return acc
    else:
        r = smap.get(head(names))
        return xal_xif_sig_items(tail(names), smap, cons(
            bytes_concat(["(xif-sig ", format_sexp(head(names)), " ", str(al_at(r, 1)), " ", al_at(r, 2), ")\n"]),
            acc
        ))

# Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices.
def xal_xif_pairs(xs: XalIntList, acc: list[XalIntPair]) -> list[XalIntPair]:
    if (xs is None):
        return acc
    else:
        return xal_xif_pairs(tail(xs), cons(cons(head(xs), 0), acc))

# Extract the sorted fixnum unit indices back out of dummy-paired tuples.
def xal_xif_cars[A, B](xs: list[tuple[A, B]], acc: list[A]) -> list[A]:
    if (xs is None):
        return reverse(acc)
    else:
        return xal_xif_cars(tail(xs), cons(head(head(xs)), acc))

# Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys.
def xal_xif_sort_fx(xs: XalIntList) -> XalIntList:
    return xal_xif_cars(xal_sort_by_car_fx(xal_xif_pairs(xs, None)), None)

# Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression.
def xal_xif_syms_loop(stk, acc: XalStrList) -> XalStrList:
    if (stk is None):
        return acc
    else:
        x = head(stk)
        if pairp(x):
            return xal_xif_syms_loop(cons(head(x), cons(tail(x), tail(stk))), acc)
        elif (symbolp(x) and (not (x is None))):
            return xal_xif_syms_loop(tail(stk), cons(string_downcase(str(x)), acc))
        else:
            return xal_xif_syms_loop(tail(stk), acc)

# The same walk, also taking string atoms as names. A Wave-T9C trait or impl record spells its trait, its
# target type and its methods as strings, and they are exactly the triggers of every unit that declares or
# implements that trait, so pulling one of those records must pull all of them: a unit that sees only some
# of the program's impls would dispatch differently depending on manifest order.
def xal_xif_syms_str_loop(stk, acc: XalStrList) -> XalStrList:
    if (stk is None):
        return acc
    else:
        x = head(stk)
        if pairp(x):
            return xal_xif_syms_str_loop(cons(head(x), cons(tail(x), tail(stk))), acc)
        elif (symbolp(x) and (not (x is None))):
            return xal_xif_syms_str_loop(tail(stk), cons(string_downcase(str(x)), acc))
        elif (stringp(x) and (al_len(x) > 0)):
            return xal_xif_syms_str_loop(tail(stk), cons(string_downcase(x), acc))
        else:
            return xal_xif_syms_str_loop(tail(stk), acc)

# Trigger tokens of one pulled metadata or stub text: symbols everywhere, and the string-spelled names of a
# Wave-T9C trait or impl record as well.
def xal_xif_meta_trig_syms(txt: str) -> XalStrList:
    r = try_parse_lisp(txt)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return None
    elif (al_truthy(string_eq_at(txt, 0, "(__xa_trait_meta")) or
        al_truthy(string_eq_at(txt, 0, "(__xa_impl_meta"))):
        return xal_xif_syms_str_loop([al_at(r, 1)], None)
    else:
        return xal_xif_syms_loop([al_at(r, 1)], None)

# Seed the transitive meta closure with the stub text of every pulled sibling signature and the metas of
# every sibling unit a direct trigger already pulled.
def xal_xif_closure_seed(snames: XalStrList, smap: XalVecMap, idxs: XalIntList, imap: XalIdxVecMap, acc: XalStrList) -> XalStrList:
    if (not (snames is None)):
        return xal_xif_closure_seed(tail(snames), smap, idxs, imap, cons(al_at(smap.get(head(snames)), 2), acc))
    elif (not (idxs is None)):
        return xal_xif_closure_seed(None, smap, tail(idxs), imap, append(al_at(imap.get(head(idxs)), 1), acc))
    else:
        return acc

# Pull each not-yet-pulled sibling unit (never self) providing a trigger, queueing its metas; returns (mods . texts).
def xal_xif_closure_idxs(idxs: XalIntList, self: int, imap: XalIdxVecMap, mods: XalIdxSet, texts: XalStrList):
    if (idxs is None):
        return cons(mods, texts)
    elif (al_num_eq(head(idxs), self) or (head(idxs) in mods)):
        return xal_xif_closure_idxs(tail(idxs), self, imap, mods, texts)
    else:
        return xal_xif_closure_idxs(tail(idxs), self, imap, map_put(mods, head(idxs), True), append(al_at(imap.get(head(idxs)), 1), texts))

# Resolve every symbol token against the trigger map, pulling the units that define them; returns (mods . texts).
def xal_xif_closure_add(toks: XalStrList, self: int, ictx: list[Any], mods: XalIdxSet, texts: XalStrList):
    if (toks is None):
        return cons(mods, texts)
    else:
        r = xal_xif_closure_idxs(xal_xif_trig_idxs(head(toks), al_at(ictx, 1)), self, al_at(ictx, 0), mods, texts)
        return xal_xif_closure_add(tail(toks), self, ictx, head(r), tail(r))

# Worklist closure: a type alias, struct, or data name mentioned by a pulled stub or meta pulls its defining
# unit's metas too, so a `!T` alias defined in a third unit still expands in the caller's stubs (U7).
def xal_xif_meta_closure(texts: XalStrList, self: int, ictx: list[Any], mods: XalIdxSet) -> XalIdxSet:
    if (texts is None):
        return mods
    else:
        r = xal_xif_closure_add(xal_xif_meta_trig_syms(head(texts)), self, ictx, mods, tail(texts))
        return xal_xif_meta_closure(tail(r), self, ictx, head(r))

# Collect the caller's external references that some user unit defines over a stdlib export (U4).
def xal_xif_ustd_scan(cbin: str, pos: int, n: int, ovr: XalStrSet, acc: XalStrSet) -> XalStrSet:
    if (pos >= n):
        return acc
    else:
        tok, np = xal_read_str_at(cbin, pos)
        return xal_xif_ustd_scan(cbin, np, n, ovr, (map_put(acc, tok, True) if (string_downcase(tok) in ovr) else acc))

# Format `(xif-ustd "<name>")` items: the named stdlib function is a sibling unit's user definition.
def xal_xif_ustd_items(names: XalStrList, acc: XalStrList) -> XalStrList:
    if (names is None):
        return acc
    else:
        return xal_xif_ustd_items(tail(names), cons(bytes_concat(["(xif-ustd ", format_sexp(head(names)), ")\n"]), acc))

# Metadata texts of a set of pulled sibling units, in index order.
def xal_xif_mods_metas(idxs: XalIntList, imap: XalIdxVecMap, acc: XalStrList) -> XalStrList:
    if (idxs is None):
        return acc
    else:
        return xal_xif_mods_metas(tail(idxs), imap, append(al_at(imap.get(head(idxs)), 1), acc))

# Add the mangled impl-helper names of one `__xa_impl_meta` text that some sibling unit actually defines.
def xal_xif_impl_names_of(m: str, smap: XalVecMap, acc: XalStrSet) -> XalStrSet:
    r = try_parse_lisp(m)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return acc
    else:
        fs = al_at(r, 1)
        f = (head(fs) if pairp(fs) else None)
        if (pairp(f) and (xal_list_len(f) >= 4)):
            return xal_xif_impl_names_loop(nth(3, f), smap, acc)
        else:
            return acc

# Collect each `("<method>" "<mangled>")` pair's mangled name that the manifest's signature map knows.
def xal_xif_impl_names_loop(ps: Any, smap: XalVecMap, acc: XalStrSet) -> XalStrSet:
    if (not pairp(ps)):
        return acc
    else:
        p = head(ps)
        nm = (nth(1, p) if (pairp(p) and pairp(tail(p)) and stringp(nth(1, p))) else None)
        return xal_xif_impl_names_loop(tail(ps), smap, (map_put(acc, nm, True) if (al_truthy(nm) and (nm in smap)) else acc))

# Fold every `__xa_impl_meta` of the pulled sibling units into the set of mangled impl-helper names.
def xal_xif_impl_names(metas: XalStrList, smap: XalVecMap, acc: XalStrSet) -> XalStrSet:
    if (metas is None):
        return acc
    else:
        return xal_xif_impl_names(tail(metas), smap, (
            xal_xif_impl_names_of(head(metas), smap, acc)
            if al_truthy(string_eq_at(head(metas), 0, "(__xa_impl_meta"))
            else acc
        ))

# Encode a sorted name list the way a unit's candidate-reference binary does (u32 length, then bytes).
def xal_xif_names_bin(names: XalStrList, acc: XalStrList) -> str:
    if (names is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_xif_names_bin(tail(names), cons((bytes_u32(al_len(head(names))) + head(names)), acc))

# Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
# the transitive meta closure), the sorted sibling signature names it references, and the mangled Wave-T9C impl-helper
# names those units publish: `(vec mods snames impl-bin)`. A unit that calls a trait method never spells an impl
# helper, because Pass B rewrites the call to one only after the linker has fixed the unit's externs and stubs, so
# those names are added here or the direct dispatch would reach an undeclared symbol.
def xal_xif_mods_for(self: int, cbin: str, pbin: str, ibin: str, ictx: list[Any]) -> list[Any]:
    r1 = xal_xif_scan_cands(cbin, 0, al_len(cbin), self, ictx, {}, {})
    m1 = (
        al_at(r1, 0)
        if al_num_eq(al_len(pbin), 0)
        else xal_xif_scan_meta_trigs(pbin, 0, al_len(pbin), self, al_at(ictx, 1), al_at(r1, 0))
    )
    r2 = (
        [m1, al_at(r1, 1)]
        if al_num_eq(al_len(ibin), 0)
        else xal_xif_scan_imports(ibin, 0, al_len(ibin), self, ictx, m1, al_at(r1, 1))
    )
    snames = xal_sort_str_list(map_keys(al_at(r2, 1)))
    seed = xal_xif_closure_seed(snames, al_at(ictx, 2), map_keys(al_at(r2, 0)), al_at(ictx, 0), None)
    mods = xal_xif_meta_closure(seed, self, ictx, al_at(r2, 0))
    impls = xal_sort_str_list(map_keys(xal_xif_impl_names(xal_xif_mods_metas(xal_xif_sort_fx(map_keys(mods)), al_at(ictx, 0), None), al_at(ictx, 2), {})))
    return [
        mods,
        (snames if (impls is None) else xal_sort_str_list(append(impls, snames))),
        ("" if (impls is None) else xal_xif_names_bin(impls, None))
    ]

# Only the `(xif-meta ...)` items module `self`'s compile receives (or "" when none), the input of interface phase 2.
def xal_xif_meta_text_for(self: int, cbin: str, pbin: str, ibin: str, ictx: list[Any]) -> str:
    mods = al_at(xal_xif_mods_for(self, cbin, pbin, ibin, ictx), 0)
    m_items = (
        None
        if al_num_eq(xal_list_len(map_keys(mods)), 0)
        else xal_xif_meta_items(xal_xif_sort_fx(map_keys(mods)), al_at(ictx, 0), None)
    )
    if (m_items is None):
        return ""
    else:
        return bytes_concat(cons("(", append(reverse(m_items), [")\n"])))

# Interface item text for module `self` (or "" when it references no sibling interface names)
def xal_xif_text_for(self: int, cbin: str, pbin: str, ibin: str, ictx: list[Any]) -> str:
    return xal_xif_text_of(xal_xif_mods_for(self, cbin, pbin, ibin, ictx), cbin, ictx)

# Interface item text from an already computed `xal-xif-mods-for` result, so a caller that also needs its
# impl-helper names pays for the closure once.
def xal_xif_text_of(ms: list[Any], cbin: str, ictx: list[Any]) -> str:
    mods = al_at(ms, 0)
    snames = al_at(ms, 1)
    ustd = xal_xif_ustd_scan(cbin, 0, al_len(cbin), al_at(ictx, 4), {})
    if (al_num_eq(xal_list_len(map_keys(mods)), 0) and
        (snames is None) and
        al_num_eq(xal_list_len(map_keys(ustd)), 0)):
        return ""
    else:
        midx = xal_xif_sort_fx(map_keys(mods))
        m_items = xal_xif_meta_items(midx, al_at(ictx, 0), None)
        s_items = xal_xif_sig_items(snames, al_at(ictx, 2), None)
        u_items = xal_xif_ustd_items(xal_sort_str_list(map_keys(ustd)), None)
        if ((m_items is None) and (s_items is None) and (u_items is None)):
            return ""
        else:
            return bytes_concat(cons("(", append(reverse(m_items), append(reverse(s_items), append(reverse(u_items), [")\n"])))))

# Drop extern entries shadowed by a unit's own XIF1-declared generated or typed definitions.
def xal_xif_drop_self[V](exts: list[tuple[str, V]], self_names: XalStrSet, acc: list[tuple[str, V]]) -> list[tuple[str, V]]:
    if (exts is None):
        return reverse(acc)
    else:
        return xal_xif_drop_self(tail(exts), self_names, (acc if (head(head(exts)) in self_names) else cons(head(exts), acc)))

# Combine per-unit structural declaration hashes into one manifest-wide hash for cache coherence.
def xal_collect_global_decls_h16(sums: XalVecList, has_any: bool, acc: XalStrList) -> str:
    if (sums is None):
        if al_truthy(has_any):
            return xal_hash16_multi(reverse(acc))
        else:
            return ""
    else:
        dbin = al_at(head(sums), 7)
        return xal_collect_global_decls_h16(tail(sums), (has_any if al_truthy(has_any) else al_bool((al_len(dbin) > 0))), cons(dbin, acc))

# Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning.
def xal_mac_tolower(c: int) -> int:
    if ((c >= 65) and (c <= 90)):
        return al_wrap((c + 32))
    else:
        return c

# Check whether a byte terminates a Lisp symbol token during defmacro prescanning.
def xal_mac_delim_p(c: int) -> bool:
    return (
        al_bool((c <= 32)) or
        (
            al_bool(al_num_eq(c, 40)) or
            (
                al_bool(al_num_eq(c, 41)) or
                (
                    al_bool(al_num_eq(c, 59)) or
                    (
                        al_bool(al_num_eq(c, 34)) or
                        (al_bool(al_num_eq(c, 39)) or (al_bool(al_num_eq(c, 44)) or al_bool(al_num_eq(c, 96))))
                    )
                )
            )
        )
    )

# Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search.
def xal_mac_skip_cmt(s: str, i: int, n: int) -> int:
    nl = bytes_find_byte(s, i, 10)
    if (nl < 0):
        return n
    else:
        return nl

# Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning.
def xal_mac_skip_str(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    else:
        c = al_at(s, i)
        if al_num_eq(c, 34):
            return al_wrap((i + 1))
        elif (al_num_eq(c, 92) and (al_wrap((i + 1)) < n)):
            return xal_mac_skip_str(s, al_wrap((i + 2)), n)
        else:
            return xal_mac_skip_str(s, al_wrap((i + 1)), n)

# Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword.
def xal_mac_match_at_p(s: str, i: int, n: int) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (True if al_num_eq(al_wrap((i + 8)), n) else xal_mac_delim_p(al_at(s, al_wrap((i + 8)))))
                                        if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 7)))), 111)
                                        else None
                                    )
                                    if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 6)))), 114)
                                    else None
                                )
                                if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 5)))), 99)
                                else None
                            )
                            if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 4)))), 97)
                            else None
                        )
                        if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 3)))), 109)
                        else None
                    )
                    if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 2)))), 102)
                    else None
                )
                if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 1)))), 101)
                else None
            )
            if al_num_eq(xal_mac_tolower(al_at(s, i)), 100)
            else None
        )
        if (al_wrap((i + 8)) <= n)
        else None
    )

# Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning.
def xal_mac_bar_unesc(c: int) -> int:
    if al_num_eq(c, 110):
        return 10
    elif al_num_eq(c, 116):
        return 9
    elif al_num_eq(c, 114):
        return 13
    elif al_num_eq(c, 34):
        return 34
    elif al_num_eq(c, 92):
        return 92
    else:
        return c

# Return the expected lowercase ASCII byte at offset pos of 'defmacro'.
def xal_mac_defmacro_byte(pos: int) -> int:
    if al_num_eq(pos, 0):
        return 100
    elif al_num_eq(pos, 1):
        return 101
    elif al_num_eq(pos, 2):
        return 102
    elif al_num_eq(pos, 3):
        return 109
    elif al_num_eq(pos, 4):
        return 97
    elif al_num_eq(pos, 5):
        return 99
    elif al_num_eq(pos, 6):
        return 114
    elif al_num_eq(pos, 7):
        return 111
    else:
        return -1

# Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'.
def xal_mac_scan_bar(s: str, idx: int, n: int, pos: int, ok: bool) -> tuple[bool, int]:
    if (idx >= n):
        return cons(None, n)
    else:
        c = al_at(s, idx)
        if al_num_eq(c, 124):
            return cons((al_bool(al_num_eq(pos, 8)) if al_truthy(ok) else None), al_wrap((idx + 1)))
        elif al_num_eq(c, 92):
            if (al_wrap((idx + 1)) >= n):
                return cons(None, n)
            else:
                uc = xal_mac_bar_unesc(al_at(s, al_wrap((idx + 1))))
                nok = (
                    (al_bool((pos < 8)) and al_bool(al_num_eq(xal_mac_tolower(uc), xal_mac_defmacro_byte(pos))))
                    if al_truthy(ok)
                    else None
                )
                return xal_mac_scan_bar(s, al_wrap((idx + 2)), n, al_wrap((pos + 1)), nok)
        else:
            nok = (
                (al_bool((pos < 8)) and al_bool(al_num_eq(xal_mac_tolower(c), xal_mac_defmacro_byte(pos))))
                if al_truthy(ok)
                else None
            )
            return xal_mac_scan_bar(s, al_wrap((idx + 1)), n, al_wrap((pos + 1)), nok)

# Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro.
def xal_may_have_defmacro_loop(s: str, i: int, n: int, prev_delim: bool) -> bool:
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if al_num_eq(c, 59):
            return xal_may_have_defmacro_loop(s, xal_mac_skip_cmt(s, al_wrap((i + 1)), n), n, True)
        elif al_num_eq(c, 34):
            return xal_may_have_defmacro_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, True)
        elif (al_truthy(prev_delim) and al_num_eq(c, 124)):
            res = xal_mac_scan_bar(s, al_wrap((i + 1)), n, 0, True)
            if al_truthy(head(res)):
                return True
            else:
                return xal_may_have_defmacro_loop(s, tail(res), n, True)
        elif al_truthy(xal_mac_delim_p(c)):
            return xal_may_have_defmacro_loop(s, al_wrap((i + 1)), n, True)
        elif (al_truthy(prev_delim) and al_truthy(xal_mac_match_at_p(s, i, n))):
            return True
        else:
            return xal_may_have_defmacro_loop(s, al_wrap((i + 1)), n, None)

# Rule out ordinary macro-free units with native byte search before the exact lexical scan.
# A vertical bar keeps the slow path: escapes can spell defmacro without that byte substring.
# local
def xal_may_have_defmacro_p(s: str | None) -> bool:
    return (
        (
            (lambda n: xal_may_have_defmacro_loop(s, xal_skip_shebang(s, n), n, True))(al_len(s))
            if ((bytes_find_byte(s, 0, 124) >= 0) or (string_find(string_downcase(s), "defmacro", 0) >= 0))
            else None
        )
        if al_truthy(s)
        else None
    )

# Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro.
# !caps: (!fs-ro !try)
def xal_any_has_defmacro_loop_with(fstats, src_map):
    if (fstats is None):
        return (None, None)
    else:
        fs = head(fstats)
        idx = al_at(fs, 0)
        p = al_at(fs, 1)
        h16 = al_at(fs, 4)
        cached = (src_map.get(idx) if al_truthy(src_map) else None)
        src = (cached if al_truthy(cached) else xal_read_matching_source(p, h16))
        if (src is None):
            return (None, ("Source changed during XAO build: " + p))
        elif al_truthy(xal_may_have_defmacro_p(src)):
            return (True, None)
        else:
            return xal_any_has_defmacro_loop_with(tail(fstats), src_map)

# Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro.
# !caps: (!fs-ro !try)
def xal_any_has_defmacro_loop(fstats):
    return xal_any_has_defmacro_loop_with(fstats, None)

# Read every manifest unit source (verified against its scan-time SHA-256), returning the digests and sources in order.
# !caps: (!fs-ro !try)
def xal_package_unit_srcs_loop(fstats: XalVecList, shas_rev: XalStrList, srcs_rev: XalStrList):
    if (fstats is None):
        return (reverse(shas_rev), reverse(srcs_rev), None)
    else:
        fs = head(fstats)
        p = al_at(fs, 1)
        h16 = al_at(fs, 4)
        src = xal_read_matching_source(p, h16)
        if (src is None):
            return (None, None, ("Source changed during XAO build: " + p))
        else:
            return xal_package_unit_srcs_loop(tail(fstats), cons(h16, shas_rev), cons(src, srcs_rev))

# Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items.
def xal_prelude_macro_names_loop(items, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        if (pairp(it) and symbolp(head(it))):
            tag = string_downcase(str(head(it)))
            if (al_equal(tag, "xao-pre-item") and
                pairp(tail(it)) and
                pairp(tail(tail(it))) and
                (tail(tail(tail(it))) is None)):
                form = nth(2, it)
                if (pairp(form) and
                    symbolp(head(form)) and
                    al_equal(string_downcase(str(head(form))), "defmacro") and
                    pairp(tail(form)) and
                    symbolp(nth(1, form))):
                    return xal_prelude_macro_names_loop(tail(items), map_put(acc, string_downcase(str(nth(1, form))), True))
                else:
                    return xal_prelude_macro_names_loop(tail(items), acc)
            elif (al_equal(tag, "xao-pre-alias") or
                (al_equal(tag, "xao-pre-types") and pairp(tail(it)) and (tail(tail(it)) is None))):
                return xal_prelude_macro_names_loop(tail(items), acc)
            else:
                return None
        else:
            return None

# Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion.
# !caps: !try
def xal_prelude_macro_names(pre_txt):
    pr = xal_dup_parse(pre_txt)
    if al_truthy(head(pr)):
        return xal_prelude_macro_names_loop(tail(pr), {})
    else:
        return None

# Conservatively scan a unit's source for defmacro/module/import/__xam_*/escapes/control bytes or any macro name in pmset.
def xal_unit_needs_mexp_loop(s, i, n, pmset):
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 10) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xal_unit_needs_mexp_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, pmset)
        elif (c < 32):
            return True
        elif al_num_eq(c, 59):
            return xal_unit_needs_mexp_loop(s, xal_mac_skip_cmt(s, al_wrap((i + 1)), n), n, pmset)
        elif al_num_eq(c, 34):
            return xal_unit_needs_mexp_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, pmset)
        elif (al_num_eq(c, 124) or al_num_eq(c, 92)):
            return True
        elif al_truthy(xal_prescan_delim_p(c)):
            return xal_unit_needs_mexp_loop(s, al_wrap((i + 1)), n, pmset)
        else:
            e = xal_prescan_atom_end(s, i, n)
            if ((e < n) and
                (al_num_eq(al_at(s, e), 124) or
                    al_num_eq(al_at(s, e), 92) or
                    ((al_at(s, e) < 32) and
                        (not (al_num_eq(al_at(s, e), 9) or al_num_eq(al_at(s, e), 10) or al_num_eq(al_at(s, e), 13)))))):
                return True
            else:
                tok = string_downcase(al_sub(s, i, e))
                tl = al_len(tok)
                if (al_equal(tok, "defmacro") or al_equal(tok, "module") or al_equal(tok, "import")):
                    return True
                elif ((tl >= 6) and al_truthy(string_eq_at(tok, 0, "__xam_"))):
                    return True
                elif (tok in pmset):
                    return True
                else:
                    return xal_unit_needs_mexp_loop(s, e, n, pmset)

# Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true).
def xal_unit_needs_mexp_p(src, pmset):
    if ((pmset is None) or (src is None)):
        return True
    else:
        n = al_len(src)
        return xal_unit_needs_mexp_loop(src, xal_skip_shebang(src, n), n, pmset)

# Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit.
def xal_xme_path(cache_dir: str, comp_key: str, idx: int, src_sha: str, pre_sha: str) -> str:
    return xal_path_join(cache_dir, ("xme_" + xal_sha256_multi_hex([comp_key, "xme3", str(idx), src_sha, pre_sha]) + ".xme"))

# Probe HMAC-authenticated .xme expanded units (skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses.
# !caps: (!fs-ro !try)
def xal_xme_collect_loop(fstats: XalVecList, src_shas: XalStrList, srcs: XalStrList, pmset, pre_path: str, pre_sha: str, comp_key: str, cache_dir: str, compiler_bin: str, secret: str, queued: XalStrSet, jobs_rev: XalVecList, entries_rev: list[Any]):
    if (fstats is None):
        return (reverse(jobs_rev), reverse(entries_rev))
    else:
        fs = head(fstats)
        idx = al_at(fs, 0)
        p = al_at(fs, 1)
        sz = al_at(fs, 2)
        h16 = al_at(fs, 4)
        src_sha = head(src_shas)
        src = head(srcs)
        if (not al_truthy(xal_unit_needs_mexp_p(src, pmset))):
            return xal_xme_collect_loop(tail(fstats), tail(src_shas), tail(srcs), pmset, pre_path, pre_sha, comp_key, cache_dir, compiler_bin, secret, queued, jobs_rev, cons(cons(None, fs), entries_rev))
        else:
            xp = xal_xme_path(cache_dir, comp_key, idx, src_sha, pre_sha)
            need = (al_bool((not (xp in queued))) and al_bool((not al_truthy(xal_authentic_p(secret, xp)))))
            queued2 = (map_put(queued, xp, True) if al_truthy(need) else queued)
            jobs2 = (
                cons(
                    [
                        sym("mexp"),
                        compiler_bin,
                        p,
                        pre_path,
                        [cache_dir, idx, h16, src_sha, pre_sha, comp_key],
                        xp,
                        sz,
                        secret
                    ],
                    jobs_rev
                )
                if al_truthy(need)
                else jobs_rev
            )
            return xal_xme_collect_loop(tail(fstats), tail(src_shas), tail(srcs), pmset, pre_path, pre_sha, comp_key, cache_dir, compiler_bin, secret, queued2, jobs2, cons(cons(True, xp), entries_rev))

# Authenticate and hash cached .xme expanded units while collecting per-unit wave-defined macro and unqualified
# import owners from each authenticated `.xme` header and passing skipped no-op unit fstats through directly.
# !caps: (!fs-ro !try)
def xal_xme_load_fstats(entries: list[Any], secret: str, idx: int, paths_rev: XalStrList, fstats_rev: XalVecList, mowners: dict[str, int], iowners: dict[str, int]):
    if (entries is None):
        return (reverse(paths_rev), reverse(fstats_rev), mowners, iowners, None)
    else:
        ent = head(entries)
        if (head(ent) is None):
            fs = tail(ent)
            return xal_xme_load_fstats(tail(entries), secret, al_wrap((idx + 1)), cons(al_at(fs, 1), paths_rev), cons(fs, fstats_rev), mowners, iowners)
        else:
            xp = tail(ent)
            txt = xal_read_authentic(secret, xp)
            if (txt is None):
                return (None, None, {}, {}, ("Cannot read cached macro expansion: " + xp))
            else:
                meta = xal_parse_xme_meta(txt)
                if (meta is None):
                    return (None, None, {}, {}, ("Malformed cached macro expansion metadata: " + xp))
                else:
                    return xal_xme_load_fstats(tail(entries), secret, al_wrap((idx + 1)), cons(xp, paths_rev), cons([idx, xp, al_len(txt), 0, xal_hash16(txt)], fstats_rev), xal_put_owner(head(meta), idx, mowners), xal_put_owner(tail(meta), idx, iowners))

# When any manifest file has a defmacro, extract and cache the shared macro prelude (.xmp) and expand only affected units in parallel (.xme), reusing src-map when no macros exist; returns (values eff-paths eff-fstats eff-src-map pre-txt xme-mowners xme-iowners err).
# !caps: (!io !fs !exec !actors !try)
def xal_prepare_macro_fstats_with(user_paths, fstats, src_map, comp_key, cache_dir, compiler_bin, secret, nw):
    has_mac, herr = xal_any_has_defmacro_loop_with(fstats, src_map)
    if al_truthy(herr):
        return (None, None, None, "", {}, {}, herr)
    elif (has_mac is None):
        return (user_paths, fstats, src_map, "", {}, {}, None)
    else:
        eff_p, eff_f, pre_txt, xme_m, xme_i, err = xal_prepare_macro_fstats(user_paths, fstats, comp_key, cache_dir, compiler_bin, secret, nw)
        return (eff_p, eff_f, None, pre_txt, xme_m, xme_i, err)

# Path of the authenticated memo of the macro prelude extracted from one exact ordered list of unit sources: the
# extraction is a pure function of the compiler and those sources, so a plan miss over unchanged sources (warm objects)
# skips re-parsing every unit in a compiler process.
def xal_prelude_memo_path(cache_dir: str, comp_key: str, src_shas: XalStrList) -> str:
    return xal_path_join(cache_dir, ("xmq_" + xal_sha256_multi_hex(cons(comp_key, cons("xmpq1", src_shas))) + ".xmq"))

# Package the unit sources (one quoted string per unit, in manifest order) as the macro-prelude extractor's input.
def xal_package_all_src(srcs: XalStrList, acc: XalStrList) -> str:
    if (srcs is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_package_all_src(tail(srcs), cons("\n", cons(format_sexp(head(srcs)), acc)))

# Run the compiler's whole-manifest macro-prelude extraction over the packaged unit sources, returning
# (values prelude-text nil) or (values nil error).
# !caps: (!fs !exec !try)
def xal_extract_macro_prelude(srcs: XalStrList, compiler_bin: str, cache_dir: str, ts: str):
    all_tmp = xal_path_join(cache_dir, (".tmp_mall_" + ts + ".aln"))
    pre_tmp = xal_path_join(cache_dir, (".tmp_mpre_out_" + ts + ".aln"))
    wr = xa_try((lambda : bytes_write_file(xal_package_all_src(srcs, None), all_tmp, 420)))
    if (not al_eq(al_at(wr, 0), sym("ok"))):
        sys_unlink(all_tmp)
        return (None, ("Failed writing macro prelude input: " + al_at(wr, 1)))
    else:
        res = sys_exec(
            [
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
        )
        rc = head(res)
        sys_unlink(all_tmp)
        if (not al_num_eq(rc, 0)):
            sys_unlink(pre_tmp)
            return (None, bytes_concat(
                [
                    "Compiler failed extracting manifest macro prelude (rc=",
                    str(rc),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            ))
        else:
            st = sys_stat(pre_tmp)
            if ((st is None) or (head(st) < 0)):
                sys_unlink(pre_tmp)
                return (None, "Compiler produced no macro prelude output")
            else:
                rd = ([sym("ok"), ""] if al_num_eq(head(st), 0) else xa_try((lambda : read_file(pre_tmp))))
                sys_unlink(pre_tmp)
                if (not al_eq(al_at(rd, 0), sym("ok"))):
                    return (None, ("Failed reading macro prelude output: " + al_at(rd, 1)))
                elif (not al_eq(al_at(try_parse_lisp(al_at(rd, 1)), 0), sym("ok"))):
                    return (None, "Compiler produced malformed manifest macro prelude")
                else:
                    return (al_at(rd, 1), None)

# Cache the extracted prelude (.xmp) and expand only the units that use its macros (.xme), in parallel.
# !caps: (!io !fs !exec !actors !try)
def xal_macro_fstats_from_prelude(pre_txt: str, user_paths: XalStrList, fstats: XalVecList, src_shas: XalStrList, srcs: XalStrList, comp_key: str, cache_dir: str, compiler_bin: str, secret: str, nw: int, ts: str):
    if al_num_eq(al_len(pre_txt), 0):
        return (user_paths, fstats, "", {}, {}, None)
    else:
        pre_sha = xal_sha256_multi_hex([comp_key, "xmac2", pre_txt])
        pre_path = xal_path_join(cache_dir, ("xmp_" + pre_sha + ".xmp"))
        existing_pre = xal_read_authentic(secret, pre_path)
        pre_res = (
            [sym("ok"), True]
            if ((not (existing_pre is None)) and al_equal(existing_pre, pre_txt))
            else xa_try((lambda : xal_atomic_write_auth_ts(secret, pre_txt, pre_path, 420, "xmp", ts)))
        )
        if (not al_eq(al_at(pre_res, 0), sym("ok"))):
            xal_cleanup_atomic_tmps(pre_path, "xmp", ts)
            return (None, None, "", {}, {}, ("Failed writing macro prelude cache: " + pre_path + " (" + al_at(pre_res, 1) + ")"))
        elif (not al_truthy(al_at(pre_res, 1))):
            return (None, None, "", {}, {}, ("Failed writing macro prelude cache: " + pre_path))
        else:
            pmset = xal_prelude_macro_names(pre_txt)
            jobs, entries = xal_xme_collect_loop(fstats, src_shas, srcs, pmset, pre_path, pre_sha, comp_key, cache_dir, compiler_bin, secret, {}, None, None)
            jerr = xal_run_compile_jobs(jobs, nw)
            if al_truthy(jerr):
                return (None, None, "", {}, {}, jerr)
            else:
                eff_paths, eff_fstats, xme_m, xme_i, lerr = xal_xme_load_fstats(entries, secret, 0, None, None, {}, {})
                if al_truthy(lerr):
                    return (None, None, "", {}, {}, lerr)
                else:
                    return (eff_paths, eff_fstats, pre_txt, xme_m, xme_i, None)

# When any manifest file has a defmacro, extract (or reuse the memoized) shared macro prelude (.xmp) and expand only
# affected units in parallel (.xme).
# !caps: (!io !fs !exec !actors !try)
def xal_prepare_macro_fstats(user_paths: XalStrList, fstats: XalVecList, comp_key: str, cache_dir: str, compiler_bin: str, secret: str, nw: int):
    has_mac, herr = xal_any_has_defmacro_loop(fstats)
    if al_truthy(herr):
        return (None, None, "", {}, {}, herr)
    elif (has_mac is None):
        return (user_paths, fstats, "", {}, {}, None)
    else:
        src_shas, srcs, cerr = xal_package_unit_srcs_loop(fstats, None, None)
        if al_truthy(cerr):
            return (None, None, "", {}, {}, cerr)
        else:
            ts = str(sys_time_ns())
            memo_path = xal_prelude_memo_path(cache_dir, comp_key, src_shas)
            memo = xal_read_authentic(secret, memo_path)
            if (not (memo is None)):
                return xal_macro_fstats_from_prelude(memo, user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)
            else:
                pre_txt, perr = xal_extract_macro_prelude(srcs, compiler_bin, cache_dir, ts)
                if al_truthy(perr):
                    return (None, None, "", {}, {}, perr)
                else:
                    mw = xa_try((lambda : xal_atomic_write_auth_ts(secret, pre_txt, memo_path, 420, "xmq", ts)))
                    if (al_eq(al_at(mw, 0), sym("ok")) and al_truthy(al_at(mw, 1))):
                        None
                    else:
                        xal_cleanup_atomic_tmps(memo_path, "xmq", ts)
                    return xal_macro_fstats_from_prelude(pre_txt, user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)

# Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses.
# !caps: (!fs-ro !try)
def xal_plan_user_objs(orig_paths, paths, hashes, sizes, sums, idx, compiler_bin, compiler_key, cache_dir, secret, gmap, umap, cmap, mod_sig_map, global_decls_h16, ictx, tgt_tag, used_ids, x2paths_rev, jobs_rev, uhits, umisses, raws_map):
    if (paths is None):
        return [reverse(x2paths_rev), reverse(jobs_rev), uhits, umisses, raws_map]
    else:
        orig_path = head(orig_paths)
        src_path = head(paths)
        src_h16 = head(hashes)
        src_sz = head(sizes)
        sum_2 = head(sums)
        base_id = ("o" + xal_hash8(orig_path) + "_")
        obj_id = ((base_id + str(idx) + "_") if (base_id in used_ids) else base_id)
        nused = map_put(used_ids, obj_id, True)
        cbin = al_at(sum_2, 5)
        pbin = al_at(sum_2, 10)
        ibin = al_at(sum_2, 6)
        xms = xal_xif_mods_for(idx, cbin, pbin, ibin, ictx)
        xcbin = (cbin if al_num_eq(al_len(al_at(xms, 2)), 0) else (cbin + al_at(xms, 2)))
        exts_raw = (
            xal_collect_externs_bin(xcbin, 0, al_len(xcbin), gmap, umap, cmap, None)
            if al_num_eq(al_len(ibin), 0)
            else (
                lambda self_sigs:
                    (
                        lambda em0:
                            (
                                lambda em1:
                                    xal_map_to_alist(map_keys(em1), em1, None)
                            )(xal_collect_import_externs(ibin, 0, al_len(ibin), mod_sig_map, self_sigs, em0))
                    )(xal_collect_externs_map(xcbin, 0, al_len(xcbin), gmap, umap, cmap, {}))
            )(xal_collect_tbin_set(al_at(sum_2, 4), 0, al_len(al_at(sum_2, 4)), {}))
        )
        selfrec = (al_at(ictx, 0)).get(idx)
        exts = xal_sort_by_car_str(xal_xif_drop_self(exts_raw, xal_xif_self_names(al_at(selfrec, 2), {}), None))
        ext_bytes = (xal_format_externs(exts) + xal_xif_items_with_pins(xal_xif_text_of(xms, cbin, ictx), xal_xif_pin_for(ictx, idx)))
        key_parts = (
            [compiler_key, "xif5", obj_id, src_h16, ext_bytes]
            if al_num_eq(al_len(global_decls_h16), 0)
            else [compiler_key, "xif5", obj_id, src_h16, ext_bytes, global_decls_h16]
        )
        key16 = xal_hash16_multi(key_parts)
        raw_stem = xal_strip_ext(xal_path_basename(orig_path))
        stem = xal_safe_stem(raw_stem, ("eng" + str(idx)))
        x2path = xal_path_join(cache_dir, (stem + "_" + key16 + ".xao2"))
        raw_hit = xal_read_authentic(secret, x2path)
        if al_truthy(raw_hit):
            return xal_plan_user_objs(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1)), compiler_bin, compiler_key, cache_dir, secret, gmap, umap, cmap, mod_sig_map, global_decls_h16, ictx, tgt_tag, nused, cons(x2path, x2paths_rev), jobs_rev, al_wrap((uhits + 1)), umisses, map_put(raws_map, x2path, raw_hit))
        else:
            tc_mode = (tail(tgt_tag) if pairp(tgt_tag) else "")
            real_tgt = (head(tgt_tag) if pairp(tgt_tag) else tgt_tag)
            job = [
                sym("user"),
                compiler_bin,
                src_path,
                obj_id,
                [stem, ext_bytes, cache_dir, idx, src_h16, orig_path, real_tgt, tc_mode],
                x2path,
                src_sz,
                secret
            ]
            return xal_plan_user_objs(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1)), compiler_bin, compiler_key, cache_dir, secret, gmap, umap, cmap, mod_sig_map, global_decls_h16, ictx, tgt_tag, nused, cons(x2path, x2paths_rev), cons(job, jobs_rev), uhits, al_wrap((umisses + 1)), raws_map)

# Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map.
# !caps: (!fs-ro !try)
def xal_plan_all_objs(orig_paths, paths, hashes, sizes, sums, cfg, raws_map):
    gmap = al_at(cfg, 3)
    umap = al_at(cfg, 4)
    cmap = al_at(cfg, 5)
    tgt_tag = al_vec_get_or(cfg, 8, None)
    mod_sig_map = xal_build_mod_sig_map(sums, gmap, umap, cmap)
    gdecls = xal_collect_global_decls_h16(sums, None, None)
    r = xal_plan_user_objs(orig_paths, paths, hashes, sizes, sums, 0, al_at(cfg, 0), al_at(cfg, 1), al_at(cfg, 2), al_at(cfg, 6), gmap, umap, cmap, mod_sig_map, gdecls, al_at(cfg, 7), tgt_tag, {}, None, None, 0, 0, raws_map)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))

# Convert nanoseconds to rounded tenths of a millisecond for build timing summaries.
def xal_ns_to_ms10(ns: int) -> int:
    return al_wrap((al_wrap((ns + 50000)) // 100000))

# Format tenths of a millisecond as '<whole>.<frac>'.
def xal_fmt_ms10(ms10: int) -> str:
    return (str(al_wrap((ms10 // 10))) + "." + str((ms10 % 10)))

# Clean up an unused preflight staging directory when a build aborts before ELF publication.
# !caps: !exec
def xal_cleanup_stage_info(stage_info):
    if (al_truthy(stage_info) and al_eq(al_at(stage_info, 0), sym("stage"))):
        return xal_rm_empty_stage(al_at(stage_info, 1))
    else:
        return None

# Shared load+link tail for both plan-hit fast path and full incremental build path
# !caps: (!io !fs !exec !actors !try)
def xal_finish_build_staged(all_x2s, verified_raws, raws_map, meta, t_tot0, scan_ns, comp_ns, stage_info):
    out_elf = al_at(meta, 0)
    manifest_path = al_at(meta, 1)
    compiler_bin = al_at(meta, 2)
    cache_dir = al_at(meta, 3)
    n_user = al_at(meta, 4)
    include_stdlib = al_at(meta, 5)
    hits = al_at(meta, 6)
    misses_tot = al_at(meta, 7)
    uhits = al_at(meta, 8)
    umisses = al_at(meta, 9)
    rt_hit = al_at(meta, 10)
    std_hit = al_at(meta, 11)
    nw = al_at(meta, 12)
    bss_size = al_at(meta, 13)
    t_load0 = sys_time_ns()
    eff_stage = (
        [sym("priv"), al_at(stage_info, 1), str(sys_time_ns())]
        if (al_truthy(stage_info) and al_eq(al_at(stage_info, 0), sym("priv")))
        else stage_info
    )
    loaded, lerr = xal_load_xao2_seq_map(al_at(meta, 14), all_x2s, verified_raws, raws_map, None)
    if al_truthy(lerr):
        xal_cleanup_stage_info(stage_info)
        return (None, lerr)
    else:
        rt_obj = map_put(head(loaded), 2, True)
        all_objs = cons(rt_obj, tail(loaded))
        load_ns = al_wrap((sys_time_ns() - t_load0))
        t_link0 = sys_time_ns()
        lstats, lkerr = xal_link_xao_objects_staged(all_objs, out_elf, bss_size, nw, eff_stage)
        if al_truthy(lkerr):
            xal_cleanup_stage_info(stage_info)
            return (None, lkerr)
        else:
            link_ns = al_wrap((sys_time_ns() - t_link0))
            tot_ns = al_wrap((sys_time_ns() - t_tot0))
            return ([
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

# Shared load+link tail without preflight staging info.
# !caps: (!io !fs !exec !actors !try)
def xal_finish_build(all_x2s, verified_raws, meta, t_tot0, scan_ns, comp_ns):
    return xal_finish_build_staged(all_x2s, verified_raws, None, meta, t_tot0, scan_ns, comp_ns, None)

# Main incremental build entry: returns (values stats-vec err-or-nil)
# Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
# `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
# (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
def xal_reap_stale_tmps_script() -> str:
    return ("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; " + "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" " + "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; ")

# Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
# the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
# key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
# Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
# old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
# without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
# Regular, user-owned, non-symlink files directly inside the validated cache dir only.
def xal_reap_old_format_script() -> str:
    return ("/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" " + "-regextype posix-extended -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' " + "-exec /bin/sh -c 'for f; do case \"$f\" in " + "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; " + "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; " + "esac; done' _ {} + 2>/dev/null || true; ")

# Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`.
def xal_hex_run_p(s, i, rem):
    if (rem <= 0):
        return True
    else:
        b = al_at(s, i)
        if (((b >= 48) and (b <= 57)) or ((b >= 97) and (b <= 102))):
            return xal_hex_run_p(s, al_wrap((i + 1)), al_wrap((rem - 1)))
        else:
            return None

# Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys).
def xal_legacy_hex16_before_p(s, end):
    return (
        (
            xal_hex_run_p(s, al_wrap((end - 16)), 16)
            if al_num_eq(al_at(s, al_wrap((end - 17))), 95)
            else None
        )
        if (end >= 18)
        else None
    )

# Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]).
def xal_may_be_legacy_entry_p(name):
    n = al_len(name)
    if ((n >= 12) and
        al_truthy(string_eq_at(name, 0, "_sigs_v")) and
        (al_at(name, 7) >= 49) and
        (al_at(name, 7) <= 53)):
        return True
    elif ((n >= 12) and al_truthy(string_eq_at(name, 0, "_plan_v1.bin"))):
        return True
    elif ((n >= 23) and al_truthy(string_eq_at(name, al_wrap((n - 5)), ".xao2"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 5)))
    elif ((n >= 27) and al_truthy(string_eq_at(name, al_wrap((n - 9)), ".xao2.mac"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 9)))
    elif ((n >= 22) and al_truthy(string_eq_at(name, al_wrap((n - 4)), ".xif"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 4)))
    elif ((n >= 26) and al_truthy(string_eq_at(name, al_wrap((n - 8)), ".xif.mac"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 8)))
    elif ((n >= 22) and al_truthy(string_eq_at(name, al_wrap((n - 4)), ".xme"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 4)))
    elif ((n >= 26) and al_truthy(string_eq_at(name, al_wrap((n - 8)), ".xme.mac"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 8)))
    else:
        return None

# Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed.
def xal_scan_reap_needs_loop(ents, need_tmp, need_old):
    if ((ents is None) or (al_truthy(need_tmp) and al_truthy(need_old))):
        return (need_tmp, need_old)
    else:
        nm = head(ents)
        nt = (
            need_tmp
            if al_truthy(need_tmp)
            else (string_eq_at(nm, 0, ".tmp_") if (al_len(nm) >= 5) else None)
        )
        no = (need_old if al_truthy(need_old) else xal_may_be_legacy_entry_p(nm))
        return xal_scan_reap_needs_loop(tail(ents), nt, no)

# Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches.
# !caps: (!fs-ro !try)
def xal_cache_reap_needs(dir):
    rd = xa_try((lambda : sys_readdir(dir)))
    if al_eq(al_at(rd, 0), sym("ok")):
        return xal_scan_reap_needs_loop(al_at(rd, 1), None, None)
    else:
        return (True, True)

# POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
# using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
def xal_check_cache_entries_script():
    return ("_ce_find() { bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 " + "\\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; " + "set --; _cnt=0; _over=0; " + "for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do " + "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; " + "_cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; " + "set -- \"$@\" \"$_e\"; done; " + "if [ \"$_over\" -eq 1 ]; then _ce_find; " + "elif [ $# -gt 0 ]; then " + "if _cs=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null); then " + "_nl=$(printf '\\n_'); _nl=${_nl%_}; " + "set -f; IFS=$_nl; for _ln in $_cs; do " + "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; " + "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && " + "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; " + "done; unset IFS; set +f; else _ce_find; fi; fi; ")

# Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL).
def xal_has_bad_ctrl_loop(s, i, n):
    if (i >= n):
        return None
    elif ((al_at(s, i) < 32) or al_num_eq(al_at(s, i), 127)):
        return True
    else:
        return xal_has_bad_ctrl_loop(s, al_wrap((i + 1)), n)

# Return true if a path contains unsafe ASCII control bytes.
def xal_has_bad_ctrl_p(s):
    if (s is None):
        return None
    else:
        return xal_has_bad_ctrl_loop(s, 0, al_len(s))

# Check whether a path is non-empty and begins with '/'.
def xal_abs_path_p(p):
    return (
        al_bool((not (p is None))) and
        (al_bool((al_len(p) > 0)) and al_bool(al_num_eq(al_at(p, 0), 47)))
    )

# Check whether a path segment list contains "." or ".." dot segments.
def xal_has_dot_seg_p(segs):
    if (segs is None):
        return None
    elif (al_equal(head(segs), ".") or al_equal(head(segs), "..")):
        return True
    else:
        return xal_has_dot_seg_p(tail(segs))

# Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK); an entry that cannot be probed
# (EACCES, ENOTDIR, ELOOP) counts as one, so prefix walks over user-supplied cache paths fail closed.
# !caps: (!fs-ro !try)
def xal_lstat_symlink_p(p):
    st = xal_lstat_or_err(p)
    return (
        al_eq(st, sym("err")) or
        (al_bool((not (st is None))) and al_bool(al_num_eq((nth(2, st) & 61440), 40960)))
    )

# Check via sys-stat whether a path exists and resolves to a directory.
# !caps: (!fs-ro !try)
def xal_dir_p(p):
    st = xal_stat_quiet(p)
    return (al_bool((not (st is None))) and al_bool((not (nth(3, st) is None))))

# Compare needle bytes against haystack starting at byte offset pos.
def xal_match_at_loop(hay, pos, needle, j, nlen):
    if (j >= nlen):
        return True
    elif al_num_eq(al_at(hay, al_wrap((pos + j))), al_at(needle, j)):
        return xal_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    else:
        return None

# Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match.
def xal_proc_env_find_loop(buf, pos, n, name, nlen):
    if (pos >= n):
        return None
    else:
        nul = bytes_find_byte(buf, pos, 0)
        end = (n if (nul < 0) else nul)
        elen = al_wrap((end - pos))
        if ((elen > nlen) and
            al_num_eq(al_at(buf, al_wrap((pos + nlen))), 61) and
            al_truthy(xal_match_at_loop(buf, pos, name, 0, nlen))):
            return cons(True, al_sub(buf, al_wrap((pos + al_wrap((nlen + 1)))), end))
        else:
            return xal_proc_env_find_loop(buf, al_wrap((end + 1)), n, name, nlen)

# Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
# !caps: (!fs-ro !exec !try)
def xal_getenv(name):
    pr = xa_try((lambda : read_file("/proc/self/environ")))
    if al_eq(al_at(pr, 0), sym("ok")):
        buf = al_at(pr, 1)
        hit = xal_proc_env_find_loop(buf, 0, al_len(buf), name, al_len(name))
        if (hit is None):
            return None
        else:
            return tail(hit)
    else:
        sh_cmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\""
        ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", name], "")
        if al_num_eq(nth(0, ex), 0):
            return nth(1, ex)
        else:
            return None

# Read physical current working directory via sys-getcwd under xa-try, returning nil on failure.
# !caps: (!fs-ro !try)
def xal_current_dir():
    r = xa_try((lambda : sys_getcwd()))
    if (al_eq(al_at(r, 0), sym("ok")) and al_truthy(xal_abs_path_p(al_at(r, 1)))):
        return al_at(r, 1)
    else:
        return None

# Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f);
# a component that cannot be probed resolves to nil like a missing one.
# !caps: (!fs-ro !try)
def xal_realpath_f_loop(cur, segs, hops, want_dir):
    if (hops > 40):
        return None
    elif (segs is None):
        if (al_truthy(want_dir) and
            al_truthy((lambda st: (al_bool((st is None)) or al_bool((nth(3, st) is None))))(xal_lstat_quiet(cur)))):
            return None
        else:
            return cur
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xal_realpath_f_loop(cur, rem, hops, want_dir)
        elif al_equal(seg, ".."):
            cst = xal_lstat_quiet(cur)
            if ((cst is None) or (nth(3, cst) is None)):
                return None
            else:
                return xal_realpath_f_loop(xal_abs_parent(cur), rem, hops, want_dir)
        else:
            next = (("/" + seg) if al_equal(cur, "/") else (cur + "/" + seg))
            st = xal_lstat_quiet(next)
            if ((not (st is None)) and al_num_eq((nth(2, st) & 61440), 40960)):
                tgt = xal_readlink_quiet(next)
                if ((tgt is None) or al_num_eq(al_len(tgt), 0) or al_truthy(xal_has_bad_ctrl_p(tgt))):
                    return None
                else:
                    ttrail = (al_bool((al_len(tgt) > 1)) and al_bool(al_num_eq(al_at(tgt, al_wrap((al_len(tgt) - 1))), 47)))
                    nwant = ((want_dir if al_truthy(want_dir) else ttrail) if (rem is None) else want_dir)
                    tsegs = xal_split_segs(tgt)
                    base = ("/" if al_truthy(xal_abs_path_p(tgt)) else cur)
                    return xal_realpath_f_loop(base, append(tsegs, rem), al_wrap((hops + 1)), nwant)
            elif (rem is None):
                if (al_truthy(want_dir) and ((st is None) or (nth(3, st) is None))):
                    return None
                else:
                    return next
            elif ((not (st is None)) and (not (nth(3, st) is None))):
                return xal_realpath_f_loop(next, rem, hops, want_dir)
            else:
                return None

# Resolve canonical absolute path via native syscalls without forking, or return nil on failure.
# !caps: (!fs-ro !try)
def xal_realpath_f(path):
    if ((path is None) or al_num_eq(al_len(path), 0) or al_truthy(xal_has_bad_ctrl_p(path))):
        return None
    else:
        want_dir = (
            al_bool((al_len(path) > 1)) and
            al_bool(al_num_eq(al_at(path, al_wrap((al_len(path) - 1))), 47))
        )
        abs_p = (
            path
            if al_truthy(xal_abs_path_p(path))
            else (lambda cwd: (None if (cwd is None) else xal_path_join(cwd, path)))(xal_current_dir())
        )
        if (abs_p is None):
            return None
        else:
            return xal_realpath_f_loop("/", xal_split_segs(abs_p), 0, want_dir)

# Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil.
# !caps: (!fs-ro !exec !try)
def xal_logical_cwd():
    phys = xal_current_dir()
    if (phys is None):
        return None
    else:
        pwd_raw = xal_getenv("PWD")
        if ((not (pwd_raw is None)) and
            al_truthy(xal_abs_path_p(pwd_raw)) and
            (not al_truthy(xal_has_bad_ctrl_p(pwd_raw)))):
            pwd_clean = xal_strip_trail_slashes(pwd_raw)
            if ((not al_truthy(xal_has_dot_seg_p(xal_split_segs(pwd_clean)))) and
                al_truthy(xal_dir_p(pwd_clean)) and
                al_equal(xal_realpath_f(pwd_clean), phys)):
                return pwd_clean
            else:
                return phys
        else:
            return phys

# Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
# !caps: (!fs-ro !try)
def xal_walk_abs_symlink_stack(segs, stk):
    if (segs is None):
        return None
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xal_walk_abs_symlink_stack(rem, stk)
        elif al_equal(seg, ".."):
            return xal_walk_abs_symlink_stack(rem, (None if (stk is None) else tail(stk)))
        else:
            next = (("/" + seg) if (stk is None) else (head(stk) + "/" + seg))
            if al_truthy(xal_lstat_symlink_p(next)):
                return next
            else:
                return xal_walk_abs_symlink_stack(rem, cons(next, stk))

# Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks.
# !caps: (!fs-ro !try)
def xal_check_abs_symlink_hit(abs_path):
    return xal_walk_abs_symlink_stack(xal_split_segs(abs_path), None)

# Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found.
# !caps: (!fs-ro !exec !try)
def xal_path_symlink_hit(path):
    if ((path is None) or al_num_eq(al_len(path), 0)):
        return None
    elif al_truthy(xal_has_bad_ctrl_p(path)):
        return path
    else:
        p = xal_strip_trail_slashes(path)
        if al_truthy(xal_abs_path_p(p)):
            return xal_check_abs_symlink_hit(p)
        else:
            lcwd = xal_logical_cwd()
            if (lcwd is None):
                return path
            else:
                return xal_check_abs_symlink_hit(xal_path_join(lcwd, p))

# Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files.
# !caps: (!fs-ro !exec !try)
def xal_prepare_cache_dir(path):
    if ((path is None) or
        al_num_eq(al_len(path), 0) or
        al_truthy(xal_has_bad_ctrl_p(path)) or
        (not (xal_path_symlink_hit(path) is None))):
        return None
    else:
        cpath = xal_strip_trail_slashes(path)
        lst = xal_lstat_or_err(cpath)
        if (al_eq(lst, sym("err")) or (al_truthy(lst) and al_num_eq((nth(2, lst) & 61440), 40960))):
            return None
        else:
            need_tmp, need_old = (xal_cache_reap_needs(cpath) if (al_truthy(lst) and al_truthy(nth(3, lst))) else (None, None))
            check = ("set -eu; umask 077; LC_ALL=C; export LC_ALL; " + "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "[ ! -L \"$cur\" ] || return 1; done; return 0; }; " + "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(/usr/bin/realpath -m -- \"$1\"); chk_pfx \"$directory\"; " + xal_sh_me_script() + xal_check_ancestors_script() + "[ -d \"$directory\" ] || /usr/bin/mkdir -p -- \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; " + "_ds=$(/usr/bin/stat -c '%u %a' -- \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; { [ \"$2\" = 700 ] || [ \"$2\" = 2700 ]; }; " + xal_check_cache_entries_script() + (xal_reap_stale_tmps_script() if al_truthy(need_tmp) else "") + (xal_reap_old_format_script() if al_truthy(need_old) else "") + "printf %s \"$directory\"")
            res = sys_exec(["/bin/sh", "-c", check, "_", cpath], "")
            if al_num_eq(head(res), 0):
                return head(tail(res))
            else:
                return None

# Strip trailing '/' bytes from a non-root path.
def xal_strip_trail_slashes_loop(p, hi):
    if ((hi > 1) and al_num_eq(al_at(p, al_wrap((hi - 1))), 47)):
        return xal_strip_trail_slashes_loop(p, al_wrap((hi - 1)))
    else:
        return al_sub(p, 0, hi)

# Return path with redundant trailing '/' characters removed while preserving "/".
def xal_strip_trail_slashes(p):
    n = al_len(p)
    if (n <= 1):
        return p
    else:
        return xal_strip_trail_slashes_loop(p, n)

# Tail-recursively split a POSIX path string on '/' into non-empty segments.
def xal_split_segs_loop(s, i, n, start, acc):
    if (i >= n):
        return reverse((cons(al_sub(s, start, i), acc) if (i > start) else acc))
    elif al_num_eq(al_at(s, i), 47):
        acc2 = (cons(al_sub(s, start, i), acc) if (i > start) else acc)
        return xal_split_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc2)
    else:
        return xal_split_segs_loop(s, al_wrap((i + 1)), n, start, acc)

# Split a POSIX path on '/' into non-empty components.
def xal_split_segs(s):
    return xal_split_segs_loop(s, 0, al_len(s), 0, None)

# Pop the last segment of an absolute canonical path, clamping at "/".
def xal_abs_parent(cur):
    n = al_len(cur)
    if (n <= 1):
        return "/"
    else:
        idx = xal_rfind_byte(cur, 47, al_wrap((n - 1)))
        if (idx <= 0):
            return "/"
        else:
            return al_sub(cur, 0, idx)

# Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m; a
# component that cannot be probed (EACCES, ENOTDIR, ELOOP) yields nil, so callers take the /bin/sh fallback.
# !caps: (!fs-ro !try)
def xal_realpath_m_loop(cur, segs, hops):
    if (hops > 40):
        return None
    elif (segs is None):
        return cur
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xal_realpath_m_loop(cur, rem, hops)
        elif al_equal(seg, ".."):
            return xal_realpath_m_loop(xal_abs_parent(cur), rem, hops)
        else:
            next_p = (("/" + seg) if al_equal(cur, "/") else (cur + "/" + seg))
            st = xal_lstat_or_err(next_p)
            if al_eq(st, sym("err")):
                return None
            elif ((not (st is None)) and al_num_eq((nth(2, st) & 61440), 40960)):
                target = xal_readlink_quiet(next_p)
                if ((target is None) or
                    al_num_eq(al_len(target), 0) or
                    al_truthy(xal_has_nul_p(target, 0, al_len(target)))):
                    return None
                else:
                    base = ("/" if al_num_eq(al_at(target, 0), 47) else cur)
                    return xal_realpath_m_loop(base, append(xal_split_segs(target), rem), al_wrap((hops + 1)))
            else:
                return xal_realpath_m_loop(next_p, rem, hops)

# Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop, NUL,
# an unreadable working directory, or a component that cannot be probed.
# !caps: (!fs-ro !try)
def xal_realpath_missing(path):
    if ((path is None) or
        al_num_eq(al_len(path), 0) or
        al_truthy(xal_has_nul_p(path, 0, al_len(path)))):
        return None
    else:
        abs_p = (
            path
            if al_num_eq(al_at(path, 0), 47)
            else (
                lambda cwd:
                    (None if ((cwd is None) or al_num_eq(al_len(cwd), 0)) else (("/" + path) if al_equal(cwd, "/") else (cwd + "/" + path)))
            )(xal_current_dir())
        )
        if (abs_p is None):
            return None
        else:
            return xal_realpath_m_loop("/", xal_split_segs(abs_p), 0)

# Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking.
# !caps: (!fs-ro !try)
def xal_resolve_out_native(out):
    if ((out is None) or al_num_eq(al_len(out), 0)):
        return (None, None, None)
    else:
        out_r = xal_realpath_missing(out)
        if (out_r is None):
            return (None, None, None)
        else:
            tpath = xal_strip_trail_slashes(out)
            tn = al_len(tpath)
            sl = xal_rfind_byte(tpath, 47, al_wrap((tn - 1)))
            if al_equal(tpath, "/"):
                return (out_r, "/", "/")
            elif (sl >= 0):
                d = ("/" if al_num_eq(sl, 0) else al_sub(tpath, 0, sl))
                b = al_sub(tpath, al_wrap((sl + 1)), tn)
                out_p = xal_realpath_missing(d)
                if (out_p is None):
                    return (None, None, None)
                else:
                    out_d = (out_p if (al_num_eq(al_len(b), 0) or al_equal(b, ".")) else (xal_realpath_missing((out_p + "/..")) if al_equal(b, "..") else (("/" + b) if al_equal(out_p, "/") else (out_p + "/" + b))))
                    if (out_d is None):
                        return (None, None, None)
                    else:
                        return (out_r, out_p, out_d)
            elif (al_equal(tpath, ".") or al_equal(tpath, "..")):
                out_p = xal_realpath_missing(".")
                if (out_p is None):
                    return (None, None, None)
                else:
                    return (out_r, out_p, out_r)
            else:
                out_p = xal_realpath_missing(".")
                if (out_p is None):
                    return (None, None, None)
                else:
                    return (out_r, out_p, (("/" + tpath) if al_equal(out_p, "/") else (out_p + "/" + tpath)))

# Check whether canonical path a equals or lies inside canonical directory b.
def xal_in_dir_p(a, b):
    la = al_len(a)
    lb = al_len(b)
    if al_equal(a, b):
        return True
    elif al_equal(b, "/"):
        return True
    elif ((la > lb) and al_truthy(string_eq_at(a, 0, b)) and al_num_eq(al_at(a, lb), 47)):
        return True
    else:
        return None

# Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef).
def xal_stat_may_be_ef_p(st1, st2):
    return (
        al_bool((not (st1 is None))) and
        (
            al_bool((not (st2 is None))) and
            (
                al_bool(al_num_eq(head(st1), head(st2))) and
                (
                    al_bool(al_num_eq(head(tail(st1)), head(tail(st2)))) and
                    (al_bool(al_num_eq(nth(2, st1), nth(2, st2))) and al_equal(nth(3, st1), nth(3, st2)))
                )
            )
        )
    )

# Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil.
# !caps: (!fs-ro !try)
def xal_read_proc_env():
    r = xa_try((lambda : read_file("/proc/self/environ")))
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return None

# Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil.
def xal_env_get_loop(buf, pos, n, pfx, plen):
    if (pos >= n):
        return None
    else:
        nul = bytes_find_byte(buf, pos, 0)
        end = (n if (nul < 0) else nul)
        nxt = (n if (nul < 0) else al_wrap((nul + 1)))
        if ((al_wrap((end - pos)) >= plen) and al_truthy(string_eq_at(buf, pos, pfx))):
            return al_sub(buf, al_wrap((pos + plen)), end)
        else:
            return xal_env_get_loop(buf, nxt, n, pfx, plen)

# Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent.
def xal_env_get(env_buf, name):
    if (env_buf is None):
        return None
    else:
        pfx = (name + "=")
        return xal_env_get_loop(env_buf, 0, al_len(env_buf), pfx, al_len(pfx))

# Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script.
def xal_default_key_from_env(env_buf):
    akf = xal_env_get(env_buf, "ALIEN_XAO_KEY_FILE")
    if (al_truthy(akf) and (al_len(akf) > 0)):
        return (akf, True)
    else:
        xdg = xal_env_get(env_buf, "XDG_CONFIG_HOME")
        if (al_truthy(xdg) and (al_len(xdg) > 0)):
            return ((xdg + "/alien/xao-cache.key"), None)
        else:
            hm = xal_env_get(env_buf, "HOME")
            if (al_truthy(hm) and (al_len(hm) > 0)):
                return ((hm + "/.config/alien/xao-cache.key"), None)
            else:
                return (None, None)

# Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf").
def xal_trim_trail_lf(s, hi):
    if ((hi > 0) and al_num_eq(al_at(s, al_wrap((hi - 1))), 10)):
        return xal_trim_trail_lf(s, al_wrap((hi - 1)))
    else:
        return al_sub(s, 0, hi)

# Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d).
def xal_sh_resolve_out_script() -> str:
    return ("[ -n \"$out\" ] || exit 2; " + "out_r=$(/usr/bin/realpath -m -- \"$out\") || exit 2; " + "t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; " + "case \"$t\" in " + "/) out_p=/; out_d=/ ;; " + "*/*) d=${t%/*}; d=${d:-/}; b=${t##*/}; " + "out_p=$(/usr/bin/realpath -m -- \"$d\") || exit 2; " + "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(/usr/bin/realpath -m -- \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; " + ".|..) out_p=$(/usr/bin/realpath -m -- .) || exit 2; out_d=$out_r ;; " + "*) out_p=$(/usr/bin/realpath -m -- .) || exit 2; out_d=${out_p%/}/$t ;; " + "esac; ")

# Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message.
def xal_format_cache_alias(raw: str) -> str:
    if ((al_len(raw) >= 4) and al_equal(al_sub(raw, 0, 4), "key:")):
        return ("XAO output aliases the XAO cache key file: " + al_sub(raw, 4, al_len(raw)))
    elif ((al_len(raw) >= 5) and al_equal(al_sub(raw, 0, 5), "plan:")):
        return ("XAO output aliases the XAO cache plan file: " + al_sub(raw, 5, al_len(raw)))
    elif ((al_len(raw) >= 6) and al_equal(al_sub(raw, 0, 6), "cache:")):
        return ("XAO output aliases the XAO cache directory or a file inside it: " + al_sub(raw, 6, al_len(raw)))
    elif ((al_len(raw) >= 6) and al_equal(al_sub(raw, 0, 6), "stage:")):
        return ("XAO output aliases the XAO private staging directory: " + al_sub(raw, 6, al_len(raw)))
    else:
        return ("XAO output aliases an XAO cache path: " + raw)

# Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions.
# !caps: !exec
def xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir):
    check = ("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; " + xal_sh_resolve_out_script() + "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; " + "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(/usr/bin/realpath -m -- \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; " + "if [ -z \"$kf\" ]; then " + "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; " + "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; " + "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; " + "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; " + "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; " + "if [ -n \"$cdir\" ]; then cr=$(/usr/bin/realpath -m -- \"$cdir\") || exit 2; " + "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; " + "if [ -n \"$sdir\" ]; then sr=$(/usr/bin/realpath -m -- \"$sdir\") || exit 2; " + "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; " + "exit 1")
    res = sys_exec(
        [
            "/bin/sh",
            "-c",
            check,
            "_",
            output,
            ("" if (cache_dir is None) else cache_dir),
            ("" if (key_path is None) else key_path),
            ("" if (plan_path is None) else plan_path),
            ("" if (staging_dir is None) else staging_dir)
        ],
        ""
    )
    if al_num_eq(head(res), 0):
        return (xal_format_cache_alias(head(tail(res))), None)
    elif al_num_eq(head(res), 1):
        return (None, None)
    else:
        return (None, "Cannot check XAO output against XAO cache paths")

# Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop).
# !caps: (!fs-ro !try)
def xal_native_same_p(out_r, out_d, out_st, target):
    tr = xal_realpath_missing(target)
    if (tr is None):
        return sym("fallback")
    elif (al_equal(out_r, tr) or al_equal(out_d, tr)):
        return sym("yes")
    elif (al_truthy(out_st) and al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(target)))):
        return sym("fallback")
    else:
        return sym("no")

# Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)).
# !caps: (!fs-ro !try)
def xal_native_in_dir_p(out_r, out_p, out_d, out_st, dir):
    dr = xal_realpath_missing(dir)
    if (dr is None):
        return (sym("fallback"), None)
    elif (al_truthy(xal_in_dir_p(out_r, dr)) or
        al_truthy(xal_in_dir_p(out_d, dr)) or
        al_truthy(xal_in_dir_p(out_p, dr))):
        return (sym("yes"), dr)
    elif (al_truthy(out_st) and al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(dir)))):
        return (sym("fallback"), dr)
    else:
        return (sym("no"), dr)

# Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
# or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
# !caps: (!fs-ro !exec !try)
def xal_output_cache_alias(output, cache_dir, key_path, plan_path, staging_dir):
    out_r, out_p, out_d = xal_resolve_out_native(output)
    if (out_r is None):
        return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
    else:
        env_buf = (xal_read_proc_env() if ((key_path is None) or al_num_eq(al_len(key_path), 0)) else None)
        kf = (key_path if (al_truthy(key_path) and (al_len(key_path) > 0)) else (None if (env_buf is None) else (lambda dkf, _exp: (dkf if al_truthy(dkf) else ""))(*(xal_default_key_from_env(env_buf)))))
        if (kf is None):
            return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
        else:
            out_st = xal_stat_quiet(output)
            kres = (xal_native_same_p(out_r, out_d, out_st, kf) if (al_len(kf) > 0) else sym("no"))
            if al_eq(kres, sym("yes")):
                return (xal_format_cache_alias(("key:" + kf)), None)
            elif al_eq(kres, sym("fallback")):
                return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
            else:
                pres = (
                    xal_native_same_p(out_r, out_d, out_st, plan_path)
                    if (al_truthy(plan_path) and (al_len(plan_path) > 0))
                    else sym("no")
                )
                if al_eq(pres, sym("yes")):
                    return (xal_format_cache_alias(("plan:" + plan_path)), None)
                elif al_eq(pres, sym("fallback")):
                    return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                else:
                    cres, cr = (
    xal_native_in_dir_p(out_r, out_p, out_d, out_st, cache_dir)
    if (al_truthy(cache_dir) and (al_len(cache_dir) > 0))
    else (sym("no"), None)
)
                    if al_eq(cres, sym("yes")):
                        return (xal_format_cache_alias(("cache:" + cr)), None)
                    elif al_eq(cres, sym("fallback")):
                        return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                    else:
                        sres, sr = (
    xal_native_in_dir_p(out_r, out_p, out_d, out_st, staging_dir)
    if (al_truthy(staging_dir) and (al_len(staging_dir) > 0))
    else (sym("no"), None)
)
                        if al_eq(sres, sym("yes")):
                            return (xal_format_cache_alias(("stage:" + sr)), None)
                        elif al_eq(sres, sym("fallback")):
                            return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                        else:
                            return (None, None)

# Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file.
# !caps: !exec
def xal_output_input_alias_loop(output: str, inputs: XalStrList, batch_size: int):
    if (inputs is None):
        return (None, None)
    else:
        batch, remaining = xal_split_prefix(inputs, batch_size, None)
        check = ("out=$1; shift; " + xal_sh_resolve_out_script() + (
            ("check_batch() { resolved=$(/usr/bin/realpath -m -- \"$@\" && printf .) || return; " + "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; " + "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; " + "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; " + "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; " + "check_batch \"$@\"; ")
            if pairp(tail(batch))
            else ""
        ) + "for input do " + "if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; " + "in_r=$(/usr/bin/realpath -m -- \"$input\") || exit 2; " + "if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; " + "done; exit 1")
        res = sys_exec(cons("/bin/sh", cons("-c", cons(check, cons("_", cons(output, batch))))), "")
        if al_num_eq(head(res), 0):
            return (head(tail(res)), None)
        elif al_num_eq(head(res), 1):
            return xal_output_input_alias_loop(output, remaining, batch_size)
        elif pairp(tail(batch)):
            return xal_output_input_alias_loop(output, inputs, 1)
        else:
            return (None, "Cannot check XAO output against build inputs")

# Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification.
# !caps: (!fs-ro !try)
def xal_output_input_alias_native_loop(inputs, out_r, out_d, out_st, need_ef):
    if (inputs is None):
        return (None, reverse(need_ef), None)
    else:
        inp = head(inputs)
        in_r = xal_realpath_missing(inp)
        if (in_r is None):
            return (None, inputs, True)
        elif (al_equal(out_r, in_r) or al_equal(out_d, in_r)):
            return (inp, None, None)
        elif (al_truthy(out_st) and al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(inp)))):
            return xal_output_input_alias_native_loop(tail(inputs), out_r, out_d, out_st, cons(inp, need_ef))
        else:
            return xal_output_input_alias_native_loop(tail(inputs), out_r, out_d, out_st, need_ef)

# Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop).
# !caps: (!fs-ro !exec !try)
def xal_output_input_alias(output, inputs):
    out_r, _out_p, out_d = xal_resolve_out_native(output)
    if (out_r is None):
        return xal_output_input_alias_loop(output, inputs, 16)
    else:
        hit, need_ef, full_fb = xal_output_input_alias_native_loop(inputs, out_r, out_d, xal_stat_quiet(output), None)
        if al_truthy(hit):
            return (hit, None)
        elif al_truthy(full_fb):
            return xal_output_input_alias_loop(output, inputs, 16)
        elif (need_ef is None):
            return (None, None)
        else:
            return xal_output_input_alias_loop(output, inputs, 16)

# Normalize target triples (x86-64-linux/x86_64-linux, aarch64-linux/arm64-linux) or return nil on invalid targets.
def xal_norm_target(tgt: str):
    if (al_equal(tgt, "x86_64-linux") or al_equal(tgt, "x86-64-linux")):
        return "x86_64-linux"
    elif (al_equal(tgt, "aarch64-linux") or al_equal(tgt, "arm64-linux")):
        return "aarch64-linux"
    else:
        return None

# Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
# Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
# !caps: (!fs-ro !exec !try)
def xal_preflight_build(cache_dir, out_elf):
    if ((cache_dir is None) or
        al_num_eq(al_len(cache_dir), 0) or
        al_truthy(xal_has_bad_ctrl_p(cache_dir)) or
        (not (xal_path_symlink_hit(cache_dir) is None))):
        return (sym("bad-cache"), None, None, None, None)
    else:
        env_buf = xal_read_proc_env()
        cdir_clean = xal_strip_trail_slashes(cache_dir)
        cdir_lst = xal_lstat_or_err(cdir_clean)
        if (env_buf is None):
            return (sym("fallback"), None, None, None, None)
        elif (al_eq(cdir_lst, sym("err")) or
            (al_truthy(cdir_lst) and al_num_eq((nth(2, cdir_lst) & 61440), 40960))):
            return (sym("bad-cache"), None, None, None, None)
        else:
            raw_kf, _exp_kf = xal_default_key_from_env(env_buf)
            raw_kd = (
                xal_strip_trail_slashes(xal_path_dirname(raw_kf))
                if (al_truthy(raw_kf) and (al_len(raw_kf) > 1) and al_num_eq(al_at(raw_kf, 0), 47))
                else None
            )
            raw_od = xal_path_dirname(out_elf)
            cdir_r = (
                xal_realpath_missing(cdir_clean)
                if (al_truthy(cdir_lst) and al_truthy(nth(3, cdir_lst)))
                else None
            )
            kd_lst = (xal_lstat_quiet(raw_kd) if al_truthy(raw_kd) else None)
            kd_sym = (al_bool(al_num_eq((nth(2, kd_lst) & 61440), 40960)) if al_truthy(kd_lst) else None)
            kdir_r = (
                xal_realpath_missing(raw_kd)
                if (al_truthy(kd_lst) and al_truthy(nth(3, kd_lst)) and (not al_truthy(kd_sym)))
                else None
            )
            kf_r = (xal_path_join(kdir_r, xal_path_basename(raw_kf)) if al_truthy(kdir_r) else None)
            kf_lst = (xal_lstat_quiet(kf_r) if al_truthy(kf_r) else None)
            od_r = xal_realpath_missing(raw_od)
            od_st = (xal_stat_quiet(od_r) if al_truthy(od_r) else None)
            if al_truthy(kd_sym):
                return (sym("bad-key"), None, None, None, None)
            elif ((cdir_r is None) or
                (kdir_r is None) or
                (kf_r is None) or
                (kf_lst is None) or
                (not al_num_eq((nth(2, kf_lst) & 61440), 32768)) or
                (od_r is None) or
                (od_st is None) or
                (not al_truthy(nth(3, od_st)))):
                return (sym("fallback"), None, None, None, None)
            else:
                need_tmp, need_old = xal_cache_reap_needs(cdir_r)
                script = ("set -eu; umask 077; LC_ALL=C; export LC_ALL; " + "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; " + "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "[ ! -L \"$cur\" ] || return 1; done; return 0; }; " + xal_sh_me_script() + xal_pgsafe_defs_script() + "chk_pfx \"$rc\" && { [ \"$rc\" = \"$cdir\" ] || chk_pfx \"$cdir\"; } || exit 11; " + "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; " + "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; " + "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; " + "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; " + "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_e=0; _over=0; " + "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do " + "case \"${_e##*/}\" in '*'|'.[!.]*'|'..?*') [ -e \"$_e\" ] || [ -L \"$_e\" ] || continue;; esac; " + "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; " + "set -- \"$@\" \"$_e\"; done; " + "if [ \"$_over\" -eq 1 ]; then exit 10; fi; " + "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; " + "_nl=$(printf '\\n_'); _nl=${_nl%_}; " + "_k=0; _e1=$((4+_n_c)); _e2=$((_e1+_n_k)); _e3=$((_e2+_n_o)); _ou=; _oa=; " + "chk_anc() { [ \"$_f\" = directory ] || exit $2; " + "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; " + "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; " + "set -f; IFS=$_nl; for _ln in $_st; do _k=$((_k+1)); [ $# -gt 0 ] || exit 10; " + "_u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; " + "if [ \"$_k\" -eq 1 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && { [ \"$_a\" = 700 ] || [ \"$_a\" = 2700 ]; } || exit 11; " + "elif [ \"$_k\" -eq 2 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] || exit 12; " + "elif [ \"$_k\" -eq 3 ]; then [ \"$_u\" = \"$me\" ] && [ $((0$_a & 077)) -eq 0 ] && [ \"$_h\" = 1 ] && " + "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 12; " + "elif [ \"$_k\" -eq 4 ]; then [ \"$_f\" = directory ] || exit 13; _ou=$_u; _oa=$_a; " + "elif [ \"$_k\" -le \"$_e1\" ]; then chk_anc \"$1\" 11; " + "elif [ \"$_k\" -le \"$_e2\" ]; then chk_anc \"$1\" 12; " + "elif [ \"$_k\" -le \"$_e3\" ]; then chk_anc \"$1\" 13; " + "else [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] && [ \"$_h\" = 1 ] && " + "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 11; fi; " + "shift; done; unset IFS; set +f; " + "[ \"$_k\" -eq $((_e3+_n_e)) ] && [ $# -eq 0 ] || exit 10; " + "directory=$cdir; " + (xal_reap_stale_tmps_script() if al_truthy(need_tmp) else "") + (xal_reap_old_format_script() if al_truthy(need_old) else "") + "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then " + "printf 'P%s' \"$odir\"; " + "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi")
                res = sys_exec(["/bin/sh", "-c", script, "_", cdir_clean, cdir_r, raw_kd, kdir_r, kf_r, od_r], "")
                rc = head(res)
                out = head(tail(res))
                if al_num_eq(rc, 11):
                    return (sym("bad-cache"), None, None, None, None)
                elif al_num_eq(rc, 12):
                    return (sym("bad-key"), None, None, None, None)
                elif al_num_eq(rc, 13):
                    return (sym("bad-out"), None, None, None, None)
                elif ((not al_num_eq(rc, 0)) or (al_len(out) < 2)):
                    return (sym("fallback"), None, None, None, None)
                else:
                    raw_sec = xal_read_input(kf_r)
                    sec = (xal_trim_trail_lf(raw_sec, al_len(raw_sec)) if al_truthy(raw_sec) else None)
                    tag = al_at(out, 0)
                    spath = al_sub(out, 1, al_len(out))
                    sinfo = ([sym("priv"), spath, ""] if al_num_eq(tag, 80) else [sym("stage"), spath])
                    if ((sec is None) or (al_len(sec) < 32)):
                        xal_cleanup_stage_info(sinfo)
                        return (sym("bad-key"), None, None, None, None)
                    else:
                        return (sym("ok"), cdir_r, kf_r, sec, sinfo)

# Diagnose a --cache-dir that exists but cannot be searched, or that sits below a directory that cannot be searched,
# returning a clear error string (nil when the directory is accessible or does not exist yet).
# !caps: (!fs-ro !try)
def xal_cache_dir_access_err(cache_dir: str):
    c = xal_strip_trail_slashes(cache_dir)
    st = xal_lstat_or_err(c)
    if al_eq(st, sym("err")):
        return ("Cannot access XAO cache directory (permission denied or not a directory): " + cache_dir)
    elif (al_truthy(st) and
        al_truthy(nth(3, st)) and
        al_eq(xal_lstat_or_err(xal_path_join(c, ".")), sym("err"))):
        return ("Cannot access XAO cache directory (permission denied): " + cache_dir)
    else:
        return None

# Run the independent filesystem preflight while the coordinator hashes compiler bytes.
# local
# !caps: (!fs-ro !exec !actors !try)
def xal_preflight_worker(parent: Pid, cache_dir: str, out_elf: str):
    res = xa_try(
        (lambda : (
            lambda status, dir, key, secret, stage:
                [status, dir, key, secret, stage]
        )(*(xal_preflight_build(cache_dir, out_elf))))
    )
    return send(parent, [sym("xal-preflight"), self(), res])

# Keep the compiler snapshot local; only the small preflight result crosses an actor boundary.
# Serial/one-worker builds and small compiler files keep the cheaper sequential path.
# local
# !caps: (!fs-ro !exec !actors !try)
def xal_preflight_and_key(cache_dir: str, out_elf: str, target: str, tc_mode: str, bytes: str, workers: int):
    if ((not al_num_eq(workers, 1)) and (al_len(bytes) >= 4194304)):
        worker = spawn(xal_preflight_worker, [self(), cache_dir, out_elf])
        comp_key = xal_compiler_cache_key_tc(target, tc_mode, bytes)
        r = (
            lambda __xar_m:
                (
                    (lambda pid, result: result)(__xar_m[1], __xar_m[2])
                    if ((isinstance(__xar_m, list) and len(__xar_m) == 3 and al_equal(__xar_m[0], sym("xal-preflight")) and True and True) and (lambda pid, result: al_equal(pid, worker))(__xar_m[1], __xar_m[2]))
                    else None
                )
        )(recv())
        if al_eq(al_at(r, 0), sym("ok")):
            p = al_at(r, 1)
            return (al_at(p, 0), al_at(p, 1), al_at(p, 2), al_at(p, 3), al_at(p, 4), comp_key)
        else:
            raise RuntimeError(al_at(r, 1))
    else:
        pstat, pdir, kp, sec, sinfo = xal_preflight_build(cache_dir, out_elf)
        return (pstat, pdir, kp, sec, sinfo, None)

# Top-level incremental manifest builder with explicit typecheck mode (`""`, `"strict"`, or `"notc"`).
# !caps: (!io !fs !exec !actors !try)
def xal_build_manifest_target_tc(manifest_path, out_elf, compiler_bin, cache_dir, wb_pair, target, tc_mode):
    ntgt = xal_norm_target(("x86_64-linux" if ((target is None) or al_equal(target, "")) else target))
    tcm = ("" if ((tc_mode is None) or al_equal(tc_mode, "")) else tc_mode)
    cacc = (
        None
        if ((cache_dir is None) or al_equal(cache_dir, ""))
        else xal_cache_dir_access_err(cache_dir)
    )
    if (ntgt is None):
        return (None, ("Invalid target (expected x86_64-linux or aarch64-linux): " + target))
    elif al_truthy(cacc):
        return (None, cacc)
    else:
        bytes = xal_read_input(compiler_bin)
        if (bytes is None):
            return (None, ("Cannot read native compiler: " + compiler_bin))
        else:
            pre_plan = xal_path_join(cache_dir, xal_plan_file_name_for(ntgt))
            calias, cerr = xal_output_cache_alias(out_elf, cache_dir, None, pre_plan, None)
            if al_truthy(cerr):
                return (None, cerr)
            elif al_truthy(calias):
                return (None, calias)
            else:
                upaths, merr = xal_read_manifest(manifest_path)
                ialias, ierr = (
    xal_output_input_alias(out_elf, cons(compiler_bin, cons(manifest_path, upaths)))
    if (not al_truthy(merr))
    else (None, None)
)
                if al_truthy(merr):
                    return (None, merr)
                elif al_truthy(ierr):
                    return (None, ierr)
                elif al_truthy(ialias):
                    return (None, ("XAO output aliases a build input: " + ialias))
                else:
                    pstat, pdir, kp, sec, sinfo, pre_key = xal_preflight_and_key(cache_dir, out_elf, ntgt, tcm, bytes, head(wb_pair))
                    if al_eq(pstat, sym("bad-cache")):
                        return (None, "XAO cache must be a private, user-owned directory containing regular cache files")
                    elif al_eq(pstat, sym("bad-key")):
                        return (None, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)")
                    elif al_eq(pstat, sym("bad-out")):
                        return (None, "Cannot stage XAO output under an untrusted or inaccessible directory")
                    elif al_eq(pstat, sym("ok")):
                        key = (pre_key if al_truthy(pre_key) else xal_compiler_cache_key_tc(ntgt, tcm, bytes))
                        sdir = (al_at(sinfo, 1) if (al_truthy(sinfo) and al_eq(al_at(sinfo, 0), sym("stage"))) else None)
                        return xal_build_manifest_private(manifest_path, out_elf, [None, key, compiler_bin, sec, ntgt, kp, sdir, bytes, sinfo, upaths, tcm], pdir, wb_pair)
                    else:
                        private_dir = xal_prepare_cache_dir(cache_dir)
                        if (private_dir is None):
                            return (None, "XAO cache must be a private, user-owned directory containing regular cache files")
                        else:
                            secret, key_path, serr = xal_resolve_cache_secret_with_path()
                            if al_truthy(serr):
                                return (None, serr)
                            else:
                                key = (pre_key if al_truthy(pre_key) else xal_compiler_cache_key_tc(ntgt, tcm, bytes))
                                return xal_build_manifest_private(manifest_path, out_elf, [None, key, compiler_bin, secret, ntgt, key_path, None, bytes, None, upaths, tcm], private_dir, wb_pair)

# Top-level incremental manifest builder defaulting to normal typechecking.
# !caps: (!io !fs !exec !actors !try)
def xal_build_manifest_target(manifest_path, out_elf, compiler_bin, cache_dir, wb_pair, target):
    return xal_build_manifest_target_tc(manifest_path, out_elf, compiler_bin, cache_dir, wb_pair, target, "")

# Incremental manifest builder entrypoint defaulting to x86_64-linux.
# !caps: (!io !fs !exec !actors !try)
def xal_build_manifest(manifest_path: str, out_elf: str, compiler_bin: str, cache_dir: str, wb_pair: XalIntPair):
    return xal_build_manifest_target(manifest_path, out_elf, compiler_bin, cache_dir, wb_pair, "x86_64-linux")

# Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib.
# !caps: (!io !fs !exec !actors !try)
def xal_rt_compile_worker(parent: Pid, job: list[Any]):
    err = xal_exec_compile_job(job)
    return send(parent, [sym("rt-done"), self(), err])

# Wait for the background _runtime compilation actor (if spawned) and return its error status.
# !caps: !actors
def xal_join_rt_actor(rt_pid):
    if (rt_pid is None):
        return None
    else:
        __xar_msg = recv()  # recv-match
        match __xar_msg:
            case [_xa_m0, pid, err] if (_xa_m0 == sym("rt-done") and al_equal(pid, rt_pid)):
                return err

# Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds.
# !caps: (!io !fs !exec !actors !try)
def xal_incr_pipeline(user_paths, fstats, src_map, rt_x2, rt_hit, rt_raw, rt_seq_job, manifest_path, out_elf, compiler_bin, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_scan0, tc_mode):
    n_user = xal_list_len(user_paths)
    eff_paths, eff_fstats, eff_src_map, pre_txt, xme_mowners, xme_iowners, mac_err = xal_prepare_macro_fstats_with(user_paths, fstats, src_map, comp_key, cache_dir, compiler_bin, secret, nw)
    if al_truthy(mac_err):
        return [None, None, 0, 0, mac_err, None]
    else:
        sig_cache_path = xal_path_join(cache_dir, xal_sig_file_name_for(target))
        sig_cache0 = xal_load_sig_cache(secret, sig_cache_path)
        hashes, sizes, hit_map, misses = xal_prep_all_sources(user_paths, eff_fstats, sig_cache0)
        miss_map = xal_run_scan_misses_with(misses, nw, eff_src_map)
        changed = xal_first_missing_scan(misses, miss_map)
        if al_truthy(changed):
            return [None, None, 0, 0, ("Source changed during XAO build: " + changed), None]
        else:
            sums, sig_cache1, has_std_parse = xal_merge_all_summaries(user_paths, hit_map, miss_map, sig_cache0)
            _sv = (xal_save_sig_cache(secret, sig_cache_path, sig_cache1) if (not (misses is None)) else None)
            include_stdlib = al_bool((not al_truthy(has_std_parse)))
            scan_ns = al_wrap((sys_time_ns() - t_scan0))
            t_comp0 = sys_time_ns()
            std_x2 = xal_path_join(cache_dir, ("_stdlib_" + comp_key + ".xao2"))
            std_raw0 = (xal_read_authentic(secret, std_x2) if al_truthy(include_stdlib) else None)
            std_hit = (al_bool((not (std_raw0 is None))) if al_truthy(include_stdlib) else True)
            std_entry = ("xa-compile-stdlib-xao-a64" if al_equal(target, "aarch64-linux") else "xa-compile-stdlib-xao-air-x64")
            bj0 = (
                [[sym("base"), compiler_bin, std_entry, "_stdlib", cache_dir, std_x2, 500000, secret]]
                if (al_truthy(include_stdlib) and (not al_truthy(std_hit)))
                else None
            )
            base_jobs = (cons(rt_seq_job, bj0) if al_truthy(rt_seq_job) else bj0)
            xif_jobs, xif_xps = xal_xif_collect_loop_with(user_paths, eff_paths, hashes, sizes, 0, comp_key, cache_dir, compiler_bin, secret, eff_src_map, None, None)
            berr = xal_run_compile_jobs(append(base_jobs, xif_jobs), nw)
            if al_truthy(berr):
                return [None, None, 0, 0, berr, None]
            else:
                std_raw = (
                    xal_read_authentic(secret, std_x2)
                    if (al_truthy(include_stdlib) and (std_raw0 is None))
                    else std_raw0
                )
                std_obj, serr = (
    (
        (None, ("Missing or unauthenticated XAO2 cache file: " + std_x2))
        if (std_raw is None)
        else xal_decode_xao2_safe(std_raw)
    )
    if al_truthy(include_stdlib)
    else (None, None)
)
                if al_truthy(serr):
                    return [None, None, 0, 0, serr, None]
                else:
                    gmap0 = (
                        (lambda eb: xal_seed_stdlib_sigs(eb, 0, al_len(eb), {}))(al_at(std_obj, 14))
                        if al_truthy(include_stdlib)
                        else {}
                    )
                    umap0 = (xal_unpack_u64_map(al_at(std_obj, 16)) if al_truthy(include_stdlib) else {})
                    cmap0 = (xal_unpack_u64_map(al_at(std_obj, 18)) if al_truthy(include_stdlib) else {})
                    gmap1, umap, cmap = xal_merge_all_sigs(sums, gmap0, umap0, cmap0)
                    imap0, lerr = xal_xif_load_all(xif_xps, secret, 0, {})
                    if al_truthy(lerr):
                        return [None, None, 0, 0, lerr, None]
                    else:
                        derr = al_or(
                            xal_xif_dup_check(0, al_len(xif_xps), imap0, user_paths, {}),
                            lambda: (
                                (
                                    lambda n_u:
                                        (
                                            lambda mod_exps:
                                                (
                                                    lambda mowners:
                                                        (
                                                            lambda iowners:
                                                                xal_xif_trait_collide_check_with(imap0, sums, n_u, user_paths, mowners, iowners)
                                                        )(xal_merge_owner_map(xme_iowners, xal_import_owner_map(user_paths, mod_exps, 0, {})))
                                                )(xal_merge_owner_map(xme_mowners, xal_prelude_macro_owners(pre_txt, n_user, xal_macro_owner_map(user_paths, 0, {}))))
                                        )(xal_prelude_mod_exports(pre_txt, xal_imap_mod_exports(0, n_u, imap0, {})))
                                )(al_len(xif_xps))
                                if al_truthy(xal_xif_any_trait_p(0, al_len(xif_xps), imap0))
                                else None
                            )
                        )
                        if al_truthy(derr):
                            return [None, None, 0, 0, derr, None]
                        else:
                            imap, rerr = xal_xif_refine(imap0, xal_xif_context(imap0, n_user, {}), sums, user_paths, eff_paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, eff_src_map, nw)
                            if al_truthy(rerr):
                                return [None, None, 0, 0, rerr, None]
                            else:
                                ictx = xal_xif_with_pins(xal_xif_context(imap, n_user, xal_stdlib_overrides(sums, gmap0, {})), xal_dbase_pins(imap0, n_user))
                                gmap = xal_xif_seed_gmap(map_keys(al_at(ictx, 2)), al_at(ictx, 2), gmap1)
                                raws0 = (
                                    lambda m0:
                                        (map_put(m0, std_x2, std_raw) if al_truthy(std_raw) else m0)
                                )((map_put({}, rt_x2, rt_raw) if al_truthy(rt_raw) else {}))
                                user_x2s, comp_jobs, uhits, umisses, raws_map = xal_plan_all_objs(user_paths, eff_paths, hashes, sizes, sums, [compiler_bin, comp_key, cache_dir, gmap, umap, cmap, secret, ictx, cons(target, tc_mode)], raws0)
                                uerr = xal_run_compile_jobs(comp_jobs, nw)
                                if al_truthy(uerr):
                                    return [None, None, 0, 0, uerr, None]
                                else:
                                    all_x2s = cons(rt_x2, (cons(std_x2, user_x2s) if al_truthy(include_stdlib) else user_x2s))
                                    btot = al_wrap((1 + (1 if al_truthy(include_stdlib) else 0)))
                                    bhits = al_wrap(((1 if al_truthy(rt_hit) else 0) + (1 if (al_truthy(include_stdlib) and al_truthy(std_hit)) else 0)))
                                    hits = al_wrap((bhits + uhits))
                                    misses_tot = al_wrap((al_wrap((btot - bhits)) + umisses))
                                    meta = [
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
                                    ]
                                    return [all_x2s, meta, scan_ns, t_comp0, None, raws_map]

# Execute the incremental miss pipeline with a materialized private compiler binary path and save the updated plan.
# !caps: (!io !fs !exec !actors !try)
def xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode):
    rt_x2 = xal_path_join(cache_dir, ("_runtime_" + comp_key + ".xao2"))
    rt_raw = xal_read_authentic(secret, rt_x2)
    rt_hit = al_bool((not (rt_raw is None)))
    rt_entry = ("xa-compile-rt-xao-a64" if al_equal(target, "aarch64-linux") else "xa-compile-rt-xao-air-x64")
    rt_job = (
        [sym("base"), compiler_bin, rt_entry, "_runtime", cache_dir, rt_x2, 200000, secret]
        if (not al_truthy(rt_hit))
        else None
    )
    rt_pid = (spawn(xal_rt_compile_worker, [self(), rt_job]) if (al_truthy(rt_job) and (nw > 1)) else None)
    rt_seq_job = (rt_job if (al_truthy(rt_job) and (nw <= 1)) else None)
    pres = xal_incr_pipeline(user_paths, fstats, src_map, rt_x2, rt_hit, rt_raw, rt_seq_job, manifest_path, out_elf, compiler_bin, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_scan0, tc_mode)
    rt_err = xal_join_rt_actor(rt_pid)
    pipe_err = al_at(pres, 4)
    if al_truthy(pipe_err):
        xal_cleanup_stage_info(stage_info)
        return (None, pipe_err)
    elif al_truthy(rt_err):
        xal_cleanup_stage_info(stage_info)
        return (None, rt_err)
    else:
        all_x2s = al_at(pres, 0)
        meta = al_at(pres, 1)
        scan_ns = al_at(pres, 2)
        comp_ns = al_wrap((sys_time_ns() - al_at(pres, 3)))
        raws_map = al_at(pres, 5)
        _sp = xal_save_plan(secret, plan_path, mkey, al_at(meta, 5), all_x2s)
        return xal_finish_build_staged(all_x2s, None, raws_map, meta, t_tot0, scan_ns, comp_ns, stage_info)

# Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700).
# !caps: (!io !fs !try)
def xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes):
    snap = xal_path_join(cache_dir, ("_compiler_" + comp_key + ".bin"))
    st = xal_lstat_quiet(snap)
    if (al_truthy(st) and
        al_num_eq((nth(2, st) & 61440), 32768) and
        al_num_eq(head(st), al_len(comp_bytes)) and
        (not al_num_eq((nth(2, st) & 64), 0)) and
        al_truthy((
            lambda existing:
                (al_equal(existing, comp_bytes) if al_truthy(existing) else None)
        )(xal_read_input(snap)))):
        return snap
    else:
        wr = xa_try((lambda : xal_atomic_write(comp_bytes, snap, 448, "comp")))
        if (al_eq(al_at(wr, 0), sym("ok")) and al_truthy(al_at(wr, 1))):
            return snap
        else:
            return None

# Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build.
# !caps: (!io !fs !exec !actors !try)
def xal_run_miss_with_compiler(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode):
    if (not (compiler_bin is None)):
        return xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
    elif (comp_bytes is None):
        xal_cleanup_stage_info(stage_info)
        return (None, "Cannot write the native compiler snapshot")
    else:
        cached_snap = xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes)
        if al_truthy(cached_snap):
            return xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, cached_snap, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
        else:
            dir, err = xal_output_staging(out_elf)
            if al_truthy(err):
                xal_cleanup_stage_info(stage_info)
                return (None, err)
            else:
                snapshot = xal_path_join(dir, "compiler")
                written = xa_try((lambda : bytes_write_file(comp_bytes, snapshot, 448)))
                if al_eq(al_at(written, 0), sym("ok")):
                    stats, build_err = xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, snapshot, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
                    xal_rm_temp_dir(dir)
                    return (stats, build_err)
                else:
                    xal_rm_temp_dir(dir)
                    xal_cleanup_stage_info(stage_info)
                    return (None, "Cannot write the native compiler snapshot")

# Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking.
# !caps: (!io !fs !exec !actors !try)
def xal_build_manifest_private(manifest_path: str, out_elf: str, compiler: list[Any], cache_dir: str, wb_pair: XalIntPair):
    workers = head(wb_pair)
    bss_size = tail(wb_pair)
    t_tot0 = sys_time_ns()
    compiler_bin = al_at(compiler, 0)
    comp_key = al_at(compiler, 1)
    compiler_label = al_at(compiler, 2)
    secret = al_at(compiler, 3)
    raw_target = al_vec_get_or(compiler, 4, "x86_64-linux")
    key_path = al_vec_get_or(compiler, 5, None)
    staging_dir = al_vec_get_or(compiler, 6, None)
    comp_bytes = al_vec_get_or(compiler, 7, None)
    stage_info = al_vec_get_or(compiler, 8, None)
    pre_upaths = al_vec_get_or(compiler, 9, None)
    tc_mode = al_vec_get_or(compiler, 10, "")
    target = xal_norm_target(("x86_64-linux" if ((raw_target is None) or al_equal(raw_target, "")) else raw_target))
    is_a64 = al_equal(target, "aarch64-linux")
    if (target is None):
        xal_cleanup_stage_info(stage_info)
        return (None, ("Invalid target (expected x86_64-linux or aarch64-linux): " + raw_target))
    elif ((workers < 0) or (workers > 64)):
        xal_cleanup_stage_info(stage_info)
        return (None, "Invalid workers (must be 0..64)")
    elif ((bss_size < 0) or (bss_size > 268435456)):
        xal_cleanup_stage_info(stage_info)
        return (None, "Invalid bss-size (must be 0..268435456)")
    else:
        nw = (4 if (workers <= 0) else workers)
        t_scan0 = sys_time_ns()
        plan_path = xal_path_join(cache_dir, xal_plan_file_name_for(target))
        calias, cerr = xal_output_cache_alias(out_elf, cache_dir, key_path, plan_path, staging_dir)
        if al_truthy(cerr):
            xal_cleanup_stage_info(stage_info)
            return (None, cerr)
        elif al_truthy(calias):
            xal_cleanup_stage_info(stage_info)
            return (None, calias)
        else:
            user_paths, merr = ((pre_upaths, None) if al_truthy(pre_upaths) else xal_read_manifest(manifest_path))
            alias, alias_err = (
    xal_output_input_alias(out_elf, cons(compiler_label, cons(manifest_path, user_paths)))
    if ((not al_truthy(merr)) and (pre_upaths is None))
    else (None, None)
)
            if al_truthy(merr):
                xal_cleanup_stage_info(stage_info)
                return (None, merr)
            elif al_truthy(alias_err):
                xal_cleanup_stage_info(stage_info)
                return (None, alias_err)
            elif al_truthy(alias):
                xal_cleanup_stage_info(stage_info)
                return (None, ("XAO output aliases a build input: " + alias))
            else:
                fstats, src_map, ferr = xal_hash_all_sources_with_srcs(user_paths, nw)
                if al_truthy(ferr):
                    xal_cleanup_stage_info(stage_info)
                    return (None, ferr)
                else:
                    n_user = xal_list_len(user_paths)
                    mkey = xal_manifest_key(comp_key, fstats)
                    plan_ok, p_inc_std, p_x2s, p_raws = xal_try_load_plan_par(secret, plan_path, mkey, cache_dir, nw)
                    if al_truthy(plan_ok):
                        scan_ns = al_wrap((sys_time_ns() - t_scan0))
                        n_all = xal_list_len(p_x2s)
                        meta = [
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
                            True,
                            True,
                            nw,
                            bss_size,
                            secret
                        ]
                        return xal_finish_build_staged(p_x2s, p_raws, None, meta, t_tot0, scan_ns, 0, stage_info)
                    else:
                        dup_err = xal_manifest_dup_err_with_srcs(user_paths, nw, src_map)
                        if stringp(dup_err):
                            xal_cleanup_stage_info(stage_info)
                            return (None, dup_err)
                        else:
                            return xal_run_miss_with_compiler(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)

# Self-test helper appending an x86-64 RIP-relative instruction prefix, 4-byte placeholder, and TEXT_REL32 record.
def xal_emit_rip(code_rev: XalStrList, rels_rev: list[XalIntStrPair], cur_len: int, pfx_bytes: str, sym_2: str):
    plen = al_len(pfx_bytes)
    rel_off = al_wrap((cur_len + plen))
    nc = cons(bytes_u32(0), cons(pfx_bytes, code_rev))
    nr = cons(cons(rel_off, sym_2), rels_rev)
    return (nc, nr, al_wrap((rel_off + 4)))

# Self-test helper appending literal machine code bytes to the synthetic object code buffer.
def xal_emit_raw(code_rev: XalStrList, cur_len: int, b: str):
    return (cons(b, code_rev), al_wrap((cur_len + al_len(b))))

# Construct a synthetic x86-64 XaoObject verifying global bounds, exports table, and cross-object relocations (returns exit code 42).
def xal_self_test_build_obj2() -> list[Any]:
    c1, r1, l1 = xal_emit_rip(None, None, 0, xal_bytes_of([72, 141, 5]), "xg_const_val")
    c2, l2 = xal_emit_raw(c1, l1, xal_bytes_of([72, 199, 0, 10, 0, 0, 0]))
    c3, r3, l3 = xal_emit_rip(c2, r1, l2, xal_bytes_of([72, 141, 5]), "xm_mut_accum")
    c4, l4 = xal_emit_raw(c3, l3, xal_bytes_of([72, 199, 0, 2, 0, 0, 0, 195]))
    pad = xal_align_pad(l4, 16)
    c5 = (cons(xal_nops(pad), c4) if (pad > 0) else c4)
    fn_off = al_wrap((l4 + pad))
    c6, r6, l6 = xal_emit_rip(c5, r3, fn_off, xal_bytes_of([72, 141, 53]), "obj2_glob_bounds")
    c7, l7 = xal_emit_raw(c6, l6, xal_bytes_of([72, 139, 6, 72, 59, 70, 8, 116, 6, 184, 91, 0, 0, 0, 195]))
    c8, r8, l8 = xal_emit_rip(c7, r6, l7, xal_bytes_of([72, 141, 21]), "xg_const_val")
    c9, l9 = xal_emit_raw(c8, l8, xal_bytes_of([72, 59, 86, 8, 115, 6, 184, 92, 0, 0, 0, 195, 72, 59, 86, 16, 114, 6, 184, 92, 0, 0, 0, 195]))
    c10, l10 = xal_emit_raw(c9, l9, xal_bytes_of([72, 139, 70, 16, 72, 59, 70, 24, 116, 6, 184, 93, 0, 0, 0, 195]))
    c11, r11, l11 = xal_emit_rip(c10, r8, l10, xal_bytes_of([72, 141, 13]), "xm_mut_accum")
    c12, l12 = xal_emit_raw(c11, l11, xal_bytes_of([72, 59, 78, 24, 115, 6, 184, 94, 0, 0, 0, 195, 72, 59, 78, 32, 114, 6, 184, 94, 0, 0, 0, 195]))
    c13, l13 = xal_emit_raw(c12, l12, xal_bytes_of([72, 139, 70, 32, 72, 59, 70, 40, 116, 6, 184, 95, 0, 0, 0, 195]))
    c14, r14, l14 = xal_emit_rip(c13, r11, l13, xal_bytes_of([76, 139, 5]), "obj2_exports_ref")
    c15, l15 = xal_emit_raw(c14, l14, xal_bytes_of([77, 139, 0]))
    c16, r16, l16 = xal_emit_rip(c15, r14, l15, xal_bytes_of([76, 141, 13]), "obj2_name_cstr")
    c17, l17 = xal_emit_raw(c16, l16, xal_bytes_of([77, 57, 200, 116, 6, 184, 99, 0, 0, 0, 195, 72, 139, 2, 72, 3, 1]))
    c18, r18, l18 = xal_emit_rip(c17, r16, l17, xal_bytes_of([76, 139, 5]), "rt_ptr_to_obj2")
    c19, _l19 = xal_emit_raw(c18, l18, xal_bytes_of([73, 3, 0, 195]))
    cdata = bytes_concat([bytes_u64(30), bytes_u64(0), "mock-fn", bytes_byte(0), bytes_u64(0), xal_zeros(48)])
    return xal_build_obj("o_mock2_", "init_obj2", None, bytes_concat(reverse(c19)), [cons("init_obj2", 0), cons("obj2_get_exit_code", fn_off)], reverse(r18), bytes_u64(0), [cons("xg_const_val", 0)], bytes_u64(0), [cons("xm_mut_accum", 0)], cdata, [
        cons("obj2_cval", 0),
        cons("obj2_clo_ptr", 8),
        cons("obj2_name_cstr", 16),
        cons("obj2_exports_ref", 24),
        cons("obj2_glob_bounds", 32)
    ], [
        cons(8, "obj2_get_exit_code"),
        cons(24, "xa_exports_table"),
        cons(32, "xa_user_globals_start"),
        cons(40, "xa_const_globals_start"),
        cons(48, "xa_const_globals_end"),
        cons(56, "xa_mut_globals_start"),
        cons(64, "xa_mut_globals_end"),
        cons(72, "xa_user_globals_end")
    ], [["mock-fn", "obj2_clo_ptr", "obj2_name_cstr", 0]])

# Self-test suite validating signature scanning, module exports, XSG8 round-trip, !unique/cap masks, XIF1 parsing, and CLI bounds.
def xal_run_self_test_sigs():
    sample = bytes_concat(
        [
            "; comment (def fake (x) x)\n",
            "(def g-str () \"(def in-str (a) a)\")\n",
            "'(def quoted-fn (q) q)\n",
            "'\"str-clears-quote\" (def after-str (s) s)\n",
            "(defun add-two ; inline comment\n",
            "  (a b) (+ a b *ext-g* (ext-fn a)))\n",
            "(def- helper () nil)\n",
            "(def zero-nil nil 7)\n"
        ]
    )
    sig = xal_scan_sigs(sample)
    df = al_at(sig, 0)
    ldf = al_at(sig, 1)
    refs = al_at(sig, 3)
    ext_e0: XalStrAnyPair = cons("ext-fn", 1)
    ext_e1: XalStrAnyPair = cons("mut", cons(1, 1))
    ext_e2: XalStrAnyPair = cons("log1", cons(1, cons(0, 1)))
    ext_e3: XalStrAnyPair = cons("um", cons(2, cons(1, 257)))
    ext_str = xal_format_externs([ext_e0, ext_e1, ext_e2, ext_e3])
    if (not (al_num_eq(al_len(df), 4) and
        al_num_eq(df.get("g-str"), 0) and
        al_num_eq(df.get("after-str"), 1) and
        al_num_eq(df.get("add-two"), 2) and
        al_num_eq(df.get("zero-nil"), 0))):
        return "Self-test failed: bad defuns map"
    elif (not (al_num_eq(al_len(ldf), 1) and al_num_eq(ldf.get("helper"), 0))):
        return "Self-test failed: bad local-defuns map"
    elif (not (("*ext-g*" in refs) and ("ext-fn" in refs))):
        return "Self-test failed: missing referenced_syms"
    elif (("fake" in refs) or ("in-str" in refs)):
        return "Self-test failed: comment or string leaked into referenced_syms"
    elif ("quoted-fn" in df):
        return "Self-test failed: quoted-fn wrongly recorded as defun"
    elif (not al_equal(ext_str, "((\"ext-fn\" . 1) (\"mut\" 1 . 1) (\"log1\" 1 0 . 1) (\"um\" 2 1 . 257))\n")):
        return ("Self-test failed: bad format-externs: " + ext_str)
    elif al_truthy((
        lambda evil_nm:
            (
                lambda evil_ext:
                    (
                        lambda parsed_e:
                            al_bool((not (pairp(parsed_e) and
                                (tail(parsed_e) is None) and
                                pairp(head(parsed_e)) and
                                (tail(head(parsed_e)) is None) and
                                al_equal(head(head(head(parsed_e))), evil_nm) and
                                al_num_eq(tail(head(head(parsed_e))), 0))))
                    )(parse_lisp(evil_ext))
            )(xal_format_externs([cons(evil_nm, 0)]))
    )("z . 0)) ((xif-sig \"id-vec\" 1 (def id-vec (v) -> !vec nil))) ;")):
        return "Self-test failed: xal-format-externs did not neutralize symbol injection"
    elif (not ("xa-std-proper-list-p" in al_at(xal_scan_sigs("(def f (xs) `(1 ,@xs))\n"), 3))):
        return "Self-test failed: ,@ splice scanner missed xa-std-proper-list-p ref"
    elif (not al_truthy(xal_is_int_slice("99999999999999999999", 0, 20))):
        return "Self-test failed: BigInt token should scan as integer"
    else:
        mod_sample = bytes_concat(
            [
                "(import base)\n",
                "(module util.math (export add typed)\n",
                "  (import helper :as h)\n",
                "  (def- priv (x) x)\n",
                "  (def unexp () 1)\n",
                "  (def add (a b) (+ a b))\n",
                "  (def typed ((x i64) (y (vec i64))) -> i64 (+ x 1)))\n"
            ]
        )
        msig = xal_scan_sigs(mod_sample)
        mdf = al_at(msig, 0)
        mldf = al_at(msig, 1)
        mimps = al_at(msig, 4)
        if (not (al_num_eq(al_len(mdf), 2) and
            al_num_eq(mdf.get("util.math/add"), 2) and
            al_num_eq(mdf.get("util.math/typed"), 2))):
            return "Self-test failed: bad module exported defuns map"
        elif (not (al_num_eq(al_len(mldf), 2) and
            al_num_eq(mldf.get("util.math/priv"), 1) and
            al_num_eq(mldf.get("util.math/unexp"), 0))):
            return "Self-test failed: bad module local-defuns map"
        elif (not (("base" in mimps) and ("helper" in mimps))):
            return "Self-test failed: missing module imports"
        else:
            _ov, ok_ov = xal_parse_int_slice("99999999999999999999", 0, 20)
            if al_truthy(ok_ov):
                return "Self-test failed: integer overflow was not rejected"
            else:
                _o1, e_w = xal_parse_cli(["--workers", "65"], xal_default_cli_opts())
                if (e_w is None):
                    return "Self-test failed: --workers 65 was not rejected"
                else:
                    _o2, e_b = xal_parse_cli(["--bss-size", "268435457"], xal_default_cli_opts())
                    if (e_b is None):
                        return "Self-test failed: --bss-size > 256MiB was not rejected"
                    else:
                        xif_err = (lambda e1: (e1 if al_truthy(e1) else xal_run_self_test_xif_closure()))(xal_run_self_test_xif())
                        if al_truthy(xif_err):
                            return xif_err
                        else:
                            s_a1 = al_at(xal_scan_sigs("(struct pt (x i64))\n"), 7)
                            s_a2 = al_at(xal_scan_sigs("(struct pt (x i64) (y i64))\n"), 7)
                            s_b1 = al_at(xal_scan_sigs("(data box (Box (v i64)))\n"), 7)
                            s_b2 = al_at(xal_scan_sigs("(data box (Box (v i64)) Empty)\n"), 7)
                            s_c1 = al_at(xal_scan_sigs("(defmacro m (x) x)\n"), 7)
                            s_c2 = al_at(xal_scan_sigs("(defmacro m (x) (+ x 1))\n"), 7)
                            s_d1 = al_at(xal_scan_sigs("(module foo (export a) (import b :only (x) :as c) (def a () 1))\n"), 7)
                            s_d2 = al_at(xal_scan_sigs("(module foo (export a) (import b :only (x y) :as c) (def a () 1))\n"), 7)
                            s_d3 = al_at(xal_scan_sigs("(module foo (export a) (import b :only (x) :as d) (def a () 1))\n"), 7)
                            s_d4 = al_at(xal_scan_sigs("(module foo (export a e) (import b :only (x) :as c) (def a () 1))\n"), 7)
                            cmap0 = map_put({}, "u.aln", xal_scan_summary("(struct pt (x i64))\n(def f () 1)\n", 30, 7, "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"))
                            blob = xal_enc_sig_entries(["u.aln"], cmap0, [bytes_u32(1), "XSG8"])
                            cmap1 = xal_dec_sig_entries(blob, 8, al_len(blob), 1, {})
                            sum_u = xal_scan_summary("(def mut ((v !vec)) -> !vec v)\n", 31, 1, "1111111111111111111111111111111111111111111111111111111111111111")
                            sum_s = xal_scan_summary("(def mut ((v vec)) -> vec v)\n", 30, 1, "2222222222222222222222222222222222222222222222222222222222222222")
                            umap_u = xal_unpack_u64_map(al_at(sum_u, 8))
                            umap_s = xal_unpack_u64_map(al_at(sum_s, 8))
                            ext_u = xal_format_externs([cons("mut", xal_ext_sig_val("mut", 1, umap_u, {}))])
                            ext_s = xal_format_externs([cons("mut", xal_ext_sig_val("mut", 1, umap_s, {}))])
                            sum_m = xal_scan_summary("(def mfn ((a i64) (b !i64-vec) (c (vec i64)) (d !map (> (len d) 0))) -> i64 0)\n", 79, 1, "3333333333333333333333333333333333333333333333333333333333333333")
                            umap_m = xal_unpack_u64_map(al_at(sum_m, 8))
                            sum_mod = xal_scan_summary("(module um (export mu) (def mu ((v !vec)) -> !vec v) (def hu ((v !vec)) v))\n", 73, 1, "4444444444444444444444444444444444444444444444444444444444444444")
                            umap_mod = xal_unpack_u64_map(al_at(sum_mod, 8))
                            sum_c0 = xal_scan_summary("(def cfn (x) x)\n", 15, 1, "5555555555555555555555555555555555555555555555555555555555555555")
                            sum_c1 = xal_scan_summary("(def cfn (x) !io (print x))\n", 27, 1, "6666666666666666666666666666666666666666666666666666666666666666")
                            sum_c2 = xal_scan_summary("(def cret ((x i64)) -> (vec i64) (!fs-ro !dyn) x)\n", 50, 1, "7777777777777777777777777777777777777777777777777777777777777777")
                            sum_c3 = xal_scan_summary("(def cnil nil -> (i64 (> result 0)) (!io !try) 1)\n", 49, 1, "8888888888888888888888888888888888888888888888888888888888888888")
                            sum_cm = xal_scan_summary("(module cm (export cpub) (def cpub () !exec 1) (def chid () !net 2))\n", 73, 1, "9999999999999999999999999999999999999999999999999999999999999999")
                            sum_ffi1 = xal_scan_summary("(def f1 (p) !ffi (ffi-ptr-add p 8))\n", 36, 1, "c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1")
                            sum_ffi2 = xal_scan_summary("(def f2 (p) (!ffi !ffi) (ffi-read-i64 p 0))\n", 44, 1, "c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2")
                            sum_ffi3 = xal_scan_summary("(def f3 (p) (!io !ffi) (ffi-write-i64 p 0 1))\n", 46, 1, "c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3")
                            sum_ext1 = xal_scan_summary("(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> f64)\n", 52, 1, "c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4")
                            sum_ext2 = xal_scan_summary("(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> i64)\n", 52, 1, "c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5")
                            cpm_c0 = xal_unpack_u64_map(al_at(sum_c0, 9))
                            cpm_c1 = xal_unpack_u64_map(al_at(sum_c1, 9))
                            cpm_c2 = xal_unpack_u64_map(al_at(sum_c2, 9))
                            cpm_c3 = xal_unpack_u64_map(al_at(sum_c3, 9))
                            cpm_cm = xal_unpack_u64_map(al_at(sum_cm, 9))
                            cpm_f1 = xal_unpack_u64_map(al_at(sum_ffi1, 9))
                            cpm_f2 = xal_unpack_u64_map(al_at(sum_ffi2, 9))
                            cpm_f3 = xal_unpack_u64_map(al_at(sum_ffi3, 9))
                            ccache0 = map_put({}, "c.aln", sum_c1)
                            cblob = xal_enc_sig_entries(["c.aln"], ccache0, [bytes_u32(1), "XSG8"])
                            ccache1 = xal_dec_sig_entries(cblob, 8, al_len(cblob), 1, {})
                            sum_mm = xal_scan_summary("(module m (def helper () 99))\n(module n (export g) (def g () (helper)))\n", 72, 1, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
                            sum_mm_loc = xal_scan_summary("(module m (def helper () 99) (def f () (helper)))\n", 50, 1, "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")
                            hlp_tok = (bytes_u32(6) + "helper")
                            f_tok = (bytes_u32(1) + "f")
                            if ((string_find(al_at(sum_mm, 5), hlp_tok, 0) < 0) or
                                (string_find(al_at(sum_mm_loc, 5), hlp_tok, 0) >= 0) or
                                (string_find(al_at(sum_mm_loc, 10), hlp_tok, 0) < 0)):
                                return "Self-test failed: cross-module top-level extern hidden by sibling module def"
                            elif (al_equal(s_a1, s_a2) or
                                al_equal(s_b1, s_b2) or
                                al_equal(s_c1, s_c2) or
                                al_equal(s_d1, s_d2) or
                                al_equal(s_d1, s_d3) or
                                al_equal(s_d1, s_d4) or
                                (not al_equal(al_at(cmap1.get("u.aln"), 7), s_a1)) or
                                (string_find(al_at(cmap1.get("u.aln"), 10), f_tok, 0) < 0)):
                                return "Self-test failed: XSG8 decl signature or pruned-refs round-trip mismatch"
                            elif ((not al_equal(umap_u.get("mut"), 1)) or
                                ("mut" in umap_s) or
                                al_equal(al_at(sum_u, 7), al_at(sum_s, 7)) or
                                (not al_equal(umap_m.get("mfn"), 10)) or
                                (not al_equal(umap_mod.get("um/mu"), 1)) or
                                ("um/hu" in umap_mod)):
                                return "Self-test failed: !unique umask extraction or hash invalidation"
                            elif ((not al_equal(ext_u, "((\"mut\" 1 . 1))\n")) or (not al_equal(ext_s, "((\"mut\" . 1))\n"))):
                                return ("Self-test failed: !unique externs formatting: " + ext_u + " / " + ext_s)
                            elif (("cfn" in cpm_c0) or
                                (not al_equal(cpm_c1.get("cfn"), 1)) or
                                al_equal(al_at(sum_c0, 7), al_at(sum_c1, 7)) or
                                (not al_equal(cpm_c2.get("cret"), 258)) or
                                (not al_equal(cpm_c3.get("cnil"), 129)) or
                                (not al_equal(cpm_cm.get("cm/cpub"), 16)) or
                                ("cm/chid" in cpm_cm) or
                                (not al_equal(al_at(ccache1.get("c.aln"), 9), al_at(sum_c1, 9))) or
                                (not al_equal(cpm_f1.get("f1"), 512)) or
                                (not al_equal(cpm_f2.get("f2"), 512)) or
                                (not al_equal(cpm_f3.get("f3"), 513)) or
                                al_equal(al_at(sum_ext1, 7), al_at(sum_ext2, 7)) or
                                (not al_truthy(xal_cchk_mask_valid_p(512))) or
                                (not al_truthy(xal_cchk_mask_valid_p(1023))) or
                                al_truthy(xal_cchk_mask_valid_p(1024)) or
                                (not al_truthy(xal_cchk_mask_valid_p(66048))) or
                                (not al_truthy(xal_cchk_mask_valid_p(66559))) or
                                al_truthy(xal_cchk_mask_valid_p(66560)) or
                                (not al_truthy(xal_unit_may_have_iface_p("(extern-c c-h \"hypot\" ((x f64)) -> f64)\n"))) or
                                (not al_truthy(xal_unit_may_have_iface_p("(export-c \"my_fn\" my-fn ((x i64)) -> i64)\n")))):
                                return "Self-test failed: effect cap cmask scan, !ffi bit 9, hash invalidation, or XSG8 cap round-trip"
                            else:
                                return None

# Interface (XIF1) protocol: trigger/meta/sig lines parse, escaped weird names round-trip, bad input is rejected
def xal_run_self_test_xif():
    txt = bytes_concat(
        [
            "XIF1\n",
            "T pt make-pt mod:m a\\sb\n",
            "M (__xa_struct_meta \"pt\" 1 (0) 0 (any) nil)\n",
            "S make-pt 1 (def make-pt ((x any)) -> pt nil)\n",
            "S a\\s\"b 1 (def |a \"b| ((x i64)) -> i64 nil)\n"
        ]
    )
    rec, err = xal_xif_parse(txt)
    if al_truthy(err):
        return ("Self-test failed: interface parse: " + err)
    elif (not (al_equal(al_at(rec, 0), ["pt", "make-pt", "mod:m", "a b"]) and
        al_num_eq(xal_list_len(al_at(rec, 1)), 1) and
        al_equal(head(al_at(rec, 1)), "(__xa_struct_meta \"pt\" 1 (0) 0 (any) nil)") and
        al_num_eq(xal_list_len(al_at(rec, 2)), 2) and
        al_equal(al_at(head(al_at(rec, 2)), 0), "make-pt") and
        al_num_eq(al_at(head(al_at(rec, 2)), 1), 1) and
        al_equal(al_at(head(al_at(rec, 2)), 2), "(def make-pt ((x any)) -> pt nil)") and
        al_equal(al_at(head(tail(al_at(rec, 2))), 0), "a \"b") and
        al_equal(xal_xif_meta_name("(__xa_struct_meta \"p\\\"t\" 1)"), "p\"t"))):
        return "Self-test failed: bad interface record"
    else:
        smap = map_put({}, "a \"b", [0, 1, "(def |a \"b| ((x i64)) -> i64 nil)"])
        sits = xal_xif_sig_items(["a \"b"], smap, None)
        parsed_s = parse_lisp(head(sits))
        if (not (pairp(parsed_s) and (tail(parsed_s) is None) and al_equal(nth(1, head(parsed_s)), "a \"b"))):
            return "Self-test failed: xal-xif-sig-items did not escape quote in name"
        else:
            _r2, e2 = xal_xif_parse("XIF0\n")
            _r3, e3 = xal_xif_parse("XIF1\nS broken\n")
            _r4, e4 = xal_xif_parse("XIF1\nS f 1 (def g (x) nil)\n")
            _r5, e5 = xal_xif_parse("XIF1\nS f 1 (def f (x) nil) (def h () nil)\n")
            _r6, e6 = xal_xif_parse("XIF1\nM (def bogus () 1)\n")
            _r7, e7 = xal_xif_parse("XIF1\nT bad\\q\n")
            if (not (al_truthy(e2) and
                al_truthy(e3) and
                al_truthy(e4) and
                al_truthy(e5) and
                al_truthy(e6) and
                al_truthy(e7))):
                return "Self-test failed: malformed interface accepted"
            else:
                k1, m1 = xal_iface_header_key("(struct pt (x i64))\n(def f ((a i64)) -> i64 (+ a 1))\n", "fh1")
                k2, m2 = xal_iface_header_key("; comment\n(struct pt (x i64))\n(def f ((a i64)) -> i64 (+ a 999))\n", "fh2")
                k3, m3 = xal_iface_header_key("(struct pt (x i64))\n(def f ((a i64)) -> f64 (+ a 1))\n", "fh3")
                k4, m4 = xal_iface_header_key("(def plain (x) (+ x 1))\n", "fh4")
                k5, m5 = xal_iface_header_key("(defmacro m (x) x)\n(def f ((a i64)) -> i64 a)\n", "fh5")
                k6, m6 = xal_iface_header_key("(def |f x| ((a i64)) -> i64 a)\n", "fh6")
                if (not (al_truthy(m1) and al_truthy(m2) and al_equal(k1, k2) and (not al_equal(k1, "fh1")))):
                    return "Self-test failed: xal-iface-header-key changed on body-only edit"
                elif ((not al_truthy(m3)) or al_equal(k1, k3)):
                    return "Self-test failed: xal-iface-header-key missed return-type change"
                elif al_truthy(m4):
                    return "Self-test failed: xal-iface-header-key false positive on untyped file"
                elif (not (al_truthy(m5) and al_equal(k5, "fh5"))):
                    return "Self-test failed: xal-iface-header-key did not fail closed on defmacro"
                elif (not (al_truthy(m6) and al_equal(k6, "fh6"))):
                    return "Self-test failed: xal-iface-header-key did not fail closed on |...|"
                else:
                    return xal_run_self_test_t7_types()

# Verify XIF1 stub validation, header-key invalidation, and XSG8 sig scanning for T7 effect-poly defs and new types.
def xal_run_self_test_t7_types():
    stub_opt = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e nil)"
    stub_t7 = "(def (t7-fn !e) ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) (!io !e) nil)"
    stub_bad_hdr = "(def (bad-fn 123) ((x i64)) -> i64 nil)"
    src_eff1 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None None)))\n"
    src_eff2 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None (None))))\n"
    src_eff3 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) (!io !e) (match o ((Some x) (Some (f x))) (None None)))\n"
    src_eff4 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b (!io !e)))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None None)))\n"
    src_cap1 = "(def log-x ((x i64)) -> i64 !io x)\n"
    src_cap2 = "(def log-x ((x i64)) -> i64 !net x)\n"
    src_t7a = "(def f ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) (if (null x) nil (vec (force fut) \"ok\")))\n"
    src_t7b = "(def f ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) nil)\n"
    src_t7c = "(def f ((x (? str)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) nil)\n"
    src_type1 = "(type OptInt (? i64))\n"
    src_type2 = "(type OptInt (? str))\n"
    sig_eff = xal_scan_sigs(src_eff1)
    sig_ioe = xal_scan_sigs(src_eff3)
    sig_rev = xal_scan_sigs("(def (rev-cap !e) ((f (fn () i64 (!e !net)))) -> i64 (!e !net) (f))\n")
    sig_mod = xal_scan_sigs("(module em (export om) (def (om a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) (!io !e) o))\n")
    dh_t1 = al_at(xal_scan_sigs(src_type1), 7)
    dh_t2 = al_at(xal_scan_sigs(src_type2), 7)
    if (not al_truthy(xal_xif_valid_stub_p("option-map", stub_opt))):
        return "Self-test failed: xal-xif-valid-stub-p rejected effect-poly option-map stub"
    elif (not al_truthy(xal_xif_valid_stub_p("t7-fn", stub_t7))):
        return "Self-test failed: xal-xif-valid-stub-p rejected T7 (?/tuple/future/!e) stub"
    elif al_truthy(xal_xif_valid_stub_p("bad-fn", stub_bad_hdr)):
        return "Self-test failed: xal-xif-valid-stub-p accepted non-symbol generic header"
    elif al_truthy(xal_xif_valid_stub_p("bad-dot", "(def (bad-dot a) (x) nil . tail)")):
        return "Self-test failed: xal-xif-valid-stub-p accepted improper stub list"
    elif (not (al_num_eq((al_at(sig_eff, 0)).get("option-map"), 2) and
        (not ("option-map" in al_at(sig_eff, 9))) and
        al_num_eq((al_at(sig_ioe, 0)).get("option-map"), 2) and
        al_num_eq((al_at(sig_ioe, 9)).get("option-map"), 1) and
        al_num_eq((al_at(sig_rev, 0)).get("rev-cap"), 1) and
        al_num_eq((al_at(sig_rev, 9)).get("rev-cap"), 8) and
        al_num_eq((al_at(sig_mod, 0)).get("em/om"), 2) and
        al_num_eq((al_at(sig_mod, 9)).get("em/om"), 1) and
        al_num_eq(al_len(al_at(xal_scan_sigs("(def (. a) (x) x)\n(def (g . b) (x) x)\n"), 0)), 0))):
        return "Self-test failed: XSG8 scanner missed generic/effect-poly def arity, cap mask, or malformed header rejection"
    elif al_equal(dh_t1, dh_t2):
        return "Self-test failed: XSG8 decl hash missed (type ...) alias change"
    elif (not (al_truthy(xal_unit_may_have_iface_p(src_eff1)) and
        al_truthy(xal_unit_may_have_iface_p(src_t7a)) and
        al_truthy(xal_unit_may_have_iface_p(src_type1)) and
        al_truthy(xal_unit_may_have_iface_p("(def f (x) !io (print x))\n")) and
        al_truthy(xal_unit_may_have_iface_p("(def f (x) (!io !net) (print x))\n")) and
        al_truthy(xal_unit_may_have_iface_p("(def f (x) (|!io|) (print x))\n")) and
        al_truthy(xal_unit_may_have_iface_p("(def f (x) (\\!io) (print x))\n")) and
        al_truthy(xal_unit_may_have_iface_p("(def f (x) (|!io| !net) (print x))\n")) and
        (not al_truthy(xal_unit_may_have_iface_p("(def plain (x) (+ x 1))\n"))))):
        return "Self-test failed: xal-unit-may-have-iface-p regression on T7 forms"
    else:
        ke1, me1 = xal_iface_header_key(src_eff1, "e1")
        ke2, me2 = xal_iface_header_key(src_eff2, "e2")
        ke3, me3 = xal_iface_header_key(src_eff3, "e3")
        ke4, me4 = xal_iface_header_key(src_eff4, "e4")
        kc1, mc1 = xal_iface_header_key(src_cap1, "c1")
        kc2, mc2 = xal_iface_header_key(src_cap2, "c2")
        kt1, mt1 = xal_iface_header_key(src_t7a, "t1")
        kt2, mt2 = xal_iface_header_key(src_t7b, "t2")
        kt3, mt3 = xal_iface_header_key(src_t7c, "t3")
        if (not (al_truthy(me1) and al_truthy(me2) and al_equal(ke1, ke2) and (not al_equal(ke1, "e1")))):
            return "Self-test failed: xal-iface-header-key failed on effect-poly body-only edit"
        elif ((not al_truthy(me3)) or al_equal(ke1, ke3)):
            return "Self-test failed: xal-iface-header-key missed !e -> (!io !e) cap change"
        elif ((not al_truthy(me4)) or al_equal(ke1, ke4)):
            return "Self-test failed: xal-iface-header-key missed fn effect param change"
        elif ((not al_truthy(mc1)) or (not al_truthy(mc2)) or al_equal(kc1, kc2)):
            return "Self-test failed: xal-iface-header-key missed !io -> !net cap change"
        elif (not (al_truthy(mt1) and al_truthy(mt2) and al_equal(kt1, kt2) and (not al_equal(kt1, "t1")))):
            return "Self-test failed: xal-iface-header-key changed on (?/tuple/future) body-only edit"
        elif ((not al_truthy(mt3)) or al_equal(kt1, kt3)):
            return "Self-test failed: xal-iface-header-key missed (? i64) -> (? str) change"
        else:
            return xal_run_self_test_t7_multi_unit_eff()

# Verify multi-unit XIF1/XSG8 propagation and !e -> (!io !e) header-key invalidation for effect-polymorphic apply-e.
def xal_run_self_test_t7_multi_unit_eff():
    stub_ae = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e nil)"
    stub_ae_io = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 (!io !e) nil)"
    src_u0_e = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (f x))\n"
    src_u0_e2 = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (+ (f x) 1))\n"
    src_u0_ioe = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 (!io !e) (f x))\n"
    src_u0_noret_e = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) !e (f x))\n"
    src_u0_noret_ioe = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) (!io !e) (f x))\n"
    src_u1 = "(def main () -> i64 !io (apply-e (lambda ((n i64)) -> i64 (+ n 1)) 41))\n"
    xif_u0_txt = ("XIF1\nT apply-e\nS apply-e 2 " + stub_ae + "\n")
    sum_u0_e = xal_scan_summary(src_u0_e, al_len(src_u0_e), 1, "1111111111111111111111111111111111111111111111111111111111111111")
    sum_u0_ioe = xal_scan_summary(src_u0_ioe, al_len(src_u0_ioe), 2, "2222222222222222222222222222222222222222222222222222222222222222")
    sum_u1 = xal_scan_summary(src_u1, al_len(src_u1), 1, "3333333333333333333333333333333333333333333333333333333333333333")
    cm_u0_e = xal_unpack_u64_map(al_at(sum_u0_e, 9))
    cm_u0_ioe = xal_unpack_u64_map(al_at(sum_u0_ioe, 9))
    rec_u0, perr = xal_xif_parse(xif_u0_txt)
    if (al_truthy(perr) or
        (not al_truthy(xal_xif_valid_stub_p("apply-e", stub_ae))) or
        (not al_truthy(xal_xif_valid_stub_p("apply-e", stub_ae_io)))):
        return "Self-test failed: XIF1 rejected apply-e effect-poly stub"
    else:
        imap = map_put(map_put({}, 0, rec_u0), 1, [None, None, None])
        ictx = xal_xif_context(imap, 2, {})
        xif_for_u1 = xal_xif_text_for(1, al_at(sum_u1, 5), al_at(sum_u1, 10), "", ictx)
        ka1, ma1 = xal_iface_header_key(src_u0_e, "ae1")
        ka2, ma2 = xal_iface_header_key(src_u0_e2, "ae2")
        ka3, ma3 = xal_iface_header_key(src_u0_ioe, "ae3")
        kn1, mn1 = xal_iface_header_key(src_u0_noret_e, "an1")
        kn2, mn2 = xal_iface_header_key(src_u0_noret_ioe, "an2")
        if (string_find(xif_for_u1, ("(xif-sig \"apply-e\" 2 " + stub_ae + ")"), 0) < 0):
            return "Self-test failed: multi-unit XIF1 did not propagate apply-e effect-poly stub to caller unit"
        elif (("apply-e" in cm_u0_e) or
            (not al_num_eq(cm_u0_ioe.get("apply-e"), 1)) or
            al_equal(al_at(sum_u0_e, 7), al_at(sum_u0_ioe, 7))):
            return "Self-test failed: XSG8 cmask or decl-hash missed apply-e !e -> (!io !e) change"
        elif (not (al_truthy(ma1) and al_truthy(ma2) and al_equal(ka1, ka2) and (not al_equal(ka1, "ae1")))):
            return "Self-test failed: xal-iface-header-key changed on apply-e body-only edit"
        elif ((not al_truthy(ma3)) or al_equal(ka1, ka3)):
            return "Self-test failed: xal-iface-header-key missed apply-e !e -> (!io !e) invalidation"
        elif ((not al_truthy(mn1)) or (not al_truthy(mn2)) or al_equal(kn1, kn2)):
            return "Self-test failed: xal-iface-header-key missed no-ret apply-e !e -> (!io !e) invalidation"
        else:
            return xal_run_self_test_w8_fixes()

# Verify W8 linker fixes: string return type + !io cap scanning, sole-body !io/(!io) not misparsed as caps,
# untyped (values ...) XIF1 trigger, bit-16 clo-ok verification, CAP_CHECKED high-bit rejection at the
# XAO1, binary cchk, and link-check boundaries, the private-xao-v8 cache key bump, and the tc CLI flags.
def xal_run_self_test_w8_fixes():
    s_str = xal_scan_sigs("(def f () -> \"i64\" !io (print 1))\n")
    s_sb1 = xal_scan_sigs("(def f (!io) !io)\n")
    s_sb2 = xal_scan_sigs("(def f () (!io))\n")
    cm_str = al_at(s_str, 9)
    cm_sb1 = al_at(s_sb1, 9)
    cm_sb2 = al_at(s_sb2, 9)
    mv_src = "(def get-p () (values 1 2))\n"
    base_opts = xal_default_cli_opts()
    x6_after = xal_xao6_cmd(["comp", "--call", "xa-compile-xao-air-x64", "--strict-types", "--arg", "u0"])
    x6_notc = xal_xao6_cmd(["comp", "--call", "xa-compile-xao-a64", "--no-typecheck", "--arg", "u0"])
    x6_before = xal_xao6_cmd(["comp", "--strict-types", "--call", "xa-compile-xao-air-x64", "--arg", "u0"])
    x6_val_skip = xal_xao6_cmd(["comp", "--arg", "--call", "xa-compile-xao-air-x64"])
    cchk_ok = map_put({}, "noisy", 65537)
    cchk_hi = map_put({}, "noisy", 131073)
    cchk_hi_clo = map_put({}, "noisy", 196609)
    cchk_mid = map_put({}, "noisy", 1025)
    cchk_bare = map_put({}, "noisy", 65536)
    cchk_neg = map_put({}, "noisy", -1)
    cexp_io = map_put({}, "noisy", cons(1, 1))
    want_bad = "Link error: invalid CAP_CHECKED mask for noisy"
    bin_ok = bytes_concat([bytes_u32(5), "noisy", bytes_u32(65537), bytes_u32(0)])
    bin_hi17 = bytes_concat([bytes_u32(5), "noisy", bytes_u32(131073), bytes_u32(0)])
    bin_hi63 = bytes_concat([bytes_u32(5), "noisy", bytes_u32(1), bytes_u32(2147483648)])
    bin_short = bytes_concat([bytes_u32(5), "noisy", bytes_u32(65537)])
    xao1_hi = "XAO1 o_hi_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED noisy 131073\nEND\n"
    key_v7 = xal_hash16_multi(["private-xao-v7", "x86_64-linux", sha256("same")])
    key_v8 = xal_compiler_cache_key("x86_64-linux", "same")
    key_strict = xal_compiler_cache_key_tc("x86_64-linux", "strict", "same")
    key_notc = xal_compiler_cache_key_tc("x86_64-linux", "notc", "same")
    kmv, mmv = xal_iface_header_key(mv_src, "mv1")
    op1, e1 = xal_parse_cli(["--strict-types"], base_opts)
    op2, e2 = xal_parse_cli(["--strict-types", "--no-typecheck"], base_opts)
    op3, e3 = xal_parse_cli(["--no-typecheck"], base_opts)
    _op4, e4 = xal_parse_cli(["--no-typecheck", "--strict-types"], base_opts)
    _xo, e_xao1_hi = xal_parse_xao1(xao1_hi)
    if (not al_num_eq(cm_str.get("f"), 1)):
        return "Self-test failed: XSG8 missed !io after string literal return type"
    elif (("f" in cm_sb1) or ("f" in cm_sb2)):
        return "Self-test failed: XSG8 misparsed sole-body !io or (!io) as capability clause"
    elif ((not al_truthy(xal_unit_may_have_iface_p(mv_src))) or
        (not al_truthy(mmv)) or
        (not al_equal(kmv, "mv1"))):
        return "Self-test failed: untyped (values ...) must trigger XIF1 extraction"
    elif (not (xal_check_one_cap(sym("clo"), "noisy", 0, None, cchk_ok, cexp_io) is None)):
        return "Self-test failed: bit-16 clo-ok flag in obj-cchk must allow verified effect-poly closure pass"
    elif ((not al_equal(xal_check_one_cap(sym("clo"), "noisy", 0, None, cchk_hi, cexp_io), want_bad)) or
        (not al_equal(xal_check_one_cap(sym("clo"), "noisy", 0, None, cchk_hi_clo, cexp_io), want_bad)) or
        (not al_equal(xal_check_one_cap(sym("fn"), "noisy", 0, None, cchk_mid, cexp_io), want_bad)) or
        (not al_equal(xal_check_one_cap(sym("clo"), "noisy", 0, None, cchk_bare, cexp_io), want_bad)) or
        (not al_equal(xal_check_one_cap(sym("fn"), "noisy", 1, None, cchk_neg, cexp_io), want_bad))):
        return "Self-test failed: xal-check-one-cap did not reject unvalidated CAP_CHECKED bits"
    elif (e_xao1_hi is None):
        return "Self-test failed: xal-parse-xao1 did not reject high-bit CAP_CHECKED"
    elif ((not al_truthy(xal_validate_cchk_bin(bin_ok, 0, al_len(bin_ok)))) or
        al_truthy(xal_validate_cchk_bin(bin_hi17, 0, al_len(bin_hi17))) or
        al_truthy(xal_validate_cchk_bin(bin_hi63, 0, al_len(bin_hi63))) or
        al_truthy(xal_validate_cchk_bin(bin_short, 0, al_len(bin_short)))):
        return "Self-test failed: xal-validate-cchk-bin did not reject high-bit, u64-hi, or truncated CAP_CHECKED"
    elif (al_equal(key_v8, key_v7) or
        al_equal(key_v8, key_strict) or
        al_equal(key_v8, key_notc) or
        al_equal(key_strict, key_notc)):
        return "Self-test failed: private-xao-v8 cache key did not invalidate v7 or isolate tc-mode"
    elif ((not al_equal(x6_after, ["comp", "--call", "xa-compile-xao7-air-x64", "--strict-types", "--arg", "u0"])) or
        (not al_equal(x6_notc, ["comp", "--call", "xa-compile-xao7-a64", "--no-typecheck", "--arg", "u0"])) or
        (not al_equal(x6_before, ["comp", "--strict-types", "--call", "xa-compile-xao7-air-x64", "--arg", "u0"])) or
        (not (x6_val_skip is None))):
        return "Self-test failed: xal-xao6-cmd did not preserve XAO7 fast path with tc flags"
    elif (al_truthy(e1) or
        (not al_equal(al_at(op1, 9), "strict")) or
        al_truthy(e3) or
        (not al_equal(al_at(op3, 9), "notc"))):
        return "Self-test failed: xal-parse-cli did not accept --strict-types / --no-typecheck"
    elif ((e2 is None) or (e4 is None)):
        return "Self-test failed: xal-parse-cli did not reject --strict-types with --no-typecheck"
    else:
        return xal_run_self_test_t9a_types()

# Verify XIF1 stub validation/serialization, XSG8 arity scanning, and header-key invalidation for the Wave-T9A
# surface types: typed &rest binders, typed actors (pid M), and closed unions (or T1 T2 ...).
def xal_run_self_test_t9a_types():
    stub_rest = "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 nil)"
    stub_bare = "(def bare-rest (a &rest xs) nil)"
    stub_pid = "(def ping ((p (pid Msg)) (x (or i64 str))) -> (pid Msg) nil)"
    stub_union = "(def pick ((x (? (or i64 str)))) -> (or i64 str (list i64)) nil)"
    meta_union = "(__xa_type_meta \"u\" 0 nil (or i64 str))"
    src_rest = "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs)))\n"
    src_rest2 = "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs) 1))\n"
    src_rest3 = "(def rest-sum ((a i64) &rest (xs (list str))) -> i64 (+ a (len xs)))\n"
    src_bare = "(def bare-rest (a &rest xs) (list a xs))\n"
    src_bare2 = "(def bare-rest (a b) (list a b))\n"
    src_union = "(def pick ((x (or i64 str))) -> (or i64 str) x)\n"
    src_union2 = "(def pick ((x (or i64 sym))) -> (or i64 str) x)\n"
    src_pid = "(def ping ((p (pid i64))) -> (pid i64) p)\n"
    src_pid2 = "(def ping ((p (pid str))) -> (pid i64) p)\n"
    xif_txt = ("XIF1\nT rest-sum ping pick\n" + "M " + meta_union + "\n" + "S rest-sum 2 " + stub_rest + "\n" + "S ping 2 " + stub_pid + "\n" + "S pick 1 " + stub_union + "\n")
    df_rest = al_at(xal_scan_sigs(src_rest), 0)
    df_bare = al_at(xal_scan_sigs(src_bare), 0)
    df_pid = al_at(xal_scan_sigs(src_pid), 0)
    df_union = al_at(xal_scan_sigs(src_union), 0)
    rec, perr = xal_xif_parse(xif_txt)
    if al_truthy(perr):
        return ("Self-test failed: T9A interface parse: " + perr)
    elif (not (al_truthy(xal_xif_valid_stub_p("rest-sum", stub_rest)) and
        al_truthy(xal_xif_valid_stub_p("bare-rest", stub_bare)) and
        al_truthy(xal_xif_valid_stub_p("ping", stub_pid)) and
        al_truthy(xal_xif_valid_stub_p("pick", stub_union)) and
        al_truthy(xal_xif_valid_meta_p(meta_union)))):
        return "Self-test failed: XIF1 rejected a T9A typed &rest / bare &rest / (pid M) / (or ...) stub"
    elif (not (al_num_eq(xal_list_len(al_at(rec, 2)), 3) and
        al_equal(al_at(head(al_at(rec, 2)), 0), "rest-sum") and
        al_num_eq(al_at(head(al_at(rec, 2)), 1), 2) and
        al_equal(al_at(head(al_at(rec, 2)), 2), stub_rest))):
        return "Self-test failed: XIF1 did not round-trip the T9A typed &rest stub"
    elif (not al_num_eq(al_map_get_or(df_rest, "rest-sum", -1), 2)):
        return "Self-test failed: XSG8 sig scan counted the &rest marker as a parameter"
    elif (not al_num_eq(al_map_get_or(df_bare, "bare-rest", -1), 2)):
        return "Self-test failed: XSG8 sig scan miscounted a bare &rest parameter list"
    elif (not (al_num_eq(al_map_get_or(df_pid, "ping", -1), 1) and
        al_num_eq(al_map_get_or(df_union, "pick", -1), 1))):
        return "Self-test failed: XSG8 sig scan miscounted (pid M) / (or ...) parameters"
    else:
        kr1, mr1 = xal_iface_header_key(src_rest, "r1")
        kr2, mr2 = xal_iface_header_key(src_rest2, "r2")
        kr3, mr3 = xal_iface_header_key(src_rest3, "r3")
        kb1, mb1 = xal_iface_header_key(src_bare, "b1")
        kb2, mb2 = xal_iface_header_key(src_bare2, "b2")
        ku1, mu1 = xal_iface_header_key(src_union, "u1")
        ku2, mu2 = xal_iface_header_key(src_union2, "u2")
        kp1, mp1 = xal_iface_header_key(src_pid, "p1")
        kp2, mp2 = xal_iface_header_key(src_pid2, "p2")
        if (not (al_truthy(mr1) and al_truthy(mr2) and al_equal(kr1, kr2) and (not al_equal(kr1, "r1")))):
            return "Self-test failed: xal-iface-header-key changed on a typed &rest body-only edit"
        elif ((not al_truthy(mr3)) or al_equal(kr1, kr3)):
            return "Self-test failed: xal-iface-header-key missed &rest (list i64) -> (list str) change"
        elif (not al_truthy(mb1)):
            return "Self-test failed: xal-iface-header-key treated a bare &rest unit as interface-free"
        elif al_equal(kb1, kb2):
            return "Self-test failed: xal-iface-header-key missed bare (a &rest xs) -> (a b) change"
        elif ((not al_truthy(mu1)) or (not al_truthy(mu2)) or al_equal(ku1, ku2)):
            return "Self-test failed: xal-iface-header-key missed (or i64 str) -> (or i64 sym) change"
        elif ((not al_truthy(mp1)) or (not al_truthy(mp2)) or al_equal(kp1, kp2)):
            return "Self-test failed: xal-iface-header-key missed (pid i64) -> (pid str) change"
        else:
            return xal_run_self_test_t9b_types()

# Verify XIF1 stub validation/serialization, XSG8 arity and uniqueness scanning, and header-key invalidation for the
# Wave-T9B surface types: effect-parameterized struct/data/type headers and length-indexed vectors, plus a
# real cross-unit `(type (Handler !e) ...)` alias pulled through the XIF closure by a sibling stub.
def xal_run_self_test_t9b_types():
    stub_eff = "(def (route !e) ((r (Router !e)) (x i64)) -> (Router !e) nil)"
    stub_vecn = "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> (u8-vec 2) nil)"
    stub_uvecn = "(def mut ((v (!f64-vec 4)) (w (!vec i64 3))) -> (!u8-vec 2) nil)"
    meta_eff = "(__xa_type_meta \"handler\" 1 (\"!e\") (fn (i64) i64 !e))"
    meta_eff_bad = "(__xa_type_meta \"handler\" 1 (fn (i64) i64 !e) nil)"
    meta_struct = "(__xa_struct_meta \"router\" 1 ((h (fn (i64) i64 !e))))"
    src_eff = "(def (route !e) ((r (Router !e)) (x i64)) -> (Router !e) !e r)\n"
    src_eff2 = "(def (route !e) ((r (Router !io)) (x i64)) -> (Router !e) !e r)\n"
    src_vecn = "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> i64 (f64-vec-len v))\n"
    src_vecn2 = "(def lanes ((v (f64-vec 8)) (w (vec i64 3))) -> i64 (f64-vec-len v))\n"
    src_vecn3 = "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> i64 (fx+ 1 (f64-vec-len v)))\n"
    src_uvecn = "(def mut ((v (!f64-vec 4)) (x i64)) -> i64 (f64-vec-len v))\n"
    src_struct = "(struct (Router !e) (h (fn (i64) i64 !e)))\n"
    src_struct2 = "(struct (Router !e) (h (fn (i64) i64 !e)) (nm str))\n"
    xif_txt = ("XIF1\nT route lanes mut\n" + "M " + meta_eff + "\n" + "M " + meta_struct + "\n" + "S route 2 " + stub_eff + "\n" + "S lanes 2 " + stub_vecn + "\n" + "S mut 2 " + stub_uvecn + "\n")
    df_eff = al_at(xal_scan_sigs(src_eff), 0)
    df_vecn = al_at(xal_scan_sigs(src_vecn), 0)
    imap_h = map_put(map_put(map_put({}, 0, [["handler"], [meta_eff], None]), 1, [None, None, [["use-h", 2, "(def (use-h !e) ((f (Handler !e)) (x i64)) -> i64 !e nil)"]]]), 2, [None, None, None])
    ictx_h = xal_xif_context(imap_h, 3, {})
    txt_h = xal_xif_text_for(2, bytes_concat([bytes_u32(5), "use-h"]), "", "", ictx_h)
    uq_uvecn = al_at(xal_scan_sigs(src_uvecn), 8)
    rec, perr = xal_xif_parse(xif_txt)
    if al_truthy(perr):
        return ("Self-test failed: T9B interface parse: " + perr)
    elif (not (al_truthy(xal_xif_valid_stub_p("route", stub_eff)) and
        al_truthy(xal_xif_valid_stub_p("lanes", stub_vecn)) and
        al_truthy(xal_xif_valid_stub_p("mut", stub_uvecn)) and
        al_truthy(xal_xif_valid_meta_p(meta_eff)) and
        al_truthy(xal_xif_valid_meta_p(meta_struct)))):
        return "Self-test failed: XIF1 rejected a T9B effect-parameterized / length-indexed stub or meta"
    elif al_truthy(xal_xif_valid_meta_p(meta_eff_bad)):
        return "Self-test failed: XIF1 accepted a __xa_type_meta with tparams and target swapped"
    elif ((string_find(txt_h, ("(xif-meta " + (meta_eff + ")")), 0) < 0) or
        (string_find(txt_h, "(xif-sig \"use-h\" 2 ", 0) < 0)):
        return "Self-test failed: XIF closure did not pull the cross-unit (type (Handler !e) ...) alias meta"
    elif (not (al_num_eq(xal_list_len(al_at(rec, 2)), 3) and
        al_equal(al_at(head(al_at(rec, 2)), 0), "route") and
        al_num_eq(al_at(head(al_at(rec, 2)), 1), 2) and
        al_equal(al_at(head(al_at(rec, 2)), 2), stub_eff))):
        return "Self-test failed: XIF1 did not round-trip the T9B effect-parameterized stub"
    elif (not (al_num_eq(al_map_get_or(df_eff, "route", -1), 2) and
        al_num_eq(al_map_get_or(df_vecn, "lanes", -1), 2))):
        return "Self-test failed: XSG8 sig scan miscounted (Router !e) / (f64-vec N) parameters"
    elif (not al_num_eq(al_map_get_or(uq_uvecn, "mut", -1), 1)):
        return "Self-test failed: XSG8 sig scan lost the unique mask of a (!f64-vec N) parameter"
    else:
        ke1, me1 = xal_iface_header_key(src_eff, "e1")
        ke2, me2 = xal_iface_header_key(src_eff2, "e2")
        kv1, mv1 = xal_iface_header_key(src_vecn, "v1")
        kv2, mv2 = xal_iface_header_key(src_vecn2, "v2")
        kv3, mv3 = xal_iface_header_key(src_vecn3, "v3")
        ks1, ms1 = xal_iface_header_key(src_struct, "s1")
        ks2, ms2 = xal_iface_header_key(src_struct2, "s2")
        if ((not al_truthy(me1)) or (not al_truthy(me2)) or al_equal(ke1, ke2)):
            return "Self-test failed: xal-iface-header-key missed (Router !e) -> (Router !io) change"
        elif ((not al_truthy(mv1)) or (not al_truthy(mv2)) or al_equal(kv1, kv2)):
            return "Self-test failed: xal-iface-header-key missed (f64-vec 4) -> (f64-vec 8) change"
        elif (not (al_truthy(mv3) and al_equal(kv1, kv3) and (not al_equal(kv1, "v1")))):
            return "Self-test failed: xal-iface-header-key changed on a length-indexed body-only edit"
        elif (not al_truthy(ms1)):
            return "Self-test failed: xal-iface-header-key treated an (struct (Name !e) ...) unit as interface-free"
        elif ((not al_truthy(ms2)) or al_equal(ks1, ks2)):
            return "Self-test failed: xal-iface-header-key missed an effect-parameterized struct field change"
        else:
            return xal_run_self_test_t9c_types()

# Verify Wave-T9C linking support: XIF1 validation of trait/impl metadata and trait-constrained generic stubs,
# cross-unit duplicate-impl detection that still allows one trait to be implemented for several types, and XSG8
# scanning that keeps impl method clauses out of a unit's top-level definition table.
def xal_run_self_test_t9c_types():
    stub_con = "(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a nil)"
    stub_bad = "(def (max-of (a Ord) 5) ((x a) (y a)) -> a nil)"
    meta_trait = "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ((\"cmp\" ((\"x\" a) (\"y\" a)) i64 nil)))"
    meta_impl_i64 = "(__xa_impl_meta \"ord\" \"i64\" ((\"cmp\" \"__xat_impl_ord_i64_cmp\")))"
    meta_impl_str = "(__xa_impl_meta \"ord\" \"str\" ((\"cmp\" \"__xat_impl_ord_str_cmp\")))"
    meta_trait_bad = "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ())"
    meta_impl_bad = "(__xa_impl_meta \"ord\" 5 ((\"cmp\" \"__xat_impl_ord_i64_cmp\")))"
    meta_trait_old = "(__xa_trait_meta \"ord\" \"a\" ((\"cmp\" 2)))"
    meta_impl_old = "(__xa_impl_meta \"ord\" \"i64\" (\"cmp\"))"
    meta_trait_noret = "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ((\"cmp\" ((\"x\" a)) nil nil)))"
    meta_impl_dotted = "(__xa_impl_meta \"ord\" \"i64\" ((\"cmp\" . \"__xat_impl_ord_i64_cmp\")))"
    meta_trait_ctr = "(__xa_trait_meta \"pos\" \"Pos\" \"a\" ((\"bump\" ((\"x\" a)) i64 nil ((ensures (>= result 50))))))"
    meta_trait_ctr_bad = "(__xa_trait_meta \"pos\" \"Pos\" \"a\" ((\"bump\" ((\"x\" a)) i64 nil (bogus))))"
    meta_trait_ptx = "(__xa_trait_meta \"evil\" \"Evil\" \"a\" ((\"pt-x\" ((\"v\" a)) i64 nil)))"
    imap_hij = map_put(map_put({}, 0, [["evil", "pt-x"], [meta_trait_ptx], None]), 1, [["pt", "pt-x"], None, [["pt-x", 1, "(def pt-x ((v pt)) -> i64 nil)"]]])
    imap_nohij = map_put(map_put({}, 0, [["evil", "pt-x"], [meta_trait_ptx], None]), 1, [["pt"], None, [["pt-y", 1, "(def pt-y ((v pt)) -> i64 nil)"]]])
    src_t9c = ("(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 1)))\n" + "(def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n")
    src_t9c2 = ("(trait (Ord a) (cmp ((x a) (y a)) -> str))\n" + "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> str \"x\"))\n" + "(def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (len (cmp x y)) 0) x y))\n")
    sig_t9c = xal_scan_sigs(src_t9c)
    df_t9c = al_at(sig_t9c, 0)
    paths = ["u0.aln", "u1.aln"]
    imap_dup = map_put(map_put({}, 0, [["ord"], [meta_trait, meta_impl_i64], None]), 1, [["ord"], [meta_impl_i64], None])
    imap_ok = map_put(map_put({}, 0, [["ord"], [meta_trait, meta_impl_i64], None]), 1, [["ord"], [meta_impl_str], None])
    xif_txt = ("XIF1\nT ord cmp max-of\n" + "M " + meta_trait + "\n" + "M " + meta_impl_i64 + "\n" + "S max-of 3 " + stub_con + "\n")
    rec, perr = xal_xif_parse(xif_txt)
    if al_truthy(perr):
        return ("Self-test failed: T9C interface parse: " + perr)
    elif (not (al_truthy(xal_xif_valid_meta_p(meta_trait)) and
        al_truthy(xal_xif_valid_meta_p(meta_impl_i64)) and
        al_truthy(xal_xif_valid_stub_p("max-of", stub_con)))):
        return "Self-test failed: XIF1 rejected a T9C trait/impl meta or trait-constrained generic stub"
    elif (al_truthy(xal_xif_valid_meta_p(meta_trait_bad)) or
        al_truthy(xal_xif_valid_meta_p(meta_impl_bad)) or
        al_truthy(xal_xif_valid_meta_p(meta_trait_old)) or
        al_truthy(xal_xif_valid_meta_p(meta_impl_old)) or
        al_truthy(xal_xif_valid_meta_p(meta_trait_noret)) or
        al_truthy(xal_xif_valid_meta_p(meta_impl_dotted))):
        return "Self-test failed: XIF1 accepted a malformed T9C trait/impl meta"
    elif al_truthy(xal_xif_valid_stub_p("max-of", stub_bad)):
        return "Self-test failed: XIF1 accepted a constrained generic header with a non-symbol constraint entry"
    elif (not al_truthy(xal_xif_valid_meta_p(meta_trait_ctr))):
        return "Self-test failed: XIF1 rejected a T9C trait meta carrying method contracts"
    elif al_truthy(xal_xif_valid_meta_p(meta_trait_ctr_bad)):
        return "Self-test failed: XIF1 accepted a T9C trait meta with a malformed contract slot"
    elif (xal_xif_trait_collide_check(imap_hij, None, 2, paths, {}) is None):
        return "Self-test failed: linker accepted a trait method named like a sibling unit's struct accessor"
    elif (not (xal_xif_trait_collide_check(imap_nohij, None, 2, paths, {}) is None)):
        return "Self-test failed: linker rejected a trait method that collides with nothing"
    elif (xal_xif_trait_collide_check(imap_nohij, None, 2, paths, map_put({}, "pt-x", 1)) is None):
        return "Self-test failed: linker accepted a trait method named like a user macro"
    elif (not al_equal(xal_src_macro_names("#!/usr/bin/env alien-run\n(defmacro twice (e) e)\n(def f () 1)\n"), ["twice"])):
        return "Self-test failed: linker missed a top-level defmacro name"
    elif (not al_equal(xal_src_macro_names("(DEFMACRO twice (e) e)\n"), ["twice"])):
        return "Self-test failed: linker missed an uppercase top-level DEFMACRO name"
    elif (not al_equal(xal_src_macro_names("(|de\\fmacro| twice (e) e)\n"), ["twice"])):
        return "Self-test failed: linker missed a pipe-escaped top-level defmacro name"
    elif (xal_xif_trait_collide_check(imap_nohij, None, 2, paths, xal_prelude_macro_owners("(xao-pre-item 1 (defmacro pt-x (x) x))\n", 2, {})) is None):
        return "Self-test failed: linker accepted a trait method named like a prelude wave-generated macro"
    elif (not al_equal(xal_parse_xme_meta(";; xao-xme-meta: ((\"bar\" \"m1\") (\"baz\"))\n(def main () 1)\n"), cons(["bar", "m1"], ["baz"]))):
        return "Self-test failed: linker misparsed a valid xao-xme-meta header"
    elif (not (xal_parse_xme_meta("(def main () 1)\n") is None)):
        return "Self-test failed: linker accepted an .xme payload missing xao-xme-meta"
    elif (not (xal_parse_xme_meta(";; xao-xme-meta: ((123) ())\n(def main () 1)\n") is None)):
        return "Self-test failed: linker accepted a malformed xao-xme-meta header"
    elif (xal_xif_trait_collide_check_with(imap_nohij, None, 2, paths, {}, map_put({}, "pt-x", 1)) is None):
        return "Self-test failed: linker accepted a trait method named like an unqualified import"
    elif (not al_equal(xal_src_unqual_import_names("(IMPORT mb)\n(import mc :as c)\n(import md :only (qux))\n", map_put(map_put({}, "mb", ["bar"]), "mc", ["baz"])), ["qux", "bar"])):
        return "Self-test failed: linker miscollected unqualified import names from source"
    elif (not (al_num_eq(xal_list_len(al_at(rec, 2)), 1) and
        al_equal(al_at(head(al_at(rec, 2)), 0), "max-of") and
        al_equal(al_at(head(al_at(rec, 2)), 2), stub_con))):
        return "Self-test failed: XIF1 did not round-trip the T9C trait-constrained generic stub"
    elif (not al_num_eq(al_map_get_or(df_t9c, "max-of", -1), 2)):
        return "Self-test failed: XSG8 sig scan miscounted a trait-constrained generic def"
    elif ("cmp" in df_t9c):
        return "Self-test failed: XSG8 sig scan exported an impl method clause as a top-level definition"
    elif (xal_xif_dup_check(0, 2, imap_dup, paths, {}) is None):
        return "Self-test failed: linker accepted the same (trait, type) impl from two units"
    elif (not (xal_xif_dup_check(0, 2, imap_ok, paths, {}) is None)):
        return "Self-test failed: linker rejected one trait implemented for two different types"
    else:
        k1, m1 = xal_iface_header_key(src_t9c, "c1")
        k2, m2 = xal_iface_header_key(src_t9c2, "c2")
        if (not al_truthy(m1)):
            return "Self-test failed: xal-iface-header-key treated a (trait ...) unit as interface-free"
        elif ((not al_truthy(m2)) or al_equal(k1, k2)):
            return "Self-test failed: xal-iface-header-key missed a trait method signature change"
        else:
            return None

# Self-test of per-unit XIF selection: a sibling stub naming alias `u` pulls the third unit that defines it (U7),
# pruned local function tokens pull sibling type metas without pulling sibling sigs (B-R04), phase-2 gating skips
# primitive/local structs while catching alias, 1-field, generic, and data fields (B-R05), and stdlib overrides work (U4).
def xal_run_self_test_xif_closure():
    imap = map_put(map_put(map_put({}, 0, [["u"], ["(__xa_type_meta \"u\" 0 nil (!vec i64))"], None]), 1, [None, None, [["mut-u", 2, "(def mut-u ((v u) (x i64)) -> u nil)"]]]), 2, [None, None, None])
    ictx = xal_xif_context(imap, 3, map_put({}, "vec-get-or", True))
    cbin = bytes_concat([bytes_u32(5), "mut-u", bytes_u32(10), "vec-get-or", bytes_u32(10), "map-get-or"])
    txt = xal_xif_text_for(2, cbin, "", "", ictx)
    none = xal_xif_text_for(2, bytes_concat([bytes_u32(10), "map-get-or"]), "", "", ictx)
    pbin = bytes_concat([bytes_u32(1), "u", bytes_u32(5), "mut-u", bytes_u32(10), "vec-get-or"])
    ptxt = xal_xif_text_for(2, "", pbin, "", ictx)
    r_prim = [["loc"], ["(__xa_struct_meta \"loc\" 2 (2 2) 0 (i64 i64) nil)"], None]
    r_self = [["loc"], ["(__xa_struct_meta \"loc\" 2 (\"struct:loc\" 2) 0 (loc i64) nil)"], None]
    r_alias = [["pt"], ["(__xa_struct_meta \"pt\" 2 (\"struct:u\" \"struct:u\") 0 (u u) nil)"], None]
    r_1f = [
        ["wrap"],
        ["(__xa_struct_meta \"wrap\" 2 (0 0) 0 (0 0) nil)"],
        [["make-wrap", 2, "(def make-wrap (x u) -> wrap nil)"]]
    ]
    r_gen = [["box"], ["(__xa_struct_meta \"box\" 2 (0 \"struct:u\") 1 (a u) (\"a\"))"], None]
    r_data = [
        ["opt"],
        ["(__xa_data_meta \"opt\" 1000 ((\"some\" 1000 (x) (\"struct:u\"))) 0 nil ((\"some\" u)))"],
        None
    ]
    r_tparam = [["box"], ["(__xa_struct_meta \"box\" 1 (0) 1 (u) (\"u\"))"], None]
    if (string_find(txt, "(xif-meta (__xa_type_meta \"u\" 0 nil (!vec i64)))", 0) < 0):
        return "Self-test failed: XIF closure did not pull the transitive alias meta"
    elif (string_find(txt, "(xif-sig \"mut-u\" 2 ", 0) < 0):
        return "Self-test failed: XIF closure dropped the referenced sibling signature"
    elif ((string_find(txt, "(xif-ustd \"vec-get-or\")", 0) < 0) or
        (string_find(txt, "map-get-or", 0) >= 0)):
        return "Self-test failed: XIF stdlib-override items wrong"
    elif (not al_equal(none, "")):
        return "Self-test failed: XIF text for a plain builtin reference is not empty"
    elif ((string_find(ptxt, "(xif-meta (__xa_type_meta \"u\" 0 nil (!vec i64)))", 0) < 0) or
        (string_find(ptxt, "(xif-sig ", 0) >= 0) or
        (string_find(ptxt, "(xif-ustd ", 0) >= 0)):
        return "Self-test failed: B-R04 pruned-ref meta scan leaked sig/ustd or missed sibling meta"
    elif (al_truthy(xal_xif_sd_needs_refine_p(2, r_prim, ictx)) or
        al_truthy(xal_xif_sd_needs_refine_p(2, r_self, ictx)) or
        al_truthy(xal_xif_sd_needs_refine_p(2, r_tparam, ictx))):
        return "Self-test failed: B-R05 refine gate false positive on primitive/self/tparam struct"
    elif (not (al_truthy(xal_xif_sd_needs_refine_p(2, r_alias, ictx)) and
        al_truthy(xal_xif_sd_needs_refine_p(2, r_1f, ictx)) and
        al_truthy(xal_xif_sd_needs_refine_p(2, r_gen, ictx)) and
        al_truthy(xal_xif_sd_needs_refine_p(2, r_data, ictx)))):
        return "Self-test failed: B-R05 refine gate missed alias/1-field/generic/data sibling trigger"
    else:
        return None

# Self-test suite verifying cross-unit !unique contract enforcement, closure-escape rejection, and defmacro prescan edge cases.
# !caps: (!fs !exec !actors !try)
def xal_st_uniq_link_checks():
    u1_xao1 = bytes_concat(
        [
            "XAO1 o_u1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\n",
            "TEXT_DEF xfn:mut$u 0\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \n",
            "UNIQ_EXPORT mut 1\nEND\n"
        ]
    )
    u2_miss_xao1 = bytes_concat(
        [
            "XAO1 o_u2_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nEND\n"
        ]
    )
    u2_badm_xao1 = bytes_concat(
        [
            "XAO1 o_u2b_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut 2\nEND\n"
        ]
    )
    u2_clo_xao1 = bytes_concat(
        [
            "XAO1 o_u2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 3 xclo:mut\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nEND\n"
        ]
    )
    u2_ok_xao1 = bytes_concat(
        [
            "XAO1 o_u2ok_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut 1\nEND\n"
        ]
    )
    o1, e1 = xal_parse_xao1(u1_xao1)
    o2m, e2m = xal_parse_xao1(u2_miss_xao1)
    o2b, e2b = xal_parse_xao1(u2_badm_xao1)
    o2c, e2c = xal_parse_xao1(u2_clo_xao1)
    o2k, e2k = xal_parse_xao1(u2_ok_xao1)
    if (al_truthy(e1) or al_truthy(e2m) or al_truthy(e2b) or al_truthy(e2c) or al_truthy(e2k)):
        return "Self-test failed: XAO1 parse error in !unique test"
    else:
        q1, d1 = xal_decode_xao2(xal_encode_xao2(o1))
        q2m, d2m = xal_decode_xao2(xal_encode_xao2(o2m))
        q2b, d2b = xal_decode_xao2(xal_encode_xao2(o2b))
        q2c, d2c = xal_decode_xao2(xal_encode_xao2(o2c))
        q2k, d2k = xal_decode_xao2(xal_encode_xao2(o2k))
        if (al_truthy(d1) or al_truthy(d2m) or al_truthy(d2b) or al_truthy(d2c) or al_truthy(d2k)):
            return "Self-test failed: XAO7 round-trip error in !unique test"
        else:
            s1 = xal_serialize_xao1(q1)
            if (string_find(s1, "UNIQ_EXPORT mut 1\n", 0) < 0):
                return "Self-test failed: UNIQ_EXPORT missing from XAO1 serialization"
            else:
                _st1, err_m = xal_link_xao_objects([q1, q2m], "/dev/null", 0, 1)
                _st2, err_b = xal_link_xao_objects([q1, q2b], "/dev/null", 0, 1)
                _st3, err_c = xal_link_xao_objects([q1, q2c], "/dev/null", 0, 1)
                err_ok = xal_verify_uniq_links(xal_idx_list([q1, q2k], 0, None))
                if (not al_equal(err_m, "Link error: cross-unit !unique contract mismatch for mut")):
                    return ("Self-test failed: missing UNIQ_CHECKED not caught: " + (err_m if al_truthy(err_m) else "nil"))
                elif (not al_equal(err_b, "Link error: cross-unit !unique contract mismatch for mut")):
                    return ("Self-test failed: mismatched UNIQ_CHECKED not caught: " + (err_b if al_truthy(err_b) else "nil"))
                elif (not al_equal(err_c, "Link error: !unique function mut cannot escape as closure across .xao2")):
                    return ("Self-test failed: cross-unit closure escape not caught: " + (err_c if al_truthy(err_c) else "nil"))
                elif al_truthy(err_ok):
                    return ("Self-test failed: valid UNIQ_CHECKED rejected: " + err_ok)
                else:
                    s_uq = xal_scan_sigs("(defun f ((v (!unique vec)) (w !map)) v)")
                    u_map = al_at(s_uq, 8)
                    s_mr = xal_scan_summary("(module M (def helper () 2))\n(def main () (helper))\n", 52, 1, "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")
                    cbin = al_at(s_mr, 5)
                    if (not al_num_eq(u_map.get("f"), 3)):
                        return ("Self-test failed: (!unique vec) + !map umask expected 3, got " + str(u_map.get("f")))
                    elif (string_find(cbin, (bytes_u32(6) + "helper"), 0) < 0):
                        return "Self-test failed: mod-raw hid top-level external helper"
                    elif (not al_truthy(xal_may_have_defmacro_p("(defmacro foo (x) x)"))):
                        return "Self-test failed: defmacro detector missed (defmacro ...)"
                    elif (not al_truthy(xal_may_have_defmacro_p("(DEFMACRO foo (x) x)"))):
                        return "Self-test failed: defmacro detector missed uppercase DEFMACRO"
                    elif al_truthy(xal_may_have_defmacro_p("; defmacro in comment\n\"defmacro in string\"\n(def my-defmacro-fn (x) x)")):
                        return "Self-test failed: defmacro detector false positive"
                    elif (not al_truthy(xal_may_have_defmacro_p("(|defmacro| foo (x) x)"))):
                        return "Self-test failed: defmacro detector missed |defmacro|"
                    elif (not al_truthy(xal_may_have_defmacro_p("(|de\\fmacro| foo (x) x)"))):
                        return "Self-test failed: defmacro detector missed |de\\fmacro|"
                    elif (not al_truthy(xal_may_have_defmacro_p("|a\"b|(defmacro foo (x) x)"))):
                        return "Self-test failed: defmacro detector broke on quote inside |...|"
                    elif (not al_truthy(xal_may_have_defmacro_p("|a;b|(defmacro foo (x) x)"))):
                        return "Self-test failed: defmacro detector broke on semicolon inside |...|"
                    elif al_truthy(xal_may_have_defmacro_p("(def |f| () 1e999)\n(def |a\\|defmacro| () 1)")):
                        return "Self-test failed: defmacro detector false positive on |...|"
                    else:
                        return xal_st_dollar_u_checks()

# Verify functions literally named '*$u' cannot bypass cross-unit !unique or capability verification.
# !caps: (!fs !exec !actors !try)
def xal_st_dollar_u_checks():
    qu1, eu1 = xal_st_cap_roundtrip("XAO1 o_du1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:mut$u 0\nTEXT_DEF xfn:mut$u$u 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUNIQ_EXPORT mut$u 1\nEND\n")
    qu2m, eu2m = xal_st_cap_roundtrip("XAO1 o_du2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n")
    qu2u, eu2u = xal_st_cap_roundtrip("XAO1 o_du2u_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n")
    qu2c, eu2c = xal_st_cap_roundtrip("XAO1 o_du2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n")
    qu2k, eu2k = xal_st_cap_roundtrip("XAO1 o_du2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut$u 1\nEND\n")
    qc1, ec1 = xal_st_cap_roundtrip("XAO1 o_dc1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:evil$u 0\nTEXT_DEF xfn:evil$u$u 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT evil$u 17\nEND\n")
    qc2m, ec2m = xal_st_cap_roundtrip("XAO1 o_dc2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n")
    qc2u, ec2u = xal_st_cap_roundtrip("XAO1 o_dc2u_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n")
    qc2c, ec2c = xal_st_cap_roundtrip("XAO1 o_dc2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED evil$u$u 17\nEND\n")
    qc2k, ec2k = xal_st_cap_roundtrip("XAO1 o_dc2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED evil$u 17\nEND\n")
    if (al_truthy(eu1) or
        al_truthy(eu2m) or
        al_truthy(eu2u) or
        al_truthy(eu2c) or
        al_truthy(eu2k) or
        al_truthy(ec1) or
        al_truthy(ec2m) or
        al_truthy(ec2u) or
        al_truthy(ec2c) or
        al_truthy(ec2k)):
        return "Self-test failed: XAO round-trip error in $u-suffix security test"
    else:
        um = xal_verify_uniq_links(xal_idx_list([qu1, qu2m], 0, None))
        uu = xal_verify_uniq_links(xal_idx_list([qu1, qu2u], 0, None))
        uc = xal_verify_uniq_links(xal_idx_list([qu1, qu2c], 0, None))
        uk = xal_verify_uniq_links(xal_idx_list([qu1, qu2k], 0, None))
        cm = xal_verify_cap_links(xal_idx_list([qc1, qc2m], 0, None))
        cu = xal_verify_cap_links(xal_idx_list([qc1, qc2u], 0, None))
        cc = xal_verify_cap_links(xal_idx_list([qc1, qc2c], 0, None))
        ck = xal_verify_cap_links(xal_idx_list([qc1, qc2k], 0, None))
        if (not al_equal(um, "Link error: cross-unit !unique contract mismatch for mut$u")):
            return ("Self-test failed: *$u checked uniq bypass not caught: " + (um if al_truthy(um) else "nil"))
        elif (not al_equal(uu, "Link error: cross-unit !unique contract mismatch for mut$u")):
            return ("Self-test failed: *$u unchecked uniq bypass not caught: " + (uu if al_truthy(uu) else "nil"))
        elif (not al_equal(uc, "Link error: !unique function mut$u cannot escape as closure across .xao2")):
            return ("Self-test failed: *$u closure uniq bypass not caught: " + (uc if al_truthy(uc) else "nil"))
        elif al_truthy(uk):
            return ("Self-test failed: valid *$u UNIQ_CHECKED rejected: " + uk)
        elif (not al_equal(cm, "Link error: cross-unit capability mismatch for evil$u")):
            return ("Self-test failed: *$u checked cap bypass not caught: " + (cm if al_truthy(cm) else "nil"))
        elif (not al_equal(cu, "Link error: cross-unit capability mismatch for evil$u")):
            return ("Self-test failed: *$u unchecked cap bypass not caught: " + (cu if al_truthy(cu) else "nil"))
        elif (not al_equal(cc, "Link error: effectful function evil$u cannot escape as closure across .xao2 without !dyn")):
            return ("Self-test failed: *$u closure cap bypass not caught: " + (cc if al_truthy(cc) else "nil"))
        elif al_truthy(ck):
            return ("Self-test failed: valid *$u CAP_CHECKED rejected: " + ck)
        else:
            return None

# Self-test helper round-tripping an XAO1 snippet through XAO1 parse, XAO7 encode, and XAO7 decode.
def xal_st_cap_roundtrip(raw: str):
    o, pe = xal_parse_xao1(raw)
    if al_truthy(pe):
        return (None, pe)
    else:
        q, de = xal_decode_xao2(xal_encode_xao2(o))
        return (q, de)

# Self-test suite verifying cross-unit CAP_EXPORT/CAP_CHECKED, EFF_ESCAPE, PURE_IND_CALL, and !dyn link rules.
# !caps: (!fs !exec !actors !try)
def xal_st_cap_link_checks():
    c1_xao1 = "XAO1 o_c1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:log1 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT log1 1\nEND\n"
    c2m_xao1 = "XAO1 o_c2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"
    c2b_xao1 = "XAO1 o_c2b_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 2\nEND\n"
    c2c_xao1 = "XAO1 o_c2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 1\nEND\n"
    c2cn_xao1 = "XAO1 o_c2cn_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"
    c2c2_xao1 = "XAO1 o_c2c2_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED log1 2\nEND\n"
    c2k_xao1 = "XAO1 o_c2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 1\nEND\n"
    c2ck_xao1 = "XAO1 o_c2ck_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED log1 1\nEND\n"
    cself_xao1 = "XAO1 o_cs_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF xfn:log1 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT log1 1\nEFF_ESCAPE 1\nEND\n"
    cpic_xao1 = "XAO1 o_cpic_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nPURE_IND_CALL 1\nEND\n"
    cdyn1_xao1 = "XAO1 o_cd1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:dyn_fn 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT dyn_fn 256\nEND\n"
    cdyn2b_xao1 = "XAO1 o_cd2b_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"
    cdyn2t_xao1 = "XAO1 o_cd2t_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED dyn_fn 256\nEND\n"
    cdyn_sb_xao1 = "XAO1 o_cdsb_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF xfn:dyn_fn 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT dyn_fn 256\nEND\n"
    cdyn_u1_xao1 = "XAO1 o_cdu1_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:apply-dyn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED apply-dyn 256\nEND\n"
    cdyn_u2_xao1 = "XAO1 o_cdu2_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:apply-dyn 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT apply-dyn 256\nEND\n"
    q1, e1 = xal_st_cap_roundtrip(c1_xao1)
    q2m, e2m = xal_st_cap_roundtrip(c2m_xao1)
    q2b, e2b = xal_st_cap_roundtrip(c2b_xao1)
    q2c, e2c = xal_st_cap_roundtrip(c2c_xao1)
    q2cn, e2cn = xal_st_cap_roundtrip(c2cn_xao1)
    q2c2, e2c2 = xal_st_cap_roundtrip(c2c2_xao1)
    q2k, e2k = xal_st_cap_roundtrip(c2k_xao1)
    q2ck, e2ck = xal_st_cap_roundtrip(c2ck_xao1)
    qself, eself = xal_st_cap_roundtrip(cself_xao1)
    qpic, epic = xal_st_cap_roundtrip(cpic_xao1)
    qd1, ed1 = xal_st_cap_roundtrip(cdyn1_xao1)
    qd2b, ed2b = xal_st_cap_roundtrip(cdyn2b_xao1)
    qd2t, ed2t = xal_st_cap_roundtrip(cdyn2t_xao1)
    qdsb, edsb = xal_st_cap_roundtrip(cdyn_sb_xao1)
    qu1, eu1 = xal_st_cap_roundtrip(cdyn_u1_xao1)
    qu2, eu2 = xal_st_cap_roundtrip(cdyn_u2_xao1)
    if (al_truthy(e1) or
        al_truthy(e2m) or
        al_truthy(e2b) or
        al_truthy(e2c) or
        al_truthy(e2cn) or
        al_truthy(e2c2) or
        al_truthy(e2k) or
        al_truthy(e2ck) or
        al_truthy(eself) or
        al_truthy(epic) or
        al_truthy(ed1) or
        al_truthy(ed2b) or
        al_truthy(ed2t) or
        al_truthy(edsb) or
        al_truthy(eu1) or
        al_truthy(eu2)):
        return "Self-test failed: XAO1/XAO7 round-trip error in cap test"
    else:
        return xal_st_cap_link_verdicts(q1, q2m, q2b, q2c, q2cn, q2c2, q2k, q2ck, qself, qpic, qd1, qd2b, qd2t, qdsb, qu1, qu2)

# Link-rule verdicts for the cap self-test objects: cross-unit references need the exact CAP_CHECKED mask, a closure
# with neither CAP_CHECKED nor EFF_ESCAPE is an unaccounted escape, and same-unit closures are the compiler's call.
# !caps: (!fs !exec !actors !try)
def xal_st_cap_link_verdicts(q1, q2m, q2b, q2c, q2cn, q2c2, q2k, q2ck, qself, qpic, qd1, qd2b, qd2t, qdsb, qu1, qu2):
    s1 = xal_serialize_xao1(q1)
    s2ck = xal_serialize_xao1(q2ck)
    spic = xal_serialize_xao1(qpic)
    if ((string_find(s1, "CAP_EXPORT log1 1\n", 0) < 0) or
        (string_find(s2ck, "CAP_CHECKED log1 1\n", 0) < 0) or
        (string_find(s2ck, "EFF_ESCAPE 1\n", 0) < 0) or
        (string_find(spic, "PURE_IND_CALL 1\n", 0) < 0)):
        return "Self-test failed: cap directive missing from XAO1 serialization"
    else:
        _l1, err_m = xal_link_xao_objects([q1, q2m], "/dev/null", 0, 1)
        _l2, err_b = xal_link_xao_objects([q1, q2b], "/dev/null", 0, 1)
        _l3, err_c = xal_link_xao_objects([q1, q2cn], "/dev/null", 0, 1)
        _l4, err_c2 = xal_link_xao_objects([q1, q2c2], "/dev/null", 0, 1)
        _l5, err_pic = xal_link_xao_objects([q2ck, qpic], "/dev/null", 0, 1)
        _l6, err_dyn_esc = xal_link_xao_objects([qd1, qd2b], "/dev/null", 0, 1)
        err_ok = xal_verify_cap_links(xal_idx_list([q1, q2k], 0, None))
        err_cok = xal_verify_cap_links(xal_idx_list([q1, q2ck], 0, None))
        err_tok = xal_verify_cap_links(xal_idx_list([q1, q2c], 0, None))
        err_sok = xal_verify_cap_links(xal_idx_list([qself], 0, None))
        err_dyn_tok = xal_verify_cap_links(xal_idx_list([qd1, qd2t], 0, None))
        err_dyn_self = xal_verify_cap_links(xal_idx_list([qdsb], 0, None))
        err_dyn_ok = xal_verify_cap_links(xal_idx_list([qu1, qu2], 0, None))
        if (not al_equal(err_m, "Link error: cross-unit capability mismatch for log1")):
            return ("Self-test failed: missing CAP_CHECKED not caught: " + (err_m if al_truthy(err_m) else "nil"))
        elif (not al_equal(err_b, "Link error: cross-unit capability mismatch for log1")):
            return ("Self-test failed: mismatched CAP_CHECKED not caught: " + (err_b if al_truthy(err_b) else "nil"))
        elif (not al_equal(err_c, "Link error: effectful function log1 cannot escape as closure across .xao2 without !dyn")):
            return ("Self-test failed: unaccounted cap closure escape not caught: " + (err_c if al_truthy(err_c) else "nil"))
        elif (not al_equal(err_c2, "Link error: cross-unit capability mismatch for log1")):
            return ("Self-test failed: cap closure escape CAP_CHECKED mismatch not caught: " + (err_c2 if al_truthy(err_c2) else "nil"))
        elif (not al_equal(err_pic, "Link error: cannot link pure dynamic closure call with escaping effectful closure")):
            return ("Self-test failed: EFF_ESCAPE + PURE_IND_CALL not caught: " + (err_pic if al_truthy(err_pic) else "nil"))
        elif (not (al_truthy(err_dyn_esc) and (string_find(err_dyn_esc, "Link error", 0) >= 0))):
            return ("Self-test failed: unaccounted !dyn closure escape not caught: " + (err_dyn_esc if al_truthy(err_dyn_esc) else "nil"))
        elif al_truthy(err_ok):
            return ("Self-test failed: valid CAP_CHECKED rejected: " + err_ok)
        elif al_truthy(err_cok):
            return ("Self-test failed: valid !dyn CAP_CHECKED closure rejected: " + err_cok)
        elif al_truthy(err_tok):
            return ("Self-test failed: valid typed-effect/spawn closure (exact CAP_CHECKED, no EFF_ESCAPE) rejected: " + err_tok)
        elif al_truthy(err_sok):
            return ("Self-test failed: valid same-unit !dyn closure rejected: " + err_sok)
        elif al_truthy(err_dyn_tok):
            return ("Self-test failed: valid typed-effect !dyn(256) closure rejected: " + err_dyn_tok)
        elif al_truthy(err_dyn_self):
            return ("Self-test failed: same-unit closure without EFF_ESCAPE rejected: " + err_dyn_self)
        elif al_truthy(err_dyn_ok):
            return ("Self-test failed: valid EFF_ESCAPE + CAP_EXPORT !dyn(256) rejected: " + err_dyn_ok)
        else:
            return None

# Create a mode-0700 private temporary directory for linker self-tests.
# !caps: !exec
def xal_mktemp_dir(pfx: str):
    ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && chmod 700 \"$d\" && printf %s \"$d\"",
            "_",
            pfx
        ],
        ""
    )
    rc = head(ex)
    out = head(tail(ex))
    if (al_num_eq(rc, 0) and (al_len(out) > 0)):
        n = al_len(out)
        clean = (al_sub(out, 0, al_wrap((n - 1))) if al_num_eq(al_at(out, al_wrap((n - 1))), 10) else out)
        return (clean, None)
    else:
        return (None, "Failed to create private temporary directory")

# Recursively remove a temporary directory created during builds or self-tests.
# !caps: !exec
def xal_rm_temp_dir(dir):
    if (al_truthy(dir) and (al_len(dir) > 0)):
        _ = sys_exec(["/bin/rm", "-rf", "--", dir], "")
        return None
    else:
        return None

# Reader parity: the dependency/signature scanner tokenizes |...|, strings and comments exactly like the compiler's reader.
# Expected defuns come from builtin parse-lisp; the scanner must report the same (name . arity) set, keep scanning code
# that follows tokens such as '|;| '|"| '|)|, and never leak comment/string/bar-token text into the symbol references.
# Extract the expected public (name . arity) map from builtin parse-lisp output for reader-parity testing.
def xal_rc_expected_defs(forms: list[Any], acc: XalIntMap) -> XalIntMap:
    if (forms is None):
        return acc
    elif (pairp(head(forms)) and
        symbolp(head(head(forms))) and
        al_equal(str(head(head(forms))), "def") and
        pairp(tail(head(forms))) and
        pairp(tail(tail(head(forms))))):
        hdr = head(tail(head(forms)))
        nm = (hdr if symbolp(hdr) else (head(hdr) if (pairp(hdr) and symbolp(head(hdr))) else None))
        if al_truthy(nm):
            return xal_rc_expected_defs(tail(forms), map_put(acc, str(nm), al_len(head(tail(tail(head(forms)))))))
        else:
            return xal_rc_expected_defs(tail(forms), acc)
    else:
        return xal_rc_expected_defs(tail(forms), acc)

# Check that two defun arity maps agree on every key in ks.
def xal_rc_map_same(a: XalIntMap, b: XalIntMap, ks: XalStrList) -> bool:
    if (ks is None):
        return True
    elif (not ((head(ks) in b) and al_num_eq(al_map_get_or(a, head(ks), -1), al_map_get_or(b, head(ks), -2)))):
        return None
    else:
        return xal_rc_map_same(a, b, tail(ks))

# Assert that xal-scan-sigs extracts the exact same public defun arities as builtin parse-lisp on a sample.
def xal_rc_check_text(label: str, txt: str):
    r = try_parse_lisp(txt)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return (label + ": compiler reader rejects the sample: " + al_at(r, 1))
    else:
        want = xal_rc_expected_defs(al_at(r, 1), {})
        sig = xal_scan_sigs(txt)
        got = al_at(sig, 0)
        if (al_num_eq(al_len(want), al_len(got)) and al_truthy(xal_rc_map_same(want, got, map_keys(want)))):
            return None
        else:
            return (label + ": scanner defuns " + format_sexp(map_keys(got)) + " differ from the compiler reader's " + format_sexp(map_keys(want)))

# Locate tests/reader_corpus.aln relative to the current directory or parent directory.
# !caps: !fs-ro
def xal_rc_corpus_path():
    if (not (sys_stat("tests/reader_corpus.aln") is None)):
        return "tests/reader_corpus.aln"
    elif (not (sys_stat("../tests/reader_corpus.aln") is None)):
        return "../tests/reader_corpus.aln"
    else:
        return None

# Self-test checking signature-scanner parity with the compiler's reader on |...| escapes, strings, comments, and reader_corpus.aln.
# !caps: (!fs-ro !try)
def xal_st_reader_parity():
    s1 = bytes_concat(
        [
            "(def f1 (x) (+ x 1) '|;| (+ x 1000))\n",
            "(def |g h| (a b) '|\"| (zz a))\n",
            "(def f3 () '|)| (def-not 1))\n",
            "(def f4 (q) (ref-after |a b| |;| q))\n",
            "(def f5 () \"(def in-str (a) a) |\" ; (def in-comment () 1) |\n",
            "  (def |f 6| () 1))\n"
        ]
    )
    e1 = xal_rc_check_text("sample", s1)
    sig1 = xal_scan_sigs(s1)
    refs1 = al_at(sig1, 3)
    e2 = ("sample: code after |;| |\"| |)| tokens was not scanned as code" if (not (("zz" in refs1) and ("def-not" in refs1) and ("ref-after" in refs1) and ("g h" in refs1))) else ("sample: string/comment/bar-token text leaked into references" if (("in-str" in refs1) or ("in-comment" in refs1) or ("|g h|" in refs1)) else None))
    cp = xal_rc_corpus_path()
    e3 = (None if (cp is None) else xal_rc_check_text("corpus", read_file(cp)))
    sb_src = "#!/usr/bin/env alien-run ; (def in-shebang () 0) \"\n(def sb-f (x) (+ x 1))\n"
    e4 = xal_rc_check_text("shebang", sb_src)
    sb_refs = al_at(xal_scan_sigs(sb_src), 3)
    e5 = (
        "shebang: shebang line text leaked into references"
        if (("in-shebang" in sb_refs) or ("alien-run" in sb_refs))
        else None
    )
    vec_src = "'#(def fake1 (x) x)\n#(def fake2 (x) x)\n(def real-v (x) (fake1 x))\n"
    e6 = xal_rc_check_text("vec-lit-top", vec_src)
    vt_sym = ("a" + bytes_byte(11) + "b")
    vt_src = ("(def " + vt_sym + " ((x i64)) -> i64 (+ x 1))\n")
    e7 = xal_rc_check_text("vt-sym", vt_src)
    gen_src = "(def (gfn a) ((x a) (v (!vec a))) -> (!vec a) !io (print x) v)\n(def- (gpriv a) ((x a)) -> a x)\n"
    e8 = xal_rc_check_text("generic-def", gen_src)
    gsig = xal_scan_sigs(gen_src)
    e9 = ("generic-def: (!vec a) uniqueness mask missing" if (not al_num_eq(al_map_get_or(al_at(gsig, 8), "gfn", 0), 2)) else ("generic-def: !io capability mask missing" if (not al_num_eq(al_map_get_or(al_at(gsig, 9), "gfn", 0), 1)) else ("generic-def: xal-dup-defs-for-src missed generic headers" if (not al_equal(xal_dup_defs_for_src(gen_src), [cons("gfn", True), cons("gpriv", None)])) else None)))
    if (not (e1 is None)):
        return e1
    elif (not (e2 is None)):
        return e2
    elif (not (e3 is None)):
        return e3
    elif (not (e4 is None)):
        return e4
    elif (not (e5 is None)):
        return e5
    elif (not (e6 is None)):
        return e6
    elif (not (e7 is None)):
        return e7
    elif (not (e8 is None)):
        return e8
    elif (not (e9 is None)):
        return e9
    else:
        return None

# Execute the full XAO1/XAO7/ELF64 linker self-test, linking and running a synthetic x86-64 binary expecting exit code 42.
# !caps: (!fs !exec !actors !try)
def xal_run_self_test():
    sig_err = xal_run_self_test_sigs()
    if al_truthy(sig_err):
        return (None, sig_err)
    else:
        uq_err = xal_st_uniq_link_checks()
        if al_truthy(uq_err):
            return (None, uq_err)
        else:
            cap_err = xal_st_cap_link_checks()
            if al_truthy(cap_err):
                return (None, cap_err)
            else:
                rt_text = xal_bytes_of([232, 0, 0, 0, 0, 232, 0, 0, 0, 0, 72, 137, 199, 184, 60, 0, 0, 0, 15, 5])
                rt_cdata = bytes_concat([bytes_u64(10), bytes_u64(0)])
                mock_rt = xal_build_obj("_runtime", None, True, rt_text, [cons("_start", 0)], [cons(1, "xa_init_program"), cons(6, "obj2_get_exit_code")], "", None, "", None, rt_cdata, [cons("rt_magic", 0), cons("rt_ptr_to_obj2", 8)], [cons(8, "obj2_cval")], None)
                mock_obj2 = xal_self_test_build_obj2()
                wire_rt = xal_serialize_xao1(mock_rt)
                wire_obj2 = xal_serialize_xao1(mock_obj2)
                if (string_find(wire_rt, "MDATA_", 0) >= 0):
                    return (None, "Self-test failed: empty MDATA should be omitted in XAO1")
                elif ((string_find(wire_obj2, "MDATA_LEN 8\n", 0) < 0) or
                    (string_find(wire_obj2, "MDATA_DEF xm_mut_accum 0\n", 0) < 0)):
                    return (None, "Self-test failed: MDATA directives missing from XAO1")
                else:
                    p_rt, e1 = xal_parse_xao1(wire_rt)
                    if al_truthy(e1):
                        return (None, ("Self-test XAO1 parse rt: " + e1))
                    else:
                        p_obj2, e2 = xal_parse_xao1(wire_obj2)
                        if al_truthy(e2):
                            return (None, ("Self-test XAO1 parse obj2: " + e2))
                        elif ((not al_truthy(al_at(p_rt, 2))) or al_truthy(al_at(p_obj2, 2))):
                            return (None, "Self-test failed: runtime detection mismatch")
                        else:
                            q_rt, e3 = xal_decode_xao2(xal_encode_xao2(p_rt))
                            if al_truthy(e3):
                                return (None, ("Self-test XAO2 rt: " + e3))
                            else:
                                q_obj2, e4 = xal_decode_xao2(xal_encode_xao2(p_obj2))
                                if al_truthy(e4):
                                    return (None, ("Self-test XAO2 obj2: " + e4))
                                else:
                                    td, td_err = xal_mktemp_dir("xa_xao_selftest")
                                    if al_truthy(td_err):
                                        return (None, td_err)
                                    else:
                                        elf_path = xal_path_join(td, "selftest_elf")
                                        stats, lerr = xal_link_xao_objects([q_rt, q_obj2], elf_path, 180224, 2)
                                        if al_truthy(lerr):
                                            xal_rm_temp_dir(td)
                                            return (None, ("Self-test link: " + lerr))
                                        else:
                                            st = sys_stat(elf_path)
                                            is_exec = (al_bool((not al_num_eq((nth(2, st) & 64), 0))) if al_truthy(st) else None)
                                            exres = sys_exec([elf_path], "")
                                            rc = head(exres)
                                            xal_rm_temp_dir(td)
                                            if (not al_truthy(is_exec)):
                                                return (None, "Self-test failed: output ELF64 not executable")
                                            elif (not al_num_eq(rc, 42)):
                                                return (None, ("Self-test ELF64 exited with " + str(rc) + ", expected 42"))
                                            else:
                                                return (stats, None)

# Options vec (10 slots):
# 0:manifest 1:out-elf 2:compiler 3:cache-dir 4:workers 5:bss-size 6:json 7:self-test 8:target 9:tc-mode
# Construct the default 10-slot CLI options vector expected by xal-parse-cli.
# local
def xal_default_cli_opts() -> list[Any]:
    return ["", "", "", "", 4, 180224, None, None, "x86_64-linux", ""]

# Parse alien-link CLI flags into the 10-slot options vector, validating target, worker count (0..64), BSS size, and typecheck mode.
def xal_parse_cli(args: XalStrList, opts: list[Any]):
    if (al_len(opts) < 10):
        return (None, "Internal error: xal-parse-cli requires a 10-slot options vector")
    elif (args is None):
        return (opts, None)
    else:
        flag = head(args)
        rem = tail(args)
        if (al_equal(flag, "--help") or al_equal(flag, "-h")):
            return (sym("help"), None)
        elif al_equal(flag, "--self-test"):
            return xal_parse_cli(rem, map_put(opts, 7, True))
        elif al_equal(flag, "--json"):
            return xal_parse_cli(rem, map_put(opts, 6, True))
        elif al_equal(flag, "--strict-types"):
            if al_equal(al_at(opts, 9), "notc"):
                return (None, "CLI error: --strict-types cannot be combined with --no-typecheck")
            else:
                return xal_parse_cli(rem, map_put(opts, 9, "strict"))
        elif al_equal(flag, "--no-typecheck"):
            if al_equal(al_at(opts, 9), "strict"):
                return (None, "CLI error: --strict-types cannot be combined with --no-typecheck")
            else:
                return xal_parse_cli(rem, map_put(opts, 9, "notc"))
        elif al_equal(flag, "--manifest"):
            if (rem is None):
                return (None, "Missing value for --manifest")
            else:
                return xal_parse_cli(tail(rem), map_put(opts, 0, head(rem)))
        elif al_equal(flag, "--out-elf"):
            if (rem is None):
                return (None, "Missing value for --out-elf")
            else:
                return xal_parse_cli(tail(rem), map_put(opts, 1, head(rem)))
        elif al_equal(flag, "--compiler"):
            if (rem is None):
                return (None, "Missing value for --compiler")
            else:
                return xal_parse_cli(tail(rem), map_put(opts, 2, head(rem)))
        elif al_equal(flag, "--cache-dir"):
            if (rem is None):
                return (None, "Missing value for --cache-dir")
            else:
                return xal_parse_cli(tail(rem), map_put(opts, 3, head(rem)))
        elif al_equal(flag, "--target"):
            if (rem is None):
                return (None, "Missing value for --target")
            else:
                ntgt = xal_norm_target(head(rem))
                if al_truthy(ntgt):
                    return xal_parse_cli(tail(rem), map_put(opts, 8, ntgt))
                else:
                    return (None, ("Invalid --target (expected x86_64-linux or aarch64-linux): " + head(rem)))
        elif al_equal(flag, "--workers"):
            if (rem is None):
                return (None, "Missing value for --workers")
            else:
                w, ok = xal_parse_int_slice(head(rem), 0, al_len(head(rem)))
                if (al_truthy(ok) and (w >= 0) and (w <= 64)):
                    return xal_parse_cli(tail(rem), map_put(opts, 4, w))
                else:
                    return (None, ("Invalid --workers (must be 0..64): " + head(rem)))
        elif al_equal(flag, "--bss-size"):
            if (rem is None):
                return (None, "Missing value for --bss-size")
            else:
                b, ok = xal_parse_int_slice(head(rem), 0, al_len(head(rem)))
                if (al_truthy(ok) and (b >= 0) and (b <= 268435456)):
                    return xal_parse_cli(tail(rem), map_put(opts, 5, b))
                else:
                    return (None, ("Invalid --bss-size (must be 0..268435456): " + head(rem)))
        else:
            return (None, ("Unknown argument: " + flag))

# Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte for JSON escaping.
def xalj_hex_nibble(v: int) -> str:
    if (v < 10):
        return bytes_byte(al_wrap((48 + v)))
    else:
        return bytes_byte(al_wrap((87 + v)))

# Escape a special or invalid byte into its JSON string escape sequence.
def xalj_json_esc_char(cc: int) -> str:
    if al_num_eq(cc, 92):
        return "\\\\"
    elif al_num_eq(cc, 34):
        return "\\\""
    elif al_num_eq(cc, 10):
        return "\\n"
    elif al_num_eq(cc, 13):
        return "\\r"
    elif al_num_eq(cc, 9):
        return "\\t"
    else:
        return ("\\u00" + xalj_hex_nibble(((cc >> 4) & 15)) + xalj_hex_nibble((cc & 15)))

# Check whether byte i is in bounds and within the UTF-8 continuation range [lo, hi].
def xalj_cont_at_p(s: str, i: int, n: int, lo: int, hi: int) -> bool:
    return (al_bool((i < n)) and (al_bool((al_at(s, i) >= lo)) and al_bool((al_at(s, i) <= hi))))

# Length (2..4) of the strictly valid UTF-8 sequence starting at i whose lead
# byte is >= 128, or 0 when the bytes there are not valid UTF-8 (overlong,
# surrogate, > U+10FFFF, truncated, lone continuation).
def xalj_utf8_len(s: str, i: int, n: int) -> int:
    c = al_at(s, i)
    if ((c >= 194) and (c <= 223)):
        if al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 128, 191)):
            return 2
        else:
            return 0
    elif al_num_eq(c, 224):
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 160, 191)) and
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif al_num_eq(c, 237):
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 128, 159)) and
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif ((c >= 225) and (c <= 239)):
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 128, 191)) and
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif al_num_eq(c, 240):
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 144, 191)) and
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)) and
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    elif al_num_eq(c, 244):
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 128, 143)) and
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)) and
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    elif ((c >= 241) and (c <= 243)):
        if (al_truthy(xalj_cont_at_p(s, al_wrap((i + 1)), n, 128, 191)) and
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)) and
            al_truthy(xalj_cont_at_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    else:
        return 0

# Valid UTF-8 passes through unchanged; every byte of an invalid sequence
# becomes \u00XX; quote, backslash and controls are escaped.
def xalj_json_esc_loop(s: str, i: int, n: int, seg: int, acc: XalStrList) -> str:
    if (i >= n):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        return bytes_concat(reverse(acc2))
    else:
        cc = al_at(s, i)
        if (cc < 128):
            if (al_num_eq(cc, 34) or al_num_eq(cc, 92) or (cc < 32)):
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xalj_json_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xalj_json_esc_char(cc), acc2))
            else:
                return xalj_json_esc_loop(s, al_wrap((i + 1)), n, seg, acc)
        else:
            ul = xalj_utf8_len(s, i, n)
            if (ul > 0):
                return xalj_json_esc_loop(s, al_wrap((i + ul)), n, seg, acc)
            else:
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xalj_json_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xalj_json_esc_char(cc), acc2))

# Wrapper delegating JSON string escaping to the UTF-8-aware xalj-json-esc-loop.
def xal_json_esc_loop(s: str, i: int, n: int, acc: XalStrList) -> str:
    return xalj_json_esc_loop(s, i, n, i, acc)

# Format a string as a double-quoted JSON string literal.
def xal_json_str(s: str) -> str:
    return bytes_concat(["\"", xal_json_esc_loop(s, 0, al_len(s), None), "\""])

# Format a Lisp boolean as JSON 'true' or 'false'.
def xal_json_bool(b: bool) -> str:
    if al_truthy(b):
        return "true"
    else:
        return "false"

# Print pretty-printed JSON build statistics (cache hits/misses, stage timings, ELF sizes, and relocation counts).
# !caps: !io
def xal_print_build_json(st: list[Any]):
    return print(
        bytes_concat(
            [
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
                str(al_at(st, 4)),
                ",\n",
                "  \"user_objects\": ",
                str(al_at(st, 5)),
                ",\n",
                "  \"include_stdlib\": ",
                xal_json_bool(al_at(st, 6)),
                ",\n",
                "  \"hits\": ",
                str(al_at(st, 7)),
                ",\n",
                "  \"misses\": ",
                str(al_at(st, 8)),
                ",\n",
                "  \"user_hits\": ",
                str(al_at(st, 9)),
                ",\n",
                "  \"user_misses\": ",
                str(al_at(st, 10)),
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
                str(al_at(st, 18)),
                ",\n",
                "  \"code_bytes\": ",
                str(al_at(st, 19)),
                ",\n",
                "  \"data_bytes\": ",
                str(al_at(st, 20)),
                ",\n",
                "  \"symbols\": ",
                str(al_at(st, 21)),
                ",\n",
                "  \"exports\": ",
                str(al_at(st, 22)),
                ",\n",
                "  \"rel32\": ",
                str(al_at(st, 23)),
                ",\n",
                "  \"rel64\": ",
                str(al_at(st, 24)),
                "\n",
                "}"
            ]
        )
    )

# Print a concise single-line human-readable build summary with size, cache hits, and stage timings.
# !caps: !io
def xal_print_build_text(st: list[Any]):
    return print(
        bytes_concat(
            [
                "Built ",
                al_at(st, 0),
                " (",
                str(al_at(st, 18)),
                " B, ",
                str(al_at(st, 5)),
                " engines, cache ",
                str(al_at(st, 7)),
                "/",
                str(al_at(st, 4)),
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

# Self-test verifying XAO1 symbol escaping/unescaping (including empty \e and special bytes) across XAO7 round-trips.
def xal_st_name_escape():
    txt = ("XAO1 o_esc_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:a\\sb\\tc\\nd\\r\\\\e;\"|#:,é% 0\n" + "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nEXPORT a\\sb xclo:a\\sb @cdata+0 1\nEXPORT \\e xclo: @cdata+0 1\nEND\n")
    o1, e1 = xal_parse_xao1(txt)
    if al_truthy(e1):
        return ("name-escape parse: " + e1)
    else:
        defs = al_at(o1, 7)
        q1, d1 = xal_decode_xao2(xal_encode_xao2(o1))
        if al_truthy(d1):
            return ("name-escape XAO7 round trip: " + d1)
        else:
            s1 = xal_serialize_xao1(q1)
            if (string_find(s1, "TEXT_DEF xfn:a\\sb\\tc\\nd\\r\\\\e", 0) < 0):
                return "name-escape: serializer did not re-escape names"
            elif (string_find(s1, "EXPORT \\e xclo: ", 0) < 0):
                return "name-escape: empty name not re-escaped"
            else:
                o2, e2 = xal_parse_xao1(s1)
                if (al_truthy(e2) or (not al_equal(al_at(o2, 7), defs))):
                    return "name-escape: serialize/parse round trip differs"
                else:
                    _o3, e3 = xal_parse_xao1("XAO1 o_bad_\nTEXT_DEF xfn:a\\q 0\nEND\n")
                    if (e3 is None):
                        return "name-escape: malformed escape accepted"
                    else:
                        return None

# Cache identity self-tests: SHA-256 keys, key sensitivity, old-format caches ignored, stale temp reaping
# Check that a string is a 64-character lowercase hexadecimal SHA-256 digest.
def xal_st_hex_ok_p(h: str) -> bool:
    return (al_bool(al_num_eq(al_len(h), 64)) and al_equal(h, string_downcase(h)))

# Self-test verifying SHA-256 content keys, manifest key sensitivity, length-prefixed multi-hashing, scanner-version sig invalidation, and bumped cache filenames.
def xal_st_cache_checks_1():
    src_a = "(def f () 1)"
    ha = xal_hash16(src_a)
    fa = [[0, "m/a.aln", 12, 7, ha]]
    fb = [[0, "m/a.aln", 12, 7, xal_hash16("(def f () 2)")]]
    k1 = xal_manifest_key("ck", fa)
    k2 = xal_manifest_key("ck", fb)
    k3 = xal_manifest_key("ck2", fa)
    eh = xal_sig_entry_hash(ha)
    sum_cur = xal_scan_summary(src_a, 12, 7, ha)
    sum_stale = [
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
    ]
    b_stale = xal_enc_sig_entries(["m/a.aln"], map_put({}, "m/a.aln", sum_stale), [bytes_u32(1), "XSG8"])
    m_stale = xal_dec_sig_entries(b_stale, 8, al_len(b_stale), 1, {})
    b_cur = xal_enc_sig_entries(["m/a.aln"], map_put({}, "m/a.aln", sum_cur), [bytes_u32(1), "XSG8"])
    m_cur = xal_dec_sig_entries(b_cur, 8, al_len(b_cur), 1, {})
    p_stale = xal_prep_sources(["m/a.aln"], fa, m_stale, None, None, {}, None)
    p_cur = xal_prep_sources(["m/a.aln"], fa, m_cur, None, None, {}, None)
    if (not (al_equal(xal_hash16("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad") and
        al_equal(xal_sha256_hex(""), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855") and
        al_equal(xal_hash8("abc"), "ba7816bf"))):
        return "cache self-test: unexpected SHA-256 hex encoding"
    elif (not (al_truthy(xal_valid_plan_path_p("/cache/object.xao2", "/cache")) and
        al_truthy(xal_valid_plan_path_p("/cache/.object", "/cache/")) and
        al_truthy(xal_valid_plan_path_p("nested/object.xao2", ".")) and
        (not al_truthy(xal_valid_plan_path_p("/cache2/object.xao2", "/cache"))) and
        (not al_truthy(xal_valid_plan_path_p("/cache/nested/object.xao2", "/cache"))) and
        (not al_truthy(xal_valid_plan_path_p("/cache/..", "/cache/"))) and
        (not al_truthy(xal_valid_plan_path_p("/cache/", "/cache"))) and
        (not al_truthy(xal_valid_plan_path_p("/object.xao2", "."))) and
        (not al_truthy(xal_valid_plan_path_p("nested//object.xao2", "."))) and
        (not al_truthy(xal_valid_plan_path_p("nested/", "."))) and
        (not al_truthy(xal_valid_plan_path_p(("object" + bytes_byte(0)), "."))))):
        return "cache self-test: plan path validation mismatch"
    elif (not al_truthy(xal_st_hex_ok_p(k1))):
        return "cache self-test: manifest key is not a 256-bit hex digest"
    elif al_equal(k1, k2):
        return "cache self-test: manifest key unchanged after a one-byte source change"
    elif al_equal(k1, k3):
        return "cache self-test: manifest key ignores the compiler key"
    elif al_equal(xal_hash16("(def f () 1)"), xal_hash16("(def f () 2)")):
        return "cache self-test: source hash ignores a one-byte change"
    elif al_equal(xal_hash16_multi(["ab", "c"]), xal_hash16_multi(["a", "bc"])):
        return "cache self-test: multi-key encoding is ambiguous"
    elif ((not al_truthy(xal_st_hex_ok_p(eh))) or al_equal(eh, ha)):
        return "cache self-test: sig entry hash did not mix scanner version"
    elif ((not al_num_eq(al_len(al_at(p_stale, 2)), 0)) or
        (not al_num_eq(xal_list_len(al_at(p_stale, 3)), 1))):
        return "cache self-test: stale pre-versioning XSG8 entry was not invalidated"
    elif ((not al_num_eq(al_len(al_at(p_cur, 2)), 1)) or (not (al_at(p_cur, 3) is None))):
        return "cache self-test: current-version XSG8 entry did not hit"
    elif al_equal(xal_plan_file_name(), "_plan_v1.bin"):
        return "cache self-test: plan cache format not bumped"
    elif al_equal(xal_sig_file_name(), "_sigs_v5.bin"):
        return "cache self-test: sig cache format not bumped"
    else:
        return None

# Self-test verifying private cache dir validation, stale .tmp_ reaping, legacy-format cleanup, and preservation of user files.
# !caps: (!fs !exec !try)
def xal_st_cache_dir_checks(td: str):
    old_t = xal_path_join(td, ".tmp_mall_123.aln")
    new_t = xal_path_join(td, ".tmp_mall_456.aln")
    keep = xal_path_join(td, "keep_x.xao2")
    oldp = xal_path_join(td, "_plan_v1.bin")
    olds = xal_path_join(td, "_sigs_v5.bin")
    oldo = xal_path_join(td, "mod_0123456789abcdef.xao2")
    newo = xal_path_join(td, ("mod_" + xal_hash16("k") + ".xao2"))
    w6 = xa_try((lambda : bytes_write_file("x", oldo, 384)))
    look = xal_path_join(td, "notes_0123456789abcdef.xao2")
    look2 = xal_path_join(td, "_sigs_v3.bin")
    orph = xal_path_join(td, "xif_0123456789abcdef.xif.mac")
    wl = xa_try((lambda : bytes_write_file("user", look, 384)))
    wl2 = xa_try((lambda : bytes_write_file("user", look2, 384)))
    wm = xa_try((lambda : bytes_write_file("m", orph, 384)))
    wm1 = xa_try((lambda : bytes_write_file("m", (oldp + ".mac"), 384)))
    wm2 = xa_try((lambda : bytes_write_file("m", (olds + ".mac"), 384)))
    wm3 = xa_try((lambda : bytes_write_file("m", (oldo + ".mac"), 384)))
    w7 = xa_try((lambda : bytes_write_file("x", newo, 384)))
    mk = xal_path_join(td, ".alien-cache-marker")
    w8 = xa_try((lambda : bytes_write_file("marker", mk, 384)))
    w1 = xa_try((lambda : bytes_write_file("x", old_t, 384)))
    w2 = xa_try((lambda : bytes_write_file("x", new_t, 384)))
    w3 = xa_try((lambda : bytes_write_file("x", keep, 384)))
    w4 = xa_try((lambda : bytes_write_file("XPL1garbage-garbage-garbage-garbage", oldp, 384)))
    w5 = xa_try((lambda : bytes_write_file("XSG6garbage", olds, 384)))
    _t = sys_exec(["/usr/bin/touch", "-d", "3 hours ago", old_t, keep], "")
    if (not (al_eq(al_at(w1, 0), sym("ok")) and
        al_eq(al_at(w2, 0), sym("ok")) and
        al_eq(al_at(w3, 0), sym("ok")) and
        al_eq(al_at(w4, 0), sym("ok")) and
        al_eq(al_at(w5, 0), sym("ok")) and
        al_eq(al_at(w6, 0), sym("ok")) and
        al_eq(al_at(w7, 0), sym("ok")) and
        al_eq(al_at(w8, 0), sym("ok")) and
        al_eq(al_at(wl, 0), sym("ok")) and
        al_eq(al_at(wl2, 0), sym("ok")) and
        al_eq(al_at(wm, 0), sym("ok")) and
        al_eq(al_at(wm1, 0), sym("ok")) and
        al_eq(al_at(wm2, 0), sym("ok")) and
        al_eq(al_at(wm3, 0), sym("ok")))):
        return "cache self-test: cannot create fixtures"
    elif (xal_prepare_cache_dir(td) is None):
        return "cache self-test: private cache dir rejected"
    elif al_truthy(sys_stat(old_t)):
        return "cache self-test: stale .tmp_ file was not reaped"
    elif (sys_stat(new_t) is None):
        return "cache self-test: fresh .tmp_ file was reaped"
    elif (sys_stat(keep) is None):
        return "cache self-test: non-temp cache file was reaped"
    elif al_truthy(sys_stat(oldp)):
        return "cache self-test: old-format plan file was not removed"
    elif al_truthy(sys_stat(olds)):
        return "cache self-test: old-format sig file was not removed"
    elif al_truthy(sys_stat(oldo)):
        return "cache self-test: old-format 16-hex object was not removed"
    elif al_truthy(sys_stat((oldp + ".mac"))):
        return "cache self-test: old-format plan sidecar was left behind"
    elif al_truthy(sys_stat((olds + ".mac"))):
        return "cache self-test: old-format sig sidecar was left behind"
    elif al_truthy(sys_stat((oldo + ".mac"))):
        return "cache self-test: old-format object sidecar was left behind"
    elif al_truthy(sys_stat(orph)):
        return "cache self-test: orphan old-format sidecar was not removed"
    elif (sys_stat(look) is None):
        return "cache self-test: look-alike user .xao2 without sidecar was deleted"
    elif (sys_stat(look2) is None):
        return "cache self-test: look-alike user _sigs_v3.bin without sidecar was deleted"
    elif (sys_stat(newo) is None):
        return "cache self-test: current-format 64-hex object was removed"
    elif (sys_stat(mk) is None):
        return "cache self-test: Makefile .alien-cache-marker was removed"
    else:
        key = "0123456789abcdef0123456789abcdef0123456789abcdef"
        sg = xa_try((lambda : xal_load_sig_cache(key, xal_path_join(td, xal_sig_file_name()))))
        pl = xa_try((lambda : xal_try_load_plan(key, xal_path_join(td, xal_plan_file_name()), xal_hash16("m"), td)))
        if (not (al_eq(al_at(sg, 0), sym("ok")) and al_num_eq(xal_list_len(map_keys(al_at(sg, 1))), 0))):
            return "cache self-test: old-format sig cache was not ignored"
        elif (not al_eq(al_at(pl, 0), sym("ok"))):
            return "cache self-test: old-format plan cache was not ignored"
        else:
            return None

# A refused (group-writable or symlinked/traversal) cache dir must be left untouched: no reaping or subdir creation.
# !caps: (!io !fs !exec !try)
def xal_st_refused_dir_check(td: str):
    bad = xal_path_join(td, "refused")
    t1 = xal_path_join(bad, ".tmp_old_1.aln")
    o1 = xal_path_join(bad, "_plan_v1.bin")
    victim = xal_path_join(td, "refused_sym_victim")
    exsub = xal_path_join(victim, "existing_sub")
    reald = xal_path_join(td, "refused_real_dir")
    symc = xal_path_join(td, "refused_sym_cache")
    dang = xal_path_join(td, "refused_dang_sym")
    _m = sys_exec(["/bin/mkdir", "-m", "770", bad], "")
    _mv = sys_exec(["/bin/mkdir", "-m", "700", victim], "")
    _me = sys_exec(["/bin/mkdir", "-m", "700", exsub], "")
    _mr = sys_exec(["/bin/mkdir", "-m", "700", reald], "")
    _ln = sys_exec(["/bin/ln", "-s", "--", victim, symc], "")
    _lnd = sys_exec(["/bin/ln", "-s", "--", xal_path_join(victim, "nonexistent"), dang], "")
    w1 = xa_try((lambda : bytes_write_file("x", t1, 384)))
    w2 = xa_try((lambda : bytes_write_file("x", o1, 384)))
    _t = sys_exec(["/usr/bin/touch", "-d", "3 hours ago", t1], "")
    _c = sys_exec(["/bin/chmod", "770", bad], "")
    exe = head(sys_argv())
    comp = xal_path_join(td, "refused_sym_fake_comp")
    src = xal_path_join(td, "refused_sym_u.aln")
    man = xal_path_join(td, "refused_sym_m.manifest")
    wc = xa_try((lambda : bytes_write_file("fake", comp, 448)))
    ws = xa_try((lambda : bytes_write_file("(def main () 0)\n", src, 384)))
    wm = xa_try((lambda : bytes_write_file((src + "\n"), man, 384)))
    out_ex = xal_path_join(td, "refused_sym_out.elf")
    r_cwd = sys_exec(
        [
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
    )
    r_cwd_ex = sys_exec(
        [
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
    )
    pf_sym = (
        lambda st, _d, _k, _s, _si:
            st
    )(*(xal_preflight_build(xal_path_join(symc, "existing_sub"), out_ex)))
    pf_dot = (
        lambda st, _d, _k, _s, _si:
            st
    )(*(xal_preflight_build(xal_path_join(td, "refused_real_dir/../refused_sym_cache/existing_sub"), out_ex)))
    if (not (al_eq(al_at(w1, 0), sym("ok")) and
        al_eq(al_at(w2, 0), sym("ok")) and
        al_eq(al_at(wc, 0), sym("ok")) and
        al_eq(al_at(ws, 0), sym("ok")) and
        al_eq(al_at(wm, 0), sym("ok")))):
        return "refused-dir self-test: cannot create fixtures"
    elif al_truthy(xal_prepare_cache_dir(bad)):
        return "refused-dir self-test: group-writable cache dir was accepted"
    elif (sys_stat(t1) is None):
        return "refused-dir self-test: stale .tmp_ file deleted in a refused dir"
    elif (sys_stat(o1) is None):
        return "refused-dir self-test: old-format file deleted in a refused dir"
    elif al_truthy(xal_prepare_cache_dir(symc)):
        return "refused-dir self-test: direct symlink cache dir was accepted"
    elif al_truthy(xal_prepare_cache_dir(xal_path_join(symc, "sub"))):
        return "refused-dir self-test: child of symlink cache dir was accepted"
    elif al_truthy(xal_prepare_cache_dir(xal_path_join(td, "refused_ghost/../refused_sym_cache/sub"))):
        return "refused-dir self-test: ghost/../sym_cache/sub traversal was accepted"
    elif al_truthy(xal_prepare_cache_dir(xal_path_join(td, "refused_ghost/../refused_sym_cache/.."))):
        return "refused-dir self-test: ghost/../sym_cache/.. traversal was accepted"
    elif al_truthy(xal_prepare_cache_dir(xal_path_join(td, "refused_ghost/../refused_dang_sym/.."))):
        return "refused-dir self-test: ghost/../dang_sym/.. dangling symlink traversal was accepted"
    elif al_truthy(xal_prepare_cache_dir(xal_path_join(td, "refused_ghost/../refused_dang_sym/../sub"))):
        return "refused-dir self-test: ghost/../dang_sym/../sub dangling symlink traversal was accepted"
    elif (not al_eq(pf_sym, sym("bad-cache"))):
        return "refused-dir self-test: xal-preflight-build accepted existing 0700 dir under symlink parent"
    elif (not al_eq(pf_dot, sym("bad-cache"))):
        return "refused-dir self-test: xal-preflight-build accepted real_dir/../sym_cache/existing_sub"
    elif al_num_eq(head(r_cwd), 0):
        return "refused-dir self-test: relative --cache-dir in symlinked CWD was accepted"
    elif al_num_eq(head(r_cwd_ex), 0):
        return "refused-dir self-test: relative existing --cache-dir in symlinked CWD was accepted"
    elif al_truthy(sys_stat(xal_path_join(victim, "sub"))):
        return "refused-dir self-test: sub dir created inside symlink target"
    elif al_truthy(sys_stat(xal_path_join(victim, "rel_sub"))):
        return "refused-dir self-test: rel_sub created inside symlink target via CWD"
    else:
        return None

# Self-test assertion requiring xal-output-cache-alias to reject an aliased output path with the expected diagnostic.
# !caps: (!fs-ro !exec !try)
def xal_st_alias_expect_hit(label: str, out: str, cdir, kfile, pfile, sdir, want_sub: str):
    hit, err = xal_output_cache_alias(out, cdir, kfile, pfile, sdir)
    if al_truthy(err):
        return ("cache-alias self-test (" + label + "): unexpected check error: " + err)
    elif (hit is None):
        return ("cache-alias self-test (" + label + "): aliased output was accepted: " + out)
    elif (string_find(hit, want_sub, 0) < 0):
        return ("cache-alias self-test (" + label + "): expected '" + want_sub + "' in: " + hit)
    else:
        return None

# Self-test assertion requiring xal-output-cache-alias to accept a valid non-aliasing output path.
# !caps: (!fs-ro !exec !try)
def xal_st_alias_expect_ok(label: str, out: str, cdir, kfile, pfile, sdir):
    hit, err = xal_output_cache_alias(out, cdir, kfile, pfile, sdir)
    if al_truthy(err):
        return ("cache-alias self-test (" + label + "): unexpected check error: " + err)
    elif al_truthy(hit):
        return ("cache-alias self-test (" + label + "): valid output rejected: " + hit)
    else:
        return None

# End-to-end CLI self-test asserting that alien-link rejects an aliased --out-elf before writing or staging.
# !caps: !exec
def xal_st_cli_alias_reject(label: str, exe: str, kf, man: str, comp: str, cdir: str, out: str, want_sub: str):
    cmd = (
        [
            "/usr/bin/env",
            ("ALIEN_XAO_KEY_FILE=" + kf),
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
        if al_truthy(kf)
        else [exe, "--manifest", man, "--out-elf", out, "--compiler", comp, "--cache-dir", cdir]
    )
    r = sys_exec(cmd, "")
    comb = (head(tail(r)) + nth(2, r))
    if al_num_eq(head(r), 0):
        return ("cache-alias CLI (" + label + "): accepted aliased --out-elf " + out)
    elif (string_find(comb, want_sub, 0) < 0):
        return ("cache-alias CLI (" + label + "): expected '" + want_sub + "', got: " + xal_tail_str(comb, 200))
    else:
        return None

# Comprehensive self-test covering cache-dir, key-file, plan-file, staging-dir, symlink, and input aliasing guards.
# !caps: (!io !fs !exec !actors !try)
def xal_st_cache_alias_checks(td: str):
    exe = head(sys_argv())
    cdir = xal_path_join(td, "acache")
    cdir2 = xal_path_join(td, "acache2")
    cdir_sym = xal_path_join(td, "acache_sym")
    kdir = xal_path_join(td, "akeys")
    kfile = xal_path_join(kdir, "cache.key")
    sdir = xal_path_join(td, ".alien-xao.fake")
    fhome = xal_path_join(td, "fhome")
    defkey = xal_path_join(fhome, ".config/alien/xao-cache.key")
    comp = xal_path_join(td, "fake_comp")
    src = xal_path_join(td, "u.aln")
    man = xal_path_join(td, "m.manifest")
    plan = xal_path_join(cdir, xal_plan_file_name())
    sym_cdir = xal_path_join(td, "sym_cache")
    sym_plan = xal_path_join(td, "sym_plan")
    sym_new = xal_path_join(td, "sym_new")
    sym_key = xal_path_join(td, "sym_key")
    sym_in = xal_path_join(td, "sym_in")
    sym_dang_in = xal_path_join(td, "sym_dang_in")
    sym_dir = xal_path_join(td, "sym_dir")
    out_in_cache = xal_path_join(cdir_sym, "out_link")
    setup = sys_exec(
        [
            "/bin/sh",
            "-c",
            ("set -eu; umask 077; " + "mkdir -m 700 -- \"$1\" \"$2\" \"$3\" \"$4\" \"$5\" \"$6\"; " + "printf '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef' > \"$7\"; chmod 600 -- \"$7\"; " + "ln -s -- \"$1\" \"$8\"; " + "ln -s -- \"$1/_plan_v2.bin\" \"$9\"; " + "ln -s -- \"$1/nonexistent.xao2\" \"${10}\"; " + "ln -s -- \"$7\" \"${11}\"; " + "ln -s -- \"${12}\" \"${13}\"; " + "ln -s -- \"${14}/not_yet.aln\" \"${15}\"; " + "ln -s -- \"${14}\" \"${16}\"; " + "ln -s -- \"${14}/safe_out\" \"${17}\""),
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
    )
    wc = xa_try((lambda : bytes_write_file("fake-compiler-bytes", comp, 448)))
    ws = xa_try((lambda : bytes_write_file("(def xa-cli-main () 0)\n", src, 384)))
    wm = xa_try((lambda : bytes_write_file((src + "\n"), man, 384)))
    if (not (al_num_eq(head(setup), 0) and
        al_eq(al_at(wc, 0), sym("ok")) and
        al_eq(al_at(ws, 0), sym("ok")) and
        al_eq(al_at(wm, 0), sym("ok")))):
        return "cache-alias self-test: cannot create fixtures"
    else:
        return al_or(
            xal_st_alias_expect_hit("cache-dir", cdir, cdir, kfile, plan, sdir, "cache directory"),
            lambda: al_or(
                xal_st_alias_expect_hit("cache-dir-slash", (cdir + "/"), cdir, kfile, plan, sdir, "cache directory"),
                lambda: al_or(
                    xal_st_alias_expect_hit("cache-dir-dot", xal_path_join(cdir, "."), cdir, kfile, plan, sdir, "cache directory"),
                    lambda: al_or(
                        xal_st_alias_expect_hit("cache-dir-dotdot", xal_path_join(cdir, ".."), cdir, kfile, plan, sdir, "cache directory"),
                        lambda: al_or(
                            xal_st_alias_expect_hit("cache-dir-sub-dotdot2", xal_path_join(cdir, "sub/../.."), cdir, kfile, plan, sdir, "cache directory"),
                            lambda: al_or(
                                xal_st_alias_expect_hit("cache-dir-sym", sym_cdir, cdir, kfile, plan, sdir, "cache directory"),
                                lambda: al_or(
                                    xal_st_alias_expect_hit("key-file", kfile, cdir, kfile, plan, sdir, "cache key file"),
                                    lambda: al_or(
                                        xal_st_alias_expect_hit("key-sym", sym_key, cdir, kfile, plan, sdir, "cache key file"),
                                        lambda: al_or(
                                            xal_st_alias_expect_hit("plan-missing", plan, cdir, kfile, plan, sdir, "plan file"),
                                            lambda: al_or(
                                                xal_st_alias_expect_hit("plan-dangling-sym", sym_plan, cdir, kfile, plan, sdir, "plan file"),
                                                lambda: al_or(
                                                    xal_st_alias_expect_hit("cache-new-file", xal_path_join(cdir, "new.elf"), cdir, kfile, plan, sdir, "cache directory"),
                                                    lambda: al_or(
                                                        xal_st_alias_expect_hit("cache-new-sub", xal_path_join(cdir, "sub/new.elf"), cdir, kfile, plan, sdir, "cache directory"),
                                                        lambda: al_or(
                                                            xal_st_alias_expect_hit("cache-sym-new", xal_path_join(sym_cdir, "new.elf"), cdir, kfile, plan, sdir, "cache directory"),
                                                            lambda: al_or(
                                                                xal_st_alias_expect_hit("cache-dangling-sym", sym_new, cdir, kfile, plan, sdir, "cache directory"),
                                                                lambda: al_or(
                                                                    xal_st_alias_expect_hit("cache-sym-pointing-out", out_in_cache, cdir_sym, kfile, "", sdir, "cache directory"),
                                                                    lambda: al_or(
                                                                        xal_st_alias_expect_hit("cache-sym-pointing-out-slash", (out_in_cache + "/"), cdir_sym, kfile, "", sdir, "cache directory"),
                                                                        lambda: al_or(
                                                                            xal_st_alias_expect_hit("stage-dir", sdir, cdir, kfile, plan, sdir, "staging directory"),
                                                                            lambda: al_or(
                                                                                xal_st_alias_expect_hit("stage-file", xal_path_join(sdir, "compiler"), cdir, kfile, plan, sdir, "staging directory"),
                                                                                lambda: al_or(
                                                                                    xal_st_alias_expect_hit("stage-new", xal_path_join(sdir, "new.elf"), cdir, kfile, plan, sdir, "staging directory"),
                                                                                    lambda: al_or(
                                                                                        xal_st_alias_expect_ok("normal-new", xal_path_join(td, "normal.elf"), cdir, kfile, plan, sdir),
                                                                                        lambda: al_or(
                                                                                            xal_st_alias_expect_ok("sibling-prefix", xal_path_join(cdir2, "sibling.elf"), cdir, kfile, plan, sdir),
                                                                                            lambda: al_or(
                                                                                                xal_st_alias_expect_ok("new-parent-dir", xal_path_join(td, "fresh_out/normal.elf"), cdir, kfile, plan, sdir),
                                                                                                lambda: al_or(
                                                                                                    (
                                                                                                        lambda a1, e1:
                                                                                                            (
                                                                                                                lambda a2, e2:
                                                                                                                    (
                                                                                                                        lambda a3, e3:
                                                                                                                            (
                                                                                                                                lambda a4, e4:
                                                                                                                                    ("cache-alias self-test: symlink to input was not caught" if (al_truthy(e1) or (not al_equal(a1, src))) else ("cache-alias self-test: dangling symlink to non-existent input was not caught" if (al_truthy(e2) or (a2 is None)) else ("cache-alias self-test: symlinked-dir path to input was not caught" if (al_truthy(e3) or (not al_equal(a3, src))) else ("cache-alias self-test: non-existent non-aliasing output falsely flagged" if (al_truthy(e4) or al_truthy(a4)) else None))))
                                                                                                                            )(*(xal_output_input_alias(xal_path_join(td, "brand_new.elf"), [comp, man, src])))
                                                                                                                    )(*(xal_output_input_alias(xal_path_join(sym_dir, "u.aln"), [comp, man, src])))
                                                                                                            )(*(xal_output_input_alias(sym_dang_in, [xal_path_join(td, "not_yet.aln")])))
                                                                                                    )(*(xal_output_input_alias(sym_in, [comp, man, src]))),
                                                                                                    lambda: al_or(
                                                                                                        (
                                                                                                            lambda lf_path:
                                                                                                                (
                                                                                                                    lambda alias, err:
                                                                                                                        (
                                                                                                                            "cache-alias self-test: input with a newline was not caught"
                                                                                                                            if (al_truthy(err) or (not al_equal(alias, lf_path)))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                )(*(xal_output_input_alias(lf_path, [comp, lf_path, src])))
                                                                                                        )(xal_path_join(td, "line\nbreak.aln")),
                                                                                                        lambda: al_or(
                                                                                                            (
                                                                                                                lambda fake_comp:
                                                                                                                    (
                                                                                                                        lambda _s1, b1:
                                                                                                                            (
                                                                                                                                lambda _s2, b2:
                                                                                                                                    (
                                                                                                                                        lambda _s3, b3:
                                                                                                                                            (
                                                                                                                                                lambda _s4, b4:
                                                                                                                                                    ("cache-alias private: plan file not rejected" if ((b1 is None) or (string_find(b1, "plan file", 0) < 0)) else ("cache-alias private: dangling plan symlink not rejected" if ((b2 is None) or (string_find(b2, "plan file", 0) < 0)) else ("cache-alias private: key file not rejected" if ((b3 is None) or (string_find(b3, "key file", 0) < 0)) else ("cache-alias private: staging path not rejected" if ((b4 is None) or (string_find(b4, "staging directory", 0) < 0)) else None))))
                                                                                                                                            )(*(xal_build_manifest_private(man, xal_path_join(sdir, "new.elf"), fake_comp, cdir, cons(1, 65536))))
                                                                                                                                    )(*(xal_build_manifest_private(man, kfile, fake_comp, cdir, cons(1, 65536))))
                                                                                                                            )(*(xal_build_manifest_private(man, sym_plan, fake_comp, cdir, cons(1, 65536))))
                                                                                                                    )(*(xal_build_manifest_private(man, plan, fake_comp, cdir, cons(1, 65536))))
                                                                                                            )([comp, "ck", comp, "0123456789abcdef0123456789abcdef", "x86_64-linux", kfile, sdir]),
                                                                                                            lambda: al_or(
                                                                                                                xal_st_cli_alias_reject("cli-cdir", exe, kfile, man, comp, cdir, cdir, "XAO output aliases"),
                                                                                                                lambda: al_or(
                                                                                                                    xal_st_cli_alias_reject("cli-key", exe, kfile, man, comp, cdir, kfile, "cache key file"),
                                                                                                                    lambda: al_or(
                                                                                                                        xal_st_cli_alias_reject("cli-sym-key", exe, kfile, man, comp, cdir, sym_key, "cache key file"),
                                                                                                                        lambda: al_or(
                                                                                                                            xal_st_cli_alias_reject("cli-plan", exe, kfile, man, comp, cdir, plan, "plan file"),
                                                                                                                            lambda: al_or(
                                                                                                                                xal_st_cli_alias_reject("cli-sym-plan", exe, kfile, man, comp, cdir, sym_plan, "plan file"),
                                                                                                                                lambda: al_or(
                                                                                                                                    xal_st_cli_alias_reject("cli-sym-new", exe, kfile, man, comp, cdir, sym_new, "cache directory"),
                                                                                                                                    lambda: al_or(
                                                                                                                                        xal_st_cli_alias_reject("cli-sub-in-cache", exe, kfile, man, comp, cdir, xal_path_join(cdir, "sub/evil"), "cache directory"),
                                                                                                                                        lambda: al_or(
                                                                                                                                            (
                                                                                                                                                "cache-alias CLI: staging created subdirectory inside cache-dir before rejecting --out-elf"
                                                                                                                                                if al_truthy(sys_stat(xal_path_join(cdir, "sub")))
                                                                                                                                                else None
                                                                                                                                            ),
                                                                                                                                            lambda: (
                                                                                                                                                lambda rd:
                                                                                                                                                    (
                                                                                                                                                        lambda comb:
                                                                                                                                                            ("cache-alias CLI (default-key): accepted default key file as --out-elf" if al_num_eq(head(rd), 0) else (("cache-alias CLI (default-key): expected 'cache key file', got: " + xal_tail_str(comb, 200)) if (string_find(comb, "cache key file", 0) < 0) else ("cache-alias CLI: key file content was modified" if (not al_equal(read_file(kfile), "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")) else None)))
                                                                                                                                                    )((head(tail(rd)) + nth(2, rd)))
                                                                                                                                            )(sys_exec(
                                                                                                                                                    [
                                                                                                                                                        "/usr/bin/env",
                                                                                                                                                        "-u",
                                                                                                                                                        "ALIEN_XAO_KEY_FILE",
                                                                                                                                                        "-u",
                                                                                                                                                        "XDG_CONFIG_HOME",
                                                                                                                                                        ("HOME=" + fhome),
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
                                                                                                                                                ))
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

# Create n regular cache-entry fixtures `e<k>.bin` (mode 0600) in dir.
# !caps: (!fs !try)
def xal_st_mk_entries(dir: str, k: int, n: int):
    if (k > n):
        return True
    else:
        w = xa_try((lambda : bytes_write_file("x", xal_path_join(dir, ("e" + str(k) + ".bin")), 384)))
        if al_eq(al_at(w, 0), sym("ok")):
            return xal_st_mk_entries(dir, al_wrap((k + 1)), n)
        else:
            return None

# The single-pass cache-entry check (stat lines split once instead of popped one by one) must still vet every entry:
# a private dir of 150 files passes, and one group-writable or hard-linked entry near the end fails it.
# !caps: (!fs !exec !try)
def xal_st_cache_entry_checks(td: str):
    dir = xal_path_join(td, "entries")
    _mk = sys_mkdir(dir)
    _ch = sys_exec(["/bin/chmod", "700", dir], "")
    ok = xal_st_mk_entries(dir, 1, 150)
    e149 = xal_path_join(dir, "e149.bin")
    if (not al_truthy(ok)):
        return "cache entry self-test: cannot create fixtures"
    elif (xal_prepare_cache_dir(dir) is None):
        return "cache entry self-test: 150 private entries rejected"
    else:
        _g = sys_exec(["/bin/chmod", "660", e149], "")
        r_gw = xal_prepare_cache_dir(dir)
        _r = sys_exec(["/bin/chmod", "600", e149], "")
        _l = sys_exec(["/bin/ln", "--", e149, xal_path_join(dir, "zz-hard.bin")], "")
        r_hl = xal_prepare_cache_dir(dir)
        if (not (r_gw is None)):
            return "cache entry self-test: group-writable entry accepted"
        elif (not (r_hl is None)):
            return "cache entry self-test: hard-linked entry accepted"
        else:
            return None

# Verify an authenticated _plan_v2.bin saved under another cache directory (e.g. after moving a cache dir) misses cleanly
# instead of raising an uncaught LispError, while keeping its foreign path untouched.
# !caps: (!io !fs !try)
def xal_st_moved_plan_check(td: str):
    d1 = xal_path_join(td, "plan_src")
    d2 = xal_path_join(td, "plan_dst")
    key = "0123456789abcdef0123456789abcdef0123456789abcdef"
    mkey = xal_hash16("moved-plan-manifest")
    obj1 = xal_path_join(d1, ("u_" + xal_hash16("u") + ".xao2"))
    pl2 = xal_path_join(d2, xal_plan_file_name())
    sys_mkdir(d1)
    sys_mkdir(d2)
    xal_atomic_write_auth(key, "stub", obj1, 384, "obj")
    xal_save_plan(key, pl2, mkey, True, [obj1])
    r = xa_try((lambda : xal_try_load_plan(key, pl2, mkey, d2)))
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return ("moved-plan self-test: raised error instead of cache miss: " + str(al_at(r, 1)))
    elif (not (al_at(r, 1) is None)):
        return "moved-plan self-test: accepted plan referencing a foreign cache directory"
    else:
        return None

# Return a fake compiler script that exits 0 after writing malformed XAO7, XIF1, macro-expansion, or prelude output to --out.
def xal_st_bad_comp_script() -> str:
    return ("#!/bin/sh\nout=; prev=\nfor a in \"$@\"; do [ \"$prev\" = --out ] && out=$a; prev=$a; done\n" + "case \" $* \" in\n" + "  *\" xa-xao-iface \"*) printf 'XIF1\\nZ bogus\\n' > \"$out\";;\n" + "  *\" xa-xao-expand-unit\"*) printf '(def main () (* 2' > \"$out\";;\n" + "  *\" xa-xao-macro-prelude-srcs \"*) printf '(defmacro m (x)' > \"$out\";;\n" + "  *) printf XAO7 > \"$out\" && head -c 88 /dev/zero >> \"$out\";;\n" + "esac\nexit 0\n")

# Test that path p and its HMAC sidecar are both absent (nothing was signed into the cache).
# !caps: !fs-ro
def xal_st_unsigned_p(p: str) -> bool:
    return (al_bool((sys_stat(p) is None)) and al_bool((sys_stat(xal_mac_path(p)) is None)))

# A compiler that exits 0 but emits malformed XAO7, XIF1, macro-expansion, or prelude output must fail the job
# without HMAC-signing it into the cache, where every later build would load it as a hit and fail.
# !caps: (!io !fs !exec !try)
def xal_st_compiler_output_check(td: str):
    comp = xal_path_join(td, "bad_out_comp.sh")
    wc = xa_try((lambda : bytes_write_file(xal_st_bad_comp_script(), comp, 448)))
    key = "st-key"
    src = xal_path_join(td, "bad_out_u.aln")
    src_txt = "(def main () 0)\n"
    ws = xa_try((lambda : bytes_write_file(src_txt, src, 384)))
    obj = xal_path_join(td, ("u_" + xal_hash16("bad-xao7") + ".xao2"))
    rx = xa_try((lambda : xal_compile_one_xao_nt([comp, "--call", "xa-compile-xao-air-x64"], obj, "bad (bad.aln)", td, "u0", key, "1")))
    xif = xal_path_join(td, "xif_bad.xif")
    ri = xa_try((lambda : xal_exec_iface_job_nt([sym("iface"), comp, src, None, [td, 0, xal_hash16(src_txt), src], xif, 0, key], "2")))
    pre = xal_path_join(td, "xmp_bad.xmp")
    pre_txt = "(defmacro twice (x) (list (quote *) 2 x))\n"
    wp = xal_atomic_write_auth(key, pre_txt, pre, 384, "xmp")
    ck = "st-comp-key"
    xme = xal_path_join(td, "xme_bad.xme")
    rm = xa_try(
        (lambda : xal_exec_mexp_job_nt([
            sym("mexp"),
            comp,
            src,
            pre,
            [
                td,
                0,
                xal_hash16(src_txt),
                xal_sha256_hex(src_txt),
                xal_sha256_multi_hex([ck, "xmac2", pre_txt]),
                ck
            ],
            xme,
            0,
            key
        ], "3"))
    )
    rp = (lambda ptxt, perr: [ptxt, perr])(*(xal_extract_macro_prelude([src_txt], comp, td, "4")))
    if (not (al_eq(al_at(wc, 0), sym("ok")) and al_eq(al_at(ws, 0), sym("ok")) and al_truthy(wp))):
        return "compiler-output self-test: cannot create fixtures"
    elif (al_eq(al_at(rx, 0), sym("ok")) and (al_at(rx, 1) is None)):
        return "compiler-output self-test: malformed compiler XAO7 was accepted into the cache"
    elif (al_eq(al_at(rx, 0), sym("err")) and (string_find(str(al_at(rx, 1)), "Malformed XAO7", 0) < 0)):
        return ("compiler-output self-test: unexpected XAO7 error: " + str(al_at(rx, 1)))
    elif (not (al_eq(al_at(ri, 0), sym("ok")) and
        stringp(al_at(ri, 1)) and
        (string_find(al_at(ri, 1), "malformed interface", 0) >= 0))):
        return ("compiler-output self-test: malformed XIF1 interface was not rejected: " + str(al_at(ri, 1)))
    elif (not (al_eq(al_at(rm, 0), sym("ok")) and
        stringp(al_at(rm, 1)) and
        (string_find(al_at(rm, 1), "malformed macro expansion", 0) >= 0))):
        return ("compiler-output self-test: truncated macro expansion was not rejected: " + str(al_at(rm, 1)))
    elif (not ((al_at(rp, 0) is None) and
        stringp(al_at(rp, 1)) and
        (string_find(al_at(rp, 1), "malformed manifest macro prelude", 0) >= 0))):
        return "compiler-output self-test: truncated macro prelude was not rejected"
    elif (not (al_truthy(xal_st_unsigned_p(obj)) and
        al_truthy(xal_st_unsigned_p(xif)) and
        al_truthy(xal_st_unsigned_p(xme)))):
        return "compiler-output self-test: malformed compiler output left a signed cache artifact"
    else:
        return None

# Orchestrate all cache identity, directory reaping, refused-dir, and output-aliasing self-tests in a temp directory.
# !caps: (!io !fs !exec !actors !try)
def xal_st_cache_checks():
    e1 = xal_st_cache_checks_1()
    if al_truthy(e1):
        return e1
    else:
        td, td_err = xal_mktemp_dir("xa_xao_cachetest")
        if al_truthy(td_err):
            return td_err
        else:
            e2a = xal_st_cache_dir_checks(td)
            e2c = (e2a if al_truthy(e2a) else xal_st_cache_entry_checks(td))
            e2m = (e2c if al_truthy(e2c) else xal_st_moved_plan_check(td))
            e2v = (e2m if al_truthy(e2m) else xal_st_compiler_output_check(td))
            e2b = (e2v if al_truthy(e2v) else xal_st_refused_dir_check(td))
            e2 = (e2b if al_truthy(e2b) else xal_st_cache_alias_checks(td))
            xal_rm_temp_dir(td)
            return e2

# Self-test verifying AArch64 XAO1/XAO7 round-trips, arch flag bit 4, and rejection of malformed/duplicate ARCH and OOB defs.
def xal_st_a64_xao6_and_parse():
    rt_txt = bytes_concat(
        [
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
    )
    o1, e1 = xal_parse_xao1(rt_txt)
    if al_truthy(e1):
        return ("a64 XAO1 parse failed: " + e1)
    else:
        enc = xal_encode_xao2(o1)
        o2, e2 = xal_decode_xao2(enc)
        if al_truthy(e2):
            return ("a64 XAO7 decode failed: " + e2)
        elif al_num_eq((xal_read_u32_at(enc, 4) & 16), 0):
            return "a64 XAO7 flags bit 4 (16) not set"
        elif (not (al_num_eq(al_len(o2), 25) and al_truthy(al_at(o2, 22)))):
            return "a64 XAO7 decode did not set slot 22 = t"
        else:
            ser = xal_serialize_xao1(o2)
            if (string_find(ser, "ARCH aarch64\n", 0) < 0):
                return "a64 XAO1 serializer missing ARCH aarch64"
            elif ((string_find(ser, "TEXT_REL_A64_CALL26 0 ", 0) < 0) or
                (string_find(ser, "TEXT_REL_A64_JUMP26 4 ", 0) < 0) or
                (string_find(ser, "TEXT_REL_A64_ADR21 8 ", 0) < 0) or
                (string_find(ser, "TEXT_REL_A64_ABS64 16 ", 0) < 0)):
                return "a64 XAO1 serializer missing TEXT_REL_A64_* lines"
            else:
                _b1, eb1 = xal_parse_xao1("XAO1 o_bad_\nARCH sparc64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n")
                _b2, eb2 = xal_parse_xao1("XAO1 o_bad_\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nTEXT_REL_A64_CALL26 2 foo\nEND\n")
                _b3, eb3 = xal_parse_xao1("XAO1 o_bad_\nARCH aarch64\nTEXT_LEN 3\nTEXT_HEX 010203\nEND\n")
                _b4, eb4 = xal_parse_xao1("XAO1 o_dup_\nARCH aarch64\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n")
                _b5, eb5 = xal_parse_xao1("XAO1 o_dup2_\nARCH aarch64\nARCH x86_64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n")
                _b6, eb6 = xal_parse_xao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3909090\nTEXT_DEF o_bad_fn 10000\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n")
                _b7, eb7 = xal_parse_xao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nGDATA_DEF o_bad_g 4096\nCDATA_LEN 0\nCDATA_HEX \nEND\n")
                _b8, eb8 = xal_parse_xao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nGDATA_DEF o_bad_g 0\nCDATA_LEN 0\nCDATA_HEX \nEND\n")
                if (eb1 is None):
                    return "unknown ARCH was not rejected"
                elif (eb2 is None):
                    return "unaligned TEXT_REL_A64_CALL26 was not rejected"
                elif (eb3 is None):
                    return "non-4B-aligned AArch64 .text was not rejected"
                elif ((eb4 is None) or (string_find(eb4, "Duplicate ARCH directive in XAO1", 0) < 0)):
                    return "duplicate ARCH directive was not rejected"
                elif ((eb5 is None) or (string_find(eb5, "Duplicate ARCH directive in XAO1", 0) < 0)):
                    return "conflicting ARCH directive was not rejected"
                elif (eb6 is None):
                    return "out-of-bounds private TEXT_DEF was not rejected"
                elif (eb7 is None):
                    return "out-of-bounds private GDATA_DEF was not rejected"
                elif (eb8 is None):
                    return "zero-length section GDATA_DEF was not rejected"
                else:
                    return None

# Self-test linking synthetic AArch64 objects and asserting EM_AARCH64 headers, 64 KiB alignment, and exact CALL26/JUMP26/ADR21/ABS64 encodings.
# !caps: (!fs !exec !actors !try)
def xal_st_a64_link_and_relocs():
    rt_txt = bytes_concat(
        [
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
    )
    o2_txt = bytes_concat(
        [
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
    )
    p1, e1 = xal_parse_xao1(rt_txt)
    p2, e2 = xal_parse_xao1(o2_txt)
    if (al_truthy(e1) or al_truthy(e2)):
        return ("a64 link parse failed: " + (e1 if al_truthy(e1) else e2))
    else:
        q1, d1 = xal_decode_xao2(xal_encode_xao2(p1))
        q2, d2 = xal_decode_xao2(xal_encode_xao2(p2))
        if (al_truthy(d1) or al_truthy(d2)):
            return ("a64 link XAO7 failed: " + (d1 if al_truthy(d1) else d2))
        else:
            td, td_err = xal_mktemp_dir("xa_a64_linktest")
            if al_truthy(td_err):
                return td_err
            else:
                elf_path = xal_path_join(td, "a64_test.elf")
                _stats, lerr = xal_link_xao_objects([q1, q2], elf_path, 65536, 2)
                if al_truthy(lerr):
                    xal_rm_temp_dir(td)
                    return ("a64 link failed: " + lerr)
                else:
                    elf = read_file(elf_path)
                    xal_rm_temp_dir(td)
                    emach = ((xal_read_u32_at(elf, 16) >> 16) & 65535)
                    p1_align = xal_read_u64_at(elf, al_wrap((64 + 48)))
                    p2_off = xal_read_u64_at(elf, al_wrap((120 + 8)))
                    p2_va = xal_read_u64_at(elf, al_wrap((120 + 16)))
                    p2_align = xal_read_u64_at(elf, al_wrap((120 + 48)))
                    w_bl = xal_read_u32_at(elf, 176)
                    w_b = xal_read_u32_at(elf, 180)
                    w_adrp = xal_read_u32_at(elf, 184)
                    w_add = xal_read_u32_at(elf, 188)
                    v_abs64 = xal_read_u64_at(elf, 192)
                    w_pad1 = xal_read_u32_at(elf, 200)
                    w_loc_adrp = xal_read_u32_at(elf, 212)
                    w_loc_add = xal_read_u32_at(elf, 216)
                    w_pad2 = xal_read_u32_at(elf, 228)
                    w_init0 = xal_read_u32_at(elf, 240)
                    w_init1 = xal_read_u32_at(elf, 244)
                    w_init2 = xal_read_u32_at(elf, 248)
                    w_init3 = xal_read_u32_at(elf, 252)
                    w_init_bl = xal_read_u32_at(elf, 256)
                    w_init4 = xal_read_u32_at(elf, 260)
                    w_init5 = xal_read_u32_at(elf, 264)
                    w_init6 = xal_read_u32_at(elf, 268)
                    v_crel64 = xal_read_u64_at(elf, 65552)
                    if (not al_num_eq(emach, 183)):
                        return ("a64 ELF64 e_machine expected 183, got " + str(emach))
                    elif (not (al_num_eq(p1_align, 65536) and
                        al_num_eq(p2_align, 65536) and
                        al_num_eq(p2_off, 65536) and
                        al_num_eq(p2_va, 4259840))):
                        return "a64 ELF64 64KiB p_align/dataoff mismatch"
                    elif (not (al_num_eq(w_pad1, 3573751839) and al_num_eq(w_pad2, 3573751839))):
                        return "a64 inter-object NOP padding mismatch"
                    elif (not al_num_eq(w_bl, 2483027984)):
                        return ("a64 CALL26 mismatch: " + str(w_bl))
                    elif (not al_num_eq(w_b, 335544328)):
                        return ("a64 JUMP26 mismatch: " + str(w_b))
                    elif (not (al_num_eq(w_adrp, 2415919233) and al_num_eq(w_add, 2432696353))):
                        return "a64 external ADR21 mismatch"
                    elif (not al_num_eq(v_abs64, 4259848)):
                        return ("a64 ABS64 mismatch: " + str(v_abs64))
                    elif (not (al_num_eq(w_loc_adrp, 2415919234) and al_num_eq(w_loc_add, 2432712770))):
                        return "a64 local ADR21 mismatch"
                    elif (not (al_num_eq(w_init0, 2847898621) and
                        al_num_eq(w_init1, 2432697341) and
                        al_num_eq(w_init2, 3506455551) and
                        al_num_eq(w_init3, 2835382271) and
                        al_num_eq(w_init_bl, 2550136820) and
                        al_num_eq(w_init4, 2432697279) and
                        al_num_eq(w_init5, 2831252477) and
                        al_num_eq(w_init6, 3596551104))):
                        return "a64 xa_init_program stub mismatch"
                    elif (not al_num_eq(v_crel64, 4194516)):
                        return "a64 CDATA_REL64 mismatch"
                    else:
                        return None

# Self-test verifying mixed-arch link rejection, AArch64 x16 veneer deduplication/encoding, and x86-64/aarch64 cache isolation.
# !caps: (!fs !exec !actors !try)
def xal_st_a64_veneer_and_guards():
    rt_b = bytes_concat([bytes_u32(2483027968), bytes_u32(335544320), bytes_u32(2483027968), bytes_u32(3596551104)])
    q_rt = xal_build_obj_arch("_runtime", None, True, rt_b, [cons("_start", 0)], [cons(0, "target_far"), cons((al_wrap((1 << 29)) | 4), "target_far"), cons(8, "target_near")], "", None, "", None, "", None, None, None, True)
    o2_b = xal_repeat_chunk(bytes_u32(3596551104), 20, None)
    q_o2 = xal_build_obj_arch("o_ven_", None, None, o2_b, [cons("target_near", 0), cons("target_far", 64)], None, "", None, "", None, "", None, None, None, True)
    q_x64 = xal_build_obj("_runtime", None, True, xal_bytes_of([195]), [cons("_start", 0)], None, "", None, "", None, "", None, None, None)
    _ms, merr = xal_link_xao_objects([q_x64, q_o2], "/dev/null", 0, 1)
    if (not al_equal(merr, "Cannot link mixed x86-64 and aarch64 objects")):
        return ("a64 mixed-arch guard mismatch: " + (merr if al_truthy(merr) else "nil"))
    else:
        td, td_err = xal_mktemp_dir("xa_a64_veneer")
        if al_truthy(td_err):
            return td_err
        else:
            elf_path = xal_path_join(td, "a64_ven.elf")
            _st, verr = xal_link_xao_objects_with_thresh([q_rt, q_o2], elf_path, 65536, 1, 64)
            if al_truthy(verr):
                xal_rm_temp_dir(td)
                return ("a64 veneer link failed: " + verr)
            else:
                elf = read_file(elf_path)
                xal_rm_temp_dir(td)
                tva = 4194576
                w_far_bl = xal_read_u32_at(elf, 176)
                w_far_b = xal_read_u32_at(elf, 180)
                w_near_bl = xal_read_u32_at(elf, 184)
                v0 = xal_read_u32_at(elf, 192)
                v1 = xal_read_u32_at(elf, 196)
                v2 = xal_read_u32_at(elf, 200)
                v3 = xal_read_u32_at(elf, 204)
                exp_v0 = (3531603984 | al_wrap(((tva & 65535) << 5)))
                exp_v1 = (4070572048 | al_wrap((((tva >> 16) & 65535) << 5)))
                exp_v2 = (4072669200 | al_wrap((((tva >> 32) & 65535) << 5)))
                exp_v3 = 3592356352
                k_x64 = xal_compiler_cache_key("x86_64-linux", "same")
                k_a64 = xal_compiler_cache_key("aarch64-linux", "same")
                fake_fs = [[0, "a.aln", 1, 0, xal_hash16("x")]]
                cli_a64, cli_err1 = xal_parse_cli(["--target", "arm64-linux"], xal_default_cli_opts())
                _cli_bad, cli_err2 = xal_parse_cli(["--target", "riscv64-linux"], xal_default_cli_opts())
                _cli_be, cli_err3 = xal_parse_cli(["--backend", "elf"], xal_default_cli_opts())
                _cli_xa, cli_err4 = xal_parse_cli(["--target", "x86_64-linux-air"], xal_default_cli_opts())
                if (not al_num_eq(w_far_bl, 2483027972)):
                    return ("a64 veneer bl mismatch: " + str(w_far_bl))
                elif (not al_num_eq(w_far_b, 335544323)):
                    return ("a64 veneer b mismatch: " + str(w_far_b))
                elif (not al_num_eq(w_near_bl, 2483027974)):
                    return ("a64 near direct bl mismatch: " + str(w_near_bl))
                elif (not (al_num_eq(v0, exp_v0) and
                    al_num_eq(v1, exp_v1) and
                    al_num_eq(v2, exp_v2) and
                    al_num_eq(v3, exp_v3))):
                    return "a64 x16 veneer instruction words mismatch"
                elif (not al_num_eq(xal_read_u64_at(elf, al_wrap((64 + 32))), 316)):
                    return "a64 veneer island codeend / deduplication mismatch"
                elif al_equal(k_x64, k_a64):
                    return "cache key collided between x86_64-linux and aarch64-linux"
                elif al_equal(xal_plan_file_name_for("x86_64-linux"), xal_plan_file_name_for("aarch64-linux")):
                    return "plan file name collided across targets"
                elif al_equal(xal_sig_file_name_for("x86_64-linux"), xal_sig_file_name_for("aarch64-linux")):
                    return "sig file name collided across targets"
                elif al_equal(xal_manifest_key(k_x64, fake_fs), xal_manifest_key(k_a64, fake_fs)):
                    return "manifest key collided across targets"
                elif (al_truthy(cli_err1) or (not al_equal(al_at(cli_a64, 8), "aarch64-linux"))):
                    return "alien-link --target arm64-linux normalization failed"
                elif (cli_err2 is None):
                    return "alien-link invalid --target was not rejected"
                elif (cli_err3 is None):
                    return "alien-link --backend was not rejected"
                elif (cli_err4 is None):
                    return "alien-link --target x86_64-linux-air was not rejected"
                else:
                    return None

# Self-test verifying forward AArch64 veneer island placement and rejection of invalid ADR21 templates or rd=31.
# !caps: (!fs !exec !actors !try)
def xal_st_a64_fwd_veneer_and_guards():
    thresh = 128
    f0_b = bytes_concat([bytes_u32(2483027968), bytes_u32(3596551104), bytes_u32(3573751839), bytes_u32(3573751839)])
    q_f0 = xal_build_obj_arch("_runtime", None, True, f0_b, [cons("_start", 0)], [cons(0, "target_in_obj2")], "", None, "", None, "", None, None, None, True)
    f1_b = xal_repeat_chunk(bytes_u32(3596551104), 40, None)
    q_f1 = xal_build_obj_arch("o_mid_", None, None, f1_b, None, None, "", None, "", None, "", None, None, None, True)
    f2_b = xal_repeat_chunk(bytes_u32(3596551104), 4, None)
    q_f2 = xal_build_obj_arch("o_end_", None, None, f2_b, [cons("target_in_obj2", 0)], None, "", None, "", None, "", None, None, None, True)
    td, td_err = xal_mktemp_dir("xa_a64_fwdven")
    if al_truthy(td_err):
        return td_err
    else:
        elf_path = xal_path_join(td, "a64_fwd.elf")
        _st, ferr = xal_link_xao_objects_with_thresh([q_f0, q_f1, q_f2], elf_path, 65536, 1, thresh)
        if al_truthy(ferr):
            xal_rm_temp_dir(td)
            return ("a64 forward veneer link failed: " + ferr)
        else:
            elf = read_file(elf_path)
            xal_rm_temp_dir(td)
            pc = 4194480
            veneer_va = 4194496
            obj1_va = 4194512
            tva = 4194672
            init_end_va = 4194704
            w_bl = xal_read_u32_at(elf, 176)
            v0 = xal_read_u32_at(elf, 192)
            v1 = xal_read_u32_at(elf, 196)
            v2 = xal_read_u32_at(elf, 200)
            v3 = xal_read_u32_at(elf, 204)
            exp_v0 = (3531603984 | al_wrap(((tva & 65535) << 5)))
            exp_v1 = (4070572048 | al_wrap((((tva >> 16) & 65535) << 5)))
            exp_v2 = (4072669200 | al_wrap((((tva >> 32) & 65535) << 5)))
            exp_v3 = 3592356352
            bad_nop_txt = bytes_concat(
                [
                    "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
                    "TEXT_LEN 8\nTEXT_HEX 1f2003d51f2003d5\n",
                    "TEXT_DEF _start 0\nTEXT_REL_A64_ADR21 0 rt_c\n",
                    "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0100000000000000\n",
                    "CDATA_DEF rt_c 0\nEND\n"
                ]
            )
            bad_xzr_txt = bytes_concat(
                [
                    "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
                    "TEXT_LEN 8\nTEXT_HEX 1f000090ff030091\n",
                    "TEXT_DEF _start 0\nTEXT_REL_A64_ADR21 0 rt_c\n",
                    "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0100000000000000\n",
                    "CDATA_DEF rt_c 0\nEND\n"
                ]
            )
            rtag_bad = xa_try((lambda : xal_a64_rel_tag(4)))
            onop, _e1 = xal_parse_xao1(bad_nop_txt)
            oxzr, _e2 = xal_parse_xao1(bad_xzr_txt)
            _sn, err_nop = xal_link_xao_objects([onop], "/dev/null", 65536, 1)
            _sx, err_xzr = xal_link_xao_objects([oxzr], "/dev/null", 65536, 1)
            if ((al_wrap((tva - pc)) < thresh) or (al_wrap((init_end_va - pc)) <= thresh)):
                return "a64 forward veneer test geometry invalid"
            elif ((veneer_va >= obj1_va) or (al_wrap((veneer_va - pc)) >= thresh)):
                return "a64 forward veneer placement invalid"
            elif (not al_num_eq(w_bl, 2483027972)):
                return ("a64 forward veneer bl mismatch: " + str(w_bl))
            elif (not (al_num_eq(v0, exp_v0) and
                al_num_eq(v1, exp_v1) and
                al_num_eq(v2, exp_v2) and
                al_num_eq(v3, exp_v3))):
                return "a64 forward veneer x16 words mismatch"
            elif ((err_nop is None) or (string_find(err_nop, "invalid AArch64 ADR21 template or rd=31", 0) < 0)):
                return "a64 ADR21 NOP;NOP template was not rejected"
            elif ((err_xzr is None) or (string_find(err_xzr, "invalid AArch64 ADR21 template or rd=31", 0) < 0)):
                return "a64 ADR21 rd=31 (XZR/SP) was not rejected"
            elif (not (al_equal(xal_norm_target("arm64-linux"), "aarch64-linux") and
                al_equal(xal_norm_target("x86-64-linux"), "x86_64-linux") and
                (xal_norm_target("riscv64-linux") is None))):
                return "xal-norm-target failed"
            elif (not al_eq(al_at(rtag_bad, 0), sym("err"))):
                return "xal-a64-rel-tag accepted invalid kind 4"
            else:
                return None

# Self-test verifying xa_init_* -> rt_freeze_const_globals -> xa_top_* startup ordering on x86-64 and AArch64.
def xal_st_init_freeze_top_order():
    x_rt = xal_build_obj("_runtime", None, True, xal_bytes_of([195, 195]), [cons("_start", 0), cons("rt_freeze_const_globals", 1)], None, "", None, "", None, "", None, None, None)
    x_u1 = xal_build_obj("u1", "xa_init_u1", None, xal_bytes_of([195]), [cons("xa_init_u1", 0)], None, "", None, "", None, "", None, None, None)
    x_u2 = xal_build_obj("u2", "xa_init_u2", None, xal_bytes_of([195, 195]), [cons("xa_init_u2", 0), cons("xa_top_u2", 1)], None, "", None, "", None, "", None, None, None)
    x_u3 = xal_build_obj("u3", "xa_init_u3", None, xal_bytes_of([195, 195]), [cons("xa_init_u3", 0), cons("xa_top_u3", 1)], None, "", None, "", None, "", None, None, None)
    a_ret = bytes_u32(3596551104)
    a_ret2 = bytes_concat([a_ret, a_ret])
    a_rt = xal_build_obj_arch("_runtime", None, True, a_ret2, [cons("_start", 0), cons("rt_freeze_const_globals", 4)], None, "", None, "", None, "", None, None, None, True)
    a_u1 = xal_build_obj_arch("u1", "xa_init_u1", None, a_ret, [cons("xa_init_u1", 0)], None, "", None, "", None, "", None, None, None, True)
    a_u2 = xal_build_obj_arch("u2", "xa_init_u2", None, a_ret2, [cons("xa_init_u2", 0), cons("xa_top_u2", 4)], None, "", None, "", None, "", None, None, None, True)
    a_u3 = xal_build_obj_arch("u3", "xa_init_u3", None, a_ret2, [cons("xa_init_u3", 0), cons("xa_top_u3", 4)], None, "", None, "", None, "", None, None, None, True)
    exp_full = ["xa_init_u1", "xa_init_u2", "xa_init_u3", "rt_freeze_const_globals", "xa_top_u2", "xa_top_u3"]
    exp_notop = ["xa_init_u1"]
    exp_nofreeze = ["xa_init_u2", "xa_top_u2"]
    tx1 = xal_p1_layout_text(xal_idx_list([x_rt, x_u1, x_u2, x_u3], 0, None), None, 134217728)
    tx2 = xal_p1_layout_text(xal_idx_list([x_rt, x_u1], 0, None), None, 134217728)
    tx3 = xal_p1_layout_text(xal_idx_list([x_u2], 0, None), None, 134217728)
    ta1 = xal_p1_layout_text(xal_idx_list([a_rt, a_u1, a_u2, a_u3], 0, None), True, 134217728)
    ta2 = xal_p1_layout_text(xal_idx_list([a_rt, a_u1], 0, None), True, 134217728)
    ta3 = xal_p1_layout_text(xal_idx_list([a_u2], 0, None), True, 134217728)
    if (al_truthy(al_at(tx1, 12)) or (not al_equal(al_at(tx1, 1), exp_full))):
        return "x64 init/freeze/top ordering mismatch"
    elif (al_truthy(al_at(tx2, 12)) or (not al_equal(al_at(tx2, 1), exp_notop))):
        return "x64 no-top init list mismatch"
    elif (al_truthy(al_at(tx3, 12)) or (not al_equal(al_at(tx3, 1), exp_nofreeze))):
        return "x64 no-freeze init/top list mismatch"
    elif (al_truthy(al_at(ta1, 12)) or (not al_equal(al_at(ta1, 1), exp_full))):
        return "a64 init/freeze/top ordering mismatch"
    elif (al_truthy(al_at(ta2, 12)) or (not al_equal(al_at(ta2, 1), exp_notop))):
        return "a64 no-top init list mismatch"
    elif (al_truthy(al_at(ta3, 12)) or (not al_equal(al_at(ta3, 1), exp_nofreeze))):
        return "a64 no-freeze init/top list mismatch"
    else:
        return None

# Verify a linked ELF64's xa_exports_table + BTBL + barrier layout at file offset exp-off for one architecture.
def xal_st_check_btbl_elf(elf: str, exp_off: int, cva: int, rt_va: int, obj_bar_va: int, tag: str):
    e0_cstr = xal_read_u64_at(elf, exp_off)
    e0_clo = xal_read_u64_at(elf, al_wrap((exp_off + 8)))
    e0_ar = xal_read_u64_at(elf, al_wrap((exp_off + 16)))
    t0_q0 = xal_read_u64_at(elf, al_wrap((exp_off + 24)))
    t0_q1 = xal_read_u64_at(elf, al_wrap((exp_off + 32)))
    t0_q2 = xal_read_u64_at(elf, al_wrap((exp_off + 40)))
    b0_q0 = xal_read_u64_at(elf, al_wrap((exp_off + 48)))
    b0_q1 = xal_read_u64_at(elf, al_wrap((exp_off + 56)))
    b0_q2 = xal_read_u64_at(elf, al_wrap((exp_off + 64)))
    b1_cstr = xal_read_u64_at(elf, al_wrap((exp_off + 72)))
    b1_clo = xal_read_u64_at(elf, al_wrap((exp_off + 80)))
    b2_cstr = xal_read_u64_at(elf, al_wrap((exp_off + 96)))
    b2_clo = xal_read_u64_at(elf, al_wrap((exp_off + 104)))
    b3_cstr = xal_read_u64_at(elf, al_wrap((exp_off + 120)))
    b3_clo = xal_read_u64_at(elf, al_wrap((exp_off + 128)))
    b4_q0 = xal_read_u64_at(elf, al_wrap((exp_off + 144)))
    b4_q1 = xal_read_u64_at(elf, al_wrap((exp_off + 152)))
    b4_q2 = xal_read_u64_at(elf, al_wrap((exp_off + 160)))
    end_q0 = xal_read_u64_at(elf, al_wrap((exp_off + 168)))
    end_q1 = xal_read_u64_at(elf, al_wrap((exp_off + 176)))
    end_q2 = xal_read_u64_at(elf, al_wrap((exp_off + 184)))
    if (not (al_num_eq(e0_cstr, al_wrap((cva + 72))) and al_num_eq(e0_clo, cva) and al_num_eq(e0_ar, 1))):
        return (tag + ": public export entry mismatch")
    elif (not (al_num_eq(t0_q0, 0) and al_num_eq(t0_q1, 1112817986) and al_num_eq(t0_q2, 0))):
        return (tag + ": BTBL sentinel terminator mismatch")
    elif (not (al_num_eq(b0_q0, 1) and al_num_eq(b0_q1, 0) and al_num_eq(b0_q2, rt_va))):
        return (tag + ": runtime barrier entry mismatch")
    elif (not (al_num_eq(b1_cstr, al_wrap((cva + 72))) and al_num_eq(b1_clo, cva))):
        return (tag + ": BTBL public entry mismatch")
    elif (not (al_num_eq(b2_cstr, al_wrap((cva + 80))) and al_num_eq(b2_clo, al_wrap((cva + 24))))):
        return (tag + ": BTBL private def- entry mismatch")
    elif (not (al_num_eq(b3_cstr, al_wrap((cva + 80))) and al_num_eq(b3_clo, al_wrap((cva + 48))))):
        return (tag + ": BTBL lifted-lambda entry mismatch")
    elif (not (al_num_eq(b4_q0, 1) and al_num_eq(b4_q1, 0) and al_num_eq(b4_q2, obj_bar_va))):
        return (tag + ": object non-user barrier entry mismatch")
    elif (not (al_num_eq(end_q0, 0) and al_num_eq(end_q1, 0) and al_num_eq(end_q2, 0))):
        return (tag + ": BTBL trailing zero terminator mismatch")
    else:
        return None

# Verify M1/M2 short-closure (< 16B) guards across XAO1 parse, lazy xclo:* link, binary XAO7 EXPORT, and valid slow BTBL.
# !caps: (!fs !exec !actors !try)
def xal_st_btbl_short_clo_guards(rx1: list[Any]):
    _s1, es1 = xal_parse_xao1("XAO1 o_l_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:f 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF xclo:f 0\nCDATA_DEF o_l_xen_1 0\nEXPORT f xclo:f o_l_xen_1 0\nEND\n")
    _s2, es2 = xal_parse_xao1("XAO1 o_l_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:f 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF xclo:f 0\nCDATA_DEF o_l_xen_1 0\nBTBL xclo:f o_l_xen_1\nEND\n")
    _s3, es3 = xal_parse_xao1("XAO1 o_g_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:g 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6700000000000000\nCDATA_DEF glob_clo 0\nCDATA_DEF glob_str 0\nBTBL glob_clo glob_str\nEND\n")
    oa_short, eoa_s = xal_parse_xao1("XAO1 o_a_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nCDATA_DEF xclo:short_f 0\nEND\n")
    ob_short, eob_s = xal_parse_xao1("XAO1 o_b_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF o_b_xen_1 0\nBTBL xclo:short_f o_b_xen_1\nEND\n")
    oa_ok, eoa_ok = xal_parse_xao1("XAO1 o_a_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 24\nCDATA_HEX 000000000000000000000000000000000000000000000000\nCDATA_DEF xclo:ext_f 0\nEND\n")
    ob_ok, eob_ok = xal_parse_xao1("XAO1 o_b_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF o_b_xen_1 0\nBTBL xclo:ext_f o_b_xen_1\nEND\n")
    if (es1 is None):
        return "short local EXPORT closure (< 16B) was not rejected at parse time"
    elif (es2 is None):
        return "short local BTBL xclo closure (< 16B) was not rejected at parse time"
    elif (es3 is None):
        return "short local BTBL global closure (< 16B) was not rejected at parse time"
    elif (al_truthy(eoa_s) or al_truthy(eob_s) or al_truthy(eoa_ok) or al_truthy(eob_ok)):
        return ("cross-object BTBL fixture parse failed: " + (
            eoa_s
            if al_truthy(eoa_s)
            else (eob_s if al_truthy(eob_s) else (eoa_ok if al_truthy(eoa_ok) else eob_ok))
        ))
    else:
        xshort_res = xa_try((lambda : xal_link_xao_objects([rx1, oa_short, ob_short], "/dev/null", 65536, 1)))
        bad_exp_bin = bytes_concat([bytes_u32(1), "f", bytes_u32(16), bytes_u32(0), bytes_u32(0)])
        ok_bt_bin = bytes_concat([bytes_u32(0), bytes_u32(0)])
        ob_bin_base = map_put(map_put(map_put(xal_build_obj_full("o_x_", None, None, xal_bytes_of([195]), None, None, "", None, "", None, xal_zeros(24), None, None, None, None, None, None), 14, bad_exp_bin), 23, ok_bt_bin), 24, 1)
        bin_exp_res = xa_try((lambda : xal_link_xao_objects([rx1, ob_bin_base], "/dev/null", 65536, 1)))
        if (not al_eq(al_at(xshort_res, 0), sym("err"))):
            return "cross-object 8B lazy xclo:* BTBL target was not rejected at link time"
        elif (not al_eq(al_at(bin_exp_res, 0), sym("err"))):
            return "binary XAO7 8B local EXPORT closure alongside BTBL was not rejected at link time"
        else:
            td, td_err = xal_mktemp_dir("xa_btbl_slow")
            if al_truthy(td_err):
                return td_err
            else:
                elf_p = xal_path_join(td, "slow_bt.elf")
                _st, sl_err = xal_link_xao_objects([rx1, oa_ok, ob_ok], elf_p, 65536, 1)
                xal_rm_temp_dir(td)
                if al_truthy(sl_err):
                    return ("valid cross-object lazy xclo:* BTBL slow link failed: " + sl_err)
                else:
                    return None

# Self-test verifying XAO7 BTBL + USER_TEXT_END round-trips, stale XAO6 rejection, and x86-64/AArch64 ELF64 BTBL layouts.
# !caps: (!fs !exec !actors !try)
def xal_st_btbl_and_xao7():
    cdata_hex = xal_hex_encode(bytes_concat([xal_zeros(72), "pub", xal_zeros(5), "prv", xal_zeros(5)]))
    rt_x64_txt = "XAO1 _runtime\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUSER_TEXT_END 0\nEND\n"
    o_x64_txt = bytes_concat(
        [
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
    )
    rt_a64_txt = "XAO1 _runtime\nARCH aarch64\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c0035fd6\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUSER_TEXT_END 0\nEND\n"
    o_a64_txt = bytes_concat(
        [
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
    )
    stale_xao6 = bytes_concat(["XAO6", xal_zeros(88)])
    dec_stale = xa_try((lambda : xal_decode_xao2(stale_xao6)))
    trunc_bt = bytes_concat(["XAO7", xal_zeros(80), bytes_u32(4), bytes_u32(4294967295), bytes_u32(0)])
    dec_trunc_bt = xa_try((lambda : xal_decode_xao2(trunc_bt)))
    if (not al_eq(al_at(dec_stale, 0), sym("err"))):
        return "stale XAO6 magic was not rejected by XAO7 decoder"
    elif (not al_eq(al_at(dec_trunc_bt, 0), sym("err"))):
        return "truncated XAO7 btbl section was not rejected by decoder"
    else:
        _bad1, eb1 = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nUSER_TEXT_END 1\nUSER_TEXT_END 2\nEND\n")
        _bad2, eb2 = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nUSER_TEXT_END 8\nEND\n")
        _bad3, eb3 = xal_parse_xao1("XAO1 o_b_\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX c0035fd6\nUSER_TEXT_END 2\nEND\n")
        _bad4, eb4 = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 1\nTEXT_HEX c3\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nBTBL @cdata+999 @cdata+0\nEND\n")
        _bad5, eb5 = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 1\nTEXT_HEX c3\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nEXPORT f @cdata+4 @cdata+0 0\nEND\n")
        if (eb1 is None):
            return "duplicate USER_TEXT_END was not rejected"
        elif (eb2 is None):
            return "out-of-bounds USER_TEXT_END was not rejected"
        elif (eb3 is None):
            return "unaligned AArch64 USER_TEXT_END was not rejected"
        elif (eb4 is None):
            return "out-of-bounds BTBL @cdata offset was not rejected"
        elif ((eb5 is None) or (string_find(eb5, "EXPORT @cdata offset out of range", 0) < 0)):
            return "out-of-bounds EXPORT @cdata offset was not rejected"
        else:
            rx1, er1 = xal_parse_xao1(rt_x64_txt)
            ox1, eo1 = xal_parse_xao1(o_x64_txt)
            ra1, era1 = xal_parse_xao1(rt_a64_txt)
            oa1, eoa1 = xal_parse_xao1(o_a64_txt)
            if (al_truthy(er1) or al_truthy(eo1) or al_truthy(era1) or al_truthy(eoa1)):
                return ("btbl XAO1 parse failed: " + (er1 if al_truthy(er1) else (eo1 if al_truthy(eo1) else (era1 if al_truthy(era1) else eoa1))))
            else:
                gerr = xal_st_btbl_short_clo_guards(rx1)
                if al_truthy(gerr):
                    return gerr
                else:
                    ex1 = xal_encode_xao2(ox1)
                    ea1 = xal_encode_xao2(oa1)
                    dx1, edx1 = xal_decode_xao2(ex1)
                    da1, eda1 = xal_decode_xao2(ea1)
                    if (al_truthy(edx1) or al_truthy(eda1)):
                        return ("btbl XAO7 decode failed: " + (edx1 if al_truthy(edx1) else eda1))
                    elif ((not al_truthy(string_eq_at(ex1, 0, "XAO7"))) or (not al_truthy(string_eq_at(ea1, 0, "XAO7")))):
                        return "XAO7 magic missing from encoded object"
                    elif ((not al_num_eq(al_len(dx1), 25)) or
                        (not al_num_eq(al_at(dx1, 24), 12)) or
                        al_num_eq(al_len(al_at(dx1, 23)), 0)):
                        return "x86-64 XAO7 BTBL/USER_TEXT_END decode mismatch"
                    elif ((not al_num_eq(al_len(da1), 25)) or
                        (not al_num_eq(al_at(da1, 24), 12)) or
                        al_num_eq(al_len(al_at(da1, 23)), 0)):
                        return "a64 XAO7 BTBL/USER_TEXT_END decode mismatch"
                    else:
                        sx1 = xal_serialize_xao1(dx1)
                        sa1 = xal_serialize_xao1(da1)
                        if ((string_find(sx1, "BTBL @cdata+24 @cdata+80\n", 0) < 0) or
                            (string_find(sx1, "USER_TEXT_END 12\n", 0) < 0) or
                            (string_find(sa1, "BTBL @cdata+48 @cdata+80\n", 0) < 0) or
                            (string_find(sa1, "USER_TEXT_END 12\n", 0) < 0)):
                            return "XAO1 serializer missing BTBL or USER_TEXT_END lines"
                        else:
                            rx2, _er2 = xal_parse_xao1(xal_serialize_xao1(rx1))
                            ox2, eo2 = xal_parse_xao1(sx1)
                            ra2, _era2 = xal_parse_xao1(xal_serialize_xao1(ra1))
                            oa2, eoa2 = xal_parse_xao1(sa1)
                            if (al_truthy(eo2) or al_truthy(eoa2)):
                                return ("btbl XAO1 round-trip parse failed: " + (eo2 if al_truthy(eo2) else eoa2))
                            else:
                                td, td_err = xal_mktemp_dir("xa_btbl_test")
                                if al_truthy(td_err):
                                    return td_err
                                else:
                                    elf_x64 = xal_path_join(td, "bt_x64.elf")
                                    elf_a64 = xal_path_join(td, "bt_a64.elf")
                                    _s1, l1 = xal_link_xao_objects([rx2, ox2], elf_x64, 65536, 1)
                                    _s2, l2 = xal_link_xao_objects([ra2, oa2], elf_a64, 65536, 1)
                                    if (al_truthy(l1) or al_truthy(l2)):
                                        xal_rm_temp_dir(td)
                                        return ("btbl link failed: " + (l1 if al_truthy(l1) else l2))
                                    else:
                                        bx = read_file(elf_x64)
                                        ba = read_file(elf_a64)
                                        xal_rm_temp_dir(td)
                                        cx = xal_st_check_btbl_elf(bx, 4184, 4198400, 4194480, 4194508, "x86-64 btbl")
                                        if al_truthy(cx):
                                            return cx
                                        else:
                                            return xal_st_check_btbl_elf(ba, 65624, 4259840, 4194480, 4194508, "a64 btbl")

# A nonzero .text slice bias must not change branch PCs or local target bases on either architecture.
def xal_st_reloc_slice_bias():
    tb = xal_zeros(16)
    base = 4194304
    bvas = [base, 0, 0, 0]
    vas = bytes_u64(al_wrap((base + 32)))
    tr = bytes_concat([bytes_u32(0), bytes_u32(0), bytes_u32(8), bytes_u32(2147483648)])
    x64 = xal_patch_job_text(tb, tr, 0, 16, 0, bvas, vas, None, "bias")
    a64_cfg = [None, 134217728]
    a64 = xal_patch_job_text(tb, tr, 0, 16, 0, bvas, vas, a64_cfg, "bias")
    xb = xal_patch_job_text(al_sub(tb, 8, 16), al_sub(tr, 8, 16), 0, 8, 8, bvas, vas, None, "bias")
    ab = xal_patch_job_text(al_sub(tb, 8, 16), al_sub(tr, 8, 16), 0, 8, 8, bvas, vas, a64_cfg, "bias")
    xo = xal_patch_job_text(al_sub(tb, 8, 16), al_sub(tr, 0, 8), 0, 8, 8, bvas, vas, None, "bias")
    ao = xal_patch_job_text(al_sub(tb, 8, 16), al_sub(tr, 0, 8), 0, 8, 8, bvas, vas, a64_cfg, "bias")
    if (al_truthy(al_at(x64, 1)) or
        al_truthy(al_at(a64, 1)) or
        al_truthy(al_at(xb, 1)) or
        al_truthy(al_at(ab, 1))):
        return "Relocation slice patch failed"
    elif (not al_equal(al_at(xb, 0), al_sub((al_at(x64, 0)), 8, 16))):
        return "x86-64 relocation slice changed PC displacement"
    elif (not al_equal(al_at(ab, 0), al_sub((al_at(a64, 0)), 8, 16))):
        return "AArch64 relocation slice changed PC displacement"
    elif (not (al_truthy(al_at(xo, 1)) and al_truthy(al_at(ao, 1)))):
        return "Relocation before the slice was not rejected"
    else:
        return None

# Check local BTBL boundary offsets and both orders of mixed local/external fields.
def xal_st_btbl_framing():
    clo = bytes_u32(0)
    name = bytes_u32(15)
    ext = (bytes_u32(4294967295) + bytes_u32(1) + "n")
    local = (clo + name)
    ext_first = (ext + name + local)
    ext_last = (local + clo + ext)
    if (not al_truthy(xal_validate_btbl_bin(local, 0, 8, 16))):
        return "Local BTBL boundary offsets were rejected"
    elif (al_truthy(xal_validate_btbl_bin(local, 0, 8, 15)) or
        al_truthy(xal_validate_btbl_bin((clo + bytes_u32(16)), 0, 8, 16)) or
        al_truthy(xal_validate_btbl_bin(local, 0, 7, 16))):
        return "Invalid local BTBL framing or offset was accepted"
    elif (not (al_truthy(xal_validate_btbl_bin(ext_first, 0, al_len(ext_first), 16)) and
        al_truthy(xal_validate_btbl_bin(ext_last, 0, al_len(ext_last), 16)))):
        return "Mixed local/external BTBL framing was rejected"
    elif al_truthy(xal_validate_btbl_bin(ext_last, 0, al_wrap((al_len(ext_last) - 1)), 16)):
        return "Truncated external BTBL field was accepted"
    else:
        return None

# Run all AArch64, init-freeze-top, and XAO7/BTBL linker self-test suites in sequence.
# !caps: (!fs !exec !actors !try)
def xal_st_a64_tests():
    e0 = al_or(
        xal_st_reloc_slice_bias(),
        lambda: al_or(xal_st_btbl_framing(), lambda: xal_st_init_freeze_top_order())
    )
    e1 = (e0 if al_truthy(e0) else xal_st_a64_xao6_and_parse())
    e2 = (e1 if al_truthy(e1) else xal_st_a64_link_and_relocs())
    e3 = (e2 if al_truthy(e2) else xal_st_a64_veneer_and_guards())
    e4 = (e3 if al_truthy(e3) else xal_st_a64_fwd_veneer_and_guards())
    if al_truthy(e4):
        return e4
    else:
        return xal_st_btbl_and_xao7()

# Write fixture units and return a manifest in source order.
# !caps: (!io !fs)
def xal_st_xif_write_units(td: str, sources: XalStrList, i: int, paths: XalStrList) -> XalStrList:
    if (sources is None):
        return reverse(paths)
    else:
        path = xal_path_join(td, ("unit-" + str(i) + ".aln"))
        _w = bytes_write_file(head(sources), path, 384)
        return xal_st_xif_write_units(td, tail(sources), al_wrap((i + 1)), cons((path + "\n"), paths))

# Run one manifest through each target and check the value `main` prints or the specific build error. An
# aarch64-linux binary runs under `qemu`; with `qemu` "" it is only built (the caller reports the run as [SKIP]).
# !caps: (!io !fs !exec !actors !try)
def xal_st_xif_backends(td: str, comp: str, man: str, targets: XalStrList, want: str, bad: bool, qemu: str):
    if (targets is None):
        return None
    else:
        target = head(targets)
        a64 = al_equal(target, "aarch64-linux")
        out = xal_path_join(td, (target + ".elf"))
        cache = xal_path_join(td, ("cache-" + target))
        _stats, err = xal_build_manifest_target(man, out, comp, cache, cons(0, 180224), target)
        problem = ((
            None
            if (al_truthy(err) and (string_find(err, want, 0) >= 0))
            else ("expected " + want + ", got " + (err if al_truthy(err) else "success"))
        ) if al_truthy(bad) else (err if al_truthy(err) else (None if (al_truthy(a64) and al_equal(qemu, "")) else (
            lambda r:
                (
                    None
                    if (al_num_eq(head(r), 0) and al_equal(head(tail(r)), (want + "\n")))
                    else ("expected " + want + ", got " + head(tail(r)) + nth(2, r))
                )
        )(sys_exec(([qemu, out, "--call", "main"] if al_truthy(a64) else [out, "--call", "main"]), "")))))
        if al_truthy(problem):
            return (target + ": " + problem)
        else:
            return xal_st_xif_backends(td, comp, man, tail(targets), want, bad, qemu)

# Exercise the real XIF1/XAO7 stages in an isolated manifest and cache on `targets` (AArch64 runs under `qemu`).
# !caps: (!io !fs !exec !actors !try)
def xal_st_xif_build_on(comp: str, label: str, sources: XalStrList, want: str, bad: bool, targets: XalStrList, qemu: str):
    td, temp_err = xal_mktemp_dir("xa_xif_test")
    if al_truthy(temp_err):
        return temp_err
    else:
        man = xal_path_join(td, "test.manifest")
        paths = xal_st_xif_write_units(td, sources, 0, None)
        _w = bytes_write_file(bytes_concat(paths), man, 384)
        problem = xal_st_xif_backends(td, comp, man, targets, want, bad, qemu)
        xal_rm_temp_dir(td)
        if al_truthy(problem):
            return (label + ": " + problem)
        else:
            return None

# Exercise the real XIF1/XAO7 stages in an isolated manifest and cache on x86-64 AIR.
# !caps: (!io !fs !exec !actors !try)
def xal_st_xif_build(comp: str, label: str, sources: XalStrList, want: str, bad: bool):
    return xal_st_xif_build_on(comp, label, sources, want, bad, ["x86_64-linux"], "")

# First executable regular file `nm` in `dirs` (the system bin dirs `sys-exec` resolves bare names in), or "".
# !caps: !fs-ro
def xal_st_which_in(nm: str, dirs: XalStrList) -> str:
    if (dirs is None):
        return ""
    else:
        p = (head(dirs) + "/" + nm)
        st = sys_stat(p)
        if (al_truthy(st) and (not al_truthy(nth(3, st))) and (not al_num_eq((nth(2, st) & 73), 0))):
            return p
        else:
            return xal_st_which_in(nm, tail(dirs))

# Probe `$HOME/.local/bin/<nm>` for an optional tool only when it and that directory are owned by the user and not
# group- (unless the user's own group) or world-writable; "" otherwise.
# !caps: !exec
def xal_st_which_local(nm: str) -> str:
    sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac"
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", nm], "")
    if al_num_eq(head(ex), 0):
        return head(tail(ex))
    else:
        return ""

# Absolute path of optional tool `nm` in the system bin dirs, else a safe `$HOME/.local/bin` entry; "" when absent.
# !caps: (!fs-ro !exec)
def xal_st_which(nm: str) -> str:
    p = xal_st_which_in(nm, ["/usr/bin", "/bin", "/usr/local/bin"])
    if al_equal(p, ""):
        return xal_st_which_local(nm)
    else:
        return p

# Locate qemu-aarch64 (else qemu-aarch64-static) to run the AArch64 XIF self-test binaries; "" when absent.
# !caps: (!fs-ro !exec)
def xal_st_find_qemu() -> str:
    q = xal_st_which("qemu-aarch64")
    if al_equal(q, ""):
        return xal_st_which("qemu-aarch64-static")
    else:
        return q

# Cover provisional fields, late Wave-2 activation, reserved twin defs/structs/ADTs/macros, and module flattening.
# !caps: (!io !fs !exec !actors !try)
def xal_st_xif_resolution(comp: str):
    return al_or(
        xal_st_xif_build(comp, "cross-unit fields", [
            "(type (Id a) a) (struct (Box a) (val a)) (data (Opt a) None (Some (val a)))",
            "(struct Pt (x (Id f64))) (struct Hold (b (Box i64))) (data Wrap (W (x (Opt i64))) Empty)\n         (def mk () (list (pt-x (make-pt 1.5)) (box-val (hold-b (make-hold (make-box 42))))))\n         (def wrap () -> Wrap (W (Some 24)))",
            "(def main () (list (mk) (match (wrap) ((W (Some n)) n) (_ 0))))"
        ], "((1.5 42) 24)", None),
        lambda: al_or(
            xal_st_xif_build(comp, "undefined generic field", ["(struct Hold (b (Missing i64)))", "(def main () 42)"], "unknown parameterized type missing", True),
            lambda: al_or(
                xal_st_xif_build(comp, "wrong sibling type arity", ["(struct (Box a) (val a))", "(struct Hold (b (Box i64 str))) (def main () 42)"], "Type box expects 1 type argument, got 2", True),
                lambda: al_or(
                    xal_st_xif_build(comp, "caller-owned Wave-2 alias", [
                        "(def get-k ((m MyMap)) -> i64 (map-get-or m \"k\" 0))",
                        "(type MyMap (map str i64)) (def dyn-list () -> any (list 42))\n         (def take-str ((s str)) -> i64 (string-length s))\n         (def main () -> i64\n           (let ((xs (dyn-list)) (n (get-k (map \"k\" 7))))\n             (+ n (if (and (pairp xs) (stringp (car xs))) (take-str (car xs)) 0))))"
                    ], "7", None),
                    lambda: al_or(
                        xal_st_xif_build(comp, "reserved parser twin", ["(def xa-std-parse-lisp-try (s) nil)", "(def main () 42)"], "Reserved internal name: xa-std-parse-lisp-try", True),
                        lambda: al_or(
                            xal_st_xif_build(comp, "reserved parser twin via data", [
                                "(data Fake (xa-std-parse-lisp-try (x any)))",
                                "(def main () !try (xa-std-parse-lisp-try \"(+ 1 2)\"))"
                            ], "Reserved internal name: xa-std-parse-lisp-try", True),
                            lambda: al_or(
                                xal_st_xif_build(comp, "reserved pvec len via data", ["(data Fake (xa-pvec-len (x any)))", "(def main () (xa-pvec-len (pvec-empty)))"], "Reserved internal name: xa-pvec-len", True),
                                lambda: al_or(
                                    xal_st_xif_build(comp, "reserved pvec pred via struct", ["(struct xa-pvec-ok (v i64))", "(def main () (xa-pvec-ok-p (pvec-empty)))"], "Reserved internal name: xa-pvec-ok-p", True),
                                    lambda: al_or(
                                        xal_st_xif_build(comp, "reserved pvec acc via struct", ["(struct xa-pvec (len i64) (ref i64))", "(def main () (xa-pvec-len (pvec-empty)))"], "Reserved internal name: xa-pvec-len", True),
                                        lambda: al_or(
                                            xal_st_xif_build(comp, "reserved parser acc via struct", ["(struct xa-std-parse-lisp (try i64))", "(def main () (xa-std-parse-lisp-try \"(+ 1 2)\"))"], "Reserved internal name: xa-std-parse-lisp-try", True),
                                            lambda: al_or(
                                                xal_st_xif_build(comp, "reserved pvec len via defmacro", ["(defmacro xa-pvec-len (x) 999)", "(def main () (xa-pvec-len (pvec-empty)))"], "reserved name", True),
                                                lambda: al_or(
                                                    xal_st_xif_build(comp, "cross-unit macro with mixed-case head", ["(DeFmAcRo inc1 (x) `(+ ,x 1))", "(def main () (inc1 41))"], "42", None),
                                                    lambda: al_or(
                                                        xal_st_xif_build(comp, "cross-unit macro with escaped head", ["(|def\\macro| inc1 (x) `(+ ,x 1))", "(def main () (inc1 41))"], "42", None),
                                                        lambda: al_or(
                                                            xal_st_xif_build(comp, "module field and macro prelude", [
                                                                "(type Real f64)",
                                                                "(module gm (export Wrap make-wrap wrap-x) (struct Wrap (x Real)))",
                                                                "(defmacro real-value () 3.5) (def main () (gm/wrap-x (gm/make-wrap (real-value))))"
                                                            ], "3.5", None),
                                                            lambda: al_or(
                                                                xal_st_xif_build(comp, "module field with outer type and sibling import", [
                                                                    "(type Real f64)",
                                                                    "(module a (export wrap-real) (def wrap-real () 99))\n         (module b (export Wrap make-wrap wrap-x call-a) (import a) (struct Wrap (x Real)) (def call-a () (wrap-real)))",
                                                                    "(def main () (list (b/wrap-x (b/make-wrap 2.5)) (b/call-a)))"
                                                                ], "(2.5 99)", None),
                                                                lambda: al_or(
                                                                    xal_st_xif_build(comp, "genuine 2-field module import collision still rejected", [
                                                                        "(module a (export wrap-real) (def wrap-real () 99))\n         (module b (export Wrap make-wrap wrap-x call-a) (import a) (struct Wrap (x real)) (def call-a () (wrap-real)))",
                                                                        "(def main () (list (b/wrap-x (b/make-wrap 2.5 1)) (b/call-a)))"
                                                                    ], "conflicts with local definition in b", True),
                                                                    lambda: al_or(
                                                                        xal_st_xif_build(comp, "cross-unit effect-poly direct effectful fn arg", [
                                                                            "(module mh (export apply1) (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x)))",
                                                                            "(module mio (export bump-io) (def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1)))",
                                                                            "(def main () -> i64 !io (mh/apply1 mio/bump-io 41))"
                                                                        ], "42", None),
                                                                        lambda: al_or(
                                                                            xal_st_xif_build(comp, "cross-unit effect-poly missing caller cap rejected", [
                                                                                "(module mh (export apply1) (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x)))",
                                                                                "(module mio (export bump-io) (def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1)))",
                                                                                "(def main () -> i64 (mh/apply1 mio/bump-io 41))"
                                                                            ], "requires !io", True),
                                                                            lambda: al_or(
                                                                                xal_st_xif_build(comp, "untyped cross-unit multiple values", [
                                                                                    "(def two () (values 1 2)) (def three (x) (if (> x 0) (values x (+ x 1) (+ x 2)) (values 0 0 0)))\n         (def spin-a (n) (if (= n 0) 'done (spin-b (- n 1))))",
                                                                                    "(def fwd () (two)) (def spin-b (n) (spin-a n))",
                                                                                    "(def main () (list (bind (x y) (two) (list x y)) (bind (x y) (fwd) (list x y)) (bind (a b c) (three 5) (list a b c))\n           (spin-a 1000000)))"
                                                                                ], "((1 2) (1 2) (5 6 7) done)", None),
                                                                                lambda: xal_st_xif_build(comp, "cross-unit &rest packing (bare and typed, direct and apply)", [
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

# Wave-T9C across real units: a unit declaring `(trait ...)` and `(impl ...)` publishes `__xa_trait_meta` and
# `__xa_impl_meta` in its XIF1 interface, so a sibling that declares neither resolves trait-method calls and
# constrained generics against it and links and runs; whole-program impl coherence rejects one `(trait, type)`
# implemented by two units, while the same trait implemented for two types stays legal.
# !caps: (!io !fs !exec !actors !try)
def xal_st_xif_t9c_cross_unit(comp: str):
    trait_u = "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n"
    impl_i64 = "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n"
    impl_str = "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n"
    return al_or(
        xal_st_xif_build(comp, "cross-unit trait call and constrained generic", [
            (trait_u + impl_i64),
            ("(def (mx (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n" + "(def main () -> (list i64) (list (cmp 9 2) (mx 3 8)))\n")
        ], "(7 8)", None),
        lambda: al_or(
            xal_st_xif_build(comp, "cross-unit effect-polymorphic constrained generic", [
                (trait_u + impl_i64),
                ("(def (mx (a Ord) !e) ((x a) (y a)) -> a !e (if (> (cmp x y) 0) x y))\n" + "(def main () -> i64 (mx 7 3))\n")
            ], "7", None),
            lambda: al_or(
                xal_st_xif_build(comp, "one trait implemented for two types across units", [trait_u, impl_i64, impl_str, "(def main () -> (list i64) (list (cmp 9 2) (cmp \"abc\" \"d\")))\n"], "(7 2)", None),
                lambda: xal_st_xif_build(comp, "duplicate cross-unit impl rejected", [
                    trait_u,
                    "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 111))\n",
                    "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 999))\n",
                    "(def main () -> i64 (cmp 1 2))\n"
                ], "duplicate impl of trait", True)
            )
        )
    )

# Whole-program ADT tag bases across units on x86-64 AIR and aarch64-linux (run under `qemu`, built only when ""):
# taa/tguh share hash slot 23117, tab/tgui slot 23118 and tac slot 23119, so later units' isolated bases are pinned to
# the whole-program ones and sibling metas must carry the pinned bases when a pinned unit is refined or compiled.
# !caps: (!io !fs !exec !actors !try)
def xal_st_xif_adt_bases(comp: str, qemu: str):
    tgts = ["x86_64-linux", "aarch64-linux"]
    return al_or(
        xal_st_xif_build_on(comp, "whole-program ADT tag bases across colliding units", [
            "(data Taa (A1) (A2 (x i64)))",
            "(data Tguh (G1) (G2 (y i64))) (def mk-g2 (n) (G2 n)) (def tg (v) (match v ((G1) 'g1) ((G2 y) (list 'g2 y)) (_ 'other)))",
            "(def ta (v) (match v ((A1) 'a1) ((A2 x) (list 'a2 x)) (_ 'other))) (data Tab (B1) (B2 (z i64)))",
            "(def main () (list (A2 1) (mk-g2 2) (B2 3) (ta (mk-g2 4)) (tg (A2 5)) (tg (B2 6)) (taa-p (mk-g2 7)) (tab-p (B2 8))))"
        ], "(#(1480489 1) #(1480553 2) #(1480617 3) other other other nil t)", None, tgts, qemu),
        lambda: al_or(
            xal_st_xif_build_on(comp, "pinned ADT field naming a sibling isolated at its pinned base", [
                "(data Taa (A1) (A2 (x i64)))",
                "(data Tguh (G1) (G2 (b Tab))) (def tg (v) (match v ((G1) 'g1) ((G2 b) (list 'g2 (tab-p b))) (_ 'other)))",
                "(data Tab (B1) (B2 (z i64)))",
                "(def main () (list (A2 1) (G2 (B2 2)) (B2 3) (tg (G2 (B1))) (tg (B2 4)) (taa-p (G1)) (tguh-p (B1)) (tab-p (G2 (B1)))\n             (match (G2 (B2 5)) ((G2 (B2 z)) z) (_ 0))))"
            ], "(#(1480489 1) #(1480553 #(1480617 2)) #(1480617 3) (g2 t) other nil nil nil 5)", None, tgts, qemu),
            lambda: al_or(
                xal_st_xif_build_on(comp, "pinned ADT field naming a generic sibling", [
                    "(data Taa (A1) (A2 (x i64)))",
                    "(data Tguh (G1) (G2 (b (Tab i64)))) (def tg ((v Tguh)) (match v ((G1) 'g1) ((G2 (B2 z)) (list 'g2 z)) ((G2 b) (list 'g2b (tab-p b)))))",
                    "(data (Tab a) (B1) (B2 (z a)))",
                    "(def main () (list (G2 (B2 2)) (B2 3) (tg (G2 (B2 4))) (tg (G2 (B1))) (tg (G1)) (tab-p (G1)) (tguh-p (B1)) (taa-p (G1))))"
                ], "(#(1480553 #(1480617 2)) #(1480617 3) (g2 4) (g2b t) g1 nil nil nil)", None, tgts, qemu),
                lambda: al_or(
                    xal_st_xif_build_on(comp, "pinned ADT fields naming two siblings isolated at one base", [
                        "(data Taa (A1) (A2 (x i64)))",
                        "(data Tguh (G1) (G2 (y i64)))",
                        "(data Tab (B1 (a Taa) (g Tguh)) (B2)) (def tb (v) (match v ((B1 a g) (list (taa-p a) (tguh-p g) (tguh-p a))) ((B2) 'b2) (_ 'other)))",
                        "(def main () (list (A2 1) (G2 2) (B1 (A1) (G2 3)) (tb (B1 (A2 4) (G1))) (tb (G2 5)) (tb (B2)) (taa-p (G1)) (tguh-p (A1))\n             (match (B1 (A2 6) (G2 7)) ((B1 (A2 x) (G2 y)) (list x y)) (_ 0))))"
                    ], "(#(1480489 1) #(1480553 2) #(1480616 #(1480488) #(1480553 3)) (t t nil) other b2 nil nil (6 7))", None, tgts, qemu),
                    lambda: xal_st_xif_build_on(comp, "mutual and chained colliding ADTs across units", [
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

# Reject malformed/wraparound XAO1 directives, invalid XAO7 headers, malformed XIF1 meta/sig/trigger lines, and non-converging refinement.
# !caps: (!io !fs !exec !actors !try)
def xal_st_r16_malformed():
    _o1, e1 = xal_parse_xao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 -1 foo\nEND\n")
    _o2, e2 = xal_parse_xao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 4294967296 foo\nEND\n")
    _o3, e3 = xal_parse_xao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 -4294967296 foo\nEND\n")
    _o4, e4 = xal_parse_xao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 2 foo\nEND\n")
    _o5, e5 = xal_parse_xao1("XAO1 o1_\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nCDATA_REL64 4294967296 foo\nEND\n")
    _o6, e6 = xal_parse_xao1("XAO1 o1_\nXAO1 o2_\nEND\n")
    _o7, e7 = xal_parse_xao1("XAO1 o1_\nARCH aarch64\nTEXT_LEN 8\nTEXT_HEX 1f2003d51f2003d5\nTEXT_REL_A64_ABS64 1 foo\nEND\n")
    _o8, e8 = xal_parse_xao1("XAO1 o1_\nCDATA_LEN 32\nCDATA_HEX 0000000000000000000000000000000000000000000000000000000000000000\nEXPORT f @cdata+0 @cdata+16 -1\nEND\n")
    _x1, ex1 = xal_decode_xao2_safe(("XAO7" + xal_zeros(88)))
    _x2, ex2 = xal_decode_xao2_safe(bytes_concat(["XAO7", bytes_u32(32), bytes_u32(3), xal_zeros(80), "o1_"]))
    _x3, ex3 = xal_decode_xao2_safe(bytes_concat(["XAO7", bytes_u32(16), bytes_u32(3), bytes_u32(0), bytes_u32(5), xal_zeros(72), "o1_12345"]))
    _i1, ei1 = xal_xif_parse("XIF1\nM (__xa_struct_meta)\n")
    _i2, ei2 = xal_xif_parse("XIF1\nM (__xa_data_meta)\n")
    _i3, ei3 = xal_xif_parse("XIF1\nM (__xa_mod_meta \"m\" (123) () () ())\n")
    _i4, ei4 = xal_xif_parse("XIF1\nS f 1 (def f (x . y) nil)\n")
    _i5, ei5 = xal_xif_parse("XIF1\nS f 99 (def f (x) nil)\n")
    _i6, ei6 = xal_xif_parse("XIF1\nT a\nT b\n")
    _i7, ei7 = xal_xif_parse("XIF1\nM (__xa_data_base \"m0/s\")\n")
    _i8, ei8 = xal_xif_parse("XIF1\nM (__xa_data_base \"m0/s\" 1001)\n")
    _i9, ei9 = xal_xif_parse("XIF1\nM (__xa_data_base \"\" 1000)\n")
    _fp, efp = xal_xif_refine_fp(4, 4, {}, {}, [], None, None, None, None, None, "", "", "", "", None, {}, 1)
    if (al_truthy(e1) and
        al_truthy(e2) and
        al_truthy(e3) and
        al_truthy(e4) and
        al_truthy(e5) and
        al_truthy(e6) and
        al_truthy(e7) and
        al_truthy(e8) and
        al_truthy(ex1) and
        al_truthy(ex2) and
        al_truthy(ex3) and
        al_truthy(ei1) and
        al_truthy(ei2) and
        al_truthy(ei3) and
        al_truthy(ei4) and
        al_truthy(ei5) and
        al_truthy(ei6) and
        al_truthy(ei7) and
        al_truthy(ei8) and
        al_truthy(ei9) and
        al_truthy(efp) and
        (string_find(efp, "did not converge", 0) >= 0)):
        return None
    else:
        return "malformed XAO1/XAO7/XIF1/refine-cap check unexpectedly succeeded"

# Build the `m0..m<hops-1>` module-alias chain units followed by `mw` (`(struct W (x T<hops-1>))`) and `main-src`.
def xal_st_r18_alias_chain_loop(i: int, hops: int, main_src: str, acc: XalStrList) -> XalStrList:
    if (i >= hops):
        last_i = str(al_wrap((hops - 1)))
        mw = bytes_concat(["(module mw (export W make-w w-x w-p) (import m", last_i, ") (struct W (x T", last_i, ")))"])
        return reverse(cons(main_src, cons(mw, acc)))
    else:
        si = str(i)
        u = (
            "(module m0 (export T0) (type T0 f64))"
            if al_num_eq(i, 0)
            else (
                lambda sp:
                    bytes_concat(["(module m", si, " (export T", si, ") (import m", sp, ") (type T", si, " T", sp, "))"])
            )(str(al_wrap((i - 1))))
        )
        return xal_st_r18_alias_chain_loop(al_wrap((i + 1)), hops, main_src, cons(u, acc))

# Construct a multi-unit manifest with a `hops`-long cross-unit module alias chain feeding `(struct W (x T<hops-1>))`.
def xal_st_r18_alias_chain(hops: int, main_src: str) -> XalStrList:
    return xal_st_r18_alias_chain_loop(0, hops, main_src, None)

# Round-16/18 cross-unit XAO/XIF1 self-tests on x86-64 AIR and aarch64-linux: cross-unit module imports (diamond, cyclic,
# 3/9/12-hop alias chains, ADT match, defmacro), duplicate module rejection, module privacy + opaque types + colliding
# private ADT tag-base allocation, and concrete effect-annotated fn params + funcall/apply eta-wrapping.
# !caps: (!io !fs !exec !actors !try)
def xal_st_r16_xao_checks(comp: str, qemu: str):
    tgts = ["x86_64-linux", "aarch64-linux"]
    priv_u0 = "(module m0 (export leak leak2) (data Secret S1 S2) (def leak () -> any (S2)) (def leak2 () -> any (S1))) (import m0) (def get-leak () (leak)) (def get-leak2 () (leak2))"
    priv_u0_ar = "(module m0 (export leak leak2) (data Secret (S1 (a i64) (b i64)) (S2 (c i64))) (def leak () -> any (S2 99)) (def leak2 () -> any (S1 1 2))) (import m0) (def get-leak () (leak)) (def get-leak2 () (leak2))"
    nire_u1 = "(data Nire Red Green)"
    cls_u2 = "(def classify (c) (match c (Red 'red) (Green 'green) (_ 'other))) (def main () (list (classify (get-leak)) (classify (get-leak2)) (green-p (get-leak)) (nire-p (get-leak))))"
    return al_or(
        xal_st_r16_malformed(),
        lambda: al_or(
            xal_st_xif_build_on(comp, "r16 diamond cross-unit module import + raw-f64 struct", [
                "(module base (export Real Pt make-pt pt-x pt-y pt-p) (type Real f64) (struct Pt (x Real) (y Real)))",
                "(module left (export add-x) (import base) (def add-x ((p Pt) (dx Real)) -> Real (f64+ (pt-x p) dx)))",
                "(module right (export add-y) (import base) (def add-y ((p Pt) (dy Real)) -> Real (f64+ (pt-y p) dy)))",
                "(import base) (import left) (import right)\n           (def main () (let ((p (make-pt 1.5 2.5)) (fake (vec '__struct_base/pt 1.5 2.5)))\n             (list (pt-p p) (pt-p fake) (add-x p 10.0) (add-y p 20.0) (match p ((Pt a b) (f64+ a b)) (_ -1.0)))))"
            ], "(t nil 11.5 22.5 4.0)", None, tgts, qemu),
            lambda: al_or(
                xal_st_xif_build_on(comp, "r16 cyclic cross-unit module imports", [
                    "(module m0 (export even-p) (import m1) (def even-p ((n i64)) -> bool (if (= n 0) t (odd-p (- n 1)))))",
                    "(module m1 (export odd-p) (import m0) (def odd-p ((n i64)) -> bool (if (= n 0) nil (even-p (- n 1)))))",
                    "(import m0) (def main () (list (even-p 10) (even-p 11)))"
                ], "(t nil)", None, tgts, qemu),
                lambda: al_or(
                    xal_st_xif_build_on(comp, "r16 3-hop module alias chain + 1-field raw-f64 struct", [
                        "(module u0 (export Real) (type Real f64))",
                        "(module m1 (export MyR) (import u0) (type MyR Real))",
                        "(module m2 (export Wrap make-wrap wrap-x wrap-p) (import m1) (struct Wrap (x MyR)))",
                        "(import m2) (def main () (let ((w (make-wrap 3.5)) (fake (vec '__struct_m2/wrap 3.5))) (list (wrap-p w) (wrap-p fake) (wrap-x w))))"
                    ], "(t nil 3.5)", None, tgts, qemu),
                    lambda: al_or(
                        xal_st_xif_build_on(comp, "r18 9-hop module alias chain + 1-field raw-f64 struct", xal_st_r18_alias_chain(9, "(import mw) (def main () (let ((w (make-w 3.5)) (fake (vec '__struct_mw/w 3.5))) (list (w-p w) (w-p fake) (w-x w))))"), "(t nil 3.5)", None, tgts, qemu),
                        lambda: al_or(
                            xal_st_xif_build_on(comp, "r18 9-hop module alias chain rejects wrong 2-arg ctor call", xal_st_r18_alias_chain(9, "(import mw) (def main () (make-w 3.5 9.25))"), "expects 1", True, tgts, qemu),
                            lambda: al_or(
                                xal_st_xif_build_on(comp, "r18 9-hop module alias chain rejects wrong 2-field struct pattern", xal_st_r18_alias_chain(9, "(import mw) (def main () (match (make-w 3.5) ((W a b) (list a b)) (_ nil)))"), "match: wrong arity for struct", True, tgts, qemu),
                                lambda: al_or(
                                    xal_st_xif_build_on(comp, "r18 12-hop module alias chain + 1-field raw-f64 struct", xal_st_r18_alias_chain(12, "(import mw) (def main () (let ((w (make-w 3.5)) (fake (vec '__struct_mw/w 3.5))) (list (w-p w) (w-p fake) (w-x w))))"), "(t nil 3.5)", None, tgts, qemu),
                                    lambda: al_or(
                                        xal_st_xif_build_on(comp, "r16 cross-unit imported ADT + defmacro", [
                                            "(module m0 (export Color Red Green Blue add2) (data Color Red Green Blue) (defmacro add2 (x) `(+ ,x 2)))",
                                            "(import m0 :as c) (def main () (list (c/add2 40) (match (c/Red) (c/Red 1) (c/Green 2) (c/Blue 3))))"
                                        ], "(42 1)", None, tgts, qemu),
                                        lambda: al_or(
                                            xal_st_xif_build_on(comp, "r16 duplicate module across units rejected", [
                                                "(module m (export f) (def f () 1))",
                                                "(module m (export g) (def g () 2))",
                                                "(def main () (+ (m/f) (m/g)))"
                                            ], "duplicate module m", True, tgts, qemu),
                                            lambda: al_or(
                                                xal_st_xif_build_on(comp, "r16 module private struct ctor/accessor blocked", [
                                                    "(module m0 (export pub-fn) (struct Secret (x i64)) (def pub-fn () (secret-x (make-secret 42))))",
                                                    "(def main () (m0/secret-x (m0/make-secret 99)))"
                                                ], "Unbound variable", True, tgts, qemu),
                                                lambda: al_or(
                                                    xal_st_xif_build_on(comp, "r16 module private opaque struct pass-through ok", [
                                                        "(module m0 (export mk-op read-op) (struct Secret (x i64)) (def mk-op ((n i64)) -> Secret (make-secret n)) (def read-op ((s Secret)) -> i64 (secret-x s)))",
                                                        "(import m0) (def main () (read-op (mk-op 42)))"
                                                    ], "42", None, tgts, qemu),
                                                    lambda: al_or(
                                                        xal_st_xif_build_on(comp, "r16 module private opaque struct external match blocked", [
                                                            "(module m0 (export mk-op read-op) (struct Secret (x i64)) (def mk-op ((n i64)) -> Secret (make-secret n)) (def read-op ((s Secret)) -> i64 (secret-x s)))",
                                                            "(def main () (match (m0/mk-op 42) ((m0/Secret x) x) (_ -1)))"
                                                        ], "unknown pattern head", True, tgts, qemu),
                                                        lambda: al_or(
                                                            xal_st_xif_build_on(comp, "r18 colliding private module ADT vs public ADT (private first, hash 46197)", [priv_u0, nire_u1, cls_u2], "(other other nil nil)", None, tgts, qemu),
                                                            lambda: al_or(
                                                                xal_st_xif_build_on(comp, "r18 colliding private module ADT vs public ADT (public first, private pinned)", [nire_u1, priv_u0, cls_u2], "(other other nil nil)", None, tgts, qemu),
                                                                lambda: al_or(
                                                                    xal_st_xif_build_on(comp, "r18 colliding private module ADT vs public ADT (differing variant arities)", [priv_u0_ar, nire_u1, cls_u2], "(other other nil nil)", None, tgts, qemu),
                                                                    lambda: xal_st_xif_build_on(comp, "r16 concrete effect fn param + alias + funcall/apply", [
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

# Run reader parity, XAO1 escaping, cache/alias security, AArch64, and end-to-end ELF64 linker self-tests.
# !caps: (!io !fs !exec !actors !try)
def xal_run_self_test_all(comp: str):
    rerr = (
        lambda e0:
            (
                lambda e1:
                    (
                        lambda e2:
                            (xal_st_a64_tests() if (e2 is None) else e2)
                    )((xal_st_cache_checks() if (e1 is None) else e1))
            )((xal_st_name_escape() if (e0 is None) else e0))
    )(xal_st_reader_parity())
    if (xal_rc_corpus_path() is None):
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
    print((("[PASS] " if (rerr is None) else "[FAIL] ") + "linker reader parity (|...| strings comments vs compiler reader) + XAO1 name escaping + cache identity/reaping + AArch64 XAO7/BTBL/relocs/veneers" + ("" if (rerr is None) else (": " + rerr))))
    ierr = (rerr if al_truthy(rerr) else (("Compiler not found: " + comp) if ((not al_equal(comp, "")) and (xal_stat_quiet(comp) is None)) else ((
        lambda c:
            (
                lambda err:
                    (
                        err
                        if al_truthy(err)
                        else (
                            lambda _p_2:
                                (
                                    lambda qemu:
                                        (
                                            lambda aerr:
                                                (
                                                    aerr
                                                    if al_truthy(aerr)
                                                    else (
                                                        lambda _p2:
                                                            (
                                                                lambda r16err:
                                                                    (r16err if al_truthy(r16err) else ((print("[PASS] XIF/XAO cross-unit imports, module privacy, concrete effect HOFs and malformed input checks (x86-64 AIR run, aarch64-linux built)"), print("[SKIP] XIF/XAO cross-unit imports/privacy/effects (aarch64-linux run): qemu-aarch64 not found"), None)[-1] if al_equal(qemu, "") else (print("[PASS] XIF/XAO cross-unit imports, module privacy, concrete effect HOFs and malformed input checks (x86-64 AIR + aarch64-linux)"), None)[-1]))
                                                            )(xal_st_r16_xao_checks(c, qemu))
                                                    )((
                                                            (print("[PASS] XIF whole-program ADT tag bases across colliding, mutual and chained units (x86-64 AIR run, aarch64-linux built)"), print("[SKIP] XIF whole-program ADT tag bases (aarch64-linux run): qemu-aarch64 not found"))[-1]
                                                            if al_equal(qemu, "")
                                                            else print("[PASS] XIF whole-program ADT tag bases across colliding, mutual and chained units (x86-64 AIR + aarch64-linux)")
                                                        ))
                                                )
                                        )(xal_st_xif_adt_bases(c, qemu))
                                )(xal_st_find_qemu())
                        )(print("[PASS] XIF field resolution, Wave-2 aliases, reserved names, untyped cross-unit values and Wave-T9C cross-unit traits/impl coherence (x86-64 AIR)"))
                    )
            )(al_or(xal_st_xif_resolution(c), lambda: xal_st_xif_t9c_cross_unit(c)))
    )(("build/alien-compiler" if al_equal(comp, "") else comp)) if ((not al_equal(comp, "")) or al_truthy(xal_stat_quiet("build/alien-compiler"))) else (print("[SKIP] XIF integration: build/alien-compiler not found; pass --compiler"), None)[-1])))
    if al_truthy(ierr):
        return (None, ierr)
    else:
        return xal_run_self_test()

# Return the single-line CLI usage string for alien-link.
def xal_usage_line() -> str:
    return "Usage: alien-link --manifest <file> --out-elf <path> --compiler <path> [--cache-dir <dir>] [--target x86_64-linux|aarch64-linux] [--workers 0..64] [--bss-size N] [--strict-types|--no-typecheck] [--json] | --self-test | --help"

# Check whether the leading CLI argument requests help (--help or -h).
def xal_help_arg_p(cli_args: XalStrList) -> bool:
    arg0 = al_list_head_or(cli_args, "")
    return (al_equal(arg0, "--help") or al_equal(arg0, "-h"))

# Exported standalone alien-link entrypoint: parse CLI args, run --self-test or incremental manifest build, and print stats.
# !caps: (!io !fs !exec !actors !try)
def xa_cli_main() -> int:
    argv = sys_argv()
    cli_args = (None if (argv is None) else tail(argv))
    if al_truthy(xal_help_arg_p(cli_args)):
        print(xal_usage_line())
        return 0
    else:
        opts, perr = xal_parse_cli(cli_args, xal_default_cli_opts())
        if al_truthy(perr):
            print(("ERROR: " + perr))
            return 1
        elif al_eq(opts, sym("help")):
            print(xal_usage_line())
            return 0
        elif al_truthy(al_at(opts, 7)):
            stats, serr = xal_run_self_test_all(al_at(opts, 2))
            if al_truthy(serr):
                print(("FAIL: " + serr))
                return 1
            else:
                print(
                    bytes_concat(
                        [
                            "[PASS] xa_xao_linker self-test: linked ELF64 (",
                            str(al_at(stats, 1)),
                            " B, code=",
                            str(al_at(stats, 2)),
                            " B, data=",
                            str(al_at(stats, 3)),
                            " B, rel32=",
                            str(al_at(stats, 7)),
                            ", rel64=",
                            str(al_at(stats, 8)),
                            ", exports=",
                            str(al_at(stats, 6)),
                            ") executed with exit code 42!"
                        ]
                    )
                )
                return 0
        else:
            man = al_at(opts, 0)
            out_elf = al_at(opts, 1)
            comp = al_at(opts, 2)
            cdir0 = al_at(opts, 3)
            workers = al_at(opts, 4)
            bss_sz = al_at(opts, 5)
            as_json = al_at(opts, 6)
            tc_mode = al_at(opts, 9)
            target = al_at(opts, 8)
            if (al_equal(man, "") or al_equal(out_elf, "") or al_equal(comp, "")):
                print("ERROR: --manifest, --out-elf, and --compiler are required unless --self-test is set")
                return 1
            else:
                cdir = (xal_path_join(xal_path_dirname(out_elf), ".xao_cache") if al_equal(cdir0, "") else cdir0)
                st, berr = xal_build_manifest_target_tc(man, out_elf, comp, cdir, cons(workers, bss_sz), target, tc_mode)
                if al_truthy(berr):
                    print(("ERROR: " + berr))
                    return 1
                else:
                    if al_truthy(as_json):
                        xal_print_build_json(st)
                    else:
                        xal_print_build_text(st)
                    return 0

