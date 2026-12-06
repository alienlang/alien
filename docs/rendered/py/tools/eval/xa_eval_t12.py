# [Alien pure view (python) | 83 fns, 0 structs | 0 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Recognizes the reader's spelling of a singleton symbol literal type: `'ok` arrives as `(quote ok)`.
def xae_t12_quote_type_p(texpr) -> bool:
    return (
        pairp(texpr) and
        (
            symbolp(head(texpr)) and
            (
                al_bool((not (head(texpr) is None))) and
                (
                    al_equal(string_downcase(str(head(texpr))), "quote") and
                    (pairp(tail(texpr)) and al_bool((tail(tail(texpr)) is None)))
                )
            )
        )
    )

# Lowercase payload name of a singleton type, or nil when the quoted payload cannot inhabit one
# (a list, string, number, or the reserved nil/t/_ spellings).
def xae_t12_singleton_name(texpr):
    p = head(tail(texpr))
    if (symbolp(p) and (not (p is None))):
        low = string_downcase(str(p))
        if (al_equal(low, "nil") or al_equal(low, "t") or al_equal(low, "_")):
            return None
        else:
            return low
    else:
        return None

# Validates a singleton symbol literal type, returning its lowercase name and rejecting every other payload.
def xae_t12_chk_singleton(texpr):
    low = xae_t12_singleton_name(texpr)
    if (low is None):
        return xae_raise(("Type error: invalid singleton symbol literal type " + xae_format_sexp(texpr) + " (only a plain symbol inhabits a singleton)"))
    else:
        return low

# Runtime descriptor of a validated singleton symbol literal type.
def xae_t12_singleton_pt(texpr) -> str:
    return ("sym:" + xae_t12_chk_singleton(texpr))

# Guard for a `sym:<name>` descriptor: only that one symbol inhabits it (symbols are case-insensitive).
def xae_t12_singleton_ok_p(pt: str, v) -> bool:
    return (
        symbolp(v) and
        (al_bool((not (v is None))) and al_equal(string_downcase(str(v)), al_sub(pt, 4, al_len(pt))))
    )

# Recognizes a length-variable vector descriptor `xlen:<head>:<var>`, built for `(f64-vec N)` with a symbolic N.
def xae_t12_lenvar_pt_p(pt) -> bool:
    return (xae_str_pfx_p(pt, "xlen:") if stringp(pt) else None)

# Container head name of a length-variable descriptor (`vec`, `f64-vec`, `u8-vec`, ...).
def xae_t12_lenvar_head(pt: str) -> str:
    return al_sub(pt, 5, string_find(pt, ":", 5))

# Length-variable name carried by a length-variable descriptor.
def xae_t12_lenvar_var(pt: str) -> str:
    return al_sub(pt, al_wrap((string_find(pt, ":", 5) + 1)), al_len(pt))

# Readable spelling of a length-indexed vector type for guard diagnostics.
def xae_t12_lenvar_name(pt: str) -> str:
    return ("(" + xae_t12_lenvar_head(pt) + " " + xae_t12_lenvar_var(pt) + ")")

# Descriptor prefix a resolved concrete length uses, per length-indexed family.
def xae_t12_len_pfx(hd: str) -> str:
    if al_equal(hd, "vec"):
        return "vecn:"
    else:
        return xae_typed_vec_pfx(hd)

# Builds the erased length-variable descriptor for one length-indexed container head.
def xae_t12_lenvar_pt(hd: str, x) -> str:
    return ("xlen:" + hd + ":" + string_downcase(str(x)))

# True for a length index spelled as a header type variable rather than an integer literal: a plain symbol that
# is not a builtin type name, so `(vec i64 str)` keeps reporting its own arity error.
def xae_t12_len_sym_p(x) -> bool:
    return (
        symbolp(x) and
        (
            al_bool((not (x is None))) and
            (
                al_bool((not al_eq(x, True))) and
                (
                    al_bool((not al_truthy(xae_sym_bang_p(x)))) and
                    al_bool((not al_truthy(xae_known_type_sym_p(x))))
                )
            )
        )
    )

# Rejects a symbolic length index that no enclosing generic header declares, so a typo never erases silently.
def xae_t12_chk_lenvar_scope(x, tpset, texpr):
    if (al_truthy(xae_t12_len_sym_p(x)) and (not (string_downcase(str(x)) in tpset))):
        return xae_raise(("Type error: undeclared length variable " + string_downcase(str(x)) + " in " + xae_format_sexp(texpr)))
    else:
        return True

# Element count of any length-indexed container value, or -1 when the value carries no length.
def xae_t12_val_len(v) -> int:
    if isinstance(v, list):
        return al_len(v)
    elif isinstance(v, list):
        return al_len(v)
    elif isinstance(v, list):
        return al_len(v)
    elif isinstance(v, list):
        return al_len(v)
    elif isinstance(v, list):
        return al_len(v)
    elif al_truthy(xae_plain_vec_p(v)):
        return al_len(v)
    else:
        return -1

# True when any parameter descriptor carries a length variable; the only case the entry equality check runs.
def xae_t12_any_lenvar_p(pts) -> bool:
    return (
        al_or(xae_t12_lenvar_pt_p(head(pts)), lambda: xae_t12_any_lenvar_p(tail(pts)))
        if pairp(pts)
        else None
    )

# Length bound to a length variable by the first parameter annotated with it, or -1 when none supplies one.
def xae_t12_lookup_lenvar(var: str, pts, vals) -> int:
    if ((pts is None) or (vals is None)):
        return -1
    elif (al_truthy(xae_t12_lenvar_pt_p(head(pts))) and al_equal(xae_t12_lenvar_var(head(pts)), var)):
        return xae_t12_val_len(head(vals))
    else:
        return xae_t12_lookup_lenvar(var, tail(pts), tail(vals))

