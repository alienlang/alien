# [Alien pure view (python) | 17 fns, 0 structs | 1 effectful]
from __future__ import annotations
from typing import Any, NewType
from typing import Annotated, Any
def cons(a, b): return (a, b)
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_str(x): return "nil" if x is None or x is False else ("t" if x is True else str(x))  # str: nil and t keep their Alien spelling, never None or True
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d

import macros

import result as result

# Map associating string keys with 64-bit integer scores for lookup demos.
type ScoreMap = dict[str, int]

# Nullable score used by the nil-short-circuiting macro examples.
type OptScore = int | None

# Fixed-shape card pairing an entry label with its normalized score.
type ScoreCard = tuple[str, int]

# Closed-union payload of a parse-positive result: the accepted score or its error message.
type ParseOut = int | str

# Request record demonstrating Wave-T18A structural record patterns with an optional :timeout field.
type JobReq = Annotated[dict[_AlSym, Any], "record :kind str, :path str, \":timeout\"?: int"]

# Closed union matched exhaustively via nil, (: p T) type patterns, and open record patterns.
type EventPayload = int | str | JobReq | None

# Strict element type for tagged demo summary rows (zero explicit 'any').
type DemoAtom = str | int | list[int] | tuple[str, ParseOut] | None

# Strict top-level entry in the demo summary list.
type DemoRow = str | list[DemoAtom]

Score = NewType("Score", int)

# Increments a number by 1; used as a bare-symbol step in some-> demos.
# local
def inc(n: int) -> int:
    return (n + 1)

# Doubles a number; used as a bare-symbol step in -> and cond-> demos.
# local
def dbl(n: int) -> int:
    return (n * 2)

# Returns the map value only when strictly positive, yielding nil otherwise as a typed (? i64).
# local
def lookup_pos(m: ScoreMap, key: str) -> OptScore:
    v = al_map_get_or(m, key, 0)
    if (v > 0):
        return v
    else:
        return None

# Halves even integers and returns nil for odd ones as (? i64) to drive nil-short-circuiting pipelines.
# local
def safe_half(n: int) -> OptScore:
    if al_num_eq((n % 2), 0):
        return al_div(n, 2)
    else:
        return None

# Narrows a nullable OptScore to a guaranteed i64 via flow-sensitive null checking.
# local
def score_or(v: OptScore, fallback: int) -> int:
    if (not (v is None)):
        return v
    else:
        return fallback

# Splits an integer into quotient and remainder using statically checked multiple return values.
# local
def split_score(n: int) -> tuple[int, int]:
    return (al_div(n, 2), (n % 2))

# Packs a label and narrowed optional score into a fixed-arity heterogeneous (tuple str i64).
# local
def make_score_card(label: str, v: OptScore) -> ScoreCard:
    return [label, score_or(v, 0)]

# Applies an effect-polymorphic unary transform (fn (i64) i64 !e) to an integer score.
# local
# !caps: !e
def apply_score(f: Callable[[int], int], n: int) -> int:
    return f(n)

# Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping,
# widening each payload into the closed union (or i64 str).
# local
def parse_positive(n: int) -> tuple[str, ParseOut]:
    if (n > 0):
        v: ParseOut = n
        return cons(sym("ok"), v)
    else:
        v: ParseOut = "non-positive"
        return cons(sym("err"), v)

# Narrows a let-ok payload to i64 by ruling out the str alternative, falling back to 0 on a message.
# local
def parse_out_i64(v: ParseOut) -> int:
    if stringp(v):
        return 0
    else:
        return v

# Wraps positive integers in result/Ok and non-positive ones in result/Err for let-result demos.
# local
def check_pos_res(n: int) -> result.Result[int, str]:
    if (n > 0):
        return result.ok(n)
    else:
        return result.err("non-positive")

# Looks up a strictly positive score as a typed Option for let-some and do-with demos.
# local
def lookup_pos_opt(m: ScoreMap, key: str) -> result.Option[int]:
    v = al_map_get_or(m, key, 0)
    if (v > 0):
        return result.some(v)
    else:
        return result.none()

