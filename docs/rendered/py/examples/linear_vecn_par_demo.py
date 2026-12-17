# [Alien pure view (python) | 13 fns, 1 structs | 0 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Annotated
from collections.abc import Sequence
def _al_vec_append_max(a, b, max_len):
    if not isinstance(a, list) or not isinstance(b, list): raise TypeError("vec-append: expected vector")
    if len(a) + len(b) > max_len: raise IndexError("vector size limit exceeded")
    return [*a, *b]
def al_i64_vec_append(a, b): return _al_vec_append_max(a, b, 33554432)
def al_i64_vec_push(v, x):
    if not isinstance(v, list): raise TypeError("vec-push: expected i64-vec")
    if type(x) is not int or x < -(1 << 63) or x > (1 << 63) - 1: raise ValueError("i64 out of range")
    if len(v) >= 33554432: raise IndexError("vector size limit exceeded")
    return [*v, x]
def al_vec_sub(v, lo, hi):
    if not isinstance(v, list): raise TypeError("vec-sub: expected vector")
    if type(lo) is not int or type(hi) is not int: raise TypeError("vec-sub: expected integer bounds")
    if lo < 0 or hi < lo or hi > len(v): raise IndexError("Index out of bounds")
    return v[lo:hi]
def al_vec_take(v, k):
    if not isinstance(v, list): raise TypeError("vec-take: expected vector")
    if type(k) is not int: raise TypeError("vec-take: expected integer")
    return al_vec_sub(v, 0, k)
def al_vec_drop(v, k):
    if not isinstance(v, list): raise TypeError("vec-drop: expected vector")
    if type(k) is not int: raise TypeError("vec-drop: expected integer")
    return al_vec_sub(v, k, len(v))
def al_vec_tail(v):
    if not isinstance(v, list): raise TypeError("vec-tail: expected vector")
    return al_vec_sub(v, 1, len(v))
# Alien semantics helpers used below
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error

# Structured summary returned by main so both compiled modes and Lean 4 share a typed result.
@dataclass(frozen=True)
class LinearReport:
    joined_len: int
    tail_len: int
    left_len: int
    right_len: int
    mid_len: int
    mid_head: int
    rejoin_len: int
    shifted_tail: int
    double_len: int
    fbip_total: int

# Concatenates two length-indexed i64 vectors into one of exact static length (+ M N).
def join_tracks(a: Annotated[list[int], "M"], b: Annotated[list[int], "N"]) -> Annotated[list[int], "(+ M N)"]:
    assert ((al_len(a) + al_len(b)) <= 33554432), "requires"
    return al_i64_vec_append(a, b)

# Appends one sample to a length-N vector, producing exact static length (+ N 1).
def push_sample(v: Annotated[list[int], "N"], x: int) -> Annotated[list[int], "(+ N 1)"]:
    assert (al_len(v) < 33554432), "requires"
    return al_i64_vec_push(v, x)

# Drops the leading element of a length-N vector, producing exact static length (- N 1).
def drop_first(v: Annotated[list[int], "N"]) -> Annotated[list[int], "(- N 1)"]:
    return al_vec_tail(v)

# Extracts the left length-M prefix from a combined (+ M N) vector via vec-take.
def split_left(ab: Annotated[list[int], "(+ M N)"], a: Annotated[list[int], "M"], b: Annotated[list[int], "N"]) -> Annotated[list[int], "M"]:
    return al_vec_take(ab, al_len(a))

# Extracts the right length-N suffix from a combined (+ M N) vector via vec-drop.
def split_right(ab: Annotated[list[int], "(+ M N)"], a: Annotated[list[int], "M"], b: Annotated[list[int], "N"]) -> Annotated[list[int], "N"]:
    return al_vec_drop(ab, al_len(a))

# Extracts an interior length-N window from a (+ M N 2) buffer via vec-sub.
def window_mid(v: Annotated[list[int], "(+ M N 2)"], a: Annotated[list[int], "M"], b: Annotated[list[int], "N"]) -> Annotated[list[int], "N"]:
    return al_vec_sub(v, (al_len(a) + 1), ((al_len(a) + al_len(b)) + 1))

