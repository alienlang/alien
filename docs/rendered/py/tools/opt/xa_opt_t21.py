# [Alien pure view (python) | 22 fns, 0 structs | 0 effectful]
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

# Recognize borrowed (&-prefixed) specialized typed-vector constructors eligible for a length slot.
def xao_t21_bor_typed_vec_ctor_p(s: str) -> bool:
    return (
        al_equal(s, "&i64-vec") or
        (
            al_equal(s, "&f64-vec") or
            (al_equal(s, "&f32-vec") or (al_equal(s, "&i32-vec") or al_equal(s, "&u8-vec")))
        )
    )

# Recognize any plain, unique (!), or borrowed (&) specialized packed vector constructor head.
def xao_t21_any_packed_vec_ctor_p(s: str) -> bool:
    return al_or(
        xao_typed_vec_ctor_p(s),
        lambda: al_or(xao_uniq_typed_vec_ctor_p(s), lambda: xao_t21_bor_typed_vec_ctor_p(s))
    )

# Check whether an integer stays within the intermediate normalization work budget [-2^30, 2^30].
# local
def xao_t21_work_ok_p(n: int) -> bool:
    return (al_bool((n >= -1073741824)) and al_bool((n <= 1073741824)))

# Check whether a final canonical constant or variable coefficient stays within [-1048576, 1048576].
# local
def xao_t21_canon_ok_p(n: int) -> bool:
    return (al_bool((n >= -1048576)) and al_bool((n <= 1048576)))

# Check whether an atom is an exact non-negative integer literal within the surface length bound 0..1048576.
# local
def xao_t21_lit_ok_p(x) -> bool:
    return (numberp(x) and (al_bool((not f64p(x))) and (al_bool((x >= 0)) and al_bool((x <= 1048576)))))

# Check whether a list head is one of the three linear length operators (+, -, *).
# local
def xao_t21_len_op_sym_p(hd) -> bool:
    return (
        (
            lambda s:
                (al_equal(s, "+") or (al_equal(s, "-") or al_equal(s, "*")))
        )(string_downcase(str(hd)))
        if al_truthy(xao_non_nil_sym_p(hd))
        else None
    )

# Combine two canonical variable-coefficient maps with sign `sgn` (+1 or -1), enforcing the intermediate
# coefficient bound and the 16-term work cap; returns `(ok . map)`.
# local
def xao_t21_merge_terms(ks: list[str], m1: dict[str, int], m2: dict[str, int], sgn: int) -> tuple[bool, Any]:
    if (ks is None):
        return cons(al_bool((al_len(m1) <= 16)), m1)
    else:
        k = head(ks)
        v2 = m2.get(k)
        v1 = al_map_get_or(m1, k, 0)
        nv = (v1 + (sgn * v2))
        if (not al_truthy(xao_t21_work_ok_p(nv))):
            return cons(None, None)
        else:
            next = (map_del(m1, k) if al_num_eq(nv, 0) else map_put(m1, k, nv))
            if (al_len(next) > 16):
                return cons(None, None)
            else:
                return xao_t21_merge_terms(tail(ks), next, m2, sgn)

# Scale every coefficient in `m` by non-negative literal `k`, enforcing the intermediate work bound.
# local
def xao_t21_scale_terms(ks: list[str], m: dict[str, int], k: int, acc: dict[str, int]) -> tuple[bool, Any]:
    if (ks is None):
        return cons(True, acc)
    else:
        nm = head(ks)
        nv = (m.get(nm) * k)
        if (not al_truthy(xao_t21_work_ok_p(nv))):
            return cons(None, None)
        else:
            return xao_t21_scale_terms(tail(ks), m, k, (acc if al_num_eq(nv, 0) else map_put(acc, nm, nv)))

# Add or subtract two canonical linear terms `(vec c0 terms)` with `sgn` (+1 or -1).
# local
def xao_t21_lin_combine(t1: list[Any], t2: list[Any], sgn: int):
    nc0 = (al_at(t1, 0) + (sgn * al_at(t2, 0)))
    if (not al_truthy(xao_t21_work_ok_p(nc0))):
        return None
    else:
        mr = xao_t21_merge_terms(map_keys(al_at(t2, 1)), al_at(t1, 1), al_at(t2, 1), sgn)
        if (head(mr) is None):
            return None
        else:
            return [nc0, tail(mr)]