# Routes a JobReq exhaustively using Wave-T18A structural record patterns and an :opt default.
# local
def route_job(q: JobReq) -> int:
    __xar_t18_tmp183 = q
    __xar_t18_tmp184 = (isinstance(__xar_t18_tmp183, dict))
    __xar_t18_tmp185 = ((__xar_t18_tmp183).get(sym(":kind")) if al_truthy(__xar_t18_tmp184) else None)
    __xar_t18_tmp186 = (
        ((sym(":kind") in __xar_t18_tmp183) if (__xar_t18_tmp185 is None) else True)
        if al_truthy(__xar_t18_tmp184)
        else None
    )
    __xar_t18_tmp187 = (
        (al_equal(__xar_t18_tmp185, "GET") is True)
        if al_truthy((__xar_t18_tmp186 if al_truthy(__xar_t18_tmp184) else None))
        else None
    )
    __xar_t18_tmp188 = ((__xar_t18_tmp183).get(sym(":path")) if al_truthy(__xar_t18_tmp187) else None)
    __xar_t18_tmp189 = (
        ((sym(":path") in __xar_t18_tmp183) if (__xar_t18_tmp188 is None) else True)
        if al_truthy(__xar_t18_tmp187)
        else None
    )
    __xar_t18_tmp190 = (__xar_t18_tmp189 if al_truthy(__xar_t18_tmp187) else None)
    __xar_t18_tmp191 = ((__xar_t18_tmp183).get(sym(":timeout")) if al_truthy(__xar_t18_tmp190) else None)
    __xar_t18_tmp192 = (
        ((sym(":timeout") in __xar_t18_tmp183) if (__xar_t18_tmp191 is None) else True)
        if al_truthy(__xar_t18_tmp190)
        else None
    )
    if (al_truthy(__xar_t18_tmp190) and
        (len(__xar_t18_tmp183) == (((1 if al_truthy(__xar_t18_tmp192) else 0)) + (1) + (1)))):
        __xar_t18_tmp193 = (__xar_t18_tmp191 if al_truthy(__xar_t18_tmp192) else 5000)
        p = __xar_t18_tmp188
        tmo = __xar_t18_tmp193
        return (al_len(p) + tmo)
    else:
        __xar_t18_tmp184_2 = (isinstance(__xar_t18_tmp183, dict))
        __xar_t18_tmp185_2 = ((__xar_t18_tmp183).get(sym(":kind")) if al_truthy(__xar_t18_tmp184_2) else None)
        __xar_t18_tmp186_2 = (
            ((sym(":kind") in __xar_t18_tmp183) if (__xar_t18_tmp185_2 is None) else True)
            if al_truthy(__xar_t18_tmp184_2)
            else None
        )
        __xar_t18_tmp187_2 = (__xar_t18_tmp186_2 if al_truthy(__xar_t18_tmp184_2) else None)
        __xar_t18_tmp188_2 = ((__xar_t18_tmp183).get(sym(":path")) if al_truthy(__xar_t18_tmp187_2) else None)
        __xar_t18_tmp189_2 = (
            ((sym(":path") in __xar_t18_tmp183) if (__xar_t18_tmp188_2 is None) else True)
            if al_truthy(__xar_t18_tmp187_2)
            else None
        )
        __xar_t18_tmp190_2 = (__xar_t18_tmp189_2 if al_truthy(__xar_t18_tmp187_2) else None)
        __xar_t18_tmp191_2 = ((__xar_t18_tmp183).get(sym(":timeout")) if al_truthy(__xar_t18_tmp190_2) else None)
        __xar_t18_tmp192_2 = (
            ((sym(":timeout") in __xar_t18_tmp183) if (__xar_t18_tmp191_2 is None) else True)
            if al_truthy(__xar_t18_tmp190_2)
            else None
        )
        if (al_truthy(__xar_t18_tmp190_2) and
            (len(__xar_t18_tmp183) == (((1 if al_truthy(__xar_t18_tmp192_2) else 0)) + (1) + (1)))):
            k = __xar_t18_tmp185_2
            return al_len(k)
        else:
            return raise_err("Match failure")

