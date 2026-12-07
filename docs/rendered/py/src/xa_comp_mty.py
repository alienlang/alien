# [Alien pure view (python) | 87 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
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

# Marker spec heads the checker types itself.
def xa_mty_spec_p(q):
    return (
        (
            (
                xa_str_in(
                    str(head(q)),
                    "__xa_many",
                    "__xa_mty",
                    "__xa_msrc",
                    "__xa_mexh",
                    "__xa_nn",
                    "__xa_mdflt",
                    "__xa_mfld",
                    "__xa_mchk"
                )
                if (not (head(q) is None))
                else None
            )
            if symbolp(head(q))
            else None
        )
        if pairp(q)
        else None
    )

# Spec of a Wave-T18 marker `(__xa_uniq nil e nil (quote spec))` given its argument list, else nil.
def xa_mty_marker_spec(args):
    if (pairp(args) and
        (head(args) is None) and
        pairp(tail(args)) and
        pairp(tail(tail(args))) and
        (nth(2, args) is None) and
        pairp(tail(tail(tail(args)))) and
        (tail(tail(tail(tail(args)))) is None)):
        q = nth(3, args)
        if (pairp(q) and
            al_equal(head(q), sym("quote")) and
            pairp(tail(q)) and
            al_truthy(xa_mty_spec_p(nth(1, q)))):
            return nth(1, q)
        else:
            return None
    else:
        return None

# True for a marker whose wrapped code the legacy mono pass types as written (a typed match chain or a field
# default); the other markers wrap compiler reads the legacy pass leaves unknown.
def xa_mty_legacy_inner_p(args):
    spec = xa_mty_marker_spec(args)
    return (xa_str_in(str(head(spec)), "__xa_mexh", "__xa_mdflt") if pairp(spec) else None)

# Explicit-stack flattening of a type into its members: `or` and `?` are spread, `?` adds `"nil"`; `any` is nil.
def xa_mty_members_loop(stk, subst, acc):
    if (stk is None):
        return reverse(acc)
    else:
        d = xa_gtyp_deref(head(stk), subst)
        rem = tail(stk)
        if (pairp(d) and al_equal(head(d), "?")):
            return xa_mty_members_loop(cons(nth(1, d), cons("nil", rem)), subst, acc)
        elif (pairp(d) and al_equal(head(d), "or") and pairp(nth(1, d))):
            return xa_mty_members_loop(xa_append_fast(nth(1, d), rem), subst, acc)
        elif al_truthy(xa_gtyp_or_member_p(d, acc)):
            return xa_mty_members_loop(rem, subst, acc)
        else:
            return xa_mty_members_loop(rem, subst, cons(d, acc))

# Members of type `t0`.
def xa_mty_members(t0, subst):
    return xa_mty_members_loop([t0], subst, None)

# Nominal (struct or ADT) name a member denotes, else nil.
def xa_mty_nom(m):
    if (stringp(m) and al_truthy(xa_typ_is_struct_p(m))):
        return al_sub(m, 7, al_len(m))
    elif (pairp(m) and
        al_equal(head(m), "g") and
        stringp(nth(1, m)) and
        (xa_gtrec_name_p(nth(1, m)) is None) and
        (xa_str_in(nth(1, m), "vec", "list", "pvec", "map", "pair", "tuple", "pid", "future") is None)):
        return nth(1, m)
    else:
        return None

# Variant classes `"D:<variant>"` of an ADT's raw variant list.
def xa_mty_var_classes(rawvars, acc):
    if (rawvars is None):
        return reverse(acc)
    else:
        v = head(rawvars)
        return xa_mty_var_classes(tail(rawvars), cons(("D:" + string_downcase(str((head(v) if pairp(v) else v)))), acc))

# Classes of a nominal: one per variant for an ADT, `"S"` for a struct.
def xa_mty_nom_classes(nm, st0):
    tm = xa_sb_get_val((" ?typmeta:" + nm), st0)
    if (pairp(tm) and al_truthy(nth(3, tm))):
        return xa_mty_var_classes(nth(2, tm), None)
    else:
        return ["S"]

# Classes a base-type string occupies.
def xa_mty_base_classes(m, st0):
    if al_truthy(xa_nt_code_p(m)):
        return xa_mty_nt_classes(xa_nt_code_name(m), st0)
    elif al_truthy(xa_str_in(m, "i64", "fixnum")):
        return ["FIX"]
    elif al_truthy(xa_str_in(m, "int", "integer")):
        return ["FIX", "BIG"]
    elif al_truthy(xa_str_in(m, "num", "number")):
        return ["FIX", "BIG", "F64"]
    elif al_equal(m, "f64"):
        return ["F64"]
    elif al_equal(m, "str"):
        return ["STR"]
    elif al_equal(m, "sym"):
        return ["SYM", "T"]
    elif al_truthy(xa_sym_lit_p(m)):
        return [("SYM:" + xa_sym_lit_name(m))]
    elif al_equal(m, "bool"):
        return ["T", "NIL"]
    elif al_equal(m, "nil"):
        return ["NIL"]
    elif al_equal(m, "list"):
        return ["NIL", "PAIR"]
    elif al_equal(m, "pair"):
        return ["PAIR"]
    elif al_truthy(xa_str_in(m, "vec", "tuple")):
        return ["VEC"]
    elif al_equal(m, "pvec"):
        return ["PVEC"]
    elif al_equal(m, "map"):
        return ["MAP"]
    elif al_truthy(xa_typ_is_struct_p(m)):
        return xa_mty_nom_classes(al_sub(m, 7, al_len(m)), st0)
    else:
        return [("K:" + m)]

# Classes of a newtype member: those of its erased base (a newtype has no runtime identity of its own).
def xa_mty_nt_classes(n, st0):
    c = xa_nte_name_code(n, st0)
    if al_equal(c, 0):
        return ["ANY"]
    elif al_equal(c, 1):
        return xa_mty_base_classes("i64", st0)
    elif stringp(c):
        return xa_mty_base_classes(c, st0)
    else:
        return ["ANY"]

# Whether newtype pattern member `n` may accept class `cls`: exactly when its erased base's test does.
def xa_mty_nt_may_p(n, m, cls, cx):
    c = xa_nte_name_code(n, nth(1, cx))
    if al_equal(c, 0):
        return True
    elif al_equal(c, 1):
        return xa_mty_str_may_p("i64", m, cls, cx)
    elif stringp(c):
        return xa_mty_str_may_p(c, m, cls, cx)
    else:
        return True

