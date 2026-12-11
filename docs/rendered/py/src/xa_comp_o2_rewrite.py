# [Alien pure view (python) | 98 fns, 0 structs | 0 effectful]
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
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")

# Explicit-stack symbol collector gathering all existing names in scope so SRA temporaries never collide.
def xa_o2_sra_used_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            return xa_o2_sra_used_loop(rem, xa_avl_put(str(x), True, acc))
        elif pairp(x):
            return xa_o2_sra_used_loop(cons(head(x), cons(tail(x), rem)), acc)
        else:
            return xa_o2_sra_used_loop(rem, acc)

# Initializes the collision-avoidance symbol set for `-O2` scalar replacement of aggregates (SRA).
def xa_o2_sra_used_init(exprs, bnds, kept):
    return xa_o2_sra_used_loop([exprs, bnds, kept], None)

# Allocates a fresh `__sra_<n>` temporary symbol disjoint from local names, functions, and globals.
def xa_o2_sra_fresh_sym(ctr, used, eshad, funs, globs):
    nm = ("__sra_" + str(ctr))
    if ((not (xa_sb_has_p(nm, used) is None)) or
        (not (xa_sb_has_p(nm, eshad) is None)) or
        (not (xa_sb_get(nm, funs) is None)) or
        (not (xa_sb_get(nm, globs) is None)) or
        (not (xa_sb_get(string_downcase(nm), globs) is None))):
        return xa_o2_sra_fresh_sym((ctr + 1), used, eshad, funs, globs)
    else:
        return cons(string_to_symbol(nm), cons((ctr + 1), xa_avl_put(nm, True, used)))

# Allocates one `__sra_<n>` binding per field of a scalar-replaced `cons`, `vec`, or raw struct constructor.
def xa_o2_sra_mk_syms(elems, ctr, used, eshad, funs, globs, syms_acc, rev_bnds):
    if (elems is None):
        return [reverse(syms_acc), rev_bnds, ctr, used]
    else:
        fr = xa_o2_sra_fresh_sym(ctr, used, eshad, funs, globs)
        s = head(fr)
        nctr = head(tail(fr))
        nused = tail(tail(fr))
        return xa_o2_sra_mk_syms(tail(elems), nctr, nused, eshad, funs, globs, cons(s, syms_acc), cons([s, head(elems)], rev_bnds))

# Runs gradual type inference inside the `-O2` AST rewriter using the current `tenv`, `mset`, and `ctxinfo`.
def xa_o2_rw_infer_typ(expr, tenv, mset, ctxinfo):
    typtbl = nth(3, ctxinfo)
    ftypes = (None if (typtbl is None) else head(typtbl))
    stypes = (None if (typtbl is None) else head(tail(typtbl)))
    return xa_typ_infer_val(expr, tenv, [nth(0, ctxinfo), ftypes, stypes, mset, sym("sound"), nth(1, ctxinfo)])

# Verifies every field expression of a raw-f64/raw-i64 struct has the exact required element type before
# SRA eliminates its tag check.
def xa_o2_sra_all_typ_p(es, want, tenv, mset, ctxinfo):
    if (es is None):
        return True
    elif al_equal(xa_o2_rw_infer_typ(head(es), tenv, mset, ctxinfo), want):
        return xa_o2_sra_all_typ_p(tail(es), want, tenv, mset, ctxinfo)
    else:
        return None

# Verifies slot 0 of a raw struct constructor is a constant quoted symbol or symbol before SRA.
def xa_o2_sra_tag_const_p(e):
    return (al_bool((not (xa_o2_eq_sym_q(e) is None))) or symbolp(e))

# Recognizes an SRA-eligible constructor RHS (`cons`, `vec`, or type-verified raw-f64/raw-i64 struct) and
# returns its layout spec.
def xa_o2_sra_rhs_spec(rhs, shad, rhs_tenv, mset, ctxinfo):
    if ((pairp(rhs) is None) or (symbolp(head(rhs)) is None)):
        return None
    else:
        hn = str(head(rhs))
        args = tail(rhs)
        if (not (xa_o2_shadowed_p(hn, shad) is None)):
            return None
        elif (al_equal(hn, "cons") and al_equal(xa_list_len(args), 2)):
            return [sym("cons"), 0, 2, args]
        elif al_equal(hn, "vec"):
            return [sym("vec"), 0, xa_list_len(args), args]
        elif al_equal(hn, "__xa_raw_f64_struct"):
            nlen = xa_list_len(args)
            if ((nlen >= 2) and
                (nlen <= 7) and
                al_truthy(xa_o2_sra_tag_const_p(head(args))) and
                al_truthy(xa_o2_sra_all_typ_p(tail(args), "f64", rhs_tenv, mset, ctxinfo))):
                return [sym("__xa_raw_f64_struct"), 0, nlen, args]
            else:
                return None
        elif al_equal(hn, "__xa_raw_i64_struct"):
            nlen = xa_list_len(args)
            if ((nlen >= 2) and
                (nlen <= 7) and
                al_truthy(xa_o2_sra_tag_const_p(head(args))) and
                al_truthy(xa_o2_sra_all_typ_p(tail(args), 1, rhs_tenv, mset, ctxinfo))):
                return [sym("__xa_raw_i64_struct"), 0, nlen, args]
            else:
                return None
        else:
            return None

# Checks whether a consumer call on an SRA candidate is a statically in-bounds field read, length, or type predicate.
def xa_o2_sra_valid_read_p(kind, minidx, n, elems_or_cnt, hn, args, argc):
    if al_eq(kind, sym("cons")):
        return (
            al_equal(argc, 1) and
            (
                al_equal(hn, "car") or
                (
                    al_equal(hn, "cdr") or
                    (al_equal(hn, "pairp") or (al_equal(hn, "null") or al_equal(hn, "not")))
                )
            )
        )
    elif (al_equal(argc, 1) and (al_equal(hn, "vecp") or al_equal(hn, "null") or al_equal(hn, "not"))):
        return True
    elif (al_equal(argc, 1) and (al_equal(hn, "vec-len") or al_equal(hn, "len"))):
        return True
    elif (al_equal(argc, 2) and (al_equal(hn, "vec-ref") or al_equal(hn, "at"))):
        ci = nth(1, args)
        return (numberp(ci) and (al_bool((ci >= minidx)) and al_bool((ci < elems_or_cnt))))
    else:
        return (
            (
                (
                    lambda ci:
                        (numberp(ci) and (al_bool((ci >= 1)) and al_bool((ci < elems_or_cnt))))
                )(nth(1, args))
                if ((al_eq(kind, sym("__xa_raw_f64_struct")) and al_equal(hn, "__xa_raw_f64_ref")) or
                    (al_eq(kind, sym("__xa_raw_i64_struct")) and al_equal(hn, "__xa_raw_i64_ref")))
                else None
            )
            if al_equal(argc, 2)
            else None
        )

# Pushes expressions with `(imm-shad op-shad in-lam)` onto the `-O2` SRA non-escape verifier stack.
def xa_o2_sra_push_check(es, imm, op, in_lam, stk):
    if (es is None):
        return stk
    else:
        return xa_o2_sra_push_check(tail(es), imm, op, in_lam, cons([head(es), imm, op, in_lam], stk))

