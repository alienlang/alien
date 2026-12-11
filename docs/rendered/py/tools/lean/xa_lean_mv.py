# [Alien pure view (python) | 46 fns, 0 structs | 1 effectful]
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

# Lowercased name of a non-nil symbol, or "" for anything else.
# local
def xal_mv_nm(x) -> str:
    if (symbolp(x) and (not (x is None))):
        return string_downcase(str(x))
    else:
        return ""

# True when a symbol spells the reserved boxing prefix in any letter case.
# local
def xal_mv_reserved_p(x) -> bool:
    s = xal_mv_nm(x)
    return al_or(xal_str_starts_with_p(s, "xal-mv"), lambda: xal_str_starts_with_p(s, "xalmv"))

# Worklist scan of every atom (quoted data included) for a reserved boxing name.
# local
def xal_mv_any_reserved(stk) -> bool:
    if (stk is None):
        return None
    elif pairp(head(stk)):
        return xal_mv_any_reserved(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))))
    elif vecp(head(stk)):
        return xal_mv_any_reserved(append(xal_vec_to_list(head(stk)), tail(stk)))
    elif al_truthy(xal_mv_reserved_p(head(stk))):
        return True
    else:
        return xal_mv_any_reserved(tail(stk))

# Counts every occurrence, in any letter case, of each lowercased symbol name across the whole program.
# local
def xal_mv_count_syms(stk, acc):
    if (stk is None):
        return acc
    elif pairp(head(stk)):
        return xal_mv_count_syms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)
    elif vecp(head(stk)):
        return xal_mv_count_syms(append(xal_vec_to_list(head(stk)), tail(stk)), acc)
    elif (symbolp(head(stk)) and (not (head(stk) is None))):
        k = xal_mv_nm(head(stk))
        return xal_mv_count_syms(tail(stk), map_put(acc, k, al_wrap((1 + al_map_get_or(acc, k, 0)))))
    else:
        return xal_mv_count_syms(tail(stk), acc)

# Component types of a homogeneous fixnum product with at least two slots, or nil.
# local
def xal_mv_ret_types(ty):
    if (pairp(ty) and
        al_equal(xal_mv_nm(head(ty)), "values") and
        al_truthy(xal_proper_list_p(ty)) and
        (xal_proper_list_len(tail(ty)) >= 2) and
        (xal_proper_list_len(tail(ty)) <= 8) and
        al_truthy(xal_mv_all_i64_p(tail(ty)))):
        return tail(ty)
    else:
        return None

# Keep the boxing bridge limited to the fixnum ABI used for limb arithmetic.
# local
def xal_mv_all_i64_p(tys) -> bool:
    return (
        True
        if (tys is None)
        else (xal_mv_all_i64_p(tail(tys)) if al_eq(head(tys), sym("i64")) else None)
    )

# Do not box before declarations that can change name resolution or produce more code.
# local
def xal_mv_expanded_top_p(forms) -> bool:
    return (
        True
        if (forms is None)
        else (
            (
                xal_mv_expanded_top_p(tail(forms))
                if (al_eq(head(head(forms)), sym("def")) or al_eq(head(head(forms)), sym("def-")))
                else None
            )
            if pairp(head(forms))
            else None
        )
    )

# Candidate shape `(def|def- name params -> (values ...) body)`: returns `(name . types)` or nil.
# local
def xal_mv_candidate(f):
    if (pairp(f) and
        al_truthy(xal_proper_list_p(f)) and
        al_num_eq(xal_proper_list_len(f), 6) and
        (al_eq(head(f), sym("def")) or al_eq(head(f), sym("def-"))) and
        symbolp(nth(1, f)) and
        (not (nth(1, f) is None)) and
        al_equal(xal_mv_nm(nth(3, f)), "->")):
        tys = xal_mv_ret_types(nth(4, f))
        if (tys is None):
            return None
        else:
            return cons(nth(1, f), tys)
    else:
        return None

# Counts the top-level definitions of each lowercased name.
# local
def xal_mv_def_counts(forms, acc):
    if (forms is None):
        return acc
    else:
        nm = xal_roots_def_name(head(forms))
        return xal_mv_def_counts(tail(forms), (acc if (nm is None) else xal_mv_hit(acc, nm)))

