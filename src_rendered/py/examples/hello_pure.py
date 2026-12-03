# [Alien pure view (python) | 11 fns, 3 structs | 0 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
A = TypeVar("A")
Err = TypeVar("Err")
Ok = TypeVar("Ok")
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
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

# module adt.core

# export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-msg, box, make-box, box-p, box-val, box-with-val, unwrap-or, score-result

# Optional value ADT representing either absence (`None`) or a present payload (`Some`).
@dataclass(frozen=True)
class AdtCore__None(Generic[A]):
    pass

@dataclass(frozen=True)
class AdtCore__Some(Generic[A]):
    val: A

AdtCore__Option = AdtCore__None[A] | AdtCore__Some[A]

# Fallible outcome ADT representing either a success value (`Ok`) or an error message (`Err`).
@dataclass(frozen=True)
class AdtCore__Ok(Generic[Ok, Err]):
    val: Ok

@dataclass(frozen=True)
class AdtCore__Err(Generic[Ok, Err]):
    msg: Err

AdtCore__Result = AdtCore__Ok[Ok, Err] | AdtCore__Err[Ok, Err]

# Generic single-field immutable wrapper struct.
@dataclass(frozen=True)
class AdtCore__Box(Generic[A]):
    val: A

# Extracts a positive Some payload or falls back to preserve the >= 0 refinement postcondition.
def adt_core__unwrap_or(opt: AdtCore__Option[int], fallback: int) -> int:
    assert (fallback >= 0), "requires"
    match opt:
        case AdtCore__None():
            result = fallback
        case AdtCore__Some(v) if (v > 0):
            result = v
        case AdtCore__Some(_):
            result = fallback
    assert (result >= 0), "ensures"
    return result

# Demonstrates nested Option/Result pattern matching with :when guards and a non-negative refinement.
def adt_core__score_result(opt: AdtCore__Option[AdtCore__Result[int, str]]) -> int:
    match opt:
        case AdtCore__None():
            result = 0
        case AdtCore__Some(AdtCore__Ok(n)) if (n > 10):
            result = (n * 2)
        case AdtCore__Some(AdtCore__Ok(n)) if (n > 0):
            result = n
        case AdtCore__Some(AdtCore__Ok(_)):
            result = 0
        case AdtCore__Some(AdtCore__Err(_msg)):
            result = 0
    assert (result >= 0), "ensures"
    return result

# Fixed-element integer vector representing one agent's `(index, index^2)` entry.
type EntryVec = list[int]

# Map associating string keys with 64-bit integer scores.
type ScoreMap = dict[str, int]

# Map indexing agent name strings to their `EntryVec` pairs.
type EntryIndex = dict[str, EntryVec]

# Generic polymorphic pair swap demonstrating explicit function-level type parameters.
def swap[A, B](p: tuple[A, B]) -> tuple[B, A]:
    return cons(tail(p), head(p))

# Applies a statically checked unary endomorphism twice to a polymorphic value.
def apply_twice[A](f: Callable[[A], A], x: A) -> A:
    return f(f(x))

# Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
# local
def clamp_pos(x: int) -> int:
    assert (x > 0), "requires"
    if (x > 100):
        result = 100
    else:
        result = x
    assert (result >= 0), "ensures"
    return result

# Populates a linear (!map str EntryVec) with "agent-<i>" -> #(i, i^2) entries using in-place (!vec i64) updates.
# local
# !unique: m: (!map str entryvec), -> (!map str entryvec)
def build_unique_index(i: int, n: int, m: dict[str, EntryVec]) -> dict[str, EntryVec]:
    if (i >= n):
        return m
    else:
        k = ("agent-" + str(i))
        v0: list[int] = [0, 0]  # !unique
        v1: list[int] = map_put(v0, 0, i)  # !unique
        v2: list[int] = map_put(v1, 1, (i * i))  # !unique
        return build_unique_index((i + 1), n, map_put(m, k, v2))