# Queues all `cond` test and body expressions onto the SRA non-escape check stack.
def xa_o2_sra_push_cond_chk(cls, imm, op, in_lam, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_o2_sra_push_cond_chk(tail(cls), imm, op, in_lam, xa_o2_sra_push_check(cl, imm, op, in_lam, stk))
        else:
            return xa_o2_sra_push_cond_chk(tail(cls), imm, op, in_lam, stk)

# Queues all `case` clause bodies onto the SRA non-escape check stack.
def xa_o2_sra_push_case_chk(cls, imm, op, in_lam, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_o2_sra_push_case_chk(tail(cls), imm, op, in_lam, xa_o2_sra_push_check(tail(cl), imm, op, in_lam, stk))
        else:
            return xa_o2_sra_push_case_chk(tail(cls), imm, op, in_lam, stk)

# Queues `let*` initializers and body with incrementally updated shadow sets for SRA non-escape checking.
def xa_o2_sra_letstar_chk(bnds, body, imm, op, in_lam, stk):
    if (bnds is None):
        return cons(True, xa_o2_sra_push_check(body, imm, op, in_lam, stk))
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (symbolp(head(b0)) is None) or (pairp(tail(b0)) is None)):
            return None
        else:
            bnm = str(head(b0))
            nimm = xa_avl_put(bnm, True, imm)
            nop = xa_avl_put(bnm, True, op)
            return xa_o2_sra_letstar_chk(tail(bnds), body, nimm, nop, in_lam, cons([nth(1, b0), imm, op, in_lam], stk))

# Explicit-stack non-escape check proving an aggregate binding is only used in valid non-escaping reads,
# predicates, or `if` truthiness.
def xa_o2_sra_check_loop(stk, vname, kind, minidx, nlen):
    if (stk is None):
        return True
    else:
        it = head(stk)
        rem = tail(stk)
        expr = nth(0, it)
        imm = nth(1, it)
        op = nth(2, it)
        in_lam = nth(3, it)
        if symbolp(expr):
            if (al_equal(str(expr), vname) and (xa_sb_has_p(vname, imm) is None)):
                return None
            else:
                return xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen)
        elif (pairp(expr) is None):
            return xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_sra_check_loop(xa_o2_sra_push_check(expr, imm, op, in_lam, rem), vname, kind, minidx, nlen)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen)
                elif (al_equal(hn, vname) and (xa_sb_has_p(vname, imm) is None)):
                    return None
                elif al_equal(hn, "lambda"):
                    if ((pairp(args) is None) or (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return None
                    else:
                        nimm = xa_sym_set_add_list(head(args), imm)
                        nop = xa_sym_set_add_list(head(args), op)
                        return xa_o2_sra_check_loop(xa_o2_sra_push_check(tail(args), nimm, nop, True, rem), vname, kind, minidx, nlen)
                elif al_equal(hn, "let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (xa_o2_sc_let_bnds_ok_p(head(args)) is None)):
                        return None
                    else:
                        bnds = head(args)
                        bnames = xa_o2_let_bnd_names(bnds, None)
                        nimm = xa_sym_set_add_list(bnames, imm)
                        nop = xa_sym_set_add_list(bnames, op)
                        s1 = xa_o2_sra_push_check(tail(args), nimm, nop, in_lam, rem)
                        return xa_o2_sra_check_loop(xa_o2_sra_push_check(xa_o2_collect_rhss(bnds, None), imm, op, in_lam, s1), vname, kind, minidx, nlen)
                elif al_equal(hn, "let*"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        lr = xa_o2_sra_letstar_chk(head(args), tail(args), imm, op, in_lam, rem)
                        if (lr is None):
                            return None
                        else:
                            return xa_o2_sra_check_loop(tail(lr), vname, kind, minidx, nlen)
                elif al_equal(hn, "mv-let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (pairp(tail(tail(args))) is None) or
                        (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return None
                    else:
                        nimm = xa_sym_set_add_list(head(args), imm)
                        nop = xa_sym_set_add_list(head(args), op)
                        s1 = xa_o2_sra_push_check(tail(tail(args)), nimm, nop, in_lam, rem)
                        return xa_o2_sra_check_loop(cons([nth(1, args), imm, op, in_lam], s1), vname, kind, minidx, nlen)
                elif al_equal(hn, "cond"):
                    return xa_o2_sra_check_loop(xa_o2_sra_push_cond_chk(args, imm, op, in_lam, rem), vname, kind, minidx, nlen)
                elif al_equal(hn, "case"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        return xa_o2_sra_check_loop(cons([head(args), imm, op, in_lam], xa_o2_sra_push_case_chk(tail(args), imm, op, in_lam, rem)), vname, kind, minidx, nlen)
                elif al_equal(hn, "__xa_setq"):
                    if ((pairp(args) is None) or (symbolp(head(args)) is None) or (pairp(tail(args)) is None)):
                        return None
                    elif (al_equal(str(head(args)), vname) and (xa_sb_has_p(vname, imm) is None)):
                        return None
                    else:
                        return xa_o2_sra_check_loop(xa_o2_sra_push_check(tail(args), imm, op, in_lam, rem), vname, kind, minidx, nlen)
                else:
                    argc = xa_list_len(args)
                    if ((in_lam is None) and
                        (xa_sb_has_p(vname, imm) is None) and
                        al_equal(hn, "if") and
                        (al_equal(argc, 2) or al_equal(argc, 3)) and
                        al_truthy(xa_o2_is_var_p(head(args), vname))):
                        return xa_o2_sra_check_loop(xa_o2_sra_push_check(tail(args), imm, op, in_lam, rem), vname, kind, minidx, nlen)
                    elif ((in_lam is None) and
                        (xa_sb_has_p(vname, imm) is None) and
                        (xa_o2_shadowed_p(hn, op) is None) and
                        pairp(args) and
                        al_truthy(xa_o2_is_var_p(head(args), vname)) and
                        al_truthy(xa_o2_sra_valid_read_p(kind, minidx, nlen, nlen, hn, args, argc))):
                        return xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen)
                    else:
                        return xa_o2_sra_check_loop(xa_o2_sra_push_check(args, imm, op, in_lam, rem), vname, kind, minidx, nlen)

# Maps each SRA-eligible read (`car`/`cdr`/`vec-ref`/`len`/`pairp`/`vecp`/`null`) to its replacement scalar
# temp or constant.
def xa_o2_sra_repl_val(hn, args, kind, nlen, syms):
    if al_eq(kind, sym("cons")):
        if al_equal(hn, "car"):
            return nth(0, syms)
        elif al_equal(hn, "cdr"):
            return nth(1, syms)
        elif al_equal(hn, "pairp"):
            return [sym("quote"), True]
        else:
            return None
    elif al_equal(hn, "vecp"):
        return [sym("quote"), True]
    elif (al_equal(hn, "null") or al_equal(hn, "not")):
        return None
    elif (al_equal(hn, "vec-len") or al_equal(hn, "len")):
        return nlen
    else:
        return nth(nth(1, args), syms)

# Explicit-stack list rewriter replacing reads of a scalar-replaced aggregate with scalar temps or constants.
def xa_o2_sra_rw_list(xs, imm, op, kstk, vname, kind, minidx, nlen, syms):
    if (xs is None):
        return xa_o2_sra_rw_cont(None, kstk, vname, kind, minidx, nlen, syms)
    else:
        return xa_o2_sra_rw_eval(head(xs), imm, op, cons([0, None, tail(xs), imm, op], kstk), vname, kind, minidx, nlen, syms)

# Explicit-stack SRA rewriter processing `case` clause bodies.
def xa_o2_sra_rw_clauses(cls, imm, op, kstk, vname, kind, minidx, nlen, syms):
    if (cls is None):
        return xa_o2_sra_rw_cont(None, kstk, vname, kind, minidx, nlen, syms)
    else:
        cl0 = head(cls)
        return xa_o2_sra_rw_list(tail(cl0), imm, op, cons([4, None, tail(cls), head(cl0), imm, op], kstk), vname, kind, minidx, nlen, syms)

# Explicit-stack SRA rewriter threading shadow sets across `let*` bindings and body.
def xa_o2_sra_rw_letstar(bnds, body, imm, op, kstk, vname, kind, minidx, nlen, syms):
    if (bnds is None):
        return xa_o2_sra_rw_list(body, imm, op, cons([1, [sym("let*"), None]], kstk), vname, kind, minidx, nlen, syms)
    else:
        b0 = head(bnds)
        return xa_o2_sra_rw_eval(nth(1, b0), imm, op, cons([2, sym("let*"), None, tail(bnds), body, head(b0), imm, op, True], kstk), vname, kind, minidx, nlen, syms)

# Explicit-stack SRA AST rewriter replacing field reads with `__sra_*` temps and `(if v ...)` tests with `(if 't ...)`.
def xa_o2_sra_rw_eval(expr, imm, op, kstk, vname, kind, minidx, nlen, syms):
    if (pairp(expr) is None):
        return xa_o2_sra_rw_cont(expr, kstk, vname, kind, minidx, nlen, syms)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_o2_sra_rw_list(expr, imm, op, kstk, vname, kind, minidx, nlen, syms)
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_o2_sra_rw_cont(expr, kstk, vname, kind, minidx, nlen, syms)
            else:
                argc = xa_list_len(args)
                if ((xa_sb_has_p(vname, imm) is None) and
                    (xa_o2_shadowed_p(hn, op) is None) and
                    pairp(args) and
                    al_truthy(xa_o2_is_var_p(head(args), vname)) and
                    al_truthy(xa_o2_sra_valid_read_p(kind, minidx, nlen, nlen, hn, args, argc))):
                    return xa_o2_sra_rw_cont(xa_o2_sra_repl_val(hn, args, kind, nlen, syms), kstk, vname, kind, minidx, nlen, syms)
                elif ((xa_sb_has_p(vname, imm) is None) and
                    al_equal(hn, "if") and
                    (al_equal(argc, 2) or al_equal(argc, 3)) and
                    al_truthy(xa_o2_is_var_p(head(args), vname))):
                    return xa_o2_sra_rw_list(tail(args), imm, op, cons([1, [sym("if"), [sym("quote"), True]]], kstk), vname, kind, minidx, nlen, syms)
                elif al_equal(hn, "let"):
                    bnds = head(args)
                    if (bnds is None):
                        return xa_o2_sra_rw_list(tail(args), imm, op, cons([1, [hd, None]], kstk), vname, kind, minidx, nlen, syms)
                    else:
                        b0 = head(bnds)
                        return xa_o2_sra_rw_eval(nth(1, b0), imm, op, cons([2, hd, None, tail(bnds), tail(args), head(b0), imm, op, None], kstk), vname, kind, minidx, nlen, syms)
                elif al_equal(hn, "let*"):
                    return xa_o2_sra_rw_letstar(head(args), tail(args), imm, op, kstk, vname, kind, minidx, nlen, syms)
                elif al_equal(hn, "cond"):
                    if (args is None):
                        return xa_o2_sra_rw_cont([hd], kstk, vname, kind, minidx, nlen, syms)
                    else:
                        return xa_o2_sra_rw_list(head(args), imm, op, cons([3, None, tail(args), imm, op], cons([1, [hd]], kstk)), vname, kind, minidx, nlen, syms)
                elif al_equal(hn, "case"):
                    return xa_o2_sra_rw_eval(head(args), imm, op, cons([5, hd, tail(args), imm, op], kstk), vname, kind, minidx, nlen, syms)
                elif al_equal(hn, "mv-let"):
                    vars = head(args)
                    nimm = xa_sym_set_add_list(vars, imm)
                    nop = xa_sym_set_add_list(vars, op)
                    return xa_o2_sra_rw_eval(nth(1, args), imm, op, cons([8, vars, tail(tail(args)), nimm, nop], kstk), vname, kind, minidx, nlen, syms)
                elif al_equal(hn, "lambda"):
                    nimm = xa_sym_set_add_list(head(args), imm)
                    nop = xa_sym_set_add_list(head(args), op)
                    return xa_o2_sra_rw_list(tail(args), nimm, nop, cons([1, [hd, head(args)]], kstk), vname, kind, minidx, nlen, syms)
                elif al_equal(hn, "__xa_setq"):
                    return xa_o2_sra_rw_list(tail(args), imm, op, cons([1, [hd, head(args)]], kstk), vname, kind, minidx, nlen, syms)
                else:
                    return xa_o2_sra_rw_list(args, imm, op, cons([1, [hd]], kstk), vname, kind, minidx, nlen, syms)

# Continuation handler for `xa-o2-sra-rw-eval` rebuilding rewritten forms after scalar replacement.
def xa_o2_sra_rw_cont(val, kstk, vname, kind, minidx, nlen, syms):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        fk = head(fr)
        if al_equal(fk, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_sra_rw_cont(reverse(ndone), rem, vname, kind, minidx, nlen, syms)
            else:
                return xa_o2_sra_rw_eval(head(todo), nth(3, fr), nth(4, fr), cons([0, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), vname, kind, minidx, nlen, syms)
        elif al_equal(fk, 1):
            return xa_o2_sra_rw_cont(xa_append_fast(nth(1, fr), val), rem, vname, kind, minidx, nlen, syms)
        elif al_equal(fk, 2):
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
                bnames = xa_o2_let_bnd_names(rbnds, None)
                fimm = (nimm if al_truthy(isstar) else xa_sym_set_add_list(bnames, cimm))
                fop = (nop if al_truthy(isstar) else xa_sym_set_add_list(bnames, cop))
                return xa_o2_sra_rw_list(body, fimm, fop, cons([1, [hd, rbnds]], rem), vname, kind, minidx, nlen, syms)
            else:
                bn = head(btodo)
                return xa_o2_sra_rw_eval(nth(1, bn), nimm, nop, cons([2, hd, ndone, tail(btodo), body, head(bn), nimm, nop, isstar], rem), vname, kind, minidx, nlen, syms)
        elif al_equal(fk, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_sra_rw_cont(reverse(ndone), rem, vname, kind, minidx, nlen, syms)
            else:
                return xa_o2_sra_rw_list(head(todo), nth(3, fr), nth(4, fr), cons([3, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), vname, kind, minidx, nlen, syms)
        elif al_equal(fk, 4):
            ncl = cons(nth(3, fr), val)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_sra_rw_cont(reverse(ndone), rem, vname, kind, minidx, nlen, syms)
            else:
                nxt = head(todo)
                return xa_o2_sra_rw_list(tail(nxt), nth(4, fr), nth(5, fr), cons([4, ndone, tail(todo), head(nxt), nth(4, fr), nth(5, fr)], rem), vname, kind, minidx, nlen, syms)
        elif al_equal(fk, 5):
            return xa_o2_sra_rw_clauses(nth(2, fr), nth(3, fr), nth(4, fr), cons([1, [nth(1, fr), val]], rem), vname, kind, minidx, nlen, syms)
        else:
            return xa_o2_sra_rw_list(nth(2, fr), nth(3, fr), nth(4, fr), cons([1, [sym("mv-let"), nth(1, fr), val]], rem), vname, kind, minidx, nlen, syms)

# Attempts `-O2` SRA on a `cons`/`vec`/raw-struct binding: checks non-escape, allocates scalar temps, and
# rewrites all reads.
def xa_o2_try_sra(vname, rhs, scope, allb, kept, mset, globs, rhs_shad, body_shad, rhs_tenv, ctxinfo):
    if (not (xa_sb_has_p(vname, mset) is None)):
        return None
    else:
        sp = xa_o2_sra_rhs_spec(rhs, rhs_shad, rhs_tenv, mset, ctxinfo)
        if (sp is None):
            return None
        else:
            kind = nth(0, sp)
            minidx = nth(1, sp)
            nlen = nth(2, sp)
            elems = nth(3, sp)
            if (xa_o2_sra_check_loop(xa_o2_sra_push_check(scope, None, body_shad, None, None), vname, kind, minidx, nlen) is None):
                return None
            else:
                used = xa_o2_sra_used_init(scope, allb, kept)
                funs = (None if (ctxinfo is None) else nth(1, ctxinfo))
                mk = xa_o2_sra_mk_syms(elems, 0, used, body_shad, funs, globs, None, None)
                syms = nth(0, mk)
                rev_bnds_2 = nth(1, mk)
                rw = xa_o2_sra_rw_list(scope, None, body_shad, None, vname, kind, minidx, nlen, syms)
                return cons(rev_bnds_2, rw)

# Wrapper invoking `xa-o2-strict-fixnum-p` inside the `-O2` AST rewriter from `ctxinfo`.
def xa_o2_rw_strict_fixnum_p(expr, sfenv, shad, tenv, mset, ctxinfo):
    curfn = nth(0, ctxinfo)
    funs = nth(1, ctxinfo)
    typtbl = nth(3, ctxinfo)
    totalset = xa_nth_safe(4, ctxinfo)
    globs = xa_nth_safe(7, ctxinfo)
    ftypes = (None if (typtbl is None) else head(typtbl))
    stypes = (None if (typtbl is None) else head(tail(typtbl)))
    tstate = [curfn, ftypes, stypes, mset, sym("sound"), funs]
    return xa_o2_strict_fixnum_p(expr, sfenv, shad, tenv, tstate, totalset, globs)

# Evaluates sound gradual types for each element of a `(vec ...)` constructor expression.
def xa_o2_rw_elem_types_loop(xs, tenv, mset, ctxinfo, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_o2_rw_elem_types_loop(tail(xs), tenv, mset, ctxinfo, cons(xa_o2_rw_infer_typ(head(xs), tenv, mset, ctxinfo), acc))

# Returns the list of sound element types when `rhs` is an unshadowed `(vec ...)` constructor, else nil.
def xa_o2_rw_vec_elem_types(rhs, shad, tenv, mset, ctxinfo):
    if (pairp(rhs) and
        symbolp(head(rhs)) and
        al_equal(str(head(rhs)), "vec") and
        (xa_o2_shadowed_p("vec", shad) is None) and
        pairp(tail(rhs))):
        return xa_o2_rw_elem_types_loop(tail(rhs), tenv, mset, ctxinfo, None)
    else:
        return None

# Extends `cvenv` across parallel `let` bindings with sound `(vec ...)` element types for unmutated, non-duplicate bindings.
def xa_o2_rw_bind_let_cvenv(rbnds, allb, oshad, otenv, ocv, mset, ctxinfo, acc):
    if (rbnds is None):
        return acc
    else:
        b = head(rbnds)
        bnm = str(xa_mac_bnd_var(b))
        cv = (
            None
            if ((not (xa_sb_has_p(bnm, mset) is None)) or (xa_o2_bce_count_bnd(allb, bnm, 0) > 1))
            else xa_o2_rw_vec_elem_types(nth(1, b), oshad, otenv, mset, ctxinfo)
        )
        return xa_o2_rw_bind_let_cvenv(tail(rbnds), allb, oshad, otenv, ocv, mset, ctxinfo, xa_avl_put(bnm, cv, acc))

# Extends `tenv` across parallel `let` bindings with inferred types of unmutated RHSs.
def xa_o2_rw_bind_let_tenv(rbnds, otenv, mset, ctxinfo, acc):
    if (rbnds is None):
        return acc
    else:
        b = head(rbnds)
        bnm = str(xa_mac_bnd_var(b))
        bt = (
            0
            if (not (xa_sb_has_p(bnm, mset) is None))
            else xa_o2_rw_infer_typ(nth(1, b), otenv, mset, ctxinfo)
        )
        return xa_o2_rw_bind_let_tenv(tail(rbnds), otenv, mset, ctxinfo, xa_avl_put(bnm, bt, acc))

# Extends `sfenv` across parallel `let` bindings with strict-fixnum proofs for unmutated, non-duplicate bindings.
def xa_o2_rw_bind_let_sfenv(rbnds, allb, oshad, otenv, osf, mset, ctxinfo, acc):
    if (rbnds is None):
        return acc
    else:
        b = head(rbnds)
        bnm = str(xa_mac_bnd_var(b))
        ok = (
            None
            if ((not (xa_sb_has_p(bnm, mset) is None)) or (xa_o2_bce_count_bnd(allb, bnm, 0) > 1))
            else xa_o2_rw_strict_fixnum_p(nth(1, b), osf, oshad, otenv, mset, ctxinfo)
        )
        return xa_o2_rw_bind_let_sfenv(tail(rbnds), allb, oshad, otenv, osf, mset, ctxinfo, xa_avl_put(bnm, (True if al_truthy(ok) else None), acc))

# Bottom-up `-O2` optimizer for parallel `let`: tries SRA, slice sinking, copy prop, CSE, and trap-free DCE
# per binding.
def xa_o2_simplify_let_loop(bnds, allb, idx, body, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept):
    if (bnds is None):
        rk = reverse(kept)
        if (rk is None):
            return xa_o2_wrap_body_exprs(body)
        else:
            return cons(sym("let"), cons(rk, body))
    else:
        b = head(bnds)
        vname = str(xa_mac_bnd_var(b))
        rhs = nth(1, b)
        keep = (True if pairp(head(b)) else xa_o2_let_other_binds_p(allb, idx, 0, vname))
        sra = (
            None
            if al_truthy(keep)
            else xa_o2_try_sra(vname, rhs, body, allb, kept, mset, globs, shad, bshad, otenv, ctxinfo)
        )
        if (not (sra is None)):
            return xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), tail(sra), mset, globs, shad, bshad, otenv, osf, ctxinfo, xa_append_fast(head(sra), kept))
        else:
            sl = (
                xa_o2_slice_call_p(rhs)
                if ((keep is None) and al_truthy(xa_o2_all_trapfree_pure_rhss_p(tail(bnds), shad)))
                else None
            )
            rw = (
                None
                if ((sl is None) or
                    al_truthy(xa_o2_let_other_binds_p(allb, idx, 0, vname)) or
                    al_truthy(xa_o2_let_other_binds_p(allb, idx, 0, xa_o2_imm_name(nth(0, sl)))) or
                    al_truthy(xa_o2_let_other_binds_p(allb, idx, 0, xa_o2_imm_name(nth(1, sl)))) or
                    al_truthy(xa_o2_let_other_binds_p(allb, idx, 0, xa_o2_imm_name(nth(2, sl)))))
                else xa_o2_try_sink_slice(vname, rhs, body, mset, globs, shad, bshad)
            )
            if (not (rw is None)):
                return xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), rw, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept)
            else:
                cp = (
                    None
                    if (al_truthy(keep) or al_truthy(xa_o2_uniq_sym_p(rhs, ctxinfo)))
                    else xa_o2_try_copy_prop_let(vname, rhs, allb, idx, body, mset, globs, xa_sb_has_p("t", shad), shad)
                )
                if (not (cp is None)):
                    return xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), tail(cp), mset, globs, shad, bshad, otenv, osf, ctxinfo, kept)
                else:
                    cse = (
                        None
                        if al_truthy(keep)
                        else xa_o2_try_cse_in(vname, rhs, body, allb, idx, None, shad, otenv, mset, globs, ctxinfo)
                    )
                    if (not (cse is None)):
                        return xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), cse, mset, globs, shad, bshad, otenv, osf, ctxinfo, cons(b, kept))
                    elif ((keep is None) and
                        (xa_sb_has_p(vname, mset) is None) and
                        al_truthy(xa_o2_tf_pure_in_p(rhs, shad, otenv, osf, mset, ctxinfo)) and
                        (xa_exprs_use_var_p(body, vname) is None)):
                        return xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), body, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept)
                    else:
                        return xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), body, mset, globs, shad, bshad, otenv, osf, ctxinfo, cons(b, kept))

