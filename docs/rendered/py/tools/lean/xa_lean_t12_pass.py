# [Alien pure view (python) | 100 fns, 0 structs | 0 effectful]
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Pairs an error message with the failure convention the pass uses throughout.
# local
def xal_t12_err(msg: str) -> tuple[bool, Any]:
    return cons(None, msg)

# Is this top-level form a function declaration the pass must rewrite?
# local
def xal_t12_defun_form_p(f: Any) -> bool:
    return (
        (
            (
                al_or(
                    xaln_tag_p(f, sym("def")),
                    lambda: al_or(
                        xaln_tag_p(f, sym("def-")),
                        lambda: al_or(xaln_tag_p(f, sym("defun")), lambda: xaln_tag_p(f, sym("defun-local")))
                    )
                )
                if (xal_proper_list_len(f) >= 4)
                else None
            )
            if al_truthy(xal_proper_list_p(f))
            else None
        )
        if pairp(f)
        else None
    )

# Lowercased head name of a top-level form, or the empty string for anything unreadable.
# local
def xal_t12_head_name(f: Any) -> str:
    if (pairp(f) and
        al_truthy(xal_proper_list_p(f)) and
        symbolp(head(f)) and
        (not (head(f) is None)) and
        (not al_eq(head(f), True))):
        return string_downcase(str(head(f)))
    else:
        return ""

# A declaration is pure when it carries no capability spec or an explicitly pure one; only a pure
# function may ASSUME an implicit precondition, matching the existing literal length-index gate.
# local
def xal_t12_pure_p(hascap: bool, rawcap: Any) -> bool:
    if (hascap is None):
        return True
    else:
        cv = xal_parse_fn_cap_spec(rawcap)
        return (al_bool((not (cv is None))) and al_eq(al_at(cv, 0), sym("pure")))

# Classifies a 0-arity `(type N target)` target as a Wave-T12 declaration: a closed singleton
# symbol union, a refinement, or nil when the target belongs to the existing alias machinery.
# local
def xal_t12_alias_kind(target: Any, tmap: Any) -> str | None:
    if (not (xal_t12_symset_kind(target) is None)):
        return sym("symset")
    elif al_truthy(xal_t12_refine_form_p(target, tmap)):
        return sym("refine")
    else:
        return None

# Collects the Wave-T12 alias declarations, keyed by name, and reports the malformed spellings
# (a bad quoted datum, a one-arm union, a duplicate member, a zero-predicate refinement).
# local
def xal_t12_collect_aliases(forms: Any, tmap: Any, acc: dict[Any, Any]) -> tuple[bool, Any]:
    if (not pairp(forms)):
        return cons(True, acc)
    else:
        f = head(forms)
        if (not (al_equal(xal_t12_head_name(f), "type") and
            al_num_eq(xal_proper_list_len(f), 3) and
            symbolp(head(tail(f))) and
            (not (head(tail(f)) is None)))):
            return xal_t12_collect_aliases(tail(forms), tmap, acc)
        else:
            nm = head(tail(f))
            target = nth(2, f)
            serr = xal_t12_symtype_error(target)
            oerr = (xal_t12_refine_open_error(target) if al_truthy(xal_t12_refine_form_p(target, tmap)) else None)
            if (not (serr is None)):
                return xal_t12_err(serr)
            elif al_truthy(xal_t12_refine_zero_pred_p(target, tmap)):
                return xal_t12_err(("Type error: refinement type alias " + str(nm) + " declares a binder but no predicate: " + format_sexp(target)))
            elif (not (oerr is None)):
                return xal_t12_err(oerr)
            else:
                k = xal_t12_alias_kind(target, tmap)
                if (k is None):
                    return xal_t12_collect_aliases(tail(forms), tmap, acc)
                else:
                    return xal_t12_collect_aliases(tail(forms), tmap, map_put(acc, nm, cons(k, target)))

# Forwards a plain `(type M2 M1)` alias onto M1's Wave-T12 meaning, so a value of type M2 carries
# the same implicit facts.  Without this a union reached through a second alias would be typed but
# carry no entry disjunction, which is exactly the hypothesis the `case` translation relies on.
# local
def xal_t12_forward_aliases(forms: Any, acc: dict[Any, Any], n: int) -> dict[Any, Any]:
    if (n <= 0):
        return acc
    else:
        next = xal_t12_forward_pass(forms, acc)
        if al_num_eq(al_len(next), al_len(acc)):
            return acc
        else:
            return xal_t12_forward_aliases(forms, next, al_wrap((n - 1)))

