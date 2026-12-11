# [Alien pure view (python) | 57 fns, 0 structs | 0 effectful]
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# True when `f` is a raw `(newtype ...)` or `(macros/newtype ...)` declaration (or `<alias>/newtype`).
# local
def xal_t21a_raw_head_p(f, aliases) -> bool:
    return (
        (
            (
                (
                    (
                        lambda h:
                            (
                                al_equal(h, "newtype") or
                                (
                                    al_equal(h, "macros/newtype") or
                                    (al_bool((not (aliases is None))) and al_bool((h in aliases)))
                                )
                            )
                    )(string_downcase(str(head(f))))
                    if (not (head(f) is None))
                    else None
                )
                if symbolp(head(f))
                else None
            )
            if al_truthy(xal_proper_list_p(f))
            else None
        )
        if pairp(f)
        else None
    )

# True when `ty` is an internal `(__xa_ntbase <base>)` newtype carrier marker.
def xal_t21a_ntbase_p(ty) -> bool:
    return (
        (
            (
                al_bool(al_num_eq(xal_proper_list_len(ty), 2)) and
                (
                    symbolp(head(ty)) and
                    (al_bool((not (head(ty) is None))) and al_equal(string_downcase(str(head(ty))), "__xa_ntbase"))
                )
            )
            if al_truthy(xal_proper_list_p(ty))
            else None
        )
        if pairp(ty)
        else None
    )

# Extracts `(cons field base)` from a carrier field spec `(field (__xa_ntbase base))`,
# `(field (__xa_ntbase base) pred ...)` (post-refinement-desugar shape), or parenthesized `((...))`.
# local
def xal_t21a_carrier_field(f):
    if (pairp(f) and
        al_truthy(xal_proper_list_p(f)) and
        al_num_eq(xal_proper_list_len(f), 3) and
        symbolp(head(f)) and
        (al_eq(head(f), sym("struct")) or al_eq(head(f), sym("defstruct")))):
        f2 = nth(2, f)
        fld = (
            head(f2)
            if (pairp(f2) and
                al_truthy(xal_proper_list_p(f2)) and
                al_num_eq(xal_proper_list_len(f2), 1) and
                pairp(head(f2)))
            else f2
        )
        fln = (xal_proper_list_len(fld) if (pairp(fld) and al_truthy(xal_proper_list_p(fld))) else 0)
        if ((fln >= 2) and
            symbolp(head(fld)) and
            (not (head(fld) is None)) and
            al_truthy(xal_t21a_ntbase_p(head(tail(fld))))):
            inner = head(tail(head(tail(fld))))
            if al_num_eq(fln, 2):
                return cons(head(fld), inner)
            else:
                return cons(
                    head(fld),
                    cons(inner, cons(sym("nt-b"), xal_t12_subst_list(tail(tail(fld)), head(fld), sym("nt-b"), None)))
                )
        else:
            return None
    else:
        return None

# Unwraps `(__xa_ntbase base)` (and any refinement wrapper) for trait-pass struct field scans.
def xal_t21a_strip_ntbase(ty):
    t1 = (head(tail(ty)) if al_truthy(xal_t21a_ntbase_p(ty)) else ty)
    if al_truthy(xal_t12_refine_form_p(t1, None)):
        return head(t1)
    else:
        return t1

# Unwraps `(__xa_ntbase ...)` inside a single flattened `(field type)` struct spec for trait-pass scans.
def xal_t21a_flat_field(fld):
    if (pairp(fld) and
        al_truthy(xal_proper_list_p(fld)) and
        (xal_proper_list_len(fld) >= 2) and
        al_truthy(xal_t21a_ntbase_p(head(tail(fld))))):
        return [head(fld), xal_t21a_strip_ntbase(head(tail(fld)))]
    else:
        return fld

# True when `f` is a compiler `--macroexpand` newtype carrier `(struct hdr (field (__xa_ntbase base)))`.
# local
def xal_t21a_carrier_p(f) -> bool:
    return al_bool((not (xal_t21a_carrier_field(f) is None)))

# Collects `"<alias>/newtype"` keys from `(import macros :as <alias>)` forms in the current scope.
# local
def xal_t21a_macro_aliases(forms, acc):
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        return xal_t21a_macro_aliases(tail(forms), (
            map_put(acc, (string_downcase(str(nth(3, f))) + "/newtype"), True)
            if (pairp(f) and
                al_truthy(xal_proper_list_p(f)) and
                (xal_proper_list_len(f) >= 4) and
                symbolp(head(f)) and
                al_equal(string_downcase(str(head(f))), "import") and
                symbolp(nth(1, f)) and
                al_equal(string_downcase(str(nth(1, f))), "macros") and
                symbolp(nth(2, f)) and
                al_equal(string_downcase(str(nth(2, f))), ":as") and
                symbolp(nth(3, f)) and
                (not (nth(3, f) is None)))
            else acc
        ))

# Fast-path scan: true when `forms` (top-level or directly inside any `(module ...)`) contains a newtype or carrier.
def xal_t21a_present_p(forms, aliases) -> bool:
    if (not pairp(forms)):
        return None
    elif (al_truthy(xal_t21a_raw_head_p(head(forms), aliases)) or
        al_truthy(xal_t21a_carrier_p(head(forms)))):
        return True
    elif (pairp(head(forms)) and
        al_truthy(xal_proper_list_p(head(forms))) and
        al_eq(head(head(forms)), sym("module")) and
        pairp(tail(head(forms))) and
        al_truthy((
            lambda mb:
                xal_t21a_present_p(mb, xal_t21a_macro_aliases(mb, aliases))
        )(tail(tail(head(forms)))))):
        return True
    else:
        return xal_t21a_present_p(tail(forms), aliases)

