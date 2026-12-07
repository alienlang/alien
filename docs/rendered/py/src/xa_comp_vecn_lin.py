# [Alien pure view (python) | 81 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")

# Identifies the compound slot; atomic counts and type parameter terms are unchanged.
def xa_vlin_p(x):
    return (pairp(x) and al_equal(head(x), "lin"))

# Gives every variable an identity independent of its diagnostic spelling.
def xa_vlin_key(v):
    if al_truthy(xa_vecn_len_var_p(v)):
        k = xa_gtyp_uv_key(nth(1, v))
        return (("un:" if numberp(k) else "us:") + str(k))
    elif al_truthy(xa_vecn_len_rigid_p(v)):
        return ("r:" + xa_std_format_sexp(nth(1, v)))
    else:
        return ("s:" + v)

# Expands a valid slot into its constant and coefficient list for bounded arithmetic.
def xa_vlin_parts(x):
    if al_truthy(xa_vlin_p(x)):
        return tail(x)
    elif al_truthy(xa_vecn_int_lit_p(x)):
        return [x, None]
    elif (stringp(x) or al_truthy(xa_vecn_len_var_p(x)) or al_truthy(xa_vecn_len_rigid_p(x))):
        return [0, [cons(x, 1)]]
    else:
        return None

# Checks signed bounds without negating an arbitrary input first.
def xa_vlin_in_bound_p(x, lim):
    return (
        (al_bool((x >= (0 - lim))) and al_bool((x <= lim)))
        if al_truthy(xa_vecn_int_lit_p(x))
        else None
    )

# Adds signed coefficients by identity and drops zero terms immediately; `vk` is `v`'s identity key, computed once
# per insertion by the caller rather than on every step of the sorted walk.
def xa_vlin_insert(v, vk, c, ts, acc):
    if al_equal(c, 0):
        return cons(True, xa_append_fast(reverse(acc), ts))
    elif (ts is None):
        return cons(True, reverse(cons(cons(v, c), acc)))
    else:
        e = head(ts)
        ek = xa_vlin_key(head(e))
        if al_truthy(xa_rec_str_lt(vk, ek)):
            return cons(True, xa_append_fast(reverse(cons(cons(v, c), acc)), ts))
        elif al_truthy(xa_rec_str_lt(ek, vk)):
            return xa_vlin_insert(v, vk, c, tail(ts), cons(e, acc))
        else:
            n = (c + tail(e))
            if (xa_vlin_in_bound_p(n, 1073741824) is None):
                return None
            elif al_equal(n, 0):
                return cons(True, xa_append_fast(reverse(acc), tail(ts)))
            else:
                return cons(True, xa_append_fast(reverse(cons(cons(v, n), acc)), tail(ts)))

# Merges a bounded list of terms; a tagged result distinguishes cancellation from overflow.
def xa_vlin_insert_all(xs, ts):
    if (xs is None):
        return cons(True, ts)
    else:
        v = head(head(xs))
        c = tail(head(xs))
        r = (
            xa_vlin_insert(v, xa_vlin_key(v), c, ts, None)
            if al_truthy(xa_vlin_in_bound_p(c, 1073741824))
            else None
        )
        if (r is None):
            return None
        else:
            return xa_vlin_insert_all(tail(xs), tail(r))

# Checks the canonical coefficient budget after cancellations have been folded.
def xa_vlin_coeffs_in_bound_p(ts, lim):
    if (ts is None):
        return True
    elif al_truthy(xa_vlin_in_bound_p(tail(head(ts)), lim)):
        return xa_vlin_coeffs_in_bound_p(tail(ts), lim)
    else:
        return None

# Collapses a canonical coefficient list to an atomic slot whenever possible.
def xa_vlin_collapse(c, ts):
    if (ts is None):
        return c
    elif (al_equal(c, 0) and (tail(ts) is None) and al_equal(tail(head(ts)), 1)):
        return head(head(ts))
    else:
        return ["lin", c, ts]

# Canonicalizes a sum, widening rather than returning an over-budget inferred slot.
def xa_vlin_pack(c, terms):
    if (al_truthy(xa_vlin_in_bound_p(c, 1048576)) and (xa_list_len(terms) <= 16)):
        r = xa_vlin_insert_all(terms, None)
        if (al_truthy(r) and al_truthy(xa_vlin_coeffs_in_bound_p(tail(r), 1048576))):
            return xa_vlin_collapse(c, tail(r))
        else:
            return None
    else:
        return None

# Scales already bounded work terms; no unchecked wide multiplication can reach the compiler.
def xa_vlin_scale_terms(ts, k, acc):
    if (ts is None):
        return cons(True, reverse(acc))
    else:
        n = (k * tail(head(ts)))
        if al_truthy(xa_vlin_in_bound_p(n, 1073741824)):
            return xa_vlin_scale_terms(tail(ts), k, (acc if al_equal(n, 0) else cons(cons(head(head(ts)), n), acc)))
        else:
            return None