# One forwarding pass over the declaration list.
# local
def xal_t12_forward_pass(forms: Any, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        if (al_equal(xal_t12_head_name(f), "type") and
            al_num_eq(xal_proper_list_len(f), 3) and
            symbolp(head(tail(f))) and
            (not (head(tail(f)) is None)) and
            (not (head(tail(f)) in acc)) and
            symbolp(nth(2, f)) and
            (not (nth(2, f) is None)) and
            (nth(2, f) in acc)):
            return xal_t12_forward_pass(tail(forms), map_put(acc, head(tail(f)), acc.get(nth(2, f))))
        elif (al_equal(xal_t12_head_name(f), "type") and
            al_num_eq(xal_proper_list_len(f), 3) and
            symbolp(head(tail(f))) and
            (not (head(tail(f)) is None)) and
            (not (head(tail(f)) in acc)) and
            pairp(nth(2, f)) and
            al_truthy(xal_proper_list_p(nth(2, f))) and
            symbolp(head(nth(2, f))) and
            al_truthy(xal_t18_compound_ctr_head_p(xal_unbang_type_str(head(nth(2, f))))) and
            al_truthy(xal_t18_has_ref_anywhere_p(nth(2, f), acc, None, 16))):
            return xal_t12_forward_pass(tail(forms), map_put(acc, head(tail(f)), cons(sym("ctr"), nth(2, f))))
        else:
            return xal_t12_forward_pass(tail(forms), acc)

# Resolves every declared refinement alias eagerly, so a direct or mutual cycle is rejected even
# when nothing in the program ever uses the alias.
# local
def xal_t12_validate_aliases(ks: Any, amap: dict[Any, Any], tmap: Any) -> str | None:
    if (not pairp(ks)):
        return None
    else:
        k = head(ks)
        ent = amap.get(k)
        r = (
            xal_t12_resolve_refine(tail(ent), amap, tmap, map_put({}, k, True), 32)
            if al_eq(head(ent), sym("refine"))
            else cons(True, None)
        )
        if (head(r) is None):
            return tail(r)
        else:
            return xal_t12_validate_aliases(tail(ks), amap, tmap)

# Expands one refinement alias chain into `(base . predicates)`, substituting each outer binder
# into the inherited predicates and rejecting direct or mutual cycles with a clear message.
# local
def xal_t12_resolve_refine(ty: Any, amap: dict[Any, Any], tmap: Any, active: dict[Any, bool], depth: int) -> tuple[bool, Any]:
    if (depth <= 0):
        return xal_t12_err("Type error: refinement type alias expansion depth exceeded")
    elif (not al_truthy(xal_t12_refine_form_p(ty, tmap))):
        return xal_t12_err(("Type error: malformed refinement type " + format_sexp(ty)))
    else:
        base = head(ty)
        binder = head(tail(ty))
        own = tail(tail(ty))
        if (base in active):
            return xal_t12_err(("Type error: cyclic refinement type alias involving " + str(base)))
        elif ((base in amap) and al_eq(head(amap.get(base)), sym("refine"))):
            inner = xal_t12_resolve_refine(tail(amap.get(base)), amap, tmap, map_put(active, base, True), al_wrap((depth - 1)))
            if (head(inner) is None):
                return inner
            else:
                ib = head(tail(inner))
                ipreds = tail(tail(inner))
                ibinder = head(tail(tail(amap.get(base))))
                lifted = xal_t12_subst_list(ipreds, ibinder, binder, None)
                return cons(True, cons(ib, xal_append_fast(lifted, own)))
        elif (base in amap):
            return xal_t12_err(("Type error: refinement base " + str(base) + " is a singleton symbol type, which carries no refinable value"))
        else:
            return cons(True, cons(base, own))

# Resolves a declared alias name used in a value position into its Wave-T12 meaning:
# `(symset . <type>)` keeps a type, `(refine base . preds)` erases to the base plus predicates.
# local
def xal_t12_lookup_alias(ty: Any, amap: dict[Any, Any], tmap: Any) -> tuple[Any, Any] | None:
    if (symbolp(ty) and (not (ty is None)) and (ty in amap)):
        return amap.get(ty)
    else:
        return None

# Membership disjunction of a closed singleton symbol union over a subject expression; this is
# the exact fact `'ok` / `(or 'get 'post)` means, in the form the contract pipeline translates.
# local
def xal_t12_symset_fact(members: list[str], subject: Any, acc: list[Any]) -> Any:
    if (members is None):
        xs = reverse(acc)
        if (xs is None):
            return None
        elif (tail(xs) is None):
            return head(xs)
        else:
            return cons(sym("or"), xs)
    else:
        return xal_t12_symset_fact(tail(members), subject, cons([sym("eq"), subject, [sym("quote"), string_to_symbol(head(members))]], acc))

# Rewrites one annotated type and returns `(vec 'ok new-type fact)`, where `fact` is the implicit
# contract the annotation contributes over `subject` (nil when it contributes none).
# local
def xal_t12_rw_type(ty: Any, subject: Any, amap: dict[Any, Any], tmap: Any, srefs: dict[Any, Any]) -> list[Any]:
    serr = xal_t12_symtype_error(ty)
    al = xal_t12_lookup_alias(ty, amap, tmap)
    if (not (serr is None)):
        return [None, serr]
    elif ((not (al is None)) and al_eq(head(al), sym("symset"))):
        return xal_t12_sym_subject(tail(al), subject)
    elif ((not (al is None)) and al_eq(head(al), sym("ctr"))):
        cr = xal_t18_rw_container(tail(al), subject, amap, tmap)
        if al_eq(al_at(cr, 0), sym("none")):
            return [sym("ok"), ty, None]
        else:
            return cr
    elif (not (al is None)):
        r = xal_t12_resolve_refine(tail(al), amap, tmap, map_put({}, ty, True), 32)
        if (head(r) is None):
            return [None, tail(r)]
        else:
            return [
                sym("ok"),
                head(tail(r)),
                xal_t12_conj(xal_t12_subst_list(tail(tail(r)), head(tail(tail(al))), subject, None))
            ]
    elif (pairp(ty) and
        al_truthy(xal_proper_list_p(ty)) and
        al_num_eq(xal_proper_list_len(ty), 2) and
        symbolp(head(ty)) and
        al_equal(string_downcase(str(head(ty))), "?") and
        (not (xal_t12_lookup_alias(head(tail(ty)), amap, tmap) is None)) and
        al_eq(head(xal_t12_lookup_alias(head(tail(ty)), amap, tmap)), sym("refine"))):
        inner = head(tail(ty))
        ial = xal_t12_lookup_alias(inner, amap, tmap)
        r = xal_t12_resolve_refine(tail(ial), amap, tmap, map_put({}, inner, True), 32)
        if (head(r) is None):
            return [None, tail(r)]
        else:
            return [
                sym("ok"),
                [sym("?"), head(tail(r))],
                [
                    sym("if"),
                    [sym("null"), subject],
                    True,
                    xal_t12_conj(xal_t12_subst_list(tail(tail(r)), head(tail(tail(ial))), subject, None))
                ]
            ]
    elif (not (xal_t12_symset_kind(ty) is None)):
        return xal_t12_sym_subject(ty, subject)
    elif al_truthy(xal_t12_refine_form_p(ty, tmap)):
        return [
            None,
            ("Type error: inline refinement type " + format_sexp(ty) + " is not allowed in parameter or return position; declare a (type ...) alias")
        ]
    elif al_truthy(xal_t12_refine_zero_pred_p(ty, tmap)):
        return [None, ("Type error: refinement type declares a binder but no predicate: " + format_sexp(ty))]
    elif (not (xal_t12_struct_invariant(ty, subject, srefs) is None)):
        return [sym("ok"), ty, xal_t12_struct_invariant(ty, subject, srefs)]
    elif (pairp(ty) and
        al_truthy(xal_proper_list_p(ty)) and
        al_num_eq(xal_proper_list_len(ty), 2) and
        symbolp(head(ty)) and
        al_equal(string_downcase(str(head(ty))), "?") and
        (not (xal_t12_struct_invariant(head(tail(ty)), subject, srefs) is None))):
        return [
            sym("ok"),
            ty,
            [sym("if"), [sym("null"), subject], True, xal_t12_struct_invariant(head(tail(ty)), subject, srefs)]
        ]
    else:
        cr = xal_t18_rw_container(ty, subject, amap, tmap)
        if al_eq(al_at(cr, 0), sym("none")):
            return [sym("ok"), ty, None]
        else:
            return cr

# Keeps a closed singleton symbol union as a type and pairs it with its membership disjunction.
# local
def xal_t12_sym_subject(ty: Any, subject: Any) -> list[Any]:
    k = xal_t12_symset_kind(ty)
    if (k is None):
        return [None, ("Type error: not a closed singleton symbol union: " + format_sexp(ty))]
    else:
        return [sym("ok"), ty, xal_t12_symset_fact(xal_t12_symset_members(k), subject, None)]

# Conjoins every refined-field invariant of a declared struct or ADT, instantiated at the
# accessors of one subject value, so the invariant travels with the value through contracts.
def xal_t12_struct_invariant(ty: Any, subject: Any, srefs: dict[Any, Any]) -> Any:
    if (not (symbolp(ty) and (not (ty is None)) and (ty in srefs))):
        return None
    else:
        return xal_t12_conj(xal_t12_field_facts(srefs.get(ty), subject, None))

# Instantiates each `(accessor . predicates)` entry of a type's invariant list at `subject`.
def xal_t12_field_facts(entries: Any, subject: Any, acc: list[Any]) -> list[Any]:
    if (not pairp(entries)):
        return reverse(acc)
    else:
        e = head(entries)
        acc_sym = head(e)
        binder = head(tail(e))
        preds = tail(tail(e))
        term = [acc_sym, subject]
        return xal_t12_field_facts(tail(entries), subject, xal_rev_append(reverse(xal_t12_subst_list(preds, binder, term, None)), acc))

# Fresh binder for a field invariant derived from a symbol-union field type, which has no
# user-written binder of its own.
# local
def xal_t12_field_binder() -> str:
    return sym("__xal_t12_fv")

# Rewrites one field type and yields `(vec 'ok new-type binder preds)`; `binder` is nil when the
# field carries no Wave-T12 invariant.
# local
def xal_t12_rw_field_type(ty: Any, amap: dict[Any, Any], tmap: Any) -> list[Any]:
    b = xal_t12_field_binder()
    nt_hit = (None if al_truthy(xal_t21a_ntbase_p(ty)) else xal_t21a_field_ntref(ty, amap, b))
    serr = xal_t12_symtype_error(ty)
    al = xal_t12_lookup_alias(ty, amap, tmap)
    if al_truthy(xal_t21a_ntbase_p(ty)):
        return xal_t21a_rw_ntbase(ty, amap, tmap)
    elif (not (nt_hit is None)):
        return nt_hit
    elif (not (serr is None)):
        return [None, serr]
    elif ((not (al is None)) and al_eq(head(al), sym("symset"))):
        return [
            sym("ok"),
            tail(al),
            b,
            [xal_t12_symset_fact(xal_t12_symset_members(xal_t12_symset_kind(tail(al))), b, None)]
        ]
    elif ((not (al is None)) and al_eq(head(al), sym("ctr"))):
        return [
            None,
            ("Lean verify error: refined container " + str(ty) + " is only modelled at function parameter and return boundaries")
        ]
    elif (not (al is None)):
        r = xal_t12_resolve_refine(tail(al), amap, tmap, map_put({}, ty, True), 32)
        if (head(r) is None):
            return [None, tail(r)]
        else:
            return [sym("ok"), head(tail(r)), head(tail(tail(al))), tail(tail(r))]
    elif (pairp(ty) and
        al_truthy(xal_proper_list_p(ty)) and
        al_num_eq(xal_proper_list_len(ty), 2) and
        symbolp(head(ty)) and
        al_equal(string_downcase(str(head(ty))), "?") and
        (not (xal_t12_lookup_alias(head(tail(ty)), amap, tmap) is None)) and
        al_eq(head(xal_t12_lookup_alias(head(tail(ty)), amap, tmap)), sym("refine"))):
        inner = head(tail(ty))
        ial = xal_t12_lookup_alias(inner, amap, tmap)
        r = xal_t12_resolve_refine(tail(ial), amap, tmap, map_put({}, inner, True), 32)
        if (head(r) is None):
            return [None, tail(r)]
        else:
            return [
                sym("ok"),
                [sym("?"), head(tail(r))],
                head(tail(tail(ial))),
                [[sym("if"), [sym("null"), head(tail(tail(ial)))], True, xal_t12_conj(tail(tail(r)))]]
            ]
    elif (not (xal_t12_symset_kind(ty) is None)):
        return [sym("ok"), ty, b, [xal_t12_symset_fact(xal_t12_symset_members(xal_t12_symset_kind(ty)), b, None)]]
    elif (al_truthy(xal_t12_refine_form_p(ty, tmap)) and
        (not (xal_t12_lookup_alias(head(ty), amap, tmap) is None)) and
        al_eq(head(xal_t12_lookup_alias(head(ty), amap, tmap)), sym("refine"))):
        return [
            None,
            ("Type error: inline refined field may not refine the refinement alias " + str(head(ty)) + "; declare a named (type ...) chain instead")
        ]
    elif (al_truthy(xal_t12_refine_form_p(ty, tmap)) and (not (xal_t12_refine_open_error(ty) is None))):
        return [None, xal_t12_refine_open_error(ty)]
    elif al_truthy(xal_t12_refine_form_p(ty, tmap)):
        r = xal_t12_resolve_refine(ty, amap, tmap, {}, 32)
        if (head(r) is None):
            return [None, tail(r)]
        else:
            return [sym("ok"), head(tail(r)), head(tail(ty)), tail(tail(r))]
    elif al_truthy(xal_t12_refine_zero_pred_p(ty, tmap)):
        return [None, ("Type error: refined field declares a binder but no predicate: " + format_sexp(ty))]
    elif (not (xal_t18_check_field_ctr(ty, amap, tmap) is None)):
        return [None, xal_t18_check_field_ctr(ty, amap, tmap)]
    else:
        return [sym("ok"), ty, None, None]

# Rewrites fields for constructor checks, retaining their proofs only in the ADT model.
# local
def xal_t12_rw_fields(fs: Any, idx: int, accfn: Callable[[Any], Any], amap: dict[Any, Any], tmap: Any, adt: bool, facc: list[Any], iacc: list[Any], cacc: list[Any]) -> tuple[bool, Any]:
    if (not pairp(fs)):
        return cons(True, [reverse(facc), reverse(iacc), reverse(cacc)])
    else:
        fld = head(fs)
        if (not (pairp(fld) and
            al_truthy(xal_proper_list_p(fld)) and
            al_num_eq(xal_proper_list_len(fld), 2) and
            symbolp(head(fld)) and
            (not (head(fld) is None)))):
            return xal_t12_rw_fields(tail(fs), al_wrap((idx + 1)), accfn, amap, tmap, adt, cons(fld, facc), iacc, cacc)
        else:
            r = xal_t12_rw_field_type(head(tail(fld)), amap, tmap)
            if (al_at(r, 0) is None):
                return xal_t12_err(al_at(r, 1))
            elif (al_at(r, 2) is None):
                return xal_t12_rw_fields(tail(fs), al_wrap((idx + 1)), accfn, amap, tmap, adt, cons(fld, facc), iacc, cacc)
            else:
                base = al_at(r, 1)
                binder = al_at(r, 2)
                preds = al_at(r, 3)
                ty = (xal_t14_ref_type(base, binder, preds) if al_truthy(adt) else base)
                nf = [head(fld), ty]
                ent = cons(accfn(head(fld)), cons(binder, preds))
                cent = cons(idx, cons(binder, preds))
                return xal_t12_rw_fields(tail(fs), al_wrap((idx + 1)), accfn, amap, tmap, adt, cons(nf, facc), cons(ent, iacc), cons(cent, cacc))

# Rewrites a `struct` declaration, recording its accessor invariants (for parameter and return
# positions) and its constructor and `-with-` obligations.
# local
def xal_t12_rw_struct(f: Any, amap: dict[Any, Any], tmap: Any, srefs: dict[Any, Any], crefs: dict[Any, Any]) -> tuple[bool, Any]:
    hdr = (xal_parse_type_header(head(tail(f))) if pairp(tail(f)) else None)
    if (hdr is None):
        return cons(True, [f, srefs, crefs])
    else:
        sn = al_at(hdr, 0)
        fields = xal_defstruct_raw_fields_with(tail(tail(f)), tmap, al_at(hdr, 2))
        r = xal_t12_rw_fields(fields, 0, (lambda fn: xal_struct_op_sym_get(sn, fn)), xal_t12_amap_minus_tparams(amap, al_at(hdr, 1)), tmap, None, None, None, None)
        if (head(r) is None):
            return r
        else:
            info = tail(r)
            nfs = al_at(info, 0)
            ents = al_at(info, 1)
            cents = al_at(info, 2)
            nf = (
                [head(f), head(tail(f)), nfs]
                if (pairp(nfs) and (tail(nfs) is None) and pairp(head(nfs)) and pairp(head(head(nfs))))
                else cons(head(f), cons(head(tail(f)), nfs))
            )
            if (ents is None):
                return cons(True, [f, srefs, crefs])
            else:
                return cons(
                    True,
                    [
                        nf,
                        map_put(srefs, sn, ents),
                        xal_t12_add_setter_refs(sn, cents, map_put(crefs, xal_struct_op_sym_make(sn), cents), nfs)
                    ]
                )

# A declaration's own type parameters shadow same-named aliases inside its fields, as in the compiler: `a` in
# `(data (G a) (Mk (v a)))` is the parameter even when `(type a ...)` declares a refinement.
# local
def xal_t12_amap_minus_tparams(amap: dict[Any, Any], tps: Any) -> dict[Any, Any]:
    if (not pairp(tps)):
        return amap
    elif (symbolp(head(tps)) and (head(tps) in amap)):
        return xal_t12_amap_minus_tparams(map_del(amap, head(tps)), tail(tps))
    else:
        return xal_t12_amap_minus_tparams(amap, tail(tps))

# Registers the `-with-<field>` obligation of every refined field: the setter takes the record
# first, so the checked argument sits at index 1.
# local
def xal_t12_add_setter_refs(sn: Any, cents: Any, crefs: dict[Any, Any], nfs: Any) -> dict[Any, Any]:
    if (not pairp(cents)):
        return crefs
    else:
        e = head(cents)
        fidx = head(e)
        fld = nth(fidx, nfs)
        setter = xal_struct_op_sym_set(sn, head(fld))
        return xal_t12_add_setter_refs(sn, tail(cents), map_put(crefs, setter, [cons(1, tail(e))]), nfs)

# Rewrites one `data` variant, registering its constructor obligations under the variant name.
# local
def xal_t12_rw_variant(v: Any, amap: dict[Any, Any], tmap: Any, crefs: dict[Any, Any], acc: list[Any]) -> tuple[bool, Any]:
    if (not (pairp(v) and al_truthy(xal_proper_list_p(v)) and symbolp(head(v)) and (not (head(v) is None)))):
        return cons(True, cons(cons(v, acc), crefs))
    else:
        vn = head(v)
        r = xal_t12_rw_fields(tail(v), 0, (lambda fn: xal_sym_perm((str(vn) + "-" + str(fn)))), amap, tmap, True, None, None, None)
        if (head(r) is None):
            return r
        else:
            info = tail(r)
            cents = al_at(info, 2)
            nv = (v if (cents is None) else cons(vn, al_at(info, 0)))
            return cons(True, cons(cons(nv, acc), (crefs if (cents is None) else map_put(crefs, vn, cents))))

# Rewrites every variant of a `data` declaration in order.
# local
def xal_t12_rw_variants(vs: Any, amap: dict[Any, Any], tmap: Any, crefs: dict[Any, Any], acc: list[Any]) -> tuple[bool, Any]:
    if (not pairp(vs)):
        return cons(True, cons(reverse(acc), crefs))
    else:
        r = xal_t12_rw_variant(head(vs), amap, tmap, crefs, acc)
        if (head(r) is None):
            return r
        else:
            return xal_t12_rw_variants(tail(vs), amap, tmap, tail(tail(r)), head(tail(r)))

# Rewrites a `data` declaration's refined variant fields and collects the constructor obligations.
# The original form is kept untouched when no variant field carried a Wave-T12 annotation.
# local
def xal_t12_rw_data(f: Any, amap: dict[Any, Any], tmap: Any, crefs: dict[Any, Any]) -> tuple[bool, Any]:
    hdr = (xal_parse_type_header(head(tail(f))) if pairp(tail(f)) else None)
    r = xal_t12_rw_variants(tail(tail(f)), xal_t12_amap_minus_tparams(amap, (None if (hdr is None) else al_at(hdr, 1))), tmap, crefs, None)
    if (head(r) is None):
        return r
    elif al_equal(tail(tail(r)), crefs):
        return cons(True, cons(f, crefs))
    else:
        return cons(True, cons(cons(head(f), cons(head(tail(f)), head(tail(r)))), tail(tail(r))))

# Rewrites a raw parameter list element by element, preserving the `(x T)` / `(x T pred)` /
# bare-symbol / `&rest` spellings and accumulating one implicit fact per Wave-T12 annotation.
# local
def xal_t12_rw_params(ps: Any, amap: dict[Any, Any], tmap: Any, srefs: dict[Any, Any], pacc: list[Any], facts: list[Any]) -> tuple[bool, Any]:
    if (ps is None):
        return cons(True, cons(reverse(pacc), reverse(facts)))
    elif (not pairp(ps)):
        return cons(True, cons(xal_append_fast(reverse(pacc), ps), reverse(facts)))
    elif al_truthy(xal_rest_sym_p(head(ps))):
        if al_truthy(xal_t12_rest_has_t12_p(tail(ps), amap, tmap)):
            return xal_t12_err("Type error: a Wave-T12 refinement or singleton symbol type is not allowed on a &rest parameter")
        else:
            return cons(True, cons(xal_append_fast(reverse(pacc), ps), reverse(facts)))
    else:
        p = head(ps)
        if (not (pairp(p) and
            al_truthy(xal_proper_list_p(p)) and
            (al_num_eq(xal_proper_list_len(p), 2) or al_num_eq(xal_proper_list_len(p), 3)) and
            symbolp(head(p)) and
            (not (head(p) is None)))):
            return xal_t12_rw_params(tail(ps), amap, tmap, srefs, cons(p, pacc), facts)
        else:
            r = xal_t12_rw_type(head(tail(p)), head(p), amap, tmap, srefs)
            if (al_at(r, 0) is None):
                return xal_t12_err(al_at(r, 1))
            else:
                np = (
                    [head(p), al_at(r, 1)]
                    if al_num_eq(xal_proper_list_len(p), 2)
                    else [head(p), al_at(r, 1), nth(2, p)]
                )
                return xal_t12_rw_params(tail(ps), amap, tmap, srefs, cons(np, pacc), (facts if (al_at(r, 2) is None) else cons(al_at(r, 2), facts)))

# Does a `&rest` tail carry a Wave-T12 annotation the pass cannot model? Such a parameter is
# rejected rather than silently losing its refinement.
# local
def xal_t12_rest_has_t12_p(rest: Any, amap: dict[Any, Any], tmap: Any) -> bool:
    if (not pairp(rest)):
        return None
    elif (pairp(head(rest)) and
        al_truthy(xal_proper_list_p(head(rest))) and
        al_num_eq(xal_proper_list_len(head(rest)), 2)):
        ty = head(tail(head(rest)))
        return (
            True
            if (not (xal_t12_lookup_alias(ty, amap, tmap) is None))
            else (True if (not (xal_t12_symset_kind(ty) is None)) else xal_t12_refine_form_p(ty, tmap))
        )
    else:
        return None

# Rewrites a declared return type into its base plus the implicit `ensures` obligation on `result`.
# local
def xal_t12_rw_ret(rawret: Any, amap: dict[Any, Any], tmap: Any, srefs: dict[Any, Any]) -> list[Any]:
    if (rawret is None):
        return [sym("ok"), rawret, None]
    else:
        return xal_t12_rw_type(rawret, sym("result"), amap, tmap, srefs)

# Reports a length index that is not at the TOP LEVEL of a parameter or return type; nested
# occurrences stay rejected exactly as they are for a literal index.
# local
def xal_t12_nested_lenvar_p(ty: Any, top_p: bool, tparams: Any) -> bool:
    if (not pairp(ty)):
        return None
    elif (not al_truthy(xal_proper_list_p(ty))):
        return None
    elif ((not al_truthy(top_p)) and
        ((not (xal_t12_type_lenvar(ty, tparams) is None)) or
            al_truthy((
                lambda p:
                    (xal_t21c_lin_shape_p(tail(p)) if (not (p is None)) else None)
            )(xal_t12_vec_type_parts(ty))))):
        return True
    else:
        return xal_t12_nested_lenvar_list(tail(ty), tparams)

# Walks the type-argument list looking for a nested length index.
# local
def xal_t12_nested_lenvar_list(xs: Any, tparams: Any) -> bool:
    if (not pairp(xs)):
        return None
    elif al_truthy(xal_t12_nested_lenvar_p(head(xs), None, tparams)):
        return True
    else:
        return xal_t12_nested_lenvar_list(tail(xs), tparams)

# Collects the parameters whose top-level type carries length variable `lv` on a MODELLED base,
# in declaration order; float lanes contribute nothing, so they never become an anchor.
# local
def xal_t12_lenvar_params(names: Any, types: Any, lv: Any, tparams: Any, acc: list[Any]) -> list[Any]:
    if ((not pairp(names)) or (not pairp(types))):
        return reverse(acc)
    else:
        ty = head(types)
        return xal_t12_lenvar_params(tail(names), tail(types), lv, tparams, (
            cons(cons(head(names), ty), acc)
            if (al_eq(xal_t12_type_lenvar(ty, tparams), lv) and
                (not (xal_t12_len_term(ty, head(names)) is None)))
            else acc
        ))

# Emits one relational entry precondition per non-anchor parameter sharing a length variable.
# Only the EQUALITY is assumed, never an absolute length, which mirrors the compiled entry guard.
# local
def xal_t12_lenvar_reqs(ps: list[Any], anchor: Any, acc: list[Any]) -> list[Any]:
    if (not pairp(ps)):
        return reverse(acc)
    else:
        p = head(ps)
        lt = xal_t12_len_term(tail(p), head(p))
        at0 = xal_t12_len_term(tail(anchor), head(anchor))
        return xal_t12_lenvar_reqs(tail(ps), anchor, cons([sym("="), lt, at0], acc))

# Builds the implicit length facts of one length variable: the entry preconditions for its
# parameters and, when the return type carries it, the length-preserving proof obligation.
# local
def xal_t12_lenvar_facts(lv: Any, names: Any, types: Any, rawret: Any, tparams: Any) -> list[Any]:
    ps = xal_t12_lenvar_params(names, types, lv, tparams, None)
    ret_has = al_eq(xal_t12_type_lenvar(rawret, tparams), lv)
    ret_modelled = (
        al_bool((not (xal_t12_len_term(rawret, sym("result")) is None)))
        if al_truthy(ret_has)
        else None
    )
    if (al_truthy(ret_has) and (ret_modelled is None)):
        return [
            None,
            ("Type error: length variable " + str(lv) + " appears in an unmodelled float-lane return type, which carries no provable " + "length obligation")
        ]
    elif (al_truthy(ret_has) and (ps is None)):
        return [
            None,
            ("Type error: length variable " + str(lv) + " appears in the return type with no modelled anchor parameter to discharge it")
        ]
    elif (ps is None):
        return [sym("ok"), None, None]
    else:
        anchor = head(ps)
        reqs = xal_t12_lenvar_reqs(tail(ps), anchor, None)
        ens = (
            [[sym("="), xal_t12_len_term(rawret, sym("result")), xal_t12_len_term(tail(anchor), head(anchor))]]
            if al_truthy(ret_modelled)
            else None
        )
        return [sym("ok"), reqs, ens]

# Rejects a header parameter used as a length variable and an element type variable at once, in
# ANY position: a bare `(b N)` parameter, a nested `(vec (list N) N)` element, or a `-> N` return.
# local
def xal_t12_lenvar_elem_clash(types: Any, lv: Any, rawret: Any) -> bool:
    if (not pairp(types)):
        return xal_t12_ty_nonlen_mentions_p(rawret, lv)
    elif al_truthy(xal_t12_ty_nonlen_mentions_p(head(types), lv)):
        return True
    else:
        return xal_t12_lenvar_elem_clash(tail(types), lv, rawret)

# Walks every header type parameter, validating it and accumulating its implicit length facts.
# local
def xal_t12_lenvar_loop(tps: Any, names: Any, types: Any, rawret: Any, tparams: Any, racc: list[Any], eacc: list[Any]) -> tuple[bool, Any]:
    if (not pairp(tps)):
        return cons(True, cons(reverse(racc), reverse(eacc)))
    else:
        lv = head(tps)
        if ((xal_t12_lenvar_params(names, types, lv, tparams, None) is None) and
            (not al_eq(xal_t12_type_lenvar(rawret, tparams), lv)) and
            (xal_t12_lenvar_any_p(types, lv, tparams) is None)):
            return xal_t12_lenvar_loop(tail(tps), names, types, rawret, tparams, racc, eacc)
        elif al_truthy(xal_t12_lenvar_elem_clash(types, lv, rawret)):
            return xal_t12_err(("Type error: header parameter " + str(lv) + " is used as both a length variable and an element type variable"))
        else:
            r = xal_t12_lenvar_facts(lv, names, types, rawret, tparams)
            if (al_at(r, 0) is None):
                return xal_t12_err(al_at(r, 1))
            else:
                return xal_t12_lenvar_loop(tail(tps), names, types, rawret, tparams, xal_rev_append(reverse(al_at(r, 1)), racc), xal_rev_append(reverse(al_at(r, 2)), eacc))

# Does any parameter type mention `lv` in its top-level length slot, modelled lane or not?
# local
def xal_t12_lenvar_any_p(types: Any, lv: Any, tparams: Any) -> bool:
    if (not pairp(types)):
        return None
    elif al_eq(xal_t12_type_lenvar(head(types), tparams), lv):
        return True
    else:
        return xal_t12_lenvar_any_p(tail(types), lv, tparams)

# Rejects a free (header-unbound) length symbol and a nested length index anywhere in a signature.
# local
def xal_t12_check_len_shapes(types: Any, rawret: Any, tparams: Any) -> str | None:
    if pairp(types):
        fv = xal_t12_free_lenvar(head(types), tparams)
        if (not (fv is None)):
            return ("Type error: free length variable " + str(fv) + " is not bound by the enclosing generic header")
        elif al_truthy(xal_t12_nested_lenvar_p(head(types), True, tparams)):
            return "Type error: a length index is only allowed at the top level of a parameter or return type"
        else:
            return xal_t12_check_len_shapes(tail(types), rawret, tparams)
    else:
        fv = xal_t12_free_lenvar(rawret, tparams)
        if (not (fv is None)):
            return ("Type error: free length variable " + str(fv) + " is not bound by the enclosing generic header")
        elif al_truthy(xal_t12_nested_lenvar_p(rawret, True, tparams)):
            return "Type error: a length index is only allowed at the top level of a parameter or return type"
        else:
            return None

# Is this expression a `case` form? Its key lists are DATUM lists, never calls, so the walker
# must not descend into them.
# local
def xal_t12_case_form_p(e: Any) -> bool:
    return (
        (
            (al_bool((xal_proper_list_len(e) >= 2)) and al_eq(head(e), sym("case")))
            if al_truthy(xal_proper_list_p(e))
            else None
        )
        if pairp(e)
        else None
    )

# Pushes the scrutinee and every clause BODY of a `case` onto the walk stack, skipping the keys.
# local
def xal_t12_push_case(cls: Any, stk: list[Any]) -> list[Any]:
    if (not pairp(cls)):
        return stk
    else:
        cl = head(cls)
        return xal_t12_push_case(tail(cls), (xal_rev_append(tail(cl), stk) if (pairp(cl) and pairp(tail(cl))) else stk))

# Is this expression a `match` form?  Its PATTERNS are binder syntax, not calls: `(Wrap m)` names a
# constructor pattern, so descending into it would read a constructor application that is not there.
# local
def xal_t12_match_form_p(e: Any) -> bool:
    return (
        (
            (
                al_bool((xal_proper_list_len(e) >= 2)) and
                (al_eq(head(e), sym("match")) or al_eq(head(e), sym("recv-match")))
            )
            if al_truthy(xal_proper_list_p(e))
            else None
        )
        if pairp(e)
        else None
    )

# Pushes only the guard and body of every `match` clause, never its pattern.
# local
def xal_t12_push_match(cls: Any, stk: list[Any]) -> list[Any]:
    if (not pairp(cls)):
        return stk
    else:
        sr = xal_split_match_clause(head(cls))
        return xal_t12_push_match(tail(cls), (
            stk
            if (al_at(sr, 0) is None)
            else xal_rev_append(al_at(sr, 4), (cons(al_at(sr, 3), stk) if al_truthy(al_at(sr, 2)) else stk))
        ))

# Collects every compound subexpression of a body, treating `case` key lists and `match` patterns
# as opaque data so a key or pattern named like an operator can never be mistaken for a call.
# local
def xal_t12_walk(stk: list[Any], acc: list[Any]) -> list[Any]:
    if (stk is None):
        return acc
    else:
        e = head(stk)
        rem = tail(stk)
        if al_truthy(xal_t12_case_form_p(e)):
            return xal_t12_walk(cons(head(tail(e)), xal_t12_push_case(tail(tail(e)), rem)), cons(e, acc))
        elif al_truthy(xal_t12_match_form_p(e)):
            return xal_t12_walk(cons(head(tail(e)), xal_t12_push_match(tail(tail(e)), rem)), acc)
        elif (pairp(e) and al_truthy(xal_proper_list_p(e)) and symbolp(head(e)) and (not (head(e) is None))):
            return xal_t12_walk(xal_rev_append(tail(e), rem), cons(e, acc))
        elif pairp(e):
            return xal_t12_walk(cons(head(e), cons(tail(e), rem)), acc)
        else:
            return xal_t12_walk(rem, acc)

# Every compound node of a function body, in an unspecified but stable order.
# local
def xal_t12_body_nodes(body: Any) -> list[Any]:
    return xal_t12_walk([body], None)

# Is every symbol occurring in an argument position of this expression a function parameter?
# Only such an expression can be lifted into a contract, where no local binding is in scope.
# local
def xal_t12_params_only_p(e: Any, pset: dict[Any, bool]) -> bool:
    if al_truthy(xal_t12_quote_form_p(e)):
        return True
    elif (symbolp(e) and (not (e is None)) and (not al_eq(e, True))):
        return al_bool((e in pset))
    elif (not pairp(e)):
        return True
    elif (not al_truthy(xal_proper_list_p(e))):
        return None
    elif symbolp(head(e)):
        return xal_t12_params_only_list(tail(e), pset)
    else:
        return None

# Applies the parameter-scope test across an argument list.
# local
def xal_t12_params_only_list(xs: Any, pset: dict[Any, bool]) -> bool:
    if (not pairp(xs)):
        return True
    elif al_truthy(xal_t12_params_only_p(head(xs), pset)):
        return xal_t12_params_only_list(tail(xs), pset)
    else:
        return None

# Turns one constructor entry into the obligation its argument must satisfy, or reports that the
# argument is not expressible as a contract term in parameter scope.
# local
def xal_t12_ctor_obls(ents: Any, args: Any, pset: dict[Any, bool], what: str, acc: list[Any]) -> tuple[bool, Any]:
    if (not pairp(ents)):
        return cons(True, reverse(acc))
    else:
        e = head(ents)
        idx = head(e)
        binder = head(tail(e))
        preds = tail(tail(e))
        if (idx >= xal_proper_list_len(args)):
            return cons(True, reverse(acc))
        else:
            a = nth(idx, args)
            if (not al_truthy(xal_t12_params_only_p(a, pset))):
                return xal_t12_err(("Lean verify error: cannot discharge the field invariant of " + what + " because argument " + format_sexp(a) + " is not expressible over the function parameters"))
            else:
                return xal_t12_ctor_obls(tail(ents), args, pset, what, xal_rev_append(reverse(xal_t12_subst_list(preds, binder, a, None)), acc))

# Collects the field-invariant obligations of every constructor and `-with-` call in a body, so a
# value that would violate its declared invariant is refuted by the kernel instead of accepted.
# local
def xal_t12_collect_ctor_ens(nodes: list[Any], crefs: dict[Any, Any], pset: dict[Any, bool], acc: list[Any]) -> tuple[bool, Any]:
    if (nodes is None):
        return cons(True, reverse(acc))
    else:
        e = head(nodes)
        if (not (pairp(e) and al_truthy(xal_proper_list_p(e)) and symbolp(head(e)) and (head(e) in crefs))):
            return xal_t12_collect_ctor_ens(tail(nodes), crefs, pset, acc)
        else:
            r = xal_t12_ctor_obls(crefs.get(head(e)), tail(e), pset, str(head(e)), None)
            if (head(r) is None):
                return r
            else:
                return xal_t12_collect_ctor_ens(tail(nodes), crefs, pset, xal_rev_append(reverse(tail(r)), acc))

# A raw positional vector write could install a field value violating a declared invariant, so it
# is rejected on any value whose static type is a declared `struct` or `data` type.
# local
def xal_t12_check_vec_set(nodes: list[Any], tyof: dict[Any, Any], decls: dict[Any, bool]) -> str | None:
    if (nodes is None):
        return None
    else:
        e = head(nodes)
        if (not (pairp(e) and
            al_truthy(xal_proper_list_p(e)) and
            (xal_proper_list_len(e) >= 2) and
            symbolp(head(e)) and
            (al_eq(head(e), sym("vec-set")) or
                al_eq(head(e), sym("vec-set!")) or
                al_eq(head(e), sym("pvec-set")) or
                al_eq(head(e), sym("put"))) and
            symbolp(head(tail(e))) and
            (head(tail(e)) in tyof) and
            (tyof.get(head(tail(e))) in decls))):
            return xal_t12_check_vec_set(tail(nodes), tyof, decls)
        else:
            return ("Lean verify error: " + str(head(e)) + " on a value of declared type " + str(tyof.get(head(tail(e)))) + " is rejected: a raw positional write could violate a field invariant")

# Validates one `case` arm key against a symbol-kinded scrutinee, returning the key's name or an
# error.  A quoted key is the two-element datum `(quote s)`, which `h.equal` never matches
# against a symbol, so it is rejected rather than silently translated.
# local
def xal_t12_case_key(k: Any, members: Any, closed: bool) -> tuple[bool, Any]:
    if al_truthy(xal_t12_quote_form_p(k)):
        return xal_t12_err(("Lean verify error: quoted-symbol case key " + format_sexp(k) + " can never match a symbol scrutinee; write the bare key (" + format_sexp(head(tail(k))) + ")"))
    elif (not al_truthy(xal_t12_sym_ok_p(k))):
        if al_truthy(closed):
            return xal_t12_err(("Lean verify error: unreachable case key " + format_sexp(k) + " against a closed singleton symbol union"))
        else:
            return cons(True, None)
    elif (al_truthy(closed) and (xal_t12_member_p(str(k), members) is None)):
        return xal_t12_err(("Lean verify error: unreachable case key " + str(k) + " is not a member of the closed singleton symbol union"))
    else:
        return cons(True, str(k))

# Walks one arm's key list, rejecting duplicates within the arm and across arms.
# local
def xal_t12_case_keys(ks: Any, members: Any, closed: bool, seen: dict[str, bool]) -> tuple[bool, Any]:
    if (not pairp(ks)):
        return cons(True, seen)
    else:
        r = xal_t12_case_key(head(ks), members, closed)
        if (head(r) is None):
            return r
        elif (tail(r) is None):
            return xal_t12_case_keys(tail(ks), members, closed, seen)
        elif (tail(r) in seen):
            return xal_t12_err(("Lean verify error: duplicate case key " + tail(r) + " in a case over a symbol scrutinee"))
        else:
            return xal_t12_case_keys(tail(ks), members, closed, map_put(seen, tail(r), True))

# Validates every arm of one `case`, returning the set of covered members and whether a `t`/`else`
# catch-all arm is present.  A catch-all always satisfies coverage and is never redundant.
# local
def xal_t12_case_arms(cls: Any, members: Any, closed: bool, seen: dict[str, bool], catch_all: bool) -> tuple[bool, Any]:
    if (not pairp(cls)):
        return cons(True, cons(seen, catch_all))
    else:
        cl = head(cls)
        if (not (pairp(cl) and pairp(tail(cl)))):
            return xal_t12_case_arms(tail(cls), members, closed, seen, catch_all)
        else:
            keys = head(cl)
            if (al_eq(keys, True) or al_eq(keys, sym("else"))):
                return xal_t12_case_arms(tail(cls), members, closed, seen, True)
            else:
                r = xal_t12_case_keys((keys if (pairp(keys) and al_truthy(xal_proper_list_p(keys))) else [keys]), members, closed, seen)
                if (head(r) is None):
                    return r
                else:
                    return xal_t12_case_arms(tail(cls), members, closed, tail(r), catch_all)

# Names the first union member no arm covers, so the diagnostic points at the missing arm.
# local
def xal_t12_first_uncovered(members: Any, seen: dict[str, bool]) -> str | None:
    if (not pairp(members)):
        return None
    elif (head(members) in seen):
        return xal_t12_first_uncovered(tail(members), seen)
    else:
        return head(members)

# Checks one `case` whose scrutinee is a symbol-kinded local: a closed union must be covered by its arms
# or by a catch-all, and a plain `sym` scrutinee always needs a catch-all. A narrowed closed union (`inf` = t)
# stays open under a catch-all while enforcing exact coverage without one.
# local
def xal_t12_check_one_case(e: Any, members: Any, closed: bool, inf: bool) -> str | None:
    hasdef = xal_t12_case_has_default_p(tail(tail(e)))
    strict_keys = (al_bool((not (al_truthy(hasdef) and al_truthy(inf)))) if al_truthy(closed) else None)
    r = xal_t12_case_arms(tail(tail(e)), members, strict_keys, {}, None)
    if (head(r) is None):
        return tail(r)
    elif al_truthy(tail(tail(r))):
        return None
    elif (not al_truthy(closed)):
        return ("Lean verify error: case on the plain sym scrutinee " + format_sexp(head(tail(e))) + " needs a t/else arm; a bare sym is not a closed union")
    else:
        miss = xal_t12_first_uncovered(members, head(tail(r)))
        if (miss is None):
            return None
        else:
            return ("Lean verify error: case over a closed singleton symbol union does not cover member " + miss + " and has no t/else arm")

# True when any clause of a `case` form is a `t`/`else` catch-all.
# local
def xal_t12_case_has_default_p(cls: Any) -> bool:
    if (not pairp(cls)):
        return None
    elif (pairp(head(cls)) and (al_eq(head(head(cls)), True) or al_eq(head(head(cls)), sym("else")))):
        return True
    else:
        return xal_t12_case_has_default_p(tail(cls))

# Narrows `symof` (mapping local -> `(vec closed-p members inf-p)`) under a branch condition and polarity.
# local
def xal_t12_narrow_symof(cond_e: Any, pol: bool, symof: dict[Any, Any]) -> dict[Any, Any]:
    if (not (pairp(cond_e) and al_truthy(xal_proper_list_p(cond_e)) and symbolp(head(cond_e)))):
        return symof
    else:
        hd = head(cond_e)
        args = tail(cond_e)
        n = xal_proper_list_len(tail(cond_e))
        if (al_eq(hd, sym("not")) and al_num_eq(n, 1)):
            return xal_t12_narrow_symof(head(args), al_bool((not al_truthy(pol))), symof)
        elif (al_eq(hd, sym("and")) and al_truthy(pol)):
            return xal_t12_narrow_symof_list(args, True, symof)
        elif (al_eq(hd, sym("or")) and (not al_truthy(pol))):
            return xal_t12_narrow_symof_list(args, None, symof)
        elif ((al_eq(hd, sym("eq")) or al_eq(hd, sym("equal"))) and al_num_eq(n, 2)):
            a = nth(0, args)
            b = nth(1, args)
            an = xal_t12_symlit_name(a)
            bn = xal_t12_symlit_name(b)
            v = (a if (symbolp(a) and (not (bn is None))) else (b if (symbolp(b) and (not (an is None))) else None))
            nm = (bn if (an is None) else an)
            if ((v is None) or (nm is None) or (not (v in symof))):
                return symof
            else:
                ent = symof.get(v)
                if (al_at(ent, 0) is None):
                    if al_truthy(pol):
                        return map_put(symof, v, [True, [nm], True])
                    else:
                        return symof
                else:
                    ms = al_at(ent, 1)
                    if al_truthy(pol):
                        if al_truthy(xal_t12_member_p(nm, ms)):
                            return map_put(symof, v, [True, [nm], True])
                        else:
                            return symof
                    else:
                        rest = xal_t12_drop_member(nm, ms, None)
                        if (rest is None):
                            return symof
                        else:
                            return map_put(symof, v, [True, rest, True])
        else:
            return symof

# Folds `xal-t12-narrow-symof` across a list of conjuncts or negated disjuncts.
# local
def xal_t12_narrow_symof_list(cs: Any, pol: bool, symof: dict[Any, Any]) -> dict[Any, Any]:
    if (not pairp(cs)):
        return symof
    else:
        return xal_t12_narrow_symof_list(tail(cs), pol, xal_t12_narrow_symof(head(cs), pol, symof))

# Walks an expression list validating every `case` with flow-sensitive `symof` narrowing.
# local
def xal_t12_check_cases_list(es: Any, symof: dict[Any, Any]) -> str | None:
    if (not pairp(es)):
        return None
    else:
        m = xal_t12_check_cases_expr(head(es), symof)
        if (m is None):
            return xal_t12_check_cases_list(tail(es), symof)
        else:
            return m

# Walks `cond` clauses sequentially, propagating negated test narrowings to subsequent clauses.
# local
def xal_t12_check_cases_cond(cls: Any, symof: dict[Any, Any]) -> str | None:
    if (not pairp(cls)):
        return None
    else:
        cl = head(cls)
        if (not pairp(cl)):
            return xal_t12_check_cases_cond(tail(cls), symof)
        else:
            test = head(cl)
            m1 = xal_t12_check_cases_expr(test, symof)
            if (not (m1 is None)):
                return m1
            else:
                m2 = xal_t12_check_cases_list(tail(cl), xal_t12_narrow_symof(test, True, symof))
                if (not (m2 is None)):
                    return m2
                else:
                    return xal_t12_check_cases_cond(tail(cls), xal_t12_narrow_symof(test, None, symof))

# Walks `case` clause bodies without descending into datum key lists.
# local
def xal_t12_check_cases_cls(cls: Any, symof: dict[Any, Any]) -> str | None:
    if (not pairp(cls)):
        return None
    else:
        cl = head(cls)
        if (pairp(cl) and pairp(tail(cl))):
            m = xal_t12_check_cases_list(tail(cl), symof)
            if (m is None):
                return xal_t12_check_cases_cls(tail(cls), symof)
            else:
                return m
        else:
            return xal_t12_check_cases_cls(tail(cls), symof)

# Walks `match` clause guards and bodies, skipping patterns.
# local
def xal_t12_check_cases_match(cls: Any, symof: dict[Any, Any]) -> str | None:
    if (not pairp(cls)):
        return None
    else:
        sr = xal_split_match_clause(head(cls))
        if (al_at(sr, 0) is None):
            return xal_t12_check_cases_match(tail(cls), symof)
        else:
            m1 = (xal_t12_check_cases_expr(al_at(sr, 3), symof) if al_truthy(al_at(sr, 2)) else None)
            if (not (m1 is None)):
                return m1
            else:
                m2 = xal_t12_check_cases_list(al_at(sr, 4), symof)
                if (m2 is None):
                    return xal_t12_check_cases_match(tail(cls), symof)
                else:
                    return m2

# Flow-sensitive `case` audit over one expression, narrowing `symof` across `if`, `cond`, `and` and `or`.
# local
def xal_t12_check_cases_expr(e: Any, symof: dict[Any, Any]) -> str | None:
    if (not (pairp(e) and al_truthy(xal_proper_list_p(e)))):
        return None
    else:
        hd = head(e)
        args = tail(e)
        if (not symbolp(hd)):
            return xal_t12_check_cases_list(e, symof)
        elif al_eq(hd, sym("quote")):
            return None
        elif (al_eq(hd, sym("if")) and (xal_proper_list_len(args) >= 2)):
            c = nth(0, args)
            m1 = xal_t12_check_cases_expr(c, symof)
            if (not (m1 is None)):
                return m1
            else:
                m2 = xal_t12_check_cases_expr(nth(1, args), xal_t12_narrow_symof(c, True, symof))
                if (not (m2 is None)):
                    return m2
                elif (xal_proper_list_len(args) >= 3):
                    return xal_t12_check_cases_expr(nth(2, args), xal_t12_narrow_symof(c, None, symof))
                else:
                    return None
        elif al_eq(hd, sym("cond")):
            return xal_t12_check_cases_cond(args, symof)
        elif al_truthy(xal_t12_case_form_p(e)):
            m1 = xal_t12_check_cases_expr(head(tail(e)), symof)
            if (not (m1 is None)):
                return m1
            else:
                m2 = (
                    (
                        lambda ent:
                            xal_t12_check_one_case(e, al_at(ent, 1), al_at(ent, 0), al_at(ent, 2))
                    )(symof.get(head(tail(e))))
                    if (symbolp(head(tail(e))) and (head(tail(e)) in symof))
                    else None
                )
                if (not (m2 is None)):
                    return m2
                else:
                    return xal_t12_check_cases_cls(tail(tail(e)), symof)
        elif al_truthy(xal_t12_match_form_p(e)):
            m1 = xal_t12_check_cases_expr(head(tail(e)), symof)
            if (m1 is None):
                return xal_t12_check_cases_match(tail(tail(e)), symof)
            else:
                return m1
        else:
            return xal_t12_check_cases_list(args, symof)

# Statically known length descriptor of one argument: `(lit . k)` when the caller's declared type
# carries a literal length, `(var . M)` for a rigid caller length variable, nil when unknown.
# local
def xal_t12_arg_len_desc(a: Any, tyof: dict[Any, Any], tparams: Any) -> Any:
    if (not (symbolp(a) and (a in tyof))):
        return None
    else:
        ty = tyof.get(a)
        parts = xal_t12_vec_type_parts(ty)
        if (parts is None):
            return None
        elif (not (xal_vec_len_lit_p(tail(parts)) is None)):
            return cons(sym("lit"), tail(parts))
        elif (not (xal_t12_type_lenvar(ty, tparams) is None)):
            return cons(sym("var"), tail(parts))
        else:
            return None

# Prints a length descriptor for the rejection message.
# local
def xal_t12_desc_str(d: Any) -> str:
    if al_eq(head(d), sym("lit")):
        return str(tail(d))
    else:
        return ("rigid " + str(tail(d)))

# Compares the caller-side descriptors bound to ONE callee length variable, rejecting a call that
# would instantiate it two different ways.
# local
def xal_t12_check_one_lv(descs: Any, args: Any, lv: Any, callee: Any, tyof: dict[Any, Any], tparams: Any, known: Any, modelled: bool, unknown: bool) -> str | None:
    if (not pairp(descs)):
        if (al_truthy(unknown) and (modelled is None)):
            return ("Type error: call to " + str(callee) + " cannot pin length variable " + str(lv) + " on an unmodelled float lane; no proof obligation would check it")
        else:
            return None
    else:
        d = head(descs)
        a = (head(args) if pairp(args) else None)
        hit = (pairp(d) and al_eq(head(d), lv))
        cur = (xal_t12_arg_len_desc(a, tyof, tparams) if al_truthy(hit) else None)
        rest = (tail(args) if pairp(args) else None)
        mod2 = (modelled if al_truthy(modelled) else (tail(d) if al_truthy(hit) else None))
        unk2 = (unknown if al_truthy(unknown) else (al_bool((cur is None)) if al_truthy(hit) else None))
        if (cur is None):
            return xal_t12_check_one_lv(tail(descs), rest, lv, callee, tyof, tparams, known, mod2, unk2)
        elif (known is None):
            return xal_t12_check_one_lv(tail(descs), rest, lv, callee, tyof, tparams, cur, mod2, unk2)
        elif al_equal(known, cur):
            return xal_t12_check_one_lv(tail(descs), rest, lv, callee, tyof, tparams, known, mod2, unk2)
        else:
            return ("Type error: call to " + str(callee) + " instantiates length variable " + str(lv) + " as both " + xal_t12_desc_str(known) + " and " + xal_t12_desc_str(cur))

# Checks every length variable a callee binds, at one call site.
# local
def xal_t12_check_call_lvs(lvs: Any, descs: Any, args: Any, callee: Any, tyof: dict[Any, Any], tparams: Any) -> str | None:
    if (not pairp(lvs)):
        return None
    else:
        msg = xal_t12_check_one_lv(descs, args, head(lvs), callee, tyof, tparams, None, None, None)
        if (msg is None):
            return xal_t12_check_call_lvs(tail(lvs), descs, args, callee, tyof, tparams)
        else:
            return msg

# Validates length agreement at every call to a length-indexed callee inside one body.
# local
def xal_t12_check_calls(nodes: list[Any], lvsigs: dict[Any, Any], tyof: dict[Any, Any], tparams: Any) -> str | None:
    if (nodes is None):
        return None
    else:
        e = head(nodes)
        if (not (pairp(e) and al_truthy(xal_proper_list_p(e)) and symbolp(head(e)) and (head(e) in lvsigs))):
            return xal_t12_check_calls(tail(nodes), lvsigs, tyof, tparams)
        else:
            sig = lvsigs.get(head(e))
            msg = xal_t12_check_call_lvs(head(sig), tail(sig), tail(e), head(e), tyof, tparams)
            if (msg is None):
                return xal_t12_check_calls(tail(nodes), lvsigs, tyof, tparams)
            else:
                return msg

# Builds `name -> declared type` for the fixed parameters, used by the length-descriptor and
# raw-positional-write checks.
# local
def xal_t12_type_env(names: Any, types: Any, acc: dict[Any, Any]) -> dict[Any, Any]:
    if ((not pairp(names)) or (not pairp(types))):
        return acc
    else:
        return xal_t12_type_env(tail(names), tail(types), (acc if (head(types) is None) else map_put(acc, head(names), head(types))))

# Resolves one parameter's symbol-kind entry: `(vec t members nil)` for a closed singleton symbol
# union, `(vec nil nil nil)` for a plain `sym`, nil when the parameter is not symbol-kinded.
# local
def xal_t12_sym_entry(ty: Any, amap: dict[Any, Any], tmap: Any) -> Any:
    al = xal_t12_lookup_alias(ty, amap, tmap)
    eff = (tail(al) if ((not (al is None)) and al_eq(head(al), sym("symset"))) else ty)
    k = xal_t12_symset_kind(eff)
    if (not (k is None)):
        return [True, xal_t12_symset_members(k), None]
    elif (symbolp(ty) and
        (not (ty is None)) and
        al_truthy((lambda s: (al_equal(s, "sym") or al_equal(s, "symbol")))(xal_unbang_type_str(ty)))):
        return [None, None, None]
    else:
        return None

# Builds the symbol-scrutinee environment the `case` audit consults.
# local
def xal_t12_sym_env(names: Any, types: Any, amap: dict[Any, Any], tmap: Any, acc: dict[Any, Any]) -> dict[Any, Any]:
    if ((not pairp(names)) or (not pairp(types))):
        return acc
    else:
        e = xal_t12_sym_entry(head(types), amap, tmap)
        return xal_t12_sym_env(tail(names), tail(types), amap, tmap, (acc if (e is None) else map_put(acc, head(names), e)))

# Maps a parameter name to its declared type SYMBOL, for the declared-struct/ADT write guard.
# local
def xal_t12_decl_env(names: Any, types: Any, acc: dict[Any, Any]) -> dict[Any, Any]:
    if ((not pairp(names)) or (not pairp(types))):
        return acc
    else:
        return xal_t12_decl_env(tail(names), tail(types), (
            map_put(acc, head(names), head(types))
            if (symbolp(head(types)) and (not (head(types) is None)))
            else acc
        ))

# Wraps a list of contract expressions as `(requires ...)` or `(ensures ...)` forms.
# local
def xal_t12_contract_forms(kw: str, xs: Any, acc: list[Any]) -> list[Any]:
    if (not pairp(xs)):
        return reverse(acc)
    else:
        return xal_t12_contract_forms(kw, tail(xs), cons([kw, head(xs)], acc))

# Runs the three body audits of one function: flow-sensitive `case` well-formedness over symbol scrutinees,
# the raw positional write guard, and static call-site length agreement.
# local
def xal_t12_body_audits(bforms: Any, nodes: list[Any], symof: dict[Any, Any], tyof: dict[Any, Any], decls: dict[Any, bool], lvsigs: dict[Any, Any], tparams: Any, denv: dict[Any, Any]) -> str | None:
    m1 = xal_t12_check_cases_list(bforms, symof)
    if (not (m1 is None)):
        return m1
    else:
        m2 = xal_t12_check_vec_set(nodes, denv, decls)
        if (not (m2 is None)):
            return m2
        else:
            return xal_t12_check_calls(nodes, lvsigs, tyof, tparams)

# Rewrites one `def`/`def-`/`defun`/`defun-local`: erases Wave-T12 annotations to their base
# types and prepends the implicit `requires` (pure functions only) and `ensures` they denote.
# local
def xal_t12_rw_defun(f: Any, amap: dict[Any, Any], tmap: Any, srefs: dict[Any, Any], crefs: dict[Any, Any], decls: dict[Any, bool], lvsigs: dict[Any, Any]) -> tuple[bool, Any]:
    hres = xal_parse_defun_header_checked(head(tail(f)))
    praw = nth(2, f)
    if ((head(hres) is None) or (not al_truthy(xal_proper_list_p(praw)))):
        return cons(True, f)
    else:
        hr = tail(hres)
        tparams = al_at(hr, 1)
        sig = xal_mod_split_defun_sig(tail(tail(tail(f))))
        hasret = al_at(sig, 0)
        rawret = al_at(sig, 1)
        hascap = al_at(sig, 2)
        rawcap = al_at(sig, 3)
        bforms = al_at(sig, 4)
        pinfo = xal_parse_param_list_with(praw, True)
        if (head(pinfo) is None):
            return cons(True, f)
        else:
            info = tail(pinfo)
            names = al_at(info, 0)
            types = al_at(info, 1)
            has_cmp = xal_t21c_sig_has_compound_p(types, (rawret if al_truthy(hasret) else None))
            shape_msg = (
                None
                if al_truthy(has_cmp)
                else xal_t12_check_len_shapes(types, (rawret if al_truthy(hasret) else None), tparams)
            )
            if (not (shape_msg is None)):
                return xal_t12_err(shape_msg)
            else:
                return xal_t12_rw_defun_in(f, hr, praw, tparams, hasret, rawret, hascap, rawcap, bforms, names, types, amap, tmap, srefs, crefs, decls, lvsigs)

# Second half of the function rewrite: fact generation, body audits and reassembly.
# local
def xal_t12_rw_defun_in(f: Any, hr: Any, praw: Any, tparams: Any, hasret: bool, rawret: Any, hascap: bool, rawcap: Any, bforms: Any, names: Any, types: Any, amap: dict[Any, Any], tmap: Any, srefs: dict[Any, Any], crefs: dict[Any, Any], decls: dict[Any, bool], lvsigs: dict[Any, Any]) -> tuple[bool, Any]:
    lvr = (
        xal_t21c_vlen_sig_facts(
            names,
            types,
            (rawret if al_truthy(hasret) else None),
            tparams,
            str(al_at(hr, 0))
        )
        if al_truthy(xal_t21c_sig_has_compound_p(types, (rawret if al_truthy(hasret) else None)))
        else xal_t12_lenvar_loop(tparams, names, types, (rawret if al_truthy(hasret) else None), tparams, None, None)
    )
    pr = xal_t12_rw_params(praw, amap, tmap, srefs, None, None)
    rr = xal_t12_rw_ret((rawret if al_truthy(hasret) else None), amap, tmap, srefs)
    if (head(lvr) is None):
        return lvr
    elif (head(pr) is None):
        return pr
    elif (al_at(rr, 0) is None):
        return xal_t12_err(al_at(rr, 1))
    else:
        scope = xal_t12_scope_info(bforms)
        counts = head(scope)
        als = tail(scope)
        pset = xal_t12_drop_shadowed(map_keys(counts), xal_t12_syms_loop([names], {}), counts)
        nodes = xal_t12_body_nodes(bforms)
        tyof = xal_t12_scope_env(xal_t12_type_env(names, types, {}), counts, als, 4)
        denv = xal_t12_scope_env(xal_t12_decl_env(names, types, {}), counts, als, 4)
        symof = xal_t12_scope_env(xal_t12_sym_env(names, types, amap, tmap, {}), counts, als, 4)
        audit = xal_t12_body_audits(bforms, nodes, symof, tyof, decls, lvsigs, tparams, denv)
        ctor = (xal_t12_collect_ctor_ens(nodes, crefs, pset, None) if (audit is None) else cons(True, None))
        if (not (audit is None)):
            return xal_t12_err(audit)
        elif (head(ctor) is None):
            return ctor
        else:
            pure_p = xal_t12_pure_p(hascap, rawcap)
            reqs = (xal_append_fast(tail(tail(pr)), head(tail(lvr))) if al_truthy(pure_p) else None)
            ens = xal_append_fast(
                (None if (al_at(rr, 2) is None) else [al_at(rr, 2)]),
                xal_append_fast(tail(tail(lvr)), tail(ctor))
            )
            cforms = xal_append_fast(
                xal_t12_contract_forms(sym("requires"), reqs, None),
                xal_t12_contract_forms(sym("ensures"), ens, None)
            )
            tail_2 = xal_append_fast(cforms, bforms)
            withcap = (cons(rawcap, tail_2) if al_truthy(hascap) else tail_2)
            nrest = (cons(sym("->"), cons(al_at(rr, 1), withcap)) if al_truthy(hasret) else withcap)
            return cons(True, cons(head(f), cons(head(tail(f)), cons(head(tail(pr)), nrest))))

# `xal-collect-type-names-loop` pre-scans only `struct` and `data`, so the pass adds the 0-arity
# `(type ...)` alias names itself: a refinement may chain on another refined alias, and a binder
# may not shadow a declared type name.
# local
def xal_t12_add_alias_names(forms: Any, tmap: Any) -> Any:
    if (not pairp(forms)):
        return tmap
    else:
        f = head(forms)
        if (al_equal(xal_t12_head_name(f), "type") and
            (xal_proper_list_len(f) >= 3) and
            symbolp(head(tail(f))) and
            (not (head(tail(f)) is None)) and
            (not al_eq(head(tail(f)), True))):
            return xal_t12_add_alias_names(tail(forms), map_put(tmap, head(tail(f)), 0))
        else:
            return xal_t12_add_alias_names(tail(forms), tmap)

# Collects the names of every declared `struct` and `data` type, whose values may only be built
# through their generated constructors.
# local
def xal_t12_collect_decls(forms: Any, acc: dict[Any, bool]) -> dict[Any, bool]:
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        hn = xal_t12_head_name(f)
        if ((al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")) and
            (xal_proper_list_len(f) >= 2)):
            hdr = xal_parse_type_header(head(tail(f)))
            return xal_t12_collect_decls(tail(forms), (acc if (hdr is None) else map_put(acc, al_at(hdr, 0), True)))
        else:
            return xal_t12_collect_decls(tail(forms), acc)

# Per-parameter length-variable descriptor list of one signature (nil where a parameter carries
# no length variable), paired with the distinct length variables the signature binds.
# local
def xal_t12_sig_descs(types: Any, tparams: Any, acc: list[Any], lvs: list[Any]) -> tuple[Any, Any]:
    if (not pairp(types)):
        return cons(reverse(lvs), reverse(acc))
    else:
        lv = xal_t12_type_lenvar(head(types), tparams)
        return xal_t12_sig_descs(tail(types), tparams, cons(
            (
                None
                if (lv is None)
                else cons(lv, al_bool((not (xal_t12_len_term(head(types), sym("x")) is None))))
            ),
            acc
        ), (lvs if ((lv is None) or (not (member(lv, lvs) is None))) else cons(lv, lvs)))

# Builds the table of length-indexed callee signatures the call-site agreement check consults.
# local
def xal_t12_collect_lvsigs(forms: Any, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        if (not al_truthy(xal_t12_defun_form_p(f))):
            return xal_t12_collect_lvsigs(tail(forms), acc)
        else:
            hres = xal_parse_defun_header_checked(head(tail(f)))
            pinfo = (
                xal_parse_param_list_with(nth(2, f), True)
                if al_truthy(xal_proper_list_p(nth(2, f)))
                else cons(None, None)
            )
            if ((head(hres) is None) or (head(pinfo) is None) or (al_at(tail(hres), 1) is None)):
                return xal_t12_collect_lvsigs(tail(forms), acc)
            else:
                hr = tail(hres)
                sd = xal_t12_sig_descs(al_at(tail(pinfo), 1), al_at(hr, 1), None, None)
                return xal_t12_collect_lvsigs(tail(forms), (acc if (head(sd) is None) else map_put(acc, al_at(hr, 0), sd)))

# First rewriting pass: `struct` and `data` declarations, which must be known before any function
# can reference their field invariants.
# local
def xal_t12_pass_decls(forms: Any, amap: dict[Any, Any], tmap: Any, acc: list[Any], srefs: dict[Any, Any], crefs: dict[Any, Any]) -> tuple[bool, Any]:
    if (not pairp(forms)):
        return cons(True, [reverse(acc), srefs, crefs])
    else:
        f = head(forms)
        hn = xal_t12_head_name(f)
        if ((al_equal(hn, "struct") or al_equal(hn, "defstruct")) and (xal_proper_list_len(f) >= 2)):
            r = xal_t12_rw_struct(f, amap, tmap, srefs, crefs)
            if (head(r) is None):
                return r
            else:
                return xal_t12_pass_decls(tail(forms), amap, tmap, cons(al_at(tail(r), 0), acc), al_at(tail(r), 1), al_at(tail(r), 2))
        elif (al_equal(hn, "data") and (xal_proper_list_len(f) >= 2)):
            r = xal_t12_rw_data(f, amap, tmap, crefs)
            if (head(r) is None):
                return r
            else:
                return xal_t12_pass_decls(tail(forms), amap, tmap, cons(head(tail(r)), acc), srefs, tail(tail(r)))
        else:
            return xal_t12_pass_decls(tail(forms), amap, tmap, cons(f, acc), srefs, crefs)

# Second rewriting pass: every function declaration, plus removal of the consumed Wave-T12
# `(type ...)` alias forms, which have no meaning left once their targets are inlined.
# local
def xal_t12_pass_defuns(forms: Any, amap: dict[Any, Any], tmap: Any, srefs: dict[Any, Any], crefs: dict[Any, Any], decls: dict[Any, bool], lvsigs: dict[Any, Any], acc: list[Any]) -> tuple[bool, Any]:
    if (not pairp(forms)):
        return cons(True, reverse(acc))
    else:
        f = head(forms)
        if (al_equal(xal_t12_head_name(f), "type") and
            al_num_eq(xal_proper_list_len(f), 3) and
            symbolp(head(tail(f))) and
            (head(tail(f)) in amap) and
            al_eq(head(amap.get(head(tail(f)))), sym("refine"))):
            r = xal_t12_rw_field_type(head(tail(f)), amap, tmap)
            if (al_at(r, 0) is None):
                return xal_t12_err(al_at(r, 1))
            else:
                return xal_t12_pass_defuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons([sym("type"), head(tail(f)), xal_t14_ref_type(al_at(r, 1), al_at(r, 2), al_at(r, 3))], acc))
        elif (al_equal(xal_t12_head_name(f), "type") and
            al_num_eq(xal_proper_list_len(f), 3) and
            symbolp(head(tail(f))) and
            (head(tail(f)) in amap) and
            al_eq(head(amap.get(head(tail(f)))), sym("ctr"))):
            cr = xal_t18_rw_container(tail(amap.get(head(tail(f)))), sym("__xal_a"), amap, tmap)
            if al_eq(al_at(cr, 0), sym("ok")):
                return xal_t12_pass_defuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons([sym("type"), head(tail(f)), al_at(cr, 1)], acc))
            else:
                return xal_t12_err(al_at(cr, 1))
        elif al_truthy(xal_t12_defun_form_p(f)):
            r = xal_t12_rw_defun(f, amap, tmap, srefs, crefs, decls, lvsigs)
            if (head(r) is None):
                return r
            else:
                return xal_t12_pass_defuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons(tail(r), acc))
        else:
            return xal_t12_pass_defuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons(f, acc))