# Bottom-up `-O2` optimizer for `let*` (right-to-left): tries SRA, slice sinking, copy prop, CSE, and trap-free DCE.
def xa_o2_simplify_letstar_loop(rbnds, renvs, curbody, kept, mset, globs, ctxinfo):
    if (rbnds is None):
        if (kept is None):
            return xa_o2_wrap_body_exprs(curbody)
        else:
            return cons(sym("let*"), cons(kept, curbody))
    else:
        b = head(rbnds)
        env = head(renvs)
        vname = str(xa_mac_bnd_var(b))
        rhs = nth(1, b)
        scope = (curbody if (kept is None) else [cons(sym("let*"), cons(kept, curbody))])
        shad = nth(0, env)
        rhs_tenv = nth(1, env)
        rhs_sfenv = nth(2, env)
        sra = (
            None
            if pairp(head(b))
            else xa_o2_try_sra(vname, rhs, scope, rbnds, kept, mset, globs, shad, shad, rhs_tenv, ctxinfo)
        )
        if (not (sra is None)):
            return xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), tail(sra), reverse(head(sra)), mset, globs, ctxinfo)
        else:
            rw = (None if pairp(head(b)) else xa_o2_try_sink_slice(vname, rhs, scope, mset, globs, shad, shad))
            if (not (rw is None)):
                return xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), rw, None, mset, globs, ctxinfo)
            else:
                cp = (
                    None
                    if (pairp(head(b)) or al_truthy(xa_o2_uniq_sym_p(rhs, ctxinfo)))
                    else xa_o2_try_copy_prop_letstar(vname, rhs, scope, mset, globs, xa_sb_has_p("t", shad), shad)
                )
                if (not (cp is None)):
                    return xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), tail(cp), None, mset, globs, ctxinfo)
                else:
                    cse = (
                        None
                        if pairp(head(b))
                        else xa_o2_try_cse_in(vname, rhs, scope, rbnds, 0, True, shad, rhs_tenv, mset, globs, ctxinfo)
                    )
                    if (not (cse is None)):
                        if (kept is None):
                            return xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), cse, [b], mset, globs, ctxinfo)
                        else:
                            return xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), tail(tail(head(cse))), cons(b, head(tail(head(cse)))), mset, globs, ctxinfo)
                    elif ((pairp(head(b)) is None) and
                        (xa_sb_has_p(vname, mset) is None) and
                        al_truthy(xa_o2_tf_pure_in_p(rhs, shad, rhs_tenv, rhs_sfenv, mset, ctxinfo)) and
                        (xa_exprs_use_var_p(scope, vname) is None)):
                        return xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), curbody, kept, mset, globs, ctxinfo)
                    else:
                        return xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), curbody, cons(b, kept), mset, globs, ctxinfo)

# Dispatches `-O2` binding-level simplification for `let` vs `let*`, reusing precomputed reversed `let*` env snapshots.
def xa_o2_simplify_let_with(hd, bnds, rbnds, renvs, body, mset, globs, shad, otenv, osf, ctxinfo):
    if al_equal(str(hd), "let*"):
        return xa_o2_simplify_letstar_loop(rbnds, renvs, body, None, mset, globs, ctxinfo)
    else:
        bshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad)
        return xa_o2_simplify_let_loop(bnds, bnds, 0, body, mset, globs, shad, bshad, otenv, osf, ctxinfo, None)