# Runtime classes of one member; unknown and parametric members are `"ANY"`.
def xa_mty_classes(m, st0):
    if (m is None):
        return ["ANY"]
    elif stringp(m):
        return xa_mty_base_classes(m, st0)
    elif (pairp(m) and al_equal(head(m), "g")):
        nm = nth(1, m)
        if (not (xa_nt_rep(nm, st0) is None)):
            return xa_mty_nt_classes(nm, st0)
        elif al_truthy(xa_gtrec_name_p(nm)):
            return ["R"]
        elif al_equal(nm, "list"):
            return ["NIL", "PAIR"]
        elif al_equal(nm, "pair"):
            return ["PAIR"]
        elif al_truthy(xa_str_in(nm, "vec", "tuple")):
            return ["VEC"]
        elif al_equal(nm, "pvec"):
            return ["PVEC"]
        elif al_equal(nm, "map"):
            return ["MAP"]
        elif al_truthy(xa_str_in(nm, "pid", "future")):
            return [("K:" + nm)]
        else:
            return xa_mty_nom_classes(nm, st0)
    elif (pairp(m) and al_equal(head(m), "h")):
        if al_equal(nth(1, m), "vec"):
            return ["VEC"]
        else:
            return ["NIL", "PAIR"]
    elif (pairp(m) and al_equal(head(m), "fn")):
        return ["K:fn"]
    else:
        return ["ANY"]

# Atoms `(index . class)` of members `ms`.
def xa_mty_atoms(ms, i, st0, acc):
    if (ms is None):
        return reverse(acc)
    else:
        return xa_mty_atoms(tail(ms), (i + 1), st0, xa_mty_atoms_of(xa_mty_classes(head(ms), st0), i, acc))

# Prepends one member's atoms.
def xa_mty_atoms_of(cs, i, acc):
    if (cs is None):
        return acc
    else:
        return xa_mty_atoms_of(tail(cs), i, cons(cons(i, head(cs)), acc))

# True when an atom list holds an `"ANY"` atom.
def xa_mty_has_any_p(atoms):
    if (atoms is None):
        return None
    elif al_equal(tail(head(atoms)), "ANY"):
        return True
    else:
        return xa_mty_has_any_p(tail(atoms))

# True when string `s` starts with `pfx`.
def xa_mty_pfx_p(s, pfx):
    return ((string_eq_at(s, 0, pfx) if (al_len(s) >= al_len(pfx)) else None) if stringp(s) else None)

# Evaluates a raw pattern type into `(term . refined-p)`; the expander wraps types naming a refined alias in
# `(__xa_refined T)` because refinement aliases are erased to their base before this point.
def xa_mty_ty_term(rawt, cx):
    if al_equal(xa_mpat_hn(rawt), "__xa_refined"):
        return cons(xa_gtyp_raw_eval(nth(1, rawt), nth(2, cx), nth(1, cx), None), True)
    else:
        return cons(xa_gtyp_raw_eval(rawt, nth(2, cx), nth(1, cx), None), None)

# True when member `m` is statically a subtype of `tm`. `any` is never a subtype of a narrower type, and neither is a
# member with an `any` hole (`(vec any)`, `(fn (any) i64)`) unless it equals `tm`: gradual unification would accept
# it, but the runtime test checks no element, so the pattern would launder `any` into the narrower type.
def xa_mty_sub_p(m, tm, cx):
    if (tm is None):
        return True
    elif (m is None):
        return None
    elif al_equal(m, tm):
        return True
    elif al_truthy(xa_mty_holes_p([m], nth(0, cx), 0)):
        return None
    else:
        return al_bool((not (head(xa_gtyp_unify_one(m, tm, nth(3, cx))) is None)))

# True when a type term holds an `any` (nil) or unresolved variable slot below its top level, or is a bare container
# (`vec`, `list`, `map`, `fn`, ...) whose elements are unknown.
def xa_mty_holes_p(stk, subst, n):
    if ((stk is None) or (n > 4096)):
        return None
    else:
        d = xa_gtyp_deref(head(stk), subst)
        rem = tail(stk)
        if (pairp(d) and
            al_truthy(xa_str_in(head(d), "g", "h")) and
            pairp(tail(d)) and
            pairp(tail(tail(d)))):
            if al_truthy(xa_mpat_member_equal_p(None, nth(2, d))):
                return True
            else:
                return xa_mty_holes_p(xa_append_fast(nth(2, d), rem), subst, (n + 1))
        elif (pairp(d) and al_equal(head(d), "fn")):
            if (al_truthy(xa_mpat_member_equal_p(None, nth(1, d))) or (nth(2, d) is None)):
                return True
            else:
                return xa_mty_holes_p(cons(nth(2, d), xa_append_fast(nth(1, d), rem)), subst, (n + 1))
        elif (pairp(d) and al_truthy(xa_str_in(head(d), "?", "or"))):
            return xa_mty_holes_p(xa_append_fast(xa_mty_members(d, subst), rem), subst, (n + 1))
        elif (pairp(d) and al_equal(head(d), "uv")):
            return True
        elif (stringp(d) and
            al_truthy(xa_str_in(d, "vec", "list", "map", "pvec", "pair", "tuple", "fn", "pid", "future"))):
            return True
        else:
            return xa_mty_holes_p(rem, subst, (n + 1))

# True when a type carries an effect claim of either polarity (what a runtime test cannot check).
def xa_mty_claim_p(t0, subst):
    return al_or(
        xa_gtyp_eff_claim_pol_p([cons(t0, True)], subst, 0),
        lambda: xa_gtyp_eff_claim_pol_p([cons(t0, None)], subst, 0)
    )

# Explicit-stack exactness: passing the emitted test implies membership. Scalars, strict `bool`, singletons,
# `any`, bare containers and monomorphic nominals are exact; records are exact when closed or anonymously open
# with exact fields; parameterized types and row-variable records are not.
def xa_mty_exact_loop(stk, cx):
    if (stk is None):
        return True
    else:
        d = xa_gtyp_deref(head(stk), nth(0, cx))
        rem = tail(stk)
        if (d is None):
            return xa_mty_exact_loop(rem, cx)
        elif (pairp(d) and (al_equal(head(d), "?") or al_equal(head(d), "or"))):
            return xa_mty_exact_loop(xa_append_fast(xa_mty_members(d, nth(0, cx)), rem), cx)
        elif al_truthy(xa_nt_code_p(d)):
            return None
        elif (pairp(d) and al_equal(head(d), "g") and (not (xa_nt_rep(nth(1, d), nth(1, cx)) is None))):
            return None
        elif stringp(d):
            if al_truthy(xa_typ_is_struct_p(d)):
                tm = xa_sb_get_val((" ?typmeta:" + al_sub(d, 7, al_len(d))), nth(1, cx))
                if ((tm is None) or al_equal(nth(0, tm), 0)):
                    return xa_mty_exact_loop(rem, cx)
                else:
                    return None
            else:
                return xa_mty_exact_loop(rem, cx)
        elif (pairp(d) and al_equal(head(d), "g") and al_truthy(xa_gtrec_name_p(nth(1, d)))):
            fv = xa_gtrec_flat(d, nth(0, cx))
            if (xa_gtrec_f_row(fv) is None):
                return xa_mty_exact_loop(xa_mty_field_types(xa_gtrec_f_fields(fv), rem), cx)
            else:
                return None
        else:
            return None

# Pushes the types of record fields onto a worklist.
def xa_mty_field_types(fs, rem):
    if (fs is None):
        return rem
    else:
        return xa_mty_field_types(tail(fs), cons(nth(2, head(fs)), rem))