# Rejects a singleton symbol literal left in a container, map, option or any other nested type
# position, where nothing can discharge its membership fact.
# local
def xal_t12_check_nested(forms: Any) -> str | None:
    if (not pairp(forms)):
        return None
    else:
        f = head(forms)
        if (al_equal(xal_t12_head_name(f), "type") and
            al_num_eq(xal_proper_list_len(f), 3) and
            al_truthy(xal_t12_nested_symlit_p(nth(2, f), True))):
            return ("Type error: singleton symbol type is only valid in parameter, return, field and " + "alias positions, not nested in " + format_sexp(nth(2, f)))
        else:
            return xal_t12_check_nested(tail(forms))

# Entry point: desugars Wave-T12 features #4, #5 and #6 into the existing implicit-contract
# pipeline, leaving every other form untouched.  Runs before type-alias expansion, so the rest of
# the extractor only ever sees syntax it already models.
def xal_t12_desugar_forms(forms: Any) -> tuple[bool, Any]:
    tmap = xal_t12_add_alias_names(forms, xal_collect_type_names_loop(forms, {}))
    return xal_let_ok(
        (amap0(xal_t12_collect_aliases(forms, tmap, {})))(),
        (
            lambda amap:
                (
                    lambda nested:
                        (
                            lambda cyc:
                                (
                                    lambda hyg:
                                        (
                                            lambda pre:
                                                (
                                                    xal_t12_err(pre)
                                                    if (not (pre is None))
                                                    else xal_let_ok(
                                                        (d1(xal_t12_pass_decls(forms, xal_t21a_with_ntrefs(forms, amap, tmap), tmap, None, {}, {})))(),
                                                        (
                                                            lambda forms1, srefs, crefs:
                                                                xal_t12_pass_defuns(forms1, amap, tmap, srefs, crefs, xal_t12_collect_decls(forms1, {}), xal_t12_collect_lvsigs(forms1, {}), None)
                                                        )(al_at(d1, 0), al_at(d1, 1), al_at(d1, 2))
                                                    )
                                                )
                                        )((nested if (not (nested is None)) else (cyc if (not (cyc is None)) else hyg)))
                                )((
                                        xal_t12_check_binders(forms, tmap, xal_t12_collect_blocked(forms, {}))
                                        if (nested is None)
                                        else None
                                    ))
                        )(xal_t12_validate_aliases(map_keys(amap), amap, tmap))
                )(xal_t12_check_nested(forms))
        )(xal_t12_forward_aliases(forms, amap0, 8))
    )

