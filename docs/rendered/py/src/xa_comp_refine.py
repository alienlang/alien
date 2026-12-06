# [Alien pure view (python) | 104 fns, 0 structs | 0 effectful]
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

# Lowercased print name of a symbol, the spelling every declaration table in the compiler is keyed by.
def xa_ref_low(x):
    return string_downcase(str(x))

# `xa-ref-low` for a candidate binder of any shape: a non-symbol can never match a declaration name.
def xa_ref_low2(x):
    if symbolp(x):
        return xa_ref_low(x)
    else:
        return ""

# True when `s` starts with `pfx`, used for the generated `<struct>-with-<field>` updater exemption.
def xa_ref_prefix_p(s, pfx):
    return (string_eq_at(s, 0, pfx) if (al_len(s) >= al_len(pfx)) else None)

# True when `x` can bind a refinement predicate: a plain non-reserved symbol, never a keyword, number,
# effect token, qualified name or list.
def xa_ref_binder_sym_p(x):
    return (
        (
            (
                (
                    lambda s:
                        (
                            al_bool((al_len(s) > 0)) and
                            (
                                al_bool((not al_equal(al_at(s, 0), 33))) and
                                (
                                    al_bool((not al_equal(s, "_"))) and
                                    (al_bool((not al_equal(s, "nil"))) and al_bool((string_find(s, "/", 0) < 0)))
                                )
                            )
                        )
                )(xa_ref_low(x))
                if (not al_eq(x, True))
                else None
            )
            if (not (x is None))
            else None
        )
        if symbolp(x)
        else None
    )

# Binds a refinement predicate's binder to the value it constrains with a `let` instead of renaming the binder
# inside the predicate. That is capture-avoiding in both directions: a binding inside the predicate that
# shadows the binder keeps its own meaning, and a predicate that mentions the target name reads the target it
# always meant, so no rename can turn a predicate into a tautology.
def xa_ref_bind_pred(pred, bsym, to):
    if (pred is None):
        return None
    else:
        return [sym("let"), [[bsym, to]], pred]

# Folds a predicate list into one expression: `nil` for none, the predicate itself for one, an `and` chain
# otherwise, so a single-predicate alias keeps the exact shape the user wrote.
def xa_ref_conj_list(ps):
    if (ps is None):
        return None
    elif (tail(ps) is None):
        return head(ps)
    else:
        return cons(sym("and"), ps)

# Conjoins an alias predicate with an inline one, dropping either side when it is absent.
def xa_ref_conj(a, b):
    if (a is None):
        return b
    elif (b is None):
        return a
    else:
        return [sym("and"), a, b]

# True when `hd` heads a type expression rather than a predicate call, so `(map k (vec k))` is never read as a
# refinement of `map` and `(> p 0)` always is.
def xa_ref_type_head_p(hd, tnames):
    return (
        (
            lambda s:
                al_or(
                    xa_builtin_type_name_p(s),
                    lambda: al_or(xa_numeric_type_name_p(s), lambda: al_bool((not (xa_sb_has_p(s, tnames) is None))))
                )
        )(xa_ref_low(hd))
        if symbolp(hd)
        else None
    )

# True when every element of `ps` is a call-shaped predicate form, the locked refinement grammar for the
# predicates of a refinement spec (several predicates mean their conjunction).
def xa_ref_preds_shape_p(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        return None
    elif (pairp(head(ps)) and al_truthy(xa_proper_list_p(head(ps))) and symbolp(head(head(ps)))):
        return xa_ref_preds_shape_p(tail(ps))
    else:
        return None

# Names a type head that takes type arguments or structure, so it can never be the base of a refinement spec;
# `(map k (vec k))` and `(fn (a) bool)` stay type applications.
def xa_ref_param_head_p(s):
    return xa_str_in(
        s,
        "fn",
        "function",
        "values",
        "struct",
        "data",
        "type",
        "module",
        "import",
        "?",
        "tuple",
        "or",
        "opt",
        "map",
        "vec",
        "vector",
        "pvec",
        "list",
        "pair",
        "future",
        "pid",
        "t",
        "nil",
        "_",
        "any",
        "record",
        "!record"
    )

# True when `hd` can be the base of a refinement spec: a symbol naming an atomic type, a 0-arity declared type
# or another refinement alias, per the locked Wave-T12 refinement grammar (never a compound type expression).
def xa_ref_base_ok_p(hd, tnames):
    return (
        (
            (
                lambda s:
                    (
                        (
                            (
                                (lambda ar: (al_bool((ar is None)) or al_equal(ar, 0)))(xa_sb_get_val(s, tnames))
                                if (xa_ref_param_head_p(s) is None)
                                else None
                            )
                            if (not al_equal(al_at(s, 0), 33))
                            else None
                        )
                        if (al_len(s) > 0)
                        else None
                    )
            )(xa_ref_low(hd))
            if (not (hd is None))
            else None
        )
        if symbolp(hd)
        else None
    )

# True when the base of a refinement spec provably takes no type arguments: an atomic builtin or numeric
# type, or a type this unit declares with arity 0. Such a base can never head a type application, so a
# binder that merely shares a declared type's name (`(type Port (i64 p ...))`, whose own folded name is the
# binder, or a binder named after a sibling struct) is still a binder, not a type argument.
def xa_ref_base_atomic_p(hd, tnames):
    return (
        (
            lambda s:
                al_or(
                    xa_builtin_type_name_p(s),
                    lambda: al_or(xa_numeric_type_name_p(s), lambda: al_equal(xa_sb_get_val(s, tnames), 0))
                )
        )(xa_ref_low(hd))
        if symbolp(hd)
        else None
    )

# Classifies a type expression: 2 for a well-formed refinement spec `(Base binder pred ...)`, 1 for an attempt
# whose binder is unusable (rejected by the caller), 0 for a plain or parameterized type.
def xa_ref_spec_kind(texpr, tnames, tpset):
    if ((pairp(texpr) is None) or (xa_proper_list_p(texpr) is None) or (xa_list_len(texpr) < 3)):
        return 0
    else:
        b = nth(1, texpr)
        ps = tail(tail(texpr))
        atomic = xa_ref_base_atomic_p(head(texpr), tnames)
        if (xa_ref_base_ok_p(head(texpr), tnames) is None):
            return 0
        elif (xa_ref_preds_shape_p(ps) is None):
            return 0
        elif (not (xa_sb_has_p(xa_ref_low2(b), tpset) is None)):
            return 0
        elif ((atomic is None) and (not (xa_sb_has_p(xa_ref_low2(b), tnames) is None))):
            return 0
        elif ((atomic is None) and symbolp(b) and al_truthy(xa_ref_type_head_p(b, tnames))):
            return 0
        elif (xa_ref_binder_sym_p(b) is None):
            return 1
        else:
            return 2

# Rejects a refinement spec whose binder is not a plain variable symbol, keeping a malformed alias or field
# from silently compiling as an unconstrained type.
def xa_ref_chk_spec(kind, texpr, ctx):
    if al_equal(kind, 1):
        raise RuntimeError(("Type error: refinement binder must be a variable symbol in " + (ctx + (": " + format_sexp(texpr)))))
    else:
        return True

# Collects every declared struct, ADT and type-alias name of the unit with its arity, the vocabulary that keeps
# a refinement spec apart from a parameterized type application.
def xa_ref_collect_tnames(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            pairp(tail(f)) and
            al_truthy(xa_str_in(xa_ref_low(head(f)), "type", "struct", "defstruct", "data"))):
            h = xa_parse_type_hdr(nth(1, f), "Type error")
            return xa_ref_collect_tnames(tail(forms), xa_avl_put(nth(0, h), nth(1, h), acc))
        else:
            return xa_ref_collect_tnames(tail(forms), acc)

# Type parameters of a `(type (Name a) ...)` header as a lookup set, so a generic alias body never reads its own
# parameter as a refinement binder.
def xa_ref_hdr_tpset(hdr):
    return xa_str_list_to_avl(nth(2, xa_parse_type_hdr(hdr, "Type error")), None)

# Node budget of the free-variable scan of an alias predicate; a predicate past the budget is accepted, so
# the check never turns a pathological but legal predicate into a compile error.
def xa_ref_fv_lim():
    return 2048

# Binding special forms the free-variable scan models exactly.
def xa_ref_fv_binder_head_p(s):
    return xa_str_in(s, "let", "let*", "lambda")

# Heads the free-variable scan does not model: binding forms whose binders it cannot read, and `quote`,
# whose datum is not an expression at all. Only that sub-expression is skipped. Every sibling expression
# still has to pass, so meeting one of these can no longer wave a free variable through the rest of the
# predicate.
def xa_ref_fv_opaque_head_p(s):
    return xa_str_in(
        s,
        "bind",
        "mv-let",
        "match",
        "recv-match",
        "par-let",
        "with-arena",
        "case",
        "quote",
        "for"
    )

# Names that are values in their own right rather than references: `t`, `nil`, a keyword, an effect token.
def xa_ref_fv_literal_sym_p(x):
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
                                (al_bool((al_len(s) > 0)) and (al_equal(al_at(s, 0), 58) or al_equal(al_at(s, 0), 33)))
                            )
                        )
                    )
            )(xa_ref_low(x))
        )
    )