# Combines work forms before imposing the final canonical scale limit.
def xa_vlin_work_add(a, b):
    if (al_truthy(a) and al_truthy(b)):
        c = (head(a) + head(b))
        r = xa_vlin_insert_all(nth(1, b), nth(1, a))
        if (al_truthy(r) and al_truthy(xa_vlin_in_bound_p(c, 1073741824)) and (xa_list_len(tail(r)) <= 16)):
            return [c, tail(r)]
        else:
            return None
    else:
        return None

# Scales a work form within the intermediate limit, not the final declaration limit.
def xa_vlin_work_scale(a, k):
    if (al_truthy(a) and al_truthy(xa_vlin_in_bound_p(k, 1073741824))):
        c = (head(a) * k)
        r = xa_vlin_scale_terms(nth(1, a), k, None)
        if (al_truthy(r) and al_truthy(xa_vlin_in_bound_p(c, 1073741824))):
            return [c, tail(r)]
        else:
            return None
    else:
        return None

# Reifies a work result only when it is small enough to remain a static slot.
def xa_vlin_work_slot(w):
    if (al_truthy(w) and
        al_truthy(xa_vlin_in_bound_p(head(w), 1048576)) and
        al_truthy(xa_vlin_coeffs_in_bound_p(nth(1, w), 1048576))):
        return xa_vlin_collapse(head(w), nth(1, w))
    else:
        return None

# Computes a bounded affine sum for length inference.
def xa_vlin_add(a, b):
    return xa_vlin_work_slot(xa_vlin_work_add(xa_vlin_parts(a), xa_vlin_parts(b)))

# Computes a bounded affine difference for inference and entailment.
def xa_vlin_sub(a, b):
    return xa_vlin_work_slot(xa_vlin_work_add(xa_vlin_parts(a), xa_vlin_work_scale(xa_vlin_parts(b), -1)))

# Computes a bounded affine multiple for length inference.
def xa_vlin_scale(a, k):
    return xa_vlin_work_slot(xa_vlin_work_scale(xa_vlin_parts(a), k))

# C7 keeps budget failures identical across the parser and canonicalizer.
def xa_vlin_budget_error(expr):
    raise RuntimeError(("Type error: length " + (xa_std_format_sexp(expr) + " exceeds the length budget")))

# Names a negative literal or folded constant in a C1 diagnostic.
def xa_vlin_negative_error(n):
    raise RuntimeError(("Type error: length " + (str(n) + " is negative")))

# Scans operand nodes and source variable names, even variables that later cancel.
def xa_vlin_scan(pending, count, names, expr, signed):
    if (pending is None):
        ks = xa_avl_keys_stk([names], None)
        if (xa_list_len(ks) > 8):
            return xa_vlin_budget_error(expr)
        else:
            return ks
    elif ((count >= 32) or (tail(head(pending)) > 8)):
        return xa_vlin_budget_error(expr)
    else:
        node = head(head(pending))
        depth = tail(head(pending))
        r = tail(pending)
        nm = xa_vecn_len_sym_name(node)
        if (pairp(node) and al_truthy(xa_proper_list_p(node))):
            return xa_vlin_scan(xa_vlin_push_nodes(tail(node), (depth + 1), r), (count + 1), names, expr, signed)
        elif (al_truthy(xa_vecn_int_lit_p(node)) and (not al_truthy(signed)) and (node < 0)):
            return xa_vlin_negative_error(node)
        else:
            return xa_vlin_scan(r, (count + 1), (xa_avl_put(nm, True, names) if al_truthy(nm) else names), expr, signed)

# Adds the operands of one application to the bounded parser worklist.
def xa_vlin_push_nodes(xs, depth, acc):
    if (xs is None):
        return acc
    else:
        return xa_vlin_push_nodes(tail(xs), depth, cons(cons(head(xs), depth), acc))

# Normalizes a subexpression while preserving the larger intermediate limit.
def xa_vlin_parse_work(x, expr, signed):
    nm = xa_vecn_len_sym_name(x)
    if al_truthy(xa_vlin_in_bound_p(x, 1048576)):
        return [x, None]
    elif al_truthy(xa_vecn_int_lit_p(x)):
        return xa_vlin_budget_error(expr)
    elif al_truthy(nm):
        return [0, [cons(nm, 1)]]
    elif (pairp(x) and al_truthy(xa_proper_list_p(x))):
        return xa_vlin_parse_op(x, expr, signed)
    else:
        raise RuntimeError(("Type error: " + (xa_std_format_sexp(x) + " is not a length operator; lengths use +, - and * by an integer literal")))

# Reduces a variadic sum after syntactic arity has been checked.
def xa_vlin_parse_sum(xs, w, expr, signed):
    if ((xs is None) or (w is None)):
        return w
    else:
        return xa_vlin_parse_sum(tail(xs), xa_vlin_work_add(w, xa_vlin_parse_work(head(xs), expr, signed)), expr, signed)

