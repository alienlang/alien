# [Alien pure view (python) | 165 fns, 0 structs | 0 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Pushes a sequence onto the FBIP linear-spine verifier stack, passing `tail` only to the final expression.
def xa_o2_lin_push_seq(xs, tail_2, active, shad, stk):
    if (xs is None):
        return stk
    elif (tail(xs) is None):
        return cons([head(xs), tail_2, active, shad], stk)
    else:
        return xa_o2_lin_push_seq(tail(xs), tail_2, active, shad, cons([head(xs), None, active, shad], stk))

# Pushes non-tail expressions onto the FBIP linear-spine verifier stack.
def xa_o2_lin_push_all_nontail(xs, active, shad, stk):
    if (xs is None):
        return stk
    else:
        return xa_o2_lin_push_all_nontail(tail(xs), active, shad, cons([head(xs), None, active, shad], stk))

# Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP linear-spine verifier stack.
def xa_o2_lin_push_cond(cls, tail_2, active, shad, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        elif (tail(cl) is None):
            return xa_o2_lin_push_cond(tail(cls), tail_2, active, shad, cons([head(cl), None, active, shad], stk))
        else:
            return xa_o2_lin_push_cond(tail(cls), tail_2, active, shad, cons([head(cl), None, active, shad], xa_o2_lin_push_seq(tail(cl), tail_2, active, shad, stk)))

# Validates and pushes `case` clause bodies onto the FBIP linear-spine verifier stack.
def xa_o2_lin_push_case(cls, tail_2, active, shad, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            return xa_o2_lin_push_case(tail(cls), tail_2, active, shad, xa_o2_lin_push_seq(tail(cl), tail_2, active, shad, stk))

# Finds a `let` binding `(tl (cdr active))` that transfers linear-spine ownership from `active` to `tl`.
def xa_o2_lin_find_cdr_alias(bnds, active, shad, idx):
    if ((bnds is None) or (not (xa_sb_has_p("cdr", shad) is None))):
        return None
    else:
        b = head(bnds)
        if al_truthy(xa_o2_is_cdr_of_p(nth(1, b), active)):
            return cons(idx, str(xa_mac_bnd_var(b)))
        else:
            return xa_o2_lin_find_cdr_alias(tail(bnds), active, shad, (idx + 1))

# Collects all `let` RHSs other than the `cdr`-transfer binding for non-tail linearity checking.
def xa_o2_lin_other_rhss(bnds, skip, idx, acc):
    if (bnds is None):
        return reverse(acc)
    elif al_equal(idx, skip):
        return xa_o2_lin_other_rhss(tail(bnds), skip, (idx + 1), acc)
    else:
        return xa_o2_lin_other_rhss(tail(bnds), skip, (idx + 1), cons(nth(1, head(bnds)), acc))

# FBIP linear-spine step for `let`: handles ownership transfer via `(tl (cdr active))` when `active` is dead afterward.
def xa_o2_lin_let(args, tail_2, active, shad, rem):
    if ((pairp(args) is None) or
        (pairp(tail(args)) is None) or
        (xa_o2_sc_let_bnds_ok_p(head(args)) is None)):
        return None
    else:
        bnds = head(args)
        lbody = tail(args)
        nshad = xa_sym_set_add_list(xa_cap_let_names(bnds, None), shad)
        ahit = (xa_o2_lin_find_cdr_alias(bnds, active, shad, 0) if al_truthy(active) else None)
        if (ahit is None):
            isshad = (xa_o2_bnd_names_has_p(bnds, active) if al_truthy(active) else None)
            nact = (None if al_truthy(isshad) else active)
            s1 = xa_o2_lin_push_seq(lbody, tail_2, nact, nshad, rem)
            return cons(True, xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(bnds, None), active, shad, s1))
        else:
            aidx = head(ahit)
            aname = tail(ahit)
            if al_truthy(xa_o2_let_other_binds_p(bnds, aidx, 0, aname)):
                return None
            elif ((not al_equal(aname, active)) and al_truthy(xa_exprs_use_var_p(lbody, active))):
                return None
            else:
                orhs = xa_o2_lin_other_rhss(bnds, aidx, 0, None)
                s1 = xa_o2_lin_push_seq(lbody, tail_2, aname, nshad, rem)
                return cons(True, xa_o2_lin_push_all_nontail(orhs, active, shad, s1))

# FBIP linear-spine step for `let*`: tracks sequential `cdr` ownership transfer and variable shadowing.
def xa_o2_lin_letstar(args, tail_2, active, shad, rem):
    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
        return None
    else:
        bnds = head(args)
        lbody = tail(args)
        if (bnds is None):
            return cons(True, xa_o2_lin_push_seq(lbody, tail_2, active, shad, rem))
        else:
            b0 = head(bnds)
            if ((pairp(b0) is None) or (pairp(tail(b0)) is None) or (symbolp(xa_mac_bnd_var(b0)) is None)):
                return None
            else:
                v0 = str(xa_mac_bnd_var(b0))
                rhs0 = nth(1, b0)
                rest = tail(bnds)
                rscope = (lbody if (rest is None) else [cons(sym("let*"), cons(rest, lbody))])
                nshad = xa_avl_put(v0, True, shad)
                if (al_truthy(active) and
                    (xa_sb_has_p("cdr", shad) is None) and
                    al_truthy(xa_o2_is_cdr_of_p(rhs0, active))):
                    if ((not al_equal(v0, active)) and al_truthy(xa_exprs_use_var_p(rscope, active))):
                        return None
                    else:
                        return cons(True, xa_o2_lin_push_seq(rscope, tail_2, v0, nshad, rem))
                else:
                    nact = (None if (al_truthy(active) and al_equal(v0, active)) else active)
                    s1 = xa_o2_lin_push_seq(rscope, tail_2, nact, nshad, rem)
                    return cons(True, cons([rhs0, None, active, shad], s1))

# Classifies parameter `k` in a self-TCO call as pass-through (`0`), `(cons e active)` (`1`), or reusable
# `(cons e (cdr active))` (`2`).
def xa_o2_lin_self_arg_k(ak, active, shad):
    if al_truthy(xa_o2_is_var_p(ak, active)):
        return cons(0, None)
    elif ((xa_sb_has_p("cdr", shad) is None) and al_truthy(xa_o2_is_cdr_of_p(ak, active))):
        return cons(0, None)
    elif (pairp(ak) and
        symbolp(head(ak)) and
        al_equal(str(head(ak)), "cons") and
        (xa_sb_has_p("cons", shad) is None) and
        al_equal(xa_list_len(tail(ak)), 2)):
        e = nth(1, ak)
        tl = nth(2, ak)
        if al_truthy(xa_o2_is_var_p(tl, active)):
            return cons(1, e)
        elif ((xa_sb_has_p("cdr", shad) is None) and al_truthy(xa_o2_is_cdr_of_p(tl, active))):
            return cons(2, e)
        else:
            return None
    else:
        return None

# Pushes all self-TCO call arguments other than linear parameter `k` as non-tail escape checks.
def xa_o2_lin_push_other_args(args, idx, k, active, shad, stk):
    if (args is None):
        return stk
    elif al_equal(idx, k):
        return xa_o2_lin_push_other_args(tail(args), (idx + 1), k, active, shad, stk)
    else:
        return xa_o2_lin_push_other_args(tail(args), (idx + 1), k, active, shad, cons([head(args), None, active, shad], stk))

# Explicit-stack FBIP linear-spine checker proving a list parameter never escapes and has at least one
# reusable `(cons e (cdr xs))` self-TCO.
def xa_o2_lin_loop(stk, fname, arity, k, has_reuse):
    if (stk is None):
        return has_reuse
    else:
        it = head(stk)
        rem = tail(stk)
        expr = nth(0, it)
        tail_2 = nth(1, it)
        active = nth(2, it)
        shad = nth(3, it)
        if symbolp(expr):
            if (al_truthy(active) and al_equal(str(expr), active)):
                return None
            else:
                return xa_o2_lin_loop(rem, fname, arity, k, has_reuse)
        elif (pairp(expr) is None):
            return xa_o2_lin_loop(rem, fname, arity, k, has_reuse)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_lin_loop(xa_o2_lin_push_all_nontail(expr, active, shad, rem), fname, arity, k, has_reuse)
            else:
                hn = str(hd)
                if (al_truthy(active) and al_equal(hn, active)):
                    return None
                elif (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_lin_loop(rem, fname, arity, k, has_reuse)
                elif al_equal(hn, "with-arena"):
                    if (al_truthy(active) and al_truthy(xa_exprs_use_var_p(args, active))):
                        return None
                    else:
                        return xa_o2_lin_loop(xa_o2_lin_push_all_nontail(args, None, shad, rem), fname, arity, k, has_reuse)
                elif al_equal(hn, "__xa_uniq"):
                    return xa_o2_lin_loop((cons([nth(1, args), tail_2, active, shad], rem) if pairp(tail(args)) else rem), fname, arity, k, has_reuse)
                elif al_equal(hn, "if"):
                    return xa_o2_lin_if(args, tail_2, active, shad, rem, fname, arity, k, has_reuse)
                elif (al_equal(hn, "and") or al_equal(hn, "or") or al_equal(hn, "progn")):
                    return xa_o2_lin_loop(xa_o2_lin_push_seq(args, tail_2, active, shad, rem), fname, arity, k, has_reuse)
                elif al_equal(hn, "cond"):
                    cr = xa_o2_lin_push_cond(args, tail_2, active, shad, rem)
                    if (cr is None):
                        return None
                    else:
                        return xa_o2_lin_loop(tail(cr), fname, arity, k, has_reuse)
                elif al_equal(hn, "case"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        cr = xa_o2_lin_push_case(tail(args), tail_2, active, shad, cons([head(args), None, active, shad], rem))
                        if (cr is None):
                            return None
                        else:
                            return xa_o2_lin_loop(tail(cr), fname, arity, k, has_reuse)
                elif al_equal(hn, "let"):
                    lr = xa_o2_lin_let(args, tail_2, active, shad, rem)
                    if (lr is None):
                        return None
                    else:
                        return xa_o2_lin_loop(tail(lr), fname, arity, k, has_reuse)
                elif al_equal(hn, "let*"):
                    lr = xa_o2_lin_letstar(args, tail_2, active, shad, rem)
                    if (lr is None):
                        return None
                    else:
                        return xa_o2_lin_loop(tail(lr), fname, arity, k, has_reuse)
                elif al_equal(hn, "mv-let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (pairp(tail(tail(args))) is None) or
                        (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return None
                    else:
                        vars = head(args)
                        nact = (None if (al_truthy(active) and al_truthy(xa_euv_sym_in_list_p(vars, active))) else active)
                        nshad = xa_sym_set_add_list(vars, shad)
                        s1 = xa_o2_lin_push_seq(tail(tail(args)), tail_2, nact, nshad, rem)
                        return xa_o2_lin_loop(cons([nth(1, args), None, active, shad], s1), fname, arity, k, has_reuse)
                elif al_equal(hn, "lambda"):
                    if ((pairp(args) is None) or (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return None
                    elif (al_truthy(active) and
                        (not al_truthy(xa_euv_sym_in_list_p(head(args), active))) and
                        al_truthy(xa_exprs_use_var_p(tail(args), active))):
                        return None
                    else:
                        nshad = xa_sym_set_add_list(head(args), shad)
                        return xa_o2_lin_loop(xa_o2_lin_push_all_nontail(tail(args), None, nshad, rem), fname, arity, k, has_reuse)
                elif al_equal(hn, "__xa_setq"):
                    if ((pairp(args) is None) or (symbolp(head(args)) is None) or (pairp(tail(args)) is None)):
                        return None
                    elif (al_truthy(active) and al_equal(str(head(args)), active)):
                        return None
                    else:
                        return xa_o2_lin_loop(cons([nth(1, args), None, active, shad], rem), fname, arity, k, has_reuse)
                elif (al_truthy(active) and al_truthy(xa_o2_lin_safe_read_p(hn, args, active, shad))):
                    return xa_o2_lin_loop(rem, fname, arity, k, has_reuse)
                elif (al_equal(hn, fname) and (xa_sb_has_p(hn, shad) is None)):
                    if ((tail_2 is None) or (active is None) or (not al_equal(xa_list_len(args), arity))):
                        return None
                    else:
                        akres = xa_o2_lin_self_arg_k(nth(k, args), active, shad)
                        if (akres is None):
                            return None
                        else:
                            kind = head(akres)
                            nreuse = (True if al_equal(kind, 2) else has_reuse)
                            s1 = xa_o2_lin_push_other_args(args, 0, k, active, shad, rem)
                            s2 = (s1 if al_equal(kind, 0) else cons([tail(akres), None, active, shad], s1))
                            return xa_o2_lin_loop(s2, fname, arity, k, nreuse)
                else:
                    return xa_o2_lin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, has_reuse)

# FBIP linear-spine step for 2- and 3-arg `if`, keeping condition non-tail and propagating `tail` to branches.
def xa_o2_lin_if(args, tail_2, active, shad, rem, fname, arity, k, has_reuse):
    argc = xa_list_len(args)
    if al_equal(argc, 2):
        s1 = cons([nth(1, args), tail_2, active, shad], rem)
        return xa_o2_lin_loop(cons([head(args), None, active, shad], s1), fname, arity, k, has_reuse)
    elif al_equal(argc, 3):
        s1 = cons([nth(2, args), tail_2, active, shad], rem)
        s2 = cons([nth(1, args), tail_2, active, shad], s1)
        return xa_o2_lin_loop(cons([head(args), None, active, shad], s2), fname, arity, k, has_reuse)
    else:
        return xa_o2_lin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, has_reuse)

# Whitelist of non-escaping reads (`car`, `null`, `pairp`) permitted on an active FBIP linear-spine variable.
def xa_o2_lin_safe_read_p(hn, args, active, shad):
    if ((not (xa_sb_has_p(hn, shad) is None)) or (not al_equal(xa_list_len(args), 1))):
        return None
    else:
        a0 = head(args)
        if al_equal(hn, "car"):
            return xa_o2_is_var_p(a0, active)
        elif (al_equal(hn, "null") or al_equal(hn, "pairp")):
            return al_or(
                xa_o2_is_var_p(a0, active),
                lambda: (xa_o2_is_cdr_of_p(a0, active) if (xa_sb_has_p("cdr", shad) is None) else None)
            )
        else:
            return None

# Verifies whether parameter `k` of a function satisfies FBIP linear-spine ownership across its body.
def xa_o2_check_linear_body(fname, arity, k, pname, params, body):
    shad0 = xa_sym_set_add_list(params, None)
    return xa_o2_lin_loop(xa_o2_lin_push_seq(body, True, pname, shad0, None), fname, arity, k, None)

# Ensures `car`, `cdr`, `null`, and `pairp` are unshadowed before certifying a function for FBIP linear-spine reuse.
def xa_o2_lin_reads_unshadowed_p(bs):
    return (
        al_bool((xa_o2_shadowed_p("car", bs) is None)) and
        (
            al_bool((xa_o2_shadowed_p("cdr", bs) is None)) and
            (
                al_bool((xa_o2_shadowed_p("null", bs) is None)) and
                al_bool((xa_o2_shadowed_p("pairp", bs) is None))
            )
        )
    )

# Computes initial per-parameter FBIP linear-spine candidate flags for unmutated, uncaptured parameters.
def xa_o2_lin_init_flags(fname, arity, params, idx, allparams, body, mset, cset, has1, acc, bs):
    if (params is None):
        if al_truthy(has1):
            return cons(True, reverse(acc))
        else:
            return None
    else:
        pn = str(head(params))
        ok = (
            (
                (
                    xa_o2_check_linear_body(fname, arity, idx, pn, allparams, body)
                    if al_truthy(xa_o2_lin_reads_unshadowed_p(bs))
                    else None
                )
                if (xa_sb_has_p(pn, cset) is None)
                else None
            )
            if (xa_sb_has_p(pn, mset) is None)
            else None
        )
        flg = (1 if al_truthy(ok) else 0)
        nh = (True if al_truthy(ok) else has1)
        return xa_o2_lin_init_flags(fname, arity, tail(params), (idx + 1), allparams, body, mset, cset, nh, cons(flg, acc), bs)

# Spine-walking step for `xa-o2-body-mentions-tbl-loop` pushing only nested compound subforms onto `stk`.
def xa_o2_body_mentions_spine(e, stk, tbl):
    if pairp(e):
        hd = head(e)
        if symbolp(hd):
            if al_truthy(xa_sb_has_p(str(hd), tbl)):
                return True
            else:
                return xa_o2_body_mentions_spine(tail(e), stk, tbl)
        elif pairp(hd):
            return xa_o2_body_mentions_spine(tail(e), cons(hd, stk), tbl)
        else:
            return xa_o2_body_mentions_spine(tail(e), stk, tbl)
    elif (symbolp(e) and al_truthy(xa_sb_has_p(str(e), tbl))):
        return True
    else:
        return xa_o2_body_mentions_tbl_loop(stk, tbl)

# Fast O(AST) membership scan returning true if any symbol in `stk` appears as a key in `tbl`.
def xa_o2_body_mentions_tbl_loop(stk, tbl):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if pairp(e):
            return xa_o2_body_mentions_spine(e, rem, tbl)
        elif symbolp(e):
            if al_truthy(xa_sb_has_p(str(e), tbl)):
                return True
            else:
                return xa_o2_body_mentions_tbl_loop(rem, tbl)
        else:
            return xa_o2_body_mentions_tbl_loop(rem, tbl)

# Explicit-stack single-pass bitmask scan of a function body for FBIP eligibility:
# bit 0 = self-call `fname`, bit 1 = `cons`, bit 2 = vector-set/`put`/`axpy`, bit 3 = `map-put`/`put`, bit 4 = `reverse`.
# Walks all sub-forms without skipping `quote`/`__xa_vec_lit` heads so executable `(case k (quote ...))` /
# `(let ((quote ...)))` forms are never missed; exact FBIP verifiers run next on matching candidates.
def xa_o2_fbip_body_mask_loop(stk, fname, mask):
    if ((stk is None) or al_num_eq(mask, 31)):
        return mask
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_o2_fbip_body_mask_loop(rem, fname, mask)
        else:
            hd = head(e)
            if symbolp(hd):
                hn = str(hd)
                m1 = ((mask | 1) if al_equal(hn, fname) else mask)
                m2 = ((m1 | 2) if al_equal(hn, "cons") else ((m1 | 12) if al_equal(hn, "put") else ((m1 | 8) if al_equal(hn, "map-put") else ((m1 | 16) if al_equal(hn, "reverse") else ((m1 | 4) if (al_equal(hn, "i64-vec-set") or
                    al_equal(hn, "vec-set") or
                    al_equal(hn, "f64-vec-set") or
                    al_equal(hn, "f32-vec-set") or
                    al_equal(hn, "i32-vec-set") or
                    al_equal(hn, "u8-vec-set") or
                    al_equal(hn, "u8-vec-set-u16") or
                    al_equal(hn, "u8-vec-set-u32") or
                    al_equal(hn, "u8-vec-set-u56") or
                    al_equal(hn, "f64-vec-axpy")) else m1)))))
                return xa_o2_fbip_body_mask_loop(cons(tail(e), rem), fname, m2)
            else:
                return xa_o2_fbip_body_mask_loop(cons(hd, cons(tail(e), rem)), fname, mask)

# Verifies an external call-site argument builds a freshly owned list spine (`nil`, `list`, or nested
# `cons` ending in fresh spine).
def xa_o2_fresh_spine_p(expr, shad, mod):
    if (expr is None):
        return True
    elif symbolp(expr):
        return (al_equal(str(expr), "nil") and al_bool((xa_sb_has_p("nil", shad) is None)))
    elif (pairp(expr) is None):
        return None
    else:
        hd = head(expr)
        if (symbolp(hd) is None):
            return None
        else:
            hn = str(hd)
            if al_equal(hn, "list"):
                return (
                    al_bool((xa_sb_has_p("list", shad) is None)) and
                    al_bool((xa_sb_get("list", xa_cmod_xcmfuns(mod)) is None))
                )
            elif al_equal(hn, "cons"):
                if ((xa_sb_has_p("cons", shad) is None) and
                    (xa_sb_get("cons", xa_cmod_xcmfuns(mod)) is None) and
                    pairp(tail(expr)) and
                    pairp(tail(tail(expr))) and
                    (tail(tail(tail(expr))) is None)):
                    return xa_o2_fresh_spine_p(nth(2, expr), shad, mod)
                else:
                    return None
            elif al_equal(hn, "quote"):
                return (
                    pairp(tail(expr)) and
                    (al_bool((nth(1, expr) is None)) and al_bool((tail(tail(expr)) is None)))
                )
            else:
                return None

# Intersects an external call site's fresh-spine proofs against a callee's FBIP linear-spine parameter flags.
def xa_o2_lin_merge_ext(args, flags, shad, mod, acc):
    if (flags is None):
        return reverse(acc)
    else:
        flg = head(flags)
        if al_equal(flg, 0):
            return xa_o2_lin_merge_ext(tail(args), tail(flags), shad, mod, cons(0, acc))
        elif al_truthy(xa_o2_fresh_spine_p(head(args), shad, mod)):
            return xa_o2_lin_merge_ext(tail(args), tail(flags), shad, mod, cons(1, acc))
        else:
            return xa_o2_lin_merge_ext(tail(args), tail(flags), shad, mod, cons(0, acc))

# Records a direct call site against the FBIP linear-spine table, marking escape on arity mismatch and
# skipping self-calls.
def xa_o2_lin_record_call(hname, args, curfn, shad, mod, tbl):
    hit = xa_sb_get(hname, tbl)
    if (hit is None):
        return tbl
    else:
        ent = tail(hit)
        if al_equal(nth(1, ent), 1):
            return tbl
        else:
            frec = tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod)))
            if (not al_equal(xa_list_len(args), nth(1, frec))):
                return xa_fp_mark_escape(hname, tbl)
            elif al_equal(hname, curfn):
                return tbl
            else:
                nflags = xa_o2_lin_merge_ext(args, nth(2, ent), shad, mod, None)
                return xa_sb_put(hname, [1, 0, nflags], tbl)

# Explicit-stack call-site and escape scanner verifying all external callers pass fresh spines to FBIP
# linear-spine callees.
def xa_o2_lin_scan_loop(stk, curfn, mod, tbl):
    if (stk is None):
        return tbl
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        shad = tail(top)
        if symbolp(expr):
            nm = str(expr)
            if (xa_sb_has_p(nm, shad) is None):
                return xa_o2_lin_scan_loop(rem, curfn, mod, xa_fp_mark_escape(nm, tbl))
            else:
                return xa_o2_lin_scan_loop(rem, curfn, mod, tbl)
        elif (pairp(expr) is None):
            return xa_o2_lin_scan_loop(rem, curfn, mod, tbl)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_lin_scan_loop(xa_push_exprs_with(shad, rem, expr), curfn, mod, tbl)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_lin_scan_loop(rem, curfn, mod, tbl)
                elif al_equal(hn, "case"):
                    return xa_o2_lin_scan_loop(cons(cons(head(args), shad), xa_push_case_clauses(tail(args), shad, rem)), curfn, mod, tbl)
                elif al_equal(hn, "let"):
                    bnds = head(args)
                    s1 = xa_push_let_rhss(bnds, shad, rem)
                    nshad = xa_sym_set_add_list(xa_cap_let_names(bnds, None), shad)
                    return xa_o2_lin_scan_loop(xa_push_exprs_with(nshad, s1, tail(args)), curfn, mod, tbl)
                elif al_equal(hn, "let*"):
                    res = xa_o2_ord_push_letstar(head(args), shad, rem)
                    return xa_o2_lin_scan_loop(xa_push_exprs_with(head(res), tail(res), tail(args)), curfn, mod, tbl)
                elif al_equal(hn, "mv-let"):
                    s1 = cons(cons(nth(1, args), shad), rem)
                    nshad = xa_sym_set_add_list(head(args), shad)
                    return xa_o2_lin_scan_loop(xa_push_exprs_with(nshad, s1, tail(tail(args))), curfn, mod, tbl)
                elif al_equal(hn, "lambda"):
                    nshad = xa_sym_set_add_list(head(args), shad)
                    return xa_o2_lin_scan_loop(xa_push_exprs_with(nshad, rem, tail(args)), curfn, mod, tbl)
                elif al_equal(hn, "cond"):
                    return xa_o2_lin_scan_loop(xa_push_cond_clauses(args, shad, rem), curfn, mod, tbl)
                elif al_equal(hn, "__xa_setq"):
                    return xa_o2_lin_scan_loop(cons(cons(nth(1, args), shad), rem), curfn, mod, tbl)
                else:
                    tbl2 = (
                        xa_o2_lin_record_call(hn, args, curfn, shad, mod, tbl)
                        if (xa_sb_has_p(hn, shad) is None)
                        else tbl
                    )
                    return xa_o2_lin_scan_loop(xa_push_exprs_with(shad, rem, args), curfn, mod, tbl2)

# Scans every function body in the module to validate external callers of FBIP linear-spine candidates.
def xa_o2_lin_scan_defuns(names, mod, tbl):
    if (names is None):
        return tbl
    else:
        fn = head(names)
        frec = tail(xa_sb_get(fn, xa_cmod_xcmfuns(mod)))
        body = nth(3, frec)
        if (xa_o2_body_mentions_tbl_loop(body, tbl) is None):
            return xa_o2_lin_scan_defuns(tail(names), mod, tbl)
        else:
            shad0 = xa_sym_set_add_list(nth(2, frec), None)
            stk0 = xa_push_exprs_with(shad0, None, body)
            tbl2 = xa_o2_lin_scan_loop(stk0, fn, mod, tbl)
            return xa_o2_lin_scan_defuns(tail(names), mod, tbl2)

# Rejects FBIP linear-spine analysis module-wide if any user function redefines `car`, `cdr`, `cons`,
# `null`, or `pairp`.
def xa_o2_lin_ops_shadowed_p(funs):
    return (
        al_bool((not (xa_sb_get("car", funs) is None))) or
        (
            al_bool((not (xa_sb_get("cdr", funs) is None))) or
            (
                al_bool((not (xa_sb_get("cons", funs) is None))) or
                (
                    al_bool((not (xa_sb_get("null", funs) is None))) or
                    al_bool((not (xa_sb_get("pairp", funs) is None)))
                )
            )
        )
    )

# Collects parameter names whose finalized FBIP linear-ownership flag remained `1`.
def xa_o2_lin_collect_names(params, flags, acc):
    if (params is None):
        return reverse(acc)
    elif al_equal(head(flags), 1):
        return xa_o2_lin_collect_names(tail(params), tail(flags), cons(str(head(params)), acc))
    else:
        return xa_o2_lin_collect_names(tail(params), tail(flags), acc)

# Extracts proven linear-spine parameter name lists for called, non-escaped functions into the FBIP table.
def xa_o2_lin_finalize(names, funs, rawtbl, out):
    if (names is None):
        return out
    else:
        fn = head(names)
        hit = xa_sb_get(fn, rawtbl)
        if (hit is None):
            return xa_o2_lin_finalize(tail(names), funs, rawtbl, out)
        else:
            ent = tail(hit)
            if (al_equal(nth(0, ent), 1) and al_equal(nth(1, ent), 0)):
                params = nth(2, tail(xa_sb_get(fn, funs)))
                pnames = xa_o2_lin_collect_names(params, nth(2, ent), None)
                if (pnames is None):
                    return xa_o2_lin_finalize(tail(names), funs, rawtbl, out)
                else:
                    return xa_o2_lin_finalize(tail(names), funs, rawtbl, xa_sb_put(fn, pnames, out))
            else:
                return xa_o2_lin_finalize(tail(names), funs, rawtbl, out)

# Verifies an external argument expression allocates a fresh, unaliased vector (`vec`, `vec-make`, `(apply vec ...)`,
# `*-vec-make`/`from-list`/`set`/`add`/`scale`/`axpy`).
def xa_o2_fresh_vec_p(expr, shad, mod):
    uexpr = (
        nth(2, expr)
        if (pairp(expr) and
            symbolp(head(expr)) and
            al_equal(str(head(expr)), "__xa_uniq") and
            pairp(tail(tail(expr))))
        else expr
    )
    if ((pairp(uexpr) is None) or (symbolp(head(uexpr)) is None)):
        return None
    else:
        hn = str(head(uexpr))
        funs = xa_cmod_xcmfuns(mod)
        if ((not (xa_sb_has_p(hn, shad) is None)) or (not (xa_sb_get(hn, funs) is None))):
            return None
        else:
            argc = xa_list_len(tail(uexpr))
            if al_equal(hn, "vec"):
                return True
            elif (al_equal(hn, "apply") and (argc >= 2) and symbolp(nth(1, uexpr))):
                fnm = str(nth(1, uexpr))
                return (
                    al_equal(fnm, "__xa_b_vec") or
                    (
                        al_equal(fnm, "vec") and
                        (al_bool((xa_sb_has_p(fnm, shad) is None)) and al_bool((xa_sb_get(fnm, funs) is None)))
                    )
                )
            elif al_equal(argc, 1):
                return xa_str_in(
                    hn,
                    "i64-vec-from-list",
                    "f64-vec-from-list",
                    "f32-vec-from-list",
                    "i32-vec-from-list",
                    "u8-vec-from-list"
                )
            elif al_equal(argc, 2):
                return xa_str_in(
                    hn,
                    "vec-make",
                    "i64-vec-make",
                    "f64-vec-make",
                    "f64-vec-add",
                    "f64-vec-mul",
                    "f64-vec-scale",
                    "f32-vec-make",
                    "f32-vec-add",
                    "f32-vec-scale",
                    "i32-vec-make",
                    "i32-vec-add",
                    "u8-vec-make"
                )
            elif al_equal(argc, 3):
                return xa_str_in(
                    hn,
                    "i64-vec-set",
                    "vec-set",
                    "f64-vec-set",
                    "f64-vec-axpy",
                    "f32-vec-set",
                    "i32-vec-set",
                    "u8-vec-set",
                    "u8-vec-set-u16",
                    "u8-vec-set-u32",
                    "u8-vec-set-u56"
                )
            else:
                return None

# Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP flat-vector linearity stack.
def xa_o2_vlin_push_cond(cls, tail_2, active, shad, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            s1 = (xa_o2_lin_push_seq(tail(cl), tail_2, active, shad, stk) if pairp(tail(cl)) else stk)
            return xa_o2_vlin_push_cond(tail(cls), tail_2, active, shad, cons([head(cl), None, active, shad], s1))

# Verifies `let` bindings have bare symbol binders before FBIP flat-vector linearity analysis.
def xa_o2_vlin_let_bnds_ok_p(bnds):
    if (bnds is None):
        return True
    else:
        b = head(bnds)
        if (pairp(b) and symbolp(head(b)) and pairp(tail(b))):
            return xa_o2_vlin_let_bnds_ok_p(tail(bnds))
        else:
            return None

# Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP flat-vector variable.
def xa_o2_vlin_letstar_step(bnds, lbody, tail_2, active, shad, rem):
    if (bnds is None):
        return cons(True, xa_o2_lin_push_seq(lbody, tail_2, active, shad, rem))
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (symbolp(head(b0)) is None) or (pairp(tail(b0)) is None)):
            return None
        else:
            v0 = str(head(b0))
            nact = (None if (al_truthy(active) and al_equal(v0, active)) else active)
            nshad = xa_avl_put(v0, True, shad)
            return xa_o2_vlin_letstar_step(tail(bnds), lbody, tail_2, nact, nshad, cons([nth(1, b0), None, active, shad], rem))

# Whitelist of non-escaping vector reads (`*-vec-len`/`sum`/`ref`/`dot`/`find`/`p`, `at`, `len`) allowed on
# an active FBIP vector.
def xa_o2_vlin_safe_read_push(hn, args, active, shad, funs, rem):
    if ((not (xa_sb_has_p(hn, shad) is None)) or (not (xa_sb_get(hn, funs) is None))):
        return None
    else:
        argc = xa_list_len(args)
        if al_equal(argc, 1):
            if (al_truthy(xa_str_in(
                    hn,
                    "i64-vec-len",
                    "i64-vec-sum",
                    "vec-len",
                    "f64-vec-len",
                    "f64-vec-sum",
                    "f64-vecp",
                    "f32-vec-len",
                    "f32-vec-sum",
                    "f32-vecp",
                    "i32-vec-len",
                    "i32-vec-sum",
                    "i32-vecp",
                    "u8-vec-len",
                    "u8-vec-sum",
                    "u8-vecp",
                    "len",
                    "vecp",
                    "i64-vecp"
                )) and
                al_truthy(xa_o2_is_var_p(head(args), active))):
                return cons(True, rem)
            else:
                return None
        elif al_equal(argc, 2):
            if al_truthy(xa_str_in(
                hn,
                "i64-vec-ref",
                "vec-ref",
                "f64-vec-ref",
                "f32-vec-ref",
                "i32-vec-ref",
                "u8-vec-ref",
                "u8-vec-u16-at",
                "u8-vec-u32-at",
                "u8-vec-u56-at",
                "at"
            )):
                if al_truthy(xa_o2_is_var_p(head(args), active)):
                    return cons(True, cons([nth(1, args), None, active, shad], rem))
                else:
                    return None
            elif al_truthy(xa_str_in(hn, "f64-vec-dot", "f32-vec-dot", "i32-vec-dot")):
                a0 = head(args)
                a1 = nth(1, args)
                if al_truthy(xa_o2_is_var_p(a0, active)):
                    if al_truthy(xa_o2_is_var_p(a1, active)):
                        return cons(True, rem)
                    else:
                        return cons(True, cons([a1, None, active, shad], rem))
                elif al_truthy(xa_o2_is_var_p(a1, active)):
                    return cons(True, cons([a0, None, active, shad], rem))
                else:
                    return None
            else:
                return None
        elif (al_equal(argc, 3) and
            al_equal(hn, "u8-vec-find") and
            al_truthy(xa_o2_is_var_p(head(args), active))):
            return cons(True, cons([nth(1, args), None, active, shad], cons([nth(2, args), None, active, shad], rem)))
        elif (al_equal(argc, 5) and al_equal(hn, "u8-vec-eq-range")):
            a0 = head(args)
            a2 = nth(2, args)
            o1 = [nth(1, args), None, active, shad]
            o3 = [nth(3, args), None, active, shad]
            o4 = [nth(4, args), None, active, shad]
            base = cons(o1, cons(o3, cons(o4, rem)))
            if al_truthy(xa_o2_is_var_p(a0, active)):
                if al_truthy(xa_o2_is_var_p(a2, active)):
                    return cons(True, base)
                else:
                    return cons(True, cons([a2, None, active, shad], base))
            elif al_truthy(xa_o2_is_var_p(a2, active)):
                return cons(True, cons([a0, None, active, shad], base))
            else:
                return None
        else:
            return None

# Recognizes pass-through (`0`) or in-place updatable (`1`: `*-vec-set`, `put`, `f64-vec-axpy`) self-TCO
# arguments for flat-vector FBIP.
def xa_o2_vlin_self_arg_k(ak, active, shad, funs):
    if al_truthy(xa_o2_is_var_p(ak, active)):
        return cons(0, None)
    elif ((pairp(ak) is None) or (symbolp(head(ak)) is None)):
        return None
    else:
        op = str(head(ak))
        args = tail(ak)
        if ((not (xa_sb_has_p(op, shad) is None)) or (not (xa_sb_get(op, funs) is None))):
            return None
        elif (not al_equal(xa_list_len(args), 3)):
            return None
        elif (al_equal(op, "i64-vec-set") or
            al_equal(op, "vec-set") or
            al_equal(op, "f64-vec-set") or
            al_equal(op, "put") or
            al_equal(op, "f32-vec-set") or
            al_equal(op, "i32-vec-set") or
            al_equal(op, "u8-vec-set") or
            al_equal(op, "u8-vec-set-u16") or
            al_equal(op, "u8-vec-set-u32") or
            al_equal(op, "u8-vec-set-u56")):
            if al_truthy(xa_o2_is_var_p(head(args), active)):
                return cons(1, [nth(1, args), nth(2, args)])
            else:
                return None
        elif (al_equal(op, "f64-vec-axpy") and al_truthy(xa_o2_is_var_p(nth(2, args), active))):
            return cons(1, [head(args), nth(1, args)])
        else:
            return None

# Explicit-stack FBIP flat-vector linearity checker proving a vector parameter never escapes and has an
# in-place self-TCO update.
def xa_o2_vlin_loop(stk, fname, arity, k, funs, has_reuse):
    if (stk is None):
        return has_reuse
    else:
        it = head(stk)
        rem = tail(stk)
        expr = nth(0, it)
        tail_2 = nth(1, it)
        active = nth(2, it)
        shad = nth(3, it)
        if symbolp(expr):
            if (al_truthy(active) and al_equal(str(expr), active)):
                if al_truthy(tail_2):
                    return xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse)
                else:
                    return None
            else:
                return xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse)
        elif (pairp(expr) is None):
            return xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(expr, active, shad, rem), fname, arity, k, funs, has_reuse)
            else:
                hn = str(hd)
                if (al_truthy(active) and al_equal(hn, active)):
                    return None
                elif (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "with-arena"):
                    if (al_truthy(active) and al_truthy(xa_exprs_use_var_p(args, active))):
                        return None
                    else:
                        return xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(args, None, shad, rem), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "__xa_uniq"):
                    return xa_o2_vlin_loop((cons([nth(1, args), tail_2, active, shad], rem) if pairp(tail(args)) else rem), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "if"):
                    argc = xa_list_len(args)
                    if al_equal(argc, 2):
                        s1 = cons([nth(1, args), tail_2, active, shad], rem)
                        return xa_o2_vlin_loop(cons([head(args), None, active, shad], s1), fname, arity, k, funs, has_reuse)
                    elif al_equal(argc, 3):
                        s1 = cons([nth(2, args), tail_2, active, shad], rem)
                        s2 = cons([nth(1, args), tail_2, active, shad], s1)
                        return xa_o2_vlin_loop(cons([head(args), None, active, shad], s2), fname, arity, k, funs, has_reuse)
                    else:
                        return xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, funs, has_reuse)
                elif (al_equal(hn, "and") or al_equal(hn, "or") or al_equal(hn, "progn")):
                    return xa_o2_vlin_loop(xa_o2_lin_push_seq(args, tail_2, active, shad, rem), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "cond"):
                    cr = xa_o2_vlin_push_cond(args, tail_2, active, shad, rem)
                    if (cr is None):
                        return None
                    else:
                        return xa_o2_vlin_loop(tail(cr), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "case"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        cr = xa_o2_lin_push_case(tail(args), tail_2, active, shad, cons([head(args), None, active, shad], rem))
                        if (cr is None):
                            return None
                        else:
                            return xa_o2_vlin_loop(tail(cr), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (xa_o2_vlin_let_bnds_ok_p(head(args)) is None)):
                        return None
                    else:
                        bnds = head(args)
                        nact = (None if (al_truthy(active) and al_truthy(xa_euv_bnds_has_p(bnds, active))) else active)
                        nshad = xa_sym_set_add_list(xa_let_bind_names(bnds, None), shad)
                        s1 = xa_o2_lin_push_seq(tail(args), tail_2, nact, nshad, rem)
                        return xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(bnds, None), active, shad, s1), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "let*"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        lr = xa_o2_vlin_letstar_step(head(args), tail(args), tail_2, active, shad, rem)
                        if (lr is None):
                            return None
                        else:
                            return xa_o2_vlin_loop(tail(lr), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "mv-let"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                        return None
                    else:
                        nact = (
                            None
                            if (al_truthy(active) and al_truthy(xa_euv_sym_in_list_p(head(args), active)))
                            else active
                        )
                        nshad = xa_sym_set_add_list(head(args), shad)
                        s1 = xa_o2_lin_push_seq(tail(tail(args)), tail_2, nact, nshad, rem)
                        return xa_o2_vlin_loop(cons([nth(1, args), None, active, shad], s1), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "lambda"):
                    if ((pairp(args) is None) or
                        (al_truthy(active) and
                            (not al_truthy(xa_euv_sym_in_list_p(head(args), active))) and
                            al_truthy(xa_exprs_use_var_p(tail(args), active)))):
                        return None
                    else:
                        nshad = xa_sym_set_add_list(head(args), shad)
                        return xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(tail(args), None, nshad, rem), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "__xa_setq"):
                    if ((pairp(args) is None) or (symbolp(head(args)) is None) or (pairp(tail(args)) is None)):
                        return None
                    elif (al_truthy(active) and al_equal(str(head(args)), active)):
                        return None
                    else:
                        return xa_o2_vlin_loop(cons([nth(1, args), None, active, shad], rem), fname, arity, k, funs, has_reuse)
                else:
                    sr = (xa_o2_vlin_safe_read_push(hn, args, active, shad, funs, rem) if al_truthy(active) else None)
                    if (al_bool((sr is None)) is None):
                        return xa_o2_vlin_loop(tail(sr), fname, arity, k, funs, has_reuse)
                    elif (al_equal(hn, fname) and (xa_sb_has_p(hn, shad) is None)):
                        if ((tail_2 is None) or (active is None) or (not al_equal(xa_list_len(args), arity))):
                            return None
                        else:
                            akres = xa_o2_vlin_self_arg_k(nth(k, args), active, shad, funs)
                            if (akres is None):
                                return None
                            else:
                                kind = head(akres)
                                nreuse = (True if al_equal(kind, 1) else has_reuse)
                                s1 = xa_o2_lin_push_other_args(args, 0, k, active, shad, rem)
                                s2 = (s1 if al_equal(kind, 0) else xa_o2_lin_push_all_nontail(tail(akres), active, shad, s1))
                                return xa_o2_vlin_loop(s2, fname, arity, k, funs, nreuse)
                    else:
                        return xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, funs, has_reuse)