# Scale a canonical linear term `(vec c0 terms)` by a non-negative surface integer literal `k`.
# local
def xao_t21_lin_scale(t0: list[Any], k: int):
    nc0 = (al_at(t0, 0) * k)
    if (not al_truthy(xao_t21_work_ok_p(nc0))):
        return None
    elif al_num_eq(k, 0):
        return [0, {}]
    else:
        sr = xao_t21_scale_terms(map_keys(al_at(t0, 1)), al_at(t0, 1), k, {})
        if (head(sr) is None):
            return None
        else:
            return [nc0, tail(sr)]

# Verify every coefficient in the final canonical term lies within [-1048576, 1048576].
# local
def xao_t21_terms_canon_ok_p(ks: list[str], m: dict[str, int]) -> bool:
    if (ks is None):
        return True
    elif al_truthy(xao_t21_canon_ok_p(m.get(head(ks)))):
        return xao_t21_terms_canon_ok_p(tail(ks), m)
    else:
        return None

# Fold the remaining operands of a `(+ l1 l2 ...)` length sum under the parse and normalization budgets.
# local
def xao_t21_parse_plus_loop(args, acc, tpset, subst, sdepth: int, depth: int, nodes: int, vars: dict[str, bool]):
    if (args is None):
        return (True, acc, nodes, vars)
    else:
        ok1, t1, n1, v1 = xao_t21_parse_len(head(args), tpset, subst, sdepth, depth, nodes, vars)
        if (ok1 is None):
            return (None, None, n1, v1)
        else:
            comb = xao_t21_lin_combine(acc, t1, 1)
            if (comb is None):
                return (None, None, n1, v1)
            else:
                return xao_t21_parse_plus_loop(tail(args), comb, tpset, subst, sdepth, depth, n1, v1)

# Parse and normalize a compound `(+ ...)`, `(- ...)`, or `(* ...)` length expression against Section 4.1-4.2 rules.
# local
def xao_t21_parse_len_app(x, tpset, subst, sdepth: int, depth: int, nodes: int, vars: dict[str, bool]):
    hd = head(x)
    args = tail(x)
    argc = xao_proper_list_len(args)
    op = (string_downcase(str(hd)) if al_truthy(xao_non_nil_sym_p(hd)) else "")
    nd1 = al_wrap((depth + 1))
    if al_equal(op, "+"):
        if ((argc < 2) or (argc > 8)):
            return (None, None, nodes, vars)
        else:
            ok0, t0, n0, v0 = xao_t21_parse_len(head(args), tpset, subst, sdepth, nd1, nodes, vars)
            if (ok0 is None):
                return (None, None, n0, v0)
            else:
                return xao_t21_parse_plus_loop(tail(args), t0, tpset, subst, sdepth, nd1, n0, v0)
    elif al_equal(op, "-"):
        if (not al_num_eq(argc, 2)):
            return (None, None, nodes, vars)
        else:
            ok1, t1, n1, v1 = xao_t21_parse_len(head(args), tpset, subst, sdepth, nd1, nodes, vars)
            if (ok1 is None):
                return (None, None, n1, v1)
            else:
                ok2, t2, n2, v2 = xao_t21_parse_len(head(tail(args)), tpset, subst, sdepth, nd1, n1, v1)
                if (ok2 is None):
                    return (None, None, n2, v2)
                else:
                    comb = xao_t21_lin_combine(t1, t2, -1)
                    return (al_bool((not (comb is None))), comb, n2, v2)
    elif al_equal(op, "*"):
        if (not al_num_eq(argc, 2)):
            return (None, None, nodes, vars)
        else:
            a = head(args)
            b = head(tail(args))
            if al_truthy(xao_t21_lit_ok_p(a)):
                if (al_wrap((nodes + 1)) > 32):
                    return (None, None, al_wrap((nodes + 1)), vars)
                else:
                    okb, tb, nb, vb = xao_t21_parse_len(b, tpset, subst, sdepth, nd1, al_wrap((nodes + 1)), vars)
                    if (okb is None):
                        return (None, None, nb, vb)
                    else:
                        sc = xao_t21_lin_scale(tb, a)
                        return (al_bool((not (sc is None))), sc, nb, vb)
            elif al_truthy(xao_t21_lit_ok_p(b)):
                if (al_wrap((nodes + 1)) > 32):
                    return (None, None, al_wrap((nodes + 1)), vars)
                else:
                    oka, ta, na, va = xao_t21_parse_len(a, tpset, subst, sdepth, nd1, al_wrap((nodes + 1)), vars)
                    if (oka is None):
                        return (None, None, na, va)
                    else:
                        sc = xao_t21_lin_scale(ta, b)
                        return (al_bool((not (sc is None))), sc, na, va)
            else:
                return (None, None, nodes, vars)
    else:
        return (None, None, nodes, vars)