# Exactness of a pattern type term (claims make any type inexact).
def xa_mty_exact_p(tm, refined, cx):
    return (
        (xa_mty_exact_loop([tm], cx) if (xa_mty_claim_p(tm, nth(0, cx)) is None) else None)
        if (refined is None)
        else None
    )

# Classes the plain-vector predicate `vecp` passes.
def xa_mty_vecp_cls_p(cls):
    return (
        True
        if al_equal(cls, "VEC")
        else (True if al_equal(cls, "S") else (True if al_equal(cls, "PVEC") else xa_mty_pfx_p(cls, "D:")))
    )

# True when a vector member's slot 0 may hold a nominal header (a struct's tag symbol or an ADT's integer tag), so a
# forged nominal value may hide in it.
def xa_mty_vec_sym_p(m, subst):
    if stringp(m):
        return True
    elif (pairp(m) and al_equal(head(m), "g") and pairp(nth(2, m))):
        e = xa_gtyp_deref(head(nth(2, m)), subst)
        return (
            True
            if (e is None)
            else al_or(
                xa_str_in(e, "sym", "i64", "fixnum", "int", "integer", "num", "number"),
                lambda: al_or(
                    xa_sym_lit_p(e),
                    lambda: (xa_str_in(head(e), "or", "?", "tp", "uv") if pairp(e) else None)
                )
            )
        )
    else:
        return True

# Nominal predicate inclusion: the nominal's own atoms, plus symbol-admitting plain vectors (forgeries).
def xa_mty_nom_may_p(nm, m, cls, cx):
    return al_or(
        (xa_mty_vec_sym_p(m, nth(0, cx)) if al_equal(cls, "VEC") else None),
        lambda: (
            (True if al_equal(cls, "S") else xa_mty_pfx_p(cls, "D:"))
            if al_equal(xa_mty_nom(m), nm)
            else None
        )
    )

# Predicate inclusion for a base-type string member `tm` of a pattern type.
def xa_mty_str_may_p(tm, m, cls, cx):
    if al_truthy(xa_nt_code_p(tm)):
        return xa_mty_nt_may_p(xa_nt_code_name(tm), m, cls, cx)
    elif al_truthy(xa_str_in(tm, "i64", "fixnum")):
        return al_equal(cls, "FIX")
    elif al_truthy(xa_str_in(tm, "int", "integer")):
        return xa_str_in(cls, "FIX", "BIG")
    elif al_truthy(xa_str_in(tm, "num", "number")):
        return xa_str_in(cls, "FIX", "BIG", "F64")
    elif al_equal(tm, "f64"):
        return al_equal(cls, "F64")
    elif al_equal(tm, "str"):
        return al_equal(cls, "STR")
    elif al_equal(tm, "sym"):
        return (True if al_equal(cls, "SYM") else (True if al_equal(cls, "T") else xa_mty_pfx_p(cls, "SYM:")))
    elif al_truthy(xa_sym_lit_p(tm)):
        return (al_equal(cls, "SYM") or al_equal(cls, ("SYM:" + xa_sym_lit_name(tm))))
    elif al_equal(tm, "bool"):
        return xa_str_in(cls, "T", "NIL")
    elif al_equal(tm, "nil"):
        return al_equal(cls, "NIL")
    elif al_equal(tm, "list"):
        return xa_str_in(cls, "NIL", "PAIR")
    elif al_equal(tm, "pair"):
        return al_equal(cls, "PAIR")
    elif al_truthy(xa_str_in(tm, "vec", "tuple")):
        return xa_mty_vecp_cls_p(cls)
    elif al_equal(tm, "pvec"):
        return al_equal(cls, "PVEC")
    elif al_equal(tm, "map"):
        return xa_str_in(cls, "MAP", "R")
    elif al_truthy(xa_typ_is_struct_p(tm)):
        return xa_mty_nom_may_p(al_sub(tm, 7, al_len(tm)), m, cls, cx)
    else:
        return al_equal(cls, ("K:" + tm))

# True when a record type member `tm` and a record member `m` are provably disjoint: a closed side lacks a key the
# other requires, or a shared key carries two different singleton symbol types.
def xa_mty_recs_disjoint_p(tm, m, cx):
    a = xa_gtrec_flat(tm, nth(0, cx))
    b = xa_gtrec_flat(m, nth(0, cx))
    return al_or(
        xa_mty_lacks_req_p(xa_gtrec_f_fields(a), b),
        lambda: al_or(
            xa_mty_lacks_req_p(xa_gtrec_f_fields(b), a),
            lambda: xa_mty_sing_clash_p(xa_gtrec_f_fields(a), xa_gtrec_f_fields(b), nth(0, cx))
        )
    )

# True when closed record view `fv` lacks a key that field list `fs` requires.
def xa_mty_lacks_req_p(fs, fv):
    if al_truthy(xa_gtrec_f_open(fv)):
        return None
    elif (fs is None):
        return None
    elif (al_truthy(nth(1, head(fs))) and
        (xa_gtrec_field(xa_gtrec_f_fields(fv), head(head(fs))) is None)):
        return True
    else:
        return xa_mty_lacks_req_p(tail(fs), fv)

# True when some key of `as` and `bs` has two different singleton symbol types.
def xa_mty_sing_clash_p(as_, bs, subst):
    if (as_ is None):
        return None
    else:
        f = head(as_)
        g = xa_gtrec_field(bs, head(f))
        x = xa_gtyp_deref(nth(2, f), subst)
        y = (None if (g is None) else xa_gtyp_deref(nth(2, g), subst))
        if (al_truthy(xa_sym_lit_p(x)) and al_truthy(xa_sym_lit_p(y)) and (not al_equal(x, y))):
            return True
        else:
            return xa_mty_sing_clash_p(tail(as_), bs, subst)

# Predicate inclusion for one member `tm` of a pattern type against atom `(m . cls)`.
def xa_mty_tm_may_p(tm, m, cls, cx):
    if al_truthy(xa_trdyn_mty_opaque_p(tm, m)):
        return xa_mty_err(cx, ("dyn values are opaque; call a trait method of " + xa_trdyn_mty_trait(m)))
    elif (tm is None):
        return True
    elif al_equal(cls, "ANY"):
        return True
    elif stringp(tm):
        return xa_mty_str_may_p(tm, m, cls, cx)
    elif (pairp(tm) and al_equal(head(tm), "g")):
        nm = nth(1, tm)
        if al_truthy(xa_gtrec_name_p(nm)):
            return (
                al_equal(cls, "MAP") or
                (al_equal(cls, "R") and al_bool((xa_mty_recs_disjoint_p(tm, m, cx) is None)))
            )
        elif al_equal(nm, "list"):
            return xa_str_in(cls, "NIL", "PAIR")
        elif al_equal(nm, "pair"):
            return al_equal(cls, "PAIR")
        elif al_truthy(xa_str_in(nm, "vec", "tuple")):
            return xa_mty_vecp_cls_p(cls)
        elif al_equal(nm, "pvec"):
            return al_equal(cls, "PVEC")
        elif al_equal(nm, "map"):
            return xa_str_in(cls, "MAP", "R")
        elif al_truthy(xa_str_in(nm, "pid", "future")):
            return al_equal(cls, ("K:" + nm))
        elif (not (xa_nt_rep(nm, nth(1, cx)) is None)):
            return xa_mty_nt_may_p(nm, m, cls, cx)
        else:
            return xa_mty_nom_may_p(nm, m, cls, cx)
    elif (pairp(tm) and al_equal(head(tm), "fn")):
        return al_equal(cls, "K:fn")
    else:
        return True