# Explicit-stack list driver for `-O2` bottom-up AST simplification and constructor expansion.
def xa_o2_rw_list(xs, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo):
    if (xs is None):
        return xa_o2_rw_cont(None, kstk, mset, globs, ctxinfo)
    else:
        return xa_o2_rw_eval(head(xs), shad, tenv, sfenv, cvenv, cons([0, None, tail(xs), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo)

# Explicit-stack rewriter simplifying `case` clause bodies while preserving key datums.
def xa_o2_rw_clauses(cls, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo):
    if (cls is None):
        return xa_o2_rw_cont(None, kstk, mset, globs, ctxinfo)
    else:
        cl0 = head(cls)
        return xa_o2_rw_list(tail(cl0), shad, tenv, sfenv, cvenv, cons([4, None, tail(cls), head(cl0), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo)

# Explicit-stack `-O2` rewriter evaluating `let`/`let*` RHSs and threading updated `shad`, `tenv`, `sfenv`, and `cvenv`.
def xa_o2_rw_let(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo):
    bnds = head(args)
    body = tail(args)
    if (bnds is None):
        return xa_o2_rw_list(body, shad, tenv, sfenv, cvenv, cons([9, hd, None, shad, tenv, sfenv, None, None], kstk), mset, globs, ctxinfo)
    else:
        b0 = head(bnds)
        isstar = al_eq(hd, sym("let*"))
        return xa_o2_rw_eval(nth(1, b0), shad, tenv, sfenv, cvenv, cons(
            [
                2,
                hd,
                None,
                tail(bnds),
                body,
                head(b0),
                shad,
                isstar,
                shad,
                tenv,
                tenv,
                sfenv,
                sfenv,
                cvenv,
                cvenv,
                None
            ],
            kstk
        ), mset, globs, ctxinfo)

# Explicit-stack `-O2` rewriter simplifying every test and body expression of a `cond` form.
def xa_o2_rw_cond(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo):
    if (args is None):
        return xa_o2_rw_cont([hd], kstk, mset, globs, ctxinfo)
    else:
        return xa_o2_rw_list(head(args), shad, tenv, sfenv, cvenv, cons([3, None, tail(args), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo)

# Core explicit-stack `-O2` bottom-up AST rewriter dispatching special forms, shadowing, and simplification.
def xa_o2_rw_eval(expr, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo):
    if (pairp(expr) is None):
        return xa_o2_rw_cont(expr, kstk, mset, globs, ctxinfo)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_o2_rw_list(expr, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo)
        else:
            __xar_case_k = hd
            if al_equal(__xar_case_k, sym("quote")):
                return xa_o2_rw_cont(expr, kstk, mset, globs, ctxinfo)
            elif al_equal(__xar_case_k, sym("let")) or al_equal(__xar_case_k, sym("let*")):
                return xa_o2_rw_let(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo)
            elif al_equal(__xar_case_k, sym("cond")):
                return xa_o2_rw_cond(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo)
            elif al_equal(__xar_case_k, sym("mv-let")):
                return xa_o2_rw_eval(nth(1, args), shad, tenv, sfenv, cvenv, cons(
                    [
                        6,
                        head(args),
                        tail(tail(args)),
                        xa_sym_set_add_list(head(args), shad),
                        xa_typ_env_shadow(head(args), tenv),
                        xa_o2_sfenv_shadow(head(args), sfenv),
                        xa_o2_sfenv_shadow(head(args), cvenv)
                    ],
                    kstk
                ), mset, globs, ctxinfo)
            elif al_equal(__xar_case_k, sym("lambda")):
                nshad = xa_sym_set_add_list(head(args), shad)
                ntenv = xa_typ_env_shadow(head(args), tenv)
                nsf = xa_o2_sfenv_shadow(head(args), sfenv)
                ncv = xa_o2_sfenv_shadow(head(args), cvenv)
                return xa_o2_rw_list(tail(args), nshad, ntenv, nsf, ncv, cons([1, [hd, head(args)]], kstk), mset, globs, ctxinfo)
            elif al_equal(__xar_case_k, sym("case")):
                return xa_o2_rw_eval(head(args), shad, tenv, sfenv, cvenv, cons([5, hd, tail(args), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo)
            else:
                hn = str(hd)
                if ((al_len(hn) > 0) and al_num_eq(al_at(hn, 0), 95)):
                    if al_equal(hn, "__xa_vec_lit"):
                        return xa_o2_rw_cont(expr, kstk, mset, globs, ctxinfo)
                    elif al_equal(hn, "__xa_setq"):
                        return xa_o2_rw_list(tail(args), shad, tenv, sfenv, cvenv, cons([1, [hd, head(args)]], kstk), mset, globs, ctxinfo)
                    else:
                        if ((args is None) or
                            ((pairp(head(args)) is None) and
                                ((tail(args) is None) or ((pairp(nth(1, args)) is None) and (tail(tail(args)) is None))))):
                            c1 = xa_o2_simplify_call(hd, args, shad)
                            exp = (
                                xa_o2_try_expand_ctor_call(hn, args, shad, ctxinfo, tenv, cvenv, mset)
                                if (pairp(c1) and al_eq(head(c1), hd))
                                else None
                            )
                            return xa_o2_rw_cont((c1 if (exp is None) else tail(exp)), kstk, mset, globs, ctxinfo)
                        else:
                            return xa_o2_rw_list(args, shad, tenv, sfenv, cvenv, cons([8, hd, shad, tenv, cvenv], kstk), mset, globs, ctxinfo)
                elif ((args is None) or
                    ((pairp(head(args)) is None) and
                        ((tail(args) is None) or ((pairp(nth(1, args)) is None) and (tail(tail(args)) is None))))):
                    c1 = xa_o2_simplify_call(hd, args, shad)
                    exp = (
                        xa_o2_try_expand_ctor_call(hn, args, shad, ctxinfo, tenv, cvenv, mset)
                        if (pairp(c1) and al_eq(head(c1), hd))
                        else None
                    )
                    return xa_o2_rw_cont((c1 if (exp is None) else tail(exp)), kstk, mset, globs, ctxinfo)
                else:
                    return xa_o2_rw_list(args, shad, tenv, sfenv, cvenv, cons([8, hd, shad, tenv, cvenv], kstk), mset, globs, ctxinfo)

# Continuation handler for `xa-o2-rw-eval` applying call simplification, ctor expansion, `let`/`mv-let`/`case` folding.
def xa_o2_rw_cont(val, kstk, mset, globs, ctxinfo):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = fr[0]
        __xar_case_k = kind
        if al_equal(__xar_case_k, 0):
            ndone = cons(val, fr[1])
            todo = fr[2]
            if (todo is None):
                return xa_o2_rw_cont(reverse(ndone), rem, mset, globs, ctxinfo)
            else:
                return xa_o2_rw_eval(head(todo), fr[3], fr[4], fr[5], fr[6], cons([0, ndone, tail(todo), fr[3], fr[4], fr[5], fr[6]], rem), mset, globs, ctxinfo)
        elif al_equal(__xar_case_k, 1):
            return xa_o2_rw_cont(xa_append_fast(fr[1], val), rem, mset, globs, ctxinfo)
        elif al_equal(__xar_case_k, 2):
            hd = fr[1]
            vsym = fr[5]
            ndone = cons([vsym, val], fr[2])
            btodo = fr[3]
            body = fr[4]
            cshad = fr[6]
            isstar = fr[7]
            oshad = fr[8]
            ctenv = fr[9]
            otenv = fr[10]
            csf = fr[11]
            osf = fr[12]
            ccv = fr[13]
            ocv = fr[14]
            renvs = fr[15]
            nrenvs = (cons([cshad, ctenv, csf], renvs) if al_truthy(isstar) else renvs)
            bnm = (str(xa_mac_bnd_var([vsym, None])) if al_truthy(isstar) else None)
            inm = (al_bool((not (xa_sb_has_p(bnm, mset) is None))) if al_truthy(isstar) else None)
            nshad = (xa_avl_put(bnm, True, cshad) if al_truthy(isstar) else cshad)
            ntenv = (
                xa_avl_put(bnm, (0 if al_truthy(inm) else xa_o2_rw_infer_typ(val, ctenv, mset, ctxinfo)), ctenv)
                if al_truthy(isstar)
                else ctenv
            )
            nsf = (
                xa_avl_put(
                    bnm,
                    (
                        True
                        if ((inm is None) and al_truthy(xa_o2_rw_strict_fixnum_p(val, csf, cshad, ctenv, mset, ctxinfo)))
                        else None
                    ),
                    csf
                )
                if al_truthy(isstar)
                else csf
            )
            ncv = (
                xa_avl_put(
                    bnm,
                    (None if al_truthy(inm) else xa_o2_rw_vec_elem_types(val, cshad, ctenv, mset, ctxinfo)),
                    ccv
                )
                if al_truthy(isstar)
                else ccv
            )
            if (btodo is None):
                rbnds = (None if al_truthy(isstar) else reverse(ndone))
                fshad = (nshad if al_truthy(isstar) else xa_sym_set_add_list(xa_o2_let_bnd_names(rbnds, None), cshad))
                ftenv = (ntenv if al_truthy(isstar) else xa_o2_rw_bind_let_tenv(rbnds, otenv, mset, ctxinfo, otenv))
                fsf = (
                    nsf
                    if al_truthy(isstar)
                    else xa_o2_rw_bind_let_sfenv(rbnds, rbnds, oshad, otenv, osf, mset, ctxinfo, osf)
                )
                fcv = (
                    ncv
                    if al_truthy(isstar)
                    else xa_o2_rw_bind_let_cvenv(rbnds, rbnds, oshad, otenv, ocv, mset, ctxinfo, ocv)
                )
                return xa_o2_rw_list(body, fshad, ftenv, fsf, fcv, cons([9, hd, rbnds, oshad, otenv, osf, ndone, nrenvs], rem), mset, globs, ctxinfo)
            else:
                bn = head(btodo)
                return xa_o2_rw_eval(nth(1, bn), nshad, ntenv, nsf, ncv, cons(
                    [
                        2,
                        hd,
                        ndone,
                        tail(btodo),
                        body,
                        head(bn),
                        nshad,
                        isstar,
                        oshad,
                        ntenv,
                        otenv,
                        nsf,
                        osf,
                        ncv,
                        ocv,
                        nrenvs
                    ],
                    rem
                ), mset, globs, ctxinfo)
        elif al_equal(__xar_case_k, 3):
            ndone = cons(val, fr[1])
            todo = fr[2]
            if (todo is None):
                return xa_o2_rw_cont(cons(sym("cond"), reverse(ndone)), rem, mset, globs, ctxinfo)
            else:
                return xa_o2_rw_list(head(todo), fr[3], fr[4], fr[5], fr[6], cons([3, ndone, tail(todo), fr[3], fr[4], fr[5], fr[6]], rem), mset, globs, ctxinfo)
        elif al_equal(__xar_case_k, 4):
            ncl = cons(fr[3], val)
            ndone = cons(ncl, fr[1])
            todo = fr[2]
            if (todo is None):
                return xa_o2_rw_cont(reverse(ndone), rem, mset, globs, ctxinfo)
            else:
                nxt = head(todo)
                return xa_o2_rw_list(tail(nxt), fr[4], fr[5], fr[6], fr[7], cons([4, ndone, tail(todo), head(nxt), fr[4], fr[5], fr[6], fr[7]], rem), mset, globs, ctxinfo)
        elif al_equal(__xar_case_k, 5):
            return xa_o2_rw_clauses(fr[2], fr[3], fr[4], fr[5], fr[6], cons([10, fr[1], val, fr[3]], rem), mset, globs, ctxinfo)
        elif al_equal(__xar_case_k, 6):
            return xa_o2_rw_list(fr[2], fr[3], fr[4], fr[5], fr[6], cons([7, fr[1], val], rem), mset, globs, ctxinfo)
        elif al_equal(__xar_case_k, 7):
            return xa_o2_rw_cont(xa_o2_simplify_mvlet(fr[1], fr[2], val), rem, mset, globs, ctxinfo)
        elif al_equal(__xar_case_k, 8):
            hd = fr[1]
            shad = fr[2]
            c1 = xa_o2_simplify_call(hd, val, shad)
            exp = (
                xa_o2_try_expand_ctor_call(str(hd), val, shad, ctxinfo, fr[3], fr[4], mset)
                if (pairp(c1) and al_eq(head(c1), hd))
                else None
            )
            return xa_o2_rw_cont((c1 if (exp is None) else tail(exp)), rem, mset, globs, ctxinfo)
        elif al_equal(__xar_case_k, 9):
            return xa_o2_rw_cont(xa_o2_simplify_let_with(fr[1], fr[2], fr[6], fr[7], val, mset, globs, fr[3], fr[4], fr[5], ctxinfo), rem, mset, globs, ctxinfo)
        else:
            return xa_o2_rw_cont(xa_o2_simplify_case(fr[1], fr[2], val, fr[3]), rem, mset, globs, ctxinfo)

# Looks up a symbol's 0-based positional index in a constructor/accessor parameter list.
def xa_o2_ctor_param_idx(s, params, idx):
    if (params is None):
        return None
    elif al_equal(str(s), str(head(params))):
        return idx
    else:
        return xa_o2_ctor_param_idx(s, tail(params), (idx + 1))

# Explicit-stack parameter-to-argument substitution used when inlining generated struct/ADT constructors
# and predicates.
def xa_o2_ctor_subst_eval(expr, params, args, kstk):
    if symbolp(expr):
        pi = xa_o2_ctor_param_idx(expr, params, 0)
        return xa_o2_ctor_subst_cont((expr if (pi is None) else nth(pi, args)), kstk, params, args)
    elif (pairp(expr) is None):
        return xa_o2_ctor_subst_cont(expr, kstk, params, args)
    else:
        hd = head(expr)
        if (symbolp(hd) and (al_equal(str(hd), "quote") or al_equal(str(hd), "__xa_vec_lit"))):
            return xa_o2_ctor_subst_cont(expr, kstk, params, args)
        else:
            return xa_o2_ctor_subst_list(expr, kstk, params, args)

# Explicit-stack list helper substituting constructor parameters across subexpressions.
def xa_o2_ctor_subst_list(xs, kstk, params, args):
    if (xs is None):
        return xa_o2_ctor_subst_cont(None, kstk, params, args)
    else:
        return xa_o2_ctor_subst_eval(head(xs), params, args, cons([None, tail(xs)], kstk))

# Continuation step of `xa-o2-ctor-subst-eval` rebuilding substituted lists.
def xa_o2_ctor_subst_cont(val, kstk, params, args):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        ndone = cons(val, head(fr))
        todo = nth(1, fr)
        if (todo is None):
            return xa_o2_ctor_subst_cont(reverse(ndone), rem, params, args)
        else:
            return xa_o2_ctor_subst_eval(head(todo), params, args, cons([ndone, tail(todo)], rem))

# Recognizes a 1-arg `(quote sym)` expression (struct tag marker).
def xa_o2_quoted_sym_p(e):
    return (
        pairp(e) and
        (
            symbolp(head(e)) and
            (
                al_equal(str(head(e)), "quote") and
                (pairp(tail(e)) and (al_bool((tail(tail(e)) is None)) and symbolp(nth(1, e))))
            )
        )
    )

# Recognizes a unary call `(fnm pname)` inside generated struct/ADT predicate and accessor bodies.
def xa_o2_var_call1_p(e, fnm, pname):
    return (
        (
            (
                (
                    (xa_o2_is_var_p(nth(1, e), pname) if (tail(tail(e)) is None) else None)
                    if pairp(tail(e))
                    else None
                )
                if al_equal(str(head(e)), fnm)
                else None
            )
            if symbolp(head(e))
            else None
        )
        if pairp(e)
        else None
    )

# Recognizes `(vec-ref pname 0)` reading the discriminant tag slot inside generated predicate/accessor bodies.
def xa_o2_vec_ref0_p(e, pname):
    return (
        (
            (
                (
                    (al_equal(nth(2, e), 0) if al_truthy(xa_o2_is_var_p(nth(1, e), pname)) else None)
                    if al_equal(xa_list_len(tail(e)), 2)
                    else None
                )
                if al_equal(str(head(e)), "vec-ref")
                else None
            )
            if symbolp(head(e))
            else None
        )
        if pairp(e)
        else None
    )

# Verifies a struct/ADT constructor body passes tag slot 0 followed by formal parameters in exact order.
def xa_o2_ctor_direct_elems_p(xs, params, idx):
    if (xs is None):
        return al_bool((params is None))
    else:
        x = head(xs)
        if (al_equal(idx, 0) and (numberp(x) or al_truthy(xa_o2_quoted_sym_p(x)))):
            return xa_o2_ctor_direct_elems_p(tail(xs), params, (idx + 1))
        elif (pairp(params) and symbolp(x) and al_equal(str(x), str(head(params)))):
            return xa_o2_ctor_direct_elems_p(tail(xs), tail(params), (idx + 1))
        else:
            return None

# Verifies a call-site argument statically matches a constructor/accessor parameter's exact gradual type
# before inlining.
def xa_o2_ctor_arg_match_p(arg, pt, tenv, mset, curfn, ftypes, stypes, funs):
    if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
        return True
    else:
        atyp = xa_typ_eval(arg, tenv, None, [curfn, ftypes, stypes, mset, sym("sound"), funs])
        return al_equal(atyp, pt)

# Verifies every call argument satisfies `xa-o2-ctor-arg-match-p` so inlining skips no required parameter type check.
def xa_o2_ctor_args_ok_p(args, ptypes, tenv, mset, curfn, ftypes, stypes, funs):
    if (args is None):
        return True
    else:
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        if al_truthy(xa_o2_ctor_arg_match_p(head(args), pt, tenv, mset, curfn, ftypes, stypes, funs)):
            return xa_o2_ctor_args_ok_p(tail(args), rpt, tenv, mset, curfn, ftypes, stypes, funs)
        else:
            return None

# Checks that every builtin/special name required by an inlined body is unshadowed at the call site.
def xa_o2_ctor_all_syms_unshad_p(names, shad):
    if (names is None):
        return True
    elif al_truthy(xa_o2_shadowed_p(head(names), shad)):
        return None
    else:
        return xa_o2_ctor_all_syms_unshad_p(tail(names), shad)

# Checks that names are unshadowed in both `shad` and `tenv` before hygiene-sensitive constructor/predicate expansion.
def xa_o2_ctor_syms_unshad_tenv_p(names, shad, tenv):
    if (names is None):
        return True
    elif (al_truthy(xa_o2_shadowed_p(head(names), shad)) or
        (not (xa_sb_has_p(head(names), tenv) is None))):
        return None
    else:
        return xa_o2_ctor_syms_unshad_tenv_p(tail(names), shad, tenv)

# Ensures none of the callee's own parameter names shadow the primitive ops used in its body.
def xa_o2_ctor_no_param_collide_p(names, params):
    if (names is None):
        return True
    elif (not (xa_o2_ctor_param_idx(string_to_symbol(head(names)), params, 0) is None)):
        return None
    else:
        return xa_o2_ctor_no_param_collide_p(tail(names), params)

# Verifies all free symbols and required ops in a constructor/accessor/predicate body are unshadowed at the call site.
def xa_o2_ctor_body_hygienic_p(b0, params, ops, shad, tenv):
    bnd = xa_sym_set_add_list(params, None)
    frees = tail(xa_free_vars_loop([cons(b0, bnd)], shad, None, None))
    return (
        (
            xa_o2_ctor_syms_unshad_tenv_p(frees, shad, tenv)
            if al_truthy(xa_o2_ctor_syms_unshad_tenv_p(ops, shad, tenv))
            else None
        )
        if al_truthy(xa_o2_ctor_no_param_collide_p(ops, params))
        else None
    )

# Recognizes the `(and (fx= (vec-len x) k) (eq (vec-ref x 0) tag))` shape generated for struct/ADT predicates.
def xa_o2_pred_tail_match_p(e, pname, numonly):
    if ((pairp(e) is None) or (symbolp(head(e)) is None) or (not al_equal(str(head(e)), "and"))):
        return None
    else:
        ea = tail(e)
        return (
            (
                lambda c1:
                    (
                        lambda c2:
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (numberp(nth(2, c2)) if al_truthy(numonly) else xa_o2_quoted_sym_p(nth(2, c2)))
                                                                            if al_truthy(xa_o2_vec_ref0_p(nth(1, c2), pname))
                                                                            else None
                                                                        )
                                                                        if al_equal(xa_list_len(tail(c2)), 2)
                                                                        else None
                                                                    )
                                                                    if al_equal(str(head(c2)), "eq")
                                                                    else None
                                                                )
                                                                if symbolp(head(c2))
                                                                else None
                                                            )
                                                            if pairp(c2)
                                                            else None
                                                        )
                                                        if (nth(2, c1) >= 1)
                                                        else None
                                                    )
                                                    if numberp(nth(2, c1))
                                                    else None
                                                )
                                                if al_truthy(xa_o2_var_call1_p(nth(1, c1), "vec-len", pname))
                                                else None
                                            )
                                            if al_equal(xa_list_len(tail(c1)), 2)
                                            else None
                                        )
                                        if al_equal(str(head(c1)), "fx=")
                                        else None
                                    )
                                    if symbolp(head(c1))
                                    else None
                                )
                                if pairp(c1)
                                else None
                            )
                    )(nth(1, ea))
            )(nth(0, ea))
            if al_equal(xa_list_len(ea), 2)
            else None
        )

# Recognizes the tag-and-length-checked `if` shape generated for ADT variant field accessors.
def xa_o2_adt_acc_body_p(b0, pname, shad):
    if ((pairp(b0) is None) or (symbolp(head(b0)) is None) or (not al_equal(str(head(b0)), "if"))):
        return None
    else:
        args = tail(b0)
        if ((not al_equal(xa_list_len(args), 3)) or
            (xa_o2_ctor_all_syms_unshad_p(["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"], shad) is None)):
            return None
        else:
            tst = nth(0, args)
            thn = nth(1, args)
            els = nth(2, args)
            eh = (str(head(els)) if (pairp(els) and symbolp(head(els))) else "")
            return (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            numberp(nth(2, thn)) and
                                                            (
                                                                al_bool((nth(2, thn) >= 1)) and
                                                                (
                                                                    (
                                                                        al_equal(eh, "__xa_b_error") or
                                                                        (al_equal(eh, "error") and al_bool((xa_o2_shadowed_p("error", shad) is None)))
                                                                    ) and
                                                                    (
                                                                        al_equal(xa_list_len(tail(els)), 1) and
                                                                        (
                                                                            stringp(nth(1, els)) and
                                                                            (
                                                                                al_bool((al_len(nth(1, els)) >= 27)) and
                                                                                al_equal(al_sub((nth(1, els)), 0, 27), "ADT accessor tag mismatch: ")
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                        if al_truthy(xa_o2_is_var_p(nth(1, thn), pname))
                                                        else None
                                                    )
                                                    if al_equal(xa_list_len(tail(thn)), 2)
                                                    else None
                                                )
                                                if al_equal(str(head(thn)), "vec-ref")
                                                else None
                                            )
                                            if symbolp(head(thn))
                                            else None
                                        )
                                        if pairp(thn)
                                        else None
                                    )
                                    if al_truthy(xa_o2_pred_tail_match_p(nth(2, tst), pname, True))
                                    else None
                                )
                                if al_truthy(xa_o2_var_call1_p(nth(1, tst), "vecp", pname))
                                else None
                            )
                            if al_equal(xa_list_len(tail(tst)), 2)
                            else None
                        )
                        if al_equal(str(head(tst)), "and")
                        else None
                    )
                    if symbolp(head(tst))
                    else None
                )
                if pairp(tst)
                else None
            )

