# [Alien pure view (python) | 23 fns, 3 structs | 1 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
A = TypeVar("A")
Err = TypeVar("Err")
Ok = TypeVar("Ok")
from typing import Annotated
from typing import Literal
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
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
        case AdtCore__Some(res):
            match res:
                case AdtCore__Ok(n) if ((n > 10) and (n <= 1000000)):
                    result = (n * 2)
                case AdtCore__Ok(n) if (n > 0):
                    result = n
                case AdtCore__Ok(_):
                    result = 0
                case AdtCore__Err(_msg):
                    result = 0
    assert (result >= 0), "ensures"
    return result

# Non-negative 61-bit integer refinement alias.
type NonNegI64 = Annotated[int, "refine n: (>= n 0)"]

# Strictly positive 61-bit integer refinement alias.
type PosI64 = Annotated[int, "refine n: (> n 0)"]

# Closed singleton symbol union tagging the outcome of demo.
type PureStatus = Literal["pure-ok", "pure-degraded"]

# Optional integer score returning nil outside the supported tier range.
type OptScore = int | None

# Fixed 2-tuple pairing quotient and remainder scores.
type ScorePair = tuple[int, int]

# Fixed 6-tuple carrying budget, entry, and ADT scores produced inside the arena pass.
type ArenaReport = tuple[int, int, int, int, int, int]

# Fixed 4-tuple summarizing arena budget quotient, remainder, entry id, and squared id.
type ArenaStats = tuple[int, int, int, int]

# Fixed 2-tuple pairing scored Some/Ok and None fallback ADT outcomes.
type AdtStats = tuple[int, int]

# Fixed 4-tuple summarizing packed i32-vec and u8-vec SIMD dot, sum, and find results.
type SimdStats = tuple[int, int, int, int]

# Fixed 3-tuple packing magic tag, version number, and payload value.
type HeaderInfo = tuple[str, int, int]

# Top-level result tuple returned by demo combining status, arena, ADT, SIMD, and header summaries.
type DemoResult = tuple[str, ArenaStats, AdtStats, SimdStats, HeaderInfo]

# Generic polymorphic tuple swap demonstrating explicit function-level type parameters.
def swap[A, B](p: tuple[A, B]) -> tuple[B, A]:
    return [p[1], p[0]]

# Computes an optional tier bonus returning nil outside the supported 1..100 range.
# local
def lookup_bonus(tier: int) -> OptScore:
    if ((tier > 0) and (tier <= 100)):
        return (tier * 7)
    else:
        return None

# Unwraps a nullable score via flow-sensitive narrowing to a guaranteed i64.
def score_or(opt: OptScore, fallback: int) -> int:
    if (not (opt is None)):
        return opt
    else:
        return fallback

# Accepts any effect-annotated endomorphism and returns its seed value while preserving effect !e.
# !caps: !e
def keep_seed[A](_f: Callable[[A], A], x: A) -> A:
    return x

# Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
# local
def clamp_pos(x: PosI64) -> NonNegI64:
    if (x > 100):
        return 100
    else:
        return x

# Maps a closed PureStatus tag to its status code via exhaustive bare-key case (no catch-all arm).
# local
def status_code(st: PureStatus) -> int:
    __xar_case_k = st
    if al_equal(__xar_case_k, sym("pure-ok")):
        return 1
    elif al_equal(__xar_case_k, sym("pure-degraded")):
        return 0
    else:
        return None

# Computes a boxed, clamped, and scored ADT value from a seed integer with verified refinements.
# local
def compute_adt_score(seed: int) -> int:
    clamped = (clamp_pos(seed) if (seed > 0) else 0)
    boxed = adt_core__make_box(clamped)
    return adt_core__score_result(AdtCore__Some(AdtCore__Ok(adt_core__box_val(boxed))))

# Unwraps an empty Option against a non-negative fallback with verified refinements.
# local
def compute_adt_none(fallback: int) -> int:
    return adt_core__unwrap_or(AdtCore__None(), (fallback if (fallback >= 0) else 0))

# Increments elements [0, rem) of a linear 4-lane !i32-vec in place with verified bounds and termination.
# local
def bump_i32(iv: Annotated[list[int], 4], rem: NonNegI64) -> Annotated[list[int], 4]:
    # decreases: rem
    if (rem <= 0):
        return iv
    else:
        idx = (rem - 1)
        if ((idx >= 0) and (idx < al_len(iv))):
            cur = al_vec_ref(iv, idx)
            return bump_i32(i32_vec_set(iv, idx, ((cur + 1) if ((cur >= -1000000) and (cur <= 1000000)) else cur)), idx)
        else:
            return iv