# Enforces the only three operations permitted in a vector length expression.
def xa_vlin_parse_op(x, expr, signed):
    op = str(head(x))
    xs = tail(x)
    n = xa_list_len(xs)
    if al_equal(op, "+"):
        if ((n >= 2) and (n <= 8)):
            return xa_vlin_parse_sum(xs, [0, None], expr, signed)
        else:
            return xa_vlin_budget_error(expr)
    elif al_equal(op, "-"):
        if al_equal(n, 2):
            return xa_vlin_work_add(xa_vlin_parse_work(head(xs), expr, signed), xa_vlin_work_scale(xa_vlin_parse_work(nth(1, xs), expr, signed), -1))
        else:
            return xa_vlin_budget_error(expr)
    elif al_equal(op, "*"):
        if (not al_equal(n, 2)):
            return xa_vlin_budget_error(expr)
        elif al_truthy(xa_vlin_in_bound_p(head(xs), 1048576)):
            return xa_vlin_work_scale(xa_vlin_parse_work(nth(1, xs), expr, signed), head(xs))
        elif al_truthy(xa_vlin_in_bound_p(nth(1, xs), 1048576)):
            return xa_vlin_work_scale(xa_vlin_parse_work(head(xs), expr, signed), nth(1, xs))
        elif (al_truthy(xa_vecn_int_lit_p(head(xs))) or al_truthy(xa_vecn_int_lit_p(nth(1, xs)))):
            return xa_vlin_budget_error(expr)
        else:
            raise RuntimeError(("Type error: nonlinear length " + (xa_std_format_sexp(x) + ": a length may multiply a variable only by a non-negative integer literal")))
    else:
        raise RuntimeError(("Type error: " + (op + " is not a length operator; lengths use +, - and * by an integer literal")))

# Parses a declaration and retains its original variables for declaration and role checks.
def xa_vlin_parse_data(expr, signed):
    names = xa_vlin_scan([cons(expr, 1)], 0, None, expr, signed)
    slot = xa_vlin_work_slot(xa_vlin_parse_work(expr, expr, signed))
    if (slot is None):
        return xa_vlin_budget_error(expr)
    elif ((not al_truthy(signed)) and numberp(slot) and (slot < 0)):
        return xa_vlin_negative_error(slot)
    else:
        return [slot, names]

# Normalizes a surface length with the declaration grammar and work budget.
def xa_vlin_parse(expr):
    return head(xa_vlin_parse_data(expr, None))

# Prints the stable name of a term; flexible ids without a source name stay anonymous.
def xa_vlin_name(v):
    if stringp(v):
        return v
    elif (al_truthy(xa_vecn_len_rigid_p(v)) and stringp(nth(1, v))):
        return nth(1, v)
    else:
        return "_"

# Builds a sum of at most eight operands per node via right-associated chunks of seven.
def xa_vlin_sum_tail(xs, n, acc):
    if (xs is None):
        return reverse(acc)
    elif al_equal(n, 0):
        return reverse(cons(xa_vlin_sum_tree(xs), acc))
    else:
        return xa_vlin_sum_tail(tail(xs), (n - 1), cons(head(xs), acc))

# Gives zero and singleton sums their atomic spelling.
def xa_vlin_sum_tree(xs):
    if (xs is None):
        return 0
    elif (tail(xs) is None):
        return head(xs)
    elif (xa_list_len(xs) <= 8):
        return cons(sym("+"), xs)
    else:
        return cons(sym("+"), xa_vlin_sum_tail(xs, 7, None))

# Generates one of the signed, positive or negated-negative term lists.
def xa_vlin_print_terms(ts, sign, acc):
    if (ts is None):
        return reverse(acc)
    else:
        it = head(ts)
        c = tail(it)
        v = string_to_symbol(xa_vlin_name(head(it)))
        k = ((0 - c) if al_equal(sign, -1) else c)
        return xa_vlin_print_terms(tail(ts), sign, (
            cons((v if al_equal(k, 1) else [sym("*"), k, v]), acc)
            if (al_equal(sign, 0) or (k > 0))
            else acc
        ))

# Separates negative terms so all surface literals and multipliers stay non-negative.
def xa_vlin_user_tree(x):
    w = xa_vlin_parts(x)
    c = head(w)
    ts = nth(1, w)
    ps = xa_vlin_print_terms(ts, 1, ([c] if (c > 0) else None))
    ns = xa_vlin_print_terms(ts, -1, ([(0 - c)] if (c < 0) else None))
    if (ns is None):
        return xa_vlin_sum_tree(ps)
    else:
        return [sym("-"), xa_vlin_sum_tree(ps), xa_vlin_sum_tree(ns)]

# Produces parser-valid diagnostic and XIF text without exposing the descriptor format.
def xa_vlin_fmt_user(x):
    return xa_std_format_sexp(xa_vlin_user_tree(x))