# Verifies whether parameter `k` of a function satisfies FBIP flat-vector linear ownership across its body.
def xa_o2_check_vlin_body(fname, arity, k, pname, params, body, funs):
    shad0 = xa_sym_set_add_list(params, None)
    return xa_o2_vlin_loop(xa_o2_lin_push_seq(body, True, pname, shad0, None), fname, arity, k, funs, None)

# Computes initial per-parameter FBIP flat-vector candidate flags for unmutated, uncaptured parameters.
def xa_o2_vlin_init_flags(fname, arity, params, idx, allparams, body, mset, cset, has1, funs, acc):
    if (params is None):
        if al_truthy(has1):
            return cons(True, reverse(acc))
        else:
            return None
    else:
        pn = str(head(params))
        ok = (
            (
                xa_o2_check_vlin_body(fname, arity, idx, pn, allparams, body, funs)
                if (xa_sb_has_p(pn, cset) is None)
                else None
            )
            if (xa_sb_has_p(pn, mset) is None)
            else None
        )
        flg = (1 if al_truthy(ok) else 0)
        nh = (True if al_truthy(ok) else has1)
        return xa_o2_vlin_init_flags(fname, arity, tail(params), (idx + 1), allparams, body, mset, cset, nh, funs, cons(flg, acc))

# Intersects an external call site's fresh-vector proofs against a callee's flat-vector FBIP parameter flags.
def xa_o2_vlin_merge_ext(args, flags, shad, mod, acc):
    if (flags is None):
        return reverse(acc)
    else:
        flg = head(flags)
        if al_equal(flg, 0):
            return xa_o2_vlin_merge_ext(tail(args), tail(flags), shad, mod, cons(0, acc))
        elif al_truthy(xa_o2_fresh_vec_p(head(args), shad, mod)):
            return xa_o2_vlin_merge_ext(tail(args), tail(flags), shad, mod, cons(1, acc))
        else:
            return xa_o2_vlin_merge_ext(tail(args), tail(flags), shad, mod, cons(0, acc))

# Intersects self-call arguments against flat-vector FBIP flags, accepting fresh vectors or unshadowed
# parameter pass-through/in-place updates.
def xa_o2_vlin_merge_self(args, params, flags, shad, lshad, mod, acc):
    if (flags is None):
        return reverse(acc)
    else:
        flg = head(flags)
        a0 = head(args)
        pn = str(head(params))
        if al_equal(flg, 0):
            return xa_o2_vlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0, acc))
        elif (al_truthy(xa_o2_fresh_vec_p(a0, shad, mod)) or
            ((xa_sb_has_p(pn, lshad) is None) and
                (not (xa_o2_vlin_self_arg_k(a0, pn, shad, xa_cmod_xcmfuns(mod)) is None)))):
            return xa_o2_vlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(1, acc))
        else:
            return xa_o2_vlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0, acc))

# Records a direct call site against the flat-vector FBIP table, marking escape on arity mismatch and
# validating both external and self-calls.
def xa_o2_vlin_record_call(hname, args, curfn, shad, lshad, mod, tbl):
    hit = xa_sb_get(hname, tbl)
    if (hit is None):
        return tbl
    else:
        ent = tail(hit)
        if al_equal(nth(1, ent), 1):
            return tbl
        else:
            frec = tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod)))
            if (not al_equal(xa_list_len(args), nth(1, frec))):
                return xa_fp_mark_escape(hname, tbl)
            elif al_equal(hname, curfn):
                nflags = xa_o2_vlin_merge_self(args, nth(2, frec), nth(2, ent), shad, lshad, mod, None)
                return xa_sb_put(hname, [nth(0, ent), 0, nflags], tbl)
            else:
                nflags = xa_o2_vlin_merge_ext(args, nth(2, ent), shad, mod, None)
                return xa_sb_put(hname, [1, 0, nflags], tbl)

# Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear vectors to
# flat-vector FBIP callees.
def xa_o2_vlin_scan_loop(stk, curfn, mod, tbl):
    if (stk is None):
        return tbl
    else:
        top = head(stk)
        rem = tail(stk)
        expr = nth(0, top)
        shad = nth(1, top)
        lshad = nth(2, top)
        if symbolp(expr):
            nm = str(expr)
            if (xa_sb_has_p(nm, shad) is None):
                return xa_o2_vlin_scan_loop(rem, curfn, mod, xa_fp_mark_escape(nm, tbl))
            else:
                return xa_o2_vlin_scan_loop(rem, curfn, mod, tbl)
        elif (pairp(expr) is None):
            return xa_o2_vlin_scan_loop(rem, curfn, mod, tbl)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_vlin_scan_loop(xa_pure_push_items(expr, shad, lshad, rem), curfn, mod, tbl)
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    return xa_o2_vlin_scan_loop(rem, curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("case")):
                    return xa_o2_vlin_scan_loop(cons([head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("let")):
                    bnds = head(args)
                    s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem)
                    bnames = xa_cap_let_names(bnds, None)
                    nshad = xa_sym_set_add_list(bnames, shad)
                    nlshad = xa_sym_set_add_list(bnames, lshad)
                    return xa_o2_vlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("let*")):
                    res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem)
                    return xa_o2_vlin_scan_loop(xa_pure_push_items(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("mv-let")):
                    s1 = cons([nth(1, args), shad, lshad], rem)
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_vlin_scan_loop(xa_pure_push_items(tail(tail(args)), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("lambda")):
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_vlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, rem), curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("cond")):
                    return xa_o2_vlin_scan_loop(xa_o2_rlin_push_cond3(args, shad, lshad, rem), curfn, mod, tbl)
                else:
                    hn = str(hd)
                    if ((al_len(hn) > 0) and al_num_eq(al_at(hn, 0), 95)):
                        if al_equal(hn, "__xa_vec_lit"):
                            return xa_o2_vlin_scan_loop(rem, curfn, mod, tbl)
                        elif al_equal(hn, "__xa_setq"):
                            return xa_o2_vlin_scan_loop(cons([nth(1, args), shad, lshad], rem), curfn, mod, tbl)
                        else:
                            tbl2 = (
                                xa_o2_vlin_record_call(hn, args, curfn, shad, lshad, mod, tbl)
                                if (xa_sb_has_p(hn, shad) is None)
                                else tbl
                            )
                            return xa_o2_vlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod, tbl2)
                    else:
                        tbl2 = (
                            xa_o2_vlin_record_call(hn, args, curfn, shad, lshad, mod, tbl)
                            if (xa_sb_has_p(hn, shad) is None)
                            else tbl
                        )
                        return xa_o2_vlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod, tbl2)

# Scans every function body in the module to validate callers of flat-vector FBIP candidates.
def xa_o2_vlin_scan_defuns(names, mod, tbl):
    if (names is None):
        return tbl
    else:
        fn = head(names)
        frec = tail(xa_sb_get(fn, xa_cmod_xcmfuns(mod)))
        body = nth(3, frec)
        if (xa_o2_body_mentions_tbl_loop(body, tbl) is None):
            return xa_o2_vlin_scan_defuns(tail(names), mod, tbl)
        else:
            shad0 = xa_sym_set_add_list(nth(2, frec), None)
            stk0 = xa_pure_push_items(body, shad0, None, None)
            tbl2 = xa_o2_vlin_scan_loop(stk0, fn, mod, tbl)
            return xa_o2_vlin_scan_defuns(tail(names), mod, tbl2)

