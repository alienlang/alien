# [Alien pure view (python) | 56 fns, 0 structs | 0 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Surface parse node cap per linear length expression (Wave-T21 Section 4.2).
def xan_t21c_max_nodes():
    return 32

# Surface parse nesting depth cap per linear length expression.
def xan_t21c_max_depth():
    return 8

# Distinct length variable cap per linear length expression.
def xan_t21c_max_vars():
    return 8

# Surface literal and final canonical coefficient bound ([-1048576, 1048576]).
def xan_t21c_max_lit():
    return 1048576

# Intermediate exact arithmetic work bound ([-2^30, 2^30]).
def xan_t21c_max_work():
    return 1073741824

# True when a type-position length expression is a compound list rather than an atom.
def xan_t21c_lin_shape_p(x):
    return (
        (
            (
                symbolp(head(x)) and
                (al_bool((not (head(x) is None))) and al_bool((not al_eq(head(x), True))))
            )
            if al_truthy(xan_proper_list_p(x))
            else None
        )
        if pairp(x)
        else None
    )

# Build a C10 fail-closed diagnostic for an unmodelled linear-length obligation.
def xan_t21c_c10(ctx, reason):
    return cons(None, ("Unmodelled length obligation in " + ctx + ": " + reason))

# Test whether an exact integer lies within the symmetric bound [-lim, lim].
# local
def xan_t21c_in_bound_p(v, lim):
    return (al_bool((v >= (0 - lim))) and al_bool((v <= lim)))

# Compare two symbols by their lowercased string names for canonical term ordering.
# local
def xan_t21c_sym_lt_p(a, b):
    sa = string_downcase(str(a))
    sb = string_downcase(str(b))
    return xan_str_lt_loop(sa, sb, 0, al_len(sa), al_len(sb))

# Merge two sorted (sym . coeff) term lists with exact addition, checking intermediate bounds.
# local
def xan_t21c_merge_terms(as_, bs, acc):
    if ((as_ is None) and (bs is None)):
        return cons(True, reverse(acc))
    elif (as_ is None):
        return cons(True, xan_rev_append(acc, bs))
    elif (bs is None):
        return cons(True, xan_rev_append(acc, as_))
    else:
        a = head(as_)
        b = head(bs)
        va = head(a)
        vb = head(b)
        if al_eq(va, vb):
            c = (tail(a) + tail(b))
            if (not al_truthy(xan_t21c_in_bound_p(c, xan_t21c_max_work()))):
                return cons(None, "budget")
            else:
                return xan_t21c_merge_terms(tail(as_), tail(bs), (acc if al_num_eq(c, 0) else cons(cons(va, c), acc)))
        elif al_truthy(xan_t21c_sym_lt_p(va, vb)):
            return xan_t21c_merge_terms(tail(as_), bs, cons(a, acc))
        else:
            return xan_t21c_merge_terms(as_, tail(bs), cons(b, acc))

# Scale every coefficient in a term list by a non-negative integer k, checking intermediate bounds.
# local
def xan_t21c_scale_terms(ts, k, acc):
    if (ts is None):
        return cons(True, reverse(acc))
    elif al_num_eq(k, 0):
        return cons(True, None)
    else:
        c = (tail(head(ts)) * k)
        if (not al_truthy(xan_t21c_in_bound_p(c, xan_t21c_max_work()))):
            return cons(None, "budget")
        else:
            return xan_t21c_scale_terms(tail(ts), k, cons(cons(head(head(ts)), c), acc))

# Negate every coefficient in a term list, checking intermediate bounds.
# local
def xan_t21c_neg_terms(ts, acc):
    if (ts is None):
        return cons(True, reverse(acc))
    else:
        c = (0 - tail(head(ts)))
        if (not al_truthy(xan_t21c_in_bound_p(c, xan_t21c_max_work()))):
            return cons(None, "budget")
        else:
            return xan_t21c_neg_terms(tail(ts), cons(cons(head(head(ts)), c), acc))

# Add two canonical linear forms (c0 . terms), enforcing the intermediate work and variable caps.
# local
def xan_t21c_lin_add(l1, l2):
    c0 = (head(l1) + head(l2))
    if (not al_truthy(xan_t21c_in_bound_p(c0, xan_t21c_max_work()))):
        return cons(None, "budget")
    else:
        return xan_let_ok(
            (ts(xan_t21c_merge_terms(tail(l1), tail(l2), None)))(),
            (
                cons(None, "budget")
                if (xan_proper_list_len(ts) > xan_t21c_max_vars())
                else cons(True, cons(c0, ts))
            )
        )

# Subtract canonical linear form l2 from l1 within intermediate work and variable caps.
# local
def xan_t21c_lin_sub(l1, l2):
    c0 = (0 - head(l2))
    if (not al_truthy(xan_t21c_in_bound_p(c0, xan_t21c_max_work()))):
        return cons(None, "budget")
    else:
        return xan_let_ok((nts(xan_t21c_neg_terms(tail(l2), None)))(), xan_t21c_lin_add(l1, cons(c0, nts)))

# Scale a canonical linear form by non-negative integer k within intermediate work bounds.
# local
def xan_t21c_lin_scale(l, k):
    c0 = (head(l) * k)
    if (not al_truthy(xan_t21c_in_bound_p(c0, xan_t21c_max_work()))):
        return cons(None, "budget")
    else:
        return xan_let_ok((ts(xan_t21c_scale_terms(tail(l), k, None)))(), cons(True, cons(c0, ts)))

# Verify final canonical constant and every coefficient lie in [-1048576, 1048576].
# local
def xan_t21c_canon_bounds_ok_p(ts):
    if (ts is None):
        return True
    elif (not al_truthy(xan_t21c_in_bound_p(tail(head(ts)), xan_t21c_max_lit()))):
        return None
    else:
        return xan_t21c_canon_bounds_ok_p(tail(ts))