# Walks the parameter descriptors once, trapping as soon as two parameters sharing a length variable disagree.
def xae_t12_lenvar_loop(pts, vals, seen, cname: str):
    if ((pts is None) or (vals is None)):
        return True
    elif (not al_truthy(xae_t12_lenvar_pt_p(head(pts)))):
        return xae_t12_lenvar_loop(tail(pts), tail(vals), seen, cname)
    else:
        var = xae_t12_lenvar_var(head(pts))
        l = xae_t12_val_len(head(vals))
        prev = seen.get(var)
        if (l < 0):
            return xae_t12_lenvar_loop(tail(pts), tail(vals), seen, cname)
        elif (prev is None):
            return xae_t12_lenvar_loop(tail(pts), tail(vals), map_put(seen, var, l), cname)
        elif al_equal(prev, l):
            return xae_t12_lenvar_loop(tail(pts), tail(vals), seen, cname)
        else:
            return xae_raise(("Type error: length variable " + var + " in " + cname + ": expected " + str(prev) + ", got " + str(l)))

# Entry guard enforcing that every parameter annotated with one length variable has the same length.
def xae_t12_check_lenvars(pts, vals, cname: str):
    if al_truthy(xae_t12_any_lenvar_p(pts)):
        return xae_t12_lenvar_loop(pts, vals, {}, cname)
    else:
        return True

# Resolves a `-> (f64-vec N)` return descriptor against the call's actual argument lengths so the exit guard
# checks exactly the length the entry guard bound; every other return descriptor passes through untouched.
def xae_t12_rt_lenvar(rt, pts, vals):
    if (not al_truthy(xae_t12_lenvar_pt_p(rt))):
        return rt
    else:
        hd = xae_t12_lenvar_head(rt)
        l = xae_t12_lookup_lenvar(xae_t12_lenvar_var(rt), pts, vals)
        if (l < 0):
            return hd
        else:
            return (xae_t12_len_pfx(hd) + str(l))

# Heads that already spell a parameterized constructor or a quoted singleton, so they never base a refinement.
def xae_t12_refine_bad_head_p(s: str) -> bool:
    return al_or(
        xae_builtin_type_ctor_p(s),
        lambda: al_or(xae_typed_vec_head_p(s), lambda: al_equal(s, "quote"))
    )

# True when every element of a proper list is a pair, the shape each refinement predicate must have.
def xae_t12_all_pairs_p(xs) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif (not pairp(head(xs))):
        return None
    else:
        return xae_t12_all_pairs_p(tail(xs))

# True for a usable refinement binder: a non-nil symbol that is not the reserved nil/t/_ spelling.
def xae_t12_binder_p(b) -> bool:
    return (
        (
            (
                lambda s:
                    (
                        al_bool((not al_equal(s, "t"))) and
                        (al_bool((not al_equal(s, "_"))) and al_bool((not al_equal(s, "nil"))))
                    )
            )(string_downcase(str(b)))
            if (not (b is None))
            else None
        )
        if symbolp(b)
        else None
    )

# Shape-only refinement test for the `!`-annotation pre-pass, which has no declaration scope to consult.
def xae_t12_refine_shape_p(texpr) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                xae_t12_all_pairs_p(tail(tail(texpr)))
                                if al_truthy(xae_t12_binder_p(head(tail(texpr))))
                                else None
                            )
                            if (not al_truthy(xae_t12_refine_bad_head_p(string_downcase(str(head(texpr))))))
                            else None
                        )
                        if (not al_truthy(xae_sym_bang_p(head(texpr))))
                        else None
                    )
                    if (not (head(texpr) is None))
                    else None
                )
                if symbolp(head(texpr))
                else None
            )
            if (xae_proper_list_len_loop(texpr, 0) >= 3)
            else None
        )
        if pairp(texpr)
        else None
    )

# True when a refinement head names a non-parameterized type: an atomic builtin, a 0-arity user type, or
# another refinement alias.  This is what tells `(i64 p (>= p 0))` apart from `(Map2 k (list v))`.
def xae_t12_refine_base_p(hd, smap, tpset) -> bool:
    s = string_downcase(str(hd))
    return (
        al_or(
            xae_atomic_type_sym_p(hd),
            lambda: (
                lambda ar:
                    (al_bool((not (ar is None))) and al_bool(al_num_eq(ar, 0)))
            )(xae_lookup_tdecl_arity(s, smap))
        )
        if (not (s in tpset))
        else None
    )

# Recognizes a Wave-T12 refinement type expression `(Base b p1 ...)` in a declaration scope.
def xae_t12_refine_p(texpr, smap, tpset) -> bool:
    return (
        xae_t12_refine_base_p(head(texpr), smap, tpset)
        if al_truthy(xae_t12_refine_shape_p(texpr))
        else None
    )

# Substitutes a refinement binder throughout a predicate expression, leaving quoted data untouched.
def xae_t12_subst_sym(e, from_: str, to):
    if (symbolp(e) and (not (e is None)) and al_equal(string_downcase(str(e)), from_)):
        return to
    elif (pairp(e) and
        symbolp(head(e)) and
        (not (head(e) is None)) and
        al_equal(string_downcase(str(head(e))), "quote")):
        return e
    elif pairp(e):
        return cons(xae_t12_subst_sym(head(e), from_, to), xae_t12_subst_sym(tail(e), from_, to))
    else:
        return e

# Renames the binder of every predicate in a refinement's predicate list.
def xae_t12_subst_preds(ps, from_: str, to, acc):
    if (not pairp(ps)):
        return reverse(acc)
    else:
        return xae_t12_subst_preds(tail(ps), from_, to, cons(xae_t12_subst_sym(head(ps), from_, to), acc))