# True when every value of atom `(m . cls)` passes member `tm`'s test and is a value of `tm` (`ex`: the whole
# pattern type is exact).
def xa_mty_tm_covers_p(tm, m, cls, ex, cx):
    if (tm is None):
        return True
    elif al_equal(cls, "ANY"):
        return None
    elif (xa_mty_tm_may_p(tm, m, cls, cx) is None):
        return None
    elif al_equal(cls, "R"):
        return xa_mty_sub_p(m, tm, cx)
    elif (al_equal(cls, "VEC") and (not (xa_mty_nom(tm) is None))):
        return None
    elif (al_equal(cls, "MAP") and
        pairp(tm) and
        al_equal(head(tm), "g") and
        al_truthy(xa_gtrec_name_p(nth(1, tm)))):
        return None
    else:
        return (ex if al_truthy(ex) else xa_mty_sub_p(m, tm, cx))

# True when some member of `tms` satisfies `xa-mty-tm-may-p`.
def xa_mty_tms_may_p(tms, m, cls, cx):
    if (tms is None):
        return None
    elif al_truthy(xa_mty_tm_may_p(head(tms), m, cls, cx)):
        return True
    else:
        return xa_mty_tms_may_p(tail(tms), m, cls, cx)

# True when some member of `tms` covers the atom.
def xa_mty_tms_covers_p(tms, m, cls, ex, cx):
    if (tms is None):
        return None
    elif al_truthy(xa_mty_tm_covers_p(head(tms), m, cls, ex, cx)):
        return True
    else:
        return xa_mty_tms_covers_p(tail(tms), m, cls, ex, cx)

# `(members . exact-p)` of a raw pattern type.
def xa_mty_ty_info(rawt, cx):
    tr = xa_mty_ty_term(rawt, cx)
    return cons(xa_mty_members(head(tr), nth(0, cx)), xa_mty_exact_p(head(tr), tail(tr), cx))

# True when a record pattern summary (fields `fs`, closed flag) can never match record member `m`.
def xa_mty_pat_rec_disjoint_p(closed, fs, m, cx):
    fv = xa_gtrec_flat(m, nth(0, cx))
    return al_or(
        (xa_mty_omits_req_p(xa_gtrec_f_fields(fv), fs) if al_truthy(closed) else None),
        lambda: xa_mty_pat_key_clash_p(fs, fv, cx)
    )

# True when a closed pattern's field summaries `fs` omit a required key of record fields `rfs`.
def xa_mty_omits_req_p(rfs, fs):
    if (rfs is None):
        return None
    elif (al_truthy(nth(1, head(rfs))) and (assoc(head(head(rfs)), fs) is None)):
        return True
    else:
        return xa_mty_omits_req_p(tail(rfs), fs)

# True when a required pattern key is missing from a closed record, or a singleton literal sub-pattern meets a
# different singleton field type.
def xa_mty_pat_key_clash_p(fs, fv, cx):
    if (fs is None):
        return None
    else:
        pf = head(fs)
        rf = xa_gtrec_field(xa_gtrec_f_fields(fv), head(pf))
        sub = nth(2, pf)
        ft = (None if (rf is None) else xa_gtyp_deref(nth(2, rf), nth(0, cx)))
        if ((rf is None) and (xa_gtrec_f_open(fv) is None) and al_equal(nth(1, pf), "req")):
            return True
        elif (al_equal(head(sub), "sym") and
            al_truthy(xa_sym_lit_p(ft)) and
            (not al_equal(ft, ("sym:" + nth(1, sub))))):
            return True
        else:
            return xa_mty_pat_key_clash_p(tail(fs), fv, cx)

# Raises a checker diagnostic in the current function.
def xa_mty_err(cx, msg):
    raise RuntimeError(("Type error in " + (nth(4, cx) + (": " + msg))))

# Display of a raw pattern type (a refined alias shows its own name).
def xa_mty_raw_disp(rawt):
    if (al_equal(xa_mpat_hn(rawt), "__xa_refined") and
        pairp(tail(tail(rawt))) and
        stringp(nth(2, rawt))):
        return nth(2, rawt)
    else:
        return format_sexp(rawt)

# Display of a checker type term.
def xa_mty_fmt(t0, cx):
    if (t0 is None):
        return "any"
    else:
        return xa_gtyp_fmt_eval(t0, nth(0, cx), None)

# Predicate inclusion for a literal pattern of kind `k`.
def xa_mty_lit_may_p(k, cls):
    if al_equal(k, "str"):
        return al_equal(cls, "STR")
    elif al_equal(k, "fix"):
        return al_equal(cls, "FIX")
    elif al_equal(k, "big"):
        return al_equal(cls, "BIG")
    elif al_equal(k, "f64"):
        return al_equal(cls, "F64")
    elif al_equal(k, "vec"):
        return xa_mty_vecp_cls_p(cls)
    else:
        return True

# True when some summary of `ss` may match the atom.
def xa_mty_sums_may_p(ss, m, cls, cx):
    if (ss is None):
        return None
    elif al_truthy(xa_mty_sum_may_p(head(ss), m, cls, cx)):
        return True
    else:
        return xa_mty_sums_may_p(tail(ss), m, cls, cx)

# True when a value of atom `(m . cls)` may match an arm with summary `s`.
def xa_mty_sum_may_p(s, m, cls, cx):
    k = head(s)
    if al_equal(k, "or"):
        return xa_mty_sums_may_p(nth(1, s), m, cls, cx)
    elif al_equal(k, "w"):
        return True
    elif al_equal(cls, "ANY"):
        return True
    elif al_equal(k, "nil"):
        return al_equal(cls, "NIL")
    elif al_equal(k, "t"):
        return al_equal(cls, "T")
    elif al_equal(k, "sym"):
        return (al_equal(cls, "SYM") or al_equal(cls, ("SYM:" + nth(1, s))))
    elif al_equal(k, "lit"):
        return xa_mty_lit_may_p(nth(1, s), cls)
    elif al_equal(k, "pair"):
        return al_equal(cls, "PAIR")
    elif al_equal(k, "vec"):
        return xa_mty_vecp_cls_p(cls)
    elif al_equal(k, "ty"):
        return xa_mty_tms_may_p(head(xa_mty_ty_info(nth(1, s), cx)), m, cls, cx)
    elif al_equal(k, "rec"):
        return (
            al_equal(cls, "MAP") or
            (
                al_equal(cls, "R") and
                al_bool((xa_mty_pat_rec_disjoint_p(nth(1, s), nth(2, s), m, cx) is None))
            )
        )
    elif al_equal(k, "var"):
        return al_or(
            (xa_mty_vec_sym_p(m, nth(0, cx)) if al_equal(cls, "VEC") else None),
            lambda: (al_equal(cls, ("D:" + nth(2, s))) and al_equal(xa_mty_nom(m), nth(1, s)))
        )
    elif al_equal(k, "struct"):
        return al_or(
            (xa_mty_vec_sym_p(m, nth(0, cx)) if al_equal(cls, "VEC") else None),
            lambda: (al_equal(cls, "S") and al_equal(xa_mty_nom(m), nth(1, s)))
        )
    else:
        return True