# Increments every element in [i, n) of a linear !i32-vec in place via tail recursion.
# local
# !unique: iv: !i32-vec, -> !i32-vec
def bump_i32(iv: list[int], i: int, n: int) -> list[int]:
    if (i >= n):
        return iv
    else:
        return bump_i32(map_put(iv, i, (al_at(iv, i) + 1)), (i + 1), n)

# Exercises packed f32-vec, !i32-vec, and u8-vec SIMD primitives and collects their scalar results.
# local
def simd_summary() -> list[int]:
    fv = list([f64(1), f64(2), f64(3), f64(4)])
    fv2 = f32_vec_scale(fv, f64(2))
    fdot = f64_to_int(f32_vec_dot(fv, fv2))
    iv0: list[int] = ([10] * 4)  # !unique
    iv1: list[int] = bump_i32(iv0, 0, 4)  # !unique
    isum = sum(iv1)
    uv = list([65, 76, 73, 69, 78])
    uidx = u8_vec_find(uv, 73, 0)
    usum = sum(uv)
    return [fdot, isum, uidx, usum]

# Returns map length along with the indexed id and square for key as multiple return values.
# local
def stats(m: EntryIndex, key: str):
    v: EntryVec = al_map_get_or(m, key, [0, 0])
    return (al_len(m), al_vec_get_or(v, 0, 0), al_vec_get_or(v, 1, 0))

# Looks up a default score from a typed ScoreMap with a non-negative fallback.
# local
def default_score(m: ScoreMap, key: str) -> int:
    return al_map_get_or(m, key, 0)

# End-to-end pure v2 showcase combining qualified ADTs, parameterized containers, generics,
# checked fn types, with-arena linear maps, SIMD vecs, and bytes-*.
def demo():
    seed_pair = swap(cons(0, 19))
    seed_val = apply_twice((lambda n: (n + 1)), head(seed_pair))
    boxed = adt_core__make_box(clamp_pos(seed_val))
    opt_hit = AdtCore__Some(AdtCore__Ok(adt_core__box_val(boxed)))
    opt_miss = AdtCore__None()
    defaults: ScoreMap = {"fallback": 7}
    fallback = default_score(defaults, "fallback")
    arena_res = (
        lambda m0:
            (
                lambda m1:
                    (
                        lambda orig_cnt:
                            (
                                lambda m2:
                                    (
                                        lambda s_score:
                                            (
                                                lambda s_none:
                                                    (lambda cnt, id, sq: [orig_cnt, cnt, id, sq, s_score, s_none])(*(stats(m2, "agent-42")))
                                            )(adt_core__unwrap_or(opt_miss, fallback))
                                    )(adt_core__score_result(opt_hit))
                            )(map_del(m1, "agent-0"))
                    )(al_len(m1))
            )(build_unique_index(0, 100, m0))
    )({})
    hdr = bytes_concat(["ALIN", bytes_u32(1), bytes_u64(42)])
    simd = simd_summary()
    return [
        sym("pure-ok"),
        [
            sym("orig-len"),
            nth(0, arena_res),
            sym("after-del"),
            nth(1, arena_res),
            sym("id"),
            nth(2, arena_res),
            sym("sq"),
            nth(3, arena_res)
        ],
        [sym("adt-score"), nth(4, arena_res), sym("adt-none"), nth(5, arena_res)],
        [
            sym("simd-f32-dot"),
            nth(0, simd),
            sym("i32-sum"),
            nth(1, simd),
            sym("u8-find"),
            nth(2, simd),
            sym("u8-sum"),
            nth(3, simd)
        ],
        [
            sym("bytes-len"),
            al_len(hdr),
            sym("magic"),
            al_sub(hdr, 0, 4),
            sym("ver"),
            bytes_u32_at(hdr, 4),
            sym("val"),
            bytes_u64_at(hdr, 8)
        ]
    ]

