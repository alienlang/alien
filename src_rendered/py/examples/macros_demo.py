# [Alien pure view (python) | 8 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d

import macros

import result as result

# Map associating string keys with 64-bit integer scores for lookup demos.
type ScoreMap = dict[str, int]

newtype(score, i64)

# Increments a number by 1; used as a bare-symbol step in some-> demos.
# local
def inc(n: int) -> int:
    return (n + 1)

# Doubles a number; used as a bare-symbol step in -> and cond-> demos.
# local
def dbl(n: int) -> int:
    return (n * 2)

# Returns the map value only when strictly positive, yielding nil otherwise to drive conditional macros.
# local
def lookup_pos(m: ScoreMap, key: str):
    v = al_map_get_or(m, key, 0)
    if (v > 0):
        return v
    else:
        return None

# Halves even integers and returns nil for odd ones to exercise nil-short-circuiting pipelines.
# local
def safe_half(n: int):
    if al_num_eq((n % 2), 0):
        return al_div(n, 2)
    else:
        return None

# Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping.
# local
def parse_positive(n: int) -> Any:
    if (n > 0):
        return cons(sym("ok"), n)
    else:
        return cons(sym("err"), "non-positive")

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

# Exercises all 16 standard macros from lib/macros.aln and returns a tagged summary list.
def demo():
    scores: ScoreMap = {"alpha": 10, "beta": 0}
    a = when(al_bool((3 > 2)), 10, 11)
    b = unless(None, 22)
    c = if_let(v(lookup_pos(scores, "alpha")), (v * 3), 0)
    d = when_let(v(lookup_pos(scores, "alpha")), (v + 5))
    e = _to_(3, 4, dbl)
    f = doto([1, 2], car(), cdr())
    g = let_ok(x(parse_positive(7))(y(parse_positive((x + 3)))), cons(sym("ok"), (y * 2)))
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
    nt = score_val(make_score(42))
    lr = let_result(x(check_pos_res(7))(y(check_pos_res((x + 3)))), result.ok((y * 2)))
    ls = let_some((x(lookup_pos_opt(scores, "alpha")))(y(result.some(5))), result.some((x + y)))
    dw = do_with(
        result.option_and_then,
        (x(lookup_pos_opt(scores, "alpha")))(_(result.some(0)), y(result.some(2))),
        result.some((x * y))
    )
    return [
        sym("macros-ok"),
        [sym("when"), a, sym("unless"), b, sym("if-let"), c, sym("when-let"), d],
        [sym("thread"), e, sym("doto"), f, sym("let-ok"), g, sym("cond-let"), h],
        [sym("some-ok"), i, sym("some-nil"), j, sym("as"), k, sym("cond"), l, sym("and-let"), m],
        [
            sym("newtype"),
            nt,
            sym("let-result"),
            result.result_unwrap_or(lr, 0),
            sym("let-some"),
            result.option_unwrap_or(ls, 0),
            sym("do-with"),
            result.option_unwrap_or(dw, 0)
        ]
    ]