# True when some summary of `ss` covers the atom.
def xa_mty_sums_covers_p(ss, m, cls, cx):
    if (ss is None):
        return None
    elif al_truthy(xa_mty_sum_covers_p(head(ss), m, cls, cx)):
        return True
    else:
        return xa_mty_sums_covers_p(tail(ss), m, cls, cx)

# True when every value of atom `(m . cls)` matches an (unguarded) arm with summary `s`.
def xa_mty_sum_covers_p(s, m, cls, cx):
    k = head(s)
    if al_equal(k, "or"):
        return xa_mty_sums_covers_p(nth(1, s), m, cls, cx)
    elif al_equal(k, "w"):
        return True
    elif al_equal(k, "nil"):
        return al_equal(cls, "NIL")
    elif al_equal(k, "t"):
        return al_equal(cls, "T")
    elif al_equal(k, "sym"):
        return al_equal(cls, ("SYM:" + nth(1, s)))
    elif al_equal(k, "pair"):
        return (al_equal(cls, "PAIR") if al_truthy(nth(1, s)) else None)
    elif al_equal(k, "ty"):
        return (
            (lambda ti: xa_mty_tms_covers_p(head(ti), m, cls, tail(ti), cx))(xa_mty_ty_info(nth(1, s), cx))
            if al_truthy(nth(2, s))
            else None
        )
    elif al_equal(k, "rec"):
        return xa_mty_rec_covers_p(nth(1, s), nth(2, s), m, cls, cx)
    elif al_equal(k, "var"):
        return (
            (al_equal(cls, ("D:" + nth(2, s))) and al_equal(xa_mty_nom(m), nth(1, s)))
            if al_truthy(nth(3, s))
            else None
        )
    elif al_equal(k, "struct"):
        return ((al_equal(cls, "S") and al_equal(xa_mty_nom(m), nth(1, s))) if al_truthy(nth(2, s)) else None)
    else:
        return None

# True when a record field sub-pattern summary accepts every value of field type `ft`.
def xa_mty_sub_ok_p(sub, ft, cx):
    d = xa_gtyp_deref(ft, nth(0, cx))
    if al_equal(head(sub), "w"):
        return True
    elif al_equal(head(sub), "sym"):
        return al_equal(d, ("sym:" + nth(1, sub)))
    elif al_equal(head(sub), "nil"):
        return al_equal(d, "nil")
    elif al_equal(head(sub), "rec"):
        return (
            xa_mty_rec_covers_p(nth(1, sub), nth(2, sub), d, "R", cx)
            if al_truthy(xa_gtrec_term_p(d))
            else None
        )
    elif al_equal(head(sub), "ty"):
        return (xa_mty_ty_covers_all_p(nth(1, sub), d, cx) if al_truthy(nth(2, sub)) else None)
    else:
        return None

# True when type pattern `rawt` covers every atom of type `d` (a nested type pattern on a record field).
def xa_mty_ty_covers_all_p(rawt, d, cx):
    ti = xa_mty_ty_info(rawt, cx)
    ms = xa_mty_members(d, nth(0, cx))
    return xa_mty_covers_atoms_p(xa_mty_atoms(ms, 0, nth(1, cx), None), ms, head(ti), tail(ti), cx)

# True when every atom is covered by some member of `tms`.
def xa_mty_covers_atoms_p(atoms, ms, tms, ex, cx):
    if (atoms is None):
        return True
    elif al_truthy(xa_mty_tms_covers_p(tms, nth(head(head(atoms)), ms), tail(head(atoms)), ex, cx)):
        return xa_mty_covers_atoms_p(tail(atoms), ms, tms, ex, cx)
    else:
        return None

# True when every pattern field summary matches every value of record view `fv`.
def xa_mty_rec_fields_ok_p(fs, fv, cx):
    if (fs is None):
        return True
    else:
        pf = head(fs)
        mode = nth(1, pf)
        rf = xa_gtrec_field(xa_gtrec_f_fields(fv), head(pf))
        ok = ((
            al_equal(mode, "dflt") or
            (
                al_equal(mode, "opt") and
                (
                    al_equal(head(nth(2, pf)), "w") or
                    (al_equal(head(nth(2, pf)), "nil") and al_bool((xa_gtrec_f_open(fv) is None)))
                )
            )
        ) if (rf is None) else (xa_mty_sub_ok_p(nth(2, pf), nth(2, rf), cx) if al_truthy(nth(1, rf)) else (None if al_equal(mode, "req") else (True if al_equal(mode, "dflt") else (al_equal(head(nth(2, pf)), "w") and True)))))
        return (xa_mty_rec_fields_ok_p(tail(fs), fv, cx) if al_truthy(ok) else None)

# True when every key of record fields `rfs` is listed in pattern fields `fs`.
def xa_mty_all_listed_p(rfs, fs):
    if (rfs is None):
        return True
    elif (assoc(head(head(rfs)), fs) is None):
        return None
    else:
        return xa_mty_all_listed_p(tail(rfs), fs)

# Record pattern coverage: a closed pattern listing every key of a closed record, or an open pattern listing only
# keys the record declares, with irrefutable (or the field's singleton) sub-patterns; `(record &open)` covers maps.
def xa_mty_rec_covers_p(closed, fs, m, cls, cx):
    if al_equal(cls, "MAP"):
        return (al_bool((not al_truthy(closed))) and al_bool((fs is None)))
    elif al_equal(cls, "R"):
        fv = xa_gtrec_flat(m, nth(0, cx))
        return (
            xa_mty_rec_fields_ok_p(fs, fv, cx)
            if al_truthy((
                True
                if (not al_truthy(closed))
                else (xa_mty_all_listed_p(xa_gtrec_f_fields(fv), fs) if (xa_gtrec_f_open(fv) is None) else None)
            ))
            else None
        )
    else:
        return None

# Atoms of `atoms` not covered by any summary of `sums`.
def xa_mty_uncovered(atoms, sums, ms, cx, acc):
    if (atoms is None):
        return reverse(acc)
    else:
        a = head(atoms)
        return xa_mty_uncovered(tail(atoms), sums, ms, cx, (acc if al_truthy(xa_mty_sums_covers_p(sums, nth(head(a), ms), tail(a), cx)) else cons(a, acc)))

# True when summary `s` may match some atom of `atoms`.
def xa_mty_any_may_p(s, atoms, ms, cx):
    if (atoms is None):
        return None
    elif al_truthy(xa_mty_sum_may_p(s, nth(head(head(atoms)), ms), tail(head(atoms)), cx)):
        return True
    else:
        return xa_mty_any_may_p(s, tail(atoms), ms, cx)