# Encodes a canonical slot using the uppercase prefix unreachable by lowercase names.
def xa_vlin_desc_suffix(x):
    c = nth(1, x)
    ts = nth(2, x)
    xs = xa_vlin_print_terms(ts, 0, (None if al_equal(c, 0) else [c]))
    return ("#L:" + xa_std_format_sexp(xa_vlin_sum_tree(xs)))

# Detects the compound encoding without confusing it with a bar-quoted length name.
def xa_vlin_desc_suffix_p(s):
    return ((string_eq_at(s, 0, "#L:") if (al_len(s) >= 3) else None) if stringp(s) else None)

# Reads only a compound descriptor's suffix, never source text supplied by a user.
def xa_vlin_desc_parse(s):
    if al_truthy(xa_vlin_desc_suffix_p(s)):
        return head(xa_vlin_parse_data(head(xa_std_parse_lisp(al_sub(s, 3, al_len(s)))), True))
    else:
        return None

# Recognizes a sum whose constant and every coefficient are non-negative.
def xa_vlin_work_nonneg_p(w):
    return ((xa_vlin_terms_nonneg_p(nth(1, w)) if (head(w) >= 0) else None) if al_truthy(w) else None)

# Tests positivity over length variables, all of which denote non-negative integers.
def xa_vlin_terms_nonneg_p(ts):
    if (ts is None):
        return True
    elif (tail(head(ts)) > 0):
        return xa_vlin_terms_nonneg_p(tail(ts))
    else:
        return None

# Tests a length for non-negativity without any other signature hypothesis.
def xa_vlin_nonneg_syn_p(x):
    return xa_vlin_work_nonneg_p(xa_vlin_parts(x))

# Uses one signature fact at a time, avoiding optimistic combinations of inequalities.
def xa_vlin_nonneg_facts(w, fs):
    if (fs is None):
        return None
    elif al_truthy(xa_vlin_work_nonneg_p(xa_vlin_work_add(w, xa_vlin_work_scale(xa_vlin_parts(head(fs)), -1)))):
        return True
    else:
        return xa_vlin_nonneg_facts(w, tail(fs))

# Entails non-negativity from the orthant or one already established signature fact.
def xa_vlin_nonneg_p(x, facts):
    w = xa_vlin_parts(x)
    return al_or(xa_vlin_work_nonneg_p(w), lambda: xa_vlin_nonneg_facts(w, facts))

# Rejects a compound length anywhere inside a record field before record metadata is normalized.
def xa_vlin_check_record_fields(pending):
    if (pending is None):
        return True
    else:
        x = head(pending)
        r = tail(pending)
        p = xa_vecn_parse(x)
        if (al_truthy(p) and pairp(nth(2, p))):
            raise RuntimeError(("Type error: record field length " + (xa_std_format_sexp(nth(2, p)) + " must be a length variable or a literal")))
        elif pairp(x):
            return xa_vlin_check_record_fields(cons(head(x), cons(tail(x), r)))
        else:
            return xa_vlin_check_record_fields(r)

# Validates every source variable, including one cancelled by canonicalization.
def xa_vlin_check_names(ns, typ, stbl, isstypes, tpset, allow_alltp):
    if (ns is None):
        return True
    elif al_truthy(xa_vecn_len_declared_p(head(ns), stbl, isstypes, tpset, allow_alltp)):
        return xa_vlin_check_names(tail(ns), typ, stbl, isstypes, tpset, allow_alltp)
    else:
        raise RuntimeError(("Type error: undeclared length parameter " + (head(ns) + (" in " + xa_std_format_sexp(typ)))))

# Encodes the normalized surface length with the old encodings for atomic results.
def xa_vlin_norm_len(expr, typ, stbl, isstypes, tpset, allow_alltp):
    parsed = xa_vlin_parse_data(expr, None)
    x = head(parsed)
    _ = xa_vlin_check_names(nth(1, parsed), typ, stbl, isstypes, tpset, allow_alltp)
    if al_truthy(xa_vlin_p(x)):
        return xa_vlin_desc_suffix(x)
    elif stringp(x):
        return xa_vecn_sym_suffix(x)
    else:
        return x

# Pushes all names of a compound length into the existing type-parameter role scan.
def xa_vlin_role_items(names, rem):
    if (names is None):
        return rem
    else:
        return xa_vlin_role_items(tail(names), cons(cons(string_to_symbol(head(names)), True), rem))

# Converts a canonical surface name to the enclosing unifier's rigid or flexible identity.
def xa_vlin_raw_name(nm, rawt, tmap, st0):
    hit = xa_avl_get(nm, tmap)
    if al_truthy(hit):
        return tail(hit)
    elif al_truthy(xa_sb_has_p(nm, xa_sb_get_val(" ?all_tparams", st0))):
        return ["tp", nm]
    else:
        raise RuntimeError(("Type error: undeclared length parameter " + (nm + (" in " + xa_std_format_sexp(rawt)))))

# Maps each declared coefficient onto a unifier term before sorting by identity again.
def xa_vlin_raw_terms(ts, rawt, tmap, st0, acc):
    if (ts is None):
        return acc
    else:
        it = head(ts)
        return xa_vlin_raw_terms(tail(ts), rawt, tmap, st0, cons(cons(xa_vlin_raw_name(head(it), rawt, tmap, st0), tail(it)), acc))