# Reserved type names that a newtype declaration cannot shadow.
# local
def xal_t21a_reserved_type_p(s: str) -> bool:
    return al_or(
        xal_reserved_type_name_p(string_to_symbol(s)),
        lambda: (
            al_equal(s, "or") or
            (
                al_equal(s, "?") or
                (
                    al_equal(s, "tuple") or
                    (
                        al_equal(s, "fn") or
                        (
                            al_equal(s, "function") or
                            (
                                al_equal(s, "record") or
                                (
                                    al_equal(s, "!record") or
                                    (
                                        al_equal(s, "values") or
                                        (
                                            al_equal(s, "dyn") or
                                            (al_equal(s, "t") or (al_equal(s, "nil") or (al_equal(s, "_") or al_equal(s, "newtype"))))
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

# True for a valid newtype name symbol.
# local
def xal_t21a_valid_type_name_p(s) -> bool:
    return (
        (
            (
                (
                    lambda low:
                        (
                            al_bool((al_len(low) > 0)) and
                            (
                                al_bool((not al_num_eq(al_at(low, 0), 58))) and
                                (
                                    al_bool((not al_num_eq(al_at(low, 0), 33))) and
                                    (
                                        al_bool((not al_num_eq(al_at(low, 0), 38))) and
                                        al_bool((not al_truthy(xal_t21a_reserved_type_p(low))))
                                    )
                                )
                            )
                        )
                )(string_downcase(str(s)))
                if (not al_eq(s, True))
                else None
            )
            if (not (s is None))
            else None
        )
        if symbolp(s)
        else None
    )

# True for a packed vector base name.
# local
def xal_t21a_packed_vec_p(s: str) -> bool:
    return (
        al_equal(s, "i64-vec") or
        (
            al_equal(s, "f64-vec") or
            (al_equal(s, "f32-vec") or (al_equal(s, "i32-vec") or al_equal(s, "u8-vec")))
        )
    )

# True for a `!`-prefixed FBIP container base name.
# local
def xal_t21a_bang_base_p(rest: str) -> bool:
    return (
        True
        if al_equal(rest, "vec")
        else (
            True
            if al_equal(rest, "map")
            else (
                True
                if al_equal(rest, "strbuf")
                else (True if al_equal(rest, "record") else xal_t21a_packed_vec_p(rest))
            )
        )
    )

# True for a valid newtype parameter: plain type variable `a` or effect variable `!e`.
# local
def xal_t21a_valid_tparam_p(p) -> bool:
    return (
        (
            (
                (
                    lambda low:
                        (None if al_num_eq(al_len(low), 0) else ((
                            lambda rest:
                                (
                                    al_bool((al_len(rest) > 0)) and
                                    (
                                        al_bool((not al_equal(rest, "pure"))) and
                                        (
                                            al_bool((not al_equal(rest, "unique"))) and
                                            (
                                                al_bool((not al_truthy(xal_t21a_bang_base_p(rest)))) and
                                                al_bool((not al_truthy(member(rest, ["io", "fs", "fs-ro", "fs-rw", "net", "exec", "actors", "jit", "try", "dyn", "ffi"]))))
                                            )
                                        )
                                    )
                                )
                        )(al_sub(low, 1, al_len(low))) if al_num_eq(al_at(low, 0), 33) else (
                            al_bool((not al_num_eq(al_at(low, 0), 58))) and
                            (
                                al_bool((not al_num_eq(al_at(low, 0), 38))) and
                                al_bool((not al_truthy(xal_t21a_reserved_type_p(low))))
                            )
                        )))
                )(string_downcase(str(p)))
                if (not al_eq(p, True))
                else None
            )
            if (not (p is None))
            else None
        )
        if symbolp(p)
        else None
    )

# Validates a non-empty list of newtype parameters with no duplicates.
# local
def xal_t21a_chk_tparams(tps, seen) -> XalRespair:
    if (tps is None):
        return cons(True, True)
    elif (not pairp(tps)):
        return cons(None, "newtype: invalid type header")
    elif (not al_truthy(xal_t21a_valid_tparam_p(head(tps)))):
        return cons(None, ("newtype: invalid type parameter " + str(head(tps))))
    elif (string_downcase(str(head(tps))) in seen):
        return cons(None, ("newtype: duplicate type parameter " + str(head(tps))))
    else:
        return xal_t21a_chk_tparams(tail(tps), map_put(seen, string_downcase(str(head(tps))), True))

# Validates a newtype header `Name` or `(Name tparam ...)`, returning `(cons t (cons name tparams))`.
# local
def xal_t21a_chk_hdr(hdr) -> XalRespair:
    if symbolp(hdr):
        if al_truthy(xal_t21a_valid_type_name_p(hdr)):
            return cons(True, cons(hdr, None))
        else:
            return cons(None, ("newtype: invalid type name " + str(hdr)))
    elif (pairp(hdr) and al_truthy(xal_proper_list_p(hdr))):
        if (not al_truthy(xal_t21a_valid_type_name_p(head(hdr)))):
            return cons(None, ("newtype: invalid type name " + str(head(hdr))))
        elif (tail(hdr) is None):
            return cons(None, ("newtype: generic type header expects at least 1 type parameter " + str(hdr)))
        else:
            return xal_let_ok((_ok(xal_t21a_chk_tparams(tail(hdr), {})))(), cons(True, cons(head(hdr), tail(hdr))))
    else:
        return cons(None, ("newtype: invalid type header " + str(hdr)))

# Validates the surface base type expression of a newtype declaration.
# local
def xal_t21a_chk_base(base) -> XalRespair:
    if (symbolp(base) and (not (base is None)) and (not al_eq(base, True))):
        low = string_downcase(str(base))
        if (al_num_eq(al_at(low, 0), 33) and
            (not ((al_len(low) > 1) and al_truthy(xal_t21a_bang_base_p(al_sub(low, 1, al_len(low))))))):
            return cons(None, ("newtype: invalid base type " + str(base)))
        else:
            return cons(True, base)
    elif (pairp(base) and al_truthy(xal_proper_list_p(base)) and (not (head(base) is None))):
        return cons(True, base)
    else:
        return cons(None, ("newtype: invalid base type " + str(base)))

# Validates the field name of a newtype declaration (rejecting `p`, `_`, keywords, booleans).
# local
def xal_t21a_chk_field(fld) -> XalRespair:
    if (symbolp(fld) and
        (not (fld is None)) and
        (not al_eq(fld, True)) and
        al_truthy((
            lambda low:
                (
                    al_bool((al_len(low) > 0)) and
                    (
                        al_bool((not al_equal(low, "p"))) and
                        (
                            al_bool((not al_equal(low, "_"))) and
                            (
                                al_bool((not al_num_eq(al_at(low, 0), 58))) and
                                (al_bool((not al_num_eq(al_at(low, 0), 33))) and al_bool((not al_num_eq(al_at(low, 0), 38))))
                            )
                        )
                    )
                )
        )(string_downcase(str(fld))))):
        return cons(True, fld)
    else:
        return cons(None, ("newtype: invalid field name " + str(fld)))

# Rejects any newtype header type parameter used as a vector length index in `base` (message 17).
# local
def xal_t21a_chk_no_len_param(stk, tp_set) -> XalRespair:
    if (stk is None):
        return cons(True, True)
    elif pairp(head(stk)):
        e = head(stk)
        if (al_truthy(xal_proper_list_p(e)) and symbolp(head(e)) and (not (head(e) is None))):
            h = xal_unbang_type_str(head(e))
            ln = xal_proper_list_len(e)
            if ((al_equal(h, "vec") or al_equal(h, "vector")) and
                al_num_eq(ln, 3) and
                symbolp(nth(2, e)) and
                (string_downcase(str(nth(2, e))) in tp_set)):
                return cons(
                    None,
                    ("newtype: length parameter " + str(nth(2, e)) + " is not supported in a newtype header")
                )
            elif (al_truthy(xal_t21a_packed_vec_p(h)) and
                al_num_eq(ln, 2) and
                symbolp(nth(1, e)) and
                (string_downcase(str(nth(1, e))) in tp_set)):
                return cons(
                    None,
                    ("newtype: length parameter " + str(nth(1, e)) + " is not supported in a newtype header")
                )
            else:
                return xal_t21a_chk_no_len_param(xal_append_fast(tail(e), tail(stk)), tp_set)
        else:
            return xal_t21a_chk_no_len_param(cons(head(e), cons(tail(e), tail(stk))), tp_set)
    else:
        return xal_t21a_chk_no_len_param(tail(stk), tp_set)

# Builds a lowercase string set from a list of parameter symbols.
# local
def xal_t21a_sym_set(xs, acc):
    if (xs is None):
        return acc
    else:
        return xal_t21a_sym_set(tail(xs), map_put(acc, string_downcase(str(head(xs))), True))

# Strips a leading `!` uniqueness sigil from an affine newtype base type so Lean models its pure value.
# local
def xal_t21a_strip_affine_base(base):
    if (symbolp(base) and (not (base is None))):
        s = string_downcase(str(base))
        if ((al_len(s) > 1) and
            al_num_eq(al_at(s, 0), 33) and
            al_truthy(xal_t21a_bang_base_p(al_sub(s, 1, al_len(s))))):
            return string_to_symbol(al_sub(str(base), 1, al_len(str(base))))
        else:
            return base
    elif (pairp(base) and
        al_truthy(xal_proper_list_p(base)) and
        symbolp(head(base)) and
        (not (head(base) is None))):
        s = string_downcase(str(head(base)))
        if ((al_len(s) > 1) and
            al_num_eq(al_at(s, 0), 33) and
            al_truthy(xal_t21a_bang_base_p(al_sub(s, 1, al_len(s))))):
            return cons(string_to_symbol(al_sub(str(head(base)), 1, al_len(str(head(base))))), tail(base))
        else:
            return base
    else:
        return base

# Parses either a raw `(newtype hdr base [field])` or carrier `(struct hdr (field (__xa_ntbase base)))`
# into `(cons t (vec name tparams hdr base field))`, or `(cons nil err)`.
# local
def xal_t21a_parse_decl(f) -> XalRespair:
    cf = xal_t21a_carrier_field(f)
    is_car = al_bool((not (cf is None)))
    ln = xal_proper_list_len(f)
    if ((not al_truthy(is_car)) and (not (al_num_eq(ln, 3) or al_num_eq(ln, 4)))):
        return cons(None, "newtype: expected (newtype Name BaseType [field-name])")
    else:
        hdr = nth(1, f)
        base = (tail(cf) if al_truthy(is_car) else nth(2, f))
        fld = (head(cf) if al_truthy(is_car) else (nth(3, f) if al_num_eq(ln, 4) else sym("val")))
        return xal_t21a_check_decl(hdr, base, fld)

# Validates parsed newtype components (header, base, field, no length params) and returns `(cons t decl-vec)`.
# local
def xal_t21a_check_decl(hdr, base, fld) -> XalRespair:
    return xal_let_ok(
        hp(xal_t21a_chk_hdr(hdr))(
            _b(xal_t21a_chk_base(base)),
            _f(xal_t21a_chk_field(fld)),
            _l(xal_t21a_chk_no_len_param([base], xal_t21a_sym_set(tail(hp), {})))
        ),
        cons(True, [head(hp), tail(hp), hdr, xal_t21a_strip_affine_base(base), fld])
    )

# Strips refinement wrapper `(Base binder pred ...)` to inspect the head type symbol.
# local
def xal_t21a_unrefine(base):
    if al_truthy(xal_t12_refine_form_p(base, None)):
        return head(base)
    else:
        return base

# Walks local newtype chains to detect cyclic declarations.
# local
def xal_t21a_check_cycle_one(nm: str, ntmap: dict[str, Any], vis: list[str]) -> XalRespair:
    if al_truthy(member(nm, vis)):
        return cons(None, ("newtype: cyclic newtype definition " + string_join(reverse(cons(nm, vis)), " -> ")))
    else:
        d = ntmap.get(nm)
        base = xal_t21a_unrefine(al_at(d, 3))
        bhead = (string_downcase(str(base)) if (symbolp(base) and (not (base is None))) else (string_downcase(str(head(base))) if (pairp(base) and symbolp(head(base)) and (not (head(base) is None))) else ""))
        if ((al_len(bhead) > 0) and (bhead in ntmap)):
            return xal_t21a_check_cycle_one(bhead, ntmap, cons(nm, vis))
        else:
            return cons(True, base)

# Checks every declared newtype in `names` for cycles.
# local
def xal_t21a_check_cycles(names, ntmap) -> XalRespair:
    if (names is None):
        return cons(True, True)
    else:
        return xal_let_ok(
            (_ok(xal_t21a_check_cycle_one(head(names), ntmap, None)))(),
            xal_t21a_check_cycles(tail(names), ntmap)
        )

# Strips `&` or `!` from a type naming a declared newtype in `ntmap` (parameter/return annotations).
# local
def xal_t21a_erase_nt_type(ty, ntmap):
    if (symbolp(ty) and (not (ty is None))):
        s = string_downcase(str(ty))
        if ((al_len(s) > 1) and
            (al_num_eq(al_at(s, 0), 38) or al_num_eq(al_at(s, 0), 33)) and
            (al_sub(s, 1, al_len(s)) in ntmap)):
            return string_to_symbol(al_sub(str(ty), 1, al_len(str(ty))))
        else:
            return ty
    elif (pairp(ty) and al_truthy(xal_proper_list_p(ty))):
        hd = head(ty)
        if (symbolp(hd) and (not (hd is None))):
            s = string_downcase(str(hd))
            if ((al_len(s) > 1) and
                (al_num_eq(al_at(s, 0), 38) or al_num_eq(al_at(s, 0), 33)) and
                (al_sub(s, 1, al_len(s)) in ntmap)):
                return cons(
                    string_to_symbol(al_sub(str(hd), 1, al_len(str(hd)))),
                    xal_t21a_erase_nt_types(tail(ty), ntmap, None)
                )
            else:
                return cons(hd, xal_t21a_erase_nt_types(tail(ty), ntmap, None))
        else:
            return ty
    else:
        return ty

# Maps `xal-t21a-erase-nt-type` over a list of type expressions.
# local
def xal_t21a_erase_nt_types(xs, ntmap, acc):
    if (not pairp(xs)):
        return reverse(acc)
    else:
        return xal_t21a_erase_nt_types(tail(xs), ntmap, cons(xal_t21a_erase_nt_type(head(xs), ntmap), acc))

# Erases `&N`/`!N` in a `def`/`def-` parameter list.
# local
def xal_t21a_erase_params(ps, ntmap, acc):
    if (not pairp(ps)):
        return xal_t18c_lean_rev_tail(acc, ps)
    else:
        p = head(ps)
        return xal_t21a_erase_params(tail(ps), ntmap, cons(
            (
                cons(head(p), cons(xal_t21a_erase_nt_type(head(tail(p)), ntmap), tail(tail(p))))
                if (pairp(p) and pairp(tail(p)))
                else p
            ),
            acc
        ))

# Erases `&N`/`!N` in a `def`/`def-` return type annotation.
# local
def xal_t21a_erase_ret(rest, ntmap):
    if (pairp(rest) and
        symbolp(head(rest)) and
        al_equal(string_downcase(str(head(rest))), "->") and
        pairp(tail(rest))):
        return cons(head(rest), cons(xal_t21a_erase_nt_type(head(tail(rest)), ntmap), tail(tail(rest))))
    else:
        return rest

# Applies `&N`/`!N` erasure to one sibling `def`/`def-` form when newtypes exist in scope.
# local
def xal_t21a_erase_form(f, ntmap):
    if al_num_eq(al_len(ntmap), 0):
        return f
    elif (not (pairp(f) and
        al_truthy(xal_proper_list_p(f)) and
        symbolp(head(f)) and
        (not (head(f) is None)) and
        pairp(tail(f)))):
        return f
    else:
        h = string_downcase(str(head(f)))
        if ((al_equal(h, "def") or
                al_equal(h, "def-") or
                al_equal(h, "defun") or
                al_equal(h, "defun-local")) and
            pairp(tail(tail(f)))):
            return cons(
                head(f),
                cons(
                    head(tail(f)),
                    cons(xal_t21a_erase_params(nth(2, f), ntmap, None), xal_t21a_erase_ret(tail(tail(tail(f))), ntmap))
                )
            )
        else:
            return f

# First pass over a scope collecting and validating every newtype / carrier declaration.
# local
def xal_t21a_collect_scope(forms, aliases, ntmap, order) -> XalRespair:
    if (not pairp(forms)):
        return cons(True, [ntmap, reverse(order)])
    else:
        f = head(forms)
        if (al_truthy(xal_t21a_raw_head_p(f, aliases)) or al_truthy(xal_t21a_carrier_p(f))):
            return xal_let_ok(
                d(xal_t21a_parse_decl(f))(),
                (
                    lambda nlow:
                        xal_t21a_collect_scope(tail(forms), aliases, map_put(ntmap, nlow, d), cons(nlow, order))
                )(string_downcase(str(al_at(d, 0))))
            )
        else:
            return xal_t21a_collect_scope(tail(forms), aliases, ntmap, order)

# Second pass over a scope rewriting each newtype into its canonical carrier `(struct hdr (fld (__xa_ntbase base)))`.
# local
def xal_t21a_rewrite_scope(forms, aliases, ntmap, acc) -> XalRespair:
    if (not pairp(forms)):
        return cons(True, reverse(acc))
    else:
        f = head(forms)
        if (al_truthy(xal_t21a_raw_head_p(f, aliases)) or al_truthy(xal_t21a_carrier_p(f))):
            return xal_let_ok(
                d(xal_t21a_parse_decl(f))(),
                (
                    lambda carrier:
                        xal_t21a_rewrite_scope(tail(forms), aliases, ntmap, cons(carrier, acc))
                )([sym("struct"), al_at(d, 2), [al_at(d, 4), [string_to_symbol("__xa_ntbase"), al_at(d, 3)]]])
            )
        elif (pairp(f) and
            al_truthy(xal_proper_list_p(f)) and
            al_eq(head(f), sym("module")) and
            pairp(tail(f))):
            return xal_let_ok(
                (mb2(xal_t21a_desugar_scope(tail(tail(f)), xal_t21a_macro_aliases(tail(tail(f)), aliases))))(),
                xal_t21a_rewrite_scope(tail(forms), aliases, ntmap, cons(cons(sym("module"), cons(head(tail(f)), mb2)), acc))
            )
        elif (pairp(f) and
            al_truthy(xal_proper_list_p(f)) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "__xa_newtype_meta")):
            return xal_t21a_rewrite_scope(tail(forms), aliases, ntmap, acc)
        else:
            return xal_t21a_rewrite_scope(tail(forms), aliases, ntmap, cons(xal_t21a_erase_form(f, ntmap), acc))

# Normalizes all newtype declarations and carriers within one scope (top-level or module body).
# local
def xal_t21a_desugar_scope(forms, aliases) -> XalRespair:
    return xal_let_ok(
        (col(xal_t21a_collect_scope(forms, aliases, {}, None)))(_cyc(xal_t21a_check_cycles(al_at(col, 1), al_at(col, 0)))),
        xal_t21a_rewrite_scope(forms, aliases, al_at(col, 0), None)
    )

# Top-level Wave-T21 Pillar A normalization pass for alien-lean: fast-paths when no newtype or carrier is present.
def xal_t21a_desugar(forms) -> XalRespair:
    aliases = xal_t21a_macro_aliases(forms, {})
    if (not al_truthy(xal_t21a_present_p(forms, aliases))):
        return cons(True, forms)
    else:
        return xal_t21a_desugar_scope(forms, aliases)

# Extracts `(vec acc-sym binder preds)` from a refined newtype carrier `(struct Name (fld (__xa_ntbase (Base b p ...))))`.
# local
def xal_t21a_collect_nt_refs_loop(forms, amap, tmap, acc):
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        cf = xal_t21a_carrier_field(f)
        if (cf is None):
            return xal_t21a_collect_nt_refs_loop(tail(forms), amap, tmap, acc)
        else:
            hdr = xal_parse_type_header(head(tail(f)))
            if ((hdr is None) or (not (al_at(hdr, 1) is None))):
                return xal_t21a_collect_nt_refs_loop(tail(forms), amap, tmap, acc)
            else:
                sn = al_at(hdr, 0)
                fld = head(cf)
                base = tail(cf)
                r = xal_t12_rw_field_type(base, amap, tmap)
                if ((al_at(r, 0) is None) or (al_at(r, 2) is None)):
                    return xal_t21a_collect_nt_refs_loop(tail(forms), amap, tmap, acc)
                else:
                    acc_sym = xal_struct_op_sym_get(sn, fld)
                    return xal_t21a_collect_nt_refs_loop(tail(forms), amap, tmap, map_put(acc, sn, [acc_sym, al_at(r, 2), al_at(r, 3)]))

# Attaches the map of refined newtype invariants under `'__xal_t21a_ntrefs` in `amap` for `xal-t12-pass-decls`.
def xal_t21a_with_ntrefs(forms, amap, tmap):
    ntrefs = xal_t21a_collect_nt_refs_loop(forms, amap, tmap, {})
    if al_num_eq(al_len(ntrefs), 0):
        return amap
    else:
        return map_put(amap, sym("__xal_t21a_ntrefs"), ntrefs)

# Rewrites a carrier field type `(__xa_ntbase Base)` via `xal-t12-rw-field-type`, preserving the `__xa_ntbase` wrapper.
def xal_t21a_rw_ntbase(ty, amap, tmap):
    r = xal_t12_rw_field_type(head(tail(ty)), amap, tmap)
    if (al_at(r, 0) is None):
        return r
    else:
        return [sym("ok"), [string_to_symbol("__xa_ntbase"), al_at(r, 1)], al_at(r, 2), al_at(r, 3)]

# Propagates a refined newtype's invariant onto a struct/ADT field typed `Port` or `(? Port)`.
# Returns `(vec 'ok ty b preds)` when `ty` names a refined newtype in `amap`, or nil otherwise.
def xal_t21a_field_ntref(ty, amap, b):
    ntrefs = (None if (amap is None) else al_map_get_or(amap, sym("__xal_t21a_ntrefs"), None))
    if (ntrefs is None):
        return None
    elif (symbolp(ty) and (ty in ntrefs)):
        ent = ntrefs.get(ty)
        return [sym("ok"), ty, b, xal_t12_subst_list(al_at(ent, 2), al_at(ent, 1), [al_at(ent, 0), b], None)]
    elif (pairp(ty) and
        al_truthy(xal_proper_list_p(ty)) and
        al_num_eq(xal_proper_list_len(ty), 2) and
        symbolp(head(ty)) and
        al_equal(string_downcase(str(head(ty))), "?") and
        symbolp(head(tail(ty))) and
        (head(tail(ty)) in ntrefs)):
        ent = ntrefs.get(head(tail(ty)))
        ps = xal_t12_subst_list(al_at(ent, 2), al_at(ent, 1), [al_at(ent, 0), b], None)
        return [sym("ok"), ty, b, [[sym("if"), [sym("null"), b], True, xal_t12_conj(ps)]]]
    else:
        return None

# Parses a 1-field newtype carrier `(struct sn (fld (__xa_ntbase base)))` into an 8-slot `srec` whose slot 7
# marks it as a newtype holding `(cons base nil)` (resolved to `(cons erased-base guard-pred)` once `smap` is built).
def xal_t21a_parse_nt_struct(sn, raw, tparams, eparams, all_params):
    if (pairp(raw) and
        (tail(raw) is None) and
        pairp(head(raw)) and
        al_truthy(xal_proper_list_p(head(raw))) and
        al_num_eq(xal_proper_list_len(head(raw)), 2) and
        symbolp(head(head(raw))) and
        (not (head(head(raw)) is None)) and
        al_truthy(xal_t21a_ntbase_p(head(tail(head(raw)))))):
        fld = head(head(raw))
        base = head(tail(head(tail(head(raw)))))
        return [sn, [fld], [base], True, tparams, eparams, all_params, cons(base, None)]
    else:
        return None

# True when a parsed struct descriptor `srec` represents a Wave-T21 Pillar A newtype.
def xal_t21a_nt_srec_p(srec) -> bool:
    return (vecp(srec) and (al_bool((al_len(srec) >= 8)) and al_bool((not (al_at(srec, 7) is None)))))

# Follows a chain of newtype `srec`s in `smap` to obtain the final erased base type.
# local
def xal_t21a_erased_base(ty, smap, depth: int):
    if (depth <= 0):
        return ty
    elif (symbolp(ty) and
        (not (smap is None)) and
        (ty in smap) and
        al_truthy(xal_t21a_nt_srec_p(smap.get(ty)))):
        return xal_t21a_erased_base(head(al_at(smap.get(ty), 7)), smap, al_wrap((depth - 1)))
    elif (pairp(ty) and
        al_truthy(xal_proper_list_p(ty)) and
        symbolp(head(ty)) and
        (not (smap is None)) and
        (head(ty) in smap) and
        al_truthy(xal_t21a_nt_srec_p(smap.get(head(ty))))):
        sr = smap.get(head(ty))
        bt = head(al_at(sr, 7))
        tps = al_at(sr, 4)
        if (symbolp(bt) and (not (member(bt, tps) is None))):
            return sym("any")
        else:
            return xal_t21a_erased_base(bt, smap, al_wrap((depth - 1)))
    else:
        return ty

# Resolves one newtype `srec`'s slot 7 to `(cons erased-base guard-pred-str)` using the full `smap`/`dmap`.
# Uses `xal-aval-union-member-pred` so non-`any` bases (`bool`, `fn`, `struct`, `data`, unknown) never fall back to `true`.
# local
def xal_t21a_resolve_srec(srec, smap, dmap):
    if (not al_truthy(xal_t21a_nt_srec_p(srec))):
        return srec
    else:
        tparams = al_at(srec, 4)
        raw_b = head(al_at(srec, 7))
        eb = (
            sym("any")
            if (symbolp(raw_b) and (not (member(raw_b, tparams) is None)))
            else xal_t21a_erased_base(raw_b, smap, 32)
        )
        tenv_s = [smap, dmap, None, None, tparams]
        gp_str = xal_aval_union_member_pred(eb, tenv_s)
        return [
            al_at(srec, 0),
            al_at(srec, 1),
            al_at(srec, 2),
            al_at(srec, 3),
            al_at(srec, 4),
            al_at(srec, 5),
            al_at(srec, 6),
            cons(eb, gp_str)
        ]

# Updates every newtype `srec` in `smap` with its resolved `(erased-base . guard-pred)`.
# local
def xal_t21a_resolve_smap_loop(ks, smap0, dmap, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return xal_t21a_resolve_smap_loop(tail(ks), smap0, dmap, map_put(acc, k, xal_t21a_resolve_srec(smap0.get(k), smap0, dmap)))

# Updates every newtype `(cons 'struct srec)` entry in `tdecls` to match the resolved `smap`.
# local
def xal_t21a_resolve_tdecls_loop(tdecls, smap, acc):
    if (tdecls is None):
        return reverse(acc)
    else:
        td = head(tdecls)
        return xal_t21a_resolve_tdecls_loop(tail(tdecls), smap, cons(
            (
                cons(sym("struct"), smap.get(al_at(tail(td), 0)))
                if (al_eq(head(td), sym("struct")) and al_truthy(xal_t21a_nt_srec_p(tail(td))))
                else td
            ),
            acc
        ))

# Resolves all newtype `srec`s in `(values tdecls tenv)` after `xal-collect-parsed-loop`.
def xal_t21a_resolve_tenv(tdecls, tenv0):
    smap0 = al_at(tenv0, 0)
    dmap = al_at(tenv0, 1)
    smap1 = xal_t21a_resolve_smap_loop(map_keys(smap0), smap0, dmap, {})
    tdecls1 = xal_t21a_resolve_tdecls_loop(tdecls, smap1, None)
    tenv1 = [smap1, dmap, al_at(tenv0, 2), al_at(tenv0, 3)]
    return (tdecls1, tenv1)

# Returns the erased-base `AVal -> Bool` guard predicate for a newtype `srec` (never `aIsRawStruct`/`aIsBoxedStruct`).
def xal_t21a_nt_guard_pred(srec) -> str:
    info = al_at(srec, 7)
    if (pairp(info) and stringp(tail(info))):
        return tail(info)
    else:
        return "(aIsUnmodelledTag \"unknown\")"

# True when internal kind `k` denotes a declared Wave-T21A newtype `(list 'struct Name nil)` in `smap`.
def xal_t21a_nt_kind_p(k, smap) -> bool:
    return (
        (
            (
                (
                    (xal_t21a_nt_srec_p(smap.get(head(tail(k)))) if (head(tail(k)) in smap) else None)
                    if (not (smap is None))
                    else None
                )
                if pairp(tail(k))
                else None
            )
            if al_eq(head(k), sym("struct"))
            else None
        )
        if pairp(k)
        else None
    )

# Builds the type environment for translating a refined ADT variant field predicate over a newtype `base`.
def xal_t21a_ref_tenv(base, smap, dmap):
    return [
        smap,
        dmap,
        None,
        (
            xal_reg_struct_ops(smap.get(head(tail(base))), {})
            if al_truthy(xal_t21a_nt_kind_p(base, smap))
            else None
        )
    ]

# Emits the erased untyped `AVal` helper definitions (`make_<n>`, `<n>_p`, `<n>_<field>`, `<n>_with_<field>`)
# for a newtype `srec`, using guarded identities and the erased base's representation predicate (zero `AVal.rawStruct`).
def xal_t21a_emit_nt_aval(srec, smap, dmap) -> str:
    sn = al_at(srec, 0)
    fld = head(al_at(srec, 1))
    tparams = al_at(srec, 4)
    info = al_at(srec, 7)
    eb = (head(info) if pairp(info) else head(al_at(srec, 2)))
    tenv_s = [smap, dmap, None, None, tparams]
    mk_lname = xal_lean_ident(xal_struct_op_sym_make(sn))
    p_lname = xal_lean_ident(xal_struct_op_sym_pred(sn))
    a_lname = xal_lean_ident(xal_struct_op_sym_get(sn, fld))
    u_lname = xal_lean_ident(xal_struct_op_sym_set(sn, fld))
    fvar = xal_lean_var(fld)
    mk_body = xal_aval_wrap_val_guard(eb, fvar, fvar, tenv_s, None)
    acc_body = xal_aval_wrap_val_guard(eb, "v", "v", tenv_s, None)
    u_inner = xal_aval_wrap_val_guard(eb, "nv", "nv", tenv_s, None)
    u_body = xal_aval_wrap_val_guard(eb, "v", u_inner, tenv_s, None)
    v_param = ("(_v : AVal)" if al_equal(u_body, u_inner) else "(v : AVal)")
    gpred = xal_aval_union_member_pred(eb, tenv_s)
    mk_def = ("@[simp] def " + mk_lname + " (" + fvar + " : AVal) : AVal := " + mk_body + "\n")
    p_def = (
        ("@[simp] def " + p_lname + " (_v : AVal) : AVal := aTrue\n")
        if al_equal(gpred, "(fun _ => true)")
        else ("@[simp] def " + p_lname + " (v : AVal) : AVal := if " + gpred + " v then aTrue else AVal.nil\n")
    )
    a_def = ("@[simp] def " + a_lname + " (v : AVal) : AVal := " + acc_body + "\n")
    u_def = ("@[simp] def " + u_lname + " " + v_param + " (nv : AVal) : AVal := " + u_body + "\n")
    return (mk_def + p_def + a_def + u_def + "\n")

# True when `k` is the kind of a non-generic newtype `(struct N nil)` declared in `smap`.
# local
def xal_t21a_nt_mono_kind_p(k, smap) -> bool:
    return (
        (pairp(tail(tail(k))) and al_bool((nth(2, k) is None)))
        if al_truthy(xal_t21a_nt_kind_p(k, smap))
        else None
    )

# Peels a newtype chain (`A` over `UserId` over `i64`) down to its erased base: `(cons base-kind field-read-text)`,
# reading one field per link (`((x).val).val`); nil for a non-newtype kind or a chain deeper than `depth`.
# local
def xal_t21a_nt_peel(k, s, smap, dmap, depth: int):
    if (depth <= 0):
        return None
    elif (not al_truthy(xal_t21a_nt_mono_kind_p(k, smap))):
        return None
    else:
        sr = smap.get(head(tail(k)))
        fk = (xal_type_kind(head(al_at(sr, 2)), smap, dmap) if pairp(al_at(sr, 2)) else None)
        s1 = ("(" + s + ")." + xal_lean_ident(head(al_at(sr, 1))))
        if (fk is None):
            return None
        elif al_truthy(xal_t21a_nt_mono_kind_p(fk, smap)):
            return xal_t21a_nt_peel(fk, s1, smap, dmap, al_wrap((depth - 1)))
        else:
            return cons(fk, s1)

# Erased base kind of the non-generic newtype kind `k` (`'int` for `UserId` over `i64`, also through a chain), or nil.
def xal_t21a_nt_base_kind(k, smap, dmap):
    r = xal_t21a_nt_peel(k, "x", smap, dmap, 16)
    if (r is None):
        return None
    else:
        return head(r)

# True when `op` compares two values of the one newtype kind `k` faithfully: comparing the peeled erased bases is
# equality of the values, which `=` models for an `i64` base and `equal` for an `i64` or `str` base (a `bool` base
# is excluded: an erased `bool` accepts any truthy value, which Lean `Bool` cannot represent).
def xal_t21a_nt_cmp_kind_p(op, k, tenv) -> bool:
    bk = xal_t21a_nt_base_kind(k, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))
    if (bk is None):
        return None
    elif al_eq(op, sym("=")):
        return al_eq(bk, sym("int"))
    elif al_eq(op, sym("equal")):
        return (al_eq(bk, sym("int")) or al_eq(bk, sym("str")))
    else:
        return None

# True when the inner kind of a typed `(? N)` is an unrefined non-generic newtype over a symbol-named `i64`, `str`
# or `sym` base, so `Option N` models it exactly (a refined base keeps failing closed).
def xal_t21a_nt_opt_inner_p(ik, smap) -> bool:
    return (
        (
            (
                (
                    lambda info:
                        (
                            (
                                (
                                    (
                                        lambda sk:
                                            (al_eq(sk, sym("int")) or (al_eq(sk, sym("str")) or al_eq(sk, sym("sym"))))
                                    )(xal_scalar_kind(head(info)))
                                    if (not (head(info) is None))
                                    else None
                                )
                                if symbolp(head(info))
                                else None
                            )
                            if pairp(info)
                            else None
                        )
                )(al_at(smap.get(head(tail(ik))), 7))
                if (nth(2, ik) is None)
                else None
            )
            if pairp(tail(tail(ik)))
            else None
        )
        if al_truthy(xal_t21a_nt_kind_p(ik, smap))
        else None
    )

# Newtype name symbol whose `<n>-p` predicate is `hd`, or nil.
def xal_t21a_pred_nt(hd, smap):
    s = (str(hd) if (symbolp(hd) and (not (hd is None))) else "")
    n = al_len(s)
    if ((n < 3) or (smap is None) or (not al_equal(al_sub(s, al_wrap((n - 2)), n), "-p"))):
        return None
    else:
        nm = string_to_symbol(al_sub(s, 0, al_wrap((n - 2))))
        if ((nm in smap) and
            al_truthy(xal_t21a_nt_srec_p(smap.get(nm))) and
            al_equal(str(xal_struct_op_sym_pred(nm)), s)):
            return nm
        else:
            return None

# Typed `(<n>-p e)` with `e` statically of newtype kind `N` (never `(? N)` or a union): the erased representation
# test always holds for a guarded `N`, so the result is `true`, applied to the translated operand so Lean still
# elaborates every obligation inside `e` (a callee's `requires`); any other operand fails closed (nil).
def xal_t21a_typed_pred(nm, args, vt, tsigs, tenv):
    if (not (pairp(args) and (tail(args) is None))):
        return None
    else:
        r = xal_typed_expr(head(args), vt, tsigs, tenv, None, None)
        if ((not (r is None)) and
            al_truthy(xal_t21a_nt_kind_p(head(r), xal_tenv_smap(tenv))) and
            pairp(tail(tail(head(r)))) and
            (nth(2, head(r)) is None) and
            al_equal(str(head(tail(head(r)))), str(nm))):
            return cons(sym("bool"), ("((fun (_ : " + xal_kind_lean_type(head(r)) + ") => true) " + tail(r) + ")"))
        else:
            return None

# Operand text of a comparison: a newtype-kind operand is read down to its erased base through every chain link
# (`((a).val).val`), so Lean compares base values that `omega` and `simp` see directly; other kinds are unchanged.
def xal_t21a_nt_cmp_term(k, s, tenv) -> str:
    r = xal_t21a_nt_peel(k, s, xal_tenv_smap(tenv), xal_tenv_dmap(tenv), 16)
    if (r is None):
        return s
    else:
        return tail(r)