# Merges an expanded base into one refinement: a refined base contributes its own predicates first, renamed to
# this binder, so a chained alias reads as the conjunction of the whole chain with the outermost clause last.
def xae_t12_refine_merge(eb, b, preds, smap, tpset):
    if al_truthy(xae_t12_refine_p(eb, smap, tpset)):
        return cons(
            head(eb),
            cons(
                b,
                append(xae_t12_subst_preds(tail(tail(eb)), string_downcase(str(head(tail(eb)))), b, None), preds)
            )
        )
    else:
        return cons(eb, cons(b, preds))

# Validates a refinement in a type position: its base must be a legal non-parameterized type, and at least one
# predicate must be present (the shape test already requires each to be a pair).
def xae_t12_validate_refine(texpr, smap, tpset, effset):
    xae_validate_type_expr(head(texpr), smap, tpset, effset, None, None)
    if pairp(tail(tail(texpr))):
        return True
    else:
        return xae_raise(("Type error: refinement " + xae_format_sexp(texpr) + " needs at least one predicate"))

# Module-pass check that a refinement head names a non-parameterized type, given the module rewriter's own
# arity maps.  It is what keeps `(Pair2 k (list v))` on a two-parameter type from reading as a refinement.
def xae_t12_mod_refine_base_arity_p(hd, typs, aliases, modmap, tpset) -> bool:
    s = string_downcase(str(hd))
    return (
        al_or(
            xae_atomic_type_sym_p(hd),
            lambda: (
                lambda ar:
                    (al_bool((not (ar is None))) and al_bool(al_num_eq(ar, 0)))
            )(xae_mod_lookup_type_arity(s, typs, aliases, modmap))
        )
        if (not (s in tpset))
        else None
    )

# Same check against a module rewrite env, for the type and macro-template rewriters.  The caller gates this
# behind the cheap shape test, so the arity maps are only built for refinement-shaped nodes.
def xae_t12_mod_refine_base_p(hd, tpset, env) -> bool:
    return xae_t12_mod_refine_base_arity_p(hd, xae_mod_all_types_map(env), al_at(env, 5), al_at(env, 6), tpset)

# Cheap pre-test before any alias expansion: only a refinement expression itself, or a symbol naming a
# non-generic alias, can expand into a refinement.  Every other annotation is left alone so a malformed one
# keeps reporting its own diagnostic, in its own order.
def xae_t12_maybe_refined_p(texpr, smap, tpset) -> bool:
    return al_or(
        xae_t12_refine_p(texpr, smap, tpset),
        lambda: (
            (
                (
                    (
                        (
                            lambda arec:
                                (al_bool((not (arec is None))) and al_bool((al_at(arec, 0) is None)))
                        )(xae_lookup_alias(string_downcase(str(texpr)), smap))
                        if (not (string_downcase(str(texpr)) in tpset))
                        else None
                    )
                    if (not al_truthy(xae_sym_bang_p(texpr)))
                    else None
                )
                if (not (texpr is None))
                else None
            )
            if symbolp(texpr)
            else None
        )
    )

# Expands a surface type and, when it refines a base type, reports (binder-name . predicates); nil otherwise.
def xae_t12_refine_of(texpr, smap, tpset):
    if (not al_truthy(xae_t12_maybe_refined_p(texpr, smap, tpset))):
        return None
    else:
        et = xae_expand_type(texpr, smap, tpset, {}, {})
        if al_truthy(xae_t12_refine_p(et, smap, tpset)):
            return cons(string_downcase(str(head(tail(et)))), tail(tail(et)))
        else:
            return None

# Refinement predicates of a type annotation rewritten onto a concrete name: a parameter, a field, or `result`.
def xae_t12_preds_for(texpr, smap, tpset, to):
    r = xae_t12_refine_of(texpr, smap, tpset)
    if (r is None):
        return None
    else:
        return xae_t12_subst_preds(tail(r), head(r), to, None)

# Conjoins a refinement's predicates into one expression (implicit conjunction), or nil when there are none.
def xae_t12_conj(ps):
    if (ps is None):
        return None
    elif (tail(ps) is None):
        return head(ps)
    else:
        return cons(sym("and"), ps)

# Splits a refinement return annotation (`-> Port`, `-> (i64 r (>= r 0))`) into its base type and the
# conjunction of its predicates over `result`; nil when the annotation carries no refinement at all.
def xae_t12_ret_refine(rawret, smap, tpset):
    ps = xae_t12_preds_for(rawret, smap, tpset, sym("result"))
    if (ps is None):
        return None
    else:
        return cons(
            (head(rawret) if al_truthy(xae_t12_refine_p(rawret, smap, tpset)) else rawret),
            xae_t12_conj(ps)
        )

# Constructor `requires` clauses for a declaration's fields: each refined field's predicates rewritten onto that
# field's own constructor parameter, in field order.
def xae_t12_field_reqs(raw_fields, fields, smap, tpset):
    if ((not pairp(raw_fields)) or (not pairp(fields))):
        return None
    else:
        return append(
            (
                xae_t12_preds_for(head(tail(head(raw_fields))), smap, tpset, head(fields))
                if (pairp(head(raw_fields)) and pairp(tail(head(raw_fields))))
                else None
            ),
            xae_t12_field_reqs(tail(raw_fields), tail(fields), smap, tpset)
        )

# Per-field `requires` clauses for the generated functional updaters, rewritten onto the updater's `nv` parameter.
def xae_t12_field_upd_reqs(raw_fields, smap, tpset):
    if (not pairp(raw_fields)):
        return None
    else:
        return cons(
            (
                xae_t12_preds_for(head(tail(head(raw_fields))), smap, tpset, sym("nv"))
                if (pairp(head(raw_fields)) and pairp(tail(head(raw_fields))))
                else None
            ),
            xae_t12_field_upd_reqs(tail(raw_fields), smap, tpset)
        )