# Parse a list of + operands and accumulate their canonical sum and AST node count.
# local
def xan_t21c_parse_sum(args, tp_set, depth, nodes, acc, root):
    if (args is None):
        return cons(True, cons(acc, nodes))
    else:
        return xan_let_ok(
            (r(xan_t21c_parse_rec(head(args), tp_set, depth, nodes, root)))(),
            (
                lambda sr:
                    (
                        cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
                        if (head(sr) is None)
                        else xan_t21c_parse_sum(tail(args), tp_set, depth, tail(r), tail(sr), root)
                    )
            )(xan_t21c_lin_add(acc, head(r)))
        )

# Parse a (* a b) length expression: one operand must be a non-negative literal in budget.
# local
def xan_t21c_parse_mul(a, b, tp_set, depth, nodes, root):
    a_lit = (numberp(a) and al_bool((not f64p(a))))
    b_lit = (numberp(b) and al_bool((not f64p(b))))
    if ((not al_truthy(a_lit)) and (not al_truthy(b_lit))):
        return cons(
            None,
            ("Type error: nonlinear length " + str(root) + ": a length may multiply a variable only by a non-negative integer literal")
        )
    elif (al_truthy(a_lit) and (a < 0)):
        return cons(
            None,
            ("Type error: nonlinear length " + str(root) + ": a length may multiply a variable only by a non-negative integer literal")
        )
    elif (al_truthy(b_lit) and (b < 0)):
        return cons(
            None,
            ("Type error: nonlinear length " + str(root) + ": a length may multiply a variable only by a non-negative integer literal")
        )
    elif ((al_truthy(a_lit) and (a > xan_t21c_max_lit())) or
        (al_truthy(b_lit) and (b > xan_t21c_max_lit()))):
        return cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
    elif al_truthy(a_lit):
        return xan_let_ok(
            (r(xan_t21c_parse_rec(b, tp_set, depth, al_wrap((nodes + 1)), root)))(),
            (
                lambda sr:
                    (
                        cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
                        if (head(sr) is None)
                        else cons(True, cons(tail(sr), tail(r)))
                    )
            )(xan_t21c_lin_scale(head(r), a))
        )
    else:
        return xan_let_ok(
            (r(xan_t21c_parse_rec(a, tp_set, depth, al_wrap((nodes + 1)), root)))(),
            (
                lambda sr:
                    (
                        cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
                        if (head(sr) is None)
                        else cons(True, cons(tail(sr), tail(r)))
                    )
            )(xan_t21c_lin_scale(head(r), b))
        )

# Recursively parse and fold one length expression under node and depth budgets.
# local
def xan_t21c_parse_rec(e, tp_set, depth, nodes, root):
    n1 = al_wrap((nodes + 1))
    if ((depth > xan_t21c_max_depth()) or (n1 > xan_t21c_max_nodes())):
        return cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
    elif f64p(e):
        return cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
    elif numberp(e):
        if (e < 0):
            return cons(None, ("Type error: length " + str(e) + " is negative"))
        elif (e > xan_t21c_max_lit()):
            return cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
        else:
            return cons(True, cons(cons(e, None), n1))
    elif al_truthy(xan_name_sym_p(e)):
        if ((not (tp_set is None)) and (e in tp_set)):
            return cons(True, cons(cons(0, [cons(e, 1)]), n1))
        else:
            return cons(None, ("Type error: undeclared length parameter " + str(e)))
    elif (not (pairp(e) and
        al_truthy(xan_proper_list_p(e)) and
        symbolp(head(e)) and
        (not (head(e) is None)) and
        (not al_eq(head(e), True)))):
        return cons(None, ("Type error: invalid length expression " + str(e)))
    else:
        op = head(e)
        args = tail(e)
        argc = xan_proper_list_len(args)
        d1 = al_wrap((depth + 1))
        if al_eq(op, sym("+")):
            if ((argc < 2) or (argc > 8)):
                return cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
            else:
                return xan_t21c_parse_sum(args, tp_set, d1, n1, cons(0, None), root)
        elif al_eq(op, sym("-")):
            if (not al_num_eq(argc, 2)):
                return cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
            else:
                return xan_let_ok(
                    (r1(xan_t21c_parse_rec(nth(0, args), tp_set, d1, n1, root)))(r2(xan_t21c_parse_rec(nth(1, args), tp_set, d1, tail(r1), root))),
                    (
                        lambda sr:
                            (
                                cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
                                if (head(sr) is None)
                                else cons(True, cons(tail(sr), tail(r2)))
                            )
                    )(xan_t21c_lin_sub(head(r1), head(r2)))
                )
        elif al_eq(op, sym("*")):
            if (not al_num_eq(argc, 2)):
                return cons(None, ("Type error: length " + str(root) + " exceeds the length budget"))
            else:
                return xan_t21c_parse_mul(nth(0, args), nth(1, args), tp_set, d1, n1, root)
        else:
            return cons(
                None,
                ("Type error: " + str(op) + " is not a length operator; lengths use +, - and * by an integer literal")
            )

# Parse and canonicalize a surface length expression, checking final bounds and negative constants.
def xan_t21c_parse_lin(expr, tp_set):
    return xan_let_ok(
        (r(xan_t21c_parse_rec(expr, tp_set, 0, 0, expr)))(),
        (
            lambda lin:
                (
                    lambda c0:
                        (
                            lambda ts:
                                (cons(None, ("Type error: length " + str(expr) + " exceeds the length budget")) if ((not al_truthy(xan_t21c_in_bound_p(c0, xan_t21c_max_lit()))) or
                                    (not al_truthy(xan_t21c_canon_bounds_ok_p(ts))) or
                                    (xan_proper_list_len(ts) > xan_t21c_max_vars())) else (cons(None, ("Type error: length " + str(expr) + " is negative")) if ((ts is None) and (c0 < 0)) else cons(True, lin)))
                        )(tail(lin))
                )(head(lin))
        )(head(r))
    )

# True when x is a valid compound linear length slot under tp-set (admitted by xan-t12-tylen-slot-p).
def xan_t21c_lin_slot_p(x, tp_set):
    return (
        al_bool((not (head(xan_t21c_parse_lin(x, tp_set)) is None)))
        if al_truthy(xan_t21c_lin_shape_p(x))
        else None
    )

