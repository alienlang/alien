# [Alien pure view (python) | 6 fns, 0 structs | 0 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")

import macros

# Increments a number by 1; used as a bare-symbol step in some-> demos.
# local
def inc(n):
    return (n + 1)

# Doubles a number; used as a bare-symbol step in -> and cond-> demos.
# local
def dbl(n):
    return (n * 2)

# Returns the map value only when strictly positive, yielding nil otherwise to drive conditional macros.
# local
def lookup_pos(m, key):
    v = m.get(key)
    if (al_truthy(v) and (v > 0)):
        return v
    else:
        return None

# Halves even integers and returns nil for odd ones to exercise nil-short-circuiting pipelines.
# local
def safe_half(n):
    if al_num_eq((n % 2), 0):
        return al_div(n, 2)
    else:
        return None

# Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping.
# local
def parse_positive(n):
    if (n > 0):
        return cons(sym("ok"), n)
    else:
        return cons(sym("err"), "non-positive")

# Exercises all 12 standard macros from lib/macros.aln and returns a tagged summary list.
def demo():
    scores = {"alpha": 10, "beta": 0}
    a = when(al_bool((3 > 2)), 10, 11)
    b = unless(None, 22)
    c = if_let(v(lookup_pos(scores, "alpha")), (v * 3), 0)
    d = when_let(v(lookup_pos(scores, "alpha")), (v + 5))
    e = _to_(3, 4, dbl)
    f = doto([1, 2], car(), cdr())
    g = let_ok(x(parse_positive(7))(y(parse_positive((x + 3)))), cons(sym("ok"), (y * 2)))
    h = cond_let(v(lookup_pos(scores, "beta"), (v + 100)), v(lookup_pos(scores, "alpha"), (v + 5)), else_(0))
    i = some_to_(scores, lookup_pos("alpha"), safe_half, inc)
    j = some_to_(scores, lookup_pos("beta"), safe_half, inc)
    k = as_to_(3, n, (n + 7), (n * 2), (100 - n))
    l = cond_to_(10, al_bool((2 > 1)), 5, al_bool((2 < 1)), 99, True, dbl)
    m = and_let_star_((x(lookup_pos(scores, "alpha")))(y(safe_half(x))), (x + y))
    return [sym("macros-ok"), [sym("when"), a, sym("unless"), b, sym("if-let"), c, sym("when-let"), d], [sym("thread"), e, sym("doto"), f, sym("let-ok"), g, sym("cond-let"), h], [sym("some-ok"), i, sym("some-nil"), j, sym("as"), k, sym("cond"), l, sym("and-let"), m]]