# True when a lowercase name is one of a closed union's singleton members.
def xae_t12_mem_p(s: str, mems) -> bool:
    return ((True if al_equal(head(mems), s) else xae_t12_mem_p(s, tail(mems))) if pairp(mems) else None)

# Members of a closed union that no `case` arm key covers, in declaration order.
def xae_t12_missing(mems, keys, acc):
    if (not pairp(mems)):
        return reverse(acc)
    elif al_truthy(xae_t12_mem_p(head(mems), keys)):
        return xae_t12_missing(tail(mems), keys, acc)
    else:
        return xae_t12_missing(tail(mems), keys, cons(head(mems), acc))

# Renders a singleton member list as the `'get | 'post` spelling used in every T12 case diagnostic.
def xae_t12_mems_name(mems, acc: str) -> str:
    if (not pairp(mems)):
        return acc
    else:
        return xae_t12_mems_name(tail(mems), (("'" + head(mems)) if al_equal(acc, "") else (acc + " | '" + head(mems))))

# Collects the singleton member names of a closed union, or nil when any member is not a singleton (a mixed
# union such as `(or 'ok str)` is deliberately not exhaustiveness-checked).
def xae_t12_singleton_members(ms, acc):
    if (not pairp(ms)):
        return reverse(acc)
    elif (not al_truthy(xae_t12_quote_type_p(head(ms)))):
        return None
    else:
        nm = xae_t12_singleton_name(head(ms))
        if (nm is None):
            return None
        else:
            return xae_t12_singleton_members(tail(ms), cons(nm, acc))

# Static type of one annotation for the T12 audits: a closed singleton union, a declared struct/ADT, or nil.
def xae_t12_static_ty(texpr, smap, tpset, noms):
    et = xae_expand_type(texpr, smap, tpset, {}, {})
    if al_truthy(xae_t12_quote_type_p(et)):
        nm = xae_t12_singleton_name(et)
        if (nm is None):
            return None
        else:
            return cons(sym("syms"), [nm])
    elif (pairp(et) and
        symbolp(head(et)) and
        (not (head(et) is None)) and
        al_equal(string_downcase(str(head(et))), "or")):
        ms = xae_t12_singleton_members(tail(et), None)
        if (ms is None):
            nm = xae_t12_union_nom(tail(et), noms)
            if (nm is None):
                return None
            else:
                return cons(sym("nom"), nm)
        else:
            return cons(sym("syms"), ms)
    elif (symbolp(et) and (not (et is None)) and (string_downcase(str(et)) in noms)):
        return cons(sym("nom"), string_downcase(str(et)))
    else:
        return None

# First declared struct or ADT member of a closed union, so narrowing a union away is not a back door into a
# struct value: the store seal fires on `(or Pt1 Pt2)` exactly as it does on `Pt1`.
def xae_t12_union_nom(ms, noms):
    if (not pairp(ms)):
        return None
    elif (symbolp(head(ms)) and (not (head(ms) is None)) and (string_downcase(str(head(ms))) in noms)):
        return string_downcase(str(head(ms)))
    else:
        return xae_t12_union_nom(tail(ms), noms)

def xae_t12_case_keys(cls, acc, dflt):
    if (not pairp(cls)):
        return (reverse(acc), dflt)
    else:
        cl = head(cls)
        if (not pairp(cl)):
            return xae_t12_case_keys(tail(cls), acc, dflt)
        else:
            chd = head(cl)
            if (symbolp(chd) and
                (not (chd is None)) and
                al_truthy((lambda s: (al_equal(s, "else") or al_equal(s, "t")))(string_downcase(str(chd))))):
                return xae_t12_case_keys(tail(cls), acc, True)
            elif pairp(chd):
                return xae_t12_case_keys(tail(cls), xae_rev_append(chd, acc), dflt)
            elif (chd is None):
                return xae_t12_case_keys(tail(cls), acc, dflt)
            else:
                return xae_t12_case_keys(tail(cls), cons(chd, acc), dflt)

# Rejects the `(quote s)` key spelling: `case` datums are unevaluated, so it compares against a two-element
# list and can never match the symbol the scrutinee holds.
def xae_t12_reject_quoted_key(k):
    nm = xae_t12_singleton_name(k)
    return xae_raise(("Type error: case key " + xae_format_sexp(k) + " never matches a symbol (case keys are unevaluated datums); write the bare key (" + ("sym" if (nm is None) else nm) + ")"))

# Checks each `case` key of a closed singleton-union scrutinee: non-members are unreachable and repeats are
# duplicates, whether they repeat across arms or inside one arm's key list. `open` (a catch-all over a lone
# singleton, matching the compiler's open dispatch) skips the reachability test but still rejects quoted
# and repeated keys.
def xae_t12_chk_case_keys(keys, mems, seen, open):
    if (not pairp(keys)):
        return True
    else:
        k = head(keys)
        if al_truthy(xae_t12_quote_type_p(k)):
            return xae_t12_reject_quoted_key(k)
        elif (al_truthy(open) and (not (symbolp(k) and (not (k is None))))):
            return xae_t12_chk_case_keys(tail(keys), mems, seen, open)
        elif (not (symbolp(k) and (not (k is None)))):
            return xae_raise(("Type error: unreachable case arm key " + xae_format_sexp(k) + ": not a member of " + xae_t12_mems_name(mems, "")))
        elif (string_downcase(str(k)) in seen):
            return xae_raise(("Type error: duplicate case arm key '" + string_downcase(str(k))))
        elif ((not al_truthy(open)) and (not al_truthy(xae_t12_mem_p(string_downcase(str(k)), mems)))):
            return xae_raise(("Type error: unreachable case arm key '" + string_downcase(str(k)) + ": not a member of " + xae_t12_mems_name(mems, "")))
        else:
            return xae_t12_chk_case_keys(tail(keys), mems, map_put(seen, string_downcase(str(k)), True), open)