# Binder names introduced by one `let`-style binding list, paired with the bare symbol each is
# bound to when there is one, which is what makes an alias resolvable.
# local
def xal_t12_let_binders(binds: Any, counts: dict[Any, int], als: dict[Any, Any]) -> tuple[Any, Any]:
    if (not pairp(binds)):
        return cons(counts, als)
    else:
        b = head(binds)
        lp = (xal_let_lhs_parts(head(b)) if (pairp(b) and al_num_eq(xal_proper_list_len(b), 2)) else None)
        if (lp is None):
            return xal_t12_let_binders(tail(binds), (xal_t12_bump(counts, xal_let_lhs_sym(head(b))) if pairp(b) else counts), als)
        else:
            v = al_at(lp, 0)
            rhs = head(tail(b))
            return xal_t12_let_binders(tail(binds), xal_t12_bump(counts, v), (
                map_put(als, v, rhs)
                if (symbolp(rhs) and (not (rhs is None)) and (not al_eq(rhs, True)))
                else als
            ))

# Counts one more lexical binding of a name; a name bound more than once never yields an alias.
# local
def xal_t12_bump(counts: dict[Any, int], v: Any) -> dict[Any, int]:
    if (not (symbolp(v) and (not (v is None)) and (not al_eq(v, True)))):
        return counts
    else:
        return map_put(counts, v, al_wrap((1 + al_map_get_or(counts, v, 0))))

