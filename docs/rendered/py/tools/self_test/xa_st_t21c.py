# [Alien pure view (python) | 9 fns, 0 structs | 2 effectful]
# effects: sys-exec=1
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")

# Isolates a named AIR function so a worker cannot satisfy an assertion about its wrapper.
def xat_t21c_air_func(air: str, name: str) -> str:
    at0 = string_find(air, ("\n  (func " + (name + " ")), 0)
    if (at0 < 0):
        return ""
    else:
        end = string_find(air, "\n  (func ", (at0 + 1))
        return al_sub(air, at0, (al_len(air) if (end < 0) else end))

# Checks that typed guard rewrapping took place and the specific wrapper still has the relation.
def xat_t21c_guard_shape(air: str, dual: bool) -> bool:
    name = ("dual-tail" if al_truthy(dual) else "cw-tail")
    fn = xat_t21c_air_func(air, name)
    anchor = string_find(fn, "(sym rt_b_len)", 0)
    sum_2 = (-1 if (anchor < 0) else string_find(fn, "(h.add ", anchor))
    test = (-1 if (sum_2 < 0) else string_find(fn, "(h.ge ", sum_2))
    worker = "__air_lam_dual-tail_f64"
    target = (("(tailcall (sym " + (worker + ")")) if al_truthy(dual) else "(sym rt_b_print)")
    return (
        (
            (
                al_bool((not al_equal(xat_t21c_air_func(air, worker), "")))
                if al_truthy(dual)
                else al_bool((string_find(fn, "__struct_t21guardbox", 0) < 0))
            )
            if (string_find(fn, target, test) >= 0)
            else None
        )
        if (test >= 0)
        else None
    )

# Inspects the live -O2 AIR of one guard fixture before relying on its runtime result.
# !caps: !exec
def xat_t21c_guard_case(cfg, dual):
    stem = ("dual" if al_truthy(dual) else "cw_rewrap")
    src = (cfg.get("regress-dir") + ("/t21c_ret_only_guard_" + (stem + "_trap.aln")))
    argv = [cfg.get("cli"), "--compiler", cfg.get("compiler"), "-O2", "--emit-air", "--file", src]
    ex = sys_exec(argv, "")
    if (not al_equal(nth(0, ex), 0)):
        return (src + (": failed to emit AIR: " + nth(2, ex)))
    elif (not al_truthy(xat_t21c_guard_shape(nth(1, ex), dual))):
        return (src + ": missing rewrap or its return-only guard")
    else:
        return None

# Both paths must retain the return-only entry precondition after closed-world rewriting.
# !caps: !exec
def xat_t21c_ret_guards(cfg):
    return al_or(xat_t21c_guard_case(cfg, None), lambda: xat_t21c_guard_case(cfg, True))

# Identifies the vector length slots whose compound syntax Stage-0 may only skip in declarations.
def xat_t21c_compound_type_p(ty):
    if ((not pairp(ty)) or (not symbolp(head(ty)))):
        return None
    else:
        raw = string_downcase(str(head(ty)))
        nm = (
            al_sub(raw, 1, al_len(raw))
            if ((al_len(raw) > 1) and (al_num_eq(al_at(raw, 0), 33) or al_num_eq(al_at(raw, 0), 38)))
            else raw
        )
        n = xat_list_len(ty)
        return (
            (al_equal(nm, "vec") and (al_bool(al_num_eq(n, 3)) and pairp(nth(2, ty)))) or
            (
                al_bool(al_num_eq(n, 2)) and
                (
                    pairp(nth(1, ty)) and
                    (
                        al_equal(nm, "i64-vec") or
                        (
                            al_equal(nm, "f64-vec") or
                            (al_equal(nm, "f32-vec") or (al_equal(nm, "i32-vec") or al_equal(nm, "u8-vec")))
                        )
                    )
                )
            )
        )

# Scans type trees separately from value expressions, including nested type arguments.
def xat_t21c_type_tree(stk):
    if (stk is None):
        return None
    elif al_truthy(xat_t21c_compound_type_p(head(stk))):
        return format_sexp(head(stk))
    elif pairp(head(stk)):
        return xat_t21c_type_tree(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))))
    else:
        return xat_t21c_type_tree(tail(stk))

# Extracts a definition's type slots without scanning its body in type mode.
def xat_t21c_def_types(params, tail_2):
    p = xat_t21c_type_tree([params])
    if al_truthy(p):
        return p
    elif (pairp(tail_2) and al_eq(head(tail_2), sym("->")) and pairp(tail(tail_2))):
        return xat_t21c_type_tree([nth(1, tail_2)])
    else:
        return None

# Finds the first feature Stage-0 cannot run, ignoring quoted data and compiler-internal strings.
def xat_t21c_source_guard(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rest = tail(stk)
        hd = (head(x) if pairp(x) else None)
        if (not pairp(x)):
            return xat_t21c_source_guard(rest)
        elif al_eq(hd, sym("quote")):
            return xat_t21c_source_guard(rest)
        elif (al_eq(hd, sym("vec-append")) or
            al_eq(hd, sym("vec-push")) or
            al_eq(hd, sym("vec-sub")) or
            al_eq(hd, sym("vec-take")) or
            al_eq(hd, sym("vec-drop")) or
            al_eq(hd, sym("vec-tail"))):
            return str(hd)
        elif ((al_eq(hd, sym("def")) or
                al_eq(hd, sym("def-")) or
                al_eq(hd, sym("defun")) or
                al_eq(hd, sym("defun-local"))) and
            pairp(tail(x)) and
            pairp(tail(tail(x)))):
            tail_2 = tail(tail(tail(x)))
            bad = xat_t21c_def_types(nth(2, x), tail_2)
            if al_truthy(bad):
                return bad
            else:
                return xat_t21c_source_guard(cons(tail_2, rest))
        else:
            return xat_t21c_source_guard(cons(hd, cons(tail(x), rest)))

# Checks both rejection paths before using the Stage-0 source guard on the compiler corpus.
def xat_phase0_t21_selfcheck(forms):
    if (not al_equal(xat_t21c_source_guard([[sym("def"), sym("x"), None, [sym("vec-tail"), sym("v")]]]), "vec-tail")):
        return "call guard did not reject"
    elif (xat_t21c_source_guard([[sym("def"), sym("x"), [[sym("v"), [sym("vec"), sym("i64"), [sym("+"), 1, sym("n")]]]], sym("v")]]) is None):
        return "annotation guard did not reject"
    elif al_truthy(xat_t21c_source_guard([[sym("def"), sym("x"), None, [sym("quote"), [sym("vec-tail"), sym("v")]]]])):
        return "guard rejected quoted data"
    else:
        return xat_t21c_source_guard(forms)