# Summarizes an EventPayload exhaustively via nil, (: p T) type patterns, and an open record pattern.
# local
def describe_payload(v: EventPayload) -> int:
    __xar_t18_tmp183 = v
    if (__xar_t18_tmp183 is None):
        return 0
    elif (type(__xar_t18_tmp183) is int and -(1 << 60) <= __xar_t18_tmp183 < (1 << 60)):
        n = __xar_t18_tmp183
        return n
    elif (__xar_t18_tmp183 is True or type(__xar_t18_tmp183) is type(sym("t"))):
        tag = __xar_t18_tmp183
        return al_len(al_str(tag))
    else:
        __xar_t18_tmp184 = (isinstance(__xar_t18_tmp183, dict))
        __xar_t18_tmp185 = ((__xar_t18_tmp183).get(sym(":path")) if al_truthy(__xar_t18_tmp184) else None)
        __xar_t18_tmp186 = (
            ((sym(":path") in __xar_t18_tmp183) if (__xar_t18_tmp185 is None) else True)
            if al_truthy(__xar_t18_tmp184)
            else None
        )
        if (al_truthy(__xar_t18_tmp184) and al_truthy(__xar_t18_tmp186)):
            p = __xar_t18_tmp185
            return al_len(p)
        else:
            return raise_err("Match failure")

# Exercises Wave-T18A record patterns, :opt defaults, typed union match, and if-some/when-some/if-match.
# local
def demo_t18a(scores: ScoreMap) -> list[DemoAtom]:
    get_dflt: JobReq = {sym(":kind"): "GET", sym(":path"): "/jobs"}
    get_fast: JobReq = {sym(":kind"): "GET", sym(":path"): "/jobs", sym(":timeout"): 75}
    post_req: JobReq = {sym(":kind"): "POST", sym(":path"): "/jobs"}
    p_nil: EventPayload = None
    p_int: EventPayload = 17
    p_sym: EventPayload = sym("hello")
    p_req: EventPayload = get_dflt
    r_dflt = route_job(get_dflt)
    r_fast = route_job(get_fast)
    r_post = route_job(post_req)
    u_sum = ((describe_payload(p_nil) + describe_payload(p_int)) + (describe_payload(p_sym) + describe_payload(p_req)))
    is_chain = (
        lambda __xar_t18_tmp183:
            (
                lambda __xar_t18_tmp184:
                    (
                        0
                        if (__xar_t18_tmp184 is None)
                        else (lambda y, x: (x + y))(__xar_t18_tmp184, __xar_t18_tmp183)
                    )
            )((None if (__xar_t18_tmp183 is None) else (lambda x: safe_half(x))(__xar_t18_tmp183)))
    )(lookup_pos(scores, "alpha"))
    ws_hit = (
        lambda __xar_t18_tmp183:
            (None if (__xar_t18_tmp183 is None) else (lambda x: (x + 2))(__xar_t18_tmp183))
    )(lookup_pos(scores, "alpha"))
    im_rec = (
        lambda __xar_t18_tmp183:
            (
                lambda __xar_t18_tmp184:
                    (
                        lambda __xar_t18_tmp185:
                            (
                                lambda __xar_t18_tmp186:
                                    (
                                        lambda __xar_t18_tmp187:
                                            (
                                                lambda __xar_t18_tmp188:
                                                    (
                                                        lambda __xar_t18_tmp189:
                                                            (
                                                                (
                                                                    lambda __xar_t18_tmp190:
                                                                        (lambda tmo: tmo)(__xar_t18_tmp190)
                                                                )((__xar_t18_tmp188 if al_truthy(__xar_t18_tmp189) else 250))
                                                                if al_truthy(__xar_t18_tmp187)
                                                                else 0
                                                            )
                                                    )((
                                                            ((sym(":timeout") in __xar_t18_tmp183) if (__xar_t18_tmp188 is None) else True)
                                                            if al_truthy(__xar_t18_tmp187)
                                                            else None
                                                        ))
                                            )(((__xar_t18_tmp183).get(sym(":timeout")) if al_truthy(__xar_t18_tmp187) else None))
                                    )((
                                            (al_equal(__xar_t18_tmp185, "GET") is True)
                                            if al_truthy((__xar_t18_tmp186 if al_truthy(__xar_t18_tmp184) else None))
                                            else None
                                        ))
                            )((
                                    ((sym(":kind") in __xar_t18_tmp183) if (__xar_t18_tmp185 is None) else True)
                                    if al_truthy(__xar_t18_tmp184)
                                    else None
                                ))
                    )(((__xar_t18_tmp183).get(sym(":kind")) if al_truthy(__xar_t18_tmp184) else None))
            )((isinstance(__xar_t18_tmp183, dict)))
    )(get_dflt)
    im_ty = (
        lambda __xar_t18_tmp183:
            (
                (lambda n: (n * 2))(__xar_t18_tmp183)
                if (type(__xar_t18_tmp183) is int and -(1 << 60) <= __xar_t18_tmp183 < (1 << 60))
                else 0
            )
    )(p_int)
    return [
        sym("t18a"),
        sym("route-dflt"),
        r_dflt,
        sym("route-fast"),
        r_fast,
        sym("route-post"),
        r_post,
        sym("union-sum"),
        u_sum,
        sym("if-some"),
        is_chain,
        sym("when-some"),
        score_or(ws_hit, 0),
        sym("if-match-rec"),
        im_rec,
        sym("if-match-ty"),
        im_ty
    ]