# Polymorphic bounded dot product requiring both packed i32 vectors to share the same static length N.
# local
def dot_i32(a: Annotated[list[int], "N"], b: Annotated[list[int], "N"]) -> NonNegI64:
    raw = i32_vec_dot(a, b)
    if ((raw >= 0) and (raw <= 1000000)):
        return raw
    else:
        return 0

# Allocates a 4-element !i32-vec initialized to 10 and increments every slot in place.
# local
def make_bumped_i32() -> Annotated[list[int], 4]:
    return bump_i32(([10] * 4), 4)

# Allocates the 4-lane packed i32 weight vector consumed by the dot product.
# local
def make_weights_i32() -> Annotated[list[int], 4]:
    return ([2] * 4)

# Builds the 5-byte u8 tag buffer carrying a marker byte at index 2.
# local
def make_tags_u8() -> Annotated[list[int], 5]:
    return u8_vec_set(([65] * 5), 2, 73)

# Exercises packed length-indexed !i32-vec and u8-vec SIMD primitives and returns a fixed-arity SimdStats tuple.
# local
def simd_summary() -> SimdStats:
    w0 = make_weights_i32()
    iv1 = make_bumped_i32()
    idot = dot_i32(w0, iv1)
    isum_raw = sum(iv1)
    isum = (isum_raw if ((isum_raw >= 0) and (isum_raw <= 1000000)) else 0)
    uv1 = make_tags_u8()
    uidx_raw = u8_vec_find(uv1, 73, 0)
    uidx = (uidx_raw if ((uidx_raw >= -1) and (uidx_raw <= 1000000)) else -1)
    usum_raw = sum(uv1)
    usum = (usum_raw if ((usum_raw >= 0) and (usum_raw <= 1000000)) else 0)
    return [idot, isum, uidx, usum]

# Packs a fixed-arity heterogeneous header record as (tuple str i64 i64).
# local
def make_header(magic: str, ver: int, val: int) -> HeaderInfo:
    return [magic, ver, val]

# Returns a pure typed closure incrementing bounded integers by 2.
# local
def make_stepper() -> Callable[[int], int]:
    return (lambda n: ((n + 2) if ((n >= -1000) and (n <= 1000)) else 0))

# Splits a bounded total into quotient and remainder via typed bind over (values ...).
# local
def split_budget(total: int) -> ScorePair:
    if ((total >= 0) and (total <= 10000)):
        q, r = (al_div(total, 4), (total % 4))
        return [q, r]
    else:
        return [0, 0]

# Builds a 2-element length-indexed (vec i64 2) holding (id, id^2) for bounded id values.
# local
def make_entry(id: int) -> Annotated[list[int], 2]:
    if ((id >= 0) and (id <= 100000)):
        return [id, (id * id)]
    else:
        return [0, 0]

# Packs the 6 arena-pass integers into a fixed-arity ArenaReport tuple.
# local
def pack_arena_report(q: int, r: int, id: int, sq: int, s_score: int, s_none: int) -> ArenaReport:
    return [q, r, id, sq, s_score, s_none]

# Runs the arena-scoped budget split, ADT scoring, and entry lookup, returning an ArenaReport tuple.
# local
def run_arena_pass(seed_val: int, fallback: int) -> ArenaReport:
    # with-arena
    budget = split_budget(170)
    s_score = compute_adt_score(seed_val)
    s_none = compute_adt_none(fallback)
    entry = make_entry(42)
    q, r, id, sq = (budget[0], budget[1], al_vec_get_or(entry, 0, 0), al_vec_get_or(entry, 1, 0))
    return pack_arena_report(q, r, id, sq, s_score, s_none)

# End-to-end pure showcase combining qualified ADTs, strict types, nullable narrowing,
# heterogeneous tuples, typed bind/lambda, effect polymorphism, arenas, and SIMD vecs.
def demo() -> DemoResult:
    seed_pair = swap([0, 19])
    _stepper = make_stepper()
    s0 = seed_pair[0]
    seed_val = ((s0 + 2) if ((s0 > 0) and (s0 <= 1000)) else 1)
    fallback = score_or(lookup_bonus(1), 0)
    arena_res = run_arena_pass(seed_val, fallback)
    simd = simd_summary()
    hdr = make_header("ALIEN", 2, arena_res[2])
    st = (sym("pure-ok") if al_num_eq(status_code(sym("pure-ok")), 1) else sym("pure-degraded"))
    return [
        st,
        [arena_res[0], arena_res[1], arena_res[2], arena_res[3]],
        [arena_res[4], arena_res[5]],
        simd,
        hdr
    ]