# Lowercase names of the collected `case` keys, for the coverage comparison against the union's members.
def xae_t12_key_names(keys, acc):
    if (not pairp(keys)):
        return reverse(acc)
    else:
        return xae_t12_key_names(tail(keys), cons(string_downcase(str(head(keys))), acc))

# Full static audit of one `case` over a closed singleton union: key legality, then coverage when no default arm
# absorbs the remaining members. Like the compiler, a catch-all over a lone singleton is an open dispatch
# (that singleton may be a literal or an `(eq x 'a)` narrowing), so only a 2+ member union keeps reachability.
def xae_t12_chk_case_arms(mems, cls):
    keys, dflt = xae_t12_case_keys(cls, None, None)
    xae_t12_chk_case_keys(keys, mems, {}, (al_bool((not pairp(tail(mems)))) if al_truthy(dflt) else None))
    if al_truthy(dflt):
        return True
    else:
        miss = xae_t12_missing(mems, xae_t12_key_names(keys, None), None)
        if (miss is None):
            return True
        else:
            return xae_raise(("Type error: non-exhaustive case over " + xae_t12_mems_name(mems, "") + ": missing " + xae_t12_mems_name(miss, "")))

# Looks up the audited static type a name carries in the current scope, or nil for anything untracked.
def xae_t12_env_ty(x, env):
    if (symbolp(x) and (not (x is None))):
        return env.get(string_downcase(str(x)))
    else:
        return None

# Walks a list of expressions for the T12 static audits.
def xae_t12_walk_list(xs, env, noms, smap):
    if pairp(xs):
        xae_t12_walk(head(xs), env, noms, smap)
        return xae_t12_walk_list(tail(xs), env, noms, smap)
    else:
        return True

# Records one typed binder's audited static type, forgetting any outer name it shadows.
def xae_t12_bind_one(p, env, noms, smap, tpset):
    if (symbolp(p) and (not (p is None))):
        return map_put(env, string_downcase(str(p)), None)
    elif (pairp(p) and symbolp(head(p)) and (not (head(p) is None)) and pairp(tail(p))):
        return map_put(env, string_downcase(str(head(p))), xae_t12_static_ty(head(tail(p)), smap, tpset, noms))
    else:
        return env

# Extends a scope with every binder of a parameter or binder list, typed entries included.
def xae_t12_bind_params(ps, env, noms, smap, tpset):
    if (not pairp(ps)):
        return env
    else:
        return xae_t12_bind_params(tail(ps), xae_t12_bind_one(head(ps), env, noms, smap, tpset), noms, smap, tpset)

# Audits a `def`/`def-`/`defun`/`defun-local` body under a scope built from its typed parameters.
def xae_t12_walk_def(args, env, noms, smap):
    if ((not pairp(args)) or (not pairp(tail(args)))):
        return True
    else:
        hinfo = xae_parse_fn_hdr(head(args))
        tpset = al_at(hinfo, 2)
        return xae_t12_walk_list(tail(tail(args)), xae_t12_bind_params(head(tail(args)), env, noms, smap, tpset), noms, smap)

# Audits a `lambda` body under a scope extended with its own binders.
def xae_t12_walk_lambda(args, env, noms, smap):
    if (not pairp(args)):
        return True
    else:
        return xae_t12_walk_list(tail(args), xae_t12_bind_params(head(args), env, noms, smap, {}), noms, smap)

# Audits `let` / `let*` / `par-let`: initializers in the outer scope, the body under the extended one.
def xae_t12_walk_let(args, env, noms, smap):
    if (not pairp(args)):
        return True
    else:
        xae_t12_walk_bnd_inits(head(args), env, noms, smap)
        return xae_t12_walk_list(tail(args), xae_t12_bind_bnds(head(args), env, noms, smap), noms, smap)

# Walks the initializer expressions of a binding list.
def xae_t12_walk_bnd_inits(bnds, env, noms, smap):
    if (not pairp(bnds)):
        return True
    else:
        if pairp(head(bnds)):
            xae_t12_walk_list(tail(head(bnds)), env, noms, smap)
        else:
            True
        return xae_t12_walk_bnd_inits(tail(bnds), env, noms, smap)

# Extends a scope with every binding-list left-hand side, typed `(x T)` forms included.
def xae_t12_bind_bnds(bnds, env, noms, smap):
    if (not pairp(bnds)):
        return env
    else:
        return xae_t12_bind_bnds(tail(bnds), (xae_t12_bind_one(head(head(bnds)), env, noms, smap, {}) if pairp(head(bnds)) else env), noms, smap)

# Audits `bind` / `mv-let`: the producer in the outer scope, the body under the extended one.
def xae_t12_walk_bind(args, env, noms, smap):
    if ((not pairp(args)) or (not pairp(tail(args)))):
        return True
    else:
        xae_t12_walk(head(tail(args)), env, noms, smap)
        return xae_t12_walk_list(tail(tail(args)), xae_t12_bind_params(head(args), env, noms, smap, {}), noms, smap)

# Walks only the bodies of clause lists whose binders this audit does not model, with a cleared scope so a
# pattern variable can never be mistaken for an outer binding.
def xae_t12_walk_cl_bodies(cls, env, noms, smap, clear: bool):
    if (not pairp(cls)):
        return True
    else:
        if pairp(head(cls)):
            xae_t12_walk_list(tail(head(cls)), ({} if al_truthy(clear) else env), noms, smap)
        else:
            True
        return xae_t12_walk_cl_bodies(tail(cls), env, noms, smap, clear)