# Counts every symbol appearing in a binder region (a `bind` variable list, a lambda parameter
# list or a `match` pattern), deliberately over-collecting so shadowing is never missed.
# local
def xal_t12_bump_all(e: Any, counts: dict[Any, int]) -> dict[Any, int]:
    return xal_t12_bump_keys(map_keys(xal_t12_syms_loop([e], {})), counts)

# Folds a collected symbol set into the shadowing counts.
# local
def xal_t12_bump_keys(ks: Any, counts: dict[Any, int]) -> dict[Any, int]:
    if (not pairp(ks)):
        return counts
    else:
        return xal_t12_bump_keys(tail(ks), xal_t12_bump(counts, head(ks)))

# Walks a body recording every lexically bound name and every single-binding `let` alias of a
# bare symbol.  The constructor, `case` and call-site audits all read this, so a parameter whose
# name is shadowed anywhere loses its meaning and an alias of a parameter gains it.
# local
def xal_t12_scope_loop(stk: list[Any], counts: dict[Any, int], als: dict[Any, Any]) -> tuple[Any, Any]:
    if (stk is None):
        return cons(counts, als)
    else:
        e = head(stk)
        rem = tail(stk)
        if (not pairp(e)):
            return xal_t12_scope_loop(rem, counts, als)
        elif (not al_truthy(xal_proper_list_p(e))):
            return xal_t12_scope_loop(cons(head(e), cons(tail(e), rem)), counts, als)
        elif (symbolp(head(e)) and
            (xal_proper_list_len(e) >= 2) and
            (al_eq(head(e), sym("let")) or al_eq(head(e), sym("let*")) or al_eq(head(e), sym("par-let"))) and
            al_truthy(xal_proper_list_p(head(tail(e))))):
            r = xal_t12_let_binders(head(tail(e)), counts, als)
            return xal_t12_scope_loop(xal_rev_append(tail(e), rem), head(r), tail(r))
        elif (symbolp(head(e)) and
            (xal_proper_list_len(e) >= 2) and
            (al_eq(head(e), sym("bind")) or al_eq(head(e), sym("mv-let")) or al_eq(head(e), sym("lambda")))):
            return xal_t12_scope_loop(xal_rev_append(tail(tail(e)), rem), xal_t12_bump_all(head(tail(e)), counts), als)
        elif al_truthy(xal_t12_match_form_p(e)):
            return xal_t12_scope_loop(xal_rev_append(tail(tail(e)), cons(head(tail(e)), rem)), xal_t12_bump_all(xal_t12_match_pats(tail(tail(e)), None), counts), als)
        else:
            return xal_t12_scope_loop((
                cons(head(e), xal_rev_append(tail(e), rem))
                if pairp(head(e))
                else xal_rev_append(tail(e), rem)
            ), counts, als)

