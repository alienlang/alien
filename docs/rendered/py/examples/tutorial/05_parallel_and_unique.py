# [Alien pure view (python) | 5 fns, 0 structs | 1 effectful]
from __future__ import annotations
from collections.abc import Sequence
# Alien semantics helpers used below
def al_str(x): return "nil" if x is None or x is False else ("t" if x is True else str(x))  # str: nil and t keep their Alien spelling, never None or True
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

# Sums elements in [i, n) of a borrowed &i64-vec without copying.
# local
def sum_range(v: Sequence[int], i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    else:
        return sum_range(v, (i + 1), n, (acc + al_vec_ref(v, i)))

# Pure helper summing a borrowed batch of expense amounts via pure par-let (scheduled across available cores when beneficial).
def par_sum_batch(v: Sequence[int]) -> int:
    n = al_len(v)
    mid = al_div(n, 2)
    # par-let
    lo = sum_range(v, 0, mid, 0)
    hi = sum_range(v, mid, n, 0)
    return (lo + hi)

# Fills a uniquely owned !i64-vec in place (zero extra copies; each i64-vec-set returns the unique handle).
# !unique: buf: !i64-vec, -> !i64-vec
def fill_buckets(buf: list[int], i: int, n: int) -> list[int]:
    if (i >= n):
        return buf
    else:
        return fill_buckets(i64_vec_set(buf, i, ((i + 1) * 100)), (i + 1), n)

# Builds two unique !i64-vec buffers in place, sums both concurrently with pure par-let,
# then updates slot 0 of buffer a in place (FBIP) and re-sums with zero copies.
def analyze_parallel() -> tuple[int, int, int]:
    a: list[int] = fill_buckets(([0] * 4), 0, 4)  # !unique
    b: list[int] = fill_buckets(([0] * 6), 0, 6)  # !unique
    totals = (lambda ta, tb: [ta, tb])(par_sum_batch(a), par_sum_batch(b))
    a2: list[int] = i64_vec_set(a, 0, 500)  # !unique
    after_a = par_sum_batch(a2)
    return [totals[0], totals[1], after_a]

# Prints deterministic parallel totals and post-FBIP sum.
# !caps: !io
def main() -> int:
    res = analyze_parallel()
    print(("Batch A=" + al_str(res[0]) + " Batch B=" + al_str(res[1]) + " After in-place update=" + al_str(res[2])))
    return 0