# Audits one `case`: its scrutinee, the arm keys when the scrutinee has a closed singleton-union type, and
# every arm body.
def xae_t12_walk_case(args, env, noms, smap):
    if (not pairp(args)):
        return True
    else:
        ty = xae_t12_env_ty(head(args), env)
        xae_t12_walk(head(args), env, noms, smap)
        if (pairp(ty) and al_eq(head(ty), sym("syms"))):
            xae_t12_chk_case_arms(tail(ty), tail(args))
        else:
            True
        return xae_t12_walk_cl_bodies(tail(args), env, noms, smap, None)

# Statically rejects `(vec-set s i v)` / `(put s i v)` on a value whose static type is a declared struct or
# ADT (a closed union with such a member included): structs are vectors at run time, so the write would reach
# a field slot past its declared type and its invariant.  The seal is unconditional, matching the compiler,
# `alien-verify` and `alien-lean`.
def xae_t12_walk_store(op, args, env, noms, smap):
    ty = (xae_t12_env_ty(head(args), env) if pairp(args) else None)
    if (pairp(ty) and al_eq(head(ty), sym("nom"))):
        xae_raise(("Type error: " + (op + (" on a value of struct or ADT type " + (tail(ty) + " is not allowed (it would bypass that type's declared field invariants)")))))
    else:
        True
    return xae_t12_walk_list(args, env, noms, smap)

# Walks one expression for the Wave-T12 static audits, threading the scope of names whose static type is a
# closed singleton union or a declared struct/ADT.
def xae_t12_walk(e, env, noms, smap):
    if (not pairp(e)):
        return True
    elif (not (symbolp(head(e)) and (not (head(e) is None)))):
        return xae_t12_walk_list(e, env, noms, smap)
    else:
        hn = string_downcase(str(head(e)))
        args = tail(e)
        if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit") or al_equal(hn, "quasiquote")):
            return True
        elif (al_equal(hn, "def") or
            al_equal(hn, "def-") or
            al_equal(hn, "defun") or
            al_equal(hn, "defun-local")):
            return xae_t12_walk_def(args, env, noms, smap)
        elif al_equal(hn, "lambda"):
            return xae_t12_walk_lambda(args, env, noms, smap)
        elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
            return xae_t12_walk_let(args, env, noms, smap)
        elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
            return xae_t12_walk_bind(args, env, noms, smap)
        elif al_equal(hn, "case"):
            return xae_t12_walk_case(args, env, noms, smap)
        elif al_equal(hn, "vec-set"):
            return xae_t12_walk_store("vec-set", args, env, noms, smap)
        elif al_equal(hn, "put"):
            return xae_t12_walk_store("put", args, env, noms, smap)
        elif al_equal(hn, "match"):
            if pairp(args):
                xae_t12_walk(head(args), env, noms, smap)
            else:
                True
            return xae_t12_walk_cl_bodies(tail(args), env, noms, smap, True)
        elif al_equal(hn, "recv-match"):
            return xae_t12_walk_cl_bodies(args, env, noms, smap, True)
        elif (al_equal(hn, "struct") or
            al_equal(hn, "defstruct") or
            al_equal(hn, "data") or
            al_equal(hn, "type") or
            al_equal(hn, "trait") or
            al_equal(hn, "export") or
            al_equal(hn, "import") or
            al_equal(hn, "defmacro")):
            return True
        else:
            return xae_t12_walk_list(args, env, noms, smap)

# True when one field spec declares a refinement invariant, descending through grouped field lists and `data`
# variant specs.
def xae_t12_field_refined_p(sp, smap):
    if (not pairp(sp)):
        return None
    elif (symbolp(head(sp)) and
        (not (head(sp) is None)) and
        pairp(tail(sp)) and
        (tail(tail(sp)) is None)):
        return al_bool((not (xae_t12_refine_of(head(tail(sp)), smap, {}) is None)))
    else:
        return xae_t12_any_refined_field_p(sp, smap)

# True when any element of a field or variant list declares a refinement invariant.
def xae_t12_any_refined_field_p(xs, smap) -> bool:
    if (not pairp(xs)):
        return None
    elif al_truthy(xae_t12_field_refined_p(head(xs), smap)):
        return True
    else:
        return xae_t12_any_refined_field_p(tail(xs), smap)

# Collects the lowercase names of every declared struct and ADT: the Wave-T12 struct-write seal is
# unconditional, so a `vec-set` into any value whose static type is a declared `struct` or `data` type is
# rejected here exactly as the compiler, `alien-verify` and `alien-lean` reject it, whether or not the
# declaration carries a refinement field invariant.
def xae_t12_collect_noms(forms, acc, smap):
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        if (not (pairp(f) and symbolp(head(f)) and (not (head(f) is None)))):
            return xae_t12_collect_noms(tail(forms), acc, smap)
        else:
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "progn") or al_equal(hn, "module")) and al_truthy(xae_proper_list_p(f))):
                return xae_t12_collect_noms(tail(forms), xae_t12_collect_noms(tail(f), acc, smap), smap)
            elif (al_equal(hn, "__xa_mod_top") and (xae_proper_list_len_loop(f, 0) >= 3)):
                return xae_t12_collect_noms(tail(forms), xae_t12_collect_noms([nth(2, f)], acc, smap), smap)
            elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")) and
                pairp(tail(f))):
                return xae_t12_collect_noms(tail(forms), xae_t12_add_nom(head(tail(f)), acc), smap)
            else:
                return xae_t12_collect_noms(tail(forms), acc, smap)

# Records one declaration header's lowercase type name, accepting both plain and generic `(Name T ...)` headers.
def xae_t12_add_nom(hdr, acc):
    if (symbolp(hdr) and (not (hdr is None))):
        return map_put(acc, string_downcase(str(hdr)), True)
    elif (pairp(hdr) and symbolp(head(hdr)) and (not (head(hdr) is None))):
        return map_put(acc, string_downcase(str(head(hdr))), True)
    else:
        return acc