# Name bound by one `let` binding or `lambda` parameter entry (`x`, `(x e)`, `((x T) e)`, `(x T pred)`).
def xa_ref_fv_bnd_name(b):
    if symbolp(b):
        return b
    elif (pairp(b) is None):
        return None
    elif symbolp(head(b)):
        return head(b)
    elif (pairp(head(b)) and symbolp(head(head(b)))):
        return head(head(b))
    else:
        return None

# Adds every name a binding or parameter list introduces to the scope set.
def xa_ref_fv_add_names(bs, sc):
    if (pairp(bs) is None):
        return sc
    else:
        nm = xa_ref_fv_bnd_name(head(bs))
        return xa_ref_fv_add_names(tail(bs), (xa_avl_put(xa_ref_low(nm), True, sc) if symbolp(nm) else sc))

# Pushes every initializer expression of a `let` binding list onto the scan worklist under scope `sc`.
def xa_ref_fv_push_inits(bs, sc, stk):
    if (pairp(bs) is None):
        return stk
    else:
        b = head(bs)
        return xa_ref_fv_push_inits(tail(bs), sc, (cons(cons(nth(1, b), sc), stk) if (pairp(b) and pairp(tail(b))) else stk))

# Pushes every initializer of a `let*` binding list under the scope in effect AT that binding: the names
# earlier bindings introduce and no later one. Extending the scope with all of them upfront would let a
# later binding back-shadow a free name in an earlier initializer, so `(let* ((a y) (y 1)) (= p a))` read
# the use site's `y` while the scan called it bound.
def xa_ref_fv_push_inits_seq(bs, sc, stk):
    if (pairp(bs) is None):
        return stk
    else:
        b = head(bs)
        nm = xa_ref_fv_bnd_name(b)
        nstk = (cons(cons(nth(1, b), sc), stk) if (pairp(b) and pairp(tail(b))) else stk)
        return xa_ref_fv_push_inits_seq(tail(bs), (xa_avl_put(xa_ref_low(nm), True, sc) if symbolp(nm) else sc), nstk)

# Pushes every form of a body list onto the scan worklist under scope `sc`.
def xa_ref_fv_push_body(es, sc, stk):
    if (pairp(es) is None):
        return stk
    else:
        return xa_ref_fv_push_body(tail(es), sc, cons(cons(head(es), sc), stk))

# Body forms of a `lambda`, skipping the parameter list and an optional `-> RetType` annotation, whose two
# tokens are types rather than expressions.
def xa_ref_fv_lam_body(e):
    rest = tail(tail(e))
    if (pairp(rest) and symbolp(head(rest)) and al_equal(xa_ref_low(head(rest)), "->")):
        return tail(tail(rest))
    else:
        return rest

# Worklist scan of an alias predicate rejecting any free value name: only the alias binder, a name bound
# inside the predicate and a call head (a function name) may appear. A refined alias is expanded at every
# use site, so a free name would silently capture whatever the use site happens to bind under that name
# (`(type EqY (i64 p (= p y)))` used on `(def f ((x EqY) (y i64)) ...)` would read the caller's `y`).
def xa_ref_fv_scan(stk, bsym, ctx, n):
    if (stk is None):
        return True
    elif (n > xa_ref_fv_lim()):
        return True
    else:
        it = head(stk)
        e = head(it)
        sc = tail(it)
        rem = tail(stk)
        if al_truthy(xa_ref_fv_literal_sym_p(e)):
            return xa_ref_fv_scan(rem, bsym, ctx, (n + 1))
        elif symbolp(e):
            if (al_equal(xa_ref_low(e), xa_ref_low(bsym)) or (not (xa_sb_has_p(xa_ref_low(e), sc) is None))):
                return xa_ref_fv_scan(rem, bsym, ctx, (n + 1))
            else:
                raise RuntimeError(("Type error: refinement predicate in " + (ctx + (" references free variable " + (str(e) + ("; only the binder " + (str(bsym) + " and function names may appear")))))))
        elif (pairp(e) is None):
            return xa_ref_fv_scan(rem, bsym, ctx, (n + 1))
        elif (xa_proper_list_p(e) is None):
            return xa_ref_fv_scan(rem, bsym, ctx, (n + 1))
        elif (symbolp(head(e)) is None):
            return xa_ref_fv_scan(xa_ref_fv_push_body(e, sc, rem), bsym, ctx, (n + 1))
        elif al_truthy(xa_ref_fv_opaque_head_p(xa_ref_low(head(e)))):
            return xa_ref_fv_scan(rem, bsym, ctx, (n + 1))
        elif al_truthy(xa_ref_fv_binder_head_p(xa_ref_low(head(e)))):
            hs = xa_ref_low(head(e))
            bs = nth(1, e)
            nsc = xa_ref_fv_add_names(bs, sc)
            if al_equal(hs, "lambda"):
                return xa_ref_fv_scan(xa_ref_fv_push_body(xa_ref_fv_lam_body(e), nsc, rem), bsym, ctx, (n + 1))
            elif al_equal(hs, "let"):
                return xa_ref_fv_scan(xa_ref_fv_push_inits(bs, sc, xa_ref_fv_push_body(tail(tail(e)), nsc, rem)), bsym, ctx, (n + 1))
            else:
                return xa_ref_fv_scan(xa_ref_fv_push_inits_seq(bs, sc, xa_ref_fv_push_body(tail(tail(e)), nsc, rem)), bsym, ctx, (n + 1))
        else:
            return xa_ref_fv_scan(xa_ref_fv_push_body(tail(e), sc, rem), bsym, ctx, (n + 1))

# Runs the free-variable check over every predicate of one refined alias.
def xa_ref_fv_chk_preds(ps, bsym, ctx):
    if (pairp(ps) is None):
        return True
    else:
        _r = xa_ref_fv_scan([cons(head(ps), None)], bsym, ctx, 0)
        return xa_ref_fv_chk_preds(tail(ps), bsym, ctx)

# Collects the unit's refined `(type Name (Base b pred ...))` aliases into `(table plain-table order)`:
# each refined alias records `(binder preds base)` and each plain `(type A B)` records its target, so a plain
# alias of a refined one inherits the refinement.
def xa_ref_collect_refs(forms, tnames, tab, plains, order):
    if (forms is None):
        return [tab, plains, reverse(order)]
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(xa_ref_low(head(f)), "type") and
            al_truthy(xa_proper_list_p(f)) and
            al_equal(xa_list_len(f), 3)):
            hdr = nth(1, f)
            nm = nth(0, xa_parse_type_hdr(hdr, "Type error"))
            tgt = nth(2, f)
            kind = xa_ref_spec_kind(tgt, tnames, xa_ref_hdr_tpset(hdr))
            _chk = xa_ref_chk_spec(kind, tgt, ("type " + nm))
            if al_equal(kind, 2):
                if (not (xa_sb_has_p(nm, tab) is None)):
                    raise RuntimeError(("Type error: duplicate type alias " + nm))
                else:
                    _fv = xa_ref_fv_chk_preds(tail(tail(tgt)), nth(1, tgt), ("type " + nm))
                    return xa_ref_collect_refs(tail(forms), tnames, xa_avl_put(nm, [nth(1, tgt), tail(tail(tgt)), head(tgt)], tab), plains, cons(nm, order))
            elif (symbolp(tgt) and (not (tgt is None))):
                return xa_ref_collect_refs(tail(forms), tnames, tab, xa_avl_put(nm, tgt, plains), cons(nm, order))
            else:
                return xa_ref_collect_refs(tail(forms), tnames, tab, plains, order)
        else:
            return xa_ref_collect_refs(tail(forms), tnames, tab, plains, order)