# Recognizes generated struct (`__xa_raw_*_struct_p` or `and`) and ADT variant (`if`) predicate bodies eligible for AST-level inlining.
def xa_o2_pred_body_p(b0, pname, shad):
    if ((pairp(b0) is None) or (symbolp(head(b0)) is None)):
        return None
    else:
        hn = str(head(b0))
        if (al_equal(hn, "__xa_raw_f64_struct_p") or al_equal(hn, "__xa_raw_i64_struct_p")):
            return (
                (
                    (
                        (xa_o2_quoted_sym_p(nth(3, b0)) if (nth(2, b0) >= 1) else None)
                        if numberp(nth(2, b0))
                        else None
                    )
                    if al_truthy(xa_o2_is_var_p(nth(1, b0), pname))
                    else None
                )
                if al_equal(xa_list_len(tail(b0)), 3)
                else None
            )
        elif (xa_o2_ctor_all_syms_unshad_p(["and", "if", "vecp", "fx=", "vec-len", "eq", "vec-ref"], shad) is None):
            return None
        elif al_equal(hn, "and"):
            return (
                (
                    xa_o2_pred_tail_match_p(nth(2, b0), pname, None)
                    if al_truthy(al_or(
                        xa_o2_var_call1_p(nth(1, b0), "__xa_plain_vec_p", pname),
                        lambda: xa_o2_var_call1_p(nth(1, b0), "vecp", pname)
                    ))
                    else None
                )
                if al_equal(xa_list_len(tail(b0)), 2)
                else None
            )
        elif al_equal(hn, "if"):
            return (
                (
                    (
                        (
                            lambda sub:
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        lambda c1, c2:
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (numberp(nth(2, c2)) if al_truthy(xa_o2_vec_ref0_p(nth(1, c2), pname)) else None)
                                                                                                        if al_equal(xa_list_len(tail(c2)), 2)
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_equal(str(head(c2)), "eq")
                                                                                                    else None
                                                                                                )
                                                                                                if symbolp(head(c2))
                                                                                                else None
                                                                                            )
                                                                                            if pairp(c2)
                                                                                            else None
                                                                                        )
                                                                                        if (nth(2, c1) >= 1)
                                                                                        else None
                                                                                    )
                                                                                    if numberp(nth(2, c1))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_o2_var_call1_p(nth(1, c1), "vec-len", pname))
                                                                                else None
                                                                            )
                                                                            if al_equal(xa_list_len(tail(c1)), 2)
                                                                            else None
                                                                        )
                                                                        if al_equal(str(head(c1)), "fx=")
                                                                        else None
                                                                    )
                                                                    if symbolp(head(c1))
                                                                    else None
                                                                )
                                                                if pairp(c1)
                                                                else None
                                                            )
                                                    )(nth(1, sub), nth(2, sub))
                                                    if (nth(3, sub) is None)
                                                    else None
                                                )
                                                if al_equal(xa_list_len(tail(sub)), 3)
                                                else None
                                            )
                                            if al_equal(str(head(sub)), "if")
                                            else None
                                        )
                                        if symbolp(head(sub))
                                        else None
                                    )
                                    if pairp(sub)
                                    else None
                                )
                        )(nth(2, b0))
                        if (nth(3, b0) is None)
                        else None
                    )
                    if al_truthy(xa_o2_var_call1_p(nth(1, b0), "vecp", pname))
                    else None
                )
                if al_equal(xa_list_len(tail(b0)), 3)
                else None
            )
        else:
            return None

# Checks that an argument is an unmutated local variable so expanding a predicate/accessor evaluates it
# without side effects.
def xa_o2_ctor_local_immut_sym_p(a, tenv, mset):
    return (
        symbolp(a) and
        (
            al_bool((not (xa_sb_has_p(str(a), tenv) is None))) and
            al_bool((xa_sb_has_p(str(a), mset) is None))
        )
    )

# Confirms an expanded constructor/accessor expression statically preserves its declared return type
# under sound type evaluation (never trusting unchecked boxed-struct fields).
def xa_o2_ctor_ret_ok_p(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs):
    if ((rtype is None) or al_equal(rtype, 0) or al_equal(rtype, "bool")):
        return True
    elif al_equal(bh, "vec-ref"):
        return None
    elif (al_equal(bh, "__xa_raw_i64_ref") and al_equal(rtype, 1)):
        return xa_typ_stypes_has_ri64_ref_p(hn, [b0], stypes)
    else:
        cenv = xa_typ_env_bind_params(params, ptypes, None)
        return al_equal(xa_typ_eval(b0, cenv, None, [hn, ftypes, stypes, None, sym("sound"), funs]), rtype)

# Checks whether an accessor's field at `idx` is statically proven to satisfy its declared return type
# `rtype`, via a trivial return type, an unmutated local constructed via `(vec ...)`, or a direct `(vec ...)`.
def xa_o2_ctor_field_proven_p(arg, idx, rtype, shad, tenv, cvenv, mset, curfn, ftypes, stypes, funs):
    if ((rtype is None) or al_equal(rtype, 0) or al_equal(rtype, "bool")):
        return True
    elif symbolp(arg):
        if (not (xa_sb_has_p(str(arg), mset) is None)):
            return None
        else:
            ets = xa_sb_get_val(str(arg), cvenv)
            return (
                al_bool((not (ets is None))) and
                (al_bool((idx >= 0)) and (al_bool((idx < xa_list_len(ets))) and al_equal(nth(idx, ets), rtype)))
            )
    elif (pairp(arg) and
        symbolp(head(arg)) and
        al_equal(str(head(arg)), "vec") and
        (xa_o2_shadowed_p("vec", shad) is None)):
        elems = tail(arg)
        return (
            al_bool((idx >= 0)) and
            (
                al_bool((idx < xa_list_len(elems))) and
                al_equal(xa_typ_eval(nth(idx, elems), tenv, None, [curfn, ftypes, stypes, mset, sym("sound"), funs]), rtype)
            )
        )
    else:
        return None

# Hygienically expands direct calls to generated struct/ADT constructors, accessors, and predicates so
# `-O2` SRA/CSE can optimize them without dropping required field return guards on forged boxed structs/ADTs.
def xa_o2_try_expand_ctor_call(hn, args, shad, ctxinfo, tenv, cvenv, mset):
    curfn = nth(0, ctxinfo)
    funs = nth(1, ctxinfo)
    tfn = nth(2, ctxinfo)
    typtbl = nth(3, ctxinfo)
    if ((typtbl is None) or
        al_equal(hn, curfn) or
        (not (xa_o2_shadowed_p(hn, shad) is None)) or
        (not (xa_builtin_info(hn) is None)) or
        al_truthy(xa_trace_matches_p(tfn, hn))):
        return None
    else:
        frec = xa_sb_get_val(hn, funs)
        if (frec is None):
            return None
        else:
            arity = nth(1, frec)
            params = nth(2, frec)
            body = nth(3, frec)
            if ((body is None) or (not (tail(body) is None)) or (not al_equal(xa_list_len(args), arity))):
                return None
            else:
                b0 = head(body)
                if ((pairp(b0) is None) or (symbolp(head(b0)) is None)):
                    return None
                else:
                    bh = str(head(b0))
                    ftypes = head(typtbl)
                    stypes = head(tail(typtbl))
                    fthit = xa_sb_get_val(hn, ftypes)
                    ptypes = (None if (fthit is None) else head(fthit))
                    rtype = (0 if (fthit is None) else tail(fthit))
                    if ((al_equal(bh, "vec") or
                            al_equal(bh, "__xa_raw_f64_struct") or
                            (al_equal(bh, "__xa_raw_i64_struct") and
                                al_truthy(xa_typ_stypes_has_ri64_ctor_p(hn, body, stypes)))) and
                        (not (fthit is None)) and
                        al_equal(xa_list_len(ptypes), arity) and
                        al_truthy(xa_o2_ctor_direct_elems_p(tail(b0), params, 0)) and
                        al_truthy(xa_o2_ctor_body_hygienic_p(b0, params, [bh], shad, tenv)) and
                        al_truthy(xa_o2_ctor_args_ok_p(args, ptypes, tenv, mset, curfn, ftypes, stypes, funs)) and
                        al_truthy(xa_o2_ctor_ret_ok_p(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs))):
                        return cons(sym("expanded"), xa_o2_ctor_subst_eval(b0, params, args, None))
                    elif (al_equal(arity, 1) and
                        (not (fthit is None)) and
                        al_equal(xa_list_len(ptypes), 1) and
                        al_truthy(xa_o2_ctor_local_immut_sym_p(head(args), tenv, mset)) and
                        al_truthy(xa_o2_adt_acc_body_p(b0, str(head(params)), shad)) and
                        al_truthy(xa_o2_ctor_body_hygienic_p(b0, params, (
                            ["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"]
                            if al_equal(str(head(nth(3, b0))), "__xa_b_error")
                            else ["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref", "error"]
                        ), shad, tenv)) and
                        al_truthy(xa_o2_ctor_arg_match_p(head(args), head(ptypes), tenv, mset, curfn, ftypes, stypes, funs)) and
                        al_truthy(xa_o2_ctor_field_proven_p(head(args), nth(2, nth(2, b0)), rtype, shad, tenv, cvenv, mset, curfn, ftypes, stypes, funs))):
                        return cons(sym("expanded"), xa_o2_ctor_subst_eval(b0, params, args, None))
                    elif (al_equal(arity, 1) and
                        (not (fthit is None)) and
                        al_equal(xa_list_len(ptypes), 1) and
                        al_equal(xa_list_len(tail(b0)), 2) and
                        (al_equal(bh, "vec-ref") or
                            al_equal(bh, "__xa_raw_f64_ref") or
                            al_equal(bh, "__xa_raw_i64_ref")) and
                        al_truthy(xa_o2_is_var_p(nth(1, b0), str(head(params)))) and
                        numberp(nth(2, b0)) and
                        (nth(2, b0) >= 1) and
                        al_truthy(xa_o2_ctor_body_hygienic_p(b0, params, [bh], shad, tenv)) and
                        al_truthy(xa_o2_ctor_arg_match_p(head(args), head(ptypes), tenv, mset, curfn, ftypes, stypes, funs)) and
                        (al_truthy(xa_o2_ctor_ret_ok_p(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs)) or
                            (al_equal(bh, "vec-ref") and
                                al_truthy(xa_o2_ctor_field_proven_p(head(args), nth(2, b0), rtype, shad, tenv, cvenv, mset, curfn, ftypes, stypes, funs))))):
                        return cons(sym("expanded"), [head(b0), head(args), nth(2, b0)])
                    elif (al_equal(arity, 1) and
                        ((fthit is None) or al_equal(xa_list_len(ptypes), 1)) and
                        al_truthy(xa_o2_ctor_local_immut_sym_p(head(args), tenv, mset)) and
                        al_truthy(xa_o2_pred_body_p(b0, str(head(params)), shad)) and
                        al_truthy(xa_o2_ctor_body_hygienic_p(b0, params, [
                            "and",
                            "if",
                            "vecp",
                            "__xa_plain_vec_p",
                            "__xa_raw_f64_struct_p",
                            "__xa_raw_i64_struct_p",
                            "fx=",
                            "vec-len",
                            "eq",
                            "vec-ref"
                        ], shad, tenv)) and
                        al_truthy(xa_o2_ctor_arg_match_p(head(args), (0 if (ptypes is None) else head(ptypes)), tenv, mset, curfn, ftypes, stypes, funs))):
                        return cons(sym("expanded"), xa_o2_ctor_subst_eval(b0, params, args, None))
                    else:
                        return None

# Iterates `-O2` AST rewriting on one function body up to 5 rounds with precomputed parameter shadow set `pseed`, returning `(body . changed-p)`.
def xa_o2_rw_fixpt_pseed(body, pseed, funs, mset, globs, ctxinfo, tenv0, sfenv0, iter, chg):
    nshad = xa_o2_bshad_loop(body, pseed)
    nbody = xa_o2_rw_list(body, nshad, tenv0, sfenv0, None, None, mset, globs, ctxinfo)
    if al_truthy(xa_ast_equal_p(nbody, body)):
        return cons(nbody, chg)
    elif (iter >= 4):
        return cons(nbody, True)
    else:
        return xa_o2_rw_fixpt_pseed(nbody, pseed, funs, mset, globs, ctxinfo, tenv0, sfenv0, (iter + 1), True)

# Rewrites every module function under `-O2`, reusing and updating cached `mres-tbl` entries, and returns `(list updated-funs changed-p updated-mres-tbl)`.
def xa_o2_rw_defuns_loop_mres(names, funs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, mres_tbl, chg, utbl):
    if (names is None):
        return [funs, chg, mres_tbl]
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        params = nth(2, frec)
        body = nth(3, frec)
        ft0 = (None if (typtbl is None) else head(typtbl))
        fhit = xa_sb_get_val(fn, ft0)
        ptypes = (None if (fhit is None) else head(fhit))
        mhit = xa_sb_get_val(fn, mres_tbl)
        mres = (mhit if (not (mhit is None)) else xa_analyze_fn_body_with(params, body))
        mset = nth(2, mres)
        allowbig = xa_o2_raw_i64_ctor_body_p(fn, body, typtbl)
        tenv0 = xa_typ_env_bind_params(params, ptypes, None)
        sfenv0 = xa_o2_sfenv_init_params(params, ptypes, allowbig, mset, None)
        ctxinfo = [
            fn,
            funs,
            tfn,
            typtbl,
            totaltbl0,
            noalloc0,
            fncaps,
            globs,
            hasraw,
            retcnts,
            xa_o2_fn_uniq_names(fn, params, body, utbl)
        ]
        pseed = xa_o2_bshad_names(params, xa_sym_set_add_list(params, fseed))
        rw = xa_o2_rw_fixpt_pseed(body, pseed, funs, mset, globs, ctxinfo, tenv0, sfenv0, 0, None)
        nbody = head(rw)
        fchg = tail(rw)
        nfuns = (xa_sb_put(fn, [nth(0, frec), nth(1, frec), params, nbody], funs) if al_truthy(fchg) else funs)
        nmres = (
            xa_sb_put(fn, xa_analyze_fn_body_with(params, nbody), mres_tbl)
            if al_truthy(fchg)
            else mres_tbl
        )
        return xa_o2_rw_defuns_loop_mres(tail(names), nfuns, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, nmres, (chg if al_truthy(chg) else fchg), utbl)

# Recognizes `(cdr vname)` when tracking FBIP linear-spine list traversal.
def xa_o2_is_cdr_of_p(expr, vname):
    return (
        (
            (
                (xa_o2_is_var_p(nth(1, expr), vname) if al_equal(xa_list_len(tail(expr)), 1) else None)
                if al_equal(str(head(expr)), "cdr")
                else None
            )
            if symbolp(head(expr))
            else None
        )
        if pairp(expr)
        else None
    )

# Initializes `kenv` (`f64` vs `gpr` register class) and `tenv` from a function's formal parameters.
def xa_o2_f64abi_bind_params(params, ptypes, kenv, tenv):
    if (params is None):
        return cons(kenv, tenv)
    else:
        p = str(head(params))
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        return xa_o2_f64abi_bind_params(tail(params), rpt, xa_avl_put(p, (sym("f64") if al_equal(pt, "f64") else sym("gpr")), kenv), xa_avl_put(p, pt, tenv))

# Returns the field count (1–6) if a concrete struct uses unboxed raw-f64 layout, else `0`.
def xa_o2_f64abi_st_raw_f64_nf(st, stypes):
    if al_truthy(xa_typ_stypes_generic_p(st, stypes)):
        return 0
    else:
        rec = xa_typ_stypes_rec(st, stypes)
        if (rec is None):
            return 0
        else:
            nf = head(rec)
            if ((nf >= 1) and (nf <= 6) and al_truthy(xa_typ_all_f64_fields_p(tail(rec)))):
                return nf
            else:
                return 0