# Widens any DemoAtom value uniformly so heterogeneous summary rows check under --strict-types.
# local
def da(x: DemoAtom) -> DemoAtom:
    return x

# Exercises all 15 standard macros from lib/macros.aln alongside compiler-native newtype and typed forms.
def demo() -> list[DemoRow]:
    scores: ScoreMap = {"alpha": 10, "beta": 0}
    a = when(al_bool((3 > 2)), 10, 11)
    b = unless(None, 22)
    c = if_let(v(lookup_pos(scores, "alpha")), (v * 3), 0)
    d = when_let(v(lookup_pos(scores, "alpha")), (v + 5))
    e = _to_(3, 4, dbl)
    f = doto([1, 2], car(), cdr())
    g = let_ok(
        x(parse_positive(7))(y(parse_positive((parse_out_i64(x) + 3)))),
        cons(sym("ok"), (parse_out_i64(y) * 2))
    )
    h = cond_let(
        v(lookup_pos(scores, "beta"), (v + 100)),
        v(lookup_pos(scores, "alpha"), (v + 5)),
        else_(0)
    )
    i = some_to_(scores, lookup_pos("alpha"), safe_half, inc)
    j = some_to_(scores, lookup_pos("beta"), safe_half, inc)
    k = as_to_(3, n, (n + 7), (n * 2), (100 - n))
    l = cond_to_(10, al_bool((2 > 1)), 5, al_bool((2 < 1)), 99, True, dbl)
    m = and_let_star_((x(lookup_pos(scores, "alpha")))(y(safe_half(x))), (x + y))
    nt = Score(42)
    lr = (
        lambda x:
            (lambda y: result.ok((y * 2)))(unwrap_ok(check_pos_res((x + 3))))
    )(unwrap_ok(check_pos_res(7)))
    ls = (
        lambda x:
            (lambda y: result.some((x + y)))(unwrap_some(result.some(5)))
    )(unwrap_some(lookup_pos_opt(scores, "alpha")))
    dw = do_with(
        result.option_and_then,
        (x(lookup_pos_opt(scores, "alpha")))(_(result.some(0)), y(result.some(2))),
        result.some((x * y))
    )
    card = make_score_card("alpha", lookup_pos(scores, "alpha"))
    boosted = apply_score((lambda x: (x + 1)), al_at(card, 1))
    split_sum = (lambda q, r: (q + r))(*(split_score(boosted)))
    r1: list[DemoAtom] = [
        da(sym("when")),
        da(a),
        da(sym("unless")),
        da(b),
        da(sym("if-let")),
        da(c),
        da(sym("when-let")),
        da(d)
    ]
    r2: list[DemoAtom] = [sym("thread"), e, sym("doto"), f, sym("let-ok"), g, sym("cond-let"), h]
    r3: list[DemoAtom] = [
        da(sym("some-ok")),
        da(i),
        da(sym("some-nil")),
        da(j),
        da(sym("as")),
        da(k),
        da(sym("cond")),
        da(l),
        da(sym("and-let")),
        da(m)
    ]
    r4: list[DemoAtom] = [
        da(sym("newtype")),
        da(nt),
        da(sym("let-result")),
        da(result.result_unwrap_or(lr, 0)),
        da(sym("let-some")),
        da(result.option_unwrap_or(ls, 0)),
        da(sym("do-with")),
        da(result.option_unwrap_or(dw, 0))
    ]
    r5: list[DemoAtom] = [sym("card-label"), al_at(card, 0), sym("boosted"), boosted, sym("split-sum"), split_sum]
    r6: list[DemoAtom] = demo_t18a(scores)
    return [sym("macros-ok"), r1, r2, r3, r4, r5, r6]