# Diagnose a malformed length slot inside a vector type expression, or nil when not a bad length.
def xan_t21c_diagnose_bad_vec_len(ty, tp_set):
    ix = xan_t12_tylen_index(ty)
    if (ix is None):
        return None
    elif (al_truthy(xan_t21c_lin_shape_p(ix)) or
        (numberp(ix) and (not f64p(ix)) and ((ix < 0) or (ix > xan_t21c_max_lit())))):
        r = xan_t21c_parse_lin(ix, tp_set)
        if (head(r) is None):
            return tail(r)
        else:
            return None
    else:
        return None

# Collect every bound variable symbol referenced by a vector type's length slot (atomic or compound).
def xan_t21c_type_len_vars(ty, tp_set, acc):
    ix = xan_t12_tylen_index(ty)
    if (ix is None):
        return acc
    elif (al_truthy(xan_name_sym_p(ix)) and (not (tp_set is None)) and (ix in tp_set)):
        if al_truthy(member(ix, acc)):
            return acc
        else:
            return cons(ix, acc)
    elif al_truthy(xan_t21c_lin_shape_p(ix)):
        r = xan_t21c_parse_lin(ix, tp_set)
        if (head(r) is None):
            return acc
        else:
            return xan_t21c_collect_term_vars(tail(tail(r)), acc)
    else:
        return acc

# Push variable names from a canonical linear term list onto acc without duplicates.
# local
def xan_t21c_collect_term_vars(ts, acc):
    if (ts is None):
        return acc
    else:
        v = head(head(ts))
        return xan_t21c_collect_term_vars(tail(ts), (acc if al_truthy(member(v, acc)) else cons(v, acc)))

# True when any parameter or return type carries a compound length expression.
def xan_t21c_sig_has_compound_p(types, ret_ty):
    if pairp(types):
        if al_truthy(xan_t21c_lin_shape_p(xan_t12_tylen_index(head(types)))):
            return True
        else:
            return xan_t21c_sig_has_compound_p(tail(types), ret_ty)
    else:
        return xan_t21c_lin_shape_p(xan_t12_tylen_index(ret_ty))

# True when canonical form c0 + sum(ci * vi) is syntactically non-negative (c0 >= 0 and all ci >= 0).
# local
def xan_t21c_nonneg_syn_p(lin):
    return (xan_t21c_coeffs_nonneg_p(tail(lin)) if (head(lin) >= 0) else None)

# Check that every coefficient in a canonical term list is non-negative.
# local
def xan_t21c_coeffs_nonneg_p(ts):
    if (ts is None):
        return True
    elif (tail(head(ts)) < 0):
        return None
    else:
        return xan_t21c_coeffs_nonneg_p(tail(ts))

# Build a positive Alien arithmetic term for (v . c) with c > 0 using anchor-expr.
# local
def xan_t21c_pos_term_expr(c, aexpr):
    if al_num_eq(c, 1):
        return aexpr
    else:
        return [sym("*"), c, aexpr]

# Partition canonical terms into positive and negated-negative Alien arithmetic operand lists.
# local
def xan_t21c_split_expr_terms(ts, amap, pos, neg):
    if (ts is None):
        return cons(reverse(pos), reverse(neg))
    else:
        v = head(head(ts))
        c = tail(head(ts))
        ae = al_at(amap.get(v), 2)
        if (c > 0):
            return xan_t21c_split_expr_terms(tail(ts), amap, cons(xan_t21c_pos_term_expr(c, ae), pos), neg)
        else:
            return xan_t21c_split_expr_terms(tail(ts), amap, pos, cons(xan_t21c_pos_term_expr((0 - c), ae), neg))

# Fold a non-empty list of Alien terms into binary + expressions.
# local
def xan_t21c_fold_plus(xs):
    if (xs is None):
        return 0
    elif (tail(xs) is None):
        return head(xs)
    else:
        return [sym("+"), head(xs), xan_t21c_fold_plus(tail(xs))]

# Instantiate a canonical linear length expression over the parameter anchor map as an Alien term.
# local
def xan_t21c_subst_lin(lin, amap):
    c0 = head(lin)
    sp = xan_t21c_split_expr_terms(tail(lin), amap, None, None)
    pos0 = head(sp)
    neg0 = tail(sp)
    pos = (cons(c0, pos0) if (c0 > 0) else pos0)
    neg = (cons((0 - c0), neg0) if (c0 < 0) else neg0)
    if ((pos is None) and (neg is None)):
        return 0
    elif (neg is None):
        return xan_t21c_fold_plus(pos)
    elif (pos is None):
        return [sym("-"), 0, xan_t21c_fold_plus(neg)]
    else:
        return [sym("-"), xan_t21c_fold_plus(pos), xan_t21c_fold_plus(neg)]

# Parse every parameter's length slot into entries (vec pname fam op lin is-compound).
# local
def xan_t21c_collect_param_lens(names, types, tp_set, acc):
    if ((names is None) or (types is None)):
        return cons(True, reverse(acc))
    else:
        ty = head(types)
        ix = xan_t12_tylen_index(ty)
        if (ix is None):
            return xan_t21c_collect_param_lens(tail(names), tail(types), tp_set, acc)
        else:
            return xan_let_ok(
                (lin(xan_t21c_parse_lin(ix, tp_set)))(),
                (
                    lambda fam, op:
                        xan_t21c_collect_param_lens(tail(names), tail(types), tp_set, cons([head(names), fam, op, lin, xan_t21c_lin_shape_p(ix)], acc))
                )(xan_unbang_type_str(head(ty)), xan_t12_tylen_op(ty))
            )

# Count how many parameter length entries mention variable v.
# local
def xan_t21c_count_var_params(pents, v, n):
    if (pents is None):
        return n
    else:
        has_v = al_bool((not (assoc(v, tail(al_at(head(pents), 3))) is None)))
        return xan_t21c_count_var_params(tail(pents), v, (al_wrap((n + 1)) if al_truthy(has_v) else n))