# Collects every `match` clause pattern of one form, for the shadowing count.
# local
def xal_t12_match_pats(cls: Any, acc: list[Any]) -> list[Any]:
    if (not pairp(cls)):
        return reverse(acc)
    else:
        sr = xal_split_match_clause(head(cls))
        return xal_t12_match_pats(tail(cls), (cons(al_at(sr, 1), acc) if al_truthy(al_at(sr, 0)) else acc))

# Scope summary of one function body.
# local
def xal_t12_scope_info(body: Any) -> tuple[Any, Any]:
    return xal_t12_scope_loop([body], {}, {})

# Drops every shadowed name from an environment: inside the body that name no longer denotes the
# parameter, so no fact about the parameter may be attached to it.
# local
def xal_t12_drop_shadowed(ks: Any, env: dict[Any, Any], counts: dict[Any, int]) -> dict[Any, Any]:
    if (not pairp(ks)):
        return env
    else:
        return xal_t12_drop_shadowed(tail(ks), (map_del(env, head(ks)) if (head(ks) in counts) else env), counts)

# Extends an environment with the `let` aliases that resolve to an entry already in it, so a
# `(let ((x m)) ...)` alias of a parameter is audited exactly as the parameter is.
# local
def xal_t12_add_aliases(ks: Any, env: dict[Any, Any], als: dict[Any, Any], counts: dict[Any, int]) -> dict[Any, Any]:
    if (not pairp(ks)):
        return env
    else:
        k = head(ks)
        src = als.get(k)
        return xal_t12_add_aliases(tail(ks), (
            map_put(env, k, env.get(src))
            if (al_num_eq(al_map_get_or(counts, k, 0), 1) and (src in env))
            else env
        ), als, counts)