# Initial candidate map: lowercased name -> component types, for names defined exactly once.
# local
def xal_mv_candidates(forms, defs, acc):
    if (forms is None):
        return acc
    else:
        c = xal_mv_candidate(head(forms))
        return xal_mv_candidates(tail(forms), defs, (
            map_put(acc, xal_mv_nm(head(c)), tail(c))
            if ((not (c is None)) and al_num_eq(al_map_get_or(defs, xal_mv_nm(head(c)), 0), 1))
            else acc
        ))

# Whether symbol x names a member of the candidate map s.
# local
def xal_mv_mem(s, x):
    return (symbolp(x) and (al_bool((not (x is None))) and al_bool((xal_mv_nm(x) in s))))

# Body forms of a let-like form after its header (or nil when malformed).
# local
def xal_mv_tail_of(e, skip):
    if (al_truthy(xal_proper_list_p(e)) and (xal_proper_list_len(e) > skip)):
        return xal_mv_drop(skip, e)
    else:
        return None

# Drops the first n elements of a list.
# local
def xal_mv_drop(n, xs):
    if ((n <= 0) or (not pairp(xs))):
        return xs
    else:
        return xal_mv_drop(al_wrap((n - 1)), tail(xs))

# Last element of a non-empty list.
# local
def xal_mv_last(xs):
    if pairp(tail(xs)):
        return xal_mv_last(tail(xs))
    else:
        return head(xs)

# True when e, in tail position of a boxed definition with types tys, always yields the n boxed values.
# local
def xal_mv_tail_ok(e, s, tys):
    if (not (pairp(e) and al_truthy(xal_proper_list_p(e)))):
        return None
    else:
        h = xal_mv_nm(head(e))
        if al_equal(h, "values"):
            return al_bool(al_num_eq(xal_proper_list_len(tail(e)), xal_proper_list_len(tys)))
        elif al_truthy(xal_mv_mem(s, head(e))):
            return al_equal(s.get(xal_mv_nm(head(e))), tys)
        elif al_equal(h, "if"):
            return (
                (xal_mv_tail_ok(nth(3, e), s, tys) if al_truthy(xal_mv_tail_ok(nth(2, e), s, tys)) else None)
                if al_num_eq(xal_proper_list_len(e), 4)
                else None
            )
        elif al_equal(h, "cond"):
            return xal_mv_cond_ok(tail(e), s, tys)
        elif (al_equal(h, "let") or al_equal(h, "let*")):
            return xal_mv_last_ok(xal_mv_tail_of(e, 2), s, tys)
        elif (al_equal(h, "bind") or al_equal(h, "mv-let")):
            return xal_mv_last_ok(xal_mv_tail_of(e, 3), s, tys)
        elif al_equal(h, "progn"):
            return xal_mv_last_ok(tail(e), s, tys)
        else:
            return None

# The last form of a non-empty body is tail-ok.
# local
def xal_mv_last_ok(body, s, tys):
    return (xal_mv_tail_ok(xal_mv_last(body), s, tys) if pairp(body) else None)

# Every cond clause has a body whose last form is tail-ok and the final clause is an `else` / `t` default.
# local
def xal_mv_cond_ok(cls, s, tys):
    if (not pairp(cls)):
        return None
    elif (not (pairp(head(cls)) and al_truthy(xal_proper_list_p(head(cls))) and pairp(tail(head(cls))))):
        return None
    elif (not al_truthy(xal_mv_last_ok(tail(head(cls)), s, tys))):
        return None
    elif (tail(cls) is None):
        return (al_eq(head(head(cls)), True) or al_equal(xal_mv_nm(head(head(cls))), "else"))
    else:
        return xal_mv_cond_ok(tail(cls), s, tys)

# Adds one recognized use of name x to the counter map.
# local
def xal_mv_hit(acc, x):
    k = xal_mv_nm(x)
    return map_put(acc, k, al_wrap((1 + al_map_get_or(acc, k, 0))))

# Walks a list of forms in non-tail position.
# local
def xal_mv_walk_all(es, s, own, acc):
    if (not pairp(es)):
        return acc
    else:
        return xal_mv_walk_all(tail(es), s, own, xal_mv_walk(head(es), s, own, None, acc))

# Walks a body: every form but the last in non-tail position, the last with the given tail flag.
# local
def xal_mv_walk_body(es, s, own, tail_2, acc):
    if (not pairp(es)):
        return acc
    elif (tail(es) is None):
        return xal_mv_walk(head(es), s, own, tail_2, acc)
    else:
        return xal_mv_walk_body(tail(es), s, own, tail_2, xal_mv_walk(head(es), s, own, None, acc))