# Find leftmost atomic parameter (c0=0, terms=((v . 1))) for v, preferring modelled families.
# local
def xan_t21c_find_atomic_anchor(pents, v, want_modelled):
    if (pents is None):
        return None
    else:
        e = head(pents)
        op = al_at(e, 2)
        lin = al_at(e, 3)
        ts = tail(lin)
        is_atom = (
            al_bool(al_num_eq(head(lin), 0)) and
            (
                pairp(ts) and
                (
                    al_bool((tail(ts) is None)) and
                    (al_eq(head(head(ts)), v) and al_bool(al_num_eq(tail(head(ts)), 1)))
                )
            )
        )
        if (al_truthy(is_atom) and ((not al_truthy(want_modelled)) or (not (op is None)))):
            return e
        else:
            return xan_t21c_find_atomic_anchor(tail(pents), v, want_modelled)

# Find a unique self-anchor parameter for v: terms=((v . k)) with k >= 1 and v in no other param.
# local
def xan_t21c_find_self_anchor(pents, v):
    if (not al_num_eq(xan_t21c_count_var_params(pents, v, 0), 1)):
        return None
    else:
        return xan_t21c_find_self_anchor_loop(pents, v)

# Scan parameter entries for the unique single-variable linear entry mentioning v.
# local
def xan_t21c_find_self_anchor_loop(pents, v):
    if (pents is None):
        return None
    else:
        e = head(pents)
        ts = tail(al_at(e, 3))
        if (pairp(ts) and (tail(ts) is None) and al_eq(head(head(ts)), v) and (tail(head(ts)) > 0)):
            return e
        else:
            return xan_t21c_find_self_anchor_loop(tail(pents), v)

# Resolve the anchor for one length variable v, returning (cons t (cons anchor-entry extra-reqs)) or C10.
# local
def xan_t21c_resolve_one_anchor(v, pents, ctx):
    mod_at = xan_t21c_find_atomic_anchor(pents, v, True)
    if (not (mod_at is None)):
        return cons(True, cons([sym("atomic"), al_at(mod_at, 0), [al_at(mod_at, 2), al_at(mod_at, 0)]], None))
    else:
        flt_at = xan_t21c_find_atomic_anchor(pents, v, None)
        if (not (flt_at is None)):
            return cons(True, cons([sym("float"), al_at(flt_at, 0), None], None))
        else:
            sa = xan_t21c_find_self_anchor(pents, v)
            if (sa is None):
                return xan_t21c_c10(ctx, ("length variable " + str(v) + " has no modelled anchor parameter"))
            else:
                pname = al_at(sa, 0)
                op = al_at(sa, 2)
                lin = al_at(sa, 3)
                c0 = head(lin)
                k = tail(head(tail(lin)))
                if (k > 1):
                    return xan_t21c_c10(ctx, ("self-anchor for " + str(v) + " requires divisibility by " + str(k)))
                elif (op is None):
                    return xan_t21c_c10(ctx, ("self-anchor for " + str(v) + " depends on an unmodelled float lane"))
                else:
                    lt = [op, pname]
                    aexpr = (lt if al_num_eq(c0, 0) else ([sym("-"), lt, c0] if (c0 > 0) else [sym("+"), lt, (0 - c0)]))
                    req = ([[sym(">="), lt, c0]] if (c0 > 0) else None)
                    return cons(True, cons([sym("self"), pname, aexpr], req))

# Resolve anchors for all length variables in a signature, accumulating self-anchor non-negativity reqs.
# local
def xan_t21c_build_anchors(lvs, pents, ctx, amap, reqs):
    if (lvs is None):
        return cons(True, cons(amap, reverse(reqs)))
    else:
        return xan_let_ok(
            (r(xan_t21c_resolve_one_anchor(head(lvs), pents, ctx)))(),
            xan_t21c_build_anchors(tail(lvs), pents, ctx, map_put(amap, head(lvs), head(r)), xan_rev_append(tail(r), reqs))
        )

# Verify no variable in a canonical term list relies on an unmodelled float-lane anchor.
# local
def xan_t21c_check_no_float_anchor(ts, amap, ctx):
    if (ts is None):
        return cons(True, None)
    else:
        v = head(head(ts))
        a = amap.get(v)
        if ((a is None) or al_eq(al_at(a, 0), sym("float"))):
            return xan_t21c_c10(ctx, ("length variable " + str(v) + " depends on an unmodelled float-lane anchor"))
        else:
            return xan_t21c_check_no_float_anchor(tail(ts), amap, ctx)

# True when parameter entry e is already used as the atomic or self anchor for its sole variable.
# local
def xan_t21c_is_anchor_param_p(e, amap):
    ts = tail(al_at(e, 3))
    v = (head(head(ts)) if (pairp(ts) and (tail(ts) is None)) else None)
    a = (None if (v is None) else amap.get(v))
    return (al_bool((not (a is None))) and al_eq(al_at(a, 1), al_at(e, 0)))

# Emit implicit linear entry preconditions for every parameter length entry, failing closed on float lanes.
# local
def xan_t21c_emit_param_facts(pents, amap, ctx, acc):
    if (pents is None):
        return cons(True, reverse(acc))
    else:
        e = head(pents)
        pname = al_at(e, 0)
        fam = al_at(e, 1)
        op = al_at(e, 2)
        lin = al_at(e, 3)
        is_cmp = al_at(e, 4)
        if (op is None):
            if al_truthy(is_cmp):
                return xan_t21c_c10(ctx, ("compound length on unmodelled float lane " + fam))
            else:
                return xan_t21c_emit_param_facts(tail(pents), amap, ctx, acc)
        elif ((tail(lin) is None) and (not al_truthy(is_cmp))):
            return xan_t21c_emit_param_facts(tail(pents), amap, ctx, acc)
        else:
            return xan_let_ok(
                (_f(xan_t21c_check_no_float_anchor(tail(lin), amap, ctx)))(),
                (
                    lambda expr:
                        (
                            lambda acc1:
                                (
                                    lambda acc2:
                                        xan_t21c_emit_param_facts(tail(pents), amap, ctx, acc2)
                                )((
                                        acc1
                                        if (al_truthy(xan_t21c_nonneg_syn_p(lin)) or al_truthy(xan_t21c_is_anchor_param_p(e, amap)))
                                        else cons([sym(">="), expr, 0], acc1)
                                    ))
                        )((
                                acc
                                if al_truthy(xan_t21c_is_anchor_param_p(e, amap))
                                else cons([sym("="), [op, pname], expr], acc)
                            ))
                )(xan_t21c_subst_lin(lin, amap))
            )