# Recognizes 1-arg generated `__xa_raw_f64_ref` struct accessors and returns `(struct-type . field-idx)`
# for inline `$f64` lowering.
def xa_o2_f64abi_raw_acc_fn_info(hn, funs, ftypes, stypes):
    frec = xa_sb_get_val(hn, funs)
    if (frec is None):
        return None
    else:
        ps = nth(2, frec)
        bd = nth(3, frec)
        if (pairp(ps) and (tail(ps) is None) and pairp(bd) and (tail(bd) is None)):
            b0 = head(bd)
            if (pairp(b0) and symbolp(head(b0)) and al_equal(xa_list_len(tail(b0)), 2)):
                bh = str(head(b0))
                ba0 = nth(1, b0)
                ci = nth(2, b0)
                if (al_equal(bh, "__xa_raw_f64_ref") and
                    symbolp(ba0) and
                    al_equal(str(ba0), str(head(ps))) and
                    numberp(ci) and
                    (ci >= 1) and
                    (ci <= 6)):
                    fthit = xa_sb_get_val(hn, ftypes)
                    pt = (0 if (fthit is None) else head(fthit))
                    if (stringp(pt) and (xa_o2_f64abi_st_raw_f64_nf(pt, stypes) >= ci)):
                        return cons(pt, ci)
                    else:
                        return None
                else:
                    return None
            else:
                return None
        else:
            return None

# Infers an expression's gradual type during `$f64` dual-entry ABI verification.
def xa_o2_f64abi_expr_typ(expr, tenv, ftypes, stypes, funs, fn):
    return xa_typ_eval(expr, tenv, None, [fn, ftypes, stypes, None, sym("sound"), funs])

# Verifies an expression evaluates to a tagged fixnum in a GPR during `$f64` ABI checking.
def xa_o2_f64abi_fixexpr_p(expr, kenv, tenv, ftypes, stypes, funs, fn):
    if (numberp(expr) and al_truthy(xa_fixnum_fits(expr))):
        return True
    elif symbolp(expr):
        nm = str(expr)
        return (al_equal(tail(xa_avl_get(nm, kenv)), sym("gpr")) and al_equal(tail(xa_avl_get(nm, tenv)), 1))
    else:
        return al_equal(xa_o2_f64abi_expr_typ(expr, tenv, ftypes, stypes, funs, fn), 1)

# Verifies a GPR argument expression matches a `$f64` callee's non-`f64` parameter type.
def xa_o2_f64abi_gpr_arg_ok_p(arg, pt, kenv, tenv, ftypes, stypes, funs, fn):
    if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
        return True
    elif al_equal(pt, 1):
        return xa_o2_f64abi_fixexpr_p(arg, kenv, tenv, ftypes, stypes, funs, fn)
    else:
        at = xa_o2_f64abi_expr_typ(arg, tenv, ftypes, stypes, funs, fn)
        if al_equal(pt, "vec"):
            return (
                True
                if al_equal(at, "vec")
                else (
                    al_bool((not (xa_typ_stypes_rec(at, stypes) is None)))
                    if al_truthy(xa_typ_is_struct_p(at))
                    else None
                )
            )
        elif al_equal(pt, "list"):
            return (
                al_equal(at, "list") or
                (
                    al_equal(at, "pair") or
                    (
                        al_bool((arg is None)) or
                        (
                            pairp(arg) and
                            (symbolp(head(arg)) and (al_equal(str(head(arg)), "quote") and al_bool((nth(1, arg) is None))))
                        )
                    )
                )
            )
        else:
            return al_equal(at, pt)

# Pushes a list of subexpressions onto the `$f64` ABI check worklist without native recursion.
def xa_o2_f64abi_push_exprs(xs, stk):
    if (xs is None):
        return stk
    else:
        return xa_o2_f64abi_push_exprs(tail(xs), cons(head(xs), stk))

# Explicit-stack verifier confirming every queued expression evaluates to an unboxed `f64` under `$f64` ABI rules.
def xa_o2_f64abi_all_f64_loop(stk, kenv, tenv, ftypes, stypes, funs, fn, curset):
    if (stk is None):
        return True
    else:
        expr = head(stk)
        rem = tail(stk)
        if symbolp(expr):
            if al_eq(tail(xa_avl_get(str(expr), kenv)), sym("f64")):
                return xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset)
            else:
                return None
        elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hn = str(head(expr))
            args = tail(expr)
            argc = xa_list_len(args)
            if (not (xa_sb_has_p(hn, kenv) is None)):
                return None
            elif (al_equal(hn, "progn") or al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "cond")):
                if al_equal(xa_o2_f64abi_expr_typ(expr, tenv, ftypes, stypes, funs, fn), "f64"):
                    return xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset)
                else:
                    return None
            elif (al_equal(hn, "if") and al_equal(argc, 3)):
                return xa_o2_f64abi_all_f64_loop(xa_o2_f64abi_push_exprs(tail(args), rem), kenv, tenv, ftypes, stypes, funs, fn, curset)
            else:
                frec = xa_sb_get_val(hn, funs)
                if (not (frec is None)):
                    if (al_equal(argc, nth(1, frec)) and
                        (al_truthy(xa_sb_has_p(hn, curset)) or
                            (not (xa_o2_f64abi_raw_acc_fn_info(hn, funs, ftypes, stypes) is None)))):
                        return xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset)
                    else:
                        return None
                elif ((argc >= 2) and
                    (al_equal(hn, "+") or al_equal(hn, "-") or al_equal(hn, "*") or al_equal(hn, "/"))):
                    return xa_o2_f64abi_all_f64_loop(xa_o2_f64abi_push_exprs(args, rem), kenv, tenv, ftypes, stypes, funs, fn, curset)
                elif ((al_equal(argc, 1) and (al_equal(hn, "f64") or al_equal(hn, "f64sqrt"))) or
                    (al_equal(argc, 2) and
                        (al_equal(hn, "f64+") or al_equal(hn, "f64-") or al_equal(hn, "f64*") or al_equal(hn, "f64/"))) or
                    (al_equal(argc, 2) and
                        al_equal(hn, "__xa_raw_f64_ref") and
                        numberp(nth(1, args)) and
                        (nth(1, args) >= 1) and
                        (nth(1, args) <= xa_o2_f64abi_st_raw_f64_nf(xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn), stypes))) or
                    (al_equal(argc, 2) and
                        (al_equal(hn, "f64-vec-ref") or al_equal(hn, "at")) and
                        al_equal(xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn), "f64-vec")) or
                    (al_equal(argc, 2) and
                        al_truthy(xa_word_f64load_p(hn)) and
                        al_equal(xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn), "str"))):
                    return xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset)
                else:
                    return None

# Verifies every expression in an argument list evaluates to an unboxed `f64` under `$f64` ABI rules.
def xa_o2_f64abi_all_f64_p(args, kenv, tenv, ftypes, stypes, funs, fn, curset):
    return xa_o2_f64abi_all_f64_loop(args, kenv, tenv, ftypes, stypes, funs, fn, curset)

# Verifies a vector or struct type is boxed (not a raw-f64/raw-i64 struct) so `vec-ref`/`at` stays
# allocation-free in `$f64` bodies.
def xa_o2_f64abi_nonraw_vec_p(at, stypes, hasraw):
    if al_equal(at, "vec"):
        return al_bool((hasraw is None))
    elif (stringp(at) and al_truthy(xa_typ_is_struct_p(at))):
        if al_truthy(xa_typ_stypes_generic_p(at, stypes)):
            return True
        else:
            rec = xa_typ_stypes_rec(at, stypes)
            if (rec is None):
                return None
            else:
                nf = head(rec)
                if (nf < 0):
                    return True
                else:
                    return al_bool((not ((nf >= 1) and
                        (nf <= 6) and
                        (al_truthy(xa_typ_all_f64_fields_p(tail(rec))) or al_truthy(xa_typ_all_i64_fields_p(tail(rec)))))))
    else:
        return None

# Decides whether an expression produces an unboxed `f64` (`xmm`) value under the `$f64` ABI rules.
def xa_o2_f64abi_is_f64_expr_p(expr, kenv, tenv, ftypes, stypes, funs, fn, curset):
    return xa_o2_f64abi_all_f64_loop([expr], kenv, tenv, ftypes, stypes, funs, fn, curset)

# Builtins that execute strictly in GPRs without boxing or clobbering `$f64` dual-entry invariants.
def xa_o2_f64abi_gpr_bi_p(hn, args, argc, kenv, tenv, ftypes, stypes, funs, fn, hasraw):
    if al_equal(argc, 1):
        return xa_str_in(
            hn,
            "fx-",
            "not",
            "null",
            "car",
            "cdr",
            "pairp",
            "symbolp",
            "stringp",
            "numberp",
            "vecp",
            "__xa_plain_vec_p",
            "mapp",
            "slicep",
            "f64p",
            "i64-vecp",
            "f64-vecp",
            "f32-vecp",
            "i32-vecp",
            "u8-vecp",
            "string-length",
            "vec-len",
            "f64-vec-len",
            "i64-vec-len",
            "f32-vec-len",
            "i32-vec-len",
            "u8-vec-len",
            "u8-vec-sum",
            "slice-len",
            "len"
        )
    elif al_equal(argc, 2):
        return al_or(
            xa_word_pure2_p(hn),
            lambda: al_or(
                xa_str_in(
                    hn,
                    "fx+",
                    "fx-",
                    "fx*",
                    "fx/",
                    "fxmod",
                    "fxand",
                    "fxor",
                    "fxxor",
                    "fxshl",
                    "fxshr",
                    "fx<",
                    "fx>",
                    "fx<=",
                    "fx>=",
                    "fx=",
                    "eq",
                    "u8-vec-ref",
                    "i32-vec-ref",
                    "char-code-at",
                    "byte"
                ),
                lambda: al_or(
                    (
                        (
                            lambda at:
                                xa_o2_f64abi_nonraw_vec_p(at, stypes, hasraw)
                        )(xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn))
                        if al_equal(hn, "vec-ref")
                        else None
                    ),
                    lambda: (
                        (
                            lambda at:
                                al_or(
                                    xa_str_in(at, "u8-vec", "i32-vec", "str", "slice", "list", "pair"),
                                    lambda: xa_o2_f64abi_nonraw_vec_p(at, stypes, hasraw)
                                )
                        )(xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn))
                        if al_equal(hn, "at")
                        else None
                    )
                )
            )
        )
    else:
        return (al_equal(argc, 3) and al_equal(hn, "u8-vec-find"))

# Pushes expressions with uniform demand (`f64`/`gpr`/`cond`/`stmt`) onto the `$f64` ABI body checker stack.
def xa_o2_f64abi_push_all(xs, dem, tail_2, kenv, tenv, stk):
    if (xs is None):
        return stk
    else:
        return xa_o2_f64abi_push_all(tail(xs), dem, tail_2, kenv, tenv, cons([head(xs), dem, tail_2, kenv, tenv], stk))

# Pushes a sequence onto the `$f64` ABI stack, demanding `stmt` for intermediate forms and `dem` for the final form.
def xa_o2_f64abi_push_seq(xs, dem, tail_2, kenv, tenv, stk):
    if (xs is None):
        return stk
    elif (tail(xs) is None):
        return cons([head(xs), dem, tail_2, kenv, tenv], stk)
    else:
        return xa_o2_f64abi_push_seq(tail(xs), dem, tail_2, kenv, tenv, cons([head(xs), sym("stmt"), None, kenv, tenv], stk))

# Pushes `and`/`or` operands onto the `$f64` ABI stack with `cond` demand on prefix tests.
def xa_o2_f64abi_push_andor(xs, dem, kenv, tenv, stk):
    if (xs is None):
        return stk
    elif (tail(xs) is None):
        return cons([head(xs), dem, None, kenv, tenv], stk)
    else:
        return xa_o2_f64abi_push_andor(tail(xs), dem, kenv, tenv, cons([head(xs), sym("cond"), None, kenv, tenv], stk))

# Validates `cond` clauses for `$f64` ABI, requiring an unconditional default clause when `dem` is `f64`.
def xa_o2_f64abi_push_cond(cls, dem, tail_2, kenv, tenv, stk, hasdef):
    if (cls is None):
        if (al_eq(dem, sym("f64")) and (hasdef is None)):
            return None
        else:
            return cons(True, stk)
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
            return None
        else:
            isdef = xa_cond_is_default_p(head(cl), xa_avl_get("t", kenv))
            s1 = xa_o2_f64abi_push_seq(tail(cl), dem, tail_2, kenv, tenv, stk)
            s2 = (s1 if al_truthy(isdef) else cons([head(cl), sym("cond"), None, kenv, tenv], s1))
            return xa_o2_f64abi_push_cond(tail(cls), dem, tail_2, kenv, tenv, s2, (hasdef if al_truthy(hasdef) else (al_bool((tail(cls) is None)) if al_truthy(isdef) else None)))

# Classifies parallel `let` bindings into `f64` vs `gpr` register classes and queues their RHSs for `$f64`
# ABI checking.
def xa_o2_f64abi_bind_let(bnds, okv, otenv, ckv, ctenv, stk, ftypes, stypes, funs, fn, curset):
    if (bnds is None):
        return [ckv, ctenv, stk]
    else:
        b = head(bnds)
        if ((pairp(b) is None) or
            (symbolp(head(b)) is None) or
            (pairp(tail(b)) is None) or
            (not (tail(tail(b)) is None))):
            return None
        else:
            vnm = str(head(b))
            if (al_equal(vnm, "nil") or al_equal(vnm, "t")):
                return None
            else:
                rhs = nth(1, b)
                isf = xa_o2_f64abi_is_f64_expr_p(rhs, okv, otenv, ftypes, stypes, funs, fn, curset)
                rdem = (sym("f64") if al_truthy(isf) else sym("gpr"))
                rt = ("f64" if al_truthy(isf) else xa_o2_f64abi_expr_typ(rhs, otenv, ftypes, stypes, funs, fn))
                return xa_o2_f64abi_bind_let(tail(bnds), okv, otenv, xa_avl_put(vnm, rdem, ckv), xa_avl_put(vnm, rt, ctenv), cons([rhs, rdem, None, okv, otenv], stk), ftypes, stypes, funs, fn, curset)

# Sequentially classifies `let*` bindings into `f64` vs `gpr` register classes and queues their RHSs.
def xa_o2_f64abi_bind_letstar(bnds, ckv, ctenv, stk, ftypes, stypes, funs, fn, curset):
    if (bnds is None):
        return [ckv, ctenv, stk]
    else:
        b = head(bnds)
        if ((pairp(b) is None) or
            (symbolp(head(b)) is None) or
            (pairp(tail(b)) is None) or
            (not (tail(tail(b)) is None))):
            return None
        else:
            vnm = str(head(b))
            if (al_equal(vnm, "nil") or al_equal(vnm, "t")):
                return None
            else:
                rhs = nth(1, b)
                isf = xa_o2_f64abi_is_f64_expr_p(rhs, ckv, ctenv, ftypes, stypes, funs, fn, curset)
                rdem = (sym("f64") if al_truthy(isf) else sym("gpr"))
                rt = ("f64" if al_truthy(isf) else xa_o2_f64abi_expr_typ(rhs, ctenv, ftypes, stypes, funs, fn))
                return xa_o2_f64abi_bind_letstar(tail(bnds), xa_avl_put(vnm, rdem, ckv), xa_avl_put(vnm, rt, ctenv), cons([rhs, rdem, None, ckv, ctenv], stk), ftypes, stypes, funs, fn, curset)