# Display of an atom for the exhaustiveness diagnostic.
def xa_mty_atom_disp(a, ms, cx):
    cls = tail(a)
    m = nth(head(a), ms)
    if al_equal(cls, "FIX"):
        return "i64"
    elif al_equal(cls, "BIG"):
        return "int outside i64"
    elif al_equal(cls, "F64"):
        return "f64"
    elif al_equal(cls, "STR"):
        return "str"
    elif al_equal(cls, "SYM"):
        return "sym"
    elif al_equal(cls, "T"):
        return "t"
    elif al_equal(cls, "NIL"):
        return "nil"
    elif al_equal(cls, "PAIR"):
        return "non-empty list"
    elif al_truthy(xa_mty_pfx_p(cls, "SYM:")):
        return ("'" + al_sub(cls, 4, al_len(cls)))
    elif al_truthy(xa_mty_pfx_p(cls, "D:")):
        return ("variant " + (al_sub(cls, 2, al_len(cls)) + (" of " + xa_mty_fmt(m, cx))))
    else:
        return xa_mty_fmt(m, cx)

# Admissibility (rule 2) of a top-level type pattern against the residual atoms.
def xa_mty_chk_admissible(s, res, ms, st, cx):
    tr = xa_mty_ty_term(nth(1, s), cx)
    tms = xa_mty_members(head(tr), nth(0, cx))
    ex = xa_mty_exact_p(head(tr), tail(tr), cx)
    return xa_mty_adm_loop(res, tms, head(tr), ex, nth(1, s), ms, st, cx)

# Walks the residual atoms for `xa-mty-chk-admissible`.
def xa_mty_adm_loop(res, tms, term, ex, rawt, ms, st, cx):
    if (res is None):
        return True
    else:
        a = head(res)
        m = nth(head(a), ms)
        cls = tail(a)
        if (al_truthy(xa_mty_tms_may_p(tms, m, cls, cx)) and
            (ex is None) and
            (al_equal(cls, "ANY") or (xa_mty_sub_p(m, term, cx) is None))):
            return xa_mty_err(cx, ("type pattern " + (xa_mty_raw_disp(rawt) + (" cannot be decided against " + (xa_mty_fmt(st, cx) + (": " + (xa_mty_fmt(m, cx) + (" passes the same runtime test (match " + (xa_mty_fmt(m, cx) + " first or test the elements)")))))))))
        else:
            return xa_mty_adm_loop(tail(res), tms, term, ex, rawt, ms, st, cx)

# Record members of `ms`.
def xa_mty_rec_members(ms, acc):
    if (ms is None):
        return reverse(acc)
    elif (pairp(head(ms)) and
        al_equal(head(head(ms)), "g") and
        al_truthy(xa_gtrec_name_p(nth(1, head(ms))))):
        return xa_mty_rec_members(tail(ms), cons(head(ms), acc))
    else:
        return xa_mty_rec_members(tail(ms), acc)

# Record pattern rules (rule 5) against a scrutinee with exactly one record member `r`: unknown keys and
# `:opt` on a required key.
def xa_mty_chk_rec_single(fs, r, cx):
    if (fs is None):
        return True
    else:
        pf = head(fs)
        fv = xa_gtrec_flat(r, nth(0, cx))
        rf = xa_gtrec_field(xa_gtrec_f_fields(fv), head(pf))
        if ((rf is None) and (xa_gtrec_f_open(fv) is None)):
            return xa_mty_err(cx, ("record pattern key " + (head(pf) + (" is not a key of " + xa_mty_fmt(r, cx)))))
        elif ((not (rf is None)) and al_truthy(nth(1, rf)) and (not al_equal(nth(1, pf), "req"))):
            return xa_mty_err(cx, ("key " + (head(pf) + (" is required in " + (xa_mty_fmt(r, cx) + "; drop :opt")))))
        else:
            return xa_mty_chk_rec_single(tail(fs), r, cx)

# Rule 5 for a top-level record arm `i`.
def xa_mty_chk_rec_arm(s, pat, i, atoms, ms, st, cx):
    rms = xa_mty_rec_members(ms, None)
    if (pairp(rms) and
        (tail(rms) is None) and
        (xa_mty_has_any_p(atoms) is None) and
        al_equal(xa_list_len(ms), 1)):
        return xa_mty_chk_rec_single(nth(2, s), head(rms), cx)
    elif (pairp(rms) and (tail(rms) is None)):
        return xa_mty_chk_rec_opt_only(nth(2, s), head(rms), cx)
    else:
        return True

# `:opt` on a key the single record member requires.
def xa_mty_chk_rec_opt_only(fs, r, cx):
    if (fs is None):
        return True
    else:
        pf = head(fs)
        rf = xa_gtrec_field(xa_gtrec_f_fields(xa_gtrec_flat(r, nth(0, cx))), head(pf))
        if ((not (rf is None)) and al_truthy(nth(1, rf)) and (not al_equal(nth(1, pf), "req"))):
            return xa_mty_err(cx, ("key " + (head(pf) + (" is required in " + (xa_mty_fmt(r, cx) + "; drop :opt")))))
        else:
            return xa_mty_chk_rec_opt_only(tail(fs), r, cx)

# Reachability (rule 8) and the never-matching arm diagnostic (rule 5).
def xa_mty_chk_reach(s, pat, i, res, atoms, ms, st, cx):
    if al_truthy(xa_mty_any_may_p(s, res, ms, cx)):
        return True
    elif (xa_mty_any_may_p(s, atoms, ms, cx) is None):
        return xa_mty_err(cx, ("match arm " + (str(i) + (" (" + (format_sexp(pat) + (") can never match " + xa_mty_fmt(st, cx)))))))
    else:
        return xa_mty_err(cx, ("unreachable match arm " + (str(i) + (" (" + (format_sexp(pat) + "): every value it matches is matched by an earlier arm")))))

# Missing variants recorded by the expander's matrix for data type `d`, or `'all` when `d` has no entry.
def xa_mty_info_missing(d, info):
    if (info is None):
        return sym("all")
    elif al_equal(head(head(info)), d):
        return nth(2, head(info))
    else:
        return xa_mty_info_missing(d, tail(info))

# Exhaustiveness (rule 7): every residual atom must be covered by the variant matrix, unless an `any` atom exists.
def xa_mty_chk_exhaust(res, atoms, ms, st, info, cx):
    if al_truthy(xa_mty_has_any_p(atoms)):
        return True
    elif (res is None):
        return True
    else:
        a = head(res)
        cls = tail(a)
        miss = (
            xa_mty_info_missing(xa_mty_nom(nth(head(a), ms)), info)
            if al_truthy(xa_mty_pfx_p(cls, "D:"))
            else sym("all")
        )
        if ((not al_eq(miss, sym("all"))) and
            (xa_mpat_member_equal_p(al_sub(cls, 2, al_len(cls)), miss) is None)):
            return xa_mty_chk_exhaust(tail(res), atoms, ms, st, info, cx)
        else:
            return xa_mty_err(cx, ("non-exhaustive match on " + (xa_mty_fmt(st, cx) + (": missing " + xa_mty_atom_disp(a, ms, cx)))))