# Emit implicit return length obligation and any return-only L >= 0 entry guard.
# local
def xan_t21c_emit_ret_facts(ret_ty, tp_set, amap, ctx):
    ix = xan_t12_tylen_index(ret_ty)
    if (ix is None):
        return cons(True, cons(None, None))
    else:
        return xan_let_ok(
            (lin(xan_t21c_parse_lin(ix, tp_set)))(),
            (
                lambda fam, op, is_cmp:
                    (xan_t21c_c10(ctx, ("return length on unmodelled float lane " + fam)) if (op is None) else (cons(True, cons(None, None)) if ((tail(lin) is None) and (not al_truthy(is_cmp))) else xan_let_ok(
                        (_f(xan_t21c_check_no_float_anchor(tail(lin), amap, ctx)))(),
                        (
                            lambda expr:
                                (
                                    lambda req:
                                        (lambda ens: cons(True, cons(req, ens)))([[sym("="), [op, sym("result")], expr]])
                                )((None if al_truthy(xan_t21c_nonneg_syn_p(lin)) else [[sym(">="), expr, 0]]))
                        )(xan_t21c_subst_lin(lin, amap))
                    )))
            )(xan_unbang_type_str(head(ret_ty)), xan_t12_tylen_op(ret_ty), xan_t21c_lin_shape_p(ix))
        )

# Whole-signature Pillar C length-fact builder called when a signature has any compound length.
def xan_t21c_vlen_sig_facts(names, types, ret_ty, tps, tp_set, ctx):
    all_tys = (types if (ret_ty is None) else append(types, [ret_ty]))
    bad = (None if (tps is None) else xan_t12_vlen_tvar_conflict(all_tys, tps, tp_set))
    if (not (bad is None)):
        return cons(
            None,
            ("Type parameter '" + str(bad) + "' of " + ctx + " is used as both a vector length index and an element type")
        )
    else:
        return xan_let_ok(
            (pents(xan_t21c_collect_param_lens(names, types, tp_set, None)))(),
            (
                lambda lvs:
                    xan_let_ok(
                        (ar(xan_t21c_build_anchors(lvs, pents, ctx, {}, None)))(
                            preqs(xan_t21c_emit_param_facts(pents, head(ar), ctx, None)),
                            rres(xan_t21c_emit_ret_facts(ret_ty, tp_set, head(ar), ctx))
                        ),
                        cons(True, cons(xan_append_fast(tail(ar), xan_append_fast(preqs, head(rres))), tail(rres)))
                    )
            )(xan_t12_len_tvars(all_tys, tp_set, None))
        )

# True when op is one of the six Wave-T21 Pillar C vector builtins.
def xan_t21c_vecx_op_p(op):
    return (
        al_eq(op, sym("vec-append")) or
        (
            al_eq(op, sym("vec-push")) or
            (
                al_eq(op, sym("vec-sub")) or
                (al_eq(op, sym("vec-take")) or (al_eq(op, sym("vec-drop")) or al_eq(op, sym("vec-tail"))))
            )
        )
    )

# Classify a symbolic vector kind into (vec fam cap res-k elem-k ref-k st1) or an error/C10 pair.
# Unparameterized `'vec` may promote to `(vec T)` when `check-empty` proves `len(vid) == 0`, or when the caller proves
# the sliced result length is 0 (so zero unchecked elements can enter `(vec T)`).
# local
def xan_t21c_vec_fam(vid, k, st, exp_k, op, check_empty):
    if al_eq(k, sym("i64vec")):
        return cons(True, [sym("i64vec"), xan_i64vec_cap(), sym("i64vec"), sym("int"), None, st])
    elif al_eq(k, sym("i32vec")):
        return cons(True, [sym("i32vec"), xan_i32vec_cap(), sym("i32vec"), sym("int"), None, st])
    elif al_eq(k, sym("u8vec")):
        return cons(True, [sym("u8vec"), xan_u8vec_cap(), sym("u8vec"), sym("int"), None, st])
    elif al_eq(k, sym("f32vec")):
        return cons(True, [sym("f32vec"), xan_f32vec_cap(), sym("f32vec"), sym("float"), None, st])
    elif al_eq(k, sym("f64vec")):
        return xan_t21c_c10(str(op), "f64-vec is an unmodelled float lane")
    elif (pairp(k) and al_eq(head(k), sym("vec"))):
        return cons(True, [sym("vec"), 33554432, k, tail(k), xan_t18_ref_container_elem_ref(k), st])
    elif (al_truthy(xan_tuple_kind_p(k)) and
        pairp(tail(k)) and
        al_truthy(xan_all_kinds_equal_p(tail(k)))):
        ek = head(tail(k))
        return cons(True, [sym("vec"), 33554432, cons(sym("vec"), ek), ek, None, st])
    elif (al_eq(k, sym("vec")) and pairp(exp_k) and al_eq(head(exp_k), sym("vec"))):
        if al_truthy(check_empty):
            lr = xan_st_vlen(st, vid)
            pr = xan_vc_prove_le(
                tail(lr),
                xan_lin_var(head(lr)),
                (str(op) + " requires empty vec to promote unparameterized vec")
            )
            if al_truthy(head(pr)):
                return cons(
                    True,
                    [sym("vec"), 33554432, exp_k, tail(exp_k), xan_t18_ref_container_elem_ref(exp_k), tail(pr)]
                )
            else:
                return cons(None, (str(op) + " cannot promote non-empty unparameterized vec to " + str(exp_k)))
        else:
            return cons(True, [sym("vec"), 33554432, exp_k, tail(exp_k), xan_t18_ref_container_elem_ref(exp_k), st])
    else:
        return cons(None, (str(op) + " requires a modelled vector family, got " + str(k)))