# Walks the values of a let header in non-tail position.
# local
def xal_mv_walk_binds(bs, s, own, acc):
    if (not pairp(bs)):
        return acc
    else:
        return xal_mv_walk_binds(tail(bs), s, own, (
            xal_mv_walk(head(tail(head(bs))), s, own, None, acc)
            if (pairp(head(bs)) and pairp(tail(head(bs))))
            else acc
        ))

# Walks cond clauses: tests in non-tail position, clause bodies with the tail flag.
# local
def xal_mv_walk_cond(cls, s, own, tail_2, acc):
    if (not pairp(cls)):
        return acc
    else:
        return xal_mv_walk_cond(tail(cls), s, own, tail_2, (
            xal_mv_walk_body(tail(head(cls)), s, own, tail_2, xal_mv_walk(head(head(cls)), s, own, None, acc))
            if pairp(head(cls))
            else acc
        ))

# Only typed scalar binders are within the fixnum boxing bridge.
# local
def xal_mv_i64_binders_p(bs) -> bool:
    return (
        True
        if (bs is None)
        else (
            lambda b:
                (
                    (
                        (
                            (xal_mv_i64_binders_p(tail(bs)) if al_equal(tail(b), [sym("i64")]) else None)
                            if (not (head(b) is None))
                            else None
                        )
                        if symbolp(head(b))
                        else None
                    )
                    if pairp(b)
                    else None
                )
        )(head(bs))
    )

# A direct bind with an i64 binder for each boxed result, preserving its original annotation.
# local
def xal_mv_boxed_bind_p(e, s):
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_bool(al_num_eq(xal_proper_list_len(nth(1, e)), xal_proper_list_len(s.get(xal_mv_nm(head(nth(2, e)))))))
                                    if al_truthy(xal_mv_mem(s, head(nth(2, e))))
                                    else None
                                )
                                if al_truthy(xal_proper_list_p(nth(2, e)))
                                else None
                            )
                            if pairp(nth(2, e))
                            else None
                        )
                        if al_truthy(xal_mv_i64_binders_p(nth(1, e)))
                        else None
                    )
                    if al_truthy(xal_proper_list_p(nth(1, e)))
                    else None
                )
                if (al_eq(head(e), sym("bind")) or al_eq(head(e), sym("mv-let")))
                else None
            )
            if (xal_proper_list_len(e) >= 4)
            else None
        )
        if al_truthy(xal_proper_list_p(e))
        else None
    )

# Counts the recognized uses of boxed names in e (own: the types of the enclosing boxed definition, or nil).
# local
def xal_mv_walk(e, s, own, tail_2, acc):
    if (not pairp(e)):
        return acc
    else:
        h = head(e)
        if al_eq(h, sym("quote")):
            return acc
        elif (not al_truthy(xal_proper_list_p(e))):
            return xal_mv_walk_all([head(e), tail(e)], s, own, acc)
        elif al_truthy(xal_mv_boxed_bind_p(e, s)):
            return xal_mv_walk_body(xal_mv_drop(3, e), s, own, tail_2, xal_mv_walk_all(tail(nth(2, e)), s, own, xal_mv_hit(acc, head(nth(2, e)))))
        elif ((al_eq(h, sym("bind")) or al_eq(h, sym("mv-let"))) and (xal_proper_list_len(e) >= 4)):
            return xal_mv_walk_body(xal_mv_drop(3, e), s, own, tail_2, xal_mv_walk(nth(2, e), s, own, None, acc))
        elif ((al_eq(h, sym("let")) or al_eq(h, sym("let*"))) and (xal_proper_list_len(e) >= 3)):
            return xal_mv_walk_body(xal_mv_drop(2, e), s, own, tail_2, xal_mv_walk_binds(nth(1, e), s, own, acc))
        elif (al_eq(h, sym("if")) and al_num_eq(xal_proper_list_len(e), 4)):
            return xal_mv_walk(nth(3, e), s, own, tail_2, xal_mv_walk(nth(2, e), s, own, tail_2, xal_mv_walk(nth(1, e), s, own, None, acc)))
        elif al_eq(h, sym("cond")):
            return xal_mv_walk_cond(tail(e), s, own, tail_2, acc)
        elif al_eq(h, sym("progn")):
            return xal_mv_walk_body(tail(e), s, own, tail_2, acc)
        elif (al_truthy(tail_2) and
            (not (own is None)) and
            al_truthy(xal_mv_mem(s, h)) and
            al_equal(s.get(xal_mv_nm(h)), own)):
            return xal_mv_walk_all(tail(e), s, own, xal_mv_hit(acc, h))
        elif symbolp(h):
            return xal_mv_walk_all(tail(e), s, own, acc)
        else:
            return xal_mv_walk_all(e, s, own, acc)