# Validates and queues arguments to a `$f64` ABI callee, demanding `f64` or type-checked `gpr` per parameter.
def xa_o2_f64abi_push_call_args(args, ptypes, kenv, tenv, stk, ftypes, stypes, funs, fn):
    if (args is None):
        return cons(True, stk)
    else:
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        if al_equal(pt, "f64"):
            return xa_o2_f64abi_push_call_args(tail(args), rpt, kenv, tenv, cons([head(args), sym("f64"), None, kenv, tenv], stk), ftypes, stypes, funs, fn)
        elif al_truthy(xa_o2_f64abi_gpr_arg_ok_p(head(args), pt, kenv, tenv, ftypes, stypes, funs, fn)):
            return xa_o2_f64abi_push_call_args(tail(args), rpt, kenv, tenv, cons([head(args), sym("gpr"), None, kenv, tenv], stk), ftypes, stypes, funs, fn)
        else:
            return None

# Dispatches `-O2` `$f64` ABI call-step handling when the callee demands `f64` (no funs entry): recognizes
# `f64sqrt`/`f64`/`f64[+-*/]`/polymorphic arith/`__xa_raw_f64_ref`/`f64-vec-ref`/`at` on `f64-vec`. Returns
# `(_ . nstk)` to continue, or nil to fail.
def xa_o2_f64abi_step_call_f64(hn, args, argc, rem, kenv, tenv, ftypes, stypes, funs, fn, curset):
    if (al_equal(argc, 1) and al_equal(hn, "f64sqrt")):
        return cons(sym("ok"), cons([head(args), sym("f64"), None, kenv, tenv], rem))
    elif (al_equal(argc, 1) and al_equal(hn, "f64")):
        if al_truthy(xa_o2_f64abi_is_f64_expr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn, curset)):
            return cons(sym("ok"), cons([head(args), sym("f64"), None, kenv, tenv], rem))
        elif al_truthy(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn)):
            return cons(sym("ok"), cons([head(args), sym("gpr"), None, kenv, tenv], rem))
        else:
            return None
    elif (al_equal(argc, 2) and
        (al_equal(hn, "f64+") or al_equal(hn, "f64-") or al_equal(hn, "f64*") or al_equal(hn, "f64/"))):
        return cons(
            sym("ok"),
            cons(
                [head(args), sym("f64"), None, kenv, tenv],
                cons([nth(1, args), sym("f64"), None, kenv, tenv], rem)
            )
        )
    elif ((argc >= 2) and
        (al_equal(hn, "+") or al_equal(hn, "-") or al_equal(hn, "*") or al_equal(hn, "/"))):
        if (al_equal(argc, 2) or al_equal(hn, "+") or al_equal(hn, "*")):
            return cons(sym("ok"), xa_o2_f64abi_push_all(args, sym("f64"), None, kenv, tenv, rem))
        else:
            return None
    elif (al_equal(argc, 2) and al_equal(hn, "__xa_raw_f64_ref")):
        ci = nth(1, args)
        if (numberp(ci) and (ci >= 1) and (ci <= 6)):
            at = xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn)
            if (stringp(at) and (xa_o2_f64abi_st_raw_f64_nf(at, stypes) >= ci)):
                return cons(sym("ok"), cons([head(args), sym("gpr"), None, kenv, tenv], rem))
            else:
                return None
        else:
            return None
    elif (al_equal(argc, 2) and
        (al_equal(hn, "f64-vec-ref") or
            (al_equal(hn, "at") and
                al_equal(xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn), "f64-vec"))) and
        al_equal(xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn), "f64-vec") and
        al_truthy(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn))):
        return cons(
            sym("ok"),
            cons(
                [head(args), sym("gpr"), None, kenv, tenv],
                cons([nth(1, args), sym("gpr"), None, kenv, tenv], rem)
            )
        )
    elif (al_equal(argc, 2) and
        al_truthy(xa_word_f64load_p(hn)) and
        al_equal(xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn), "str") and
        al_truthy(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn))):
        return cons(
            sym("ok"),
            cons(
                [head(args), sym("gpr"), None, kenv, tenv],
                cons([nth(1, args), sym("gpr"), None, kenv, tenv], rem)
            )
        )
    else:
        return None

# Dispatches `-O2` `$f64` ABI call-step handling when the callee has no funs entry and the demand is not
# `f64`: covers polymorphic numeric/boolean comparisons and non-allocating GPR builtins. Returns
# `(_ . nstk)` to continue, or nil to fail.
def xa_o2_f64abi_step_call_gpr(hn, args, argc, rem, kenv, tenv, ftypes, stypes, funs, fn, curset, hasraw):
    if (al_equal(argc, 2) and (al_equal(hn, "f64<") or al_equal(hn, "f64>") or al_equal(hn, "f64="))):
        return cons(
            sym("ok"),
            cons(
                [head(args), sym("f64"), None, kenv, tenv],
                cons([nth(1, args), sym("f64"), None, kenv, tenv], rem)
            )
        )
    elif (al_equal(argc, 2) and (al_equal(hn, "<") or al_equal(hn, ">") or al_equal(hn, "="))):
        if (al_truthy(xa_o2_f64abi_is_f64_expr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn, curset)) and
            al_truthy(xa_o2_f64abi_is_f64_expr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn, curset))):
            return cons(
                sym("ok"),
                cons(
                    [head(args), sym("f64"), None, kenv, tenv],
                    cons([nth(1, args), sym("f64"), None, kenv, tenv], rem)
                )
            )
        elif (al_truthy(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn)) and
            al_truthy(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn))):
            return cons(
                sym("ok"),
                cons(
                    [head(args), sym("gpr"), None, kenv, tenv],
                    cons([nth(1, args), sym("gpr"), None, kenv, tenv], rem)
                )
            )
        else:
            return None
    elif (al_equal(argc, 2) and (al_equal(hn, "<=") or al_equal(hn, ">="))):
        if (al_truthy(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn)) and
            al_truthy(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn))):
            return cons(
                sym("ok"),
                cons(
                    [head(args), sym("gpr"), None, kenv, tenv],
                    cons([nth(1, args), sym("gpr"), None, kenv, tenv], rem)
                )
            )
        else:
            return None
    elif al_truthy(xa_o2_f64abi_gpr_bi_p(hn, args, argc, kenv, tenv, ftypes, stypes, funs, fn, hasraw)):
        return cons(sym("ok"), xa_o2_f64abi_push_all(args, sym("gpr"), None, kenv, tenv, rem))
    else:
        return None