# Prove that a slice of an unparameterized `'vec` has result length 0 before promoting it to `(vec T)`.
# local
def xan_t21c_check_unparam_empty_res(op, vk, exp_k, st, res_len_lin):
    if al_eq(vk, sym("vec")):
        pr = xan_vc_prove_le(
            st,
            res_len_lin,
            (str(op) + " requires empty result to promote unparameterized vec")
        )
        if al_truthy(head(pr)):
            return pr
        else:
            return cons(None, (str(op) + " cannot promote non-empty unparameterized vec to " + str(exp_k)))
    else:
        return cons(True, st)

# Intern the vector length of vid, pinning fixed tuple lengths when needed.
# local
def xan_t21c_vlen_of(st, vid, k):
    return xan_st_vlen((xan_st_assume_tuple_len(st, vid, k) if al_truthy(xan_tuple_kind_p(k)) else st), vid)

# Evaluate (vec-append a b) on one branch: check family/element match and sum <= max-len, then add length law.
# local
def xan_t21c_append_one(a_id, b_id, ka, kb, st, exp_k):
    return xan_let_ok(
        (fa(xan_t21c_vec_fam(a_id, ka, st, exp_k, sym("vec-append"), True)))(fb(xan_t21c_vec_fam(b_id, kb, al_at(fa, 5), exp_k, sym("vec-append"), True))),
        (cons(None, ("vec-append family mismatch: " + str(al_at(fa, 0)) + " vs " + str(al_at(fb, 0)))) if (not al_eq(al_at(fa, 0), al_at(fb, 0))) else (cons(None, ("vec-append element type mismatch: " + str(al_at(fa, 3)) + " vs " + str(al_at(fb, 3)))) if (al_eq(al_at(fa, 0), sym("vec")) and (not al_equal(al_at(fa, 2), al_at(fb, 2)))) else (
            lambda cap:
                (
                    lambda rk:
                        (
                            lambda la:
                                (
                                    lambda lb:
                                        (
                                            lambda sum_le:
                                                xan_let_ok(
                                                    (r1(xan_vc_prove_le(tail(lb), sum_le, ("vec-append result length <= max-len (" + str(cap) + ")"))))(),
                                                    (
                                                        lambda ar:
                                                            (
                                                                lambda nid:
                                                                    (
                                                                        lambda nlr:
                                                                            (
                                                                                lambda s2:
                                                                                    cons(True, [nid, rk, s2])
                                                                            )(xan_st_add_eq_int(
                                                                                    tail(nlr),
                                                                                    xan_lin_sub(xan_lin_var(head(nlr)), xan_lin_add(xan_lin_var(head(la)), xan_lin_var(head(lb))))
                                                                                ))
                                                                    )(xan_st_vlen(tail(ar), nid))
                                                            )(head(ar))
                                                    )(xan_st_app(r1, ("vapp:" + str(al_at(fa, 0))), cons(sym("vapp"), al_at(fa, 0)), [a_id, b_id], rk))
                                                )
                                        )(xan_lin_add(xan_lin_add(xan_lin_var(head(la)), xan_lin_var(head(lb))), xan_lin_const((0 - cap))))
                                )(xan_t21c_vlen_of(tail(la), b_id, kb))
                        )(xan_t21c_vlen_of(al_at(fb, 5), a_id, ka))
                )(al_at(fa, 2))
        )(al_at(fa, 1))))
    )

# True when a symbolic kind is an exact or fixnum integer ('int or 'exint).
# local
def xan_t21c_int_k_p(k):
    return (al_eq(k, sym("int")) or al_eq(k, sym("exint")))

# Prove element conversion / range obligation for (vec-push v x) across all modelled families.
# local
def xan_t21c_push_elem_vc(st, fam, ek, ref_k, x_id, xk, genv):
    if al_eq(fam, sym("i64vec")):
        if (not al_truthy(xan_t21c_int_k_p(xk))):
            return cons(None, ("vec-push i64-vec element must be int, got " + str(xk)))
        else:
            return xan_vc_prove_range(st, x_id, xan_i64_raw_min(), xan_i64_raw_max(), "vec-push i64-vec element i64")
    elif al_eq(fam, sym("i32vec")):
        if (not al_truthy(xan_t21c_int_k_p(xk))):
            return cons(None, ("vec-push i32-vec element must be int, got " + str(xk)))
        else:
            return xan_vc_prove_range(st, x_id, xan_i32_min(), xan_i32_max(), "vec-push i32-vec element i32")
    elif al_eq(fam, sym("u8vec")):
        if (not al_truthy(xan_t21c_int_k_p(xk))):
            return cons(None, ("vec-push u8-vec element must be int, got " + str(xk)))
        else:
            return xan_vc_prove_range(st, x_id, 0, 255, "vec-push u8-vec element u8")
    elif al_eq(fam, sym("f32vec")):
        if (al_eq(xk, sym("float")) or al_truthy(xan_t21c_int_k_p(xk))):
            return cons(True, st)
        else:
            return cons(None, ("vec-push f32-vec element must be float or int, got " + str(xk)))
    elif (not (ref_k is None)):
        return xan_t18_prove_elem_ref(ref_k, x_id, xk, st, genv, "vec-push element")
    elif (not al_truthy(xan_kind_guard_compat_p(xk, ek, True))):
        return cons(None, ("vec-push element type mismatch: expected " + str(ek) + ", got " + str(xk)))
    elif (al_truthy(xan_t21c_int_k_p(xk)) and
        (al_eq(ek, sym("int")) or al_truthy(xan_kind_opt_or_union_has_int_p(ek)))):
        return xan_vc_prove_range(st, x_id, xan_fx_min(), xan_fx_max(), "vec-push i64 fix61")
    else:
        return cons(True, st)