# Normalizes a raw length in the generic checker and looks up all its source names.
def xa_vlin_raw_len(expr, rawt, tmap, st0):
    parsed = xa_vlin_parse_data(expr, None)
    x = head(parsed)
    if al_truthy(xa_vlin_p(x)):
        return xa_vlin_pack(nth(1, x), xa_vlin_raw_terms(nth(2, x), rawt, tmap, st0, None))
    elif stringp(x):
        return xa_vlin_raw_name(x, rawt, tmap, st0)
    else:
        return x

# Recovers a compound slot from a normalized vector kind, looking through nullability.
def xa_vlin_ptype_lin(pt):
    return xa_vlin_desc_parse(xa_vecn_desc_suffix((al_sub(pt, 4, al_len(pt)) if al_truthy(xa_vecn_ptype_opt_p(pt)) else pt)))

# Recognizes normalized unions, including nullable unions represented as a pair.
def xa_vlin_ptype_union_p(pt):
    return al_or(xa_air_l_ty_or_p(pt), lambda: xa_air_l_ty_opt_p(pt))

# Collects normalized compound members from a type with runtime union dispatch.
def xa_vlin_union_slots(members, acc):
    if (members is None):
        return reverse(acc)
    else:
        x = xa_vlin_ptype_lin(head(members))
        return xa_vlin_union_slots(tail(members), (cons(x, acc) if al_truthy(x) else acc))

# Lists all vector lengths directly guarded by a normalized parameter or return type.
def xa_vlin_ptype_slots(pt):
    x = xa_vlin_ptype_lin(pt)
    if al_truthy(x):
        return [x]
    elif al_truthy(xa_vlin_ptype_union_p(pt)):
        return xa_vlin_union_slots(tail(xa_air_l_ty_flatten(pt)), None)
    else:
        return None

# Marks union occurrences as conditional so they cannot anchor an unrelated comparison.
def xa_vlin_union_occs(slots, p, acc):
    if (slots is None):
        return acc
    else:
        return xa_vlin_union_occs(tail(slots), p, cons([p, head(slots), True, sym("union")], acc))

# Validates all variables before dead function elimination, with the declared type in diagnostics.
def xa_vlin_chk_anchored(slots, tbl, raw):
    if (slots is None):
        return True
    else:
        _ = xa_vlin_chk_anchor_names(nth(2, head(slots)), tbl, raw)
        return xa_vlin_chk_anchored(tail(slots), tbl, raw)

# Verifies each variable in one signature length has a guaranteed-present anchor.
def xa_vlin_chk_anchor_names(terms, tbl, raw):
    if (terms is None):
        return True
    else:
        v = head(head(terms))
        if al_truthy(xa_avl_get(v, tbl)):
            return xa_vlin_chk_anchor_names(tail(terms), tbl, raw)
        else:
            raise RuntimeError(("Type error: length parameter " + (v + (" in " + (xa_std_format_sexp(raw) + (" has no guaranteed-present anchor; give some non-nullable parameter the length " + v))))))

# Walks the parameter list with raw syntax for any missing-anchor diagnostic.
def xa_vlin_chk_param_anchors(pts, rawpts, tbl):
    if (pts is None):
        return True
    else:
        _ = xa_vlin_chk_anchored(xa_vlin_ptype_slots(head(pts)), tbl, (head(rawpts) if al_truthy(rawpts) else head(pts)))
        return xa_vlin_chk_param_anchors(tail(pts), (tail(rawpts) if al_truthy(rawpts) else None), tbl)

# Checks the complete declared signature even if a private function is never called.
def xa_vlin_check_signature(params, pts, rtype, rawpts, rawret):
    rl = xa_vlin_ptype_slots(rtype)
    if (al_truthy(rl) or al_truthy(xa_vlin_params_p(pts))):
        rp = xa_air_l_cmod_rev_param_types(params, pts, None, None)
        tbl = xa_vlin_anchor_map(params, pts, xa_vecn_prefix_occs(head(rp), tail(rp), None))
        _ = xa_vlin_chk_param_anchors(pts, rawpts, tbl)
        rn = xa_vecn_ptype_sym(rtype)
        if al_truthy(rn):
            return xa_vlin_chk_anchor_names([cons(rn, 1)], tbl, rawret)
        else:
            return xa_vlin_chk_anchored(rl, tbl, rawret)
    else:
        return True

# Distinguishes direct record fields from nested reads that cannot introduce an anchor.
def xa_vlin_direct_p(exp, param):
    return (
        al_equal(exp, param) or
        (pairp(exp) and (al_eq(head(exp), sym("__xa_b_map-get")) and al_equal(nth(1, exp), param)))
    )