# Node budget of the free-variable scan of an alias predicate; a predicate past the budget is accepted, so
# the check never turns a pathological but legal predicate into an evaluation error.  Mirrors
# `xa-ref-fv-lim` in `src/xa_comp_refine.aln`.
def xae_t12_fv_lim():
    return 2048

# Binding special forms the free-variable scan models exactly.
def xae_t12_fv_binder_head_p(s: str) -> bool:
    return (al_equal(s, "let") or (al_equal(s, "let*") or al_equal(s, "lambda")))

# Binding forms the scan does not model; meeting one makes the whole predicate pass unchecked rather than
# risk rejecting a name those forms bind.
def xae_t12_fv_opaque_head_p(s: str) -> bool:
    return (
        al_equal(s, "bind") or
        (
            al_equal(s, "mv-let") or
            (
                al_equal(s, "match") or
                (
                    al_equal(s, "recv-match") or
                    (
                        al_equal(s, "par-let") or
                        (
                            al_equal(s, "with-arena") or
                            (al_equal(s, "case") or (al_equal(s, "quote") or al_equal(s, "for")))
                        )
                    )
                )
            )
        )
    )

# Names that are values in their own right rather than references: `t`, `nil`, `_`, a keyword, an effect token.
def xae_t12_fv_literal_sym_p(x) -> bool:
    return (
        True
        if (x is None)
        else (
            True
            if al_eq(x, True)
            else (
                lambda s:
                    (
                        al_equal(s, "t") or
                        (
                            al_equal(s, "nil") or
                            (
                                al_equal(s, "_") or
                                (
                                    al_bool((al_len(s) > 0)) and
                                    (al_bool(al_num_eq(al_at(s, 0), 58)) or al_bool(al_num_eq(al_at(s, 0), 33)))
                                )
                            )
                        )
                    )
            )(string_downcase(str(x)))
        )
    )

# Name bound by one `let` binding or `lambda` parameter entry (`x`, `(x e)`, `((x T) e)`, `(x T pred)`).
def xae_t12_fv_bnd_name(b):
    if symbolp(b):
        return b
    elif (not pairp(b)):
        return None
    elif symbolp(head(b)):
        return head(b)
    elif (pairp(head(b)) and symbolp(head(head(b)))):
        return head(head(b))
    else:
        return None

# Adds every name a binding or parameter list introduces to the scope map.
def xae_t12_fv_add_names(bs, sc):
    if (not pairp(bs)):
        return sc
    else:
        nm = xae_t12_fv_bnd_name(head(bs))
        return xae_t12_fv_add_names(tail(bs), (map_put(sc, string_downcase(str(nm)), True) if (symbolp(nm) and (not (nm is None))) else sc))

# Pushes every initializer expression of a `let` binding list onto the scan worklist under scope `sc`.
def xae_t12_fv_push_inits(bs, sc, stk):
    if (not pairp(bs)):
        return stk
    else:
        b = head(bs)
        return xae_t12_fv_push_inits(tail(bs), sc, (cons(cons(nth(1, b), sc), stk) if (pairp(b) and pairp(tail(b))) else stk))

# Pushes every form of a body list onto the scan worklist under scope `sc`.
def xae_t12_fv_push_body(es, sc, stk):
    if (not pairp(es)):
        return stk
    else:
        return xae_t12_fv_push_body(tail(es), sc, cons(cons(head(es), sc), stk))

# Body forms of a `lambda`, skipping the parameter list and an optional `-> RetType` annotation, whose two
# tokens are types rather than expressions.
def xae_t12_fv_lam_body(e):
    rest = tail(tail(e))
    if (pairp(rest) and
        symbolp(head(rest)) and
        (not (head(rest) is None)) and
        al_equal(string_downcase(str(head(rest))), "->")):
        return tail(tail(rest))
    else:
        return rest

# Worklist scan of an alias predicate rejecting any free value name: only the alias binder, a name bound
# inside the predicate and a call head (a function name) may appear.  A refined alias is expanded at every
# use site, so a free name would silently capture whatever the use site happens to bind under that name
# (`(type EqY (i64 p (= p y)))` used on `(def f ((x EqY) (y i64)) ...)` would read the caller's `y`).
def xae_t12_fv_scan(stk, bsym, ctx: str, n: int):
    if (not pairp(stk)):
        return True
    elif (n > xae_t12_fv_lim()):
        return True
    else:
        it = head(stk)
        e = head(it)
        sc = tail(it)
        rem = tail(stk)
        if al_truthy(xae_t12_fv_literal_sym_p(e)):
            return xae_t12_fv_scan(rem, bsym, ctx, al_wrap((n + 1)))
        elif symbolp(e):
            if (al_equal(string_downcase(str(e)), string_downcase(str(bsym))) or
                (string_downcase(str(e)) in sc)):
                return xae_t12_fv_scan(rem, bsym, ctx, al_wrap((n + 1)))
            else:
                return xae_raise(("Type error: refinement predicate in " + (ctx + (" references free variable " + (str(e) + ("; only the binder " + (str(bsym) + " and function names may appear")))))))
        elif (not pairp(e)):
            return xae_t12_fv_scan(rem, bsym, ctx, al_wrap((n + 1)))
        elif (not al_truthy(xae_proper_list_p(e))):
            return xae_t12_fv_scan(rem, bsym, ctx, al_wrap((n + 1)))
        elif (not symbolp(head(e))):
            return xae_t12_fv_scan(xae_t12_fv_push_body(e, sc, rem), bsym, ctx, al_wrap((n + 1)))
        elif al_truthy(xae_t12_fv_opaque_head_p(string_downcase(str(head(e))))):
            return True
        elif al_truthy(xae_t12_fv_binder_head_p(string_downcase(str(head(e))))):
            hs = string_downcase(str(head(e)))
            bs = nth(1, e)
            nsc = xae_t12_fv_add_names(bs, sc)
            if al_equal(hs, "lambda"):
                return xae_t12_fv_scan(xae_t12_fv_push_body(xae_t12_fv_lam_body(e), nsc, rem), bsym, ctx, al_wrap((n + 1)))
            else:
                return xae_t12_fv_scan(xae_t12_fv_push_inits(bs, (sc if al_equal(hs, "let") else nsc), xae_t12_fv_push_body(tail(tail(e)), nsc, rem)), bsym, ctx, al_wrap((n + 1)))
        else:
            return xae_t12_fv_scan(xae_t12_fv_push_body(tail(e), sc, rem), bsym, ctx, al_wrap((n + 1)))