# Evaluate (vec-push v x) on one branch: prove len(v)+1 <= max-len and element range before len = len(v)+1.
# local
def xan_t21c_push_one(v_id, x_id, vk, xk, st, exp_k, genv):
    return xan_let_ok(
        (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, sym("vec-push"), True)))(),
        (
            lambda fam:
                (
                    lambda cap:
                        (
                            lambda rk:
                                (
                                    lambda ek:
                                        (
                                            lambda ref_k:
                                                (
                                                    lambda lv:
                                                        (
                                                            lambda sz_le:
                                                                xan_let_ok(
                                                                    (r1(xan_vc_prove_le(tail(lv), sz_le, ("vec-push result length <= max-len (" + str(cap) + ")"))))(r2(xan_t21c_push_elem_vc(r1, fam, ek, ref_k, x_id, xk, genv))),
                                                                    (
                                                                        lambda r2b:
                                                                            (
                                                                                lambda ar:
                                                                                    (
                                                                                        lambda nid:
                                                                                            (
                                                                                                lambda nlr:
                                                                                                    (
                                                                                                        lambda s3:
                                                                                                            cons(True, [nid, rk, s3])
                                                                                                    )(xan_st_add_eq_int(
                                                                                                            tail(nlr),
                                                                                                            xan_lin_sub(xan_lin_var(head(nlr)), xan_lin_add(xan_lin_var(head(lv)), xan_lin_const(1)))
                                                                                                        ))
                                                                                            )(xan_st_vlen(tail(ar), nid))
                                                                                    )(head(ar))
                                                                            )(xan_st_app(r2b, ("vpush:" + str(fam)), cons(sym("vpush"), fam), [v_id, x_id], rk))
                                                                    )((xan_t18_mark_utd_elem(r2, x_id, xk) if al_eq(fam, sym("vec")) else r2))
                                                                )
                                                        )(xan_lin_add(xan_lin_var(head(lv)), xan_lin_const((1 - cap))))
                                                )(xan_t21c_vlen_of(al_at(fv, 5), v_id, vk))
                                        )(al_at(fv, 4))
                                )(al_at(fv, 3))
                        )(al_at(fv, 2))
                )(al_at(fv, 1))
        )(al_at(fv, 0))
    )

# Evaluate (vec-sub v lo hi) on one branch: prove 0 <= lo <= hi <= len(v) before len = hi - lo.
# local
def xan_t21c_sub_one(v_id, lo_id, hi_id, vk, lok, hik, st, exp_k):
    return xan_let_ok(
        (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, sym("vec-sub"), None)))(),
        (
            cons(None, ("vec-sub requires int bounds, got " + str(lok) + " and " + str(hik)))
            if (not (al_truthy(xan_t21c_int_k_p(lok)) and al_truthy(xan_t21c_int_k_p(hik))))
            else (
                lambda fam:
                    (
                        lambda rk:
                            (
                                lambda lv:
                                    (
                                        lambda lid:
                                            (
                                                lambda res_len:
                                                    xan_let_ok(
                                                        (r1(xan_vc_prove_le(tail(lv), xan_lin_var_c(lo_id, -1), "vec-sub lo >= 0")))(
                                                            r2(xan_vc_prove_le(r1, xan_lin_diff(lo_id, hi_id), "vec-sub lo <= hi")),
                                                            r3(xan_vc_prove_le(r2, xan_lin_diff(hi_id, lid), "vec-sub hi <= len")),
                                                            r4(xan_t21c_check_unparam_empty_res(sym("vec-sub"), vk, exp_k, r3, res_len))
                                                        ),
                                                        (
                                                            lambda ar:
                                                                (
                                                                    lambda nid:
                                                                        (
                                                                            lambda nlr:
                                                                                (
                                                                                    lambda s4:
                                                                                        cons(True, [nid, rk, s4])
                                                                                )(xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), res_len)))
                                                                        )(xan_st_vlen(tail(ar), nid))
                                                                )(head(ar))
                                                        )(xan_st_app(r4, ("vsub:" + str(fam)), cons(sym("vsub"), fam), [v_id, lo_id, hi_id], rk))
                                                    )
                                            )(xan_lin_diff(hi_id, lo_id))
                                    )(head(lv))
                            )(xan_t21c_vlen_of(al_at(fv, 5), v_id, vk))
                    )(al_at(fv, 2))
            )(al_at(fv, 0))
        )
    )

# Evaluate (vec-take v k) or (vec-drop v k) on one branch: prove 0 <= k <= len(v) before length law.
# local
def xan_t21c_takedrop_one(op, v_id, k_id, vk, kk, st, exp_k):
    return xan_let_ok(
        (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, op, None)))(),
        (
            cons(None, (str(op) + " requires int count, got " + str(kk)))
            if (not al_truthy(xan_t21c_int_k_p(kk)))
            else (
                lambda fam:
                    (
                        lambda rk:
                            (
                                lambda lv:
                                    (
                                        lambda lid:
                                            (
                                                lambda len_rhs:
                                                    xan_let_ok(
                                                        (r1(xan_vc_prove_le(tail(lv), xan_lin_var_c(k_id, -1), (str(op) + " k >= 0"))))(
                                                            r2(xan_vc_prove_le(r1, xan_lin_diff(k_id, lid), (str(op) + " k <= len"))),
                                                            r3(xan_t21c_check_unparam_empty_res(op, vk, exp_k, r2, len_rhs))
                                                        ),
                                                        (
                                                            lambda ar:
                                                                (
                                                                    lambda nid:
                                                                        (
                                                                            lambda nlr:
                                                                                (
                                                                                    lambda s3:
                                                                                        cons(True, [nid, rk, s3])
                                                                                )(xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), len_rhs)))
                                                                        )(xan_st_vlen(tail(ar), nid))
                                                                )(head(ar))
                                                        )(xan_st_app(r3, (str(op) + ":" + str(fam)), cons(op, fam), [v_id, k_id], rk))
                                                    )
                                            )((xan_lin_var(k_id) if al_eq(op, sym("vec-take")) else xan_lin_diff(lid, k_id)))
                                    )(head(lv))
                            )(xan_t21c_vlen_of(al_at(fv, 5), v_id, vk))
                    )(al_at(fv, 2))
            )(al_at(fv, 0))
        )
    )