# Splits a combined (+ M N) vector at (len a) and rejoins both halves, preserving (+ M N).
def split_rejoin(ab: Annotated[list[int], "(+ M N)"], a: Annotated[list[int], "M"], b: Annotated[list[int], "N"]) -> Annotated[list[int], "(+ M N)"]:
    assert ((al_len(a) + al_len(b)) <= 33554432), "requires"
    return al_i64_vec_append(al_vec_take(ab, al_len(a)), al_vec_drop(ab, al_len(a)))

# Pushes one value and drops the head, statically returning to length N.
def shift_window(v: Annotated[list[int], "N"], x: int) -> Annotated[list[int], "N"]:
    assert (al_len(v) < 33554432), "requires"
    return al_vec_tail(al_i64_vec_push(v, x))

# Verifies a 2*N length relationship anchored by parameter a of length N.
def double_len_check(a: Annotated[list[int], "N"], b: Annotated[list[int], "(* 2 N)"]) -> int:
    result = al_len(b)
    assert al_num_eq(result, (2 * al_len(a))), "ensures"
    return result

# Sums positive elements in [i, i+rem) of a borrowed &i64-vec, proving non-negativity and termination.
# local
def sum_pos_range(v: Sequence[int], i: int, rem: int, acc: int) -> int:
    # decreases: rem
    assert ((i >= 0) and
    (rem >= 0) and
    ((i + rem) <= al_len(v)) and
    ((i + rem) <= 33554432) and
    (acc >= 0)), "requires"
    if (rem <= 0):
        result = acc
    elif (i < al_len(v)):
        x = al_vec_ref(v, i)
        if (x > 0):
            result = sum_pos_range(v, (i + 1), (rem - 1), (acc + x))
        else:
            result = sum_pos_range(v, (i + 1), (rem - 1), acc)
    else:
        result = acc
    assert (result >= 0), "ensures"
    return result

# Reads both halves of a borrowed &i64-vec concurrently inside pure par-let without copying.
def par_sum_borrowed(v: Sequence[int]) -> int:
    n = al_len(v)
    if (n <= 33554432):
        mid = al_div(n, 2)
        # par-let
        lo = sum_pos_range(v, 0, mid, 0)
        hi = sum_pos_range(v, mid, (n - mid), 0)
        return (lo + hi)
    else:
        return 0

# Borrows a unique !i64-vec concurrently in par-let, updates slot idx in place via FBIP, and re-sums in parallel.
# !unique: v: !i64-vec
def par_borrow_fbip(v: list[int], idx: int, val: int) -> int:
    assert ((idx >= 0) and (idx < al_len(v)) and (al_len(v) <= 33554432)), "requires"
    n = al_len(v)
    before = (lambda s, cur: (s + cur))(sum_pos_range(v, 0, n, 0), al_vec_ref(v, idx))
    v2: list[int] = i64_vec_set(v, idx, val)  # !unique
    after = par_sum_borrowed(v2)
    return (before + after)

# Runs the linear-length vector algebra and zero-copy par-let borrow + FBIP reuse showcase.
def main() -> LinearReport:
    a = i64_vec_set(([10] * 2), 1, 20)
    b = i64_vec_set(i64_vec_set(([30] * 3), 1, 40), 2, 50)
    ab = join_tracks(a, b)
    ab_p = push_sample(ab, 60)
    tail_v = drop_first(ab_p)
    left_v = split_left(ab, a, b)
    right_v = split_right(ab, a, b)
    padded = push_sample(push_sample(ab, 70), 80)
    mid_v = window_mid(padded, a, b)
    rejoined = split_rejoin(ab, a, b)
    shifted = shift_window(a, 99)
    dbl_n = double_len_check(a, join_tracks(a, a))
    u0: list[int] = ([1] * 6)  # !unique
    u1: list[int] = i64_vec_set(i64_vec_set(i64_vec_set(u0, 1, 2), 2, 3), 3, 4)  # !unique
    uniq: list[int] = i64_vec_set(i64_vec_set(u1, 4, 5), 5, 6)  # !unique
    fbip_total = par_borrow_fbip(uniq, 2, 13)
    return make_linearreport(
        al_len(ab),
        al_len(tail_v),
        al_len(left_v),
        al_len(right_v),
        al_len(mid_v),
        (mid_v[0] if (al_len(mid_v) > 0) else 0),
        al_len(rejoined),
        (shifted[1] if (al_len(shifted) > 1) else 0),
        dbl_n,
        fbip_total
    )