# Extracts the FBIP linear-spine (cons-list) ownership map from slot 0 of `lintbl`.
def xa_lintbl_cons(ltbl):
    if pairp(ltbl):
        return head(ltbl)
    else:
        return None

# Extracts the FBIP flat-vector ownership map from slot 1 of `lintbl`.
def xa_lintbl_vec(ltbl):
    if (pairp(ltbl) and pairp(tail(ltbl))):
        return head(tail(ltbl))
    else:
        return None

# Extracts the FBIP HAMT map ownership map from slot 2 of `lintbl`.
def xa_lintbl_map(ltbl):
    if (pairp(ltbl) and pairp(tail(ltbl)) and pairp(tail(tail(ltbl)))):
        return head(tail(tail(ltbl)))
    else:
        return None

# Extracts the FBIP in-place `reverse` ownership map (`rlin`) from slot 3 of `lintbl`.
def xa_lintbl_rev(ltbl):
    if (pairp(ltbl) and
        pairp(tail(ltbl)) and
        pairp(tail(tail(ltbl))) and
        pairp(tail(tail(tail(ltbl))))):
        return head(tail(tail(tail(ltbl))))
    else:
        return None

# Extracts the non-allocating function set (`noalloc`) from slot 4 of `lintbl`.
def xa_lintbl_noalloc(ltbl):
    if (pairp(ltbl) and
        pairp(tail(ltbl)) and
        pairp(tail(tail(ltbl))) and
        pairp(tail(tail(tail(ltbl)))) and
        pairp(tail(tail(tail(tail(ltbl)))))):
        return head(tail(tail(tail(tail(ltbl)))))
    else:
        return None

# Extracts the total/trap-free pure function set (`totaltbl`) from slot 5 of `lintbl`.
def xa_lintbl_total(lt):
    return xa_nth_safe(5, lt)

# Extracts the inter-procedural bounds-check-elimination table (`bcetbl`) from slot 6 of `lintbl`.
def xa_lintbl_bce(lt):
    return xa_nth_safe(6, lt)

# Verifies an external call-site argument allocates a fresh empty map (`make-map` or `map`).
def xa_o2_fresh_map_p(expr, shad, mod):
    uexpr = (
        nth(2, expr)
        if (pairp(expr) and
            symbolp(head(expr)) and
            al_equal(str(head(expr)), "__xa_uniq") and
            pairp(tail(tail(expr))))
        else expr
    )
    if ((pairp(uexpr) is None) or (symbolp(head(uexpr)) is None) or (not (tail(uexpr) is None))):
        return None
    else:
        hn = str(head(uexpr))
        funs = xa_cmod_xcmfuns(mod)
        if ((not (xa_sb_has_p(hn, shad) is None)) or (not (xa_sb_get(hn, funs) is None))):
            return None
        else:
            return (al_equal(hn, "make-map") or al_equal(hn, "map"))

# Pushes a sequence onto the FBIP HAMT map linearity stack, forwarding `tail` only to the final expression.
def xa_o2_mlin_push_seq(xs, tail_2, active, shad, canread, stk):
    if (xs is None):
        return stk
    elif (tail(xs) is None):
        return cons([head(xs), tail_2, active, shad, canread], stk)
    else:
        return xa_o2_mlin_push_seq(tail(xs), tail_2, active, shad, canread, cons([head(xs), None, active, shad, canread], stk))

# Pushes non-tail expressions onto the FBIP HAMT map linearity stack.
def xa_o2_mlin_push_nontail(xs, active, shad, canread, stk):
    if (xs is None):
        return stk
    else:
        return xa_o2_mlin_push_nontail(tail(xs), active, shad, canread, cons([head(xs), None, active, shad, canread], stk))

# Allows returning the active HAMT map at most once inside a tail `(values ...)` form without aliasing.
def xa_o2_mlin_push_values(args, active, shad, stk, seen):
    if (args is None):
        return stk
    else:
        a = head(args)
        if ((seen is None) and al_truthy(xa_o2_is_var_p(a, active))):
            return xa_o2_mlin_push_values(tail(args), active, shad, cons([a, True, active, shad, True], stk), True)
        else:
            return xa_o2_mlin_push_values(tail(args), active, shad, cons([a, None, active, shad, True], stk), seen)

# Pushes non-linear self-TCO arguments with `canread=nil` so the map cannot be read or leaked in sibling args.
def xa_o2_mlin_push_other_args(args, idx, k, active, shad, stk):
    if (args is None):
        return stk
    elif al_equal(idx, k):
        return xa_o2_mlin_push_other_args(tail(args), (idx + 1), k, active, shad, stk)
    else:
        return xa_o2_mlin_push_other_args(tail(args), (idx + 1), k, active, shad, cons([head(args), None, active, shad, None], stk))

# Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP HAMT map linearity stack.
def xa_o2_mlin_push_cond(cls, tail_2, active, shad, canread, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            s1 = (xa_o2_mlin_push_seq(tail(cl), tail_2, active, shad, canread, stk) if pairp(tail(cl)) else stk)
            return xa_o2_mlin_push_cond(tail(cls), tail_2, active, shad, canread, cons([head(cl), None, active, shad, canread], s1))

# Validates and pushes `case` clause bodies onto the FBIP HAMT map linearity stack.
def xa_o2_mlin_push_case(cls, tail_2, active, shad, canread, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            return xa_o2_mlin_push_case(tail(cls), tail_2, active, shad, canread, xa_o2_mlin_push_seq(tail(cl), tail_2, active, shad, canread, stk))

# Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP HAMT map parameter.
def xa_o2_mlin_letstar_step(bnds, lbody, tail_2, active, shad, canread, rem):
    if (bnds is None):
        return cons(True, xa_o2_mlin_push_seq(lbody, tail_2, active, shad, canread, rem))
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (symbolp(head(b0)) is None) or (pairp(tail(b0)) is None)):
            return None
        else:
            v0 = str(head(b0))
            nact = (None if (al_truthy(active) and al_equal(v0, active)) else active)
            nshad = xa_avl_put(v0, True, shad)
            return xa_o2_mlin_letstar_step(tail(bnds), lbody, tail_2, nact, nshad, canread, cons([nth(1, b0), None, active, shad, canread], rem))

# Whitelist of non-escaping map reads (`map-len`, `len`, `map-get`, `get`, `map-has`, `has`) allowed when
# `canread` is true.
def xa_o2_mlin_safe_read_push(hn, args, active, shad, funs, canread, rem):
    if ((canread is None) or
        (not (xa_sb_has_p(hn, shad) is None)) or
        (not (xa_sb_get(hn, funs) is None))):
        return None
    else:
        argc = xa_list_len(args)
        if al_equal(argc, 1):
            if ((al_equal(hn, "map-len") or al_equal(hn, "len")) and
                al_truthy(xa_o2_is_var_p(head(args), active))):
                return cons(True, rem)
            else:
                return None
        elif (al_equal(argc, 2) and
            (al_equal(hn, "map-get") or
                al_equal(hn, "get") or
                al_equal(hn, "map-has") or
                al_equal(hn, "has")) and
            al_truthy(xa_o2_is_var_p(head(args), active))):
            return cons(True, cons([nth(1, args), None, active, shad, None], rem))
        else:
            return None

# Explicit-stack walk of a self-call argument of an `-O2` linear candidate `active` over `(expr . shad)` items:
# accepts the parameter itself, an update chain on it (`mode` `'m`: `put`/`map-put` target slot 0; `'r`: the `cons`
# tail) and joins of those (`if`, catch-all `cond`/`case`, `let`/`let*`, `progn`, diverging arms). Returns
# `(kind . checks)`, kind 1 when some arm updates and 0 when every arm passes the parameter through, `checks` every
# other subexpression (tests, keys, values, binder right-hand sides, diverging arms) the caller's linearity scan
# proves never mentions `active`; nil when the argument has any other shape.
def xa_o2_join_arg_walk(stk, mode, active, funs, upd, checks):
    if (stk is None):
        return cons((1 if al_truthy(upd) else 0), checks)
    else:
        e = head(head(stk))
        sh = tail(head(stk))
        if symbolp(e):
            if al_truthy(xa_o2_is_var_p(e, active)):
                return xa_o2_join_arg_walk(tail(stk), mode, active, funs, upd, checks)
            else:
                return None
        elif (not (pairp(e) and
            symbolp(head(e)) and
            (not (head(e) is None)) and
            al_truthy(xa_asm_proper_list_p(e)))):
            return None
        else:
            r = xa_o2_join_form_step(str(head(e)), tail(e), sh, mode, active, funs)
            if (r is None):
                return None
            else:
                return xa_o2_join_arg_walk(xa_append_fast(head(r), tail(stk)), mode, active, funs, (upd if al_truthy(upd) else nth(1, r)), xa_append_fast(nth(2, r), checks))

# One xa-o2-join-arg-walk step for the form `(hn . args)`: `(arms upd-p checks)`, or nil for a shape it rejects (a
# two-armed `if` or a `cond`/`case` without a catch-all falls through to nil, which is no linear value). `funs` is the
# module function table, or `'none` when unknown, in which case a shadowable `error` never counts as diverging.
def xa_o2_join_form_step(hn, args, sh, mode, active, funs):
    argc = xa_list_len(args)
    if al_equal(hn, "if"):
        if al_equal(argc, 3):
            return [[cons(nth(1, args), sh), cons(nth(2, args), sh)], None, [head(args)]]
        else:
            return None
    elif al_equal(hn, "progn"):
        if (argc > 0):
            return [[cons(xa_air_l_last_car(args), sh)], None, xa_o2_join_butlast(args, None)]
        else:
            return None
    elif al_equal(hn, "cond"):
        return xa_o2_join_cond(args, sh, funs, None, None)
    elif al_equal(hn, "case"):
        if (argc > 1):
            return xa_o2_join_case(tail(args), sh, None, [head(args)])
        else:
            return None
    elif (al_equal(hn, "let") or al_equal(hn, "let*")):
        return xa_o2_join_let(args, sh, active)
    elif (al_equal(hn, "return-val") or al_equal(hn, "__xa_b_error")):
        return [None, None, args]
    elif (al_truthy(xa_sb_has_p(hn, sh)) or
        al_eq(funs, sym("none")) or
        (not (xa_sb_get(hn, funs) is None))):
        if (al_eq(mode, sym("r")) and
            al_equal(hn, "cons") and
            al_equal(argc, 2) and
            (xa_sb_has_p(hn, sh) is None)):
            return [[cons(nth(1, args), sh)], True, [head(args)]]
        else:
            return None
    elif (al_equal(hn, "error") or al_equal(hn, "__xa_contract_fail")):
        return [None, None, args]
    elif (al_eq(mode, sym("m")) and
        al_equal(argc, 3) and
        (al_equal(hn, "put") or al_equal(hn, "map-put"))):
        return [[cons(head(args), sh)], True, tail(args)]
    elif (al_eq(mode, sym("r")) and al_equal(argc, 2) and al_equal(hn, "cons")):
        return [[cons(nth(1, args), sh)], True, [head(args)]]
    else:
        return None

# `cond` step: every clause needs a body and the last test must be a catch-all, else nil. Returns the last body forms
# as arms and the tests plus the other body forms as checks.
def xa_o2_join_cond(cls, sh, funs, arms, checks):
    if (not (pairp(cls) and
        pairp(head(cls)) and
        al_truthy(xa_asm_proper_list_p(head(cls))) and
        pairp(tail(head(cls))))):
        return None
    elif pairp(tail(cls)):
        return xa_o2_join_cond(tail(cls), sh, funs, cons(cons(xa_air_l_last_car(tail(head(cls))), sh), arms), cons(head(head(cls)), xa_o2_join_butlast(tail(head(cls)), checks)))
    elif al_truthy(xa_typ_cond_catch_all_p(head(head(cls)), sh, (None if al_eq(funs, sym("none")) else funs))):
        return [
            cons(cons(xa_air_l_last_car(tail(head(cls))), sh), arms),
            None,
            xa_o2_join_butlast(tail(head(cls)), checks)
        ]
    else:
        return None

# `case` step: every clause needs a body and the last head must be a `t`/`else` default, else nil. Clause keys are
# data, so only the key expression (already in `checks`) and the non-final body forms are checks.
def xa_o2_join_case(cls, sh, arms, checks):
    if (not (pairp(cls) and
        pairp(head(cls)) and
        al_truthy(xa_asm_proper_list_p(head(cls))) and
        pairp(tail(head(cls))))):
        return None
    elif pairp(tail(cls)):
        return xa_o2_join_case(tail(cls), sh, cons(cons(xa_air_l_last_car(tail(head(cls))), sh), arms), xa_o2_join_butlast(tail(head(cls)), checks))
    elif al_truthy(xa_case_is_def_head_p(head(head(cls)))):
        return [
            cons(cons(xa_air_l_last_car(tail(head(cls))), sh), arms),
            None,
            xa_o2_join_butlast(tail(head(cls)), checks)
        ]
    else:
        return None

# `let`/`let*` step: the body's last form is the arm (its binders shadow operator names), the right-hand sides and
# the other body forms are checks; nil for a malformed binding or one that rebinds `active`.
def xa_o2_join_let(args, sh, active):
    if (pairp(args) and
        pairp(tail(args)) and
        al_truthy(xa_asm_proper_list_p(head(args))) and
        al_truthy(xa_o2_join_bnds_ok_p(head(args), active))):
        nsh = xa_sym_set_add_list(xa_cap_let_names(head(args), None), sh)
        return [
            [cons(xa_air_l_last_car(tail(args)), nsh)],
            None,
            xa_o2_collect_rhss(head(args), xa_o2_join_butlast(tail(args), None))
        ]
    else:
        return None

# True when every binding of a walked `let` is `(name rhs)` with a symbol name other than `active`.
def xa_o2_join_bnds_ok_p(bnds, active):
    if (bnds is None):
        return True
    elif (pairp(head(bnds)) and
        symbolp(head(head(bnds))) and
        (not (head(head(bnds)) is None)) and
        pairp(tail(head(bnds))) and
        (tail(tail(head(bnds))) is None) and
        (not al_truthy(xa_o2_is_var_p(head(head(bnds)), active)))):
        return xa_o2_join_bnds_ok_p(tail(bnds), active)
    else:
        return None

# Every element but the last of a non-empty proper list, prepended in reverse onto `acc`.
def xa_o2_join_butlast(xs, acc):
    if pairp(tail(xs)):
        return xa_o2_join_butlast(tail(xs), cons(head(xs), acc))
    else:
        return acc

# Recognizes a pass-through (`0`) or in-place updating (`1`: a `map-put`/`put` chain) self-TCO argument for HAMT map
# FBIP, also through joins (xa-o2-join-arg-walk): `(kind . checks)`, `checks` being the expressions that may not
# mention the map, or nil.
def xa_o2_mlin_self_arg_k(ak, active, shad, funs):
    return xa_o2_join_arg_walk([cons(ak, shad)], sym("m"), active, funs, None, None)

# Explicit-stack FBIP HAMT map linearity checker proving a map parameter never aliases and has an in-place
# `map-put` self-TCO.
def xa_o2_mlin_loop(stk, fname, arity, k, funs, has_reuse):
    if (stk is None):
        return has_reuse
    else:
        it = head(stk)
        rem = tail(stk)
        expr = nth(0, it)
        tail_2 = nth(1, it)
        active = nth(2, it)
        shad = nth(3, it)
        canread = nth(4, it)
        if symbolp(expr):
            if (al_truthy(active) and al_equal(str(expr), active)):
                if (al_truthy(tail_2) and al_truthy(canread)):
                    return xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse)
                else:
                    return None
            else:
                return xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse)
        elif (pairp(expr) is None):
            return xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_mlin_loop(xa_o2_mlin_push_nontail(expr, active, shad, canread, rem), fname, arity, k, funs, has_reuse)
            else:
                hn = str(hd)
                if (al_truthy(active) and al_equal(hn, active)):
                    return None
                elif (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "with-arena"):
                    if (al_truthy(active) and al_truthy(xa_exprs_use_var_p(args, active))):
                        return None
                    else:
                        return xa_o2_mlin_loop(xa_o2_mlin_push_nontail(args, None, shad, canread, rem), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "__xa_uniq"):
                    return xa_o2_mlin_loop((cons([nth(1, args), tail_2, active, shad, canread], rem) if pairp(tail(args)) else rem), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "if"):
                    argc = xa_list_len(args)
                    if al_equal(argc, 2):
                        s1 = cons([nth(1, args), tail_2, active, shad, canread], rem)
                        return xa_o2_mlin_loop(cons([head(args), None, active, shad, canread], s1), fname, arity, k, funs, has_reuse)
                    elif al_equal(argc, 3):
                        s1 = cons([nth(2, args), tail_2, active, shad, canread], rem)
                        s2 = cons([nth(1, args), tail_2, active, shad, canread], s1)
                        return xa_o2_mlin_loop(cons([head(args), None, active, shad, canread], s2), fname, arity, k, funs, has_reuse)
                    else:
                        return xa_o2_mlin_loop(xa_o2_mlin_push_nontail(args, active, shad, canread, rem), fname, arity, k, funs, has_reuse)
                elif (al_equal(hn, "and") or al_equal(hn, "or") or al_equal(hn, "progn")):
                    return xa_o2_mlin_loop(xa_o2_mlin_push_seq(args, tail_2, active, shad, canread, rem), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "values"):
                    if (al_truthy(tail_2) and al_truthy(active) and al_truthy(canread)):
                        return xa_o2_mlin_loop(xa_o2_mlin_push_values(args, active, shad, rem, None), fname, arity, k, funs, has_reuse)
                    else:
                        return xa_o2_mlin_loop(xa_o2_mlin_push_nontail(args, active, shad, canread, rem), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "cond"):
                    cr = xa_o2_mlin_push_cond(args, tail_2, active, shad, canread, rem)
                    if (cr is None):
                        return None
                    else:
                        return xa_o2_mlin_loop(tail(cr), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "case"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        cr = xa_o2_mlin_push_case(tail(args), tail_2, active, shad, canread, cons([head(args), None, active, shad, canread], rem))
                        if (cr is None):
                            return None
                        else:
                            return xa_o2_mlin_loop(tail(cr), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (xa_o2_vlin_let_bnds_ok_p(head(args)) is None)):
                        return None
                    else:
                        bnds = head(args)
                        nact = (None if (al_truthy(active) and al_truthy(xa_euv_bnds_has_p(bnds, active))) else active)
                        nshad = xa_sym_set_add_list(xa_let_bind_names(bnds, None), shad)
                        s1 = xa_o2_mlin_push_seq(tail(args), tail_2, nact, nshad, canread, rem)
                        return xa_o2_mlin_loop(xa_o2_mlin_push_nontail(xa_o2_collect_rhss(bnds, None), active, shad, canread, s1), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "let*"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        lr = xa_o2_mlin_letstar_step(head(args), tail(args), tail_2, active, shad, canread, rem)
                        if (lr is None):
                            return None
                        else:
                            return xa_o2_mlin_loop(tail(lr), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "mv-let"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                        return None
                    else:
                        nact = (
                            None
                            if (al_truthy(active) and al_truthy(xa_euv_sym_in_list_p(head(args), active)))
                            else active
                        )
                        nshad = xa_sym_set_add_list(head(args), shad)
                        s1 = xa_o2_mlin_push_seq(tail(tail(args)), tail_2, nact, nshad, canread, rem)
                        return xa_o2_mlin_loop(cons([nth(1, args), None, active, shad, canread], s1), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "lambda"):
                    if ((pairp(args) is None) or
                        (al_truthy(active) and
                            (not al_truthy(xa_euv_sym_in_list_p(head(args), active))) and
                            al_truthy(xa_exprs_use_var_p(tail(args), active)))):
                        return None
                    else:
                        nshad = xa_sym_set_add_list(head(args), shad)
                        return xa_o2_mlin_loop(xa_o2_mlin_push_nontail(tail(args), None, nshad, canread, rem), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "__xa_setq"):
                    if ((pairp(args) is None) or (symbolp(head(args)) is None) or (pairp(tail(args)) is None)):
                        return None
                    elif (al_truthy(active) and al_equal(str(head(args)), active)):
                        return None
                    else:
                        return xa_o2_mlin_loop(cons([nth(1, args), None, active, shad, canread], rem), fname, arity, k, funs, has_reuse)
                else:
                    sr = (
                        xa_o2_mlin_safe_read_push(hn, args, active, shad, funs, canread, rem)
                        if al_truthy(active)
                        else None
                    )
                    if (al_bool((sr is None)) is None):
                        return xa_o2_mlin_loop(tail(sr), fname, arity, k, funs, has_reuse)
                    elif (al_equal(hn, fname) and (xa_sb_has_p(hn, shad) is None)):
                        if ((tail_2 is None) or
                            (active is None) or
                            (canread is None) or
                            (not al_equal(xa_list_len(args), arity))):
                            return None
                        else:
                            akres = xa_o2_mlin_self_arg_k(nth(k, args), active, shad, funs)
                            if (akres is None):
                                return None
                            else:
                                kind = head(akres)
                                nreuse = (True if al_equal(kind, 1) else has_reuse)
                                s1 = xa_o2_mlin_push_other_args(args, 0, k, active, shad, rem)
                                s2 = xa_o2_mlin_push_nontail(tail(akres), active, shad, None, s1)
                                return xa_o2_mlin_loop(s2, fname, arity, k, funs, nreuse)
                    else:
                        return xa_o2_mlin_loop(xa_o2_mlin_push_nontail(args, active, shad, canread, rem), fname, arity, k, funs, has_reuse)

# Verifies whether parameter `k` of a function satisfies FBIP HAMT map linear ownership across its body.
def xa_o2_check_mlin_body(fname, arity, k, pname, params, body, funs):
    shad0 = xa_sym_set_add_list(params, None)
    return xa_o2_mlin_loop(xa_o2_mlin_push_seq(body, True, pname, shad0, True, None), fname, arity, k, funs, None)

# Computes initial per-parameter FBIP HAMT map candidate flags for unmutated, uncaptured parameters.
def xa_o2_mlin_init_flags(fname, arity, params, idx, allparams, body, mset, cset, has1, funs, acc):
    if (params is None):
        if al_truthy(has1):
            return cons(True, reverse(acc))
        else:
            return None
    else:
        pn = str(head(params))
        ok = (
            (
                xa_o2_check_mlin_body(fname, arity, idx, pn, allparams, body, funs)
                if (xa_sb_has_p(pn, cset) is None)
                else None
            )
            if (xa_sb_has_p(pn, mset) is None)
            else None
        )
        flg = (1 if al_truthy(ok) else 0)
        nh = (True if al_truthy(ok) else has1)
        return xa_o2_mlin_init_flags(fname, arity, tail(params), (idx + 1), allparams, body, mset, cset, nh, funs, cons(flg, acc))

# Intersects an external call site's fresh-map proofs against a callee's HAMT map FBIP parameter flags.
def xa_o2_mlin_merge_ext(args, flags, shad, mod, acc):
    if (flags is None):
        return reverse(acc)
    else:
        flg = head(flags)
        if al_equal(flg, 0):
            return xa_o2_mlin_merge_ext(tail(args), tail(flags), shad, mod, cons(0, acc))
        elif al_truthy(xa_o2_fresh_map_p(head(args), shad, mod)):
            return xa_o2_mlin_merge_ext(tail(args), tail(flags), shad, mod, cons(1, acc))
        else:
            return xa_o2_mlin_merge_ext(tail(args), tail(flags), shad, mod, cons(0, acc))

# Intersects self-call arguments against HAMT map FBIP flags, accepting fresh maps or unshadowed
# parameter pass-through/`map-put`/`put` updates.
def xa_o2_mlin_merge_self(args, params, flags, shad, lshad, mod, acc):
    if (flags is None):
        return reverse(acc)
    else:
        flg = head(flags)
        a0 = head(args)
        pn = str(head(params))
        if al_equal(flg, 0):
            return xa_o2_mlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0, acc))
        elif (al_truthy(xa_o2_fresh_map_p(a0, shad, mod)) or
            ((xa_sb_has_p(pn, lshad) is None) and
                (not (xa_o2_mlin_self_arg_k(a0, pn, shad, xa_cmod_xcmfuns(mod)) is None)))):
            return xa_o2_mlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(1, acc))
        else:
            return xa_o2_mlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0, acc))