# Collects the leftmost guaranteed atomic anchor for each name.
def xa_vlin_atomic_anchors(occs, p, tbl):
    if (occs is None):
        return tbl
    else:
        o = head(occs)
        v = nth(1, o)
        e = nth(0, o)
        return xa_vlin_atomic_anchors(tail(occs), p, (
            xa_avl_put(v, [[sym("__xa_b_len"), e], None, None], tbl)
            if (stringp(v) and
                (nth(2, o) is None) and
                al_truthy(xa_vlin_direct_p(e, p)) and
                (xa_avl_get(v, tbl) is None))
            else tbl
        ))

# Counts occurrences in the other parameters, excluding the potential self-anchor.
def xa_vlin_mentioned_p(v, occs):
    if (occs is None):
        return None
    else:
        x = nth(1, head(occs))
        return (
            True
            if al_equal(v, x)
            else al_or(
                (assoc(v, nth(2, x)) if al_truthy(xa_vlin_p(x)) else None),
                lambda: xa_vlin_mentioned_p(v, tail(occs))
            )
        )

# Installs a self-anchor only for a sole positive multiple of a single name.
def xa_vlin_self_anchor(o, os, tbl):
    x = nth(1, o)
    ts = (nth(2, x) if al_truthy(xa_vlin_p(x)) else None)
    if (pairp(ts) and
        (tail(ts) is None) and
        (nth(2, o) is None) and
        (tail(head(ts)) > 0) and
        (xa_avl_get(head(head(ts)), tbl) is None) and
        (xa_vlin_mentioned_p(head(head(ts)), os) is None)):
        v = head(head(ts))
        k = tail(head(ts))
        c = nth(1, x)
        p = nth(0, o)
        n = [sym("__xa_b_len"), p]
        d = [sym("__xa_b_fx-"), n, c]
        g = [sym("__xa_b_fx>="), n, c]
        test = (g if al_equal(k, 1) else [sym("and"), g, [sym("__xa_b_fx="), [sym("__xa_b_fxmod"), d, k], 0]])
        value = (d if al_equal(k, 1) else [sym("__xa_b_fx/"), d, k])
        return xa_avl_put(v, [value, p, test], tbl)
    else:
        return tbl

# Scans the full signature for required atomic anchors before considering self-anchors.
def xa_vlin_anchor_atoms(params, pts, tbl):
    if ((params is None) or (pts is None)):
        return tbl
    else:
        return xa_vlin_anchor_atoms(tail(params), tail(pts), xa_vlin_atomic_anchors(xa_vecn_occs_of(head(params), head(pts)), head(params), tbl))

# Looks for self-anchors in source order and excludes every other signature occurrence.
def xa_vlin_anchor_selves(os, before, tbl):
    if (os is None):
        return tbl
    else:
        o = head(os)
        tbl1 = (
            xa_vlin_self_anchor(o, xa_append_fast(before, tail(os)), tbl)
            if al_truthy(xa_vlin_p(nth(1, o)))
            else tbl
        )
        return xa_vlin_anchor_selves(tail(os), cons(o, before), tbl1)

# Maps each established length name to (value, self-anchor parameter, prerequisite guard).
def xa_vlin_anchor_map(params, pts, os):
    return xa_vlin_anchor_selves(os, None, xa_vlin_anchor_atoms(params, pts, None))

# Reports C3 rather than letting any nullable or missing parameter fabricate a length.
def xa_vlin_anchor_value(v, tbl, x):
    entry = xa_avl_get(v, tbl)
    if al_truthy(entry):
        return nth(1, entry)
    else:
        raise RuntimeError(("Type error: length parameter " + (v + (" in " + (xa_vlin_fmt_user(x) + (" has no guaranteed-present anchor; give some non-nullable parameter the length " + v))))))

# Expands each product with exact integer arithmetic, never wrapping fixnum multiplication.
def xa_vlin_guard_terms(ts, tbl, x, acc):
    if (ts is None):
        return reverse(acc)
    else:
        it = head(ts)
        v = xa_vlin_anchor_value(head(it), tbl, x)
        k = tail(it)
        return xa_vlin_guard_terms(tail(ts), tbl, x, cons((v if al_equal(k, 1) else [sym("__xa_b_*"), k, v]), acc))