# Walks an alias chain from `nm`, collecting each level as `(binder . predicates)` from the innermost base
# outward; a plain alias is followed through, and a repeated name is a cycle and fails closed.
def xa_ref_chain_loop(nm, tab, plains, seen, acc):
    if (not (xa_sb_has_p(nm, seen) is None)):
        raise RuntimeError(("Type error: cyclic refined type alias " + nm))
    else:
        ent = xa_sb_get_val(nm, tab)
        pl = xa_sb_get_val(nm, plains)
        if (not (ent is None)):
            return xa_ref_chain_loop(xa_ref_low(nth(2, ent)), tab, plains, xa_avl_put(nm, True, seen), cons(cons(nth(0, ent), nth(1, ent)), acc))
        elif (not (pl is None)):
            return xa_ref_chain_loop(xa_ref_low(pl), tab, plains, xa_avl_put(nm, True, seen), acc)
        else:
            return acc

# Resolves one alias to its base-first list of `(binder . predicates)` levels, so a chained alias such as
# `(type PrivPort (Port p (<= p 1023)))` carries `Port`'s range ahead of its own bound.
def xa_ref_resolve_one(nm, tab, plains):
    return xa_ref_chain_loop(nm, tab, plains, None, None)

# Builds the resolved refinement table keyed by alias name; a plain alias of a refined one resolves to the
# same levels, so `(type MyPort Port)` keeps `Port`'s predicate.
def xa_ref_resolve_all(names, tab, plains, acc):
    if (names is None):
        return acc
    else:
        return xa_ref_resolve_all(tail(names), tab, plains, xa_avl_put(head(names), xa_ref_resolve_one(head(names), tab, plains), acc))

# Conjoins the predicates of one chain level under a `let` binding its own binder to `to`.
def xa_ref_level_pred(lv, to):
    return xa_ref_bind_pred(xa_ref_conj_list(tail(lv)), head(lv), to)

# Folds every chain level of a resolved alias into one predicate over `to`.
def xa_ref_levels_pred(lvs, to, acc):
    if (lvs is None):
        return acc
    else:
        return xa_ref_levels_pred(tail(lvs), to, xa_ref_conj(acc, xa_ref_level_pred(head(lvs), to)))

# Predicate of refined alias `nm` over the value `to`, or nil when `nm` carries no refinement.
def xa_ref_alias_pred(nm, to, rtab):
    lvs = xa_sb_get_val(nm, rtab)
    if (lvs is None):
        return None
    else:
        return xa_ref_levels_pred(lvs, to, None)

# Peels outer nullable `(? ...)` wrappers off `rawt`, returning `(inner . depth)` tail-recursively.
def xa_ref_unwrap_opt(rawt, depth):
    if (pairp(rawt) and
        al_truthy(xa_proper_list_p(rawt)) and
        al_equal(xa_list_len(rawt), 2) and
        symbolp(head(rawt)) and
        al_equal(xa_ref_low(head(rawt)), "?")):
        return xa_ref_unwrap_opt(nth(1, rawt), (depth + 1))
    else:
        return cons(rawt, depth)

# Re-applies `depth` nullable `(? ...)` type wrappers around `base` tail-recursively.
def xa_ref_rewrap_opt(base, depth):
    if (depth <= 0):
        return base
    else:
        return xa_ref_rewrap_opt([sym("?"), base], (depth - 1))

# Splits a non-nullable type annotation into `(base-type . predicate-for-target)`, handling a refined alias
# name, an inline refinement spec, and an inline spec stacked on a refined alias; nil when unrefined.
def xa_ref_type_pred_base(rawt, to, rtab, tnames, tpset, ctx):
    if (not (xa_rec_refine_target(rawt, xa_sb_get_val(" ?recalias", rtab)) is None)):
        return xa_rec_refine_pred(rawt, to, rtab, tnames, tpset, ctx, xa_sb_get_val(" ?recalias", rtab))
    elif (symbolp(rawt) and (not (rawt is None))):
        p = xa_ref_alias_pred(xa_ref_low(rawt), to, rtab)
        if (p is None):
            return None
        else:
            return cons(rawt, p)
    else:
        kind = xa_ref_spec_kind(rawt, tnames, tpset)
        _chk = xa_ref_chk_spec(kind, rawt, ctx)
        if (not al_equal(kind, 2)):
            return None
        else:
            base = head(rawt)
            inner = xa_ref_bind_pred(xa_ref_conj_list(tail(tail(rawt))), nth(1, rawt), to)
            outer = (xa_ref_alias_pred(xa_ref_low(base), to, rtab) if symbolp(base) else None)
            return cons(base, xa_ref_conj(outer, inner))

# Splits a type annotation into `(base-type . predicate-for-target)`, including nullable `(? T)` wrappers
# whose predicate is guarded by `(if (null to) t <pred>)`; nil when unrefined.
def xa_ref_type_pred(rawt, to, rtab, tnames, tpset, ctx):
    uw = xa_ref_unwrap_opt(rawt, 0)
    r = xa_ref_type_pred_base(head(uw), to, rtab, tnames, tpset, ctx)
    if (r is None):
        return None
    elif (tail(uw) > 0):
        return cons(xa_ref_rewrap_opt(head(r), tail(uw)), [sym("if"), [sym("null"), to], True, tail(r)])
    else:
        return r

# Rewrites one `(x T)` / `(x T pred)` binder spec so a refined type contributes its predicate to the inline
# refinement slot; every other shape is kept verbatim for the existing parameter validation.
def xa_ref_rw_binder(p, rtab, tnames, tpset, ctx):
    if ((pairp(p) is None) or
        (xa_proper_list_p(p) is None) or
        (symbolp(head(p)) is None) or
        (pairp(tail(p)) is None) or
        (xa_list_len(p) > 3)):
        return p
    else:
        nm = head(p)
        old = (nth(2, p) if pairp(tail(tail(p))) else None)
        r = xa_ref_type_pred(nth(1, p), nm, rtab, tnames, tpset, ctx)
        if (r is None):
            return p
        else:
            return [nm, head(r), xa_ref_conj(tail(r), old)]

# Rewrites every parameter or field spec of a list, keeping an improper tail or `&rest` marker verbatim.
def xa_ref_rw_binders(ps, rtab, tnames, tpset, ctx, acc):
    if (ps is None):
        return reverse(acc)
    elif (pairp(ps) is None):
        return xa_rev_prepend(acc, ps)
    else:
        return xa_ref_rw_binders(tail(ps), rtab, tnames, tpset, ctx, cons(xa_ref_rw_binder(head(ps), rtab, tnames, tpset, ctx), acc))

# Rewrites a `->` return annotation so a refined return type (including nullable `(? Port)`) becomes the
# `(T pred)` refinement the contract lowering already turns into an `ensures` over `result`.
def xa_ref_rw_ret(rawret, rtab, tnames, tpset, ctx):
    if (symbolp(rawret) and (not (rawret is None))):
        p = al_or(
            xa_ref_alias_pred(xa_ref_low(rawret), sym("result"), rtab),
            lambda: tail(xa_rec_refine_pred(
                rawret,
                sym("result"),
                rtab,
                tnames,
                tpset,
                ctx,
                xa_sb_get_val(" ?recalias", rtab)
            ))
        )
        if (p is None):
            return rawret
        else:
            return [rawret, p]
    elif (pairp(rawret) and al_truthy(xa_proper_list_p(rawret)) and al_equal(xa_list_len(rawret), 2)):
        r = xa_ref_type_pred(head(rawret), sym("result"), rtab, tnames, tpset, ctx)
        if (r is None):
            return xa_ref_rw_ret_spec(rawret, rtab, tnames, tpset, ctx)
        else:
            return [head(r), xa_ref_conj(tail(r), nth(1, rawret))]
    else:
        return xa_ref_rw_ret_spec(rawret, rtab, tnames, tpset, ctx)

# Return-position half of `xa-ref-type-pred`: rewrites an inline refinement spec in a `->` annotation.
def xa_ref_rw_ret_spec(rawret, rtab, tnames, tpset, ctx):
    r = xa_ref_type_pred(rawret, sym("result"), rtab, tnames, tpset, ctx)
    if (r is None):
        return rawret
    else:
        return [head(r), tail(r)]

# Rewrites each slot of a `-> (values T0 T1 ...)` return type into `(base-values . ensures-forms)`, binding
# slot `idx` to `result` / `__xa_cr<idx>` to match `xa-contract-result-names`.
def xa_ref_rw_values_slots(slots, idx, rtab, tnames, tpset, ctx, bacc, eacc):
    if (pairp(slots) is None):
        return cons(cons(sym("values"), reverse(bacc)), reverse(eacc))
    else:
        rsym = (sym("result") if al_equal(idx, 0) else string_to_symbol(("__xa_cr" + str(idx))))
        r = xa_ref_type_pred(head(slots), rsym, rtab, tnames, tpset, ctx)
        if (r is None):
            return xa_ref_rw_values_slots(tail(slots), (idx + 1), rtab, tnames, tpset, ctx, cons(head(slots), bacc), eacc)
        else:
            return xa_ref_rw_values_slots(tail(slots), (idx + 1), rtab, tnames, tpset, ctx, cons(head(r), bacc), cons([sym("ensures"), tail(r)], eacc))