# Records a direct call site against the HAMT map FBIP table, marking escape on arity mismatch and
# validating both external and self-calls.
def xa_o2_mlin_record_call(hname, args, curfn, shad, lshad, mod, tbl):
    hit = xa_sb_get(hname, tbl)
    if (hit is None):
        return tbl
    else:
        ent = tail(hit)
        if al_equal(nth(1, ent), 1):
            return tbl
        else:
            frec = tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod)))
            if (not al_equal(xa_list_len(args), nth(1, frec))):
                return xa_fp_mark_escape(hname, tbl)
            elif al_equal(hname, curfn):
                nflags = xa_o2_mlin_merge_self(args, nth(2, frec), nth(2, ent), shad, lshad, mod, None)
                return xa_sb_put(hname, [nth(0, ent), 0, nflags], tbl)
            else:
                nflags = xa_o2_mlin_merge_ext(args, nth(2, ent), shad, mod, None)
                return xa_sb_put(hname, [1, 0, nflags], tbl)

# Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear maps to HAMT map FBIP callees.
def xa_o2_mlin_scan_loop(stk, curfn, mod, tbl):
    if (stk is None):
        return tbl
    else:
        top = head(stk)
        rem = tail(stk)
        expr = nth(0, top)
        shad = nth(1, top)
        lshad = nth(2, top)
        if symbolp(expr):
            nm = str(expr)
            if (xa_sb_has_p(nm, shad) is None):
                return xa_o2_mlin_scan_loop(rem, curfn, mod, xa_fp_mark_escape(nm, tbl))
            else:
                return xa_o2_mlin_scan_loop(rem, curfn, mod, tbl)
        elif (pairp(expr) is None):
            return xa_o2_mlin_scan_loop(rem, curfn, mod, tbl)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_mlin_scan_loop(xa_pure_push_items(expr, shad, lshad, rem), curfn, mod, tbl)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_mlin_scan_loop(rem, curfn, mod, tbl)
                elif al_equal(hn, "case"):
                    return xa_o2_mlin_scan_loop(cons([head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod, tbl)
                elif al_equal(hn, "let"):
                    bnds = head(args)
                    s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem)
                    bnames = xa_cap_let_names(bnds, None)
                    nshad = xa_sym_set_add_list(bnames, shad)
                    nlshad = xa_sym_set_add_list(bnames, lshad)
                    return xa_o2_mlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(hn, "let*"):
                    res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem)
                    return xa_o2_mlin_scan_loop(xa_pure_push_items(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod, tbl)
                elif al_equal(hn, "mv-let"):
                    s1 = cons([nth(1, args), shad, lshad], rem)
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_mlin_scan_loop(xa_pure_push_items(tail(tail(args)), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(hn, "lambda"):
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_mlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, rem), curfn, mod, tbl)
                elif al_equal(hn, "cond"):
                    return xa_o2_mlin_scan_loop(xa_o2_rlin_push_cond3(args, shad, lshad, rem), curfn, mod, tbl)
                elif al_equal(hn, "__xa_setq"):
                    return xa_o2_mlin_scan_loop(cons([nth(1, args), shad, lshad], rem), curfn, mod, tbl)
                else:
                    tbl2 = (
                        xa_o2_mlin_record_call(hn, args, curfn, shad, lshad, mod, tbl)
                        if (xa_sb_has_p(hn, shad) is None)
                        else tbl
                    )
                    return xa_o2_mlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod, tbl2)

# Scans every function body in the module to validate callers of HAMT map FBIP candidates.
def xa_o2_mlin_scan_defuns(names, mod, tbl):
    if (names is None):
        return tbl
    else:
        fn = head(names)
        frec = tail(xa_sb_get(fn, xa_cmod_xcmfuns(mod)))
        body = nth(3, frec)
        if (xa_o2_body_mentions_tbl_loop(body, tbl) is None):
            return xa_o2_mlin_scan_defuns(tail(names), mod, tbl)
        else:
            shad0 = xa_sym_set_add_list(nth(2, frec), None)
            stk0 = xa_pure_push_items(body, shad0, None, None)
            tbl2 = xa_o2_mlin_scan_loop(stk0, fn, mod, tbl)
            return xa_o2_mlin_scan_defuns(tail(names), mod, tbl2)

# Disables FBIP in-place `reverse` analysis module-wide if any user function shadows `cons`, `reverse`,
# `null`, `pairp`, `list`, or `values`.
def xa_o2_rlin_ops_shadowed_p(funs):
    return (
        al_bool((not (xa_sb_get("cons", funs) is None))) or
        (
            al_bool((not (xa_sb_get("reverse", funs) is None))) or
            (
                al_bool((not (xa_sb_get("null", funs) is None))) or
                (
                    al_bool((not (xa_sb_get("pairp", funs) is None))) or
                    (
                        al_bool((not (xa_sb_get("list", funs) is None))) or
                        al_bool((not (xa_sb_get("values", funs) is None)))
                    )
                )
            )
        )
    )

# Collects all arguments of a self-TCO call except the accumulator at parameter index `k`.
def xa_o2_rlin_other_args(args, idx, k, acc):
    if (args is None):
        return reverse(acc)
    elif al_equal(idx, k):
        return xa_o2_rlin_other_args(tail(args), (idx + 1), k, acc)
    else:
        return xa_o2_rlin_other_args(tail(args), (idx + 1), k, cons(head(args), acc))

# Recognizes `(reverse active)` in tail position for in-place destructive list reversal.
def xa_o2_rlin_rev_of_p(expr, active, shad):
    return (
        (
            (
                (
                    (xa_o2_is_var_p(nth(1, expr), active) if al_equal(xa_list_len(tail(expr)), 1) else None)
                    if (xa_sb_has_p("reverse", shad) is None)
                    else None
                )
                if al_equal(str(head(expr)), "reverse")
                else None
            )
            if symbolp(head(expr))
            else None
        )
        if pairp(expr)
        else None
    )

# Splits a tail `(values ...)` arg list to verify `(reverse active)` occurs at most once alongside
# non-aliasing siblings.
def xa_o2_rlin_values_split(args, active, shad, revseen, others):
    if (args is None):
        return cons(revseen, reverse(others))
    else:
        a = head(args)
        if ((revseen is None) and al_truthy(xa_o2_rlin_rev_of_p(a, active, shad))):
            return xa_o2_rlin_values_split(tail(args), active, shad, True, others)
        else:
            return xa_o2_rlin_values_split(tail(args), active, shad, revseen, cons(a, others))

# Whitelist of non-escaping predicates (`null`, `pairp`) permitted on an active `rlin` accumulator.
def xa_o2_rlin_safe_pred_p(hn, args, active, shad):
    return (
        (
            (
                xa_o2_is_var_p(head(args), active)
                if (al_equal(hn, "null") or al_equal(hn, "pairp"))
                else None
            )
            if al_equal(xa_list_len(args), 1)
            else None
        )
        if (xa_sb_has_p(hn, shad) is None)
        else None
    )

# Explicit-stack FBIP `rlin` verifier proving an accumulator is only extended via `cons`, never escapes,
# and ends in tail `reverse`.
def xa_o2_rlin_loop(stk, fname, arity, k, has_rev):
    if (stk is None):
        return has_rev
    else:
        it = head(stk)
        rem = tail(stk)
        expr = nth(0, it)
        tail_2 = nth(1, it)
        active = nth(2, it)
        shad = nth(3, it)
        if (active is None):
            return xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
        elif symbolp(expr):
            if al_equal(str(expr), active):
                return None
            else:
                return xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
        elif (pairp(expr) is None):
            return xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(expr, active, shad, rem), fname, arity, k, has_rev)
            else:
                hn = str(hd)
                if al_equal(hn, active):
                    return None
                elif (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
                elif al_equal(hn, "with-arena"):
                    if al_truthy(xa_exprs_use_var_p(args, active)):
                        return None
                    else:
                        return xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
                elif al_equal(hn, "__xa_uniq"):
                    return xa_o2_rlin_loop((cons([nth(1, args), tail_2, active, shad], rem) if pairp(tail(args)) else rem), fname, arity, k, has_rev)
                elif al_equal(hn, "if"):
                    argc = xa_list_len(args)
                    if al_equal(argc, 2):
                        s1 = cons([nth(1, args), tail_2, active, shad], rem)
                        return xa_o2_rlin_loop(cons([head(args), None, active, shad], s1), fname, arity, k, has_rev)
                    elif al_equal(argc, 3):
                        s1 = cons([nth(2, args), tail_2, active, shad], rem)
                        s2 = cons([nth(1, args), tail_2, active, shad], s1)
                        return xa_o2_rlin_loop(cons([head(args), None, active, shad], s2), fname, arity, k, has_rev)
                    else:
                        return None
                elif al_equal(hn, "progn"):
                    return xa_o2_rlin_loop(xa_o2_lin_push_seq(args, tail_2, active, shad, rem), fname, arity, k, has_rev)
                elif al_equal(hn, "cond"):
                    cr = xa_o2_vlin_push_cond(args, tail_2, active, shad, rem)
                    if (cr is None):
                        return None
                    else:
                        return xa_o2_rlin_loop(tail(cr), fname, arity, k, has_rev)
                elif al_equal(hn, "case"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        cr = xa_o2_lin_push_case(tail(args), tail_2, active, shad, cons([head(args), None, active, shad], rem))
                        if (cr is None):
                            return None
                        else:
                            return xa_o2_rlin_loop(tail(cr), fname, arity, k, has_rev)
                elif al_equal(hn, "let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (xa_o2_vlin_let_bnds_ok_p(head(args)) is None)):
                        return None
                    else:
                        bnds = head(args)
                        bnames = xa_cap_let_names(bnds, None)
                        nact = (None if al_truthy(xa_euv_sym_in_list_p(bnames, active)) else active)
                        nshad = xa_sym_set_add_list(bnames, shad)
                        s1 = xa_o2_lin_push_seq(tail(args), tail_2, nact, nshad, rem)
                        return xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(bnds, None), active, shad, s1), fname, arity, k, has_rev)
                elif al_equal(hn, "let*"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        lr = xa_o2_vlin_letstar_step(head(args), tail(args), tail_2, active, shad, rem)
                        if (lr is None):
                            return None
                        else:
                            return xa_o2_rlin_loop(tail(lr), fname, arity, k, has_rev)
                elif al_equal(hn, "mv-let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (pairp(tail(tail(args))) is None) or
                        (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return None
                    else:
                        vars = head(args)
                        nact = (None if al_truthy(xa_euv_sym_in_list_p(vars, active)) else active)
                        nshad = xa_sym_set_add_list(vars, shad)
                        s1 = xa_o2_lin_push_seq(tail(tail(args)), tail_2, nact, nshad, rem)
                        return xa_o2_rlin_loop(cons([nth(1, args), None, active, shad], s1), fname, arity, k, has_rev)
                elif al_equal(hn, "lambda"):
                    if ((pairp(args) is None) or (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return None
                    elif ((not al_truthy(xa_euv_sym_in_list_p(head(args), active))) and
                        al_truthy(xa_exprs_use_var_p(tail(args), active))):
                        return None
                    else:
                        return xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
                elif al_equal(hn, "__xa_setq"):
                    if ((pairp(args) is None) or (symbolp(head(args)) is None) or (pairp(tail(args)) is None)):
                        return None
                    elif al_equal(str(head(args)), active):
                        return None
                    else:
                        return xa_o2_rlin_loop(cons([nth(1, args), None, active, shad], rem), fname, arity, k, has_rev)
                elif al_equal(hn, "__xa_while"):
                    if al_truthy(xa_exprs_use_var_p(args, active)):
                        return None
                    else:
                        return xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
                elif al_truthy(xa_o2_rlin_safe_pred_p(hn, args, active, shad)):
                    return xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
                elif al_truthy(xa_o2_rlin_rev_of_p(expr, active, shad)):
                    if (tail_2 is None):
                        return None
                    else:
                        return xa_o2_rlin_loop(rem, fname, arity, k, True)
                elif (al_equal(hn, "values") and al_truthy(tail_2) and (xa_sb_has_p("values", shad) is None)):
                    vr = xa_o2_rlin_values_split(args, active, shad, None, None)
                    if al_truthy(head(vr)):
                        if al_truthy(xa_exprs_use_var_p(tail(vr), active)):
                            return None
                        else:
                            return xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(tail(vr), active, shad, rem), fname, arity, k, True)
                    else:
                        return xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, has_rev)
                elif (al_equal(hn, fname) and (xa_sb_has_p(hn, shad) is None)):
                    if ((tail_2 is None) or (not al_equal(xa_list_len(args), arity))):
                        return None
                    else:
                        chk = xa_o2_rlin_self_checks(nth(k, args), xa_o2_rlin_other_args(args, 0, k, None), active, shad)
                        if al_eq(chk, sym("bad")):
                            return None
                        else:
                            return xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(chk, active, shad, rem), fname, arity, k, has_rev)
                else:
                    return xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, has_rev)

# Verifies whether parameter `k` qualifies for FBIP in-place `reverse` across its function body.
def xa_o2_check_rlin_body(fname, arity, k, pname, params, body):
    shad0 = xa_sym_set_add_list(params, None)
    return xa_o2_rlin_loop(xa_o2_lin_push_seq(body, True, pname, shad0, None), fname, arity, k, None)

# Counts occurrences of a parameter name to reject duplicate parameter names in `rlin` candidates.
def xa_o2_rlin_count_sym(pn, params, cnt):
    if (params is None):
        return cnt
    elif al_equal(str(head(params)), pn):
        return xa_o2_rlin_count_sym(pn, tail(params), (cnt + 1))
    else:
        return xa_o2_rlin_count_sym(pn, tail(params), cnt)

# Computes initial per-parameter `rlin` candidate flags for unique, unmutated, uncaptured parameters.
def xa_o2_rlin_init_flags(fname, arity, params, idx, allparams, body, mset, cset, has1, acc):
    if (params is None):
        if al_truthy(has1):
            return cons(True, reverse(acc))
        else:
            return None
    else:
        pn = str(head(params))
        ok = (
            (
                (
                    (
                        (
                            xa_o2_check_rlin_body(fname, arity, idx, pn, allparams, body)
                            if al_equal(xa_o2_rlin_count_sym(pn, allparams, 0), 1)
                            else None
                        )
                        if (xa_sb_has_p(pn, cset) is None)
                        else None
                    )
                    if (xa_sb_has_p(pn, mset) is None)
                    else None
                )
                if (not al_equal(pn, "t"))
                else None
            )
            if (not al_equal(pn, "nil"))
            else None
        )
        flg = (1 if al_truthy(ok) else 0)
        nh = (True if al_truthy(ok) else has1)
        return xa_o2_rlin_init_flags(fname, arity, tail(params), (idx + 1), allparams, body, mset, cset, nh, cons(flg, acc))

# Pushes `let` initializer RHSs paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
def xa_o2_rlin_push_rhss3(bnds, shad, lshad, stk):
    if (bnds is None):
        return stk
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            return xa_o2_rlin_push_rhss3(tail(bnds), shad, lshad, cons([nth(1, b), shad, lshad], stk))
        else:
            return xa_o2_rlin_push_rhss3(tail(bnds), shad, lshad, stk)

# Pushes all `cond` clause expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
def xa_o2_rlin_push_cond3(cls, shad, lshad, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_o2_rlin_push_cond3(tail(cls), shad, lshad, xa_pure_push_items(cl, shad, lshad, stk))
        else:
            return xa_o2_rlin_push_cond3(tail(cls), shad, lshad, stk)

# Pushes all `case` clause bodies paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
def xa_o2_rlin_push_case3(cls, shad, lshad, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_o2_rlin_push_case3(tail(cls), shad, lshad, xa_pure_push_items(tail(cl), shad, lshad, stk))
        else:
            return xa_o2_rlin_push_case3(tail(cls), shad, lshad, stk)

# Queues `let*` RHSs while extending both `shad` and local-shadow `lshad` for `rlin` call-site scanning.
def xa_o2_rlin_scan_letstar(bnds, shad, lshad, stk):
    if (bnds is None):
        return [shad, lshad, stk]
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (pairp(tail(b)) is None)):
            return xa_o2_rlin_scan_letstar(tail(bnds), shad, lshad, stk)
        else:
            s1 = cons([nth(1, b), shad, lshad], stk)
            vn = str(xa_mac_bnd_var(b))
            return xa_o2_rlin_scan_letstar(tail(bnds), xa_avl_put(vn, True, shad), xa_avl_put(vn, True, lshad), s1)

# Tests whether a self-call passes accumulator `pn` directly, via `(cons _ pn)` or through a join of those
# (xa-o2-join-arg-walk).
def xa_o2_rlin_self_pass_p(arg, pn, shad):
    return al_bool((not (xa_o2_join_arg_walk([cons(arg, shad)], sym("r"), pn, sym("none"), None, None) is None)))

# Expressions of an `rlin` self-call that may not mention the accumulator `active` (the other arguments and the
# accumulator argument's join checks), or `'bad` when the accumulator argument has another shape or one mentions it.
def xa_o2_rlin_self_checks(ak, others, active, shad):
    jr = xa_o2_join_arg_walk([cons(ak, shad)], sym("r"), active, sym("none"), None, None)
    if (jr is None):
        return sym("bad")
    else:
        chk = xa_append_fast(tail(jr), others)
        if al_truthy(xa_exprs_use_var_p(chk, active)):
            return sym("bad")
        else:
            return chk

# Intersects self-call arguments against `rlin` flags, accepting fresh spines or unshadowed `pn`/`(cons _
# pn)` pass-through.
def xa_o2_rlin_merge_self(args, params, flags, shad, lshad, mod, acc):
    if (flags is None):
        return reverse(acc)
    else:
        flg = head(flags)
        a0 = head(args)
        pn = str(head(params))
        if al_equal(flg, 0):
            return xa_o2_rlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0, acc))
        elif (al_truthy(xa_o2_fresh_spine_p(a0, shad, mod)) or
            ((xa_sb_has_p(pn, lshad) is None) and al_truthy(xa_o2_rlin_self_pass_p(a0, pn, shad)))):
            return xa_o2_rlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(1, acc))
        else:
            return xa_o2_rlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod, cons(0, acc))

# Records a direct call site against the `rlin` table, verifying fresh spines on external calls and
# pass-through on self-calls.
def xa_o2_rlin_record_call(hname, args, curfn, shad, lshad, mod, tbl):
    hit = xa_sb_get(hname, tbl)
    if (hit is None):
        return tbl
    else:
        ent = tail(hit)
        if al_equal(nth(1, ent), 1):
            return tbl
        else:
            frec = tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod)))
            if (not al_equal(xa_list_len(args), nth(1, frec))):
                return xa_fp_mark_escape(hname, tbl)
            elif al_equal(hname, curfn):
                nflags = xa_o2_rlin_merge_self(args, nth(2, frec), nth(2, ent), shad, lshad, mod, None)
                return xa_sb_put(hname, [nth(0, ent), 0, nflags], tbl)
            else:
                nflags = xa_o2_lin_merge_ext(args, nth(2, ent), shad, mod, None)
                return xa_sb_put(hname, [1, 0, nflags], tbl)

# Explicit-stack call-site and escape scanner verifying all callers supply freshly owned spines to `rlin` callees.
def xa_o2_rlin_scan_loop(stk, curfn, mod, tbl):
    if (stk is None):
        return tbl
    else:
        top = head(stk)
        rem = tail(stk)
        expr = nth(0, top)
        shad = nth(1, top)
        lshad = nth(2, top)
        if symbolp(expr):
            nm = str(expr)
            if (xa_sb_has_p(nm, shad) is None):
                return xa_o2_rlin_scan_loop(rem, curfn, mod, xa_fp_mark_escape(nm, tbl))
            else:
                return xa_o2_rlin_scan_loop(rem, curfn, mod, tbl)
        elif (pairp(expr) is None):
            return xa_o2_rlin_scan_loop(rem, curfn, mod, tbl)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_rlin_scan_loop(xa_pure_push_items(expr, shad, lshad, rem), curfn, mod, tbl)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_rlin_scan_loop(rem, curfn, mod, tbl)
                elif al_equal(hn, "case"):
                    return xa_o2_rlin_scan_loop(cons([head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod, tbl)
                elif al_equal(hn, "let"):
                    bnds = head(args)
                    s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem)
                    bnames = xa_cap_let_names(bnds, None)
                    nshad = xa_sym_set_add_list(bnames, shad)
                    nlshad = xa_sym_set_add_list(bnames, lshad)
                    return xa_o2_rlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(hn, "let*"):
                    res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem)
                    return xa_o2_rlin_scan_loop(xa_pure_push_items(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod, tbl)
                elif al_equal(hn, "mv-let"):
                    s1 = cons([nth(1, args), shad, lshad], rem)
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_rlin_scan_loop(xa_pure_push_items(tail(tail(args)), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(hn, "lambda"):
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_rlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, rem), curfn, mod, tbl)
                elif al_equal(hn, "cond"):
                    return xa_o2_rlin_scan_loop(xa_o2_rlin_push_cond3(args, shad, lshad, rem), curfn, mod, tbl)
                elif al_equal(hn, "__xa_setq"):
                    return xa_o2_rlin_scan_loop(cons([nth(1, args), shad, lshad], rem), curfn, mod, tbl)
                else:
                    tbl2 = (
                        xa_o2_rlin_record_call(hn, args, curfn, shad, lshad, mod, tbl)
                        if (xa_sb_has_p(hn, shad) is None)
                        else tbl
                    )
                    return xa_o2_rlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod, tbl2)

# Scans every function body in the module to validate callers of FBIP `rlin` candidates.
def xa_o2_rlin_scan_defuns(names, mod, tbl):
    if (names is None):
        return tbl
    else:
        fn = head(names)
        frec = tail(xa_sb_get(fn, xa_cmod_xcmfuns(mod)))
        body = nth(3, frec)
        if (xa_o2_body_mentions_tbl_loop(body, tbl) is None):
            return xa_o2_rlin_scan_defuns(tail(names), mod, tbl)
        else:
            shad0 = xa_sym_set_add_list(nth(2, frec), None)
            stk0 = xa_pure_push_items(body, shad0, None, None)
            tbl2 = xa_o2_rlin_scan_loop(stk0, fn, mod, tbl)
            return xa_o2_rlin_scan_defuns(tail(names), mod, tbl2)