# Applies shadowing and aliasing to one environment, repeated so a chain of aliases resolves.
# local
def xal_t12_scope_env(env: dict[Any, Any], counts: dict[Any, int], als: dict[Any, Any], n: int) -> dict[Any, Any]:
    e0 = xal_t12_drop_shadowed(map_keys(counts), env, counts)
    return xal_t12_scope_env_loop(e0, als, counts, n)

# Iterates alias resolution to a fixed depth so `(let ((x m) (y x)) ...)` resolves `y` too.
# local
def xal_t12_scope_env_loop(env: dict[Any, Any], als: dict[Any, Any], counts: dict[Any, int], n: int) -> dict[Any, Any]:
    if (n <= 0):
        return env
    else:
        return xal_t12_scope_env_loop(xal_t12_add_aliases(map_keys(als), env, als, counts), als, counts, al_wrap((n - 1)))

# Names a refinement binder may not shadow: declared nominal `struct`/`data` names plus every
# `data` variant name. Type aliases are per-declaration and do not block binders in sibling aliases.
# local
def xal_t12_collect_blocked(forms: Any, acc: dict[Any, bool]) -> dict[Any, bool]:
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        hn = xal_t12_head_name(f)
        if (not ((xal_proper_list_len(f) >= 2) and
            (al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")))):
            return xal_t12_collect_blocked(tail(forms), acc)
        else:
            hdr = xal_parse_type_header(head(tail(f)))
            a1 = (acc if (hdr is None) else map_put(acc, al_at(hdr, 0), True))
            return xal_t12_collect_blocked(tail(forms), (xal_t12_add_variant_names(tail(tail(f)), a1) if al_equal(hn, "data") else a1))

# Adds every `data` variant name to the blocked-binder set.
# local
def xal_t12_add_variant_names(vs: Any, acc: dict[Any, bool]) -> dict[Any, bool]:
    if (not pairp(vs)):
        return acc
    else:
        v = head(vs)
        return xal_t12_add_variant_names(tail(vs), (map_put(acc, v, True) if (symbolp(v) and (not (v is None)) and (not al_eq(v, True))) else (map_put(acc, head(v), True) if (pairp(v) and symbolp(head(v)) and (not (head(v) is None))) else acc)))

# Walks one declaration for refinement shapes, checking binder hygiene and the predicate cap.
# `self` is the enclosing alias name, the one name a binder is allowed to shadow.
# local
def xal_t12_binder_scan(stk: list[Any], tmap: Any, blocked: dict[Any, bool], self: Any) -> str | None:
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if (not pairp(e)):
            return xal_t12_binder_scan(rem, tmap, blocked, self)
        elif (not al_truthy(xal_proper_list_p(e))):
            return xal_t12_binder_scan(cons(head(e), cons(tail(e), rem)), tmap, blocked, self)
        elif al_truthy(xal_t12_refine_form_p(e, tmap)):
            msg = xal_t12_binder_scan_one(e, tmap, blocked, self)
            if (msg is None):
                return xal_t12_binder_scan(rem, tmap, blocked, self)
            else:
                return msg
        else:
            return xal_t12_binder_scan(xal_rev_append(e, rem), tmap, blocked, self)

# Hygiene and cap verdict for one refinement shape.
# local
def xal_t12_binder_scan_one(e: Any, tmap: Any, blocked: dict[Any, bool], self: Any) -> str | None:
    hyg = xal_t12_binder_hygiene_error(head(tail(e)), blocked, self)
    cap = xal_t12_pred_cap_error(e)
    if (hyg is None):
        return cap
    else:
        return hyg

# Checks every alias target and every struct or ADT field of the program for binder hygiene and
# the shared predicate cap, before any rewriting happens.
# local
def xal_t12_check_binders(forms: Any, tmap: Any, blocked: dict[Any, bool]) -> str | None:
    if (not pairp(forms)):
        return None
    else:
        f = head(forms)
        hn = xal_t12_head_name(f)
        self = (
            head(tail(f))
            if (al_equal(hn, "type") and (xal_proper_list_len(f) >= 3) and symbolp(head(tail(f))))
            else None
        )
        msg = (
            xal_t12_binder_scan([tail(tail(f))], tmap, blocked, self)
            if ((not (self is None)) or
                al_equal(hn, "struct") or
                al_equal(hn, "defstruct") or
                al_equal(hn, "data"))
            else None
        )
        if (msg is None):
            return xal_t12_check_binders(tail(forms), tmap, blocked)
        else:
            return msg

# Constructor, struct maker and `-with-` updater names whose arguments carry a Wave-T12 field obligation, keyed for
# the Wave-T14-1 fail-closed scan of code the Lean model never extracts. Malformed declarations yield an empty set;
# the main pass reports them.
def xal_t12_ctor_ref_names(forms: Any) -> dict[Any, bool]:
    tmap = xal_t12_add_alias_names(forms, xal_collect_type_names_loop(forms, {}))
    ar = xal_t12_collect_aliases(forms, tmap, {})
    if (head(ar) is None):
        return {}
    else:
        d1 = xal_t12_pass_decls(forms, xal_t21a_with_ntrefs(forms, xal_t12_forward_aliases(forms, tail(ar), 8), tmap), tmap, None, {}, {})
        if (head(d1) is None):
            return {}
        else:
            return xal_t12_keys_set(map_keys(al_at(tail(d1), 2)), {})

# Folds a key list into a name set.
# local
def xal_t12_keys_set(ks: list[Any], acc: dict[Any, bool]) -> dict[Any, bool]:
    if (ks is None):
        return acc
    else:
        return xal_t12_keys_set(tail(ks), map_put(acc, head(ks), True))