# Explicit-stack verifier confirming a function body can execute completely unboxed under the `$f64`
# dual-entry calling convention.
def xa_o2_f64abi_body_loop(stk, fn, arity, ftypes, stypes, funs, curset, hasraw):
    if (stk is None):
        return True
    else:
        it = head(stk)
        rem = tail(stk)
        expr = nth(0, it)
        dem = nth(1, it)
        tail_2 = nth(2, it)
        kenv = nth(3, it)
        tenv = nth(4, it)
        if ((expr is None) or al_eq(expr, True)):
            if al_eq(dem, sym("f64")):
                return None
            else:
                return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
        elif numberp(expr):
            if ((not al_eq(dem, sym("f64"))) and al_truthy(xa_fixnum_fits(expr))):
                return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
            else:
                return None
        elif symbolp(expr):
            nm = str(expr)
            khit = xa_avl_get(nm, kenv)
            if (khit is None):
                if ((not al_eq(dem, sym("f64"))) and (al_equal(nm, "t") or al_equal(nm, "nil"))):
                    return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
                else:
                    return None
            else:
                kd = tail(khit)
                if al_eq(kd, sym("f64")):
                    if (al_eq(dem, sym("f64")) or al_eq(dem, sym("stmt"))):
                        return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
                    else:
                        return None
                elif al_eq(dem, sym("f64")):
                    return None
                else:
                    return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
        elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hn = str(head(expr))
            args = tail(expr)
            argc = xa_list_len(args)
            if al_equal(hn, "quote"):
                if al_eq(dem, sym("f64")):
                    return None
                else:
                    qv = head(args)
                    if ((qv is None) or symbolp(qv) or (numberp(qv) and al_truthy(xa_fixnum_fits(qv)))):
                        return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
                    else:
                        return None
            elif al_equal(hn, "if"):
                if (al_eq(dem, sym("f64")) and (not al_equal(argc, 3))):
                    return None
                elif ((argc < 2) or (argc > 3)):
                    return None
                else:
                    s1 = (cons([nth(2, args), dem, tail_2, kenv, tenv], rem) if al_equal(argc, 3) else rem)
                    s2 = cons([nth(1, args), dem, tail_2, kenv, tenv], s1)
                    s3 = cons([head(args), sym("cond"), None, kenv, tenv], s2)
                    return xa_o2_f64abi_body_loop(s3, fn, arity, ftypes, stypes, funs, curset, hasraw)
            elif al_equal(hn, "progn"):
                if (args is None):
                    if al_eq(dem, sym("f64")):
                        return None
                    else:
                        return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
                else:
                    return xa_o2_f64abi_body_loop(xa_o2_f64abi_push_seq(args, dem, tail_2, kenv, tenv, rem), fn, arity, ftypes, stypes, funs, curset, hasraw)
            elif (al_equal(hn, "and") or al_equal(hn, "or")):
                if al_eq(dem, sym("f64")):
                    return None
                else:
                    ad = (sym("cond") if al_eq(dem, sym("stmt")) else dem)
                    return xa_o2_f64abi_body_loop(xa_o2_f64abi_push_andor(args, ad, kenv, tenv, rem), fn, arity, ftypes, stypes, funs, curset, hasraw)
            elif al_equal(hn, "cond"):
                cr = xa_o2_f64abi_push_cond(args, dem, tail_2, kenv, tenv, rem, None)
                if (cr is None):
                    return None
                else:
                    return xa_o2_f64abi_body_loop(tail(cr), fn, arity, ftypes, stypes, funs, curset, hasraw)
            elif al_equal(hn, "let"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return None
                else:
                    lr = xa_o2_f64abi_bind_let(head(args), kenv, tenv, kenv, tenv, rem, ftypes, stypes, funs, fn, curset)
                    if (lr is None):
                        return None
                    else:
                        return xa_o2_f64abi_body_loop(xa_o2_f64abi_push_seq(tail(args), dem, tail_2, nth(0, lr), nth(1, lr), nth(2, lr)), fn, arity, ftypes, stypes, funs, curset, hasraw)
            elif al_equal(hn, "let*"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return None
                else:
                    lr = xa_o2_f64abi_bind_letstar(head(args), kenv, tenv, rem, ftypes, stypes, funs, fn, curset)
                    if (lr is None):
                        return None
                    else:
                        return xa_o2_f64abi_body_loop(xa_o2_f64abi_push_seq(tail(args), dem, tail_2, nth(0, lr), nth(1, lr), nth(2, lr)), fn, arity, ftypes, stypes, funs, curset, hasraw)
            elif (not (xa_sb_has_p(hn, kenv) is None)):
                return None
            else:
                cfrec = xa_sb_get_val(hn, funs)
                if (not (cfrec is None)):
                    if (not al_equal(argc, nth(1, cfrec))):
                        return None
                    elif (al_truthy(xa_sb_has_p(hn, curset)) and (al_eq(dem, sym("f64")) or al_eq(dem, sym("stmt")))):
                        cfhit = xa_sb_get_val(hn, ftypes)
                        cpt = (None if (cfhit is None) else head(cfhit))
                        pr = xa_o2_f64abi_push_call_args(args, cpt, kenv, tenv, rem, ftypes, stypes, funs, fn)
                        if (pr is None):
                            return None
                        else:
                            return xa_o2_f64abi_body_loop(tail(pr), fn, arity, ftypes, stypes, funs, curset, hasraw)
                    else:
                        rai = xa_o2_f64abi_raw_acc_fn_info(hn, funs, ftypes, stypes)
                        if (al_eq(dem, sym("f64")) and
                            (not (rai is None)) and
                            al_truthy(xa_o2_f64abi_gpr_arg_ok_p(head(args), head(rai), kenv, tenv, ftypes, stypes, funs, fn))):
                            return xa_o2_f64abi_body_loop(cons([head(args), sym("gpr"), None, kenv, tenv], rem), fn, arity, ftypes, stypes, funs, curset, hasraw)
                        else:
                            return None
                elif al_eq(dem, sym("f64")):
                    sr = xa_o2_f64abi_step_call_f64(hn, args, argc, rem, kenv, tenv, ftypes, stypes, funs, fn, curset)
                    if (sr is None):
                        return None
                    else:
                        return xa_o2_f64abi_body_loop(tail(sr), fn, arity, ftypes, stypes, funs, curset, hasraw)
                else:
                    sr = xa_o2_f64abi_step_call_gpr(hn, args, argc, rem, kenv, tenv, ftypes, stypes, funs, fn, curset, hasraw)
                    if (sr is None):
                        return None
                    else:
                        return xa_o2_f64abi_body_loop(tail(sr), fn, arity, ftypes, stypes, funs, curset, hasraw)

# Checks whether a candidate function body satisfies `$f64` dual-entry ABI rules against `curset`.
def xa_o2_f64abi_fn_ok_p(fn, ftypes, stypes, funs, curset, hasraw):
    frec = xa_sb_get_val(fn, funs)
    arity = nth(1, frec)
    params = nth(2, frec)
    body = nth(3, frec)
    fhit = xa_sb_get_val(fn, ftypes)
    ptypes = (None if (fhit is None) else head(fhit))
    ep = xa_o2_f64abi_bind_params(params, ptypes, None, None)
    return xa_o2_f64abi_body_loop(xa_o2_f64abi_push_seq(body, sym("f64"), True, head(ep), tail(ep), None), fn, arity, ftypes, stypes, funs, curset, hasraw)

# Optimistically seeds unmutated, uncaptured `f64`-returning functions (1–6 params, 1–4 `f64` params) for
# `$f64` ABI fixpoint.
def xa_o2_f64abi_seed(names, funs, ftypes, cands, candlist):
    if (names is None):
        return cons(cands, candlist)
    else:
        fn = head(names)
        if al_equal(al_len(fn), 0):
            return xa_o2_f64abi_seed(tail(names), funs, ftypes, cands, candlist)
        else:
            frec = xa_sb_get_val(fn, funs)
            arity = nth(1, frec)
            params = nth(2, frec)
            body = nth(3, frec)
            fhit = xa_sb_get_val(fn, ftypes)
            if (al_equal(head(frec), 0) or
                (body is None) or
                (arity < 1) or
                (arity > 6) or
                (fhit is None) or
                (not al_equal(tail(fhit), "f64"))):
                return xa_o2_f64abi_seed(tail(names), funs, ftypes, cands, candlist)
            elif (xa_o2_f64abi_count_f64(params, head(fhit), None, 0) is None):
                return xa_o2_f64abi_seed(tail(names), funs, ftypes, cands, candlist)
            else:
                mres = xa_analyze_fn_body_with(params, body)
                if ((head(mres) is None) and (nth(1, mres) is None) and (nth(2, mres) is None)):
                    return xa_o2_f64abi_seed(tail(names), funs, ftypes, xa_sb_put(fn, True, cands), cons(fn, candlist))
                else:
                    return xa_o2_f64abi_seed(tail(names), funs, ftypes, cands, candlist)

# Prunes any `$f64` ABI candidate whose body fails verification under the current surviving set.
def xa_o2_f64abi_fixpt_step(todo, ftypes, stypes, funs, curset, hasraw, nextset, nextlist, changed):
    if (todo is None):
        if al_truthy(changed):
            return xa_o2_f64abi_fixpt(nextlist, ftypes, stypes, funs, nextset, hasraw)
        else:
            return curset
    else:
        fn = head(todo)
        if al_truthy(xa_o2_f64abi_fn_ok_p(fn, ftypes, stypes, funs, curset, hasraw)):
            return xa_o2_f64abi_fixpt_step(tail(todo), ftypes, stypes, funs, curset, hasraw, xa_sb_put(fn, True, nextset), cons(fn, nextlist), changed)
        else:
            return xa_o2_f64abi_fixpt_step(tail(todo), ftypes, stypes, funs, curset, hasraw, nextset, nextlist, True)

# Greatest-fixpoint loop converging on the set of functions eligible for unboxed `$f64` cross-call entry points.
def xa_o2_f64abi_fixpt(candlist, ftypes, stypes, funs, curset, hasraw):
    if (candlist is None):
        return None
    else:
        return xa_o2_f64abi_fixpt_step(candlist, ftypes, stypes, funs, curset, hasraw, None, None, None)

# Computes the `$f64` dual-entry ABI table (when whole-program `-O2`, untraced, non-sandbox, no
# contracts/retguard) and stores it in `lintbl` slot 7.
def xa_o2_attach_f64abi(mod):
    if ((xa_cmod_o2_p(mod) is None) or
        (not al_equal(al_len(xa_cmod_xcmobjpfx(mod)), 0)) or
        (not (xa_cmod_xcmprof(mod) is None)) or
        al_truthy(xa_cmod_sandbox_p(mod)) or
        al_truthy((lambda tfn: (None if (tfn is None) else al_bool((al_len(tfn) > 0))))(xa_cmod_trace_fn(mod))) or
        al_truthy(xa_cmod_contracts_p(mod)) or
        (not (xa_cmod_retguard(mod) is None))):
        return mod
    else:
        tt = xa_cmod_typtbl(mod)
        ft = (None if (tt is None) else head(tt))
        st = (None if (tt is None) else head(tail(tt)))
        hasraw = xa_o2_mod_has_raw_struct_p(mod)
        sr = xa_o2_f64abi_seed(xa_cmod_xcmfunord(mod), xa_cmod_xcmfuns(mod), ft, None, None)
        f64t = xa_o2_f64abi_fixpt(tail(sr), ft, st, xa_cmod_xcmfuns(mod), head(sr), hasraw)
        if (f64t is None):
            return mod
        else:
            lt = xa_cmod_lintbl(mod)
            nlt = [
                xa_lintbl_cons(lt),
                xa_lintbl_vec(lt),
                xa_lintbl_map(lt),
                xa_lintbl_rev(lt),
                xa_lintbl_noalloc(lt),
                xa_lintbl_total(lt),
                xa_lintbl_bce(lt),
                f64t
            ]
            return xa_cmod_set_lintbl(mod, nlt)

# Returns the tail (result-producing) expression of a non-empty sequence for multi-value return analysis.
def xa_o2_mv_last_expr(xs):
    if (tail(xs) is None):
        return head(xs)
    else:
        return xa_o2_mv_last_expr(tail(xs))

# Recognizes an unshadowed `t` catch-all test in a `cond` clause.
def xa_cond_is_default_p(test, shadow_t):
    return (al_equal(test, True) and al_bool((shadow_t is None)))

# Recognizes an `else` or `t` default arm head in a `case` form.
def xa_case_is_def_head_p(hd):
    if (symbolp(hd) is None):
        return None
    else:
        nm = str(hd)
        return (al_equal(nm, "else") or al_equal(nm, "t"))

# Queues `cond` clause tail expressions for exact multi-value checking, failing if the final clause lacks a
# `t` default.
def xa_o2_mv_push_cond(cls, curfn, depth, shad, stk):
    if (cls is None):
        return None
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
            return None
        else:
            nstk = cons([xa_o2_mv_last_expr(tail(cl)), curfn, depth, shad], stk)
            if (tail(cls) is None):
                if al_truthy(xa_cond_is_default_p(head(cl), xa_avl_get("t", shad))):
                    return cons(True, nstk)
                else:
                    return None
            else:
                return xa_o2_mv_push_cond(tail(cls), curfn, depth, shad, nstk)

# Queues `case` clause tail expressions for exact multi-value checking, failing if no `else`/`t` default arm exists.
def xa_o2_mv_push_case(cls, hasdef, curfn, depth, shad, stk):
    if (cls is None):
        if al_truthy(hasdef):
            return cons(True, stk)
        else:
            return None
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
            return None
        else:
            isdef = (hasdef if al_truthy(hasdef) else xa_case_is_def_head_p(head(cl)))
            nstk = cons([xa_o2_mv_last_expr(tail(cl)), curfn, depth, shad], stk)
            return xa_o2_mv_push_case(tail(cls), isdef, curfn, depth, shad, nstk)

# Single-value return inference for undeclared callees: true when every tail
# leaf of the (transitively inlined) body yields exactly one value. Forms that
# may return several values (funcall, apply, nonlocal returns, ...) and
# unknown shapes fail closed.
# Forms (`funcall`, `apply`, `catch-return`, `return-val`) treated as opaque/multi-value in single-return inference.
def xa_o2_single_ret_opaque_p(hn):
    bn = xa_bi_name(hn)
    return (
        al_equal(bn, "funcall") or
        (al_equal(bn, "apply") or (al_equal(bn, "catch-return") or al_equal(bn, "return-val")))
    )

# Checks whether a direct or known-fn indirect call in tail position provably returns 1 value using
# declared arity or transitive body inspection with cycle guard.
def xa_o2_single_ret_call_target(hn, check_arity, argc, stk, seen, tables):
    frec = xa_sb_get_val(hn, head(tables))
    declared = xa_sb_get_val(hn, nth(2, tables))
    if (frec is None):
        return (
            (
                xa_o2_single_ret_loop(stk, seen, tables)
                if al_truthy(xa_builtin_info(xa_bi_name(hn)))
                else None
            )
            if (not al_truthy(xa_sb_has_p(string_downcase(hn), nth(1, tables))))
            else None
        )
    elif (not (declared is None)):
        if al_equal(declared, 1):
            return xa_o2_single_ret_loop(stk, seen, tables)
        else:
            return None
    elif (not (xa_sb_has_p(hn, seen) is None)):
        return xa_o2_single_ret_loop(stk, seen, tables)
    elif (((check_arity is None) or al_equal(argc, nth(1, frec))) and pairp(nth(3, frec))):
        return xa_o2_single_ret_loop(cons([xa_o2_mv_last_expr(nth(3, frec)), hn, 0, xa_sym_set_add_list(nth(2, frec), None)], stk), xa_avl_put(hn, True, seen), tables)
    else:
        return None

# Checks whether a direct call in tail position provably returns 1 value using declared arity or transitive
# body inspection with cycle guard.
def xa_o2_single_ret_call(hn, args, stk, seen, tables):
    return xa_o2_single_ret_call_target(hn, True, xa_list_len(args), stk, seen, tables)

# Check every operand that short-circuit evaluation may return.
def xa_o2_single_ret_push(args, curfn, shad, stk):
    if (args is None):
        return stk
    else:
        return xa_o2_single_ret_push(tail(args), curfn, shad, cons([head(args), curfn, 0, shad], stk))

# Explicit-stack verifier proving every tail leaf of an undeclared callee returns exactly one value
# (failing closed on opaque ops).
def xa_o2_single_ret_loop(stk, seen, tables):
    if (stk is None):
        return True
    else:
        item = head(stk)
        rem = tail(stk)
        expr = head(item)
        curfn = nth(1, item)
        shad = nth(3, item)
        if (pairp(expr) is None):
            return xa_o2_single_ret_loop(rem, seen, tables)
        elif (symbolp(head(expr)) is None):
            return None
        else:
            hn = str(head(expr))
            bn = xa_bi_name(hn)
            args = tail(expr)
            if (not (xa_sb_has_p(hn, shad) is None)):
                return None
            elif (al_equal(hn, "quote") or al_equal(hn, "lambda")):
                return xa_o2_single_ret_loop(rem, seen, tables)
            elif al_equal(hn, "values"):
                if al_equal(xa_list_len(args), 1):
                    return xa_o2_single_ret_loop(rem, seen, tables)
                else:
                    return None
            elif al_equal(hn, "__xa_uniq"):
                if pairp(tail(args)):
                    return xa_o2_single_ret_loop(cons([nth(1, args), curfn, 0, shad], rem), seen, tables)
                else:
                    return None
            elif ((al_equal(bn, "funcall") or al_equal(bn, "apply")) and (xa_sb_has_p(hn, head(tables)) is None)):
                if (pairp(args) and
                    symbolp(head(args)) and
                    (not (head(args) is None)) and
                    (not al_eq(head(args), True))):
                    tnm = str(head(args))
                    ta = xa_bi_alias_p(tnm)
                    tb = (xa_bi_name(tnm) if al_truthy(ta) else tnm)
                    if (al_equal(tb, "funcall") or al_equal(tb, "apply")):
                        return None
                    elif ((not al_truthy(ta)) and (not (xa_sb_has_p(tb, shad) is None))):
                        return None
                    elif al_truthy(ta):
                        if (not (xa_builtin_info(tb) is None)):
                            return xa_o2_single_ret_loop(rem, seen, tables)
                        else:
                            return None
                    elif al_truthy(xa_sb_has_p(tb, head(tables))):
                        return xa_o2_single_ret_call_target(tb, None, 0, rem, seen, tables)
                    elif ((not al_truthy(xa_sb_has_p(string_downcase(tb), nth(1, tables)))) and
                        (not (xa_builtin_info(tb) is None))):
                        return xa_o2_single_ret_loop(rem, seen, tables)
                    else:
                        return None
                else:
                    return None
            elif (al_truthy(xa_o2_single_ret_opaque_p(hn)) and (xa_sb_has_p(hn, head(tables)) is None)):
                return None
            elif al_equal(hn, "if"):
                if (pairp(tail(args)) is None):
                    return None
                else:
                    s1 = (cons([nth(2, args), curfn, 0, shad], rem) if pairp(tail(tail(args))) else rem)
                    s2 = cons([nth(1, args), curfn, 0, shad], s1)
                    return xa_o2_single_ret_loop(s2, seen, tables)
            elif (al_equal(hn, "and") or al_equal(hn, "or")):
                return xa_o2_single_ret_loop(xa_o2_single_ret_push(args, curfn, shad, rem), seen, tables)
            elif (al_equal(hn, "progn") or al_equal(hn, "with-arena")):
                if (pairp(args) is None):
                    return xa_o2_single_ret_loop(rem, seen, tables)
                else:
                    return xa_o2_single_ret_loop(cons([xa_o2_mv_last_expr(args), curfn, 0, shad], rem), seen, tables)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return None
                else:
                    nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(head(args), None), shad)
                    return xa_o2_single_ret_loop(cons([xa_o2_mv_last_expr(tail(args)), curfn, 0, nshad], rem), seen, tables)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                    return None
                else:
                    nshad = xa_sym_set_add_list(head(args), shad)
                    return xa_o2_single_ret_loop(cons([xa_o2_mv_last_expr(tail(tail(args))), curfn, 0, nshad], rem), seen, tables)
            elif al_equal(hn, "cond"):
                res = xa_o2_mv_push_cond(args, curfn, 0, shad, rem)
                if (res is None):
                    return None
                else:
                    return xa_o2_single_ret_loop(tail(res), seen, tables)
            elif al_equal(hn, "case"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return None
                else:
                    res = xa_o2_mv_push_case(tail(args), None, curfn, 0, shad, rem)
                    if (res is None):
                        return None
                    else:
                        return xa_o2_single_ret_loop(tail(res), seen, tables)
            elif al_equal(hn, "->>"):
                if (pairp(args) is None):
                    return None
                elif (tail(args) is None):
                    return xa_o2_single_ret_loop(cons([head(args), curfn, 0, shad], rem), seen, tables)
                else:
                    ls = xa_o2_mv_last_expr(tail(args))
                    if symbolp(ls):
                        lhn = str(ls)
                        if ((not (xa_sb_has_p(lhn, shad) is None)) or
                            (al_truthy(xa_o2_single_ret_opaque_p(lhn)) and (xa_sb_has_p(lhn, head(tables)) is None))):
                            return None
                        else:
                            return xa_o2_single_ret_call_target(lhn, None, 0, rem, seen, tables)
                    elif (pairp(ls) and symbolp(head(ls))):
                        lhn = str(head(ls))
                        if ((not (xa_sb_has_p(lhn, shad) is None)) or
                            (al_truthy(xa_o2_single_ret_opaque_p(lhn)) and (xa_sb_has_p(lhn, head(tables)) is None))):
                            return None
                        else:
                            return xa_o2_single_ret_call_target(lhn, None, 0, rem, seen, tables)
                    else:
                        return None
            else:
                return xa_o2_single_ret_call(hn, args, rem, seen, tables)

# Proves a direct call can replace its primary value with a scalar temporary without losing secondary values.
def xa_o2_function_single_ret_p(callee, funs, globs, retcnts):
    declared = xa_sb_get_val(callee, retcnts)
    frec = xa_sb_get_val(callee, funs)
    if al_equal(declared, 1):
        return True
    elif (not (declared is None)):
        return None
    elif ((frec is None) or (pairp(nth(3, frec)) is None)):
        return None
    else:
        return xa_o2_single_ret_loop([[xa_o2_mv_last_expr(nth(3, frec)), callee, 0, xa_sym_set_add_list(nth(2, frec), None)]], xa_avl_put(callee, True, None), [funs, globs, retcnts])