# Walks the arms of a typed match: admissibility, record rules, reachability, then exhaustiveness.
def xa_mty_arm_loop(arms, i, res, atoms, ms, st, info, cx):
    if (arms is None):
        return xa_mty_chk_exhaust(res, atoms, ms, st, info, cx)
    else:
        a = head(arms)
        pat = nth(0, a)
        s = nth(1, a)
        _adm = (xa_mty_chk_admissible(s, res, ms, st, cx) if al_equal(head(s), "ty") else True)
        _rec = (xa_mty_chk_rec_arm(s, pat, i, atoms, ms, st, cx) if al_equal(head(s), "rec") else True)
        _reach = (True if al_truthy(nth(3, a)) else xa_mty_chk_reach(s, pat, i, res, atoms, ms, st, cx))
        nres = (res if al_truthy(nth(2, a)) else xa_mty_uncovered(res, [s], ms, cx, None))
        return xa_mty_arm_loop(tail(arms), (i + 1), nres, atoms, ms, st, info, cx)

# Analysis of a typed match over scrutinee type `st`.
def xa_mty_analyze(st, arms, info, cx):
    ms = xa_mty_members(st, nth(0, cx))
    atoms = xa_mty_atoms(ms, 0, nth(1, cx), None)
    return xa_mty_arm_loop(arms, 1, atoms, atoms, ms, st, info, cx)

# Analysis context from the checker state and the current `dyn`.
def xa_mty_cx(state, dyn):
    return [head(dyn), state[3], state[7], dyn, state[0]]

# Distinct member indices of `atoms` whose atom passes `pred` over `(m cls)` (`kind` selects the predicate).
def xa_mty_res_idx(atoms, ms, tms, cx, acc):
    if (atoms is None):
        return reverse(acc)
    else:
        a = head(atoms)
        return xa_mty_res_idx(tail(atoms), ms, tms, cx, (
            cons(head(a), acc)
            if ((xa_mpat_member_equal_p(head(a), acc) is None) and
                al_truthy(xa_mty_tms_may_p(tms, nth(head(a), ms), tail(a), cx)))
            else acc
        ))

# Join of candidate types; a `nil` candidate makes the join of the others optional (`str` + `nil` = `(? str)`)
# rather than leaving it to the gradual join.
def xa_mty_join_all(ts, dflt, dyn):
    if al_truthy(xa_mpat_member_equal_p("nil", ts)):
        r = xa_mty_join_raw(xa_mty_drop_nil(ts, None), "nil", dyn)
        return cons(("nil" if al_equal(head(r), "nil") else xa_gtyp_mk_opt(head(r))), tail(r))
    else:
        return xa_mty_join_raw(ts, dflt, dyn)

# Candidates other than `nil`.
def xa_mty_drop_nil(ts, acc):
    if (ts is None):
        return reverse(acc)
    elif al_equal(head(ts), "nil"):
        return xa_mty_drop_nil(tail(ts), acc)
    else:
        return xa_mty_drop_nil(tail(ts), cons(head(ts), acc))

# Joins a list of types into one `(type . dyn)`; an empty list yields `dflt`.
def xa_mty_join_raw(ts, dflt, dyn):
    if (ts is None):
        return cons(dflt, dyn)
    elif (tail(ts) is None):
        return cons(head(ts), dyn)
    else:
        r = xa_gtyp_join2(head(ts), nth(1, ts), dyn)
        return xa_mty_join_raw(cons(head(r), tail(tail(ts))), dflt, tail(r))

# Clips each candidate member to the pattern type: a member already a subtype keeps its type, else the type.
def xa_mty_clip(idxs, ms, term, cx, acc):
    if (idxs is None):
        return reverse(acc)
    else:
        m = nth(head(idxs), ms)
        return xa_mty_clip(tail(idxs), ms, term, cx, cons(
            (
                m
                if (al_truthy(xa_mty_sub_p(m, term, cx)) or al_truthy(xa_mty_same_adt_p(m, term, cx)))
                else term
            ),
            acc
        ))

# True when member `m` applies the parameterized nominal that a bare `"struct:<n>"` pattern type names (the variant
# arm of a `(D T)` member): the bare name unifies with no instance, so the member keeps its own type arguments.
def xa_mty_same_adt_p(m, term, cx):
    d = xa_gtyp_deref(m, nth(0, cx))
    return (
        stringp(term) and
        (
            pairp(d) and
            (
                al_equal(head(d), "g") and
                (pairp(tail(d)) and (stringp(nth(1, d)) and al_equal(term, ("struct:" + nth(1, d)))))
            )
        )
    )

# Residual atoms of type `st` after the prior unguarded arm summaries `pri`, with its members: `(atoms . ms)`.
def xa_mty_residual(st, pri, cx):
    ms = xa_mty_members(st, nth(0, cx))
    atoms = xa_mty_atoms(ms, 0, nth(1, cx), None)
    return cons((atoms if (pri is None) else xa_mty_uncovered(atoms, pri, ms, cx, None)), ms)

# Admissibility (rule 2) of a type-pattern marker over the static type `st` of the value it reads (the residual
# after `priors` at the top of an arm, the projection's type when nested); variant narrowing markers carry a fourth
# element and are exempt, since their arm's header test decides them.
def xa_mty_chk_adm_at(st, spec, cx):
    rs = xa_mty_residual(st, nth(2, spec), cx)
    return xa_mty_chk_admissible(["ty", nth(1, spec), True], head(rs), tail(rs), st, cx)

# Rule 4 binder type under `(: x T)`: the join of the residual members whose atoms may pass `T`, each clipped to
# `T`; returns `(type . dyn)`.
def xa_mty_binder_type(st, rawt, pri, cx):
    tr = xa_mty_ty_term(rawt, cx)
    term = xa_mty_open_adt(head(tr), cx)
    rs = xa_mty_residual(st, pri, cx)
    tms = xa_mty_members(term, nth(0, cx))
    idxs = xa_mty_res_idx(head(rs), tail(rs), tms, cx, None)
    return xa_mty_join_all(xa_mty_clip(idxs, tail(rs), term, cx, None), term, nth(3, cx))

# A bare `"struct:<n>"` naming a parameterized ADT with no effect parameter becomes `(n ? ...)`, so an `any` member
# clipped to a variant arm's type still reaches that ADT's accessors; any other type is returned unchanged.
def xa_mty_open_adt(term, cx):
    n = (
        al_sub(term, 7, al_len(term))
        if (stringp(term) and (al_len(term) > 7) and al_equal(al_sub(term, 0, 7), "struct:"))
        else ""
    )
    tm = (None if al_equal(n, "") else xa_sb_get_val((" ?typmeta:" + n), nth(1, cx)))
    if (pairp(tm) and (nth(0, tm) > 0) and al_truthy(xa_mty_no_eff_params_p(nth(1, tm)))):
        return ["g", n, xa_mty_nils(nth(0, tm), None)]
    else:
        return term