# True when `rawret` is a multi-value `(values T0 ...)` return annotation.
def xa_ref_values_ret_p(rawret):
    return (
        (
            (
                al_bool((xa_list_len(rawret) >= 2)) and
                (symbolp(head(rawret)) and al_equal(xa_ref_low(head(rawret)), "values"))
            )
            if al_truthy(xa_proper_list_p(rawret))
            else None
        )
        if pairp(rawret)
        else None
    )

# Rewrites one `def` / `def-` / `defun` / `defun-local`: parameter refinements and the return refinement
# (including `(? Port)` and multi-value `(values Port ...)` slots), leaving capabilities and body intact.
def xa_ref_rw_def(f, rtab, tnames):
    hdr = nth(1, f)
    tps = (nth(2, xa_parse_fn_hdr(hdr, "Function error")) if pairp(hdr) else None)
    tpset = xa_str_list_to_avl(tps, None)
    ctx = (xa_ref_low(head(f)) + (" " + str(xa_def_hdr_name(hdr))))
    nps = xa_ref_rw_binders(nth(2, f), rtab, tnames, tpset, ctx, None)
    sig = xa_split_defun_sig(tail(tail(tail(f))))
    hasret = nth(0, sig)
    rawret = (nth(1, sig) if al_truthy(hasret) else None)
    isvals = (xa_ref_values_ret_p(rawret) if al_truthy(hasret) else None)
    vr = (
        xa_ref_rw_values_slots(tail(rawret), 0, rtab, tnames, tpset, ctx, None, None)
        if al_truthy(isvals)
        else None
    )
    nret = (head(vr) if al_truthy(isvals) else (xa_ref_rw_ret(rawret, rtab, tnames, tpset, ctx) if al_truthy(hasret) else None))
    body = (
        xa_append_fast(tail(vr), nth(4, sig))
        if (al_truthy(isvals) and (not (tail(vr) is None)))
        else nth(4, sig)
    )
    withcap = (cons(nth(3, sig), body) if al_truthy(nth(2, sig)) else body)
    nrest = (cons(sym("->"), cons(nret, withcap)) if al_truthy(hasret) else withcap)
    return cons(head(f), cons(hdr, cons(nps, nrest)))

# Rewrites a `struct` / `defstruct` declaration's field specs, giving every refined field the third-element
# predicate the generated constructor, updater and accessor read.
def xa_ref_rw_struct(f, rtab, tnames):
    hdr = nth(1, f)
    tpset = xa_ref_hdr_tpset(hdr)
    ctx = ("struct " + nth(0, xa_parse_type_hdr(hdr, "Struct error")))
    return cons(head(f), cons(hdr, xa_ref_rw_binders(tail(tail(f)), rtab, tnames, tpset, ctx, None)))

# Rewrites one ADT variant's field specs; a bare variant symbol and an improper variant tail pass through.
def xa_ref_rw_variant(v, rtab, tnames, tpset, ctx):
    if (pairp(v) is None):
        return v
    else:
        return cons(head(v), xa_ref_rw_binders(tail(v), rtab, tnames, tpset, ctx, None))

# Rewrites every variant of a `data` declaration.
def xa_ref_rw_vars(vs, rtab, tnames, tpset, ctx, acc):
    if (vs is None):
        return reverse(acc)
    elif (pairp(vs) is None):
        return xa_rev_prepend(acc, vs)
    else:
        return xa_ref_rw_vars(tail(vs), rtab, tnames, tpset, ctx, cons(xa_ref_rw_variant(head(vs), rtab, tnames, tpset, ctx), acc))

# Rewrites a `data` declaration's variant field specs so ADT constructors inherit their field invariants.
def xa_ref_rw_data(f, rtab, tnames):
    hdr = nth(1, f)
    tpset = xa_ref_hdr_tpset(hdr)
    ctx = ("data " + nth(0, xa_parse_type_hdr(hdr, "Data error")))
    return cons(head(f), cons(hdr, xa_ref_rw_vars(tail(tail(f)), rtab, tnames, tpset, ctx, None)))

# Replaces a refined `(type Name (Base b pred ...))` declaration with the plain `(type Name Base)` alias the
# existing expander validates and expands; the predicate lives on in the refinement table. A record-valued alias
# keeps its record with inline field refinements stripped (`xa-rec-strip-ref`); the record alias table holds them.
def xa_ref_rw_type_form(f, tnames):
    if ((xa_proper_list_p(f) is None) or (not al_equal(xa_list_len(f), 3))):
        return f
    else:
        hdr = nth(1, f)
        tgt = nth(2, f)
        tpset = xa_ref_hdr_tpset(hdr)
        kind = xa_ref_spec_kind(tgt, tnames, tpset)
        if al_equal(kind, 2):
            return [head(f), hdr, head(tgt)]
        elif al_truthy(xa_rec_type_p(tgt)):
            return [head(f), hdr, xa_rec_strip_ref(tgt, tnames, tpset)]
        else:
            return f

# Builds the always-on parameter check a refined `lambda` binder lowers to. A lambda already validates its
# declared parameter types at run time, so its refinement is checked the same way rather than being skipped.
def xa_ref_lam_guard(nm, pred):
    return [
        sym("if"),
        pred,
        None,
        [sym("__xa_b_error"), ("Type error: lambda parameter " + (str(nm) + " failed refinement check"))]
    ]

# Collects the guard statements of a refined lambda parameter list and the de-refined parameter list itself,
# returning `(params . guards)`.
def xa_ref_lam_params(ps, rtab, tnames, pacc, gacc):
    if (ps is None):
        return cons(reverse(pacc), reverse(gacc))
    elif (pairp(ps) is None):
        return cons(xa_rev_prepend(pacc, ps), reverse(gacc))
    else:
        p = head(ps)
        np = xa_ref_rw_binder(p, rtab, tnames, None, "lambda")
        if ((pairp(np) is None) or (pairp(tail(np)) is None) or (pairp(tail(tail(np))) is None)):
            return xa_ref_lam_params(tail(ps), rtab, tnames, cons(p, pacc), gacc)
        else:
            return xa_ref_lam_params(tail(ps), rtab, tnames, cons([head(np), nth(1, np)], pacc), cons(xa_ref_lam_guard(head(np), nth(2, np)), gacc))