# Builds binary exact addition so the lowering can recognize every runtime relation.
def xa_vlin_guard_sum(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_vlin_guard_sum(tail(xs), (head(xs) if al_equal(acc, 0) else [sym("__xa_b_+"), acc, head(xs)]))

# Substitutes the established anchors into a canonical runtime length relation.
def xa_vlin_guard_expr(x, tbl):
    w = xa_vlin_parts(x)
    return xa_vlin_guard_sum(xa_vlin_guard_terms(nth(1, w), tbl, x, None), head(w))

# Finds the prerequisite of a self-anchor, if this occurrence introduced one.
def xa_vlin_self_guard(o, tbl):
    x = nth(1, o)
    ts = (nth(2, x) if al_truthy(xa_vlin_p(x)) else None)
    ent = (xa_avl_get(head(head(ts)), tbl) if (al_truthy(ts) and (tail(ts) is None)) else None)
    if (al_truthy(ent) and al_equal(nth(2, ent), nth(0, o))):
        return nth(3, ent)
    else:
        return None

# Keeps bounds comparisons behind their vector kind and any nullable presence check.
def xa_vlin_param_relation(o, tbl):
    p = nth(0, o)
    x = nth(1, o)
    e = xa_vlin_guard_expr(x, tbl)
    eqg = [sym("__xa_b_="), [sym("__xa_b_len"), p], e]
    g = ([sym("or"), [sym("__xa_b_null"), p], eqg] if al_truthy(nth(2, o)) else eqg)
    if al_truthy(xa_vlin_nonneg_syn_p(x)):
        return g
    else:
        return [sym("and"), [sym("__xa_b_>="), e, 0], g]

# Adds return-only non-negativity after validating that all its variables are anchored.
def xa_vlin_return_pre(x, tbl):
    if (x is None):
        return None
    else:
        e = xa_vlin_guard_expr(x, tbl)
        if al_truthy(xa_vlin_nonneg_syn_p(x)):
            return None
        else:
            return [sym("__xa_b_>="), e, 0]

# Accumulates the two phases separately so source parameter order cannot affect anchors.
def xa_vlin_param_guards(os, tbl, as_, rs):
    if (os is None):
        return cons(reverse(as_), reverse(rs))
    else:
        o = head(os)
        x = nth(1, o)
        s = xa_vlin_self_guard(o, tbl)
        if al_truthy(s):
            return xa_vlin_param_guards(tail(os), tbl, cons(s, as_), rs)
        elif al_eq(xa_nth_safe(3, o), sym("union")):
            return xa_vlin_param_guards(tail(os), tbl, as_, rs)
        elif al_truthy(xa_vlin_p(x)):
            return xa_vlin_param_guards(tail(os), tbl, as_, cons(xa_vlin_param_relation(o, tbl), rs))
        else:
            return xa_vlin_param_guards(tail(os), tbl, as_, rs)

# Wraps a phase's checks around the body without evaluating it on failure.
def xa_vlin_wrap_check(gs, body):
    g = xa_vecn_conj_list(gs)
    if (g is None):
        return body
    else:
        return [[sym("if"), g, xa_air_l_cmod_body_expr(body), [sym("__xa_b_error"), "Runtime type error\n"]]]

# Tests whether any normalized parameter type carries a compound length.
def xa_vlin_params_p(pts):
    return (
        al_or(xa_vlin_ptype_slots(head(pts)), lambda: xa_vlin_params_p(tail(pts)))
        if al_truthy(pts)
        else None
    )

# Guards a union alternative's kind before reading a vector length for that alternative.
def xa_vlin_union_guards(p, ms, tbl, captures, cmod, acc):
    if (ms is None):
        return reverse(acc)
    else:
        m = head(ms)
        x = xa_vlin_ptype_lin(m)
        g = xa_air_l_cmod_member_guard_expr(p, m, cmod)
        if (g is None):
            return [True]
        else:
            e = (None if (x is None) else (tail(xa_avl_get(xa_vlin_desc_suffix(x), captures)) if al_truthy(captures) else xa_vlin_guard_expr(x, tbl)))
            h = (g if (e is None) else [sym("and"), g, [sym("__xa_b_="), [sym("__xa_b_len"), p], e]])
            return xa_vlin_union_guards(p, tail(ms), tbl, captures, cmod, cons(h, acc))

# Retains nullable short-circuiting and the normal union member order.
def xa_vlin_union_guard(p, pt, tbl, captures, cmod):
    fl = xa_air_l_ty_flatten(pt)
    gs = xa_vlin_union_guards(p, tail(fl), tbl, captures, cmod, None)
    return cons(sym("or"), (cons([sym("__xa_b_null"), p], gs) if al_truthy(head(fl)) else gs))

# Builds the entry checks for compound lengths nested in guarded union alternatives.
def xa_vlin_union_param_guards(ps, pts, tbl, cmod, acc):
    if ((ps is None) or (pts is None)):
        return reverse(acc)
    else:
        pt = head(pts)
        xs = (xa_vlin_ptype_slots(pt) if al_truthy(xa_vlin_ptype_union_p(pt)) else None)
        return xa_vlin_union_param_guards(tail(ps), tail(pts), tbl, cmod, (
            cons(
                xa_vlin_union_guard(head(ps), pt, tbl, None, cmod),
                xa_append_fast(reverse(xa_vlin_return_pres(xs, tbl, None)), acc)
            )
            if al_truthy(xs)
            else acc
        ))

# Builds a non-negative precondition for each required return length.
def xa_vlin_return_pres(xs, tbl, acc):
    if (xs is None):
        return reverse(acc)
    else:
        g = xa_vlin_return_pre(head(xs), tbl)
        return xa_vlin_return_pres(tail(xs), tbl, (cons(g, acc) if al_truthy(g) else acc))

# Wraps a whole mixed signature in kind, anchor and relational checks, in that order.
def xa_vlin_wrap_param_guards(rparams, rptypes, body, cmod, rtype):
    rl = xa_vlin_ptype_slots(rtype)
    if (not (al_truthy(rl) or al_truthy(xa_vlin_params_p(rptypes)))):
        return xa_air_l_cmod_wrap_param_guards_rev(rparams, rptypes, body, cmod)
    else:
        ps = reverse(rparams)
        pts = reverse(rptypes)
        os = xa_vecn_prefix_occs(rparams, rptypes, None)
        tbl = xa_vlin_anchor_map(ps, pts, os)
        phases = xa_vlin_param_guards(os, tbl, None, None)
        unions = xa_vlin_union_param_guards(ps, pts, tbl, cmod, None)
        relations = xa_append_fast(tail(phases), xa_append_fast(unions, xa_vlin_return_pres(rl, tbl, None)))
        return xa_air_l_cmod_wrap_param_guards_rev(
            rparams,
            rptypes,
            xa_vlin_wrap_check(head(phases), xa_vlin_wrap_check(relations, body)),
            cmod
        )

# Snapshots the expected lengths once before any union-returning body can rebind its arguments.
def xa_vlin_union_captures(xs, tbl, gid, bindings, captures):
    if (xs is None):
        return cons(reverse(bindings), captures)
    else:
        x = head(xs)
        key = xa_vlin_desc_suffix(x)
        sym_2 = string_to_symbol(("__xa_vlin_expected_" + str(gid)))
        return xa_vlin_union_captures(tail(xs), tbl, (gid + 1), cons([sym_2, xa_vlin_guard_expr(x, tbl)], bindings), xa_avl_put(key, sym_2, captures))

# Enforces a compound length on the chosen return alternative, keeping the value single-evaluated.
def xa_vlin_wrap_ret_union(body, rtype, params, pts, cmod):
    xs = (xa_vlin_ptype_slots(rtype) if al_truthy(xa_vlin_ptype_union_p(rtype)) else None)
    if (xs is None):
        return body
    else:
        rp = xa_air_l_cmod_rev_param_types(params, pts, None, None)
        tbl = xa_vlin_anchor_map(params, pts, xa_vecn_prefix_occs(head(rp), tail(rp), None))
        lns = xa_vlin_union_captures(xs, tbl, 0, None, None)
        guard = xa_vlin_union_guard(sym("__air_ret"), rtype, tbl, tail(lns), cmod)
        return [
            [
                sym("let"),
                head(lns),
                [
                    sym("let"),
                    [[sym("__air_ret"), xa_air_l_cmod_body_expr(body)]],
                    [sym("if"), guard, sym("__air_ret"), [sym("__xa_b_error"), "Runtime type error\n"]]
                ]
            ]
        ]

# Finds the expected return length even when its atomic name was introduced by a self-anchor.
def xa_vlin_ret_expected(rtype, params, pts):
    rl = xa_vlin_ptype_lin(rtype)
    rn = xa_vecn_ptype_sym(rtype)
    if (al_truthy(rl) or (al_truthy(rn) and al_truthy(xa_vlin_params_p(pts)))):
        rp = xa_air_l_cmod_rev_param_types(params, pts, None, None)
        tbl = xa_vlin_anchor_map(params, pts, xa_vecn_prefix_occs(head(rp), tail(rp), None))
        ent = (xa_avl_get(rn, tbl) if al_truthy(rn) else None)
        if al_truthy(rl):
            return xa_vlin_guard_expr(rl, tbl)
        elif al_truthy(ent):
            return nth(1, ent)
        else:
            return None
    else:
        return None

# Captures the expected return length before the body could rebind an input parameter.
def xa_vlin_wrap_ret_expected(body, rtype, expected):
    pt = (al_sub(rtype, 4, al_len(rtype)) if al_truthy(xa_vecn_ptype_opt_p(rtype)) else rtype)
    kind = xa_typ_vecn_kind(pt)
    kguard = (
        [sym("__xa_plain_vec_p"), sym("__air_ret")]
        if al_equal(kind, "vec")
        else [string_to_symbol(("__xa_b_" + (kind + "p"))), sym("__air_ret")]
    )
    g0 = [
        sym("and"),
        kguard,
        [sym("__xa_b_="), [sym("__xa_b_len"), sym("__air_ret")], sym("__xa_vlin_expected")]
    ]
    g = (
        [sym("or"), [sym("__xa_b_null"), sym("__air_ret")], g0]
        if al_truthy(xa_vecn_ptype_opt_p(rtype))
        else g0
    )
    return [
        [
            sym("let"),
            [[sym("__xa_vlin_expected"), expected]],
            [
                sym("let"),
                [[sym("__air_ret"), xa_air_l_cmod_body_expr(body)]],
                [sym("if"), g, sym("__air_ret"), [sym("__xa_b_error"), "Runtime type error\n"]]
            ]
        ]
    ]