# Explicit-stack scan checking whether an AST constructs any unboxed `__xa_raw_f64_struct` or `__xa_raw_i64_struct`.
def xa_o2_has_raw_struct_loop(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            nm = str(e)
            if (al_equal(nm, "__xa_raw_f64_struct") or al_equal(nm, "__xa_raw_i64_struct")):
                return True
            else:
                return xa_o2_has_raw_struct_loop(rem)
        elif pairp(e):
            if (symbolp(head(e)) and
                (al_equal(str(head(e)), "quote") or al_equal(str(head(e)), "__xa_vec_lit"))):
                return xa_o2_has_raw_struct_loop(rem)
            else:
                return xa_o2_has_raw_struct_loop(cons(head(e), cons(tail(e), rem)))
        else:
            return xa_o2_has_raw_struct_loop(rem)

# True when integer block id `b` appears in list `xs`.
# local
def xa_air_r1_mem_i64_p(b: int, xs):
    if (xs is None):
        return None
    elif al_num_eq(head(xs), b):
        return True
    else:
        return xa_air_r1_mem_i64_p(b, tail(xs))

# Track up to 4 distinct using blocks per var (capped at `'many` beyond 4).
# local
def xa_air_r1_mark_use(v, b: int, um):
    cur = um.get(v)
    if (cur is None):
        return map_put(um, v, [b])
    elif (al_eq(cur, sym("many")) or al_truthy(xa_air_r1_mem_i64_p(b, cur))):
        return um
    elif (xa_list_len(cur) < 4):
        return map_put(um, v, cons(b, cur))
    else:
        return map_put(um, v, sym("many"))

# local
def xa_air_r1_mark_bargs(as_, b: int, um):
    if (as_ is None):
        return um
    else:
        a = head(as_)
        return xa_air_r1_mark_bargs(tail(as_), b, (
            xa_air_r1_mark_use(xa_air_v_op_arg1(a), b, um)
            if al_eq(xa_air_v_op_tag(a), sym("var"))
            else um
        ))

# local
def xa_air_r1_mark_ops(as_, b: int, um):
    if (as_ is None):
        return um
    else:
        a = head(as_)
        tg = xa_air_v_op_tag(a)
        if al_eq(tg, sym("var")):
            return xa_air_r1_mark_ops(tail(as_), b, xa_air_r1_mark_use(xa_air_v_op_arg1(a), b, um))
        elif al_eq(tg, sym("blk-ref")):
            return xa_air_r1_mark_ops(tail(as_), b, xa_air_r1_mark_bargs(xa_air_v_op_arg2(a), b, um))
        elif al_eq(tg, sym("sw-arm")):
            br = xa_air_v_op_arg2(a)
            return xa_air_r1_mark_ops(tail(as_), b, (
                xa_air_r1_mark_bargs(xa_air_v_op_arg2(br), b, um)
                if al_eq(xa_air_v_op_tag(br), sym("blk-ref"))
                else um
            ))
        else:
            return xa_air_r1_mark_ops(tail(as_), b, um)

# local
def xa_air_r1_uses_insts(insts: list[Any], i: int, n: int, b: int, um):
    if (i >= n):
        return um
    else:
        return xa_air_r1_uses_insts(insts, al_wrap((i + 1)), n, b, xa_air_r1_mark_ops(xa_air_inst_args(al_vec_ref(insts, i)), b, um))

def xa_air_r1_uses_blks(blocks: list[Any], b: int, nb: int, um):
    if (b >= nb):
        return um
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        um1 = xa_air_r1_uses_insts(insts, 0, al_len(insts), b, um)
        um2 = (um1 if (tm is None) else xa_air_r1_mark_ops(xa_air_term_args(tm), b, um1))
        return xa_air_r1_uses_blks(blocks, al_wrap((b + 1)), nb, um2)

# Never sink `l.sext`/`l.zext` away from their producing `l.load`/`l.loadx` (preserves fused `movslq`/`movzbl`).
def xa_air_r1_pure_sink_op_p(op):
    return (
        al_equal(op, "l.add") or
        (
            al_equal(op, "l.sub") or
            (
                al_equal(op, "l.and") or
                (
                    al_equal(op, "l.or") or
                    (
                        al_equal(op, "l.xor") or
                        (
                            al_equal(op, "l.shl") or
                            (
                                al_equal(op, "l.sar") or
                                (
                                    al_equal(op, "l.shr") or
                                    (al_equal(op, "l.trunc") or (al_equal(op, "l.fix.word") or al_equal(op, "h.const")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# True when no var operand of `as` has GC-managed `val` type (safe to sink across any block without extending GC roots).
def xa_air_r1_no_val_args_p(as_, vt):
    if (as_ is None):
        return True
    elif (al_eq(xa_air_v_op_tag(head(as_)), sym("var")) and
        al_equal(str(xa_air_v_val_type(xa_air_v_op_arg1(head(as_)), vt)), "val")):
        return None
    else:
        return xa_air_r1_no_val_args_p(tail(as_), vt)

# True when instruction `ins` is a pinned op (such as `h.refine`) that must stay in the leading prefix of its block.
def xa_air_r1_pinned_inst_p(ins):
    op = xa_air_inst_op(ins)
    opstr = (op if stringp(op) else str(op))
    if al_equal(opstr, "h.refine"):
        return True
    else:
        info = xa_air_op_info(opstr)
        return (al_bool((not (info is None))) and al_bool((not al_num_eq((nth(5, info) & 4), 0))))

# Strictly tail-recursive check whether variable name `dn` appears in fact S-expression worklist `wl`.
# local
def xa_air_r1_sexp_has_var_wl(wl, dn):
    if (wl is None):
        return None
    elif pairp(head(wl)):
        return xa_air_r1_sexp_has_var_wl(cons(head(head(wl)), cons(tail(head(wl)), tail(wl))), dn)
    elif ((stringp(head(wl)) or symbolp(head(wl))) and al_equal(str(head(wl)), dn)):
        return True
    else:
        return xa_air_r1_sexp_has_var_wl(tail(wl), dn)

# True when any leading pinned instruction in `v` references `dn` in its operands or facts.
def xa_air_r1_pinned_uses_var_p(v: list[Any], i: int, n: int, dn):
    if ((i >= n) or (not al_truthy(xa_air_r1_pinned_inst_p(al_vec_ref(v, i))))):
        return None
    else:
        ins = al_vec_ref(v, i)
        hit = al_or(
            xa_air_sbb_ops_uses_any_p(xa_air_inst_args(ins), map_put({}, dn, True)),
            lambda: xa_air_r1_sexp_has_var_wl(xa_air_inst_facts(ins), dn)
        )
        if al_truthy(hit):
            return True
        else:
            return xa_air_r1_pinned_uses_var_p(v, al_wrap((i + 1)), n, dn)

# True when block `tid`'s leading pinned-op prefix references variable `dn`.
def xa_air_r1_blk_pinned_uses_p(blocks: list[Any], tid: int, dn):
    insts = xa_air_blk_insts(al_vec_ref(blocks, tid))
    return xa_air_r1_pinned_uses_var_p(insts, 0, al_len(insts), dn)

# Push leading pinned instructions `v[i..p)` in reverse onto `acc`, returning `(cons p acc)`.
# local
def xa_air_r1_push_pinned(v: list[Any], i: int, n: int, acc):
    if ((i >= n) or (not al_truthy(xa_air_r1_pinned_inst_p(al_vec_ref(v, i))))):
        return cons(i, acc)
    else:
        return xa_air_r1_push_pinned(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))

# True when any instruction in `v[i..n)` references `dn` inside its relational `facts` S-expression.
# local
def xa_air_r1_insts_facts_uses_p(v: list[Any], i: int, n: int, dn):
    if (i >= n):
        return None
    elif al_truthy(xa_air_r1_sexp_has_var_wl(xa_air_inst_facts(al_vec_ref(v, i)), dn)):
        return True
    else:
        return xa_air_r1_insts_facts_uses_p(v, al_wrap((i + 1)), n, dn)

# True when every target block in `ts` is a distinct cold block clean of prior sinks/substs, pinned uses, and fact refs.
# local
def xa_air_r1_cold_tgts_ok_p(ts, b: int, blocks: list[Any], cold_m, sunk_from, sink_m, csub_m, dn):
    if (ts is None):
        return True
    else:
        t0 = head(ts)
        ti = xa_air_blk_insts(al_vec_ref(blocks, t0))
        if ((not al_num_eq(t0, b)) and
            (t0 in cold_m) and
            (not (t0 in sunk_from)) and
            (not (t0 in sink_m)) and
            (not (t0 in csub_m)) and
            (not al_truthy(xa_air_r1_blk_pinned_uses_p(blocks, t0, dn))) and
            (not al_truthy(xa_air_r1_insts_facts_uses_p(ti, 0, al_len(ti), dn)))):
            return xa_air_r1_cold_tgts_ok_p(tail(ts), b, blocks, cold_m, sunk_from, sink_m, csub_m, dn)
        else:
            return None

# Clone `ins` into each extra cold target block `ts` with a fresh dst name and record local `dn -> dn_k` substs.
# local
def xa_air_r1_clone_extra(ts, ins, dn, d0, op, vt, taken, sink_m, csub_m):
    if (ts is None):
        return [taken, sink_m, csub_m]
    else:
        tk = head(ts)
        dnk = xa_air_opt_loop_fresh_blk(("_r1c_" + dn + "_"), "", tk, vt, taken)
        insk = xa_air_mk_inst(
            [[dnk, xa_air_v_param_type(d0)]],
            op,
            xa_air_inst_args(ins),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_inst_attrs(ins)
        )
        sm1 = map_put(sink_m, tk, cons(insk, sink_m.get(tk)))
        cs1 = map_put(csub_m, tk, map_put((csub_m.get(tk) if (tk in csub_m) else {}), dn, [sym("var"), dnk]))
        return xa_air_r1_clone_extra(tail(ts), ins, dn, d0, op, vt, map_put(taken, dnk, True), sm1, cs1)

# local
def xa_air_r1_sink_scan_blk(blocks: list[Any], insts: list[Any], i: int, b: int, cold_m, um, vt, taken, sink_m, csub_m, sunk_from, kept, chg):
    if (i < 0):
        return [xa_air_list_to_vec(kept), taken, sink_m, csub_m, chg]
    else:
        ins = al_vec_ref(insts, i)
        ds = xa_air_inst_dsts(ins)
        op = str(xa_air_inst_op(ins))
        dn = (xa_air_v_dst_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        tgts = (None if (dn is None) else um.get(dn))
        can = (
            (
                (
                    (
                        xa_air_r1_no_val_args_p(xa_air_inst_args(ins), vt)
                        if al_truthy(xa_air_r1_pure_sink_op_p(op))
                        else None
                    )
                    if (not (b in csub_m))
                    else None
                )
                if (not al_eq(tgts, sym("many")))
                else None
            )
            if pairp(tgts)
            else None
        )
        if (al_truthy(can) and
            (tail(tgts) is None) and
            (not al_num_eq(head(tgts), b)) and
            (head(tgts) in cold_m) and
            (not (head(tgts) in csub_m)) and
            (not al_truthy(xa_air_r1_blk_pinned_uses_p(blocks, head(tgts), dn)))):
            t0 = head(tgts)
            return xa_air_r1_sink_scan_blk(blocks, insts, al_wrap((i - 1)), b, cold_m, um, vt, taken, map_put(sink_m, t0, cons(ins, sink_m.get(t0))), csub_m, sunk_from, kept, True)
        elif (al_truthy(can) and
            pairp(tail(tgts)) and
            ((tail(tail(tgts)) is None) or al_equal(op, "l.fix.word")) and
            al_truthy(xa_air_r1_cold_tgts_ok_p(tgts, b, blocks, cold_m, sunk_from, sink_m, csub_m, dn))):
            t0 = head(tgts)
            sm1 = map_put(sink_m, t0, cons(ins, sink_m.get(t0)))
            cr = xa_air_r1_clone_extra(tail(tgts), ins, dn, head(ds), op, vt, taken, sm1, csub_m)
            return xa_air_r1_sink_scan_blk(blocks, insts, al_wrap((i - 1)), b, cold_m, um, vt, nth(0, cr), nth(1, cr), nth(2, cr), sunk_from, kept, True)
        else:
            return xa_air_r1_sink_scan_blk(blocks, insts, al_wrap((i - 1)), b, cold_m, um, vt, taken, sink_m, csub_m, sunk_from, cons(ins, kept), chg)

# local
def xa_air_r1_cold_set(blocks: list[Any], b: int, nb: int, m):
    if (b >= nb):
        return m
    else:
        is_c = xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "cold")
        return xa_air_r1_cold_set(blocks, al_wrap((b + 1)), nb, (map_put(m, b, True) if al_truthy(is_c) else m))

# local
def xa_air_r1_sink_blks(blocks: list[Any], rrpo, cold_m, um, vt, taken, sink_m, csub_m, sunk_from, edits, chg):
    if (rrpo is None):
        return [edits, sink_m, csub_m, chg]
    elif (head(rrpo) in cold_m):
        return xa_air_r1_sink_blks(blocks, tail(rrpo), cold_m, um, vt, taken, sink_m, csub_m, sunk_from, edits, chg)
    else:
        b = head(rrpo)
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        r = xa_air_r1_sink_scan_blk(blocks, insts, al_wrap((al_len(insts) - 1)), b, cold_m, um, vt, taken, sink_m, csub_m, sunk_from, None, None)
        bchg = nth(4, r)
        ed1 = (
            map_put(edits, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            ))
            if al_truthy(bchg)
            else edits
        )
        return xa_air_r1_sink_blks(blocks, tail(rrpo), cold_m, um, vt, nth(1, r), nth(2, r), nth(3, r), (map_put(sunk_from, b, True) if al_truthy(bchg) else sunk_from), ed1, (chg if al_truthy(chg) else bchg))

# Tail-recursively split leading pinned instructions of list `ys` and insert forward-ordered `xs` after them.
# local
def xa_air_r1_prepend_list_loop(xs, ys, acc):
    if (pairp(ys) and al_truthy(xa_air_r1_pinned_inst_p(head(ys)))):
        return xa_air_r1_prepend_list_loop(xs, tail(ys), cons(head(ys), acc))
    else:
        return xa_rev_prepend(xa_rev_prepend(xs, acc), ys)

# Insert forward-ordered instructions `xs` immediately after the leading pinned-op prefix of list `ys`.
def xa_air_r1_prepend_list(xs, ys):
    if (xs is None):
        return ys
    else:
        return xa_air_r1_prepend_list_loop(xs, ys, None)

# Insert forward-ordered instructions `xs` immediately after the leading pinned-op prefix of `v`.
def xa_air_r1_prepend_vec(xs, v: list[Any], i: int, n: int, acc):
    pr = xa_air_r1_push_pinned(v, i, n, None)
    p = head(pr)
    a1 = xa_rev_prepend(xs, tail(pr))
    return xa_air_opt_ll_vec_slice(v, p, n, a1)

# local
def xa_air_r1_subst_insts(insts: list[Any], i: int, n: int, sm, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(insts, i)
        nas = xa_air_opt_subst_ops(xa_air_inst_args(ins), sm, None)
        return xa_air_r1_subst_insts(insts, al_wrap((i + 1)), n, sm, cons(
            xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                xa_air_inst_op(ins),
                nas,
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            ),
            acc
        ))

def xa_air_r1_sink_apply(blocks: list[Any], b: int, nb: int, edits, sink_m, csub_m, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b0 = (edits.get(b) if (b in edits) else al_vec_ref(blocks, b))
        snk = sink_m.get(b)
        csm = csub_m.get(b)
        i0 = xa_air_blk_insts(b0)
        i1 = (i0 if (csm is None) else xa_air_r1_subst_insts(i0, 0, al_len(i0), csm, None))
        t0 = xa_air_blk_term(b0)
        t1 = (
            t0
            if ((csm is None) or (t0 is None))
            else xa_air_mk_term(
                xa_air_term_op(t0),
                xa_air_opt_subst_ops(xa_air_term_args(t0), csm, None),
                xa_air_term_src(t0),
                xa_air_term_attrs(t0)
            )
        )
        i2 = (i1 if (snk is None) else xa_air_r1_prepend_vec(snk, i1, 0, al_len(i1), reverse(snk)))
        b1 = (
            b0
            if ((snk is None) and (csm is None))
            else xa_air_mk_blk(b, xa_air_blk_name(b0), xa_air_blk_params(b0), i2, t1, xa_air_blk_attrs(b0))
        )
        return xa_air_r1_sink_apply(blocks, al_wrap((b + 1)), nb, edits, sink_m, csub_m, cons(b1, acc))

# Public entry R1-B: Sink pure non-val-operand instructions used solely in 1-2 (up to 4 for l.fix.word) cold blocks.
# local
def xa_air_opt_r1_sink_once(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    vt = xa_air_fn_valtbl(fn)
    cold_m = xa_air_r1_cold_set(blocks, 0, nb, {})
    if al_num_eq(al_len(cold_m), 0):
        return fn
    else:
        pri = xa_air_opt_blks_pri(blocks, xa_air_fn_blkidx(fn))
        rpo = nth(1, pri)
        if (not al_num_eq(xa_list_len(rpo), nb)):
            return fn
        else:
            um = xa_air_r1_uses_blks(blocks, 0, nb, {})
            r = xa_air_r1_sink_blks(blocks, reverse(rpo), cold_m, um, vt, {}, {}, {}, {}, {}, None)
            if (not al_truthy(nth(3, r))):
                return fn
            else:
                return xa_air_opt_rebuild_fn(
                    fn,
                    xa_air_r1_sink_apply(blocks, 0, nb, nth(0, r), nth(1, r), nth(2, r), None)
                )

def xa_air_opt_r1_sink_cold_fn(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        f1 = xa_air_opt_r1_sink_once(fn)
        if al_eq(f1, fn):
            return fn
        else:
            f2 = xa_air_opt_r1_sink_once(f1)
            if al_eq(f2, f1):
                return f1
            else:
                return xa_air_opt_r1_sink_once(f2)

# Match single-pred `B2` with 0 params and 1 inst `(c2 = l.ult (i K2) ln; br c2 B3 Trap)` where `K2 >= k1`.
# local
def xa_air_r1_match_c2(blk, k1: int, ln, trap):
    ps = xa_air_blk_params(blk)
    insts = xa_air_blk_insts(blk)
    tm = xa_air_blk_term(blk)
    if (pairp(ps) or
        (not al_num_eq(al_len(insts), 1)) or
        (tm is None) or
        (not al_equal(str(xa_air_term_op(tm)), "br"))):
        return None
    else:
        i0 = insts[0]
        d0 = xa_air_inst_dsts(i0)
        a0 = xa_air_inst_args(i0)
        tas = xa_air_term_args(tm)
        if (al_equal(str(xa_air_inst_op(i0)), "l.ult") and
            pairp(d0) and
            (tail(d0) is None) and
            al_num_eq(xa_list_len(a0), 2) and
            al_eq(xa_air_v_op_tag(nth(0, a0)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(0, a0)))) and
            (xa_air_v_op_arg1(nth(0, a0)) >= k1) and
            (xa_air_v_op_arg1(nth(0, a0)) <= 1073741823) and
            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, a0)), ln) and
            al_num_eq(xa_list_len(tas), 3) and
            al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, tas)), xa_air_v_dst_name(head(d0))) and
            al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) and
            al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")) and
            (xa_air_v_op_arg2(nth(2, tas)) is None) and
            al_equal(xa_air_v_op_arg1(nth(2, tas)), trap)):
            return [xa_air_v_op_arg1(nth(0, a0)), xa_air_v_dst_name(head(d0)), nth(1, tas)]
        else:
            return None

# Match single-pred `B2` with 0 params and 2 insts `(v2 = l.add base (i K2); c2 = l.ult v2 ln; br c2 B3 F2)`
# where `base` is either `x` (so `d = K2`) or `x`'s base `bx` (`x = l.add bx K1`, so `d = K2 - K1`), `1 <= d <= 16`.
# local
def xa_air_r1_match_bw2(blk, x, ln, bx, k1: int):
    ps = xa_air_blk_params(blk)
    insts = xa_air_blk_insts(blk)
    tm = xa_air_blk_term(blk)
    if (pairp(ps) or
        (not al_num_eq(al_len(insts), 2)) or
        (tm is None) or
        (not al_equal(str(xa_air_term_op(tm)), "br"))):
        return None
    else:
        i0 = insts[0]
        i1 = insts[1]
        d0 = xa_air_inst_dsts(i0)
        d1 = xa_air_inst_dsts(i1)
        a0 = xa_air_inst_args(i0)
        a1 = xa_air_inst_args(i1)
        tas = xa_air_term_args(tm)
        is_add = (
            (
                (
                    (
                        (
                            (
                                xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, a0)))
                                if al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i"))
                                else None
                            )
                            if al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var"))
                            else None
                        )
                        if al_num_eq(xa_list_len(a0), 2)
                        else None
                    )
                    if (tail(d0) is None)
                    else None
                )
                if pairp(d0)
                else None
            )
            if al_equal(str(xa_air_inst_op(i0)), "l.add")
            else None
        )
        b0 = (xa_air_v_op_arg1(nth(0, a0)) if al_truthy(is_add) else None)
        k2 = (xa_air_v_op_arg1(nth(1, a0)) if al_truthy(is_add) else -1)
        dk = (k2 if (al_truthy(is_add) and al_equal(b0, x)) else (al_wrap((k2 - k1)) if (al_truthy(is_add) and (not (bx is None)) and al_equal(b0, bx)) else -1))
        if ((dk >= 1) and
            (dk <= 16) and
            al_equal(str(xa_air_inst_op(i1)), "l.ult") and
            pairp(d1) and
            (tail(d1) is None) and
            al_num_eq(xa_list_len(a1), 2) and
            al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, a1)), xa_air_v_dst_name(head(d0))) and
            al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, a1)), ln) and
            al_num_eq(xa_list_len(tas), 3) and
            al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, tas)), xa_air_v_dst_name(head(d1))) and
            al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) and
            (xa_air_v_op_arg2(nth(1, tas)) is None) and
            al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref"))):
            return [
                dk,
                xa_air_v_dst_name(head(d0)),
                xa_air_v_dst_name(head(d1)),
                xa_air_v_op_arg1(nth(1, tas)),
                nth(2, tas),
                i0
            ]
        else:
            return None

# Unwrap `x = (l.add bx (i K1))` (`1 <= K1 <= 16`) in `def-m`, returning `(cons bx K1)` or `(cons nil 0)`.
# local
def xa_air_r1_addk_of(x, def_m):
    ins = def_m.get(x)
    if ((ins is None) or (not al_equal(str(xa_air_inst_op(ins)), "l.add"))):
        return cons(None, 0)
    else:
        as_ = xa_air_inst_args(ins)
        if (al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_)))) and
            (xa_air_v_op_arg1(nth(1, as_)) >= 1) and
            (xa_air_v_op_arg1(nth(1, as_)) <= 16)):
            return cons(xa_air_v_op_arg1(nth(0, as_)), xa_air_v_op_arg1(nth(1, as_)))
        else:
            return cons(None, 0)