# Counts recognized uses across all top-level definitions; the walk only enters the body of a definition.
# local
def xal_mv_walk_forms(forms, s, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        c = xal_mv_candidate(f)
        own = (tail(c) if ((not (c is None)) and al_truthy(xal_mv_mem(s, head(c)))) else None)
        acc2 = (
            (
                xal_mv_walk_all(tail(tail(f)), s, None, acc)
                if (own is None)
                else xal_mv_walk(nth(5, f), s, own, True, acc)
            )
            if (pairp(f) and al_truthy(xal_proper_list_p(f)) and (not (xal_roots_def_name(f) is None)))
            else xal_mv_walk_all([f], s, None, acc)
        )
        return xal_mv_walk_forms(tail(forms), s, acc2)

# Members whose body is tail-ok and whose every occurrence (beyond the defining name) is a recognized use.
# local
def xal_mv_keep(forms, s, counts, hits, acc):
    if (forms is None):
        return acc
    else:
        c = xal_mv_candidate(head(forms))
        k = ("" if (c is None) else xal_mv_nm(head(c)))
        ok = (
            (
                (
                    al_bool(al_num_eq(al_map_get_or(counts, k, 0), al_wrap((1 + al_map_get_or(hits, k, 0)))))
                    if al_truthy(xal_mv_tail_ok(nth(5, head(forms)), s, tail(c)))
                    else None
                )
                if (k in s)
                else None
            )
            if (not (c is None))
            else None
        )
        return xal_mv_keep(tail(forms), s, counts, hits, (map_put(acc, k, tail(c)) if al_truthy(ok) else acc))

# Shrinks the candidate set to its greatest fixed point.
# local
def xal_mv_fix(forms, s, counts):
    s2 = xal_mv_keep(forms, s, counts, xal_mv_walk_forms(forms, s, {}), {})
    if al_num_eq(al_len(map_keys(s2)), al_len(map_keys(s))):
        return s
    else:
        return xal_mv_fix(forms, s2, counts)

# Assigns one struct index per distinct component type list in source order: list of (types . index).
# local
def xal_mv_structs(forms, s, acc):
    if (forms is None):
        return reverse(acc)
    else:
        c = xal_mv_candidate(head(forms))
        tys = (tail(c) if ((not (c is None)) and al_truthy(xal_mv_mem(s, head(c)))) else None)
        return xal_mv_structs(tail(forms), s, (
            acc
            if ((tys is None) or (not (xal_mv_assoc(tys, acc) is None)))
            else cons(cons(tys, al_wrap((1 + al_len(acc)))), acc)
        ))

# Struct index of a component type list.
# local
def xal_mv_assoc(tys, tab):
    if (tab is None):
        return None
    elif al_equal(head(head(tab)), tys):
        return tail(head(tab))
    else:
        return xal_mv_assoc(tys, tail(tab))

# Generated symbols: struct name, constructor, accessor and the depth-indexed temporary.
# local
def xal_mv_sname(k):
    return string_to_symbol(("XalMv" + str(k)))

# local
def xal_mv_make(k):
    return string_to_symbol(("make-xalmv" + str(k)))

# local
def xal_mv_acc(k, i):
    return string_to_symbol(("xalmv" + str(k) + "-v" + str(i)))

# local
def xal_mv_tmp(d):
    return string_to_symbol(("xal-mv-t" + str(d)))

# `(struct XalMvK (v0 T1) ...)` declarations for the struct table.
# local
def xal_mv_struct_forms(tab, acc):
    if (tab is None):
        return reverse(acc)
    else:
        return xal_mv_struct_forms(tail(tab), cons(
            cons(sym("struct"), cons(xal_mv_sname(tail(head(tab))), xal_mv_fields(head(head(tab)), 0, None))),
            acc
        ))

# Field list `(v0 T1) (v1 T2) ...`.
# local
def xal_mv_fields(tys, i, acc):
    if (tys is None):
        return reverse(acc)
    else:
        return xal_mv_fields(tail(tys), al_wrap((i + 1)), cons([string_to_symbol(("v" + str(i))), head(tys)], acc))

# Accessor bindings for the binders of a rewritten bind, keeping each binder's type annotation.
# local
def xal_mv_acc_binds(bs, k, i, tmp, acc):
    if (bs is None):
        return reverse(acc)
    else:
        return xal_mv_acc_binds(tail(bs), k, al_wrap((i + 1)), tmp, cons([head(bs), [xal_mv_acc(k, i), tmp]], acc))

# Rewrites a list of forms in non-tail position.
# local
def xal_mv_rw_all(es, ctx, d):
    if (not pairp(es)):
        return es
    else:
        return cons(xal_mv_rw(head(es), ctx, None, d), xal_mv_rw_all(tail(es), ctx, d))

# Rewrites a body: the last form keeps the tail flag.
# local
def xal_mv_rw_body(es, ctx, tail_2, d):
    if (not pairp(es)):
        return es
    elif (tail(es) is None):
        return [xal_mv_rw(head(es), ctx, tail_2, d)]
    else:
        return cons(xal_mv_rw(head(es), ctx, None, d), xal_mv_rw_body(tail(es), ctx, tail_2, d))

# Rewrites the values of a let header.
# local
def xal_mv_rw_binds(bs, ctx, d):
    if (not pairp(bs)):
        return bs
    else:
        return cons(
            (
                [head(head(bs)), xal_mv_rw(head(tail(head(bs))), ctx, None, d)]
                if (pairp(head(bs)) and pairp(tail(head(bs))))
                else head(bs)
            ),
            xal_mv_rw_binds(tail(bs), ctx, d)
        )

# Rewrites cond clauses.
# local
def xal_mv_rw_cond(cls, ctx, tail_2, d):
    if (not pairp(cls)):
        return cls
    else:
        return cons(
            (
                cons(xal_mv_rw(head(head(cls)), ctx, None, d), xal_mv_rw_body(tail(head(cls)), ctx, tail_2, d))
                if pairp(head(cls))
                else head(cls)
            ),
            xal_mv_rw_cond(tail(cls), ctx, tail_2, d)
        )

# Rewrites a boxed bind to `(let (((tmp XalMvK) call)) (let* ((b (xalmvK-vi tmp)) ...) body ...))`.
# local
def xal_mv_rw_bind(e, ctx, tail_2, d):
    s = al_at(ctx, 0)
    k = xal_mv_assoc(s.get(xal_mv_nm(head(nth(2, e)))), al_at(ctx, 1))
    tmp = xal_mv_tmp(d)
    call = cons(head(nth(2, e)), xal_mv_rw_all(tail(nth(2, e)), ctx, d))
    return [
        sym("let"),
        [[[tmp, xal_mv_sname(k)], call]],
        cons(
            sym("let*"),
            cons(
                xal_mv_acc_binds(nth(1, e), k, 0, tmp, None),
                xal_mv_rw_body(xal_mv_drop(3, e), ctx, tail_2, al_wrap((d + 1)))
            )
        )
    ]

# Rewrites e; ctx is #(boxed-set struct-table own-index-or-nil), tail marks a boxed definition's tail position.
# local
def xal_mv_rw(e, ctx, tail_2, d):
    if (not (pairp(e) and al_truthy(xal_proper_list_p(e)))):
        return e
    else:
        h = head(e)
        if al_eq(h, sym("quote")):
            return e
        elif al_truthy(xal_mv_boxed_bind_p(e, al_at(ctx, 0))):
            return xal_mv_rw_bind(e, ctx, tail_2, d)
        elif ((al_eq(h, sym("bind")) or al_eq(h, sym("mv-let"))) and (xal_proper_list_len(e) >= 4)):
            return cons(
                h,
                cons(
                    nth(1, e),
                    cons(xal_mv_rw(nth(2, e), ctx, None, d), xal_mv_rw_body(xal_mv_drop(3, e), ctx, tail_2, d))
                )
            )
        elif ((al_eq(h, sym("let")) or al_eq(h, sym("let*"))) and (xal_proper_list_len(e) >= 3)):
            return cons(h, cons(xal_mv_rw_binds(nth(1, e), ctx, d), xal_mv_rw_body(xal_mv_drop(2, e), ctx, tail_2, d)))
        elif (al_eq(h, sym("if")) and al_num_eq(xal_proper_list_len(e), 4)):
            return [
                sym("if"),
                xal_mv_rw(nth(1, e), ctx, None, d),
                xal_mv_rw(nth(2, e), ctx, tail_2, d),
                xal_mv_rw(nth(3, e), ctx, tail_2, d)
            ]
        elif al_eq(h, sym("cond")):
            return cons(sym("cond"), xal_mv_rw_cond(tail(e), ctx, tail_2, d))
        elif al_eq(h, sym("progn")):
            return cons(sym("progn"), xal_mv_rw_body(tail(e), ctx, tail_2, d))
        elif (al_truthy(tail_2) and (not (al_at(ctx, 2) is None)) and al_equal(xal_mv_nm(h), "values")):
            return cons(xal_mv_make(al_at(ctx, 2)), xal_mv_rw_all(tail(e), ctx, d))
        elif symbolp(h):
            return cons(h, xal_mv_rw_all(tail(e), ctx, d))
        else:
            return xal_mv_rw_all(e, ctx, d)

# Rewrites one top-level form: boxed definitions get the struct return type and boxed tails.
# local
def xal_mv_rw_form(f, s, tab):
    c = xal_mv_candidate(f)
    k = (
        xal_mv_assoc(tail(c), tab)
        if ((not (c is None)) and al_truthy(xal_mv_mem(s, head(c))))
        else None
    )
    if (not (k is None)):
        return [
            nth(0, f),
            nth(1, f),
            nth(2, f),
            nth(3, f),
            xal_mv_sname(k),
            xal_mv_rw(nth(5, f), [s, tab, k], True, 0)
        ]
    elif (pairp(f) and al_truthy(xal_proper_list_p(f)) and (not (xal_roots_def_name(f) is None))):
        return cons(head(f), cons(head(tail(f)), xal_mv_rw_all(tail(tail(f)), [s, tab, None], 0)))
    else:
        return f

# Entry point: the boxed program, or forms unchanged when nothing qualifies or a reserved name is spelled.
def xal_mv_box_forms(forms):
    if ((not al_truthy(xal_proper_list_p(forms))) or
        (not al_truthy(xal_mv_expanded_top_p(forms))) or
        al_truthy(xal_mv_any_reserved([forms]))):
        return forms
    else:
        s0 = xal_mv_candidates(forms, xal_mv_def_counts(forms, {}), {})
        s = (s0 if (map_keys(s0) is None) else xal_mv_fix(forms, s0, xal_mv_count_syms([forms], {})))
        if (map_keys(s) is None):
            return forms
        else:
            tab = xal_mv_structs(forms, s, None)
            return append(xal_mv_struct_forms(tab, None), xal_list_map((lambda f: xal_mv_rw_form(f, s, tab)), forms))

# Check end-to-end lowering and parsing, including a rejected scalar use and a shadowed producer.
# !caps: !io
def xal_st_mv_boxing() -> bool:
    producer = [
        sym("def-"),
        sym("limb-pair"),
        [[sym("x"), sym("i64")]],
        sym("->"),
        [sym("values"), sym("i64"), sym("i64")],
        [sym("values"), sym("x"), [sym("fx+"), sym("x"), 1]]
    ]
    tailer = [
        sym("def-"),
        sym("limb-copy"),
        [[sym("x"), sym("i64")]],
        sym("->"),
        [sym("values"), sym("i64"), sym("i64")],
        [sym("limb-pair"), sym("x")]
    ]
    consumer = [
        sym("def"),
        sym("limb-sum"),
        [[sym("x"), sym("i64")]],
        sym("->"),
        sym("i64"),
        [
            sym("bind"),
            [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
            [sym("limb-copy"), sym("x")],
            [sym("fx+"), sym("a"), sym("b")]
        ]
    ]
    ok = [producer, tailer, consumer]
    scalar = [
        producer,
        [
            sym("def"),
            sym("limb-first"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("limb-pair"), sym("x")]
        ]
    ]
    shadow = [
        producer,
        [
            sym("def"),
            sym("limb-shadow"),
            [[sym("limb-pair"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("limb-pair")
        ]
    ]
    yes, code, _n, _lines = xal_translate_program_roots(ok, "BoxedLimbPair", None, None)
    bad, _msg, _n2, _lines2 = xal_translate_program_roots(scalar, "UnboxedLimbPair", None, None)
    pass_ = (
        (
            (al_bool((not al_truthy(bad))) and al_equal(xal_mv_box_forms(shadow), shadow))
            if al_truthy(xal_str_contains_p(code, "structure Xalmv1 where"))
            else None
        )
        if al_truthy(yes)
        else None
    )
    print((("[PASS]" if al_truthy(pass_) else "[FAIL]") + " fixnum product boxing: tail call, bind, scalar-use rejection and shadowing"))
    return pass_