# True when no declared parameter name carries the effect `!` prefix.
def xa_mty_no_eff_params_p(ps):
    if (ps is None):
        return True
    elif (stringp(head(ps)) and (al_len(head(ps)) > 0) and al_equal(al_at(head(ps), 0), 33)):
        return None
    else:
        return xa_mty_no_eff_params_p(tail(ps))

# A list of `n` gradual (`nil`) type arguments.
def xa_mty_nils(n, acc):
    if (n > 0):
        return xa_mty_nils((n - 1), cons(None, acc))
    else:
        return acc

# Field type of key `k` (mode `req`, `opt`, `dflt`) contributed by one member, or `'none` when it contributes
# nothing (a closed record lacking the key under `req`/`dflt`, a non-map member); under `opt` such a record
# contributes `nil`, the value an absent key binds.
def xa_mty_member_field(m, k, mode, cx):
    if (m is None):
        return None
    elif (pairp(m) and al_equal(head(m), "g") and al_truthy(xa_gtrec_name_p(nth(1, m)))):
        fv = xa_gtrec_flat(m, nth(0, cx))
        rf = xa_gtrec_field(xa_gtrec_f_fields(fv), k)
        if (rf is None):
            if al_truthy(xa_gtrec_f_open(fv)):
                return None
            elif al_equal(mode, "opt"):
                return "nil"
            else:
                return sym("none")
        elif (al_equal(mode, "opt") and (nth(1, rf) is None)):
            return xa_gtyp_mk_opt(nth(2, rf))
        else:
            return nth(2, rf)
    elif (pairp(m) and al_equal(head(m), "g") and al_equal(nth(1, m), "map") and pairp(tail(nth(2, m)))):
        v = nth(1, nth(2, m))
        if al_equal(mode, "opt"):
            return xa_gtyp_mk_opt(v)
        else:
            return v
    elif al_equal(m, "map"):
        return None
    else:
        return sym("none")

# Field types of the residual members (distinct indices) of a record position.
def xa_mty_field_cands(atoms, ms, k, mode, cx, seen, acc):
    if (atoms is None):
        return reverse(acc)
    else:
        i = head(head(atoms))
        if al_truthy(xa_mpat_member_equal_p(i, seen)):
            return xa_mty_field_cands(tail(atoms), ms, k, mode, cx, seen, acc)
        else:
            ft = xa_mty_member_field(nth(i, ms), k, mode, cx)
            return xa_mty_field_cands(tail(atoms), ms, k, mode, cx, cons(i, seen), (acc if al_eq(ft, sym("none")) else cons(ft, acc)))

# Rule 4 field type over every record, map and `any` member the position may hold; returns `(type . dyn)`.
def xa_mty_field_type(st, k, mode, pri, cx):
    rs = xa_mty_residual(st, pri, cx)
    return xa_mty_join_all(xa_mty_field_cands(head(rs), tail(rs), str(k), string_downcase(str(mode)), cx, None, None), None, nth(3, cx))

# Non-`nil` part of a type (for `__xa_nn`).
def xa_mty_nonnil(t0, subst):
    d = xa_gtyp_deref(t0, subst)
    if (pairp(d) and al_equal(head(d), "?")):
        return nth(1, d)
    else:
        return d

# Synchronously types expression `e` in `env`; returns `(type . dyn)`.
def xa_mty_sync(e, env, state, dyn):
    return xa_gtyp_eval(e, env, None, state, dyn)

# Joins the types of several static descriptors (one per `or` alternative); returns `(type . dyn)`.
def xa_mty_msrc(sdxs, env, state, dyn, acc):
    if (sdxs is None):
        return xa_mty_join_all(reverse(acc), None, dyn)
    else:
        r = xa_mty_sync(head(sdxs), env, state, dyn)
        return xa_mty_msrc(tail(sdxs), env, state, tail(r), cons(head(r), acc))

# Types a defaulted field's default against the field type (rule 5 default diagnostic); returns `(type . dyn)`.
def xa_mty_eval_dflt(spec, e, env, state, dyn):
    mr = xa_mty_sync(nth(1, spec), env, state, dyn)
    fr = xa_mty_field_type(head(mr), nth(2, spec), sym("dflt"), nth(3, spec), xa_mty_cx(state, tail(mr)))
    exp = head(fr)
    dr = xa_mty_sync(e, env, state, tail(fr))
    if (exp is None):
        return dr
    elif al_truthy(head(xa_gtyp_unify_one(head(dr), exp, tail(dr)))):
        return cons(exp, tail(dr))
    else:
        return xa_mty_err(xa_mty_cx(state, tail(dr)), ("record pattern default for " + (str(nth(2, spec)) + (" expected " + (xa_mty_fmt(exp, xa_mty_cx(state, tail(dr))) + (", got " + xa_mty_fmt(head(dr), xa_mty_cx(state, tail(dr)))))))))

# Evaluates a Wave-T18 marker for the generic checker (dispatched from `xa-gtyp-eval-uniq` before any ADT field
# marker): binder types come from the spec, never from the wrapped probe read.
def xa_mty_eval(spec, args, env, kstk, state, dyn):
    hd = str(head(spec))
    e = nth(1, args)
    if al_equal(hd, "__xa_many"):
        return xa_gtyp_cont(None, env, kstk, state, dyn)
    elif al_equal(hd, "__xa_nn"):
        r = xa_mty_sync(e, env, state, dyn)
        return xa_gtyp_cont(xa_mty_nonnil(head(r), head(tail(r))), env, kstk, state, tail(r))
    elif al_equal(hd, "__xa_mty"):
        r = xa_mty_sync(e, env, state, dyn)
        cx = xa_mty_cx(state, tail(r))
        _adm = (True if pairp(tail(tail(tail(spec)))) else xa_mty_chk_adm_at(head(r), spec, cx))
        bt = xa_mty_binder_type(head(r), nth(1, spec), nth(2, spec), cx)
        return xa_gtyp_cont(head(bt), env, kstk, state, tail(bt))
    elif al_equal(hd, "__xa_msrc"):
        r = xa_mty_msrc(tail(spec), env, state, dyn, None)
        return xa_gtyp_cont(head(r), env, kstk, state, tail(r))
    elif al_equal(hd, "__xa_mfld"):
        r = xa_mty_sync(nth(1, spec), env, state, dyn)
        ft = xa_mty_field_type(head(r), nth(2, spec), nth(3, spec), nth(4, spec), xa_mty_cx(state, tail(r)))
        return xa_gtyp_cont(head(ft), env, kstk, state, tail(ft))
    elif al_equal(hd, "__xa_mdflt"):
        r = xa_mty_eval_dflt(spec, e, env, state, dyn)
        return xa_gtyp_cont(head(r), env, kstk, state, tail(r))
    elif al_equal(hd, "__xa_mchk"):
        r = xa_mty_sync(nth(1, spec), env, state, dyn)
        return xa_gtyp_cont("bool", env, kstk, state, tail(r))
    else:
        r = xa_mty_sync(nth(1, spec), env, state, dyn)
        _a = xa_mty_analyze(head(r), nth(2, spec), nth(3, spec), xa_mty_cx(state, tail(r)))
        return xa_gtyp_eval(e, env, kstk, state, tail(r))