# Scan blocks for C1 (const-const same-trap `l.ult`) and C2 (different-fallback `x <u ln` + `x+d <u ln`).
# Tracks bypassed inner blocks in `skip-m` so a bypassed `B2` can never be chained as a new outer block.
# local
def xa_air_r1_bce_scan(blocks: list[Any], b: int, nb: int, blkidx, idom, pred_cnt, len_m, def_m, vt, taken, lim_m, ins_m, pre_m, skip_m, edits, extra, chg):
    if (b >= nb):
        return [edits, ins_m, pre_m, extra, chg]
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        n = al_len(insts)
        tm = xa_air_blk_term(blk)
        if ((n < 1) or
            (tm is None) or
            (not al_equal(str(xa_air_term_op(tm)), "br")) or
            (b in edits) or
            (b in skip_m)):
            return xa_air_r1_bce_scan(blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, len_m, def_m, vt, taken, lim_m, ins_m, pre_m, skip_m, edits, extra, chg)
        else:
            last = al_vec_ref(insts, al_wrap((n - 1)))
            ld = xa_air_inst_dsts(last)
            la = xa_air_inst_args(last)
            tas = xa_air_term_args(tm)
            ok_ult = (
                al_equal(str(xa_air_inst_op(last)), "l.ult") and
                (
                    pairp(ld) and
                    (
                        al_bool((tail(ld) is None)) and
                        (
                            al_bool(al_num_eq(xa_list_len(la), 2)) and
                            (
                                al_eq(xa_air_v_op_tag(nth(1, la)), sym("var")) and
                                (
                                    al_bool(al_num_eq(xa_list_len(tas), 3)) and
                                    (
                                        al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) and
                                        (
                                            al_equal(xa_air_v_op_arg1(nth(0, tas)), xa_air_v_dst_name(head(ld))) and
                                            (
                                                al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) and
                                                (
                                                    al_bool((xa_air_v_op_arg2(nth(1, tas)) is None)) and
                                                    al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref"))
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
            b2id = (blkidx.get(xa_air_v_op_arg1(nth(1, tas))) if al_truthy(ok_ult) else None)
            b2_ok = (
                al_bool((not (b2id is None))) and
                (
                    al_bool((not al_num_eq(b2id, b))) and
                    (
                        al_equal(pred_cnt.get(b2id), 1) and
                        (
                            al_bool((not (b2id in edits))) and
                            (al_bool((not (b2id in skip_m))) and al_bool((not (b2id in pre_m))))
                        )
                    )
                )
            )
            ln = (xa_air_v_op_arg1(nth(1, la)) if al_truthy(ok_ult) else None)
            c1nm = (xa_air_v_dst_name(head(ld)) if al_truthy(ok_ult) else None)
            if (al_truthy(b2_ok) and
                al_eq(xa_air_v_op_tag(nth(0, la)), sym("imm-i")) and
                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(0, la)))) and
                (xa_air_v_op_arg1(nth(0, la)) >= 0) and
                (xa_air_v_op_arg2(nth(2, tas)) is None) and
                al_truthy((
                    lambda mc:
                        (
                            (
                                xa_air_sbb_no_escape_p(
                                    blocks,
                                    0,
                                    nb,
                                    map_put(map_put({}, b, True), b2id, True),
                                    map_put(map_put({}, c1nm, True), nth(1, mc), True)
                                )
                                if (not al_truthy(xa_air_opt_shl3_any_watched_flat_p(
                                    xa_air_v_op_arg2(nth(2, mc)),
                                    map_put(map_put({}, c1nm, True), nth(1, mc), True)
                                )))
                                else None
                            )
                            if (not (mc is None))
                            else None
                        )
                )(xa_air_r1_match_c2(al_vec_ref(blocks, b2id), xa_air_v_op_arg1(nth(0, la)), ln, xa_air_v_op_arg1(nth(2, tas)))))):
                mc = xa_air_r1_match_c2(al_vec_ref(blocks, b2id), xa_air_v_op_arg1(nth(0, la)), ln, xa_air_v_op_arg1(nth(2, tas)))
                nlast = xa_air_mk_inst(
                    ld,
                    "l.ult",
                    [[sym("imm-i"), nth(0, mc)], nth(1, la)],
                    xa_air_inst_facts(last),
                    xa_air_inst_src(last),
                    xa_air_inst_attrs(last)
                )
                ninsts = xa_air_list_to_vec(reverse(cons(nlast, xa_air_opt_gvn_prefix(insts, 0, al_wrap((n - 1)), None))))
                ntm = xa_air_mk_term(
                    "br",
                    [nth(0, tas), nth(2, mc), nth(2, tas)],
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                )
                nblk = xa_air_mk_blk(b, xa_air_blk_name(blk), xa_air_blk_params(blk), ninsts, ntm, xa_air_blk_attrs(blk))
                return xa_air_r1_bce_scan(blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, len_m, def_m, vt, taken, lim_m, ins_m, pre_m, map_put(skip_m, b2id, True), map_put(edits, b, nblk), extra, True)
            elif (al_truthy(b2_ok) and
                al_eq(xa_air_v_op_tag(nth(0, la)), sym("var")) and
                (ln in len_m) and
                (not al_truthy(xa_air_opt_shl3_any_watched_flat_p(xa_air_v_op_arg2(nth(2, tas)), map_put({}, c1nm, True)))) and
                al_truthy((
                    lambda x:
                        (
                            lambda ak:
                                (
                                    lambda mb:
                                        (
                                            None
                                            if (mb is None)
                                            else (
                                                lambda b3id:
                                                    (
                                                        lambda v2nm:
                                                            (
                                                                lambda c2nm:
                                                                    (
                                                                        lambda f2r:
                                                                            (
                                                                                lambda f2_clean:
                                                                                    (
                                                                                        lambda v2_dead:
                                                                                            (
                                                                                                lambda b3_ok:
                                                                                                    (
                                                                                                        (
                                                                                                            xa_air_sbb_no_escape_p(
                                                                                                                blocks,
                                                                                                                0,
                                                                                                                nb,
                                                                                                                map_put(map_put({}, b, True), b2id, True),
                                                                                                                map_put(map_put({}, c1nm, True), c2nm, True)
                                                                                                            )
                                                                                                            if al_truthy((v2_dead if al_truthy(v2_dead) else b3_ok))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(f2_clean)
                                                                                                        else None
                                                                                                    )
                                                                                            )((
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                xa_air_sbb_no_escape_p(
                                                                                                                                    blocks,
                                                                                                                                    0,
                                                                                                                                    nb,
                                                                                                                                    map_put(xa_air_r1_ua_safe_blks(blocks, 0, nb, b3id, idom, {}), b2id, True),
                                                                                                                                    map_put({}, v2nm, True)
                                                                                                                                )
                                                                                                                                if (not al_truthy(xa_air_r1_blk_pinned_uses_p(blocks, b3id, v2nm)))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if (not (b3id in skip_m))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if (not (b3id in pre_m))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if (xa_air_blk_params(al_vec_ref(blocks, b3id)) is None)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_equal(pred_cnt.get(b3id), 1)
                                                                                                                else None
                                                                                                            )
                                                                                                            if (not al_num_eq(b3id, b2id))
                                                                                                            else None
                                                                                                        )
                                                                                                        if (not al_num_eq(b3id, b))
                                                                                                        else None
                                                                                                    )
                                                                                                    if (not (b3id is None))
                                                                                                    else None
                                                                                                ))
                                                                                    )(xa_air_sbb_no_escape_p(blocks, 0, nb, map_put({}, b2id, True), map_put({}, v2nm, True)))
                                                                            )(al_bool((not al_truthy(xa_air_opt_shl3_any_watched_flat_p(
                                                                                    xa_air_v_op_arg2(f2r),
                                                                                    map_put(map_put(map_put({}, v2nm, True), c2nm, True), c1nm, True)
                                                                                )))))
                                                                    )(nth(4, mb))
                                                            )(nth(2, mb))
                                                    )(nth(1, mb))
                                            )(blkidx.get(nth(3, mb)))
                                        )
                                )(xa_air_r1_match_bw2(al_vec_ref(blocks, b2id), x, ln, head(ak), tail(ak)))
                        )(xa_air_r1_addk_of(x, def_m))
                )(xa_air_v_op_arg1(nth(0, la))))):
                x = xa_air_v_op_arg1(nth(0, la))
                ak = xa_air_r1_addk_of(x, def_m)
                mb = xa_air_r1_match_bw2(al_vec_ref(blocks, b2id), x, ln, head(ak), tail(ak))
                k = nth(0, mb)
                v2nm = nth(1, mb)
                b3nm = nth(3, mb)
                b3id = blkidx.get(b3nm)
                f2ref = nth(4, mb)
                i0 = nth(5, mb)
                v2_dead = xa_air_sbb_no_escape_p(blocks, 0, nb, map_put({}, b2id, True), map_put({}, v2nm, True))
                lkey = (ln + ":" + number_to_string(k))
                hit = lim_m.get(lkey)
                lm_nm = (
                    hit
                    if (not (hit is None))
                    else xa_air_opt_loop_fresh_blk(("_r1l_" + ln + "_"), "", k, vt, taken)
                )
                ge_nm = (
                    None
                    if (not (hit is None))
                    else xa_air_opt_loop_fresh_blk(("_r1g_" + ln + "_"), "", k, vt, map_put(taken, lm_nm, True))
                )
                dm_nm = (
                    None
                    if (not (hit is None))
                    else xa_air_opt_loop_fresh_blk(
                        ("_r1d_" + ln + "_"),
                        "",
                        k,
                        vt,
                        map_put(map_put(taken, lm_nm, True), ge_nm, True)
                    )
                )
                tk0 = (
                    taken
                    if (not (hit is None))
                    else map_put(map_put(map_put(taken, lm_nm, True), ge_nm, True), dm_nm, True)
                )
                cf_nm = xa_air_opt_loop_fresh_blk(("_r1f_" + number_to_string(b) + "_"), "", k, vt, tk0)
                cs_nm = xa_air_opt_loop_fresh_blk(
                    ("_r1s_" + number_to_string(b) + "_"),
                    "",
                    k,
                    vt,
                    map_put(tk0, cf_nm, True)
                )
                bs_nm = xa_air_opt_loop_fresh_blk(
                    ("r1bw_sl_" + number_to_string(b) + "_"),
                    "",
                    k,
                    blkidx,
                    map_put(map_put(tk0, cf_nm, True), cs_nm, True)
                )
                tk1 = map_put(map_put(map_put(tk0, cf_nm, True), cs_nm, True), bs_nm, True)
                ex = (
                    None
                    if (not (hit is None))
                    else [
                        xa_air_mk_inst([[ge_nm, "b1"]], "l.uge", [[sym("var"), ln], [sym("imm-i"), k]], None, None, None),
                        xa_air_mk_inst([[dm_nm, "i64"]], "l.sub", [[sym("var"), ln], [sym("imm-i"), k]], None, None, None),
                        xa_air_mk_inst(
                            [[lm_nm, "i64"]],
                            "l.select",
                            [[sym("var"), ge_nm], [sym("var"), dm_nm], [sym("imm-i"), 0]],
                            None,
                            None,
                            None
                        )
                    ]
                )
                db = len_m.get(ln)
                ins_m1 = (ins_m if (ex is None) else map_put(ins_m, db, cons(cons(ln, ex), ins_m.get(db))))
                nlast = xa_air_mk_inst(
                    [[cf_nm, "b1"]],
                    "l.ult",
                    [[sym("var"), x], [sym("var"), lm_nm]],
                    xa_air_inst_facts(last),
                    xa_air_inst_src(last),
                    xa_air_inst_attrs(last)
                )
                ninsts = xa_air_list_to_vec(reverse(cons(nlast, xa_air_opt_gvn_prefix(insts, 0, al_wrap((n - 1)), None))))
                ntm = xa_air_mk_term(
                    "br",
                    [[sym("var"), cf_nm], [sym("blk-ref"), b3nm, None], [sym("blk-ref"), bs_nm, None]],
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                )
                nblk = xa_air_mk_blk(b, xa_air_blk_name(blk), xa_air_blk_params(blk), ninsts, ntm, xa_air_blk_attrs(blk))
                sins = xa_air_mk_inst([[cs_nm, "b1"]], "l.ult", [[sym("var"), x], [sym("var"), ln]], None, None, None)
                stm = xa_air_mk_term(
                    "br",
                    [[sym("var"), cs_nm], f2ref, nth(2, tas)],
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                )
                sblk = xa_air_mk_blk(-1, bs_nm, None, xa_air_list_to_vec([sins]), stm, ["cold"])
                pre_m1 = (pre_m if al_truthy(v2_dead) else map_put(pre_m, b3id, [i0]))
                return xa_air_r1_bce_scan(blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, len_m, def_m, vt, tk1, (map_put(lim_m, lkey, lm_nm) if (hit is None) else lim_m), ins_m1, pre_m1, map_put(skip_m, b2id, True), map_put(edits, b, nblk), cons(sblk, extra), True)
            else:
                return xa_air_r1_bce_scan(blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, len_m, def_m, vt, taken, lim_m, ins_m, pre_m, skip_m, edits, extra, chg)

# local
def xa_air_r1_bce_merge(blocks: list[Any], b: int, nb: int, edits, ins_m, pre_m, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b0 = (edits.get(b) if (b in edits) else al_vec_ref(blocks, b))
        ps = ins_m.get(b)
        pr = pre_m.get(b)
        i0 = (xa_air_blk_insts(b0) if (ps is None) else xa_air_bp_apply_ins(xa_air_blk_insts(b0), ps))
        i1 = (i0 if (pr is None) else xa_air_r1_prepend_vec(pr, i0, 0, al_len(i0), reverse(pr)))
        b1 = (
            b0
            if ((ps is None) and (pr is None))
            else xa_air_mk_blk(
                xa_air_blk_id(b0),
                xa_air_blk_name(b0),
                xa_air_blk_params(b0),
                i1,
                xa_air_blk_term(b0),
                xa_air_blk_attrs(b0)
            )
        )
        return xa_air_r1_bce_merge(blocks, al_wrap((b + 1)), nb, edits, ins_m, pre_m, cons(b1, acc))

# Public entry R1-C: Consecutive const-ult + different-fallback `(x <u len) && (x+d <u len)` BCE window merge.
def xa_air_opt_r1_bce_win_fn(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        if (nb < 3):
            return fn
        else:
            blkidx = xa_air_fn_blkidx(fn)
            vt = xa_air_fn_valtbl(fn)
            idom = nth(2, xa_air_opt_blks_pri(blocks, blkidx))
            len_m = xa_air_bp_objlen_def_blk(blocks, 0, nb, vt, {})
            sc = xa_air_r1_scan_blks(blocks, 0, nb, {}, {}, {}, {})
            pred_cnt = xa_air_opt_l_dp_pred_counts(blocks, 0, nb, blkidx, {})
            r = xa_air_r1_bce_scan(blocks, 0, nb, blkidx, idom, pred_cnt, len_m, nth(0, sc), vt, {}, {}, {}, {}, {}, {}, None, None)
            if (not al_truthy(nth(4, r))):
                return fn
            else:
                mblks = xa_air_r1_bce_merge(blocks, 0, nb, nth(0, r), nth(1, r), nth(2, r), None)
                ex = reverse(nth(3, r))
                fblks = (mblks if (ex is None) else xa_air_opt_l_append_blks(mblks, 0, nb, ex, None))
                return xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn, fblks))

# True when attribute list `attrs` binds `key` to value `val`.
def xa_air_v_attr_eq_p(attrs, key, val):
    r = xa_air_v_get_attr(attrs, key)
    return (pairp(r) and al_equal(tail(r), val))

# True when instruction vector `iv[i..n)` references SSA variable `v`.
# local
def xa_air_r1_vec_has_p(iv: list[Any], i: int, n: int, v):
    if (i >= n):
        return None
    elif al_truthy(xa_air_uiv2_ops_has_p(xa_air_inst_args(al_vec_ref(iv, i)), v)):
        return True
    else:
        return xa_air_r1_vec_has_p(iv, al_wrap((i + 1)), n, v)

# True when block `blk` has no successors and does not reference `v` in its instructions or terminator.
# local
def xa_air_r1_blk_dead_trap_p(blk, v):
    tm = xa_air_blk_term(blk)
    iv = xa_air_blk_insts(blk)
    return (
        al_bool((not (tm is None))) and
        (
            al_equal(str(xa_air_term_op(tm)), "trap") and
            (
                al_bool((not al_truthy(xa_air_uiv2_ops_has_p(xa_air_term_args(tm), v)))) and
                al_bool((not al_truthy(xa_air_r1_vec_has_p(iv, 0, al_len(iv), v))))
            )
        )
    )

# True when `v` is used inside `insts[i..n)` ONLY by instruction `and-ins` (`l.and v 7`).
# local
def xa_air_r1_only_and_use_p(insts: list[Any], i: int, n: int, v, and_ins):
    if (i >= n):
        return True
    else:
        ins = al_vec_ref(insts, i)
        if (al_eq(ins, and_ins) or (not al_truthy(xa_air_uiv2_ops_has_p(xa_air_inst_args(ins), v)))):
            return xa_air_r1_only_and_use_p(insts, al_wrap((i + 1)), n, v, and_ins)
        else:
            return None

# Seed `m8-m` from dominating tag-0 entry guards `(br (l.eq (l.and v 7) 0) T trap_blk)` in handler-free functions
# where `v` and `t1 = (l.and v 7)` are defined in `b`, `t1` has single use (`ucnt[t1] == 1`, consumed only by `ci`),
# and `v` is never used in `b` (except `l.and v 7`), in `b`'s terminator, or in the terminal trap block `trap_blk`.
def xa_air_r1_seed_m8_guards(blocks: list[Any], b: int, nb: int, blkidx, def_m, defb_m, ucnt, m8_m):
    if ((b >= nb) or (al_num_eq(b, 0) and al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb)))):
        return m8_m
    else:
        blk = al_vec_ref(blocks, b)
        tm = xa_air_blk_term(blk)
        tas = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        ok0 = (
            al_bool(al_num_eq(xa_list_len(tas), 3)) and
            (
                al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) and
                (
                    al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) and
                    al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref"))
                )
            )
        )
        ci = (def_m.get(xa_air_v_op_arg1(nth(0, tas))) if al_truthy(ok0) else None)
        cop = ("" if (ci is None) else str(xa_air_inst_op(ci)))
        cas = (None if (ci is None) else xa_air_inst_args(ci))
        is_eq = (
            (al_equal(cop, "l.eq") or al_equal(cop, "l.ne")) and
            (
                al_bool(al_num_eq(xa_list_len(cas), 2)) and
                (al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) and al_equal(nth(1, cas), [sym("imm-i"), 0]))
            )
        )
        ai = (def_m.get(xa_air_v_op_arg1(nth(0, cas))) if al_truthy(is_eq) else None)
        aas = (
            xa_air_inst_args(ai)
            if ((not (ai is None)) and al_equal(str(xa_air_inst_op(ai)), "l.and"))
            else None
        )
        v = (
            xa_air_v_op_arg1(nth(0, aas))
            if (al_num_eq(xa_list_len(aas), 2) and
                al_eq(xa_air_v_op_tag(nth(0, aas)), sym("var")) and
                al_equal(nth(1, aas), [sym("imm-i"), 7]))
            else None
        )
        t1 = (None if (v is None) else xa_air_v_dst_name(head(xa_air_inst_dsts(ai))))
        fref = (nth(2, tas) if al_equal(cop, "l.eq") else nth(1, tas))
        fid = (None if (v is None) else blkidx.get(xa_air_v_op_arg1(fref)))
        dp = (None if (v is None) else defb_m.get(v))
        tdp = (None if (t1 is None) else defb_m.get(t1))
        iv = xa_air_blk_insts(blk)
        cand = (
            (
                (
                    (
                        (
                            (
                                (
                                    xa_air_r1_only_and_use_p(iv, 0, al_len(iv), v, ai)
                                    if (not al_truthy(xa_air_uiv2_ops_has_p(tas, v)))
                                    else None
                                )
                                if al_truthy(xa_air_r1_blk_dead_trap_p(al_vec_ref(blocks, fid), v))
                                else None
                            )
                            if al_num_eq(head(tdp), b)
                            else None
                        )
                        if pairp(tdp)
                        else None
                    )
                    if al_num_eq(head(dp), b)
                    else None
                )
                if pairp(dp)
                else None
            )
            if (not (fid is None))
            else None
        )
        ucnt1 = (
            head(xa_air_r1_ucnt_blks(blocks, 0, nb, {}, {}))
            if (al_truthy(cand) and (ucnt is None))
            else ucnt
        )
        m1 = (map_put(m8_m, v, True) if (al_truthy(cand) and al_equal(ucnt1.get(t1), 1)) else m8_m)
        return xa_air_r1_seed_m8_guards(blocks, al_wrap((b + 1)), nb, blkidx, def_m, defb_m, ucnt1, m1)

# Record a signed `<` fact (`vx < bound`) at single-pred branch target `tb` into `lt-m` when `bound` is a valid upper bound.
def xa_air_r1_lt_rec(op, a0, a1, cattrs, tb: int, vt, m8_m, sw_m, lt_m):
    swp = (al_equal(op, "l.gt") or al_equal(op, "l.le"))
    lo = (a1 if al_truthy(swp) else a0)
    hi = (a0 if al_truthy(swp) else a1)
    hi_fix = xa_air_v_attr_eq_p(cattrs, ("k0" if al_truthy(swp) else "k1"), "fix")
    if (not al_eq(xa_air_v_op_tag(lo), sym("var"))):
        return lt_m
    else:
        vx = xa_air_v_op_arg1(lo)
        if (not al_equal(str(xa_air_v_val_type(vx, vt)), "i64")):
            return lt_m
        elif al_eq(xa_air_v_op_tag(hi), sym("var")):
            vy = xa_air_v_op_arg1(hi)
            if (al_equal(str(xa_air_v_val_type(vy, vt)), "i64") and
                (al_truthy(hi_fix) or (vy in m8_m) or (xa_air_r1_op_sw([sym("var"), vy], sw_m) <= 61))):
                return map_put(lt_m, vx, cons(cons(tb, vy), lt_m.get(vx)))
            else:
                return lt_m
        elif al_eq(xa_air_v_op_tag(hi), sym("imm-i")):
            kv = xa_air_v_op_arg1(hi)
            if (numberp(kv) and (not f64p(kv)) and (kv <= 9223372036854775800)):
                return map_put(lt_m, vx, cons(cons(tb, cons(sym("imm"), kv)), lt_m.get(vx)))
            else:
                return lt_m
        else:
            return lt_m

# True when constant upper bound `kv` on `x < kv` (raw) or `8*x < kv` (tagged) proves `x + k <= 2^60 - 1`.
def xa_air_r1_lt_imm_ok_p(kv, k: int, raw_p):
    lim = al_wrap((1152921504606846975 - al_wrap((k - 1))))
    if al_truthy(raw_p):
        return al_bool((kv <= lim))
    else:
        return (al_bool(al_num_eq((kv % 8), 0)) and al_bool((kv <= (lim * 8))))

# Derive `(lt-m . ge0-m)` refinements along single-pred edge `from -> tgt` of `br c T F` for shift factoring,
# including tagged `(l.lt (l.shl x 3) b)` comparisons where `b` has `(attr k1 "fix")` and constant fixnum bounds.
def xa_air_opt_sf_edge_lt_ex(ci, pol, lt_m, ge0_m, f61, shl0, len_m, ak_m):
    if (not pairp(ci)):
        return cons(lt_m, ge0_m)
    else:
        op0 = nth(0, ci)
        op = (op0 if al_truthy(pol) else xa_air_opt_l_dp_neg_cmp(op0))
        a = nth(1, ci)
        b = nth(2, ci)
        cattrs = (nth(3, ci) if pairp(tail(tail(tail(ci)))) else None)
        av = (xa_air_v_op_arg1(a) if al_eq(xa_air_v_op_tag(a), sym("var")) else None)
        bv = (xa_air_v_op_arg1(b) if al_eq(xa_air_v_op_tag(b), sym("var")) else None)
        if (al_equal(op, "l.lt") and
            (not (av is None)) and
            (not (bv is None)) and
            (av in f61) and
            (bv in f61)):
            lt1 = (lt_m if ((av in lt_m) and (lt_m.get(av) >= 1)) else map_put(lt_m, av, 1))
            g1 = (map_put(ge0_m, bv, True) if (av in ge0_m) else ge0_m)
            return cons(lt1, g1)
        elif (al_equal(op, "l.gt") and
            (not (av is None)) and
            (not (bv is None)) and
            (av in f61) and
            (bv in f61)):
            lt1 = (lt_m if ((bv in lt_m) and (lt_m.get(bv) >= 1)) else map_put(lt_m, bv, 1))
            g1 = (map_put(ge0_m, av, True) if (bv in ge0_m) else ge0_m)
            return cons(lt1, g1)
        elif (al_equal(op, "l.lt") and
            (not (av is None)) and
            (av in f61) and
            al_eq(xa_air_v_op_tag(b), sym("imm-i")) and
            (xa_air_v_op_arg1(b) <= 1152921504606846975)):
            rem = (1152921504606846976 - xa_air_v_op_arg1(b))
            hr = (64 if (rem > 64) else (1 if (rem < 1) else rem))
            lt1 = (lt_m if ((av in lt_m) and (lt_m.get(av) >= hr)) else map_put(lt_m, av, hr))
            return cons(lt1, ge0_m)
        elif (al_equal(op, "l.gt") and
            (not (bv is None)) and
            (bv in f61) and
            al_eq(xa_air_v_op_tag(a), sym("imm-i")) and
            (xa_air_v_op_arg1(a) <= 1152921504606846975)):
            rem = (1152921504606846976 - xa_air_v_op_arg1(a))
            hr = (64 if (rem > 64) else (1 if (rem < 1) else rem))
            lt1 = (lt_m if ((bv in lt_m) and (lt_m.get(bv) >= hr)) else map_put(lt_m, bv, hr))
            return cons(lt1, ge0_m)
        elif (al_equal(op, "l.lt") and
            (not (av is None)) and
            (av in shl0) and
            al_truthy(xa_air_v_attr_eq_p(cattrs, "k1", "fix"))):
            s0 = shl0.get(av)
            if (al_num_eq(tail(s0), 3) and
                al_eq(xa_air_v_op_tag(head(s0)), sym("var")) and
                (xa_air_v_op_arg1(head(s0)) in f61)):
                xv = xa_air_v_op_arg1(head(s0))
                lt1 = (lt_m if ((xv in lt_m) and (lt_m.get(xv) >= 1)) else map_put(lt_m, xv, 1))
                return cons(lt1, ge0_m)
            else:
                return cons(lt_m, ge0_m)
        elif (al_equal(op, "l.gt") and
            (not (bv is None)) and
            (bv in shl0) and
            al_truthy(xa_air_v_attr_eq_p(cattrs, "k0", "fix"))):
            s1 = shl0.get(bv)
            if (al_num_eq(tail(s1), 3) and
                al_eq(xa_air_v_op_tag(head(s1)), sym("var")) and
                (xa_air_v_op_arg1(head(s1)) in f61)):
                xv = xa_air_v_op_arg1(head(s1))
                lt1 = (lt_m if ((xv in lt_m) and (lt_m.get(xv) >= 1)) else map_put(lt_m, xv, 1))
                return cons(lt1, ge0_m)
            else:
                return cons(lt_m, ge0_m)
        elif (al_equal(op, "l.ult") and (not (av is None)) and (not (bv is None)) and (bv in len_m)):
            lt1 = (lt_m if ((av in lt_m) and (lt_m.get(av) >= 1)) else map_put(lt_m, av, 1))
            g1 = map_put(ge0_m, av, True)
            ak = ak_m.get(av)
            if (pairp(ak) and (head(ak) in f61)):
                mx = al_wrap((tail(ak) + 1))
                return cons((lt1 if ((head(ak) in lt1) and (lt1.get(head(ak)) >= mx)) else map_put(lt1, head(ak), mx)), g1)
            else:
                return cons(lt1, g1)
        else:
            return cons(lt_m, ge0_m)

# True when every `(key . blk-ref)` pair in `arms` branches to the exact same `tref` (distinct from `dref`).
# local
def xa_air_opt_af_same_tgt_p(arms, tref):
    if (arms is None):
        return True
    elif al_equal(tail(head(arms)), tref):
        return xa_air_opt_af_same_tgt_p(tail(arms), tref)
    else:
        return None

# Return the last key of non-empty ascending sorted `arms`.
# local
def xa_air_opt_af_last_key(arms):
    if (tail(arms) is None):
        return head(head(arms))
    else:
        return xa_air_opt_af_last_key(tail(arms))