# Evaluate (vec-tail v) on one branch: prove 1 <= len(v) before len = len(v) - 1.
# local
def xan_t21c_tail_one(v_id, vk, st, exp_k):
    return xan_let_ok(
        (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, sym("vec-tail"), None)))(),
        (
            lambda fam:
                (
                    lambda rk:
                        (
                            lambda lv:
                                (
                                    lambda lid:
                                        (
                                            lambda res_len:
                                                xan_let_ok(
                                                    (r1(
                                                        xan_vc_prove_le(
                                                            tail(lv),
                                                            xan_lin_add(xan_lin_var_c(lid, -1), xan_lin_const(1)),
                                                            "vec-tail len >= 1"
                                                        )
                                                    ))(r2(xan_t21c_check_unparam_empty_res(sym("vec-tail"), vk, exp_k, r1, res_len))),
                                                    (
                                                        lambda ar:
                                                            (
                                                                lambda nid:
                                                                    (
                                                                        lambda nlr:
                                                                            (
                                                                                lambda s2:
                                                                                    cons(True, [nid, rk, s2])
                                                                            )(xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), res_len)))
                                                                    )(xan_st_vlen(tail(ar), nid))
                                                            )(head(ar))
                                                    )(xan_st_app(r2, ("vtail:" + str(fam)), cons(sym("vtail"), fam), [v_id], rk))
                                                )
                                        )(xan_lin_add(xan_lin_var(lid), xan_lin_const(-1)))
                                )(head(lv))
                        )(xan_t21c_vlen_of(al_at(fv, 5), v_id, vk))
                )(al_at(fv, 2))
        )(al_at(fv, 0))
    )

# Evaluate one Pillar C vector builtin across all argument branches.
# local
def xan_t21c_eval_brs(op, brs, exp_k, genv, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        ids = al_at(b, 0)
        ks = al_at(b, 1)
        st = al_at(b, 2)
        res = (xan_t21c_append_one(nth(0, ids), nth(1, ids), nth(0, ks), nth(1, ks), st, exp_k) if al_eq(op, sym("vec-append")) else (xan_t21c_push_one(nth(0, ids), nth(1, ids), nth(0, ks), nth(1, ks), st, exp_k, genv) if al_eq(op, sym("vec-push")) else (xan_t21c_sub_one(nth(0, ids), nth(1, ids), nth(2, ids), nth(0, ks), nth(1, ks), nth(2, ks), st, exp_k) if al_eq(op, sym("vec-sub")) else (xan_t21c_takedrop_one(op, nth(0, ids), nth(1, ids), nth(0, ks), nth(1, ks), st, exp_k) if (al_eq(op, sym("vec-take")) or al_eq(op, sym("vec-drop"))) else xan_t21c_tail_one(nth(0, ids), nth(0, ks), st, exp_k)))))
        if (head(res) is None):
            return res
        else:
            return xan_t21c_eval_brs(op, tail(brs), exp_k, genv, cons(tail(res), acc))

# Entry point invoked from xan-vc-eval-app-b for vec-append, vec-push, vec-sub, vec-take, vec-drop, vec-tail.
def xan_t21c_eval_vecx(hd, args, alen, env, st, genv, exp_k):
    vec_exp = (exp_k if (pairp(exp_k) and al_eq(head(exp_k), sym("vec"))) else None)
    if al_eq(hd, sym("vec-append")):
        if (not al_num_eq(alen, 2)):
            return cons(None, "vec-append requires 2 args")
        else:
            return xan_let_ok(
                (ar(xan_vc_eval_args_typed(args, [vec_exp, vec_exp], env, st, genv)))(),
                xan_t21c_eval_brs(hd, ar, exp_k, genv, None)
            )
    elif al_eq(hd, sym("vec-push")):
        if (not al_num_eq(alen, 2)):
            return cons(None, "vec-push requires 2 args")
        else:
            ref_k = (None if (vec_exp is None) else xan_t18_ref_container_elem_ref(vec_exp))
            elem_exp = (xan_t12_ref_k_base(ref_k) if (not (ref_k is None)) else (tail(vec_exp) if (not (vec_exp is None)) else None))
            return xan_let_ok(
                (ar(xan_vc_eval_args_typed(args, [vec_exp, elem_exp], env, st, genv)))(),
                xan_t21c_eval_brs(hd, ar, exp_k, genv, None)
            )
    elif al_eq(hd, sym("vec-sub")):
        if (not al_num_eq(alen, 3)):
            return cons(None, "vec-sub requires 3 args")
        else:
            return xan_let_ok(
                (ar(xan_vc_eval_args_typed(args, [vec_exp, sym("int"), sym("int")], env, st, genv)))(),
                xan_t21c_eval_brs(hd, ar, exp_k, genv, None)
            )
    elif (al_eq(hd, sym("vec-take")) or al_eq(hd, sym("vec-drop"))):
        if (not al_num_eq(alen, 2)):
            return cons(None, (str(hd) + " requires 2 args"))
        else:
            return xan_let_ok(
                (ar(xan_vc_eval_args_typed(args, [vec_exp, sym("int")], env, st, genv)))(),
                xan_t21c_eval_brs(hd, ar, exp_k, genv, None)
            )
    elif al_eq(hd, sym("vec-tail")):
        if (not al_num_eq(alen, 1)):
            return cons(None, "vec-tail requires 1 arg")
        else:
            return xan_let_ok(
                (ar(xan_vc_eval_args_typed(args, [vec_exp], env, st, genv)))(),
                xan_t21c_eval_brs(hd, ar, exp_k, genv, None)
            )
    else:
        return cons(None, ("Unsupported vector op: " + str(hd)))