# Runs the free-variable check over every predicate of one refined alias.
def xae_t12_fv_chk_preds(ps, bsym, ctx: str):
    if (not pairp(ps)):
        return True
    else:
        _r = xae_t12_fv_scan([cons(head(ps), {})], bsym, ctx, 0)
        return xae_t12_fv_chk_preds(tail(ps), bsym, ctx)

# Checks one `(type Name Target)` form: a refined target may only constrain its own binder, so a predicate
# naming anything else is rejected before the alias can capture it at a use site, and a predicate that names
# a refined alias (its own or another's) is refused rather than re-entering the alias being expanded.
def xae_t12_chk_alias_fv(f, smap, rtab):
    if (not (pairp(f) and
        al_num_eq(xae_proper_list_len_loop(f, 0), 3) and
        al_truthy(xae_t12_refine_shape_p(nth(2, f))))):
        return True
    else:
        tgt = nth(2, f)
        hdr = nth(1, f)
        nm = (string_downcase(str(hdr)) if (symbolp(hdr) and (not (hdr is None))) else (string_downcase(str(head(hdr))) if (pairp(hdr) and symbolp(head(hdr)) and (not (head(hdr) is None))) else ""))
        tpset = (xae_tparam_set(tail(hdr), {}) if (pairp(hdr) and al_truthy(xae_proper_list_p(hdr))) else {})
        if (not al_truthy(xae_t12_refine_base_p(head(tgt), smap, tpset))):
            return True
        else:
            hit = xae_t12_names_alias(tail(tail(tgt)), rtab, string_downcase(str(head(tail(tgt)))))
            if (hit is None):
                return xae_t12_fv_chk_preds(tail(tail(tgt)), head(tail(tgt)), ("type " + nm))
            else:
                return xae_raise(("Type error: refinement predicate of " + (nm + (" may not name the refined type alias " + hit))))

# First refined-alias name mentioned anywhere inside a predicate, in a value or a type position alike; such a
# predicate would re-enter the alias being expanded, so it fails closed instead of growing without bound.
# The refinement's own binder is exempt: it is a local binding that may legally share an alias's spelling.
def xae_t12_names_alias(e, rtab, bnd: str):
    if (symbolp(e) and
        (not (e is None)) and
        (not al_equal(string_downcase(str(e)), bnd)) and
        (string_downcase(str(e)) in rtab)):
        return string_downcase(str(e))
    elif (not pairp(e)):
        return None
    else:
        hd = xae_t12_names_alias(head(e), rtab, bnd)
        if (hd is None):
            return xae_t12_names_alias(tail(e), rtab, bnd)
        else:
            return hd

# Collects the lowercase name of every refined `(type Name (Base b pred ...))` alias in a program, so the
# self-reference check knows which names re-enter a refinement.
def xae_t12_collect_ref_aliases(forms, smap, acc):
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        if (not (pairp(f) and symbolp(head(f)) and (not (head(f) is None)))):
            return xae_t12_collect_ref_aliases(tail(forms), smap, acc)
        else:
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "progn") or al_equal(hn, "module")) and al_truthy(xae_proper_list_p(f))):
                return xae_t12_collect_ref_aliases(tail(forms), smap, xae_t12_collect_ref_aliases(tail(f), smap, acc))
            elif (al_equal(hn, "__xa_mod_top") and (xae_proper_list_len_loop(f, 0) >= 3)):
                return xae_t12_collect_ref_aliases(tail(forms), smap, xae_t12_collect_ref_aliases([nth(2, f)], smap, acc))
            elif (al_equal(hn, "type") and
                al_num_eq(xae_proper_list_len_loop(f, 0), 3) and
                al_truthy(xae_t12_refine_shape_p(nth(2, f)))):
                return xae_t12_collect_ref_aliases(tail(forms), smap, xae_t12_add_nom(nth(1, f), acc))
            else:
                return xae_t12_collect_ref_aliases(tail(forms), smap, acc)

# Walks a whole expanded program applying the alias capture check to every `(type ...)` declaration, inside
# `progn`, `module` and rewritten `__xa_mod_top` wrappers alike.
def xae_t12_chk_aliases(forms, smap, rtab):
    if (not pairp(forms)):
        return True
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and (not (head(f) is None))):
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "progn") or al_equal(hn, "module")) and al_truthy(xae_proper_list_p(f))):
                xae_t12_chk_aliases(tail(f), smap, rtab)
            elif (al_equal(hn, "__xa_mod_top") and (xae_proper_list_len_loop(f, 0) >= 3)):
                xae_t12_chk_aliases([nth(2, f)], smap, rtab)
            elif al_equal(hn, "type"):
                xae_t12_chk_alias_fv(f, smap, rtab)
            else:
                True
        else:
            True
        return xae_t12_chk_aliases(tail(forms), smap, rtab)

# Runs the Wave-T12 static audits over a whole expanded program, after type declarations are prescanned and
# every annotation has already been validated.
def xae_t12_static_program(forms, smap):
    xae_t12_chk_aliases(forms, smap, xae_t12_collect_ref_aliases(forms, smap, {}))
    return xae_t12_walk_list(forms, {}, xae_t12_collect_noms(forms, {}, smap), smap)