# Parse one surface length node (literal, header variable, or linear compound form), tracking node, depth and var caps.
# local
def xao_t21_parse_len(x, tpset, subst, sdepth: int, depth: int, nodes: int, vars: dict[str, bool]):
    n1 = al_wrap((nodes + 1))
    if ((depth > 8) or (n1 > 32) or al_truthy(xao_fl_form_p(x))):
        return (None, None, n1, vars)
    elif al_truthy(xao_t21_lit_ok_p(x)):
        return (True, [x, {}], n1, vars)
    elif al_truthy(xao_non_nil_sym_p(x)):
        s = string_downcase(str(x))
        if ((not (subst is None)) and (s in subst)):
            if (sdepth >= 32):
                return (None, None, n1, vars)
            else:
                bnd = subst.get(s)
                return xao_t21_parse_len(al_at(bnd, 0), tpset, al_at(bnd, 1), al_wrap((sdepth + 1)), depth, nodes, vars)
        elif ((not (tpset is None)) and (s in tpset)):
            v2 = map_put(vars, s, True)
            if (al_len(v2) > 8):
                return (None, None, n1, v2)
            else:
                return (True, [0, map_put({}, s, 1)], n1, v2)
        else:
            return (None, None, n1, vars)
    elif (pairp(x) and al_truthy(xao_proper_list_p(x)) and al_truthy(xao_non_nil_sym_p(head(x)))):
        return xao_t21_parse_len_app(x, tpset, subst, sdepth, depth, n1, vars)
    else:
        return (None, None, n1, vars)

# Validate a Wave-T21 linear length slot (literal, header length variable, or bounded linear arithmetic expression).
def xao_t21_vec_len_ctx_p(x, tpset, subst, depth: int) -> bool:
    if al_truthy(xao_t21_lit_ok_p(x)):
        return True
    elif (al_truthy(xao_non_nil_sym_p(x)) and (depth < 32)):
        s = string_downcase(str(x))
        if ((not (subst is None)) and (s in subst)):
            bnd = subst.get(s)
            return xao_t21_vec_len_ctx_p(al_at(bnd, 0), tpset, al_at(bnd, 1), al_wrap((depth + 1)))
        elif ((not (tpset is None)) and (s in tpset)):
            return True
        else:
            return None
    elif (pairp(x) and al_truthy(xao_proper_list_p(x)) and al_truthy(xao_non_nil_sym_p(head(x)))):
        ok, term, _nodes, _vars = xao_t21_parse_len(x, tpset, subst, depth, 0, 0, {})
        if ((ok is None) or (term is None)):
            return None
        else:
            c0 = al_at(term, 0)
            tm = al_at(term, 1)
            return (
                (
                    (al_bool((al_len(tm) > 0)) or al_bool((c0 >= 0)))
                    if al_truthy(xao_t21_terms_canon_ok_p(map_keys(tm), tm))
                    else None
                )
                if al_truthy(xao_t21_canon_ok_p(c0))
                else None
            )
    else:
        return None