# True when every key in `arms` is an exact multiple of 8 (tagged fixnum constants).
# local
def xa_air_opt_af_all_m8_p(arms):
    if (arms is None):
        return True
    elif al_num_eq((head(head(arms)) % 8), 0):
        return xa_air_opt_af_all_m8_p(tail(arms))
    else:
        return None

# True when `i64` `scrut` is proven tag-0 (multiple of 8) from its defining instruction in `fdef` and `vt`.
# local
def xa_air_opt_af_scrut_m8_p(scrut, fdef, vt):
    ins = fdef.get(scrut)
    if (ins is None):
        return None
    else:
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        if (al_equal(op, "l.val.bits") and
            al_num_eq(xa_list_len(as_), 1) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var"))):
            return xa_air_opt_tags_has_p(xa_air_v_val_facts(xa_air_v_op_arg1(nth(0, as_)), vt), "fix")
        elif (al_equal(op, "l.shl") and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i"))):
            k = xa_air_v_op_arg1(nth(1, as_))
            return (numberp(k) and (al_bool((k >= 3)) and al_bool((k <= 60))))
        else:
            return None

# Compute exact `2^e` (`0 <= e <= 63`) via arbitrary-precision doubling (Stage-0 safe, never wraps at 61 bits).
# local
def xa_air_opt_af_pow2(e: int, acc):
    if (e <= 0):
        return acc
    else:
        return xa_air_opt_af_pow2(al_wrap((e - 1)), (acc * 2))

# Build exact unsigned 64-bit membership bitmask over sorted unique keys `arms` shifted by `(k/scale) - lo`.
# local
def xa_air_opt_af_build_mask(arms, lo, scale, acc):
    if (arms is None):
        if (acc >= 9223372036854775808):
            return (acc - 18446744073709551616)
        else:
            return acc
    else:
        k0 = head(head(arms))
        k = (al_div(k0, 8) if al_num_eq(scale, 8) else k0)
        bit = (k - lo)
        return xa_air_opt_af_build_mask(tail(arms), lo, scale, (acc + xa_air_opt_af_pow2(bit, 1)))

# True when loop bound `lim` is proven tag-0 (multiple of 8) either from its def or from `(attr k0/k1 "fix")` on `gbid`'s guard.
def xa_air_opt_tag0_lim_p(lim, gbid: int, fx):
    if al_truthy(xa_air_opt_tag0_i64_p(lim, fx)):
        return True
    elif (not al_truthy(xa_air_opt_licm_var_p(lim))):
        return None
    else:
        blk = al_vec_ref(fx[0], gbid)
        tm = xa_air_blk_term(blk)
        tas = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        cn = (
            xa_air_v_op_arg1(nth(0, tas))
            if (pairp(tas) and al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")))
            else None
        )
        if (cn is None):
            return None
        else:
            ci = xa_air_opt_loop_def(cn, fx)
            if (ci is None):
                return None
            else:
                as_ = xa_air_inst_args(ci)
                at = xa_air_inst_attrs(ci)
                return (
                    al_or(
                        (xa_air_v_attr_eq_p(at, "k0", "fix") if al_equal(nth(0, as_), lim) else None),
                        lambda: (xa_air_v_attr_eq_p(at, "k1", "fix") if al_equal(nth(1, as_), lim) else None)
                    )
                    if al_num_eq(xa_list_len(as_), 2)
                    else None
                )

# Check whether sorted `arms` (`len >= 3`) folds into a 1-branch 64-bit bitmask test:
# returns `(list lo span mask scale tref need-tag)` or nil.
def xa_air_opt_l_af_bmask_info(arms, dref, scrut, fdef, vt):
    if ((xa_list_len(arms) < 3) or (arms is None)):
        return None
    else:
        tref = tail(head(arms))
        if (al_equal(tref, dref) or (not al_truthy(xa_air_opt_af_same_tgt_p(tail(arms), tref)))):
            return None
        else:
            kmin = head(head(arms))
            kmax = xa_air_opt_af_last_key(arms)
            raw_ok = al_bool(((kmax - kmin) < 64))
            m8_ok = (
                (al_bool((al_div((kmax - kmin), 8) < 64)) if al_truthy(xa_air_opt_af_all_m8_p(arms)) else None)
                if (not al_truthy(raw_ok))
                else None
            )
            if ((not al_truthy(raw_ok)) and (not al_truthy(m8_ok))):
                return None
            else:
                scale = (1 if al_truthy(raw_ok) else 8)
                need_tag = (
                    al_bool((not al_truthy(xa_air_opt_af_scrut_m8_p(scrut, fdef, vt))))
                    if al_truthy(m8_ok)
                    else None
                )
                umin = (kmin if al_truthy(raw_ok) else al_div(kmin, 8))
                umax = (kmax if al_truthy(raw_ok) else al_div(kmax, 8))
                lo = (0 if ((umin >= 0) and (umax <= 62)) else umin)
                span = (umax - lo)
                mask = xa_air_opt_af_build_mask(arms, lo, scale, 0)
                return [lo, span, mask, scale, tref, need_tag]

# Emit 64-bit bitmask membership test `(d <=u span) && (((mask >> d) & 1) != 0)` with exact `(scrut & 7) == 0` guard
# folded into `d = (u - lo) | ((scrut & 7) << 6)` when `need-tag` is set: 1-block `l.select` on AArch64/Wasm (`lsr+cmp+csel+tbnz`)
# and 2-block range-guarded bitmask on x86-64 (skips `shr %cl` on out-of-range bytes and avoids `mov $0` + `cmova`).
def xa_air_opt_l_af_bmask_emit(scrut, bm, dref, src, vt, bi, nbid, two_blk_p):
    lo = nth(0, bm)
    span = nth(1, bm)
    mask = nth(2, bm)
    scale = nth(3, bm)
    tref = nth(4, bm)
    need_tag = nth(5, bm)
    fu = (xa_air_opt_l_af_fresh("_afm_", 0, vt, {}) if al_num_eq(scale, 8) else [scrut, 0, {}])
    uv = nth(0, fu)
    vk1 = nth(1, fu)
    vu1 = nth(2, fu)
    iu = (
        [xa_air_mk_inst([[uv, "i64"]], "l.sar", [[sym("var"), scrut], [sym("imm-i"), 3]], None, src, None)]
        if al_num_eq(scale, 8)
        else None
    )
    fd = ([uv, vk1, vu1] if al_num_eq(lo, 0) else xa_air_opt_l_af_fresh("_afm_", vk1, vt, vu1))
    dv0 = nth(0, fd)
    vk2 = nth(1, fd)
    vu2 = nth(2, fd)
    id = (
        None
        if al_num_eq(lo, 0)
        else [xa_air_mk_inst([[dv0, "i64"]], "l.sub", [[sym("var"), uv], [sym("imm-i"), lo]], None, src, None)]
    )
    ft1 = (xa_air_opt_l_af_fresh("_afm_", vk2, vt, vu2) if al_truthy(need_tag) else [None, vk2, vu2])
    ft2 = (
        xa_air_opt_l_af_fresh("_afm_", nth(1, ft1), vt, nth(2, ft1))
        if al_truthy(need_tag)
        else [None, nth(1, ft1), nth(2, ft1)]
    )
    ft3 = (
        xa_air_opt_l_af_fresh("_afm_", nth(1, ft2), vt, nth(2, ft2))
        if al_truthy(need_tag)
        else [dv0, nth(1, ft2), nth(2, ft2)]
    )
    dv = nth(0, ft3)
    itg = (
        [
            xa_air_mk_inst(
                [[nth(0, ft1), "i64"]],
                "l.and",
                [[sym("var"), scrut], [sym("imm-i"), 7]],
                None,
                src,
                None
            ),
            xa_air_mk_inst(
                [[nth(0, ft2), "i64"]],
                "l.shl",
                [[sym("var"), nth(0, ft1)], [sym("imm-i"), 6]],
                None,
                src,
                None
            ),
            xa_air_mk_inst(
                [[dv, "i64"]],
                "l.or",
                [[sym("var"), dv0], [sym("var"), nth(0, ft2)]],
                None,
                src,
                None
            )
        ]
        if al_truthy(need_tag)
        else None
    )
    pref = xa_append_fast(iu, xa_append_fast(id, itg))
    fs = xa_air_opt_l_af_fresh("_afm_", nth(1, ft3), vt, nth(2, ft3))
    sv = nth(0, fs)
    fr = xa_air_opt_l_af_fresh("_afm_", nth(1, fs), vt, nth(2, fs))
    rv = nth(0, fr)
    fb = xa_air_opt_l_af_fresh("_afm_", nth(1, fr), vt, nth(2, fr))
    bv = nth(0, fb)
    fc = xa_air_opt_l_af_fresh("_afm_", nth(1, fb), vt, nth(2, fb))
    cv = nth(0, fc)
    if al_truthy(two_blk_p):
        mb = xa_air_opt_l_af_fresh_blk(0, bi, {})
        mnm = nth(0, mb)
        is_rg = xa_air_mk_inst([[rv, "b1"]], "l.ule", [[sym("var"), dv], [sym("imm-i"), span]], None, src, None)
        rtm = xa_air_mk_term("br", [[sym("var"), rv], [sym("blk-ref"), mnm, None], dref], src, None)
        is_sh = xa_air_mk_inst([[sv, "i64"]], "l.shr", [[sym("imm-i"), mask], [sym("var"), dv]], None, src, None)
        is_bt = xa_air_mk_inst([[bv, "i64"]], "l.and", [[sym("var"), sv], [sym("imm-i"), 1]], None, src, None)
        is_ht = xa_air_mk_inst([[cv, "b1"]], "l.ne", [[sym("var"), bv], [sym("imm-i"), 0]], None, src, None)
        mtm = xa_air_mk_term("br", [[sym("var"), cv], tref, dref], src, None)
        mblk = xa_air_mk_blk(nbid, mnm, None, xa_air_list_to_vec([is_sh, is_bt, is_ht]), mtm, None)
        return [xa_append_fast(pref, [is_rg]), rtm, [mblk]]
    else:
        fl = xa_air_opt_l_af_fresh("_afm_", nth(1, fc), vt, nth(2, fc))
        lv = nth(0, fl)
        is_sh = xa_air_mk_inst([[sv, "i64"]], "l.shr", [[sym("imm-i"), mask], [sym("var"), dv]], None, src, None)
        is_rg = xa_air_mk_inst([[rv, "b1"]], "l.ule", [[sym("var"), dv], [sym("imm-i"), span]], None, src, None)
        is_sl = xa_air_mk_inst(
            [[lv, "i64"]],
            "l.select",
            [[sym("var"), rv], [sym("var"), sv], [sym("imm-i"), 0]],
            None,
            src,
            None
        )
        is_bt = xa_air_mk_inst([[bv, "i64"]], "l.and", [[sym("var"), lv], [sym("imm-i"), 1]], None, src, None)
        is_ht = xa_air_mk_inst([[cv, "b1"]], "l.ne", [[sym("var"), bv], [sym("imm-i"), 0]], None, src, None)
        tm = xa_air_mk_term("br", [[sym("var"), cv], tref, dref], src, None)
        return [xa_append_fast(pref, [is_sh, is_rg, is_sl, is_bt, is_ht]), tm, None]

# Rewrite header-only `hsub` substitutions on `hiv` (never touching blocks not dominated by `pre-b`).
def xa_air_uiv2_sub_hiv(iv: list[Any], i: int, n: int, hsub, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(iv, i)
        nargs = xa_air_opt_subst_ops(xa_air_inst_args(ins), hsub, None)
        return xa_air_uiv2_sub_hiv(iv, al_wrap((i + 1)), n, hsub, cons(
            xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                xa_air_inst_op(ins),
                nargs,
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            ),
            acc
        ))

# Scan header `iv[i..n)` for compares against loop-invariant `i64` operands proven tag-0 via `(attr k0/k1 "fix")`
# (defined outside `hbid` and dominating `pre-b`), hoisting `(l.sar ov 3); (l.shl _ 3)` into `pre-b` for cmp untagging.
def xa_air_uiv2_hoist_inv_cmp(iv: list[Any], i: int, n: int, pre_b: int, hbid: int, valtbl, idom, shl_by_p, tid: int, adds, hsub, seen):
    if (i >= n):
        return [adds, hsub, tid]
    else:
        ins = al_vec_ref(iv, i)
        op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        at = xa_air_inst_attrs(ins)
        cmp_p = (
            al_bool(al_num_eq(xa_list_len(as_), 2)) and
            (
                al_equal(op, "l.ge") or
                (
                    al_equal(op, "l.lt") or
                    (
                        al_equal(op, "l.gt") or
                        (al_equal(op, "l.le") or (al_equal(op, "l.eq") or al_equal(op, "l.ne")))
                    )
                )
            )
        )
        if (not al_truthy(cmp_p)):
            return xa_air_uiv2_hoist_inv_cmp(iv, al_wrap((i + 1)), n, pre_b, hbid, valtbl, idom, shl_by_p, tid, adds, hsub, seen)
        else:
            a0 = nth(0, as_)
            a1 = nth(1, as_)
            ov = (xa_air_v_op_arg1(a1) if (al_eq(xa_air_v_op_tag(a1), sym("var")) and
                al_truthy(xa_air_v_attr_eq_p(at, "k1", "fix")) and
                (not (xa_air_v_op_arg1(a1) in shl_by_p))) else (xa_air_v_op_arg1(a0) if (al_eq(xa_air_v_op_tag(a0), sym("var")) and
                al_truthy(xa_air_v_attr_eq_p(at, "k0", "fix")) and
                (not (xa_air_v_op_arg1(a0) in shl_by_p))) else None))
            if ((ov is None) or (ov in seen)):
                return xa_air_uiv2_hoist_inv_cmp(iv, al_wrap((i + 1)), n, pre_b, hbid, valtbl, idom, shl_by_p, tid, adds, hsub, seen)
            else:
                oe = xa_air_v_val_entry(ov, valtbl)
                odef = (nth(3, oe) if pairp(oe) else None)
                inv = (
                    (
                        (xa_air_v_dom_p(odef, pre_b, idom) if (not al_num_eq(odef, hbid)) else None)
                        if numberp(odef)
                        else None
                    )
                    if al_equal(str(xa_air_v_val_type(ov, valtbl)), "i64")
                    else None
                )
                if (not al_truthy(inv)):
                    return xa_air_uiv2_hoist_inv_cmp(iv, al_wrap((i + 1)), n, pre_b, hbid, valtbl, idom, shl_by_p, tid, adds, hsub, seen)
                else:
                    f2 = xa_air_opt_fresh_var("uiv2iu_", tid, valtbl)
                    un = head(f2)
                    f3 = xa_air_opt_fresh_var("uiv2is_", tail(f2), valtbl)
                    sn = head(f3)
                    i2 = xa_air_mk_inst([[un, "i64"]], "l.sar", [[sym("var"), ov], [sym("imm-i"), 3]], None, None, None)
                    i3 = xa_air_mk_inst([[sn, "i64"]], "l.shl", [[sym("var"), un], [sym("imm-i"), 3]], None, None, None)
                    return xa_air_uiv2_hoist_inv_cmp(iv, al_wrap((i + 1)), n, pre_b, hbid, valtbl, idom, shl_by_p, tail(f3), cons(i3, cons(i2, adds)), map_put(hsub, ov, [sym("var"), sn]), map_put(seen, ov, sn))

# Collect all `var` operands in `iv[i..n)` proven tag-0 via `(attr k0 "fix")` or `(attr k1 "fix")` in one O(H) pass.
def xa_air_uiv2_collect_fix_ops(iv: list[Any], i: int, n: int, m):
    if (i >= n):
        return m
    else:
        ins = al_vec_ref(iv, i)
        as_ = xa_air_inst_args(ins)
        at = xa_air_inst_attrs(ins)
        if (not al_num_eq(xa_list_len(as_), 2)):
            return xa_air_uiv2_collect_fix_ops(iv, al_wrap((i + 1)), n, m)
        else:
            a0 = nth(0, as_)
            a1 = nth(1, as_)
            m1 = (
                map_put(m, xa_air_v_op_arg1(a0), True)
                if (al_eq(xa_air_v_op_tag(a0), sym("var")) and al_truthy(xa_air_v_attr_eq_p(at, "k0", "fix")))
                else m
            )
            m2 = (
                map_put(m1, xa_air_v_op_arg1(a1), True)
                if (al_eq(xa_air_v_op_tag(a1), sym("var")) and al_truthy(xa_air_v_attr_eq_p(at, "k1", "fix")))
                else m1
            )
            return xa_air_uiv2_collect_fix_ops(iv, al_wrap((i + 1)), n, m2)

# Count occurrences of each bound variable name in parallel `let` binding list `bnds` in O(N).
# !unique: m: !map, -> !map
def xa_o2_let_bnd_counts(bnds, m: dict[Any, Any]) -> dict[Any, Any]:
    if (bnds is None):
        return m
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (pairp(tail(b0)) is None) or (symbolp(xa_mac_bnd_var(b0)) is None)):
            return xa_o2_let_bnd_counts(tail(bnds), m)
        else:
            bnm = str(xa_mac_bnd_var(b0))
            c = m.get(bnm)
            return xa_o2_let_bnd_counts(tail(bnds), map_put(m, bnm, (1 if (c is None) else al_wrap((c + 1)))))

# True when `nm` occurs more than once in `bcnt`, or occurs at all when `nm != self`.
# local
def xa_o2_let_other_in_bcnt_p(bcnt, self, nm):
    c = bcnt.get(nm)
    return ((al_bool((c > 1)) if al_equal(nm, self) else True) if (not (c is None)) else None)

# True when no watched variable in `ws` (other than `self`) is bound by the enclosing parallel `let` (`bcnt`).
# local
def xa_o2_let_watched_clean_p(ws, self, bcnt):
    if (ws is None):
        return True
    elif al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, self, head(ws))):
        return None
    else:
        return xa_o2_let_watched_clean_p(tail(ws), self, bcnt)

# Build forward list of booleans `spure[k]` (true when every binding RHS strictly after `k` is trap-free pure).
# local
def xa_o2_let_suffix_pure(rbnds, cur_pure, shad, acc):
    if (rbnds is None):
        return acc
    else:
        rhs = nth(1, head(rbnds))
        p1 = (xa_o2_trapfree_pure_p(rhs, shad) if al_truthy(cur_pure) else None)
        return xa_o2_let_suffix_pure(tail(rbnds), p1, shad, cons(cur_pure, acc))

# Single-pass O(N) collector building `(avail . cpenv)` for parallel `let` top-down body copy-prop and CSE.
# local
def xa_o2_let_td_scan(bnds, sffi, cex, bcnt, avail, cpenv, mset, globs, shad, otenv, ctxinfo):
    if (bnds is None):
        return cons(avail, cpenv)
    else:
        b = head(bnds)
        bnm = str(xa_mac_bnd_var(b))
        rhs = nth(1, b)
        keep = (True if pairp(head(b)) else xa_o2_let_other_in_bcnt_p(bcnt, bnm, bnm))
        rnm = (None if al_truthy(keep) else xa_o2_copy_prop_sym_name(rhs))
        cp_ok = (
            (
                (
                    (
                        (al_bool((rnm is None)) or al_bool((not al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, bnm, rnm)))))
                        if al_truthy(xa_o2_copy_prop_rhs_p(rhs, bnm, mset, globs, xa_sb_has_p("t", shad), shad))
                        else None
                    )
                    if (xa_sb_has_p(bnm, mset) is None)
                    else None
                )
                if (xa_o2_uniq_sym_p(rhs, ctxinfo) is None)
                else None
            )
            if (keep is None)
            else None
        )
        cpenv1 = (map_put(cpenv, bnm, [rhs, 0, rnm, 0]) if al_truthy(cp_ok) else cpenv)
        ck = (
            None
            if (al_truthy(keep) or al_truthy(cp_ok) or al_num_eq(al_len(cex), 0))
            else xa_o2_cse_flat_key(rhs)
        )
        watched = (
            None
            if ((ck is None) or
                (not (ck in cex)) or
                (ck in avail) or
                al_equal(bnm, "nil") or
                al_equal(bnm, "t") or
                (not (xa_sb_has_p(bnm, mset) is None)) or
                (not (xa_sb_get(string_downcase(bnm), globs) is None)))
            else (
                lambda opname:
                    (
                        lambda args:
                            (
                                lambda argc:
                                    (
                                        None
                                        if (al_equal(opname, bnm) or
                                            (xa_o2_cse_op_ok_p(opname, args, argc, shad, otenv, mset, ctxinfo) is None) or
                                            ((not (ctxinfo is None)) and
                                                (not (xa_sb_get_val(opname, nth(1, ctxinfo)) is None)) and
                                                ((sffi is None) or al_truthy(head(sffi)))))
                                        else (
                                            lambda ai:
                                                (
                                                    tail(ai)
                                                    if ((not (ai is None)) and al_truthy(xa_o2_let_watched_clean_p(tail(ai), bnm, bcnt)))
                                                    else None
                                                )
                                        )(xa_o2_cse_args_info(args, bnm, otenv, shad, mset, globs, [bnm, opname]))
                                    )
                            )(xa_list_len(args))
                    )(tail(rhs))
            )(str(head(rhs)))
        )
        return xa_o2_let_td_scan(tail(bnds), (None if (sffi is None) else tail(sffi)), cex, bcnt, (
            avail
            if (watched is None)
            else map_put(avail, ck, [bnm, rhs, xa_o2_cse_td_snap(watched, {}, None)])
        ), cpenv1, mset, globs, shad, otenv, ctxinfo)

# Explicit-stack symbol collector building an O(1)-lookup `!map` of all existing symbols in scope for batch SRA.
# local
def xa_o2_sra_used_map_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            return xa_o2_sra_used_map_loop(rem, map_put(acc, str(x), True))
        elif pairp(x):
            return xa_o2_sra_used_map_loop(cons(head(x), cons(tail(x), rem)), acc)
        else:
            return xa_o2_sra_used_map_loop(rem, acc)

# Allocates a fresh `__sra_<ctr>` temporary symbol disjoint from `used` (`!map`), `eshad`, `funs`, and `globs`.
# local
def xa_o2_sra_fresh_sym_m(ctr: int, used, eshad, funs, globs):
    nm = ("__sra_" + str(ctr))
    if ((nm in used) or
        (not (xa_sb_has_p(nm, eshad) is None)) or
        (not (xa_sb_get(nm, funs) is None)) or
        (not (xa_sb_get(nm, globs) is None)) or
        (not (xa_sb_get(string_downcase(nm), globs) is None))):
        return xa_o2_sra_fresh_sym_m(al_wrap((ctr + 1)), used, eshad, funs, globs)
    else:
        return cons(string_to_symbol(nm), cons(al_wrap((ctr + 1)), map_put(used, nm, True)))

# Allocates one `__sra_<n>` binding per element in `elems`, threading `(ctr, used)` monotonically in O(1) amortized.
# local
def xa_o2_sra_mk_syms_m(elems, ctr: int, used, eshad, funs, globs, syms_acc, rev_bnds):
    if (elems is None):
        return [reverse(syms_acc), rev_bnds, ctr, used]
    else:
        fr = xa_o2_sra_fresh_sym_m(ctr, used, eshad, funs, globs)
        s = head(fr)
        nctr = head(tail(fr))
        nused = tail(tail(fr))
        return xa_o2_sra_mk_syms_m(tail(elems), nctr, nused, eshad, funs, globs, cons(s, syms_acc), cons([s, head(elems)], rev_bnds))

