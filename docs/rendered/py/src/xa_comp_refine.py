# [Alien pure view (python) | 196 fns, 0 structs | 0 effectful]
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
# `(map k (vec k))` and `(fn (a) bool)` stay type applications; Wave-T18 borrow heads (`&vec`, `&strbuf` ...) too.
def xa_ref_param_head_p(s):
    return al_or(
        xa_bor_head_p(s),
        lambda: xa_str_in(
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
    return xa_str_in(s, "let", "let*", "par-let", "lambda")

# Heads whose sub-expression the free-variable scan skips: `quote` and `quasiquote`, whose datum is data, not
# an expression.
def xa_ref_fv_opaque_head_p(s):
    return xa_str_in(s, "quote", "quasiquote")

# Binding forms the free-variable scan cannot read (`bind`, `mv-let`, `match`, `recv-match`, `for`): a predicate
# using one fails closed, since skipping it would let a free name inside capture a use-site binding.
def xa_ref_fv_unmodelled_head_p(s):
    return xa_str_in(s, "bind", "mv-let", "match", "recv-match", "for")

# Pushes the scrutinee and every clause body of a `case` (its keys are data) onto the scan worklist.
def xa_ref_fv_push_case(e, sc, stk):
    return xa_ref_fv_push_case_cls(tail(tail(e)), sc, (cons(cons(nth(1, e), sc), stk) if pairp(tail(e)) else stk))

# Clause-body worker of `xa-ref-fv-push-case`.
def xa_ref_fv_push_case_cls(cls, sc, stk):
    if (pairp(cls) is None):
        return stk
    else:
        return xa_ref_fv_push_case_cls(tail(cls), sc, (xa_ref_fv_push_body(tail(head(cls)), sc, stk) if pairp(head(cls)) else stk))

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
        elif al_truthy(xa_ref_fv_unmodelled_head_p(xa_ref_low(head(e)))):
            raise RuntimeError(("Type error: refinement predicate in " + (ctx + (" uses " + (xa_ref_low(head(e)) + ", whose binders the capture check does not model")))))
        elif al_equal(xa_ref_low(head(e)), "case"):
            return xa_ref_fv_scan(xa_ref_fv_push_case(e, sc, rem), bsym, ctx, (n + 1))
        elif al_truthy(xa_ref_fv_binder_head_p(xa_ref_low(head(e)))):
            hs = xa_ref_low(head(e))
            bs = nth(1, e)
            nsc = xa_ref_fv_add_names(bs, sc)
            if al_equal(hs, "lambda"):
                return xa_ref_fv_scan(xa_ref_fv_push_body(xa_ref_fv_lam_body(e), nsc, rem), bsym, ctx, (n + 1))
            elif al_truthy(xa_str_in(hs, "let", "par-let")):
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
# outward; a plain alias is followed through, a chain ending at a foreign refined alias (the `" ?foreign"` table of
# `tab`) takes its serialized levels first, and a repeated name is a cycle and fails closed.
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
            return xa_append_fast(xa_sb_get_val(nm, xa_sb_get_val(" ?foreign", tab)), acc)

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
            return xa_ref_ctr_alias_pred(rawt, to, rtab, tnames, tpset, ctx)
        else:
            return cons(rawt, p)
    elif (not (xa_ref_ctr_parts(rawt, tnames) is None)):
        return xa_ref_ctr_type_pred(rawt, to, rtab, tnames, tpset, ctx)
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
            lambda: al_or(
                tail(xa_rec_refine_pred(
                    rawret,
                    sym("result"),
                    rtab,
                    tnames,
                    tpset,
                    ctx,
                    xa_sb_get_val(" ?recalias", rtab)
                )),
                lambda: tail(xa_ref_ctr_alias_pred(rawret, sym("result"), rtab, tnames, tpset, ctx))
            )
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
    wbody = xa_ref_wr_body(nth(4, sig), nth(2, f), rtab, tnames, tpset, ctx)
    body = (xa_append_fast(tail(vr), wbody) if (al_truthy(isvals) and (not (tail(vr) is None))) else wbody)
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
        elif (al_truthy(xa_rec_type_p(tgt)) or (not (xa_ref_ctr_parts(tgt, tnames) is None))):
            return [head(f), hdr, xa_rec_strip_ref(tgt, tnames, tpset)]
        else:
            return f

# True for the length index of a length-indexed `(vec E N)`: an integer literal or a length variable symbol.
def xa_ref_len_idx_p(x):
    return ((numberp(x) and al_bool((not f64p(x)))) or (symbolp(x) and al_bool((not (x is None)))))

# Splits a container annotation whose element types may carry refinements into `(kind key-type elem-type)`:
# `(list E)`, `(vec E)`, a length-indexed `(vec E N)` and `(pvec E)` give a nil key type and `(map K V)` gives
# both; a unique `(!vec E)` / `(!vec E N)` / `(!map K V)` reports kind `"uniq"`. Nil for every other type,
# including a head the unit declares itself.
def xa_ref_ctr_parts(rawt, tnames):
    if (pairp(rawt) and
        al_truthy(xa_proper_list_p(rawt)) and
        symbolp(head(rawt)) and
        (not (head(rawt) is None))):
        h = xa_ref_low(head(rawt))
        n = xa_list_len(rawt)
        if (not (xa_sb_has_p(h, tnames) is None)):
            return None
        elif (al_equal(n, 2) and al_truthy(xa_str_in(h, "list", "vec", "pvec"))):
            return [h, None, nth(1, rawt)]
        elif (al_equal(n, 2) and al_equal(h, "vector")):
            return ["vec", None, nth(1, rawt)]
        elif (al_equal(n, 3) and
            al_truthy(xa_str_in(h, "vec", "vector")) and
            al_truthy(xa_ref_len_idx_p(nth(2, rawt)))):
            return ["vec", None, nth(1, rawt)]
        elif (al_equal(n, 3) and al_equal(h, "map")):
            return ["map", nth(1, rawt), nth(2, rawt)]
        elif (al_equal(n, 2) and al_equal(h, "!vec")):
            return ["uniq", None, nth(1, rawt)]
        elif (al_equal(n, 3) and al_equal(h, "!vec") and al_truthy(xa_ref_len_idx_p(nth(2, rawt)))):
            return ["uniq", None, nth(1, rawt)]
        elif (al_equal(n, 3) and al_equal(h, "!map")):
            return ["uniq", nth(1, rawt), nth(2, rawt)]
        else:
            return None
    else:
        return None

# True for an alias target the container-alias table follows: a container form (whose head the unit does not
# redeclare), a nullable `(? T)`, or another alias name (`(type MorePorts Ports)`).
def xa_ref_talias_target_p(tgt, tnames):
    return (
        True
        if (not (xa_ref_ctr_parts(tgt, tnames) is None))
        else (
            True
            if (symbolp(tgt) and (not (tgt is None)) and (not al_eq(tgt, True)))
            else (
                (
                    (xa_rec_sym_is_p(head(tgt), "?") if al_equal(xa_list_len(tgt), 2) else None)
                    if al_truthy(xa_proper_list_p(tgt))
                    else None
                )
                if pairp(tgt)
                else None
            )
        )
    )

# Container-alias table entry of a 0-arity `(type Name T)` whose target `xa-ref-talias-target-p` accepts.
def xa_ref_ctr_alias_entry(f, tnames, acc):
    if (pairp(f) and
        symbolp(head(f)) and
        al_equal(xa_ref_low(head(f)), "type") and
        al_truthy(xa_proper_list_p(f)) and
        al_equal(xa_list_len(f), 3) and
        symbolp(nth(1, f)) and
        (not (nth(1, f) is None)) and
        al_truthy(xa_ref_talias_target_p(nth(2, f), tnames))):
        return xa_avl_put(xa_ref_low(nth(1, f)), nth(2, f), acc)
    else:
        return acc

# Collects the unit's container-valued aliases (`(type Ports (vec Port))`) so a parameter typed by the alias
# name carries the element refinement of its target.
def xa_ref_collect_ctr_aliases(forms, tnames, acc):
    if (forms is None):
        return acc
    else:
        return xa_ref_collect_ctr_aliases(tail(forms), tnames, xa_ref_ctr_alias_entry(head(forms), tnames, acc))

# True when following container alias names from `stk` (a worklist of raw types) never revisits `seen`
# aliases, so the element-predicate recursion over container aliases is finite. Bounded by a node budget.
def xa_ref_ctr_acyclic_p(stk, ctab, seen, n):
    if (stk is None):
        return True
    elif (n > 4096):
        return None
    elif (symbolp(head(stk)) and (not (head(stk) is None))):
        nm = xa_ref_low(head(stk))
        tgt = xa_sb_get_val(nm, ctab)
        if (tgt is None):
            return xa_ref_ctr_acyclic_p(tail(stk), ctab, seen, (n + 1))
        elif (not (xa_sb_has_p(nm, seen) is None)):
            return None
        else:
            return xa_ref_ctr_acyclic_p(cons(tgt, tail(stk)), ctab, xa_avl_put(nm, True, seen), (n + 1))
    elif (pairp(head(stk)) and al_truthy(xa_proper_list_p(head(stk)))):
        return xa_ref_ctr_acyclic_p(xa_append_fast(tail(head(stk)), tail(stk)), ctab, seen, (n + 1))
    else:
        return xa_ref_ctr_acyclic_p(tail(stk), ctab, seen, (n + 1))

# Keeps only the container aliases whose expansion through other container aliases is acyclic; a cyclic one is
# left for the alias validator to reject with its own diagnostic.
def xa_ref_ctr_prune(names, ctab, acc):
    if (names is None):
        return acc
    else:
        return xa_ref_ctr_prune(tail(names), ctab, (
            xa_avl_put(head(names), xa_sb_get_val(head(names), ctab), acc)
            if al_truthy(xa_ref_ctr_acyclic_p([head(names)], ctab, None, 0))
            else acc
        ))

# Element variable of the generated element-check `lambda`; each nesting level rebinds the same reserved name,
# and the reserved `__xa_` namespace keeps user code from capturing it.
def xa_ref_el_var():
    return sym("__xa_re")

# `(lambda ((__xa_re any)) pred)` checking one element against `etype`, or nil when the element type is
# unrefined. The binder is typed `any` (the container's own guard already checks element kinds), so
# `--strict-types` accepts the lambda and no alias inside a generated predicate needs expanding.
def xa_ref_el_lam(etype, rtab, tnames, tpset, ctx):
    if (etype is None):
        return None
    else:
        r = xa_ref_type_pred(etype, xa_ref_el_var(), rtab, tnames, tpset, ctx)
        if (r is None):
            return None
        else:
            return [sym("lambda"), [[xa_ref_el_var(), sym("any")]], tail(r)]

# Rejects an element refinement inside a unique `!vec` / `!map`: the generated all-elements check would read a
# linear value outside its single owner, so it fails closed rather than dropping the predicate.
def xa_ref_ctr_uniq_chk(lk, lv, ctx):
    if ((lk is None) and (lv is None)):
        return True
    else:
        raise RuntimeError(("Type error: refined element type in a unique container is not supported in " + (ctx + "; use (vec T) / (map K V)")))

# All-elements predicate over `to` of a container split by `xa-ref-ctr-parts`: a call of the shadow-proof,
# tail-recursive `__xa_ref_all_<kind>` loop the desugaring appends to the unit, or nil when no element (or map
# key) type is refined.
def xa_ref_ctr_pred(parts, to, rtab, tnames, tpset, ctx):
    kind = nth(0, parts)
    lk = xa_ref_el_lam(nth(1, parts), rtab, tnames, tpset, ctx)
    lv = xa_ref_el_lam(nth(2, parts), rtab, tnames, tpset, ctx)
    if al_equal(kind, "uniq"):
        _u = xa_ref_ctr_uniq_chk(lk, lv, ctx)
        return None
    elif ((lk is None) and (lv is None)):
        return None
    elif al_equal(kind, "list"):
        return [sym("__xa_ref_all_list"), to, lv]
    elif al_equal(kind, "vec"):
        return [sym("__xa_ref_all_vec"), to, lv, 0, [sym("__xa_b_len"), to]]
    elif al_equal(kind, "pvec"):
        return [sym("__xa_ref_all_pvec"), to, lv]
    else:
        return [sym("__xa_ref_all_map"), to, [sym("__xa_b_map-keys"), to], lk, lv]

# `(base . pred)` of a container annotation with a refined element type, the base keeping its spelling with inline
# element refinements stripped (`xa-rec-strip-ref`); nil when nothing inside is refined.
def xa_ref_ctr_type_pred(rawt, to, rtab, tnames, tpset, ctx):
    parts = xa_ref_ctr_parts(rawt, tnames)
    if (parts is None):
        return None
    else:
        p = xa_ref_ctr_pred(parts, to, rtab, tnames, tpset, ctx)
        if (p is None):
            return None
        else:
            return cons(xa_rec_strip_ref(rawt, tnames, tpset), p)

# `(Name . pred)` for an alias name of the container-alias table (`Ports` from `(type Ports (vec Port))`, a chained
# `(type MorePorts Ports)`, a nullable `(type OptPorts (? (vec Port)))`), or nil. The table is pruned acyclic, so
# the recursion through `xa-ref-type-pred` is finite.
def xa_ref_ctr_alias_pred(rawt, to, rtab, tnames, tpset, ctx):
    tgt = xa_sb_get_val(xa_ref_low(rawt), xa_sb_get_val(" ?ctralias", rtab))
    if (tgt is None):
        return None
    else:
        r = xa_ref_type_pred(tgt, to, rtab, tnames, tpset, ctx)
        if (r is None):
            return None
        else:
            return cons(rawt, tail(r))

# Final non-alias target of a container-alias chain from `t0` (following alias names and peeling `(? ...)`),
# bounded by 32 hops; `t0` itself when it is no alias.
def xa_ref_ctab_final(t0, rtab, n):
    t1 = head(xa_ref_unwrap_opt(t0, 0))
    if (symbolp(t1) and (not (t1 is None)) and (n < 32)):
        tgt = xa_sb_get_val(xa_ref_low(t1), xa_sb_get_val(" ?ctralias", rtab))
        if (tgt is None):
            return t1
        else:
            return xa_ref_ctab_final(tgt, rtab, (n + 1))
    else:
        return t1

# Strips inline element refinements out of a container annotation (`(vec (i64 p (> p 0)))` -> `(vec i64)`) at
# any depth, through `xa-rec-strip-ref` so records nested in elements and containers nested in record fields agree.
def xa_ref_ctr_strip(rawt, tnames, tpset):
    return cons(head(rawt), xa_ref_ctr_strip_items(tail(rawt), tnames, tpset, None))

# Strips each type argument of a container annotation.
def xa_ref_ctr_strip_items(xs, tnames, tpset, acc):
    if (pairp(xs) is None):
        return reverse(acc)
    else:
        return xa_ref_ctr_strip_items(tail(xs), tnames, tpset, cons(xa_rec_strip_ref(head(xs), tnames, tpset), acc))

# True when a type nests a list of 3+ items inside a container element position (also under `(? ...)` and
# record fields), the shallow signal that an inline element refinement may be present.
def xa_ref_ctr_scan_p(typ):
    return xa_ref_ctr_scan_loop([cons(typ, None)], 0)

# Worklist worker of `xa-ref-ctr-scan-p`; each item is `(type . inside-element-p)`.
def xa_ref_ctr_scan_loop(stk, n):
    if ((stk is None) or (n > 4096)):
        return None
    else:
        x = head(head(stk))
        inel = tail(head(stk))
        rem = tail(stk)
        parts = xa_ref_ctr_parts(x, None)
        if (not (parts is None)):
            return xa_ref_ctr_scan_loop(cons(cons(nth(2, parts), True), cons(cons(nth(1, parts), True), rem)), (n + 1))
        elif ((xa_proper_list_p(x) if pairp(x) else None) is None):
            return xa_ref_ctr_scan_loop(rem, (n + 1))
        elif (al_equal(xa_list_len(x), 2) and al_truthy(xa_rec_sym_is_p(head(x), "?"))):
            return xa_ref_ctr_scan_loop(cons(cons(nth(1, x), inel), rem), (n + 1))
        elif al_truthy(xa_rec_type_p(x)):
            return xa_ref_ctr_scan_loop(xa_ref_ctr_scan_rec(tail(x), rem), (n + 1))
        elif (al_truthy(inel) and al_truthy(xa_ref_spec_maybe_p(x))):
            return True
        else:
            return xa_ref_ctr_scan_loop(rem, (n + 1))

# Pushes the field types of a record's items onto the container scan worklist (not as element positions).
def xa_ref_ctr_scan_rec(items, stk):
    if (pairp(items) is None):
        return stk
    elif (pairp(head(items)) and
        al_truthy(xa_proper_list_p(head(items))) and
        (xa_list_len(head(items)) >= 2)):
        return xa_ref_ctr_scan_rec(tail(items), cons(cons(head(reverse(head(items))), None), stk))
    else:
        return xa_ref_ctr_scan_rec(tail(items), stk)

# Collects, as a lookup set, every generated `__xa_ref_all_<kind>` loop name the worklist `stk` of rewritten forms
# mentions outside quoted data.
def xa_ref_ctr_used(stk, acc):
    if (stk is None):
        return acc
    elif pairp(head(stk)):
        x = head(stk)
        if (symbolp(head(x)) and al_truthy(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote"))):
            return xa_ref_ctr_used(tail(stk), acc)
        else:
            return xa_ref_ctr_used(cons(head(x), cons(tail(x), tail(stk))), acc)
    elif (symbolp(head(stk)) and
        (not (head(stk) is None)) and
        al_truthy(xa_ref_prefix_p(str(head(stk)), "__xa_ref_all_"))):
        return xa_ref_ctr_used(tail(stk), xa_avl_put(str(head(stk)), True, acc))
    else:
        return xa_ref_ctr_used(tail(stk), acc)

# Generated all-elements loop of one container kind: tail recursive, element reads through the shadow-proof
# `__xa_b_` builtins (a `pvec` through the private stdlib readers `xa-pvec-len` / `xa-pvec-ref`, which no user
# definition may replace, read inside the top-level helper so no local binding can shadow them either), and a map
# checks each key and value test that is present.
def xa_ref_ctr_helper(nm):
    if al_equal(nm, "__xa_ref_all_list"):
        return [
            sym("def-"),
            sym("__xa_ref_all_list"),
            [sym("xs"), sym("f")],
            [
                sym("if"),
                [sym("__xa_b_pairp"), sym("xs")],
                [
                    sym("if"),
                    [sym("__xa_b_funcall"), sym("f"), [sym("__xa_b_car"), sym("xs")]],
                    [sym("__xa_ref_all_list"), [sym("__xa_b_cdr"), sym("xs")], sym("f")],
                    None
                ],
                True
            ]
        ]
    elif al_equal(nm, "__xa_ref_all_vec"):
        return [
            sym("def-"),
            sym("__xa_ref_all_vec"),
            [sym("v"), sym("f"), sym("i"), sym("n")],
            [
                sym("if"),
                [sym("__xa_b_fx<"), sym("i"), sym("n")],
                [
                    sym("if"),
                    [sym("__xa_b_funcall"), sym("f"), [sym("__xa_b_at"), sym("v"), sym("i")]],
                    [sym("__xa_ref_all_vec"), sym("v"), sym("f"), [sym("__xa_b_fx+"), sym("i"), 1], sym("n")],
                    None
                ],
                True
            ]
        ]
    elif al_equal(nm, "__xa_ref_all_pvec"):
        return [
            sym("def-"),
            sym("__xa_ref_all_pvec"),
            [sym("v"), sym("f")],
            [sym("__xa_ref_all_pvec_l"), sym("v"), sym("f"), 0, [sym("xa-pvec-len"), sym("v")]]
        ]
    elif al_equal(nm, "__xa_ref_all_pvec_l"):
        return [
            sym("def-"),
            sym("__xa_ref_all_pvec_l"),
            [sym("v"), sym("f"), sym("i"), sym("n")],
            [
                sym("if"),
                [sym("__xa_b_fx<"), sym("i"), sym("n")],
                [
                    sym("if"),
                    [sym("__xa_b_funcall"), sym("f"), [sym("xa-pvec-ref"), sym("v"), sym("i")]],
                    [sym("__xa_ref_all_pvec_l"), sym("v"), sym("f"), [sym("__xa_b_fx+"), sym("i"), 1], sym("n")],
                    None
                ],
                True
            ]
        ]
    else:
        return [
            sym("def-"),
            sym("__xa_ref_all_map"),
            [sym("m"), sym("ks"), sym("kf"), sym("vf")],
            [
                sym("if"),
                [sym("__xa_b_pairp"), sym("ks")],
                [
                    sym("if"),
                    [
                        sym("if"),
                        [sym("__xa_b_null"), sym("kf")],
                        True,
                        [sym("__xa_b_funcall"), sym("kf"), [sym("__xa_b_car"), sym("ks")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("if"),
                            [sym("__xa_b_null"), sym("vf")],
                            True,
                            [
                                sym("__xa_b_funcall"),
                                sym("vf"),
                                [sym("__xa_b_map-get"), sym("m"), [sym("__xa_b_car"), sym("ks")]]
                            ]
                        ],
                        [sym("__xa_ref_all_map"), sym("m"), [sym("__xa_b_cdr"), sym("ks")], sym("kf"), sym("vf")],
                        None
                    ],
                    None
                ],
                True
            ]
        ]

# True when the unit already defines `nm` at top level (a second desugaring run over its own output).
def xa_ref_defines_p(forms, nm):
    if (forms is None):
        return None
    elif (pairp(head(forms)) and
        pairp(tail(head(forms))) and
        symbolp(nth(1, head(forms))) and
        al_equal(str(nth(1, head(forms))), nm)):
        return True
    else:
        return xa_ref_defines_p(tail(forms), nm)

# Appends the generated loop of every container kind the rewritten unit references and does not define yet.
def xa_ref_ctr_add_helpers(forms):
    used = xa_ref_ctr_used(forms, None)
    if (used is None):
        return forms
    else:
        return xa_append_fast(
            forms,
            xa_ref_ctr_helpers_for([
                "__xa_ref_all_list",
                "__xa_ref_all_vec",
                "__xa_ref_all_pvec",
                "__xa_ref_all_pvec_l",
                "__xa_ref_all_map"
            ], used, forms, None)
        )

# Helper definitions for the used, not yet defined loop names of `nms`.
def xa_ref_ctr_helpers_for(nms, used, forms, acc):
    if (nms is None):
        return reverse(acc)
    elif (((not (xa_sb_has_p(head(nms), used) is None)) or
            (al_equal(head(nms), "__xa_ref_all_pvec_l") and
                (not (xa_sb_has_p("__xa_ref_all_pvec", used) is None)))) and
        (xa_ref_defines_p(forms, head(nms)) is None)):
        return xa_ref_ctr_helpers_for(tail(nms), used, forms, cons(xa_ref_ctr_helper(head(nms)), acc))
    else:
        return xa_ref_ctr_helpers_for(tail(nms), used, forms, acc)

# Value variable of a generated write check; reserved, so user code can neither bind nor capture it.
def xa_ref_wr_var():
    return sym("__xa_rv")

# Container parts `(kind key-type elem-type)` a declared binder type denotes, peeling `(? ...)` and following
# container-alias chains; nil when the type is no container.
def xa_ref_wr_parts(rawt, rtab, tnames):
    return xa_ref_ctr_parts(xa_ref_ctab_final(rawt, rtab, 0), tnames)

# Name a `let` / `let*` binding, `lambda` parameter or `bind` variable entry introduces (`x`, `(x T)`, `(x init)`,
# `((x T) init)`), with its declared type when the entry carries one: `(name . type-or-nil)`, or nil.
def xa_ref_wr_bnd(b, let_p):
    if (symbolp(b) and (not (b is None))):
        return cons(b, None)
    elif (pairp(b) is None):
        return None
    elif (pairp(head(b)) and symbolp(head(head(b))) and pairp(tail(head(b)))):
        return cons(head(head(b)), nth(1, head(b)))
    elif (symbolp(head(b)) and al_truthy(let_p)):
        return cons(head(b), None)
    elif (symbolp(head(b)) and pairp(tail(b))):
        return cons(head(b), nth(1, b))
    elif symbolp(head(b)):
        return cons(head(b), None)
    else:
        return None

# Extends the write-check scope with one binder: a typed binder records its declared type, an untyped one
# shadows any outer tracked binder of the same name.
def xa_ref_wr_env_add(env, nb):
    if ((nb is None) or (head(nb) is None)):
        return env
    else:
        return xa_avl_put(xa_ref_low(head(nb)), (" ?sh" if (tail(nb) is None) else tail(nb)), env)

# Receiver a write or alias names, seen through `(progn ... last)` wrappers: the symbol or the original form.
def xa_ref_wr_recv(c):
    if (pairp(c) and
        symbolp(head(c)) and
        al_equal(xa_ref_low(head(c)), "progn") and
        pairp(tail(c)) and
        al_truthy(xa_proper_list_p(c))):
        return xa_ref_wr_recv(head(reverse(c)))
    else:
        return c

# One `let` binding `(nm init)` as a scope entry: an untyped binding whose initializer names a tracked binder of
# `oenv` (directly or through `progn`) inherits that binder's declared type, so `(let ((ys xs)) ...)` keeps the
# write check; every other entry goes through `xa-ref-wr-bnd`.
def xa_ref_wr_let_bnd(b, oenv):
    init = (
        xa_ref_wr_recv(nth(1, b))
        if (pairp(b) and symbolp(head(b)) and pairp(tail(b)) and (tail(tail(b)) is None))
        else None
    )
    ty = (xa_sb_get_val(xa_ref_low(init), oenv) if (symbolp(init) and (not (init is None))) else None)
    if ((ty is None) or al_equal(ty, " ?sh")):
        return xa_ref_wr_bnd(b, True)
    else:
        return cons(head(b), ty)

# Extends `env` with every binding of a parallel `let` list, initializers read in the outer scope `oenv`.
def xa_ref_wr_env_lets(env, bs, oenv):
    if (pairp(bs) is None):
        return env
    else:
        return xa_ref_wr_env_lets(xa_ref_wr_env_add(env, xa_ref_wr_let_bnd(head(bs), oenv)), tail(bs), oenv)

# Extends the scope with every entry of a binding or parameter list.
def xa_ref_wr_env_adds(env, bs, let_p):
    if (pairp(bs) is None):
        return env
    else:
        return xa_ref_wr_env_adds(xa_ref_wr_env_add(env, xa_ref_wr_bnd(head(bs), let_p)), tail(bs), let_p)

# Shadows every symbol of a pattern (a `match` / `recv-match` clause head or a loop spec): conservative, since
# a pattern binds names in shapes this pass does not model.
def xa_ref_wr_env_shadow(stk, env):
    if (stk is None):
        return env
    elif pairp(head(stk)):
        return xa_ref_wr_env_shadow(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), env)
    elif (symbolp(head(stk)) and (not (head(stk) is None))):
        return xa_ref_wr_env_shadow(tail(stk), xa_avl_put(xa_ref_low(head(stk)), " ?sh", env))
    else:
        return xa_ref_wr_env_shadow(tail(stk), env)

# Plan items walking every element of `xs` as an expression under `env` (an improper tail stays verbatim).
def xa_ref_wr_items(xs, env, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) is None):
        return xa_rev_prepend(acc, [cons(sym("tail"), xs)])
    else:
        return xa_ref_wr_items(tail(xs), env, cons([sym("e"), head(xs), env], acc))

# Plan items of a parallel `let` binding list: each initializer under the outer scope.
def xa_ref_wr_let_items(bs, env, acc):
    if (bs is None):
        return reverse(acc)
    elif (pairp(bs) is None):
        return xa_rev_prepend(acc, [cons(sym("tail"), bs)])
    elif (pairp(head(bs)) and
        al_truthy(xa_proper_list_p(head(bs))) and
        al_equal(xa_list_len(head(bs)), 2)):
        return xa_ref_wr_let_items(tail(bs), env, cons([sym("s"), [cons(sym("r"), head(head(bs))), [sym("e"), nth(1, head(bs)), env]]], acc))
    else:
        return xa_ref_wr_let_items(tail(bs), env, cons(cons(sym("r"), head(bs)), acc))

# Plan items of a sequential `let*` binding list: each initializer under the scope its predecessors extend;
# returns `(items . body-env)`.
def xa_ref_wr_letstar_items(bs, env, acc):
    if (bs is None):
        return cons(reverse(acc), env)
    elif (pairp(bs) is None):
        return cons(xa_rev_prepend(acc, [cons(sym("tail"), bs)]), env)
    elif (pairp(head(bs)) and
        al_truthy(xa_proper_list_p(head(bs))) and
        al_equal(xa_list_len(head(bs)), 2)):
        return xa_ref_wr_letstar_items(tail(bs), xa_ref_wr_env_add(env, xa_ref_wr_let_bnd(head(bs), env)), cons([sym("s"), [cons(sym("r"), head(head(bs))), [sym("e"), nth(1, head(bs)), env]]], acc))
    else:
        return xa_ref_wr_letstar_items(tail(bs), xa_ref_wr_env_add(env, xa_ref_wr_bnd(head(bs), True)), cons(cons(sym("r"), head(bs)), acc))

# Plan items of `match` / `case` / `recv-match` clauses: a clause head stays verbatim and its body is walked,
# under a scope where every pattern symbol is shadowed when `pat-p`.
def xa_ref_wr_clause_items(cls, env, pat_p, acc):
    if (cls is None):
        return reverse(acc)
    elif (pairp(cls) is None):
        return xa_rev_prepend(acc, [cons(sym("tail"), cls)])
    elif (pairp(head(cls)) and al_truthy(xa_proper_list_p(head(cls)))):
        cenv = (xa_ref_wr_env_shadow([head(head(cls))], env) if al_truthy(pat_p) else env)
        return xa_ref_wr_clause_items(tail(cls), env, pat_p, cons(
            [sym("s"), cons(cons(sym("r"), head(head(cls))), xa_ref_wr_items(tail(head(cls)), cenv, None))],
            acc
        ))
    else:
        return xa_ref_wr_clause_items(tail(cls), env, pat_p, cons(cons(sym("r"), head(cls)), acc))

# Plan items of `cond` clauses: every element of a clause (test and body) is walked as an expression, but the
# clause list itself is never a call, so `(cond (vec-set xs 0 0) ...)` is not mistaken for a write.
def xa_ref_wr_cond_items(cls, env, acc):
    if (cls is None):
        return reverse(acc)
    elif (pairp(cls) is None):
        return xa_rev_prepend(acc, [cons(sym("tail"), cls)])
    elif pairp(head(cls)):
        return xa_ref_wr_cond_items(tail(cls), env, cons([sym("s"), xa_ref_wr_items(head(cls), env, None)], acc))
    else:
        return xa_ref_wr_cond_items(tail(cls), env, cons(cons(sym("r"), head(cls)), acc))

# Plan items of a `lambda`: parameters and an optional `-> T` stay verbatim, the body is walked under the
# parameters' scope (a typed refined-container parameter is tracked).
def xa_ref_wr_lam_items(x, env):
    benv = xa_ref_wr_env_adds(env, nth(1, x), None)
    rest = tail(tail(x))
    arrow = (
        pairp(rest) and
        (symbolp(head(rest)) and (al_equal(xa_ref_low(head(rest)), "->") and pairp(tail(rest))))
    )
    return cons(
        cons(sym("r"), head(x)),
        cons(
            cons(sym("r"), nth(1, x)),
            (
                cons(
                    cons(sym("r"), head(rest)),
                    cons(cons(sym("r"), nth(1, rest)), xa_ref_wr_items(tail(tail(rest)), benv, None))
                )
                if al_truthy(arrow)
                else xa_ref_wr_items(rest, benv, None)
            )
        )
    )

# Plan of the binding forms (`let`, `let*`, `par-let`, `lambda`, `bind`, `mv-let`) for the write-check walk.
def xa_ref_wr_plan_bind(x, hs, env):
    if al_equal(hs, "lambda"):
        return xa_ref_wr_lam_items(x, env)
    elif al_truthy(xa_str_in(hs, "let", "par-let")):
        return cons(
            cons(sym("r"), head(x)),
            cons(
                [sym("s"), xa_ref_wr_let_items(nth(1, x), env, None)],
                xa_ref_wr_items(tail(tail(x)), xa_ref_wr_env_lets(env, nth(1, x), env), None)
            )
        )
    elif al_equal(hs, "let*"):
        r = xa_ref_wr_letstar_items(nth(1, x), env, None)
        return cons(
            cons(sym("r"), head(x)),
            cons([sym("s"), head(r)], xa_ref_wr_items(tail(tail(x)), tail(r), None))
        )
    else:
        return cons(
            cons(sym("r"), head(x)),
            cons(
                cons(sym("r"), nth(1, x)),
                cons(
                    [sym("e"), nth(2, x), env],
                    xa_ref_wr_items(tail(tail(tail(x))), xa_ref_wr_env_adds(env, nth(1, x), None), None)
                )
            )
        )

# Plan items of one pair node: how each element is rebuilt (`r` verbatim, `e` walked under a scope, `s` a nested
# list of items, `tail` an improper tail). Quoted data is never walked; binding forms extend the scope.
def xa_ref_wr_plan(x, env):
    hs = (xa_ref_low(head(x)) if symbolp(head(x)) else "")
    if (xa_proper_list_p(x) is None):
        return xa_ref_wr_items(x, env, None)
    elif al_truthy(xa_str_in(hs, "quote", "quasiquote")):
        return None
    elif (al_truthy(xa_str_in(hs, "let", "let*", "par-let", "lambda")) and
        pairp(tail(x)) and
        pairp(tail(tail(x)))):
        return xa_ref_wr_plan_bind(x, hs, env)
    elif (al_truthy(xa_str_in(hs, "bind", "mv-let")) and (xa_list_len(x) >= 3)):
        return xa_ref_wr_plan_bind(x, hs, env)
    elif (al_truthy(xa_str_in(hs, "match", "case")) and pairp(tail(x))):
        return cons(
            cons(sym("r"), head(x)),
            cons(
                [sym("e"), nth(1, x), env],
                xa_ref_wr_clause_items(tail(tail(x)), env, al_equal(hs, "match"), None)
            )
        )
    elif al_equal(hs, "recv-match"):
        return cons(cons(sym("r"), head(x)), xa_ref_wr_clause_items(tail(x), env, True, None))
    elif al_equal(hs, "cond"):
        return cons(cons(sym("r"), head(x)), xa_ref_wr_cond_items(tail(x), env, None))
    elif (al_truthy(xa_str_in(hs, "for", "dolist", "dotimes", "do")) and pairp(tail(x))):
        benv = xa_ref_wr_env_shadow([nth(1, x)], env)
        return cons(
            cons(sym("r"), head(x)),
            cons(cons(sym("r"), nth(1, x)), xa_ref_wr_items(tail(tail(x)), benv, None))
        )
    else:
        return xa_ref_wr_items(x, env, None)

# Wraps a written element `expr` in the `__xa_contract_check` marker testing it against `etype` (lowered to an
# active check under `--check-contracts`, to `expr` itself otherwise); unchanged when `etype` is unrefined.
def xa_ref_wr_wrap(expr, etype, cx, hs, nm):
    p = (
        None
        if (etype is None)
        else xa_ref_type_pred(etype, xa_ref_wr_var(), nth(0, cx), nth(1, cx), nth(2, cx), nth(3, cx))
    )
    if (p is None):
        return expr
    else:
        return [
            sym("__xa_contract_check"),
            expr,
            xa_ref_wr_var(),
            tail(p),
            ("Contract violation: " + (hs + (" element written into " + (str(nm) + " failed refinement check"))))
        ]

# Rewrites one rebuilt write `(vec-set c i v)`, `(put c k v)`, `(map-put m k v)`, `(pvec-set c i v)`,
# `(pvec-push c v)` or `(map-merge m other)`, also called through `(funcall vec-set ...)`, whose container is a
# binder in scope with a refined-element container type, so the written key and element are checked; every other
# node is returned unchanged. A write through any other receiver expression is checked at the next refined boundary.
def xa_ref_wr_fix(node, env, cx):
    hs = (xa_ref_low(head(node)) if (pairp(node) and symbolp(head(node))) else "")
    if (al_equal(hs, "funcall") and
        pairp(tail(node)) and
        symbolp(nth(1, node)) and
        (not (nth(1, node) is None)) and
        (xa_sb_get_val("funcall", env) is None)):
        return cons(head(node), xa_ref_wr_fix_direct(tail(node), env, cx))
    else:
        return xa_ref_wr_fix_direct(node, env, cx)

# `xa-ref-wr-fix` of a direct call node (also the callee-and-arguments tail of `(funcall vec-set ...)`): the
# container is a refined binder in scope, named directly or through `progn` (and an untyped `let` alias of one,
# see `xa-ref-wr-let-bnd`). `(map-merge m other)` into a refined map checks every key and value of `other`.
def xa_ref_wr_fix_direct(node, env, cx):
    hs = (xa_ref_low(head(node)) if (pairp(node) and symbolp(head(node))) else "")
    n = (
        xa_list_len(node)
        if al_truthy(xa_str_in(hs, "vec-set", "put", "map-put", "pvec-set", "pvec-push", "map-merge"))
        else 0
    )
    c = (nth(1, node) if (n > 2) else None)
    rc = xa_ref_wr_recv(c)
    ty = (
        xa_sb_get_val(xa_ref_low(rc), env)
        if (symbolp(rc) and (not (rc is None)) and (xa_sb_get_val(hs, env) is None))
        else None
    )
    parts = (
        None
        if ((ty is None) or al_equal(ty, " ?sh"))
        else xa_ref_wr_parts(ty, nth(0, cx), nth(1, cx))
    )
    kind = ("" if (parts is None) else nth(0, parts))
    if (al_equal(n, 4) and al_equal(kind, "vec") and al_truthy(xa_str_in(hs, "vec-set", "put"))):
        return [head(node), c, nth(2, node), xa_ref_wr_wrap(nth(3, node), nth(2, parts), cx, hs, rc)]
    elif (al_equal(n, 4) and al_equal(kind, "map") and al_truthy(xa_str_in(hs, "put", "map-put"))):
        return [
            head(node),
            c,
            xa_ref_wr_wrap(nth(2, node), nth(1, parts), cx, hs, rc),
            xa_ref_wr_wrap(nth(3, node), nth(2, parts), cx, hs, rc)
        ]
    elif (al_equal(n, 4) and al_equal(kind, "pvec") and al_equal(hs, "pvec-set")):
        return [head(node), c, nth(2, node), xa_ref_wr_wrap(nth(3, node), nth(2, parts), cx, hs, rc)]
    elif (al_equal(n, 3) and al_equal(kind, "pvec") and al_equal(hs, "pvec-push")):
        return [head(node), c, xa_ref_wr_wrap(nth(2, node), nth(2, parts), cx, hs, rc)]
    elif (al_equal(n, 3) and al_equal(kind, "map") and al_equal(hs, "map-merge")):
        return [head(node), c, xa_ref_wr_wrap_all(nth(2, node), parts, cx, hs, rc)]
    else:
        return node

# Wraps a whole merged-in map `expr` in a `__xa_contract_check` of the refined map's all-entries predicate.
def xa_ref_wr_wrap_all(expr, parts, cx, hs, nm):
    p = xa_ref_ctr_pred(parts, xa_ref_wr_var(), nth(0, cx), nth(1, cx), nth(2, cx), nth(3, cx))
    if (p is None):
        return expr
    else:
        return [
            sym("__xa_contract_check"),
            expr,
            xa_ref_wr_var(),
            p,
            ("Contract violation: " + (hs + (" entries merged into " + (str(nm) + " failed refinement check"))))
        ]

# Starts walking expression `x` under scope `env`: a leaf or quoted datum is a finished value, a pair pushes a
# node frame `(n items acc env tail)` holding its rebuild plan.
def xa_ref_wr_eval(x, env, cx, kstk):
    if (pairp(x) is None):
        return xa_ref_wr_cont(x, cx, kstk)
    elif (symbolp(head(x)) and al_truthy(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote"))):
        return xa_ref_wr_cont(x, cx, kstk)
    else:
        return xa_ref_wr_step(cx, cons([sym("n"), xa_ref_wr_plan(x, env), None, env, None], kstk))

# Advances the top frame by one plan item; a finished node frame is rebuilt and passed through
# `xa-ref-wr-fix`, a finished nested list frame is rebuilt as is.
def xa_ref_wr_step(cx, kstk):
    fr = head(kstk)
    items = nth(1, fr)
    acc = nth(2, fr)
    rem = tail(kstk)
    if (items is None):
        v = xa_rev_prepend(acc, nth(4, fr))
        return xa_ref_wr_cont((xa_ref_wr_fix(v, nth(3, fr), cx) if al_eq(head(fr), sym("n")) else v), cx, rem)
    else:
        it = head(items)
        nfr = [head(fr), tail(items), acc, nth(3, fr), nth(4, fr)]
        if al_eq(head(it), sym("r")):
            return xa_ref_wr_step(cx, cons([head(fr), tail(items), cons(tail(it), acc), nth(3, fr), nth(4, fr)], rem))
        elif al_eq(head(it), sym("tail")):
            return xa_ref_wr_step(cx, cons([head(fr), tail(items), acc, nth(3, fr), tail(it)], rem))
        elif al_eq(head(it), sym("s")):
            return xa_ref_wr_step(cx, cons([sym("s"), nth(1, it), None, None, None], cons(nfr, rem)))
        else:
            return xa_ref_wr_eval(nth(1, it), nth(2, it), cx, cons(nfr, rem))

# Hands a finished value to the frame below it (or returns it when the stack is empty).
def xa_ref_wr_cont(v, cx, kstk):
    if (kstk is None):
        return v
    else:
        fr = head(kstk)
        return xa_ref_wr_step(cx, cons([head(fr), nth(1, fr), cons(v, nth(2, fr)), nth(3, fr), nth(4, fr)], tail(kstk)))

# True when a definition's parameters declare a container type, the cheap gate for the write-check walk.
def xa_ref_wr_any_ctr_p(ps, rtab, tnames):
    if (pairp(ps) is None):
        return None
    elif (pairp(head(ps)) and
        pairp(tail(head(ps))) and
        (not (xa_ref_wr_parts(nth(1, head(ps)), rtab, tnames) is None))):
        return True
    else:
        return xa_ref_wr_any_ctr_p(tail(ps), rtab, tnames)

# True when a body mentions a lambda or typed binder that may declare a container (a cheap textual gate: any
# `lambda`, `let`, `let*`, `par-let`, `bind` or `mv-let` head outside quoted data).
def xa_ref_wr_binders_p(stk, n):
    if ((stk is None) or (n > 200000)):
        return al_bool((n > 200000))
    elif pairp(head(stk)):
        x = head(stk)
        if (symbolp(head(x)) and al_truthy(xa_str_in(xa_ref_low(head(x)), "quote", "quasiquote"))):
            return xa_ref_wr_binders_p(tail(stk), (n + 1))
        elif (symbolp(head(x)) and
            al_truthy(xa_str_in(xa_ref_low(head(x)), "lambda", "let", "let*", "par-let", "bind", "mv-let"))):
            return True
        else:
            return xa_ref_wr_binders_p(cons(head(x), cons(tail(x), tail(stk))), (n + 1))
    else:
        return xa_ref_wr_binders_p(tail(stk), (n + 1))

# Write-check walk of one definition body (a list of forms) under the scope of its raw parameter list `ps`.
def xa_ref_wr_body(body, ps, rtab, tnames, tpset, ctx):
    if ((xa_ref_wr_any_ctr_p(ps, rtab, tnames) is None) and (xa_ref_wr_binders_p([body], 0) is None)):
        return body
    else:
        return xa_ref_wr_eval(body, xa_ref_wr_env_adds(None, ps, None), [rtab, tnames, tpset, ctx], None)

# Node budget of one serialized refinement mark, so a hostile interface record cannot make validation loop.
def xa_ref_mark_lim():
    return 4096

# True when the worklist `stk` holds no symbol in the reserved `__xa_` namespace and fits the node budget.
def xa_ref_mark_clean_p(stk, n):
    if (stk is None):
        return True
    elif (n > xa_ref_mark_lim()):
        return None
    elif pairp(head(stk)):
        return xa_ref_mark_clean_p(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), (n + 1))
    elif (symbolp(head(stk)) and
        (not (head(stk) is None)) and
        al_truthy(xa_ref_prefix_p(xa_ref_low(head(stk)), "__xa_"))):
        return None
    else:
        return xa_ref_mark_clean_p(tail(stk), (n + 1))

# Fails closed on a malformed refinement mark of foreign alias `nm`.
def xa_ref_mark_err(nm):
    raise RuntimeError(("Type error: malformed refinement predicate in __xa_type_meta record for " + nm))

# Validates one serialized chain level `(binder pred ...)` of foreign alias `nm` exactly as a local refined alias
# is validated (binder shape, predicate grammar, free variables, and the frontend's internal-op scan).
def xa_ref_chk_level(lv, nm):
    if ((
        (
            (
                (xa_ref_preds_shape_p(tail(lv)) if al_truthy(xa_ref_binder_sym_p(head(lv))) else None)
                if (xa_list_len(lv) >= 2)
                else None
            )
            if al_truthy(xa_proper_list_p(lv))
            else None
        )
        if pairp(lv)
        else None
    ) is None):
        return xa_ref_mark_err(nm)
    else:
        _fv = xa_ref_fv_chk_preds(tail(lv), head(lv), ("type " + nm))
        _fe = xa_fe_scan_forms_opts(tail(lv), None)
        return True

# Validates every chain level of a `(refine lv ...)` mark.
def xa_ref_chk_levels(lvs, nm):
    if (lvs is None):
        return True
    elif (pairp(lvs) is None):
        return xa_ref_mark_err(nm)
    else:
        _l = xa_ref_chk_level(head(lvs), nm)
        return xa_ref_chk_levels(tail(lvs), nm)

# Validates slot 5 of a foreign `__xa_type_meta`: `(refine lv ...)` (a refined alias with its base-first chain
# levels) or `(ctr T)` (a container alias whose raw target carries element refinements); returns the mark.
def xa_ref_chk_mark(nm, mark):
    if ((
        (
            (xa_ref_mark_clean_p([mark], 0) if pairp(tail(mark)) else None)
            if al_truthy(xa_proper_list_p(mark))
            else None
        )
        if pairp(mark)
        else None
    ) is None):
        return xa_ref_mark_err(nm)
    elif (symbolp(head(mark)) and al_equal(xa_ref_low(head(mark)), "refine")):
        _c = xa_ref_chk_levels(tail(mark), nm)
        return mark
    elif (symbolp(head(mark)) and
        al_equal(xa_ref_low(head(mark)), "ctr") and
        (tail(tail(mark)) is None) and
        al_truthy(xa_ref_mark_top_type_p(nth(1, mark)))):
        _t = xa_ref_chk_type_mark([nth(1, mark)], nm, 0)
        return mark
    else:
        return xa_ref_mark_err(nm)

# True for the top of a `(ctr T)` mark: a container, a nullable `(? container)` or `(? Name)`, or a record form.
def xa_ref_mark_top_type_p(x):
    uw = xa_ref_unwrap_opt(x, 0)
    t0 = head(uw)
    return al_or(
        xa_rec_type_p(t0),
        lambda: (
            (
                al_bool((tail(uw) > 0)) and
                (symbolp(t0) and (al_bool((not (t0 is None))) and al_bool((not al_eq(t0, True)))))
            ) or
            (
                al_bool((not (xa_ref_ctr_parts(t0, None) is None))) and
                al_bool((not al_equal(head(xa_ref_ctr_parts(t0, None)), "uniq")))
            )
        )
    )

# Validates every type node of a `(ctr T)` mark: names, length indices, containers (never unique), `(? T)`,
# record forms and inline refinement specs, each spec's predicates checked like a `(refine ...)` level.
def xa_ref_chk_type_mark(stk, nm, n):
    if (stk is None):
        return True
    else:
        x = head(stk)
        rem = tail(stk)
        if (n > xa_ref_mark_lim()):
            return xa_ref_mark_err(nm)
        elif (symbolp(x) or al_truthy(xa_ref_len_idx_p(x))):
            return xa_ref_chk_type_mark(rem, nm, (n + 1))
        elif ((xa_proper_list_p(x) if pairp(x) else None) is None):
            return xa_ref_mark_err(nm)
        elif (not (xa_ref_ctr_parts(x, None) is None)):
            if al_equal(head(xa_ref_ctr_parts(x, None)), "uniq"):
                return xa_ref_mark_err(nm)
            else:
                return xa_ref_chk_type_mark(xa_append_fast(tail(x), rem), nm, (n + 1))
        elif (al_equal(xa_list_len(x), 2) and al_truthy(xa_rec_sym_is_p(head(x), "?"))):
            return xa_ref_chk_type_mark(cons(nth(1, x), rem), nm, (n + 1))
        elif al_truthy(xa_rec_type_p(x)):
            return xa_ref_chk_type_mark(xa_rec_ref_scan_items(tail(x), rem), nm, (n + 1))
        elif al_equal(xa_ref_spec_kind(x, None, None), 2):
            _l = xa_ref_chk_level(cons(nth(1, x), tail(tail(x))), nm)
            return xa_ref_chk_type_mark(cons(head(x), rem), nm, (n + 1))
        else:
            return xa_ref_mark_err(nm)

# Shallow shape of a slot-5 refinement mark, the interface-reader check (`xa-ta-valid-meta-p`); the full
# validation runs when a unit's refinement pass seeds itself from the record (`xa-ref-chk-mark`).
def xa_ref_mark_shape_p(mark):
    return (
        (
            (
                (xa_str_in(xa_ref_low(head(mark)), "refine", "ctr") if pairp(tail(mark)) else None)
                if symbolp(head(mark))
                else None
            )
            if al_truthy(xa_proper_list_p(mark))
            else None
        )
        if pairp(mark)
        else None
    )

# Raw foreign alias tables `(alias-table . container-table)` read from the sibling interface metas `ifm`: every
# `__xa_type_meta` maps to `(own-levels . target)` (own levels from a validated `(refine ...)` mark, else nil), and a
# validated `(ctr T)` mark maps the alias to its raw container target.
def xa_ref_foreign_raw(ifm, at, ct):
    if (pairp(ifm) is None):
        return cons(at, ct)
    else:
        m = head(ifm)
        if (pairp(m) and
            symbolp(head(m)) and
            al_equal(xa_ref_low(head(m)), "__xa_type_meta") and
            al_truthy(xa_proper_list_p(m)) and
            (xa_list_len(m) >= 5) and
            stringp(nth(1, m))):
            nm = string_downcase(nth(1, m))
            mark = (xa_ref_chk_mark(nm, nth(5, m)) if (al_equal(xa_list_len(m), 6) and pairp(nth(5, m))) else None)
            refp = (al_bool((not (mark is None))) and al_equal(xa_ref_low(head(mark)), "refine"))
            at1 = xa_avl_put(nm, cons((tail(mark) if al_truthy(refp) else None), nth(4, m)), at)
            ctgt = (None if al_truthy(refp) else (nth(1, mark) if (not (mark is None)) else xa_ref_plain_ctr_target(nth(4, m))))
            return xa_ref_foreign_raw(tail(ifm), at1, (ct if (ctgt is None) else xa_avl_put(nm, ctgt, ct)))
        else:
            return xa_ref_foreign_raw(tail(ifm), at, ct)

# Container-alias table target an UNMARKED foreign alias contributes: its target when it is an alias name, a
# nullable, container or record form carrying no inline refinement spec (an interface written before a sibling's
# refined element alias was known keeps that name, so the importer still resolves it); else nil.
def xa_ref_plain_ctr_target(tgt):
    if (symbolp(tgt) and (not (tgt is None)) and (not al_eq(tgt, True))):
        return tgt
    elif ((xa_ref_mark_top_type_p(tgt) is None) or
        al_truthy(xa_ref_ctr_scan_p(tgt)) or
        al_truthy(xa_rec_ref_scan_p(tgt))):
        return None
    elif (xa_ref_mark_clean_p([tgt], 0) is None):
        return None
    else:
        return tgt

# Base-first refinement levels of foreign alias `nm`: its own serialized levels after those of the foreign alias
# its target names, followed through plain and refined foreign aliases alike (an interface written before its
# siblings were known keeps a chained base unexpanded); a cycle stops the walk for the alias validator to reject.
def xa_ref_foreign_resolve(nm, at, seen, acc):
    e = xa_sb_get_val(nm, at)
    if ((e is None) or (not (xa_sb_has_p(nm, seen) is None))):
        return acc
    else:
        acc1 = xa_append_fast(head(e), acc)
        tg = tail(e)
        if (symbolp(tg) and (not (tg is None))):
            return xa_ref_foreign_resolve(xa_ref_low(tg), at, xa_avl_put(nm, True, seen), acc1)
        else:
            return acc1

# Resolved foreign levels table over every name of the raw alias table, keeping the refined ones.
def xa_ref_foreign_levels(names, at, acc):
    if (names is None):
        return acc
    else:
        lvs = xa_ref_foreign_resolve(head(names), at, None, None)
        return xa_ref_foreign_levels(tail(names), at, (acc if (lvs is None) else xa_avl_put(head(names), lvs, acc)))

# Foreign refinement tables `(levels-table . container-table)` seeded from the sibling interface metas `ifm`,
# validating every serialized mark; nil tables when no sibling publishes a refinement.
def xa_ref_foreign_tabs(ifm, lt, ct):
    raw = xa_ref_foreign_raw(ifm, None, ct)
    at = head(raw)
    return cons(
        (lt if (at is None) else xa_ref_foreign_levels(xa_avl_keys_stk([at], None), at, lt)),
        tail(raw)
    )

# Copies every foreign alias's levels into the resolved table unless the unit resolved that name itself.
def xa_ref_add_foreign(names, lt, rtab):
    if (names is None):
        return rtab
    else:
        return xa_ref_add_foreign(tail(names), lt, (
            xa_avl_put(head(names), xa_sb_get_val(head(names), lt), rtab)
            if (xa_sb_has_p(head(names), rtab) is None)
            else rtab
        ))

# Foreign container-alias table entries (every non-record target of the foreign table `ct`).
def xa_ref_foreign_ctr_aliases(ct, tnames):
    return xa_ref_foreign_split(xa_avl_keys_stk([ct], None), ct, None, tnames, None)

# Record alias table seeded with the record-form targets of the foreign table `ct`.
def xa_ref_foreign_rec_aliases(ct, ratab):
    return xa_ref_foreign_split(xa_avl_keys_stk([ct], None), ct, True, None, ratab)

# Worker of the two foreign splits: copies the record-form targets when `rec-p`, every other accepted target
# otherwise, keeping an entry the unit already declares.
def xa_ref_foreign_split(names, ct, rec_p, tnames, acc):
    if (names is None):
        return acc
    else:
        tg = xa_sb_get_val(head(names), ct)
        isrec = xa_rec_type_p(tg)
        take = (
            (
                isrec
                if al_truthy(rec_p)
                else (xa_ref_talias_target_p(tg, tnames) if (isrec is None) else None)
            )
            if (xa_sb_has_p(head(names), acc) is None)
            else None
        )
        return xa_ref_foreign_split(tail(names), ct, rec_p, tnames, (xa_avl_put(head(names), tg, acc) if al_truthy(take) else acc))

# Builds `(rtab tnames)` for a unit seeded with the foreign tables `ft`: local refined aliases (a local alias whose
# chain reaches a foreign refined alias inherits its levels), foreign refined aliases, record aliases, and local
# plus foreign container aliases.
def xa_ref_build_tabs(forms, ft):
    tnames = xa_ref_collect_tnames(forms, None)
    col = xa_ref_collect_refs(forms, tnames, None, None, None)
    lt = head(ft)
    tab = (nth(0, col) if (lt is None) else xa_avl_put(" ?foreign", lt, nth(0, col)))
    rtab00 = xa_ref_resolve_all(nth(2, col), tab, nth(1, col), None)
    rtab0 = (rtab00 if (lt is None) else xa_ref_add_foreign(xa_avl_keys_stk([lt], None), lt, rtab00))
    ratab = xa_ref_foreign_rec_aliases(tail(ft), xa_rec_collect_aliases(forms, None))
    ctab0 = xa_ref_collect_ctr_aliases(forms, tnames, xa_ref_foreign_ctr_aliases(tail(ft), tnames))
    ctab = (None if (ctab0 is None) else xa_ref_ctr_prune(xa_avl_keys_stk([ctab0], None), ctab0, None))
    rtab1 = (rtab0 if (ratab is None) else xa_avl_put(" ?recalias", ratab, rtab0))
    rtab = (rtab1 if (ctab is None) else xa_avl_put(" ?ctralias", ctab, rtab1))
    _self = xa_ref_chk_no_self(nth(2, col), rtab)
    _tfv = xa_ref_fv_chk_type_forms(forms, tnames)
    return [rtab, tnames]

# Runs the free-variable check over the inline refinement specs nested inside every compound `(type Name T)` target
# (container elements, `(? ...)`, record fields): an alias is expanded at every use site, so such a predicate may
# name only its own binder and functions, exactly like a top-level refined alias.
def xa_ref_fv_chk_type_forms(forms, tnames):
    if (forms is None):
        return True
    elif (pairp(head(forms)) and
        symbolp(head(head(forms))) and
        al_equal(xa_ref_low(head(head(forms))), "type") and
        al_truthy(xa_proper_list_p(head(forms))) and
        al_equal(xa_list_len(head(forms)), 3) and
        pairp(nth(2, head(forms))) and
        (not al_equal(xa_ref_spec_kind(nth(2, head(forms)), tnames, None), 2))):
        _c = xa_ref_fv_chk_type([nth(2, head(forms))], tnames, ("type " + str(nth(1, head(forms)))), 0)
        return xa_ref_fv_chk_type_forms(tail(forms), tnames)
    else:
        return xa_ref_fv_chk_type_forms(tail(forms), tnames)

# Worklist worker of `xa-ref-fv-chk-type-forms` over one target's type nodes, bounded by a node budget.
def xa_ref_fv_chk_type(stk, tnames, ctx, n):
    if ((stk is None) or (n > 4096)):
        return True
    else:
        x = head(stk)
        rem = tail(stk)
        if ((xa_proper_list_p(x) if pairp(x) else None) is None):
            return xa_ref_fv_chk_type(rem, tnames, ctx, (n + 1))
        elif (not (xa_ref_ctr_parts(x, tnames) is None)):
            return xa_ref_fv_chk_type(xa_append_fast(tail(x), rem), tnames, ctx, (n + 1))
        elif (al_equal(xa_list_len(x), 2) and al_truthy(xa_rec_sym_is_p(head(x), "?"))):
            return xa_ref_fv_chk_type(cons(nth(1, x), rem), tnames, ctx, (n + 1))
        elif al_truthy(xa_rec_type_p(x)):
            return xa_ref_fv_chk_type(xa_rec_ref_scan_items(tail(x), rem), tnames, ctx, (n + 1))
        elif al_equal(xa_ref_spec_kind(x, tnames, None), 2):
            _f = xa_ref_fv_chk_preds(tail(tail(x)), nth(1, x), ctx)
            return xa_ref_fv_chk_type(rem, tnames, ctx, (n + 1))
        else:
            return xa_ref_fv_chk_type(rem, tnames, ctx, (n + 1))

# Slot-5 mark the unit publishes for its own alias `nm`: `(refine lv ...)` when it resolves to refinement levels
# (refined, chained, or a plain alias of a refined one), `(ctr T)` with `T` the raw container (or `(? container)`)
# a container-alias chain ends at, or the raw record form of a record alias, when it carries a refinement; else nil.
def xa_ref_own_mark(nm, rtab, tnames):
    lvs = xa_sb_get_val(nm, rtab)
    ctgt = xa_sb_get_val(nm, xa_sb_get_val(" ?ctralias", rtab))
    cfin = (None if (ctgt is None) else xa_ref_ctr_final_form(ctgt, rtab))
    rtgt = xa_rec_refine_target(string_to_symbol(nm), xa_sb_get_val(" ?recalias", rtab))
    if (not (lvs is None)):
        return cons(sym("refine"), lvs)
    elif ((not (cfin is None)) and
        (not al_equal(head(xa_ref_ctr_parts(head(xa_ref_unwrap_opt(cfin, 0)), tnames)), "uniq")) and
        (not (xa_ref_type_pred(cfin, sym("__xa_re"), rtab, tnames, None, ("type " + nm)) is None))):
        return [sym("ctr"), cfin]
    elif ((not (rtgt is None)) and
        (not (xa_rec_refine_pred(
            rtgt,
            sym("__xa_re"),
            rtab,
            tnames,
            None,
            ("type " + nm),
            xa_sb_get_val(" ?recalias", rtab)
        ) is None))):
        return [sym("ctr"), rtgt]
    else:
        return None

# Raw form a container-alias chain ends at, keeping one `(? ...)` wrapper when any link is nullable: the container
# form, `(? container)` or `(? Name)` (a nullable refined alias) a `(ctr T)` mark publishes, or nil otherwise.
def xa_ref_ctr_final_form(tgt, rtab):
    fin = xa_ref_ctab_final(tgt, rtab, 0)
    opt = xa_ref_ctab_opt_p(tgt, rtab, 0)
    if (al_truthy(opt) and symbolp(fin) and (not (fin is None))):
        return [sym("?"), fin]
    elif (xa_ref_ctr_parts(fin, None) is None):
        return None
    elif al_truthy(opt):
        return [sym("?"), fin]
    else:
        return fin

# True when some link of a container-alias chain from `t0` is a nullable `(? ...)`.
def xa_ref_ctab_opt_p(t0, rtab, n):
    if (n > 32):
        return None
    elif (tail(xa_ref_unwrap_opt(t0, 0)) > 0):
        return True
    elif (symbolp(t0) and (not (t0 is None))):
        tgt = xa_sb_get_val(xa_ref_low(t0), xa_sb_get_val(" ?ctralias", rtab))
        if (tgt is None):
            return None
        else:
            return xa_ref_ctab_opt_p(tgt, rtab, (n + 1))
    else:
        return None

# Marks of the unit's own `(type Name ...)` aliases as a table name -> mark, read from the RAW forms (the
# desugaring rewrites refined aliases into plain ones) under the foreign tables of `ifm`.
def xa_ref_export_marks(forms0, ifm):
    ft = xa_ref_foreign_tabs(ifm, None, None)
    if ((head(ft) is None) and
        (tail(ft) is None) and
        (xa_ref_needs_top_p(forms0) is None) and
        (xa_ref_collect_ctr_aliases(forms0, None, None) is None)):
        return None
    else:
        bt = xa_ref_build_tabs(forms0, ft)
        return xa_ref_export_loop(forms0, nth(0, bt), nth(1, bt), None)

# Worker of `xa-ref-export-marks`.
def xa_ref_export_loop(forms, rtab, tnames, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(xa_ref_low(head(f)), "type") and
            al_truthy(xa_proper_list_p(f)) and
            al_equal(xa_list_len(f), 3)):
            nm = string_downcase(nth(0, xa_parse_type_hdr(nth(1, f), "Type error")))
            mk = xa_ref_own_mark(nm, rtab, tnames)
            return xa_ref_export_loop(tail(forms), rtab, tnames, (acc if (mk is None) else xa_avl_put(nm, mk, acc)))
        else:
            return xa_ref_export_loop(tail(forms), rtab, tnames, acc)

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
# returning `(params . guards)`. The reserved element binder of a generated element-check lambda is kept as is:
# its predicate is the lambda's whole body already.
def xa_ref_lam_params(ps, rtab, tnames, pacc, gacc):
    if (ps is None):
        return cons(reverse(pacc), reverse(gacc))
    elif (pairp(ps) is None):
        return cons(xa_rev_prepend(pacc, ps), reverse(gacc))
    elif (pairp(head(ps)) and al_eq(head(head(ps)), xa_ref_el_var())):
        return xa_ref_lam_params(tail(ps), rtab, tnames, cons(head(ps), pacc), gacc)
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
# reads, it accepts the two-element `(T pred)` form a `def` return already accepts (`T` a refined alias, a
# container alias or a refined container), so
# `-> (Port (>= result 80))` enforces the alias range and the inline bound together instead of dropping
# both. The inline predicate names its value `result`, exactly as on a `def`.
def xa_ref_lam_ret_pred(rawret, rtab, tnames):
    r = xa_ref_type_pred(rawret, sym("__xa_lrr"), rtab, tnames, None, "lambda")
    if (not (r is None)):
        return r
    elif ((
        (
            (al_equal(xa_list_len(rawret), 2) and al_bool((not (head(rawret) is None))))
            if al_truthy(xa_proper_list_p(rawret))
            else None
        )
        if pairp(rawret)
        else None
    ) is None):
        return None
    else:
        r2 = xa_ref_type_pred(head(rawret), sym("__xa_lrr"), rtab, tnames, None, "lambda")
        if (r2 is None):
            return None
        else:
            return cons(
                head(r2),
                xa_ref_conj(tail(r2), xa_ref_bind_pred(nth(1, rawret), sym("result"), sym("__xa_lrr")))
            )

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

# True when `ty` could be a refinement spec `(Base b pred ...)` (never false-negative: matches every form for which
# `xa-ref-spec-kind` returns 1 or 2, while rejecting plain compound types like `(map K V)`, `(pair A B)` and `(fn ...)`).
def xa_ref_spec_maybe_p(ty):
    return (
        (
            (
                (
                    (
                        (
                            xa_ref_preds_shape_p(tail(tail(ty)))
                            if al_truthy((
                                lambda s:
                                    (
                                        al_bool((al_len(s) > 0)) and
                                        (al_bool((not al_equal(al_at(s, 0), 33))) and al_bool((xa_ref_param_head_p(s) is None)))
                                    )
                            )(xa_ref_low(head(ty))))
                            else None
                        )
                        if (not (head(ty) is None))
                        else None
                    )
                    if symbolp(head(ty))
                    else None
                )
                if (xa_list_len(ty) >= 3)
                else None
            )
            if al_truthy(xa_proper_list_p(ty))
            else None
        )
        if pairp(ty)
        else None
    )

# Explicit-stack check: true when any type on `stk` may hold an inline refinement spec (directly, inside `values`,
# `?`, `or`, a record field or a container element). Conservatively returns `t` if the node budget is exceeded.
def xa_ref_ty_refined_loop(stk, n):
    if (stk is None):
        return None
    elif (n > 4096):
        return True
    else:
        ty = head(stk)
        rem = tail(stk)
        if (not (pairp(ty) and al_truthy(xa_proper_list_p(ty)))):
            return xa_ref_ty_refined_loop(rem, (n + 1))
        elif al_truthy(xa_ref_spec_maybe_p(ty)):
            return True
        elif (symbolp(head(ty)) and al_truthy(xa_str_in(xa_ref_low(head(ty)), "values", "or", "?"))):
            return xa_ref_ty_refined_loop(xa_append_fast(tail(ty), rem), (n + 1))
        elif (al_truthy(xa_rec_ref_scan_p(ty)) or al_truthy(xa_ref_ctr_scan_p(ty))):
            return True
        else:
            return xa_ref_ty_refined_loop(rem, (n + 1))

# True when raw type `ty` may hold an inline refinement spec at any depth.
def xa_ref_ty_refined_p(ty):
    return (xa_ref_ty_refined_loop([ty], 0) if pairp(ty) else None)

# True when any binder spec of `ps` nests an inline refinement spec, the shallow signal that makes a unit
# without refined aliases still need the pass.
def xa_ref_binders_refined_p(ps):
    if (pairp(ps) is None):
        return None
    elif (pairp(head(ps)) and pairp(tail(head(ps))) and al_truthy(xa_ref_ty_refined_p(nth(1, head(ps))))):
        return True
    else:
        return xa_ref_binders_refined_p(tail(ps))

# True when a `lambda` parameter list carries refinement syntax: a nested inline spec on a binder type or an
# inline predicate written directly on the binder (`(x Port (> x 1023))`, `(x i64 strict)`).
def xa_ref_lam_binders_need_p(ps):
    if (pairp(ps) is None):
        return None
    elif (pairp(head(ps)) and
        al_truthy(xa_proper_list_p(head(ps))) and
        al_equal(xa_list_len(head(ps)), 3) and
        symbolp(head(head(ps)))):
        return True
    elif al_truthy(xa_ref_binders_refined_p([head(ps)])):
        return True
    else:
        return xa_ref_lam_binders_need_p(tail(ps))

# Shape view of a `lambda` parameter list for the pre-macro check: an inline predicate written directly on a
# binder (`(x T pred)`) is dropped so the binder is checked like `(x T)`; the refinement pass rewrites the
# predicate into the lambda's always-on entry check later. Every other entry, and an improper tail, is kept.
def xa_ref_lam_strip_preds(ps):
    return xa_ref_lam_strip_loop(ps, None)

# Worker of `xa-ref-lam-strip-preds`.
def xa_ref_lam_strip_loop(ps, acc):
    if (ps is None):
        return reverse(acc)
    elif (pairp(ps) is None):
        return xa_rev_prepend(acc, ps)
    elif (pairp(head(ps)) and
        al_truthy(xa_proper_list_p(head(ps))) and
        al_equal(xa_list_len(head(ps)), 3) and
        symbolp(head(head(ps)))):
        return xa_ref_lam_strip_loop(tail(ps), cons([head(head(ps)), nth(1, head(ps))], acc))
    else:
        return xa_ref_lam_strip_loop(tail(ps), cons(head(ps), acc))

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
    return (xa_ref_ty_refined_p(nth(1, sig)) if al_truthy(nth(0, sig)) else None)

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
                al_truthy(xa_ref_ty_refined_p(nth(2, f)))):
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

# True when a `let` / `let*` / `par-let` binding list has a typed binder `((x T) init)` whose type nests an inline
# refinement spec (directly, in a record field or in a container element).
def xa_ref_let_bnds_refined_p(bs):
    if (pairp(bs) is None):
        return None
    elif (pairp(head(bs)) and
        al_truthy(xa_proper_list_p(head(bs))) and
        al_equal(xa_list_len(head(bs)), 2) and
        pairp(head(head(bs))) and
        symbolp(head(head(head(bs)))) and
        al_truthy(xa_ref_binders_refined_p([head(head(bs))]))):
        return True
    else:
        return xa_ref_let_bnds_refined_p(tail(bs))

# True when string `s` contains an ASCII uppercase letter from index `i` onward.
def xa_ref_has_upper_p(s, i, n):
    if (i >= n):
        return None
    elif al_truthy((lambda c: (al_bool((c >= 65)) and al_bool((c <= 90))))(al_at(s, i))):
        return True
    else:
        return xa_ref_has_upper_p(s, al_wrap((i + 1)), n)

# Classifies a form head symbol for `xa-ref-lam-refined-p` without allocating on common lowercase symbols:
# 1 quote/quasiquote, 2 lambda, 3 let/let*/par-let, 4 bind/mv-let, 0 other.
def xa_ref_lam_head_kind(c):
    if ((c is None) or (not symbolp(c))):
        return 0
    elif (al_eq(c, sym("quote")) or al_eq(c, sym("quasiquote"))):
        return 1
    elif al_eq(c, sym("lambda")):
        return 2
    elif (al_eq(c, sym("let")) or al_eq(c, sym("let*")) or al_eq(c, sym("par-let"))):
        return 3
    elif (al_eq(c, sym("bind")) or al_eq(c, sym("mv-let"))):
        return 4
    else:
        s = str(c)
        n = al_len(s)
        if ((n >= 3) and (n <= 10) and al_truthy(xa_ref_has_upper_p(s, 0, n))):
            hs = string_downcase(s)
            if al_truthy(xa_str_in(hs, "quote", "quasiquote")):
                return 1
            elif al_equal(hs, "lambda"):
                return 2
            elif al_truthy(xa_str_in(hs, "let", "let*", "par-let")):
                return 3
            elif al_truthy(xa_str_in(hs, "bind", "mv-let")):
                return 4
            else:
                return 0
        else:
            return 0

# Pushes every compound element (and improper pair tail) of list spine `xs` onto `rem`, never treating spine tails
# as form heads.
def xa_ref_lam_push_spine(xs, rem):
    if (xs is None):
        return rem
    elif (not pairp(xs)):
        return rem
    elif pairp(head(xs)):
        return xa_ref_lam_push_spine(tail(xs), cons(head(xs), rem))
    else:
        return xa_ref_lam_push_spine(tail(xs), rem)

# True when some `lambda` ANYWHERE in the unit carries an inline refinement, on a parameter or on its `->`
# return, or some typed `let` / `bind` binder carries one. A unit whose top level declares no refined alias, struct, ADT or definition can still write one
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
        hk = xa_ref_lam_head_kind(head(x))
        if al_num_eq(hk, 1):
            return xa_ref_lam_refined_p(rem)
        elif (al_num_eq(hk, 2) and
            pairp(tail(x)) and
            pairp(tail(tail(x))) and
            al_truthy(xa_ref_lam_plist_p(nth(1, x))) and
            (al_truthy(xa_ref_lam_binders_need_p(nth(1, x))) or
                al_truthy(xa_ref_ret_refined_p(tail(tail(x)))))):
            return True
        elif (al_num_eq(hk, 3) and
            pairp(tail(x)) and
            pairp(tail(tail(x))) and
            al_truthy(xa_ref_let_bnds_refined_p(nth(1, x)))):
            return True
        elif (al_num_eq(hk, 4) and
            pairp(tail(x)) and
            pairp(tail(tail(x))) and
            pairp(tail(tail(tail(x)))) and
            al_truthy(xa_ref_binders_refined_p(nth(1, x)))):
            return True
        else:
            rem1 = xa_ref_lam_push_spine(tail(x), rem)
            return xa_ref_lam_refined_p((cons(head(x), rem1) if pairp(head(x)) else rem1))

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
    wbody = xa_ref_wr_body(nth(4, sig), nth(2, f), rtab, tnames, tpset, ctx)
    body = (xa_append_fast(tail(vr), wbody) if (al_truthy(isvals) and (not (tail(vr) is None))) else (cons([sym("ensures"), nth(1, nr)], wbody) if al_truthy(refined) else wbody))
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
    return xa_ref_desugar_if(forms, None)

# `xa-ref-desugar` seeded with the sibling interface metas `ifm`, so an alias refined in another compilation unit
# keeps its predicate here; a unit with foreign refinement marks always runs the pass, which also validates them.
def xa_ref_desugar_if(forms, ifm):
    ft = xa_ref_foreign_tabs(ifm, None, None)
    if ((head(ft) is None) and (tail(ft) is None) and (xa_ref_needs_p(forms) is None)):
        return forms
    else:
        bt = xa_ref_build_tabs(forms, ft)
        top = xa_ref_rw_top(forms, nth(0, bt), nth(1, bt), None)
        return xa_mpat_ref_mark(
            xa_ref_ctr_add_helpers(xa_ref_rw_lams(top, nth(0, bt), nth(1, bt), None)),
            nth(0, bt)
        )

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

# Fast pre-scan checking whether an expression tree contains any `__xa_contract_assert` or `__xa_contract_check` marker.
def xa_ref_has_assert_p(stk):
    if (stk is None):
        return None
    elif (pairp(head(stk)) is None):
        return xa_ref_has_assert_p(tail(stk))
    else:
        x = head(stk)
        rem = tail(stk)
        hd = head(x)
        if (al_eq(hd, sym("quote")) or al_eq(hd, sym("quasiquote"))):
            return xa_ref_has_assert_p(rem)
        elif (al_eq(hd, sym("__xa_contract_assert")) or al_eq(hd, sym("__xa_contract_check"))):
            return True
        elif (symbolp(hd) and (not (hd is None)) and al_num_eq(xa_ref_lam_head_kind(hd), 1)):
            return xa_ref_has_assert_p(rem)
        else:
            rem1 = xa_ref_lam_push_spine(tail(x), rem)
            return xa_ref_has_assert_p((cons(hd, rem1) if pairp(hd) else rem1))

# Explicit-stack post-order walk lowering every `(__xa_contract_assert pred msg)` marker to an active
# `(if pred nil (__xa_contract_fail msg))` check when `check-p` is non-nil, or erasing it to `nil` otherwise, and
# every `__xa_contract_check` write-check marker through `xa-ref-lower-check`.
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
            out = ((
                [sym("if"), nth(1, node), None, [sym("__xa_contract_fail"), nth(2, node)]]
                if al_truthy(check_p)
                else None
            ) if (symbolp(head(node)) and
                al_equal(str(head(node)), "__xa_contract_assert") and
                pairp(tail(node)) and
                pairp(tail(tail(node)))) else (xa_ref_lower_check(node, check_p) if (symbolp(head(node)) and
                al_equal(str(head(node)), "__xa_contract_check") and
                al_truthy(xa_proper_list_p(node)) and
                al_equal(xa_list_len(node), 5)) else node))
            return xa_ref_lower_assert_cont(out, check_p, rem)

# Lowers one `(__xa_contract_check expr var pred msg)` write-check marker: under `--check-contracts` the value is
# bound once to `var` and returned only when `pred` holds, otherwise the marker erases to `expr` itself.
def xa_ref_lower_check(node, check_p):
    if al_truthy(check_p):
        return [
            sym("let"),
            [[nth(2, node), nth(1, node)]],
            [sym("if"), nth(3, node), nth(2, node), [sym("__xa_contract_fail"), nth(4, node)]]
        ]
    else:
        return nth(1, node)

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