# Position legality for a length slot: top-level, direct `(? ...)`, and `fn` slots allow compound lengths;
# record fields (`'field`) allow only atomic lengths (C9); other nested containers allow literals only.
def xao_t21_len_pos_ok_p(x, intarg) -> bool:
    if ((intarg is None) or al_eq(intarg, sym("opt")) or al_eq(intarg, sym("fn"))):
        return True
    elif al_eq(intarg, sym("field")):
        return al_bool((not pairp(x)))
    else:
        return xao_t21_lit_ok_p(x)

# Return true when symbol `elem` occurs anywhere inside length expression `lenx` (element vs length role clash).
def xao_t21_len_mentions_p(elem, lenx) -> bool:
    if (not al_truthy(xao_non_nil_sym_p(elem))):
        return None
    else:
        return xao_t21_len_mentions_loop([lenx], string_downcase(str(elem)), 64)

# Explicit-stack scan checking whether a lowercased binder name appears anywhere inside a length expression.
# local
def xao_t21_len_mentions_loop(stk, target: str, fuel: int) -> bool:
    if ((stk is None) or (fuel <= 0)):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if al_truthy(xao_non_nil_sym_p(x)):
            if al_equal(string_downcase(str(x)), target):
                return True
            else:
                return xao_t21_len_mentions_loop(rem, target, al_wrap((fuel - 1)))
        elif (pairp(x) and al_truthy(xao_proper_list_p(x))):
            return xao_t21_len_mentions_loop(xao_append_fast(tail(x), rem), target, al_wrap((fuel - 1)))
        else:
            return xao_t21_len_mentions_loop(rem, target, al_wrap((fuel - 1)))

# Record every header binder appearing anywhere inside a (possibly compound) vector length slot into `lset`.
def xao_t21_tyuse_len_note(x, subst, tpset, lset):
    return xao_t21_tyuse_len_loop([x], subst, tpset, lset, 64)

# Explicit-stack walk recording all length-variable occurrences inside a linear length expression.
# local
def xao_t21_tyuse_len_loop(stk, subst, tpset, lset, fuel: int):
    if ((stk is None) or (fuel <= 0)):
        return lset
    else:
        cur = head(stk)
        rem = tail(stk)
        if al_truthy(xao_non_nil_sym_p(cur)):
            r = xao_tyuse_resolve(cur, subst, 0)
            if al_truthy(xao_non_nil_sym_p(r)):
                return xao_t21_tyuse_len_loop(rem, subst, tpset, xao_tyuse_note(string_downcase(str(r)), tpset, lset), al_wrap((fuel - 1)))
            else:
                return xao_t21_tyuse_len_loop(cons(r, rem), subst, tpset, lset, al_wrap((fuel - 1)))
        elif (pairp(cur) and
            al_truthy(xao_proper_list_p(cur)) and
            al_truthy(xao_t21_len_op_sym_p(head(cur)))):
            return xao_t21_tyuse_len_loop(xao_append_fast(tail(cur), rem), subst, tpset, lset, al_wrap((fuel - 1)))
        else:
            return xao_t21_tyuse_len_loop(rem, subst, tpset, lset, al_wrap((fuel - 1)))

# True when `p0` looks like a compound length expression (`+`/`-`/`*`) that does not mention `result`,
# so `-> (f64-vec (+ M N))` is never mis-split as a return refinement predicate.
def xao_t21_len_head_p(p0, tpset, epset) -> bool:
    return (
        (
            (
                al_bool((not al_truthy(xao_ret_mentions_result_with_p(p0, tpset, epset))))
                if al_truthy(xao_t21_len_op_sym_p(head(p0)))
                else None
            )
            if al_truthy(xao_proper_list_p(p0))
            else None
        )
        if pairp(p0)
        else None
    )

# Recognize a length-slot token (literal, symbol, or `+`/`-`/`*` compound length) for union-vs-predicate disambiguation.
def xao_t21_len_shape_p(x) -> bool:
    return al_or(
        xao_t21_lit_ok_p(x),
        lambda: al_or(
            xao_non_nil_sym_p(x),
            lambda: (
                (xao_t21_len_op_sym_p(head(x)) if al_truthy(xao_proper_list_p(x)) else None)
                if pairp(x)
                else None
            )
        )
    )