# Single-pass O(|body|) non-escape validator for all parallel-`let` SRA candidates in `cands` (`vname -> spec`).
# local
def xa_o2_sra_batch_check(stk, cands):
    if ((stk is None) or al_num_eq(al_len(cands), 0)):
        return cands
    else:
        it = head(stk)
        rem = tail(stk)
        expr = nth(0, it)
        imm = nth(1, it)
        op = nth(2, it)
        in_lam = nth(3, it)
        if symbolp(expr):
            nm = str(expr)
            return xa_o2_sra_batch_check(rem, (map_del(cands, nm) if ((nm in cands) and (xa_sb_has_p(nm, imm) is None)) else cands))
        elif (pairp(expr) is None):
            return xa_o2_sra_batch_check(rem, cands)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_sra_batch_check(xa_o2_tf_push_xs(expr, imm, op, in_lam, rem), cands)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_sra_batch_check(rem, cands)
                elif ((hn in cands) and (xa_sb_has_p(hn, imm) is None)):
                    return xa_o2_sra_batch_check(xa_o2_tf_push_xs(args, imm, op, in_lam, rem), map_del(cands, hn))
                elif al_equal(hn, "lambda"):
                    if ((pairp(args) is None) or (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return {}
                    else:
                        nimm = xa_sym_set_add_list(head(args), imm)
                        nop = xa_sym_set_add_list(head(args), op)
                        return xa_o2_sra_batch_check(xa_o2_tf_push_xs(tail(args), nimm, nop, True, rem), cands)
                elif al_equal(hn, "let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (xa_o2_sc_let_bnds_ok_p(head(args)) is None)):
                        return {}
                    else:
                        bnds = head(args)
                        bnames = xa_cap_let_names(bnds, None)
                        nimm = xa_sym_set_add_list(bnames, imm)
                        nop = xa_sym_set_add_list(bnames, op)
                        s1 = xa_o2_tf_push_xs(tail(args), nimm, nop, in_lam, rem)
                        return xa_o2_sra_batch_check(xa_o2_tf_push_xs(xa_o2_collect_rhss(bnds, None), imm, op, in_lam, s1), cands)
                elif al_equal(hn, "let*"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return {}
                    else:
                        lr = xa_o2_sra_letstar_chk(head(args), tail(args), imm, op, in_lam, rem)
                        if (lr is None):
                            return {}
                        else:
                            return xa_o2_sra_batch_check(tail(lr), cands)
                elif al_equal(hn, "mv-let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (pairp(tail(tail(args))) is None) or
                        (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return {}
                    else:
                        nimm = xa_sym_set_add_list(head(args), imm)
                        nop = xa_sym_set_add_list(head(args), op)
                        s1 = xa_o2_tf_push_xs(tail(tail(args)), nimm, nop, in_lam, rem)
                        return xa_o2_sra_batch_check(cons([nth(1, args), imm, op, in_lam], s1), cands)
                elif al_equal(hn, "cond"):
                    return xa_o2_sra_batch_check(xa_o2_sra_push_cond_chk(args, imm, op, in_lam, rem), cands)
                elif al_equal(hn, "case"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return {}
                    else:
                        return xa_o2_sra_batch_check(cons([head(args), imm, op, in_lam], xa_o2_sra_push_case_chk(tail(args), imm, op, in_lam, rem)), cands)
                elif al_equal(hn, "__xa_setq"):
                    if ((pairp(args) is None) or (symbolp(head(args)) is None) or (pairp(tail(args)) is None)):
                        return {}
                    else:
                        sn = str(head(args))
                        c1 = (map_del(cands, sn) if ((sn in cands) and (xa_sb_has_p(sn, imm) is None)) else cands)
                        return xa_o2_sra_batch_check(xa_o2_tf_push_xs(tail(args), imm, op, in_lam, rem), c1)
                else:
                    argc = xa_list_len(args)
                    a0 = (head(args) if pairp(args) else None)
                    a0n = (str(a0) if symbolp(a0) else None)
                    sp = (
                        cands.get(a0n)
                        if ((not (a0n is None)) and (in_lam is None) and (xa_sb_has_p(a0n, imm) is None))
                        else None
                    )
                    if ((not (sp is None)) and al_equal(hn, "if") and (al_num_eq(argc, 2) or al_num_eq(argc, 3))):
                        return xa_o2_sra_batch_check(xa_o2_tf_push_xs(tail(args), imm, op, in_lam, rem), cands)
                    elif ((not (sp is None)) and
                        (xa_o2_shadowed_p(hn, op) is None) and
                        al_truthy(xa_o2_sra_valid_read_p(nth(0, sp), nth(1, sp), nth(2, sp), nth(2, sp), hn, args, argc))):
                        return xa_o2_sra_batch_check(rem, cands)
                    else:
                        return xa_o2_sra_batch_check(xa_o2_tf_push_xs(args, imm, op, in_lam, rem), cands)

# Explicit-stack list driver for single-pass batch SRA rewriting across `sra-env` (`vname -> (kind minidx nlen syms)`).
# local
def xa_o2_sra_batch_rw_list(xs, imm, op, kstk, sra_env):
    if (xs is None):
        return xa_o2_sra_batch_rw_cont(None, kstk, sra_env)
    else:
        return xa_o2_sra_batch_rw_eval(head(xs), imm, op, cons([0, None, tail(xs), imm, op], kstk), sra_env)

# Explicit-stack batch SRA rewriter processing `case` clause bodies.
# local
def xa_o2_sra_batch_rw_clauses(cls, imm, op, kstk, sra_env):
    if (cls is None):
        return xa_o2_sra_batch_rw_cont(None, kstk, sra_env)
    else:
        cl0 = head(cls)
        return xa_o2_sra_batch_rw_list(tail(cl0), imm, op, cons([4, None, tail(cls), head(cl0), imm, op], kstk), sra_env)

# Explicit-stack batch SRA rewriter threading shadow sets across `let*` bindings and body.
# local
def xa_o2_sra_batch_rw_letstar(bnds, body, imm, op, kstk, sra_env):
    if (bnds is None):
        return xa_o2_sra_batch_rw_list(body, imm, op, cons([1, [sym("let*"), None]], kstk), sra_env)
    else:
        b0 = head(bnds)
        return xa_o2_sra_batch_rw_eval(nth(1, b0), imm, op, cons([2, sym("let*"), None, tail(bnds), body, head(b0), imm, op, True], kstk), sra_env)

# Single-pass O(|body|) batch SRA AST rewriter replacing field reads and `(if v ...)` tests for all `sra-env` vars.
# local
def xa_o2_sra_batch_rw_eval(expr, imm, op, kstk, sra_env):
    if (pairp(expr) is None):
        return xa_o2_sra_batch_rw_cont(expr, kstk, sra_env)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_o2_sra_batch_rw_list(expr, imm, op, kstk, sra_env)
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_o2_sra_batch_rw_cont(expr, kstk, sra_env)
            else:
                argc = xa_list_len(args)
                a0 = (head(args) if pairp(args) else None)
                a0n = (str(a0) if symbolp(a0) else None)
                ent = (sra_env.get(a0n) if ((not (a0n is None)) and (xa_sb_has_p(a0n, imm) is None)) else None)
                if ((not (ent is None)) and
                    (xa_o2_shadowed_p(hn, op) is None) and
                    al_truthy(xa_o2_sra_valid_read_p(nth(0, ent), nth(1, ent), nth(2, ent), nth(2, ent), hn, args, argc))):
                    return xa_o2_sra_batch_rw_cont(xa_o2_sra_repl_val(hn, args, nth(0, ent), nth(2, ent), nth(3, ent)), kstk, sra_env)
                elif ((not (ent is None)) and al_equal(hn, "if") and (al_num_eq(argc, 2) or al_num_eq(argc, 3))):
                    return xa_o2_sra_batch_rw_list(tail(args), imm, op, cons([1, [sym("if"), [sym("quote"), True]]], kstk), sra_env)
                elif al_equal(hn, "let"):
                    bnds = head(args)
                    if (bnds is None):
                        return xa_o2_sra_batch_rw_list(tail(args), imm, op, cons([1, [hd, None]], kstk), sra_env)
                    else:
                        b0 = head(bnds)
                        return xa_o2_sra_batch_rw_eval(nth(1, b0), imm, op, cons([2, hd, None, tail(bnds), tail(args), head(b0), imm, op, None], kstk), sra_env)
                elif al_equal(hn, "let*"):
                    return xa_o2_sra_batch_rw_letstar(head(args), tail(args), imm, op, kstk, sra_env)
                elif al_equal(hn, "cond"):
                    if (args is None):
                        return xa_o2_sra_batch_rw_cont([hd], kstk, sra_env)
                    else:
                        return xa_o2_sra_batch_rw_list(head(args), imm, op, cons([3, None, tail(args), imm, op], cons([1, [hd]], kstk)), sra_env)
                elif al_equal(hn, "case"):
                    return xa_o2_sra_batch_rw_eval(head(args), imm, op, cons([5, hd, tail(args), imm, op], kstk), sra_env)
                elif al_equal(hn, "mv-let"):
                    vars = head(args)
                    nimm = xa_sym_set_add_list(vars, imm)
                    nop = xa_sym_set_add_list(vars, op)
                    return xa_o2_sra_batch_rw_eval(nth(1, args), imm, op, cons([8, vars, tail(tail(args)), nimm, nop], kstk), sra_env)
                elif al_equal(hn, "lambda"):
                    nimm = xa_sym_set_add_list(head(args), imm)
                    nop = xa_sym_set_add_list(head(args), op)
                    return xa_o2_sra_batch_rw_list(tail(args), nimm, nop, cons([1, [hd, head(args)]], kstk), sra_env)
                elif al_equal(hn, "__xa_setq"):
                    return xa_o2_sra_batch_rw_list(tail(args), imm, op, cons([1, [hd, head(args)]], kstk), sra_env)
                else:
                    return xa_o2_sra_batch_rw_list(args, imm, op, cons([1, [hd]], kstk), sra_env)

# Continuation handler for `xa-o2-sra-batch-rw-eval` rebuilding rewritten forms after batch scalar replacement.
# local
def xa_o2_sra_batch_rw_cont(val, kstk, sra_env):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        fk = head(fr)
        if al_num_eq(fk, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_sra_batch_rw_cont(reverse(ndone), rem, sra_env)
            else:
                return xa_o2_sra_batch_rw_eval(head(todo), nth(3, fr), nth(4, fr), cons([0, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), sra_env)
        elif al_num_eq(fk, 1):
            return xa_o2_sra_batch_rw_cont(xa_append_fast(nth(1, fr), val), rem, sra_env)
        elif al_num_eq(fk, 2):
            hd = nth(1, fr)
            vsym = nth(5, fr)
            ndone = cons([vsym, val], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            cimm = nth(6, fr)
            cop = nth(7, fr)
            isstar = nth(8, fr)
            bnm = str(xa_mac_bnd_var([vsym, None]))
            nimm = (xa_avl_put(bnm, True, cimm) if al_truthy(isstar) else cimm)
            nop = (xa_avl_put(bnm, True, cop) if al_truthy(isstar) else cop)
            if (btodo is None):
                rbnds = reverse(ndone)
                bnames = xa_cap_let_names(rbnds, None)
                fimm = (nimm if al_truthy(isstar) else xa_sym_set_add_list(bnames, cimm))
                fop = (nop if al_truthy(isstar) else xa_sym_set_add_list(bnames, cop))
                return xa_o2_sra_batch_rw_list(body, fimm, fop, cons([1, [hd, rbnds]], rem), sra_env)
            else:
                bn = head(btodo)
                return xa_o2_sra_batch_rw_eval(nth(1, bn), nimm, nop, cons([2, hd, ndone, tail(btodo), body, head(bn), nimm, nop, isstar], rem), sra_env)
        elif al_num_eq(fk, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_sra_batch_rw_cont(reverse(ndone), rem, sra_env)
            else:
                return xa_o2_sra_batch_rw_list(head(todo), nth(3, fr), nth(4, fr), cons([3, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), sra_env)
        elif al_num_eq(fk, 4):
            ndone = cons(cons(nth(3, fr), val), nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_sra_batch_rw_cont(reverse(ndone), rem, sra_env)
            else:
                nxt = head(todo)
                return xa_o2_sra_batch_rw_list(tail(nxt), nth(4, fr), nth(5, fr), cons([4, ndone, tail(todo), head(nxt), nth(4, fr), nth(5, fr)], rem), sra_env)
        elif al_num_eq(fk, 5):
            return xa_o2_sra_batch_rw_clauses(nth(2, fr), nth(3, fr), nth(4, fr), cons([1, [nth(1, fr), val]], rem), sra_env)
        else:
            return xa_o2_sra_batch_rw_list(nth(2, fr), nth(3, fr), nth(4, fr), cons([1, [sym("mv-let"), nth(1, fr), val]], rem), sra_env)

# Single-pass O(N) pre-filter: drops unused trap-free pure/copy-prop bindings BEFORE SRA and collects SRA candidates.
# local
def xa_o2_let_filter_cands(bnds, bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, kept, live_cands, dead_sra):
    if (bnds is None):
        return [reverse(kept), live_cands, dead_sra]
    else:
        b = head(bnds)
        vname = str(xa_mac_bnd_var(b))
        rhs = nth(1, b)
        keep = (True if pairp(head(b)) else xa_o2_let_other_in_bcnt_p(bcnt, vname, vname))
        used_p = al_bool((vname in fvs))
        mut_p = al_bool((not (xa_sb_has_p(vname, mset) is None)))
        rnm = (
            None
            if (al_truthy(keep) or al_truthy(used_p) or al_truthy(mut_p))
            else xa_o2_copy_prop_sym_name(rhs)
        )
        dead_pure = (
            (
                (
                    al_or(
                        (
                            (
                                (
                                    al_bool((rnm is None)) or
                                    al_bool((not al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, vname, rnm))))
                                )
                                if al_truthy(xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, xa_sb_has_p("t", shad), shad))
                                else None
                            )
                            if (xa_o2_uniq_sym_p(rhs, ctxinfo) is None)
                            else None
                        ),
                        lambda: xa_o2_tf_pure_in_p(rhs, shad, otenv, osf, mset, ctxinfo)
                    )
                    if (not al_truthy(mut_p))
                    else None
                )
                if (not al_truthy(used_p))
                else None
            )
            if (keep is None)
            else None
        )
        if al_truthy(dead_pure):
            return xa_o2_let_filter_cands(tail(bnds), bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, kept, live_cands, dead_sra)
        else:
            sp = (
                None
                if (al_truthy(keep) or al_truthy(mut_p))
                else xa_o2_sra_rhs_spec(rhs, shad, otenv, mset, ctxinfo)
            )
            if (sp is None):
                return xa_o2_let_filter_cands(tail(bnds), bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, cons(b, kept), live_cands, dead_sra)
            elif al_truthy(used_p):
                return xa_o2_let_filter_cands(tail(bnds), bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, cons(b, kept), map_put(live_cands, vname, sp), dead_sra)
            else:
                return xa_o2_let_filter_cands(tail(bnds), bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, cons(b, kept), live_cands, map_put(dead_sra, vname, sp))

# Single-pass O(N) binder expansion replacing approved SRA candidates with monotonically fresh `__sra_*` bindings.
# local
def xa_o2_let_expand_sra(bnds, ok_live, dead_sra, ctr: int, used, bshad, funs, globs, sra_env, kept):
    if (bnds is None):
        return cons(reverse(kept), sra_env)
    else:
        b = head(bnds)
        vname = str(xa_mac_bnd_var(b))
        lsp = ok_live.get(vname)
        dsp = (dead_sra.get(vname) if (lsp is None) else None)
        sp = (lsp if (not (lsp is None)) else dsp)
        if (sp is None):
            return xa_o2_let_expand_sra(tail(bnds), ok_live, dead_sra, ctr, used, bshad, funs, globs, sra_env, cons(b, kept))
        else:
            mk = xa_o2_sra_mk_syms_m(nth(3, sp), ctr, used, bshad, funs, globs, None, None)
            syms = nth(0, mk)
            rev_bnds = nth(1, mk)
            nctr = nth(2, mk)
            nused = nth(3, mk)
            env1 = (
                sra_env
                if (lsp is None)
                else map_put(sra_env, vname, [nth(0, sp), nth(1, sp), nth(2, sp), syms])
            )
            return xa_o2_let_expand_sra(tail(bnds), ok_live, dead_sra, nctr, nused, bshad, funs, globs, env1, xa_append_fast(rev_bnds, kept))

# O(N + |body|) pre-DCE + batched parallel-`let` SRA driver reusing one occupied-name `!map` and monotonic counter.
# local
def xa_o2_let_pre_dce_sra(bnds, bcnt, fvs, mset, globs, shad, bshad, otenv, osf, ctxinfo, body):
    fl = xa_o2_let_filter_cands(bnds, bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, None, {}, {})
    kbnds = nth(0, fl)
    live_cands = nth(1, fl)
    dead_sra = nth(2, fl)
    if (al_num_eq(al_len(live_cands), 0) and al_num_eq(al_len(dead_sra), 0)):
        return [kbnds, body, None]
    else:
        ok_live = (
            {}
            if al_num_eq(al_len(live_cands), 0)
            else xa_o2_sra_batch_check(xa_o2_tf_push_xs(body, None, bshad, None, None), live_cands)
        )
        if (al_num_eq(al_len(ok_live), 0) and al_num_eq(al_len(dead_sra), 0)):
            return [kbnds, body, None]
        else:
            used = xa_o2_sra_used_map_loop([body, bnds], {})
            funs = (None if (ctxinfo is None) else nth(1, ctxinfo))
            ex = xa_o2_let_expand_sra(kbnds, ok_live, dead_sra, 0, used, bshad, funs, globs, {}, None)
            nbnds = head(ex)
            sra_env = tail(ex)
            nbody = (
                body
                if al_num_eq(al_len(sra_env), 0)
                else xa_o2_sra_batch_rw_list(body, None, bshad, None, sra_env)
            )
            return [nbnds, nbody, True]

# O(N) binding-level simplification loop for large parallel `let` blocks using pre-DCE, incremental `fvs`/`cex`/`bcnt`/`spure`,
# and a constant budget `fb-rem` on per-binding body-scanning fallbacks (slice-sinking, fallback copy-prop, fallback CSE).
# local
def xa_o2_simplify_let_fast_loop(bnds, allb, idx: int, spure, body, bcnt, fvs, cex, fb_rem: int, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept):
    if (bnds is None):
        rk = reverse(kept)
        if (rk is None):
            return xa_mac_mk_progn(body)
        else:
            return cons(sym("let"), cons(rk, body))
    else:
        b = head(bnds)
        vname = str(xa_mac_bnd_var(b))
        rhs = nth(1, b)
        keep = (True if pairp(head(b)) else xa_o2_let_other_in_bcnt_p(bcnt, vname, vname))
        used_p = al_bool((vname in fvs))
        rnm = (None if al_truthy(keep) else xa_o2_copy_prop_sym_name(rhs))
        cp_ok = (
            (
                (
                    (
                        (
                            al_bool((rnm is None)) or
                            al_bool((not al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, vname, rnm))))
                        )
                        if al_truthy(xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, xa_sb_has_p("t", shad), shad))
                        else None
                    )
                    if (xa_sb_has_p(vname, mset) is None)
                    else None
                )
                if (xa_o2_uniq_sym_p(rhs, ctxinfo) is None)
                else None
            )
            if (keep is None)
            else None
        )
        if (al_truthy(cp_ok) and (not al_truthy(used_p))):
            return xa_o2_simplify_let_fast_loop(tail(bnds), allb, al_wrap((idx + 1)), tail(spure), body, bcnt, fvs, cex, fb_rem, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept)
        elif ((keep is None) and
            (not al_truthy(used_p)) and
            (xa_sb_has_p(vname, mset) is None) and
            al_truthy(xa_o2_tf_pure_in_p(rhs, shad, otenv, osf, mset, ctxinfo))):
            return xa_o2_simplify_let_fast_loop(tail(bnds), allb, al_wrap((idx + 1)), tail(spure), body, bcnt, fvs, cex, fb_rem, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept)
        else:
            sl = (
                xa_o2_slice_call_p(rhs)
                if ((fb_rem > 0) and (keep is None) and al_truthy(head(spure)))
                else None
            )
            try_sl = (
                al_bool((not (sl is None))) and
                (
                    al_bool((not al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, vname, xa_o2_imm_name(nth(0, sl)))))) and
                    (
                        al_bool((not al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, vname, xa_o2_imm_name(nth(1, sl)))))) and
                        al_bool((not al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, vname, xa_o2_imm_name(nth(2, sl))))))
                    )
                )
            )
            rw = (
                xa_o2_try_sink_slice(vname, rhs, body, mset, globs, shad, bshad)
                if al_truthy(try_sl)
                else None
            )
            fb1 = (al_wrap((fb_rem - 1)) if al_truthy(try_sl) else fb_rem)
            try_cp = (((used_p if al_truthy(cp_ok) else None) if (fb1 > 0) else None) if (rw is None) else None)
            cp = (
                xa_o2_try_copy_prop_let(vname, rhs, allb, idx, body, mset, globs, xa_sb_has_p("t", shad), shad)
                if al_truthy(try_cp)
                else None
            )
            fb2 = (al_wrap((fb1 - 1)) if al_truthy(try_cp) else fb1)
            ck = (
                None
                if ((not (rw is None)) or (not (cp is None)) or al_truthy(cp_ok) or al_truthy(keep) or (fb2 <= 0))
                else xa_o2_cse_flat_key(rhs)
            )
            try_cse = (al_bool((not (ck is None))) and al_bool((ck in cex)))
            cse = (
                xa_o2_try_cse_in(vname, rhs, body, allb, idx, None, shad, otenv, mset, globs, ctxinfo)
                if al_truthy(try_cse)
                else None
            )
            fb3 = (al_wrap((fb2 - 1)) if al_truthy(try_cse) else fb2)
            if ((not (rw is None)) or (not (cp is None)) or (not (cse is None))):
                nb = (rw if (not (rw is None)) else (tail(cp) if (not (cp is None)) else cse))
                nk = (cons(b, kept) if (not (cse is None)) else kept)
                return xa_o2_simplify_let_fast_loop(tail(bnds), allb, al_wrap((idx + 1)), tail(spure), nb, bcnt, xa_o2_fv_add(xa_push_exprs_with(None, None, nb), {}), xa_o2_cex_scan(nb, {}, {}, None), fb3, mset, globs, shad, bshad, otenv, osf, ctxinfo, nk)
            else:
                return xa_o2_simplify_let_fast_loop(tail(bnds), allb, al_wrap((idx + 1)), tail(spure), body, bcnt, fvs, cex, fb3, mset, globs, shad, bshad, otenv, osf, ctxinfo, cons(b, kept))

# Single-pass O(N + |body|) top-down parallel-`let` copy-prop/CSE step returning `(body' fvs' cex' bcnt rbnds)`.
# local
def xa_o2_let_td_pass(bnds, body, mset, globs, shad, otenv, ctxinfo):
    bcnt = xa_o2_let_bnd_counts(bnds, {})
    rbnds = reverse(bnds)
    cex0 = xa_o2_cex_scan(body, {}, {}, None)
    funs = (None if (ctxinfo is None) else nth(1, ctxinfo))
    sffi = (
        xa_o2_letstar_suffix_ffi(rbnds, xa_o2_cse_scope_has_ffi_p(body, funs, ctxinfo), funs, ctxinfo, None)
        if ((al_len(cex0) > 0) and (not (funs is None)))
        else None
    )
    td = xa_o2_let_td_scan(bnds, sffi, cex0, bcnt, {}, {}, mset, globs, shad, otenv, ctxinfo)
    avail = head(td)
    cpenv = tail(td)
    body1 = (
        body
        if (al_num_eq(al_len(avail), 0) and al_num_eq(al_len(cpenv), 0))
        else xa_o2_cse_td_list(body, avail, cpenv, {}, None)
    )
    fvs1 = xa_o2_fv_add(xa_push_exprs_with(None, None, body1), {})
    cex1 = (cex0 if al_eq(body1, body) else xa_o2_cex_scan(body1, {}, {}, None))
    return [body1, fvs1, cex1, bcnt, rbnds]

# Fast O(N) `-O2` optimizer for large parallel `let` blocks (`>= 5` bindings): runs single-pass top-down copy-prop/CSE,
# pre-DCE + batched O(N + |body|) SRA with one shared occupied-name set, post-SRA top-down copy-prop, and bounded fallback.
def xa_o2_simplify_let_fast(bnds, body, mset, globs, shad, bshad, otenv, osf, ctxinfo):
    p1 = xa_o2_let_td_pass(bnds, body, mset, globs, shad, otenv, ctxinfo)
    body1 = nth(0, p1)
    fvs1 = nth(1, p1)
    cex1 = nth(2, p1)
    bcnt1 = nth(3, p1)
    sr = xa_o2_let_pre_dce_sra(bnds, bcnt1, fvs1, mset, globs, shad, bshad, otenv, osf, ctxinfo, body1)
    bnds2 = nth(0, sr)
    body2 = nth(1, sr)
    sra_fired = nth(2, sr)
    if (bnds2 is None):
        return xa_mac_mk_progn(body2)
    else:
        p2 = (
            xa_o2_let_td_pass(bnds2, body2, mset, globs, shad, otenv, ctxinfo)
            if al_truthy(sra_fired)
            else [body2, fvs1, cex1, bcnt1, reverse(bnds2)]
        )
        spure = xa_o2_let_suffix_pure(nth(4, p2), True, shad, None)
        return xa_o2_simplify_let_fast_loop(bnds2, bnds2, 0, spure, nth(0, p2), nth(3, p2), nth(1, p2), nth(2, p2), 16, mset, globs, shad, bshad, otenv, osf, ctxinfo, None)