# True for a plausible `lambda` parameter list: every entry is a bare symbol or a `(name T [pred])` spec. It
# keeps a `case` clause keyed on the bare symbol `lambda` from being rewritten as a lambda form.
def xa_ref_lam_plist_p(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        return None
    elif (symbolp(head(ps)) and (not (head(ps) is None))):
        return xa_ref_lam_plist_p(tail(ps))
    elif (pairp(head(ps)) and
        al_truthy(xa_proper_list_p(head(ps))) and
        symbolp(head(head(ps))) and
        (not (head(head(ps)) is None)) and
        pairp(tail(head(ps))) and
        (xa_list_len(head(ps)) <= 3)):
        return xa_ref_lam_plist_p(tail(ps))
    else:
        return None

# True when `x` is a `lambda` form whose parameter list may carry a refined binder. A null parameter list
# counts: `(lambda () -> Port 0)` carries no refined binder but still declares a refined RETURN, and
# rejecting the form here left that return unenforced.
def xa_ref_lam_form_p(x):
    return (
        (
            (
                (
                    (True if (nth(1, x) is None) else (xa_ref_lam_plist_p(nth(1, x)) if pairp(nth(1, x)) else None))
                    if pairp(tail(x))
                    else None
                )
                if al_equal(xa_ref_low(head(x)), "lambda")
                else None
            )
            if symbolp(head(x))
            else None
        )
        if pairp(x)
        else None
    )

# Wraps a refined `lambda` return in its always-on check, mirroring how a lambda already validates its
# declared return type at run time.
def xa_ref_lam_ret_guard(body, pred):
    return [
        sym("let"),
        [[sym("__xa_lrr"), xa_mac_mk_progn(body)]],
        [
            sym("if"),
            pred,
            sym("__xa_lrr"),
            [sym("__xa_b_error"), "Type error: lambda return failed refinement check"]
        ]
    ]

# Base type and predicate of a `lambda` return annotation. Besides the inline spec `xa-ref-type-pred`
# reads, it accepts the two-element `(Alias pred)` form a `def` return already accepts, so
# `-> (Port (>= result 80))` enforces the alias range and the inline bound together instead of dropping
# both. The inline predicate names its value `result`, exactly as on a `def`.
def xa_ref_lam_ret_pred(rawret, rtab, tnames):
    r = xa_ref_type_pred(rawret, sym("__xa_lrr"), rtab, tnames, None, "lambda")
    if (not (r is None)):
        return r
    elif ((
        (
            (
                al_equal(xa_list_len(rawret), 2) and
                (symbolp(head(rawret)) and al_bool((not (head(rawret) is None))))
            )
            if al_truthy(xa_proper_list_p(rawret))
            else None
        )
        if pairp(rawret)
        else None
    ) is None):
        return None
    else:
        p = xa_ref_alias_pred(xa_ref_low(head(rawret)), sym("__xa_lrr"), rtab)
        if (p is None):
            return None
        else:
            return cons(head(rawret), xa_ref_conj(p, xa_ref_bind_pred(nth(1, rawret), sym("result"), sym("__xa_lrr"))))

# Rewrites one `lambda`: strips refinements off its parameters and its return type and attaches their run-time
# checks, leaving the capability annotation in place.
def xa_ref_rw_lam(x, rtab, tnames):
    r = xa_ref_lam_params(nth(1, x), rtab, tnames, None, None)
    gs = tail(r)
    sig = xa_split_defun_sig(tail(tail(x)))
    rr = (xa_ref_lam_ret_pred(nth(1, sig), rtab, tnames) if al_truthy(nth(0, sig)) else None)
    if ((gs is None) and (rr is None)):
        return x
    else:
        body0 = (nth(4, sig) if (rr is None) else [xa_ref_lam_ret_guard(nth(4, sig), tail(rr))])
        body = xa_append_fast(gs, body0)
        withcap = (cons(nth(3, sig), body) if al_truthy(nth(2, sig)) else body)
        rett = (nth(1, sig) if (rr is None) else head(rr))
        tail_2 = (cons(sym("->"), cons(rett, withcap)) if al_truthy(nth(0, sig)) else withcap)
        return cons(head(x), cons(head(r), tail_2))

# Builds one contract-assertion marker for a refined `let`/`let*`/`bind` binder, lowered to an `if`/`__xa_contract_fail`
# check under `--check-contracts` and erased to `nil` otherwise.
def xa_ref_mk_assert(pred, who, nm):
    return [
        sym("__xa_contract_assert"),
        pred,
        ("Contract violation: " + (who + (" binder " + (str(nm) + " failed refinement check"))))
    ]

# Rewrites one parallel `let`/`par-let` binding list, checking each refined binding inside its own initializer
# expression `(let (((nm Base) init)) (__xa_contract_assert ...) nm)` so parallel sibling bindings cannot
# capture top-level function calls in the refinement predicate. Returns `(rewritten-bnds . changed-p)`.
def xa_ref_rw_let_bnds(bnds, who, rtab, tnames, bacc, chg):
    if (pairp(bnds) is None):
        return cons(reverse(bacc), chg)
    else:
        b = head(bnds)
        if (pairp(b) and
            al_truthy(xa_proper_list_p(b)) and
            al_equal(xa_list_len(b), 2) and
            pairp(head(b)) and
            al_truthy(xa_proper_list_p(head(b))) and
            al_equal(xa_list_len(head(b)), 2) and
            symbolp(head(head(b))) and
            (not (head(head(b)) is None))):
            nm = head(head(b))
            r = xa_ref_type_pred(nth(1, head(b)), nm, rtab, tnames, None, who)
            if (r is None):
                return xa_ref_rw_let_bnds(tail(bnds), who, rtab, tnames, cons(b, bacc), chg)
            else:
                wrapped = [sym("let"), [[[nm, head(r)], nth(1, b)]], xa_ref_mk_assert(tail(r), who, nm), nm]
                return xa_ref_rw_let_bnds(tail(bnds), who, rtab, tnames, cons([[nm, head(r)], wrapped], bacc), True)
        else:
            return xa_ref_rw_let_bnds(tail(bnds), who, rtab, tnames, cons(b, bacc), chg)

# Wraps sequential `let*` bindings from right to left so each refined binder's assertion runs immediately after
# its own binding, before any subsequent initializer can read it.
def xa_ref_fold_letstar(rbnds, body, rtab, tnames):
    if (rbnds is None):
        return body
    else:
        b = head(rbnds)
        g = (
            (
                lambda nm:
                    (
                        lambda r:
                            (
                                None
                                if (r is None)
                                else cons([[nm, head(r)], nth(1, b)], xa_ref_mk_assert(tail(r), "let*", nm))
                            )
                    )(xa_ref_type_pred(nth(1, head(b)), nm, rtab, tnames, None, "let*"))
            )(head(head(b)))
            if (pairp(b) and
                al_truthy(xa_proper_list_p(b)) and
                al_equal(xa_list_len(b), 2) and
                pairp(head(b)) and
                al_truthy(xa_proper_list_p(head(b))) and
                al_equal(xa_list_len(head(b)), 2) and
                symbolp(head(head(b))) and
                (not (head(head(b)) is None)))
            else None
        )
        nb = (b if (g is None) else head(g))
        nbody = (
            [cons(sym("let"), cons([nb], body))]
            if (g is None)
            else [cons(sym("let"), cons([nb], cons(tail(g), body)))]
        )
        return xa_ref_fold_letstar(tail(rbnds), nbody, rtab, tnames)

# Rewrites a `let`, `let*`, or `par-let` form whose typed binders carry refinements, leaving unrefined forms verbatim.
def xa_ref_rw_let_form(node, hn, rtab, tnames):
    if ((xa_proper_list_p(node) is None) or
        (xa_list_len(node) < 3) or
        (pairp(nth(1, node)) is None) or
        (xa_proper_list_p(nth(1, node)) is None)):
        return node
    else:
        r = xa_ref_rw_let_bnds(nth(1, node), hn, rtab, tnames, None, None)
        if (tail(r) is None):
            return node
        elif al_equal(hn, "let*"):
            return head(xa_ref_fold_letstar(reverse(nth(1, node)), tail(tail(node)), rtab, tnames))
        else:
            return cons(head(node), cons(head(r), tail(tail(node))))

# Rewrites a `bind`/`mv-let` binder list, returning `(rewritten-vars . guards)`.
def xa_ref_rw_bind_vars(vars, who, rtab, tnames, vacc, gacc):
    if (pairp(vars) is None):
        return cons(reverse(vacc), reverse(gacc))
    else:
        v = head(vars)
        if (pairp(v) and
            al_truthy(xa_proper_list_p(v)) and
            al_equal(xa_list_len(v), 2) and
            symbolp(head(v)) and
            (not (head(v) is None))):
            nm = head(v)
            r = xa_ref_type_pred(nth(1, v), nm, rtab, tnames, None, who)
            if (r is None):
                return xa_ref_rw_bind_vars(tail(vars), who, rtab, tnames, cons(v, vacc), gacc)
            else:
                return xa_ref_rw_bind_vars(tail(vars), who, rtab, tnames, cons([nm, head(r)], vacc), cons(xa_ref_mk_assert(tail(r), who, nm), gacc))
        else:
            return xa_ref_rw_bind_vars(tail(vars), who, rtab, tnames, cons(v, vacc), gacc)

# Rewrites a `bind` or `mv-let` form whose typed binders carry refinements, leaving unrefined forms verbatim.
def xa_ref_rw_bind_form(node, hn, rtab, tnames):
    if ((xa_proper_list_p(node) is None) or
        (xa_list_len(node) < 4) or
        (pairp(nth(1, node)) is None) or
        (xa_proper_list_p(nth(1, node)) is None)):
        return node
    else:
        r = xa_ref_rw_bind_vars(nth(1, node), hn, rtab, tnames, None, None)
        if (tail(r) is None):
            return node
        else:
            return cons(head(node), cons(head(r), cons(nth(2, node), xa_append_fast(tail(r), tail(tail(tail(node)))))))

# Rewrites a rebuilt node when it is a `lambda` or a refined `let`/`let*`/`par-let`/`bind`/`mv-let`, after its
# own children are done, so guards this pass synthesizes are never walked again.
def xa_ref_lam_fix(node, rtab, tnames):
    if al_truthy(xa_ref_lam_form_p(node)):
        return xa_ref_rw_lam(node, rtab, tnames)
    elif (pairp(node) and symbolp(head(node))):
        hn = xa_ref_low(head(node))
        if al_truthy(xa_str_in(hn, "let", "let*", "par-let")):
            return xa_ref_rw_let_form(node, hn, rtab, tnames)
        elif al_truthy(xa_str_in(hn, "bind", "mv-let")):
            return xa_ref_rw_bind_form(node, hn, rtab, tnames)
        else:
            return node
    else:
        return node

# Explicit-stack post-order walk rewriting every `lambda` and refined `let`/`bind` reachable in an expression
# tree, skipping quoted and quasiquoted data/templates.
def xa_ref_lam_eval(x, rtab, tnames, kstk):
    if (pairp(x) is None):
        return xa_ref_lam_cont(x, rtab, tnames, kstk)
    elif (symbolp(head(x)) and al_truthy(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote"))):
        return xa_ref_lam_cont(x, rtab, tnames, kstk)
    else:
        return xa_ref_lam_eval(head(x), rtab, tnames, cons([0, tail(x)], kstk))

# Continuation machine of `xa-ref-lam-eval` rebuilding each visited cons cell and rewriting completed lambdas.
def xa_ref_lam_cont(val, rtab, tnames, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        if al_equal(head(fr), 0):
            return xa_ref_lam_eval(nth(1, fr), rtab, tnames, cons([1, val], rem))
        else:
            return xa_ref_lam_cont(xa_ref_lam_fix(cons(nth(1, fr), val), rtab, tnames), rtab, tnames, rem)

# Rewrites refined `lambda` binders across every top-level form of the unit.
def xa_ref_rw_lams(forms, rtab, tnames, acc):
    if (forms is None):
        return reverse(acc)
    else:
        return xa_ref_rw_lams(tail(forms), rtab, tnames, cons(xa_ref_lam_eval(head(forms), rtab, tnames, None), acc))

# True for the definition heads whose signature carries refinable parameters and return types.
def xa_ref_def_head_p(hn):
    return xa_str_in(hn, "def", "def-", "defun", "defun-local")

# True when any binder spec of `ps` nests an inline refinement spec, the shallow signal that makes a unit
# without refined aliases still need the pass.
def xa_ref_binders_refined_p(ps):
    if (pairp(ps) is None):
        return None
    elif (pairp(head(ps)) and
        pairp(tail(head(ps))) and
        pairp(nth(1, head(ps))) and
        al_truthy(xa_proper_list_p(nth(1, head(ps)))) and
        ((xa_list_len(nth(1, head(ps))) >= 3) or al_truthy(xa_rec_ref_scan_p(nth(1, head(ps)))))):
        return True
    else:
        return xa_ref_binders_refined_p(tail(ps))

# True when any variant of a `data` form nests an inline refined field spec.
def xa_ref_vars_refined_p(vs):
    if (pairp(vs) is None):
        return None
    elif (pairp(head(vs)) and al_truthy(xa_ref_binders_refined_p(tail(head(vs))))):
        return True
    else:
        return xa_ref_vars_refined_p(tail(vs))

# True when a definition's `->` return annotation nests an inline refinement spec (also on a record field).
def xa_ref_ret_refined_p(rest):
    sig = xa_split_defun_sig(rest)
    return (
        (
            (
                (True if (xa_list_len(nth(1, sig)) >= 3) else xa_rec_ref_scan_p(nth(1, sig)))
                if al_truthy(xa_proper_list_p(nth(1, sig)))
                else None
            )
            if pairp(nth(1, sig))
            else None
        )
        if al_truthy(nth(0, sig))
        else None
    )

# Shallow scan of the unit's top-level declarations for refinement syntax: a refined alias, struct, ADT, or
# a refined parameter or return on a definition.
def xa_ref_needs_top_p(forms):
    if (forms is None):
        return None
    else:
        f = head(forms)
        if ((pairp(f) is None) or (symbolp(head(f)) is None) or (pairp(tail(f)) is None)):
            return xa_ref_needs_top_p(tail(forms))
        else:
            hn = xa_ref_low(head(f))
            if (al_equal(hn, "type") and
                al_truthy(xa_proper_list_p(f)) and
                al_equal(xa_list_len(f), 3) and
                pairp(nth(2, f)) and
                al_truthy(xa_proper_list_p(nth(2, f))) and
                ((xa_list_len(nth(2, f)) >= 3) or al_truthy(xa_rec_ref_scan_p(nth(2, f))))):
                return True
            elif (al_truthy(xa_str_in(hn, "struct", "defstruct")) and
                al_truthy(xa_ref_binders_refined_p(tail(tail(f))))):
                return True
            elif (al_equal(hn, "data") and al_truthy(xa_ref_vars_refined_p(tail(tail(f))))):
                return True
            elif (al_truthy(xa_ref_def_head_p(hn)) and
                pairp(tail(tail(f))) and
                (al_truthy(xa_ref_binders_refined_p(nth(2, f))) or
                    al_truthy(xa_ref_ret_refined_p(tail(tail(tail(f))))))):
                return True
            else:
                return xa_ref_needs_top_p(tail(forms))

# True when some `lambda` ANYWHERE in the unit carries an inline refinement, on a parameter or on its `->`
# return. A unit whose top level declares no refined alias, struct, ADT or definition can still write one
# inside a `lambda`, and only this deeper worklist scan sees it; without it the lambda pass never ran and
# the refinement was silently dropped. Quoted data is skipped: it is not code.
def xa_ref_lam_refined_p(stk):
    if (stk is None):
        return None
    elif (pairp(head(stk)) is None):
        return xa_ref_lam_refined_p(tail(stk))
    else:
        x = head(stk)
        rem = tail(stk)
        hs = xa_ref_low2(head(x))
        if al_truthy(xa_str_in(hs, "quote", "quasiquote")):
            return xa_ref_lam_refined_p(rem)
        elif (al_equal(hs, "lambda") and
            pairp(tail(x)) and
            (al_truthy(xa_ref_binders_refined_p(nth(1, x))) or
                (pairp(tail(tail(x))) and al_truthy(xa_ref_ret_refined_p(tail(tail(x))))))):
            return True
        else:
            return xa_ref_lam_refined_p(cons(head(x), cons(tail(x), rem)))

# Decides whether a unit uses any refinement syntax at all, so an ordinary program pays one top-level pass
# and, only when that finds nothing, one read-only tree scan for inline `lambda` refinements.
def xa_ref_needs_p(forms):
    if (xa_ref_needs_top_p(forms) is None):
        return xa_ref_lam_refined_p(forms)
    else:
        return True

# Rewrites all top-level declarations of the unit under the resolved refinement table.
def xa_ref_rw_top(forms, rtab, tnames, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if ((pairp(f) is None) or (symbolp(head(f)) is None) or (pairp(tail(f)) is None)):
            return xa_ref_rw_top(tail(forms), rtab, tnames, cons(f, acc))
        else:
            hn = xa_ref_low(head(f))
            if al_equal(hn, "type"):
                return xa_ref_rw_top(tail(forms), rtab, tnames, cons(xa_ref_rw_type_form(f, tnames), acc))
            elif al_truthy(xa_str_in(hn, "struct", "defstruct")):
                return xa_ref_rw_top(tail(forms), rtab, tnames, cons(xa_ref_rw_struct(f, rtab, tnames), acc))
            elif al_equal(hn, "data"):
                return xa_ref_rw_top(tail(forms), rtab, tnames, cons(xa_ref_rw_data(f, rtab, tnames), acc))
            elif (al_truthy(xa_ref_def_head_p(hn)) and pairp(tail(tail(f)))):
                return xa_ref_rw_top(tail(forms), rtab, tnames, cons(xa_ref_rw_def(f, rtab, tnames), acc))
            elif al_truthy(xa_str_in(hn, "impl", "trait")):
                return xa_ref_rw_top(tail(forms), rtab, tnames, cons(xa_ref_rw_members(f, rtab, tnames, None), acc))
            else:
                return xa_ref_rw_top(tail(forms), rtab, tnames, cons(f, acc))

# Scans a worklist for a symbol naming a refined alias, skipping quoted data and the level's own binder,
# whose name may legitimately coincide with a declared alias (`(type P (i64 p (>= p 1)))` folds both to `p`).
def xa_ref_names_alias_loop(stk, rtab, skip):
    if (stk is None):
        return None
    elif pairp(head(stk)):
        x = head(stk)
        if (symbolp(head(x)) and al_equal(xa_ref_low(head(x)), "quote")):
            return xa_ref_names_alias_loop(tail(stk), rtab, skip)
        else:
            return xa_ref_names_alias_loop(cons(head(x), cons(tail(x), tail(stk))), rtab, skip)
    elif (symbolp(head(stk)) and
        (not (head(stk) is None)) and
        (al_equal(xa_ref_low(head(stk)), skip) is None) and
        (not (xa_sb_has_p(xa_ref_low(head(stk)), rtab) is None))):
        return xa_ref_low(head(stk))
    else:
        return xa_ref_names_alias_loop(tail(stk), rtab, skip)

# Scans one resolved alias level by level, so each level's predicates are checked with that level's own
# binder exempted; returns the offending alias name or nil.
def xa_ref_self_hit_lvs(lvs, rtab):
    if (lvs is None):
        return None
    else:
        hit = xa_ref_names_alias_loop(tail(head(lvs)), rtab, xa_ref_low(head(head(lvs))))
        if (hit is None):
            return xa_ref_self_hit_lvs(tail(lvs), rtab)
        else:
            return hit

# Rejects a refinement predicate that names a refined alias. Such a predicate is only meaningful as an
# annotation inside the predicate itself (a `lambda` binder, say), and expanding it would re-enter the very
# alias being expanded, so it fails closed instead of growing without bound.
def xa_ref_chk_no_self(names, rtab):
    if (names is None):
        return True
    else:
        nm = head(names)
        lvs = xa_sb_get_val(nm, rtab)
        hit = xa_ref_self_hit_lvs(lvs, rtab)
        if (hit is None):
            return xa_ref_chk_no_self(tail(names), rtab)
        else:
            raise RuntimeError(("Type error: refinement predicate of " + (nm + (" may not name the refined type alias " + hit))))

# Rewrites one `trait` or `impl` member definition. Parameter refinements are desugared exactly as on a
# top-level definition. A refined RETURN becomes a leading `ensures` instead of the `(T pred)` return slot:
# the slot changes the member's declared return type, which both the trait/impl signature comparison and
# the type-alias expander read verbatim (`-> Port` would turn into the type application `(Port pred)`),
# while an `ensures` leaves the declared type byte-identical and reaches the same contract lowering. So
# `(impl (HasPort Svc) (def get-port ((x Svc)) -> Port ...))` enforces `Port` under `--check-contracts`
# exactly as the same definition does at top level.
def xa_ref_rw_member_def(f, rtab, tnames):
    hdr = nth(1, f)
    tps = (nth(2, xa_parse_fn_hdr(hdr, "Function error")) if pairp(hdr) else None)
    tpset = xa_str_list_to_avl(tps, None)
    ctx = (xa_ref_low(head(f)) + (" " + str(xa_def_hdr_name(hdr))))
    nps = xa_ref_rw_binders(nth(2, f), rtab, tnames, tpset, ctx, None)
    sig = xa_split_defun_sig(tail(tail(tail(f))))
    hasret = nth(0, sig)
    rawret = (nth(1, sig) if al_truthy(hasret) else None)
    isvals = (xa_ref_values_ret_p(rawret) if al_truthy(hasret) else None)
    vr = (
        xa_ref_rw_values_slots(tail(rawret), 0, rtab, tnames, tpset, ctx, None, None)
        if al_truthy(isvals)
        else None
    )
    nr = (
        xa_ref_rw_ret(rawret, rtab, tnames, tpset, ctx)
        if (al_truthy(hasret) and (isvals is None))
        else None
    )
    refined = (
        (
            (
                (
                    (al_equal(xa_list_len(nr), 2) if al_truthy(xa_proper_list_p(nr)) else None)
                    if pairp(nr)
                    else None
                )
                if (al_equal(nr, rawret) is None)
                else None
            )
            if (isvals is None)
            else None
        )
        if al_truthy(hasret)
        else None
    )
    body = (xa_append_fast(tail(vr), nth(4, sig)) if (al_truthy(isvals) and (not (tail(vr) is None))) else (cons([sym("ensures"), nth(1, nr)], nth(4, sig)) if al_truthy(refined) else nth(4, sig)))
    withcap = (cons(nth(3, sig), body) if al_truthy(nth(2, sig)) else body)
    nret = (head(vr) if al_truthy(isvals) else (head(nr) if al_truthy(refined) else rawret))
    nrest = (cons(sym("->"), cons(nret, withcap)) if al_truthy(hasret) else withcap)
    return cons(head(f), cons(hdr, cons(nps, nrest)))

# Rewrites the member definitions of a `trait` or `impl` body, so an `impl` method and a trait default method
# carry the same synthesized contracts a top-level definition does, parameters and return alike.
def xa_ref_rw_members(f, rtab, tnames, acc):
    if (f is None):
        return reverse(acc)
    else:
        m = head(f)
        return xa_ref_rw_members(tail(f), rtab, tnames, cons(
            (
                xa_ref_rw_member_def(m, rtab, tnames)
                if (pairp(m) and
                    symbolp(head(m)) and
                    al_truthy(xa_ref_def_head_p(xa_ref_low(head(m)))) and
                    pairp(tail(m)) and
                    pairp(tail(tail(m))))
                else m
            ),
            acc
        ))

# Lowercased names of the unit's own REFINED `(type Name (Base b pred ...))` aliases, read from the RAW
# forms. The desugaring rewrites each into a plain `(type Name Base)`, so the interface writer has no other
# way to tell a published refined alias apart from a plain one.
def xa_ref_refined_names(forms):
    return xa_ref_refined_names_loop(forms, xa_ref_collect_tnames(forms, None), None)

# Worker of `xa-ref-refined-names` with the unit's declared type names resolved once.
def xa_ref_refined_names_loop(forms, tnames, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(xa_ref_low(head(f)), "type") and
            al_truthy(xa_proper_list_p(f)) and
            al_equal(xa_list_len(f), 3) and
            al_equal(xa_ref_spec_kind(nth(2, f), tnames, xa_ref_hdr_tpset(nth(1, f))), 2)):
            return xa_ref_refined_names_loop(tail(forms), tnames, cons(string_downcase(nth(0, xa_parse_type_hdr(nth(1, f), "Type error"))), acc))
        else:
            return xa_ref_refined_names_loop(tail(forms), tnames, acc)

# Desugars every refinement type alias, refined parameter, return and struct/ADT field of a unit into the
# inline refinement slots the rest of the pipeline already lowers, before type-alias expansion and therefore
# before contract lowering. Idempotent: a desugared unit declares no refined alias and is returned unchanged.
def xa_ref_desugar(forms):
    if (xa_ref_needs_p(forms) is None):
        return forms
    else:
        tnames = xa_ref_collect_tnames(forms, None)
        col = xa_ref_collect_refs(forms, tnames, None, None, None)
        rtab0 = xa_ref_resolve_all(nth(2, col), nth(0, col), nth(1, col), None)
        ratab = xa_rec_collect_aliases(forms, None)
        rtab = (rtab0 if (ratab is None) else xa_avl_put(" ?recalias", ratab, rtab0))
        _self = xa_ref_chk_no_self(nth(2, col), rtab)
        top = xa_ref_rw_top(forms, rtab, tnames, None)
        return xa_ref_rw_lams(top, rtab, tnames, None)

# Refinement predicate carried by a field spec `(f T pred)`, or nil for a plain field.
def xa_ref_field_pred(sp):
    if (pairp(sp) and pairp(tail(sp)) and pairp(tail(tail(sp)))):
        return nth(2, sp)
    else:
        return None

# True for the field-spec tail shapes `xa-mac-validate-fields` accepts: nothing, or exactly one refinement
# predicate.
def xa_ref_field_tail_ok_p(tl):
    return (al_bool((tl is None)) or (pairp(tl) and (al_bool((tail(tl) is None)) and pairp(head(tl)))))

# Constructor parameter of one field spec, carrying the field invariant as an inline refinement so the
# generated `make-<T>` gets a `requires` for every refined field.
def xa_ref_mk_param(sp):
    if ((pairp(sp) and pairp(tail(sp))) is None):
        return xa_mac_field_name(sp)
    elif (xa_ref_field_pred(sp) is None):
        return [head(sp), nth(1, sp)]
    else:
        return [head(sp), nth(1, sp), xa_ref_field_pred(sp)]

# Accessor return annotation of one field spec: a refined field returns `(T pred)`, which the contract lowering
# turns into an `ensures` over `result`.
def xa_ref_acc_ret(sp):
    p = xa_ref_field_pred(sp)
    if (p is None):
        return nth(1, sp)
    else:
        return [nth(1, sp), xa_ref_bind_pred(p, head(sp), sym("result"))]

# Updater value parameter of one field spec: a refined field gives `<T>-with-<field>` a `requires` on the new
# value under the updater's own binder name.
def xa_ref_upd_param(sp, vsym):
    p = xa_ref_field_pred(sp)
    if (p is None):
        return [vsym, nth(1, sp)]
    else:
        return [vsym, nth(1, sp), xa_ref_bind_pred(p, head(sp), vsym)]

# Declared type name inside a `"struct:<name>"` tag, the spelling the encapsulation diagnostic names.
def xa_ref_type_nm(v):
    if (stringp(v) and (al_len(v) >= 7) and al_truthy(string_eq_at(v, 0, "struct:"))):
        return al_sub(v, 7, al_len(v))
    else:
        return v

# Rejects `vec-set` / `put` into a declared struct or ADT value, sealing the forgery hole that let a write
# build a value of a declared type that its constructor would never produce. No caller is exempt: the
# generated updater rebuilds the value through its constructor op instead of storing into it.
def xa_ref_vecset_seal(hn, name):
    raise RuntimeError(("Type error: " + (hn + (" cannot mutate or forge struct/ADT value of type " + (name + ("; use constructor or " + (name + "-with-<field>")))))))

# Declared struct or ADT name of one closed-union member, or nil when the member names no declared type.
def xa_ref_union_mem_nm(m, st0):
    nm = (al_sub(m, 7, al_len(m)) if (stringp(m) and al_truthy(xa_ref_prefix_p(m, "struct:"))) else (nth(1, m) if (pairp(m) and al_equal(head(m), "g") and stringp(nth(1, m))) else None))
    if ((nm is None) or (xa_sb_get_val((" ?typmeta:" + nm), st0) is None)):
        return None
    else:
        return nm

# Node budget of the write-seal type walk, so a pathological type code can never make the seal loop.
def xa_ref_seal_lim():
    return 4096

# Direct children of a union-shaped type code: the member list of a closed union `("or" (m ...))`, both
# sides of the two-sided join `("u" t1 t2)` that `pfold` and friends build, and the inner type of a
# nullable `("?" t)`. Nil for every other type code, which the struct and ADT paths own.
def xa_ref_union_parts(t0):
    if (pairp(t0) is None):
        return None
    elif (al_equal(head(t0), "or") and pairp(tail(t0)) and pairp(nth(1, t0))):
        return nth(1, t0)
    elif (al_equal(head(t0), "u") and pairp(tail(t0))):
        return tail(t0)
    elif (al_equal(head(t0), "?") and pairp(tail(t0))):
        return tail(t0)
    else:
        return None

# Seals the first declared struct or ADT reachable through the union wrappers of a written type, opening
# `("or" ...)`, `("u" t1 t2)` and `("?" ...)` as it goes. A worklist rather than recursion, so a union
# nested inside a union (a `pfold` accumulator joined with an optional, say) is opened to the same depth.
def xa_ref_vecset_seal_stk(stk, hn, st0, n):
    if (stk is None):
        return True
    elif (n > xa_ref_seal_lim()):
        return True
    else:
        m = head(stk)
        nm = xa_ref_union_mem_nm(m, st0)
        if (nm is None):
            return xa_ref_vecset_seal_stk(xa_append_fast(xa_ref_union_parts(m), tail(stk)), hn, st0, (n + 1))
        else:
            return xa_ref_vecset_seal(hn, nm)

# Union entry point of the write seal; a non-union type is left to the struct and ADT paths.
def xa_ref_vecset_or_seal(hn, t0, st0):
    return xa_ref_vecset_seal_stk(xa_ref_union_parts(t0), hn, st0, 0)

# Resolves one `!e` token of an alias body against the substitution map, returning the effect argument the
# instantiation bound to it, or the token unchanged when the alias does not parameterize it.
def xa_ta_sub_eff_tok(x, submap):
    if (symbolp(x) is None):
        return x
    else:
        hit = xa_avl_get(string_downcase(str(x)), submap)
        if (hit is None):
            return x
        else:
            return tail(hit)

# Substitutes effect arguments into every item of an `(!c1 !e ...)` effect list, splicing a list-valued
# argument in place and dropping `!pure` (the empty effect), which may not appear inside an effect list.
def xa_ta_sub_eff_list(xs, submap, acc):
    if (pairp(xs) is None):
        return reverse(acc)
    else:
        v = xa_ta_sub_eff_tok(head(xs), submap)
        if (v is None):
            return xa_ta_sub_eff_list(tail(xs), submap, acc)
        elif (symbolp(v) and al_equal(string_downcase(str(v)), "!pure")):
            return xa_ta_sub_eff_list(tail(xs), submap, acc)
        elif (pairp(v) and al_truthy(xa_proper_list_p(v))):
            return xa_ta_sub_eff_list(tail(xs), submap, xa_rev_prepend(v, acc))
        else:
            return xa_ta_sub_eff_list(tail(xs), submap, cons(v, acc))

# Substitutes the instantiated effect arguments into the `eff` slot of a `(fn (A ...) R eff)` inside a type
# alias body, so `(type (Handler !e) (fn (i64) i64 !e))` expands to `(fn (i64) i64 !pure)` at `(Handler !pure)`
# and to `(fn (i64) i64 !io)` at `(Handler !io)`. Without it the alias leaves an out-of-scope `!e` behind,
# which both rejects legitimate parameters and silently casts an effectful callback to a pure one.
def xa_ta_sub_eff(eff, submap):
    if (submap is None):
        return eff
    else:
        r = (xa_ta_sub_eff_tok(eff, submap) if symbolp(eff) else ((lambda l: (sym("!pure") if (l is None) else l))(xa_ta_sub_eff_list(eff, submap, None)) if (pairp(eff) and al_truthy(xa_proper_list_p(eff))) else eff))
        if al_truthy(xa_fn_eff_syntax_p(r)):
            return r
        else:
            raise RuntimeError("Type error: a type alias effect parameter needs an effect argument")

# Fast pre-scan checking whether an expression tree contains any `__xa_contract_assert` marker.
def xa_ref_has_assert_p(stk):
    if (stk is None):
        return None
    elif (pairp(head(stk)) is None):
        return xa_ref_has_assert_p(tail(stk))
    else:
        x = head(stk)
        rem = tail(stk)
        if (symbolp(head(x)) and al_truthy(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote"))):
            return xa_ref_has_assert_p(rem)
        elif (symbolp(head(x)) and al_equal(str(head(x)), "__xa_contract_assert")):
            return True
        else:
            return xa_ref_has_assert_p(cons(head(x), cons(tail(x), rem)))

# Explicit-stack post-order walk lowering every `(__xa_contract_assert pred msg)` marker to an active
# `(if pred nil (__xa_contract_fail msg))` check when `check-p` is non-nil, or erasing it to `nil` otherwise.
def xa_ref_lower_assert_ev(x, check_p, kstk):
    if (pairp(x) is None):
        return xa_ref_lower_assert_cont(x, check_p, kstk)
    elif (symbolp(head(x)) and al_truthy(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote"))):
        return xa_ref_lower_assert_cont(x, check_p, kstk)
    else:
        return xa_ref_lower_assert_ev(head(x), check_p, cons([0, tail(x)], kstk))

# Continuation machine of `xa-ref-lower-assert-ev`, rewriting completed `__xa_contract_assert` nodes.
def xa_ref_lower_assert_cont(val, check_p, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        if al_equal(head(fr), 0):
            return xa_ref_lower_assert_ev(nth(1, fr), check_p, cons([1, val], rem))
        else:
            node = cons(nth(1, fr), val)
            out = (
                (
                    [sym("if"), nth(1, node), None, [sym("__xa_contract_fail"), nth(2, node)]]
                    if al_truthy(check_p)
                    else None
                )
                if (symbolp(head(node)) and
                    al_equal(str(head(node)), "__xa_contract_assert") and
                    pairp(tail(node)) and
                    pairp(tail(tail(node))))
                else node
            )
            return xa_ref_lower_assert_cont(out, check_p, rem)

# Entry point lowering `__xa_contract_assert` markers inside `x` only when the fast pre-scan finds one.
def xa_ref_lower_asserts(x, check_p):
    if al_truthy(xa_ref_has_assert_p([x])):
        return xa_ref_lower_assert_ev(x, check_p, None)
    else:
        return x

# Parses a decimal non-negative integer string `s` starting at `idx`, returning the integer value.
def xa_parse_uint_str(s, idx, acc):
    if (idx >= al_len(s)):
        return acc
    else:
        c = (char_code(al_sub(s, idx, (idx + 1))) - 48)
        if ((c >= 0) and (c <= 9)):
            return xa_parse_uint_str(s, (idx + 1), ((acc * 10) + c))
        else:
            return acc

