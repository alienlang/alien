# [Alien pure view (python) | 487 fns, 0 structs | 0 effectful]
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Pushes `case` clause bodies onto the lexical-aware variable-use stack while skipping datum keys.
def xa_euv_push_case(cls, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        return xa_euv_push_case(tail(cls), xa_rev_prepend(tail(cl), stk))

# Checks whether a variable name appears in a binder symbol list (`mv-let`/`lambda`) so shadowing stops search.
def xa_euv_sym_in_list_p(syms, vname):
    if (syms is None):
        return None
    elif al_equal(str(head(syms)), vname):
        return True
    else:
        return xa_euv_sym_in_list_p(tail(syms), vname)

# Checks whether a `let` binding list shadows `vname` in its body.
def xa_euv_bnds_has_p(bnds, vname):
    if (bnds is None):
        return None
    else:
        b = head(bnds)
        if (pairp(b) and al_equal(str(xa_mac_bnd_var(b)), vname)):
            return True
        else:
            return xa_euv_bnds_has_p(tail(bnds), vname)

# Queues `let*` initializer RHSs and body onto the variable-use stack, stopping once a binding shadows `vname`.
def xa_euv_push_letstar(bnds, body, stk, vname):
    if (bnds is None):
        return xa_rev_prepend(body, stk)
    else:
        b = head(bnds)
        s1 = cons(nth(1, b), stk)
        if (pairp(b) and al_equal(str(xa_mac_bnd_var(b)), vname)):
            return s1
        else:
            return xa_euv_push_letstar(tail(bnds), body, s1, vname)

# Lexical-scope-aware explicit-stack scan testing whether `vname` occurs free in any queued expression.
def xa_euv_loop(stk, vname):
    if (stk is None):
        return None
    else:
        expr = head(stk)
        rem = tail(stk)
        if symbolp(expr):
            if al_equal(str(expr), vname):
                return True
            else:
                return xa_euv_loop(rem, vname)
        elif (pairp(expr) is None):
            return xa_euv_loop(rem, vname)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_euv_loop(xa_rev_prepend(expr, rem), vname)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_euv_loop(rem, vname)
                elif al_equal(hn, "let"):
                    bnds = head(args)
                    s1 = xa_push_mc_rhss(bnds, rem)
                    if al_truthy(xa_euv_bnds_has_p(bnds, vname)):
                        return xa_euv_loop(s1, vname)
                    else:
                        return xa_euv_loop(xa_rev_prepend(tail(args), s1), vname)
                elif al_equal(hn, "let*"):
                    return xa_euv_loop(xa_euv_push_letstar(head(args), tail(args), rem, vname), vname)
                elif al_equal(hn, "mv-let"):
                    s1 = cons(nth(1, args), rem)
                    if al_truthy(xa_euv_sym_in_list_p(head(args), vname)):
                        return xa_euv_loop(s1, vname)
                    else:
                        return xa_euv_loop(xa_rev_prepend(tail(tail(args)), s1), vname)
                elif al_equal(hn, "lambda"):
                    if al_truthy(xa_euv_sym_in_list_p(head(args), vname)):
                        return xa_euv_loop(rem, vname)
                    else:
                        return xa_euv_loop(xa_rev_prepend(tail(args), rem), vname)
                elif al_equal(hn, "case"):
                    return xa_euv_loop(cons(head(args), xa_euv_push_case(tail(args), rem)), vname)
                elif al_equal(hn, "cond"):
                    return xa_euv_loop(xa_leaf_cond_push(args, rem), vname)
                elif al_equal(hn, "__xa_setq"):
                    if al_equal(str(head(args)), vname):
                        return True
                    else:
                        return xa_euv_loop(cons(nth(1, args), rem), vname)
                elif al_equal(hn, "__xa_uniq"):
                    return xa_euv_loop((cons(nth(1, args), rem) if pairp(tail(args)) else rem), vname)
                elif (al_equal(hn, "if") or
                    al_equal(hn, "and") or
                    al_equal(hn, "or") or
                    al_equal(hn, "progn") or
                    al_equal(hn, "__xa_while") or
                    al_equal(hn, "catch-return") or
                    al_equal(hn, "return-val") or
                    al_equal(hn, "values") or
                    al_equal(hn, "with-arena")):
                    return xa_euv_loop(xa_rev_prepend(args, rem), vname)
                elif al_equal(hn, vname):
                    return True
                else:
                    return xa_euv_loop(xa_rev_prepend(args, rem), vname)

# Entry point testing whether `vname` is referenced free anywhere in an expression list (respecting shadowing).
def xa_exprs_use_var_p(exprs, vname):
    return xa_euv_loop(exprs, vname)

# Queues `let*` initializers with incrementally extended shadowing sets during parameter-use counting.
def xa_o2_ord_push_letstar(bnds, shad, stk):
    if (bnds is None):
        return cons(shad, stk)
    else:
        b = head(bnds)
        s1 = cons(cons(nth(1, b), shad), stk)
        nshad = (xa_avl_put(str(xa_mac_bnd_var(b)), True, shad) if pairp(b) else shad)
        return xa_o2_ord_push_letstar(tail(bnds), nshad, s1)

# Extracts the ordered list of initializer RHS expressions from a `let` binding list.
def xa_o2_collect_rhss(bnds, acc):
    if (bnds is None):
        return reverse(acc)
    else:
        return xa_o2_collect_rhss(tail(bnds), cons(nth(1, head(bnds)), acc))

# Control-flow and dynamic-call heads (`lambda`, `__xa_setq`, `__xa_while`, `with-arena`, `catch-return`,
# `funcall`) barred from `-O2` inlining.
def xa_o2_inline_banned_head_p(hname):
    if (al_equal(hname, "lambda") or
        al_equal(hname, "__xa_setq") or
        al_equal(hname, "__xa_while") or
        al_equal(hname, "with-arena")):
        return True
    else:
        return (
            al_equal(hname, "catch-return") or
            (al_equal(hname, "return-val") or al_equal(hname, "funcall"))
        )

# Bounded explicit-stack analyzer counting AST nodes (<=95), self-calls, and user calls for `-O2` inline heuristics.
def xa_o2_inline_ast_loop(stk, fname, funs, nodes, selfcnt, ucnt):
    if (nodes > 95):
        return None
    elif (stk is None):
        return [nodes, selfcnt, ucnt]
    else:
        expr = head(stk)
        rem = tail(stk)
        nn = (nodes + 1)
        if (nn > 95):
            return None
        elif symbolp(expr):
            if al_equal(str(expr), fname):
                return None
            else:
                return xa_o2_inline_ast_loop(rem, fname, funs, nn, selfcnt, ucnt)
        elif (pairp(expr) is None):
            return xa_o2_inline_ast_loop(rem, fname, funs, nn, selfcnt, ucnt)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_inline_ast_loop(xa_rev_prepend(expr, rem), fname, funs, nn, selfcnt, ucnt)
            else:
                hname = str(hd)
                if al_equal(hname, fname):
                    return xa_o2_inline_ast_loop(xa_rev_prepend(args, rem), fname, funs, nn, (selfcnt + 1), ucnt)
                elif al_equal(hname, "__xa_vec_lit"):
                    return None
                elif al_equal(hname, "quote"):
                    if al_truthy(xa_inline_compound_quote_p(args)):
                        return None
                    else:
                        return xa_o2_inline_ast_loop(rem, fname, funs, nn, selfcnt, ucnt)
                elif al_truthy(xa_o2_inline_banned_head_p(hname)):
                    return None
                elif (al_equal(hname, "let") or al_equal(hname, "let*")):
                    s1 = xa_push_mc_rhss(head(args), rem)
                    return xa_o2_inline_ast_loop(xa_rev_prepend(tail(args), s1), fname, funs, nn, selfcnt, ucnt)
                elif al_equal(hname, "case"):
                    return xa_o2_inline_ast_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)), fname, funs, nn, selfcnt, ucnt)
                elif al_equal(hname, "mv-let"):
                    return xa_o2_inline_ast_loop(xa_rev_prepend(tail(args), rem), fname, funs, nn, selfcnt, ucnt)
                elif al_equal(hname, "cond"):
                    return xa_o2_inline_ast_loop(xa_leaf_cond_push(args, rem), fname, funs, nn, selfcnt, ucnt)
                else:
                    nuc = (ucnt if (xa_sb_get(hname, funs) is None) else (ucnt + 1))
                    return xa_o2_inline_ast_loop(xa_rev_prepend(args, rem), fname, funs, nn, selfcnt, nuc)

# Increments a function's external (non-self) call-site count in the `-O2` inline cost table.
def xa_o2_cc_inc(nm, cnts):
    hit = xa_sb_get_val(nm, cnts)
    return xa_sb_put(nm, (1 if (hit is None) else (hit + 1)), cnts)

# Reads a function's tallied external call-site count (defaulting to 0).
def xa_o2_cc_get(nm, cnts):
    hit = xa_sb_get_val(nm, cnts)
    if (hit is None):
        return 0
    else:
        return hit

# Explicit-stack call-site counter tallying non-self direct calls to every user function for `-O2` inline budgeting.
def xa_o2_cc_scan(stk, curfn, funs, cnts):
    if (stk is None):
        return cnts
    else:
        expr = head(stk)
        rem = tail(stk)
        if (pairp(expr) is None):
            return xa_o2_cc_scan(rem, curfn, funs, cnts)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_cc_scan(xa_rev_prepend(expr, rem), curfn, funs, cnts)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_cc_scan(rem, curfn, funs, cnts)
                elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                    s1 = xa_push_mc_rhss(head(args), rem)
                    return xa_o2_cc_scan(xa_rev_prepend(tail(args), s1), curfn, funs, cnts)
                elif al_equal(hn, "case"):
                    return xa_o2_cc_scan(cons(head(args), xa_ref_scan_push_case(tail(args), rem)), curfn, funs, cnts)
                elif al_equal(hn, "mv-let"):
                    return xa_o2_cc_scan(xa_rev_prepend(tail(args), rem), curfn, funs, cnts)
                elif al_equal(hn, "cond"):
                    return xa_o2_cc_scan(xa_leaf_cond_push(args, rem), curfn, funs, cnts)
                elif al_equal(hn, "lambda"):
                    return xa_o2_cc_scan(xa_rev_prepend(tail(args), rem), curfn, funs, cnts)
                else:
                    ncnts = (
                        xa_o2_cc_inc(hn, cnts)
                        if ((not al_equal(hn, curfn)) and al_truthy(xa_sb_has_p(hn, funs)))
                        else cnts
                    )
                    return xa_o2_cc_scan(xa_rev_prepend(args, rem), curfn, funs, ncnts)

# Aggregates external call-site counts across all functions in the module.
def xa_o2_cc_defuns(names, funs, cnts):
    if (names is None):
        return cnts
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        ncnts = xa_o2_cc_scan(nth(3, frec), fn, funs, cnts)
        return xa_o2_cc_defuns(tail(names), funs, ncnts)

# Predicate checking whether an AST node is a symbol matching `vname`.
def xa_o2_is_var_p(expr, vname):
    return (symbolp(expr) and al_equal(str(expr), vname))

# Recognizes a 3-argument `(slice s i j)` call and returns its argument list for slice deforestation analysis.
def xa_o2_slice_call_p(expr):
    if (pairp(expr) is None):
        return None
    else:
        hd = head(expr)
        if (symbolp(hd) and al_equal(str(hd), "slice") and al_equal(xa_list_len(tail(expr)), 3)):
            return tail(expr)
        else:
            return None

# Verifies a slice operand is a number or an unmutated, non-global lexical variable safe to sink across code.
def xa_o2_simple_imm_p(x, slname, mset, globs, lex):
    if numberp(x):
        return True
    elif symbolp(x):
        nm = str(x)
        if (al_equal(nm, slname) or al_equal(nm, "t") or al_equal(nm, "nil")):
            return None
        else:
            return (
                al_bool((al_bool((xa_sb_has_p(nm, lex) is None)) is None)) and
                (
                    al_bool((xa_sb_has_p(nm, mset) is None)) and
                    al_bool((xa_sb_has_p(string_downcase(nm), globs) is None))
                )
            )
    else:
        return None

# Extracts the string name of a symbol operand (or nil for numeric immediates) for shadowing checks.
def xa_o2_imm_name(x):
    if symbolp(x):
        return str(x)
    else:
        return None

# Tests whether any of the slice's base string or index variables `(sn in jn)` has been shadowed in `shad`.
def xa_o2_any_shad_p(shad, sn, in_, jn):
    if (al_truthy(sn) and (not (xa_sb_has_p(sn, shad) is None))):
        return True
    elif (al_truthy(in_) and (not (xa_sb_has_p(in_, shad) is None))):
        return True
    else:
        return (al_bool((not (xa_sb_has_p(jn, shad) is None))) if al_truthy(jn) else None)

# Adds one newly bound variable name to both the immediate-shadow and op-shadow sets of slice escape analysis.
def xa_o2_sc_add_one(nm, shads):
    return cons(xa_avl_put(nm, True, head(shads)), xa_avl_put(nm, True, tail(shads)))

# Adds a list of bound variable symbols to both shadow sets of slice escape analysis.
def xa_o2_sc_add_list(syms, shads):
    return cons(xa_sym_set_add_list(syms, head(shads)), xa_sym_set_add_list(syms, tail(shads)))

# Verifies all elements of a binder list are bare symbols before slice escape traversal.
def xa_o2_sc_all_syms_p(xs):
    if (xs is None):
        return True
    elif symbolp(head(xs)):
        return xa_o2_sc_all_syms_p(tail(xs))
    else:
        return None

# Verifies every `let` binding pair is well-formed with a symbol binder during slice escape analysis.
def xa_o2_sc_let_bnds_ok_p(bnds):
    if (bnds is None):
        return True
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b)) and symbolp(xa_mac_bnd_var(b))):
            return xa_o2_sc_let_bnds_ok_p(tail(bnds))
        else:
            return None

# Sequentially combines two `(escape-count . must-check-mode)` results, rejecting if escaping uses exceed 1.
def xa_o2_sc_seq_comb(r1, r2):
    if ((r1 is None) or (r2 is None)):
        return None
    else:
        cnt = (head(r1) + head(r2))
        if (cnt > 1):
            return None
        else:
            m1 = tail(r1)
            return cons(cnt, (2 if al_equal(m1, 2) else (tail(r2) if al_equal(m1, 1) else 0)))

# Branch-joins two slice escape results taking max escape count and min must-check guarantee (`0`=may-skip,
# `1`=not-checked, `2`=must-check).
def xa_o2_sc_br_comb(r1, r2):
    if ((r1 is None) or (r2 is None)):
        return None
    else:
        c1 = head(r1)
        c2 = head(r2)
        m1 = tail(r1)
        m2 = tail(r2)
        return cons((c1 if (c1 > c2) else c2), (m1 if (m1 < m2) else m2))

# Evaluates a sequence of subexpressions in slice escape analysis, downgrading must-check mode on non-trap-free calls.
def xa_o2_sc_seq(xs, acc, shads, in_lam, is_call, is_tf, kstk, slname, sn, in_, jn):
    if (xs is None):
        res = (
            cons(
                head(acc),
                (2 if al_equal(tail(acc), 2) else (1 if (al_equal(tail(acc), 1) and al_truthy(is_tf)) else 0))
            )
            if al_truthy(is_call)
            else acc
        )
        return xa_o2_sc_cont(res, kstk, slname, sn, in_, jn)
    else:
        return xa_o2_sc_eval(head(xs), shads, in_lam, cons([0, acc, tail(xs), shads, in_lam, is_call, is_tf], kstk), slname, sn, in_, jn)

# Slice escape analysis dispatcher for `cond`, tracking default-clause presence to preserve must-check soundness.
def xa_o2_sc_cond(cls, shads, in_lam, kstk, slname, sn, in_, jn):
    if (cls is None):
        return xa_o2_sc_cont(cons(0, 1), kstk, slname, sn, in_, jn)
    else:
        cl0 = head(cls)
        if (pairp(cl0) is None):
            return None
        else:
            isdef = (xa_cond_is_default_p(head(cl0), xa_avl_get("t", tail(shads))) if (tail(cls) is None) else None)
            return xa_o2_sc_eval(head(cl0), shads, in_lam, cons([7, tail(cl0), tail(cls), isdef, shads, in_lam], kstk), slname, sn, in_, jn)

# Joins slice escape results across `case` arms, combining with `(0 . 1)` when no default arm guarantees coverage.
def xa_o2_sc_case_cls(cls, acc, hasdef, shads, in_lam, kstk, slname, sn, in_, jn):
    if (cls is None):
        res = (cons(0, 1) if (acc is None) else (acc if al_truthy(hasdef) else xa_o2_sc_br_comb(acc, cons(0, 1))))
        return xa_o2_sc_cont(res, kstk, slname, sn, in_, jn)
    else:
        cl0 = head(cls)
        if ((pairp(cl0) is None) or (pairp(tail(cl0)) is None)):
            return None
        else:
            nd = (hasdef if al_truthy(hasdef) else xa_case_is_def_head_p(head(cl0)))
            return xa_o2_sc_seq(tail(cl0), cons(0, 1), shads, in_lam, None, None, cons([10, acc, tail(cls), nd, shads, in_lam], kstk), slname, sn, in_, jn)

# Threads sequential binding shadowing and escape counts across `let*` bindings and body during slice analysis.
def xa_o2_sc_letstar(acc, bnds, body, shads, in_lam, kstk, slname, sn, in_, jn):
    if (bnds is None):
        return xa_o2_sc_seq(body, cons(0, 1), shads, in_lam, None, None, cons([4, acc], kstk), slname, sn, in_, jn)
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (pairp(tail(b0)) is None) or (symbolp(xa_mac_bnd_var(b0)) is None)):
            return None
        else:
            nshads = xa_o2_sc_add_one(str(xa_mac_bnd_var(b0)), shads)
            return xa_o2_sc_eval(nth(1, b0), shads, in_lam, cons([11, acc, tail(bnds), body, nshads, in_lam], kstk), slname, sn, in_, jn)

# Recognizes deforestable slice consumers (`slice-to-symbol`, `slice-to-string`, `sym`, `str`,
# `map-get`/`get` key, `slice-eq`).
def xa_o2_sc_consumer_p(hn, args, slname, imm_shad, op_shad):
    if ((not (xa_o2_shadowed_p(hn, op_shad) is None)) or (not (xa_sb_has_p(slname, imm_shad) is None))):
        return None
    else:
        argc = xa_list_len(args)
        if (al_equal(argc, 1) and
            (al_equal(hn, "slice-to-symbol") or
                al_equal(hn, "slice-to-string") or
                al_equal(hn, "sym") or
                al_equal(hn, "str"))):
            return xa_o2_is_var_p(head(args), slname)
        elif (al_equal(argc, 2) and (al_equal(hn, "map-get") or al_equal(hn, "get"))):
            return xa_o2_is_var_p(nth(1, args), slname)
        elif (al_equal(argc, 2) and al_equal(hn, "slice-eq")):
            return al_or(xa_o2_is_var_p(head(args), slname), lambda: xa_o2_is_var_p(nth(1, args), slname))
        else:
            return None

# Analyzes a deforestable slice consumer, ensuring `sn`/`in`/`jn` are unshadowed and marking guaranteed
# bounds-check (`mode=2`).
def xa_o2_sc_consumer(hn, args, shads, in_lam, kstk, slname, sn, in_, jn):
    imm_shad = head(shads)
    if (al_truthy(in_lam) or al_truthy(xa_o2_any_shad_p(imm_shad, sn, in_, jn))):
        return None
    elif (al_equal(hn, "slice-to-symbol") or
        al_equal(hn, "slice-to-string") or
        al_equal(hn, "sym") or
        al_equal(hn, "str")):
        return xa_o2_sc_cont(cons(0, 2), kstk, slname, sn, in_, jn)
    elif (al_equal(hn, "map-get") or al_equal(hn, "get")):
        return xa_o2_sc_eval(head(args), shads, in_lam, cons([12], kstk), slname, sn, in_, jn)
    elif al_truthy(xa_o2_is_var_p(head(args), slname)):
        return xa_o2_sc_eval(nth(1, args), shads, in_lam, cons([12], kstk), slname, sn, in_, jn)
    else:
        return xa_o2_sc_eval(head(args), shads, in_lam, cons([12], kstk), slname, sn, in_, jn)

# Explicit-stack slice escape analyzer determining whether a `(slice s i j)` binding can be deforested or
# sunk to <=1 escaping use.
def xa_o2_sc_eval(expr, shads, in_lam, kstk, slname, sn, in_, jn):
    imm_shad = head(shads)
    op_shad = tail(shads)
    if symbolp(expr):
        if (al_equal(str(expr), slname) and (xa_sb_has_p(slname, imm_shad) is None)):
            if (al_truthy(in_lam) or
                al_truthy(xa_o2_any_shad_p(imm_shad, sn, in_, jn)) or
                (not (xa_o2_shadowed_p("slice", op_shad) is None))):
                return None
            else:
                return xa_o2_sc_cont(cons(1, 2), kstk, slname, sn, in_, jn)
        else:
            return xa_o2_sc_cont(cons(0, 1), kstk, slname, sn, in_, jn)
    elif (pairp(expr) is None):
        return xa_o2_sc_cont(cons(0, 1), kstk, slname, sn, in_, jn)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_o2_sc_seq(expr, cons(0, 1), shads, in_lam, True, None, kstk, slname, sn, in_, jn)
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_o2_sc_cont(cons(0, 1), kstk, slname, sn, in_, jn)
            elif (al_equal(hn, slname) and (xa_sb_has_p(slname, imm_shad) is None)):
                return None
            elif al_truthy(xa_o2_sc_consumer_p(hn, args, slname, imm_shad, op_shad)):
                return xa_o2_sc_consumer(hn, args, shads, in_lam, kstk, slname, sn, in_, jn)
            else:
                return xa_o2_sc_form(hn, args, shads, in_lam, kstk, slname, sn, in_, jn)

# Special-form dispatcher for `-O2` slice escape analysis across branches, `let*`, `mv-let`, `lambda`, and calls.
def xa_o2_sc_form(hn, args, shads, in_lam, kstk, slname, sn, in_, jn):
    imm_shad = head(shads)
    op_shad = tail(shads)
    if al_equal(hn, "if"):
        argc = xa_list_len(args)
        if al_equal(argc, 2):
            return xa_o2_sc_eval(head(args), shads, in_lam, cons([1, nth(1, args), None, None, shads, in_lam], kstk), slname, sn, in_, jn)
        elif al_equal(argc, 3):
            return xa_o2_sc_eval(head(args), shads, in_lam, cons([1, nth(1, args), nth(2, args), True, shads, in_lam], kstk), slname, sn, in_, jn)
        else:
            return None
    elif al_equal(hn, "progn"):
        return xa_o2_sc_seq(args, cons(0, 1), shads, in_lam, None, None, kstk, slname, sn, in_, jn)
    elif (al_equal(hn, "and") or al_equal(hn, "or")):
        if (args is None):
            return xa_o2_sc_cont(cons(0, 1), kstk, slname, sn, in_, jn)
        elif (tail(args) is None):
            return xa_o2_sc_eval(head(args), shads, in_lam, kstk, slname, sn, in_, jn)
        else:
            return xa_o2_sc_eval(head(args), shads, in_lam, cons([6, cons(string_to_symbol(hn), tail(args)), shads, in_lam], kstk), slname, sn, in_, jn)
    elif al_equal(hn, "cond"):
        return xa_o2_sc_cond(args, shads, in_lam, kstk, slname, sn, in_, jn)
    elif al_equal(hn, "case"):
        if ((pairp(args) is None) or (pairp(tail(args)) is None)):
            return None
        else:
            return xa_o2_sc_eval(head(args), shads, in_lam, cons([9, tail(args), shads, in_lam], kstk), slname, sn, in_, jn)
    elif al_equal(hn, "let"):
        if ((pairp(args) is None) or
            (pairp(tail(args)) is None) or
            (xa_o2_sc_let_bnds_ok_p(head(args)) is None)):
            return None
        else:
            bnds = head(args)
            nshads = xa_o2_sc_add_list(xa_o2_let_bnd_names(bnds, None), shads)
            return xa_o2_sc_seq(xa_o2_collect_rhss(bnds, None), cons(0, 1), shads, in_lam, None, None, cons([5, tail(args), nshads, in_lam], kstk), slname, sn, in_, jn)
    elif al_equal(hn, "let*"):
        if ((pairp(args) is None) or (pairp(tail(args)) is None)):
            return None
        else:
            return xa_o2_sc_letstar(cons(0, 1), head(args), tail(args), shads, in_lam, kstk, slname, sn, in_, jn)
    elif al_equal(hn, "mv-let"):
        if ((pairp(args) is None) or
            (pairp(tail(args)) is None) or
            (pairp(tail(tail(args))) is None) or
            (xa_o2_sc_all_syms_p(head(args)) is None)):
            return None
        else:
            nshads = xa_o2_sc_add_list(head(args), shads)
            return xa_o2_sc_eval(nth(1, args), shads, in_lam, cons([5, tail(tail(args)), nshads, in_lam], kstk), slname, sn, in_, jn)
    elif al_equal(hn, "lambda"):
        if ((pairp(args) is None) or (xa_o2_sc_all_syms_p(head(args)) is None)):
            return None
        else:
            nshads = xa_o2_sc_add_list(head(args), shads)
            return xa_o2_sc_seq(tail(args), cons(0, 1), nshads, True, None, None, cons([13], kstk), slname, sn, in_, jn)
    elif (al_equal(hn, "__xa_while") or al_equal(hn, "with-arena")):
        return None
    elif al_equal(hn, "__xa_uniq"):
        if pairp(tail(args)):
            return xa_o2_sc_eval(nth(1, args), shads, in_lam, kstk, slname, sn, in_, jn)
        else:
            return None
    elif (al_equal(hn, "catch-return") or al_equal(hn, "return-val")):
        if (pairp(args) is None):
            return None
        else:
            return xa_o2_sc_seq(tail(args), cons(0, 1), shads, True, None, None, cons([14], kstk), slname, sn, in_, jn)
    elif al_equal(hn, "__xa_setq"):
        if ((pairp(args) is None) or (symbolp(head(args)) is None) or (pairp(tail(args)) is None)):
            return None
        elif (al_equal(str(head(args)), slname) and (xa_sb_has_p(slname, imm_shad) is None)):
            return None
        else:
            return xa_o2_sc_seq(tail(args), cons(0, 1), shads, in_lam, True, None, kstk, slname, sn, in_, jn)
    elif al_equal(hn, "values"):
        return xa_o2_sc_seq(args, cons(0, 1), shads, in_lam, True, True, kstk, slname, sn, in_, jn)
    else:
        istf = (
            xa_o2_trapfree_op_p(hn, xa_list_len(args))
            if (xa_o2_shadowed_p(hn, op_shad) is None)
            else None
        )
        return xa_o2_sc_seq(args, cons(0, 1), shads, in_lam, True, istf, kstk, slname, sn, in_, jn)

# Continuation machine for `xa-o2-sc-eval` combining sequential and branch `(escape-count . must-check)` summaries.
def xa_o2_sc_cont(val, kstk, slname, sn, in_, jn):
    if (val is None):
        return None
    elif (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            nacc = xa_o2_sc_seq_comb(nth(1, fr), val)
            if (nacc is None):
                return None
            else:
                todo = nth(2, fr)
                if (todo is None):
                    res = (
                        cons(
                            head(nacc),
                            (2 if al_equal(tail(nacc), 2) else (1 if (al_equal(tail(nacc), 1) and al_truthy(nth(6, fr))) else 0))
                        )
                        if al_truthy(nth(5, fr))
                        else nacc
                    )
                    return xa_o2_sc_cont(res, rem, slname, sn, in_, jn)
                else:
                    return xa_o2_sc_eval(head(todo), nth(3, fr), nth(4, fr), cons([0, nacc, tail(todo), nth(3, fr), nth(4, fr), nth(5, fr), nth(6, fr)], rem), slname, sn, in_, jn)
        elif al_equal(kind, 1):
            if (nth(3, fr) is None):
                return xa_o2_sc_eval(nth(1, fr), nth(4, fr), nth(5, fr), cons([15, val], rem), slname, sn, in_, jn)
            else:
                return xa_o2_sc_eval(nth(1, fr), nth(4, fr), nth(5, fr), cons([2, val, nth(2, fr), nth(4, fr), nth(5, fr)], rem), slname, sn, in_, jn)
        elif al_equal(kind, 2):
            return xa_o2_sc_eval(nth(2, fr), nth(3, fr), nth(4, fr), cons([3, nth(1, fr), val], rem), slname, sn, in_, jn)
        elif al_equal(kind, 3):
            return xa_o2_sc_cont(xa_o2_sc_seq_comb(nth(1, fr), xa_o2_sc_br_comb(nth(2, fr), val)), rem, slname, sn, in_, jn)
        elif al_equal(kind, 4):
            return xa_o2_sc_cont(xa_o2_sc_seq_comb(nth(1, fr), val), rem, slname, sn, in_, jn)
        elif al_equal(kind, 5):
            return xa_o2_sc_seq(nth(1, fr), cons(0, 1), nth(2, fr), nth(3, fr), None, None, cons([4, val], rem), slname, sn, in_, jn)
        elif al_equal(kind, 6):
            return xa_o2_sc_eval(nth(1, fr), nth(2, fr), nth(3, fr), cons([15, val], rem), slname, sn, in_, jn)
        elif al_equal(kind, 7):
            if al_truthy(nth(3, fr)):
                return xa_o2_sc_seq(nth(1, fr), cons(0, 1), nth(4, fr), nth(5, fr), None, None, cons([4, val], rem), slname, sn, in_, jn)
            else:
                return xa_o2_sc_seq(nth(1, fr), cons(0, 1), nth(4, fr), nth(5, fr), None, None, cons([8, val, nth(2, fr), nth(4, fr), nth(5, fr)], rem), slname, sn, in_, jn)
        elif al_equal(kind, 8):
            return xa_o2_sc_cond(nth(2, fr), nth(3, fr), nth(4, fr), cons([3, nth(1, fr), val], rem), slname, sn, in_, jn)
        elif al_equal(kind, 9):
            return xa_o2_sc_case_cls(nth(1, fr), None, None, nth(2, fr), nth(3, fr), cons([4, val], rem), slname, sn, in_, jn)
        elif al_equal(kind, 10):
            nacc = (val if (nth(1, fr) is None) else xa_o2_sc_br_comb(nth(1, fr), val))
            if (nacc is None):
                return None
            else:
                return xa_o2_sc_case_cls(nth(2, fr), nacc, nth(3, fr), nth(4, fr), nth(5, fr), rem, slname, sn, in_, jn)
        elif al_equal(kind, 11):
            nacc = xa_o2_sc_seq_comb(nth(1, fr), val)
            if (nacc is None):
                return None
            else:
                return xa_o2_sc_letstar(nacc, nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), rem, slname, sn, in_, jn)
        elif al_equal(kind, 12):
            return xa_o2_sc_cont(xa_o2_sc_seq_comb(val, cons(0, 2)), rem, slname, sn, in_, jn)
        elif al_equal(kind, 13):
            return xa_o2_sc_cont(cons(head(val), 1), rem, slname, sn, in_, jn)
        elif al_equal(kind, 14):
            return xa_o2_sc_cont(cons(head(val), 0), rem, slname, sn, in_, jn)
        else:
            return xa_o2_sc_cont(xa_o2_sc_seq_comb(nth(1, fr), xa_o2_sc_br_comb(val, cons(0, 1))), rem, slname, sn, in_, jn)

# Explicit-stack list rewriter used during `-O2` slice deforestation and slice sinking.
def xa_o2_srw_list(xs, shads, kstk, slname, s, i, j):
    if (xs is None):
        return xa_o2_srw_cont(None, kstk, slname, s, i, j)
    else:
        return xa_o2_srw_eval(head(xs), shads, cons([0, None, tail(xs), shads], kstk), slname, s, i, j)

# Explicit-stack rewriter substituting slice consumers across `case` clause bodies.
def xa_o2_srw_clauses(cls, shads, kstk, slname, s, i, j):
    if (cls is None):
        return xa_o2_srw_cont(None, kstk, slname, s, i, j)
    else:
        cl0 = head(cls)
        return xa_o2_srw_list(tail(cl0), shads, cons([4, None, tail(cls), head(cl0), shads], kstk), slname, s, i, j)

# Explicit-stack slice rewriter for `let*` threading sequential shadowing across bindings and body.
def xa_o2_srw_letstar(bnds, body, shads, kstk, slname, s, i, j):
    if (bnds is None):
        return xa_o2_srw_list(body, shads, cons([1, [sym("let*"), None]], kstk), slname, s, i, j)
    else:
        b0 = head(bnds)
        return xa_o2_srw_eval(nth(1, b0), shads, cons([2, sym("let*"), None, tail(bnds), body, head(b0), shads, True], kstk), slname, s, i, j)

# Explicit-stack `-O2` slice rewriter replacing escaping refs with `(slice s i j)` and consumers with
# zero-alloc range ops.
def xa_o2_srw_eval(expr, shads, kstk, slname, s, i, j):
    imm_shad = head(shads)
    op_shad = tail(shads)
    if symbolp(expr):
        if (al_equal(str(expr), slname) and (xa_sb_has_p(slname, imm_shad) is None)):
            return xa_o2_srw_cont([sym("slice"), s, i, j], kstk, slname, s, i, j)
        else:
            return xa_o2_srw_cont(expr, kstk, slname, s, i, j)
    elif (pairp(expr) is None):
        return xa_o2_srw_cont(expr, kstk, slname, s, i, j)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_o2_srw_list(expr, shads, kstk, slname, s, i, j)
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_o2_srw_cont(expr, kstk, slname, s, i, j)
            elif al_truthy(xa_o2_sc_consumer_p(hn, args, slname, imm_shad, op_shad)):
                return xa_o2_srw_consumer(hn, args, shads, kstk, slname, s, i, j)
            else:
                return xa_o2_srw_form(hd, hn, args, shads, kstk, slname, s, i, j)

# Rewrites a deforestable slice consumer into `__xa_str_range_to_sym`, `__xa_str_range_to_str`,
# `__xa_map_get_str_range`, or `__xa_str_range_eq`.
def xa_o2_srw_consumer(hn, args, shads, kstk, slname, s, i, j):
    if (al_equal(hn, "slice-to-symbol") or al_equal(hn, "sym")):
        return xa_o2_srw_cont([sym("__xa_str_range_to_sym"), s, i, j], kstk, slname, s, i, j)
    elif (al_equal(hn, "slice-to-string") or al_equal(hn, "str")):
        return xa_o2_srw_cont([sym("__xa_str_range_to_str"), s, i, j], kstk, slname, s, i, j)
    elif (al_equal(hn, "map-get") or al_equal(hn, "get")):
        return xa_o2_srw_eval(head(args), shads, cons([6, s, i, j], kstk), slname, s, i, j)
    elif al_truthy(xa_o2_is_var_p(head(args), slname)):
        return xa_o2_srw_eval(nth(1, args), shads, cons([7, s, i, j], kstk), slname, s, i, j)
    else:
        return xa_o2_srw_eval(head(args), shads, cons([7, s, i, j], kstk), slname, s, i, j)

# Special-form dispatcher for `-O2` slice sinking/deforestation preserving lexical shadowing across `let*`,
# `mv-let`, and `lambda`.
def xa_o2_srw_form(hd, hn, args, shads, kstk, slname, s, i, j):
    if al_equal(hn, "let"):
        bnds = head(args)
        if (bnds is None):
            return xa_o2_srw_list(tail(args), shads, cons([1, [hd, None]], kstk), slname, s, i, j)
        else:
            b0 = head(bnds)
            return xa_o2_srw_eval(nth(1, b0), shads, cons([2, hd, None, tail(bnds), tail(args), head(b0), shads, None], kstk), slname, s, i, j)
    elif al_equal(hn, "let*"):
        return xa_o2_srw_letstar(head(args), tail(args), shads, kstk, slname, s, i, j)
    elif al_equal(hn, "cond"):
        if (args is None):
            return xa_o2_srw_cont([hd], kstk, slname, s, i, j)
        else:
            return xa_o2_srw_list(head(args), shads, cons([3, None, tail(args), shads], cons([1, [hd]], kstk)), slname, s, i, j)
    elif al_equal(hn, "case"):
        return xa_o2_srw_eval(head(args), shads, cons([5, hd, tail(args), shads], kstk), slname, s, i, j)
    elif al_equal(hn, "mv-let"):
        vars = head(args)
        nshads = xa_o2_sc_add_list(vars, shads)
        return xa_o2_srw_eval(nth(1, args), shads, cons([8, vars, tail(tail(args)), nshads], kstk), slname, s, i, j)
    elif al_equal(hn, "lambda"):
        nshads = xa_o2_sc_add_list(head(args), shads)
        return xa_o2_srw_list(tail(args), nshads, cons([1, [hd, head(args)]], kstk), slname, s, i, j)
    elif (al_equal(hn, "__xa_setq") or al_equal(hn, "__xa_uniq")):
        return xa_o2_srw_list(tail(args), shads, cons([1, [hd, head(args)]], kstk), slname, s, i, j)
    else:
        return xa_o2_srw_list(args, shads, cons([1, [hd]], kstk), slname, s, i, j)

# Continuation handler for `xa-o2-srw-eval` rebuilding rewritten forms and range-specialized
# `map-get`/`slice-eq` calls.
def xa_o2_srw_cont(val, kstk, slname, s, i, j):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_srw_cont(reverse(ndone), rem, slname, s, i, j)
            else:
                return xa_o2_srw_eval(head(todo), nth(3, fr), cons([0, ndone, tail(todo), nth(3, fr)], rem), slname, s, i, j)
        elif al_equal(kind, 1):
            return xa_o2_srw_cont(xa_append_fast(nth(1, fr), val), rem, slname, s, i, j)
        elif al_equal(kind, 2):
            hd = nth(1, fr)
            vsym = nth(5, fr)
            ndone = cons([vsym, val], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            cshads = nth(6, fr)
            isstar = nth(7, fr)
            bname = str(xa_mac_bnd_var([vsym, None]))
            nshads = (xa_o2_sc_add_one(bname, cshads) if al_truthy(isstar) else cshads)
            if (btodo is None):
                rbnds = reverse(ndone)
                fshads = (nshads if al_truthy(isstar) else xa_o2_sc_add_list(xa_o2_let_bnd_names(rbnds, None), cshads))
                return xa_o2_srw_list(body, fshads, cons([1, [hd, rbnds]], rem), slname, s, i, j)
            else:
                bn = head(btodo)
                return xa_o2_srw_eval(nth(1, bn), nshads, cons([2, hd, ndone, tail(btodo), body, head(bn), nshads, isstar], rem), slname, s, i, j)
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_srw_cont(reverse(ndone), rem, slname, s, i, j)
            else:
                return xa_o2_srw_list(head(todo), nth(3, fr), cons([3, ndone, tail(todo), nth(3, fr)], rem), slname, s, i, j)
        elif al_equal(kind, 4):
            ncl = cons(nth(3, fr), val)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_srw_cont(reverse(ndone), rem, slname, s, i, j)
            else:
                nxt = head(todo)
                return xa_o2_srw_list(tail(nxt), nth(4, fr), cons([4, ndone, tail(todo), head(nxt), nth(4, fr)], rem), slname, s, i, j)
        elif al_equal(kind, 5):
            return xa_o2_srw_clauses(nth(2, fr), nth(3, fr), cons([1, [nth(1, fr), val]], rem), slname, s, i, j)
        elif al_equal(kind, 6):
            return xa_o2_srw_cont([sym("__xa_map_get_str_range"), val, nth(1, fr), nth(2, fr), nth(3, fr)], rem, slname, s, i, j)
        elif al_equal(kind, 7):
            return xa_o2_srw_cont([sym("__xa_str_range_eq"), nth(1, fr), nth(2, fr), nth(3, fr), val], rem, slname, s, i, j)
        else:
            return xa_o2_srw_list(nth(2, fr), nth(3, fr), cons([1, [sym("mv-let"), nth(1, fr), val]], rem), slname, s, i, j)

# Tests whether an AST expression is statically falsy (`nil` or `'nil`).
def xa_o2_is_false_lit_p(x):
    if (x is None):
        return True
    else:
        return (
            pairp(x) and
            (symbolp(head(x)) and (al_equal(str(head(x)), "quote") and al_bool((nth(1, x) is None))))
        )

# Recognizes syntactically pure atomic expressions (literals, symbols, `quote`, and `__xa_vec_lit`).
def xa_o2_pure_atom_p(e):
    return (
        al_bool((e is None)) or
        (
            numberp(e) or
            (
                stringp(e) or
                (
                    symbolp(e) or
                    (
                        pairp(e) and
                        (
                            symbolp(head(e)) and
                            (al_equal(str(head(e)), "quote") or al_equal(str(head(e)), "__xa_vec_lit"))
                        )
                    )
                )
            )
        )
    )

# Verifies an atomic expression is pure and (if a symbol) lexically bound or `t`, avoiding unbound-variable traps.
def xa_o2_pure_atom_lex_p(e, lex):
    if symbolp(e):
        nm = str(e)
        return (al_equal(nm, "t") or al_bool((not (xa_sb_has_p(nm, lex) is None))))
    else:
        return xa_o2_pure_atom_p(e)

# Checks that every element in an argument list satisfies `xa-o2-pure-atom-lex-p`.
def xa_o2_all_pure_lex_p(xs, lex):
    if (xs is None):
        return True
    elif al_truthy(xa_o2_pure_atom_lex_p(head(xs), lex)):
        return xa_o2_all_pure_lex_p(tail(xs), lex)
    else:
        return None

# Tests whether an AST literal is an integer fitting in Alien's 61-bit tagged fixnum range.
def xa_o2_fixnum_lit_p(x):
    return (xa_fixnum_fits(x) if numberp(x) else None)

# Extracts the inner operand of an unshadowed 1-arg `(not x)` or `(null x)` call for `if` branch inversion.
def xa_o2_not_call_arg(c, shad):
    if (pairp(c) and symbolp(head(c)) and pairp(tail(c)) and (tail(tail(c)) is None)):
        hn = str(head(c))
        if ((al_equal(hn, "not") or al_equal(hn, "null")) and (xa_o2_shadowed_p(hn, shad) is None)):
            return tail(c)
        else:
            return None
    else:
        return None

# Tests whether an AST expression is statically truthy (unshadowed `t`, number, string, vector lit, or non-nil quote).
def xa_o2_is_true_lit_p(x, shad):
    if (((xa_sb_has_p("t", shad) is None) and al_eq(x, True)) or numberp(x) or stringp(x)):
        return True
    else:
        return (
            pairp(x) and
            (
                symbolp(head(x)) and
                (
                    al_equal(str(head(x)), "__xa_vec_lit") or
                    (al_equal(str(head(x)), "quote") and al_bool((not (nth(1, x) is None))))
                )
            )
        )

# Bottom-up `-O2` `if` simplifier folding constant conditions and eliminating `(not ...)`/`(null ...)` by
# swapping branches.
def xa_o2_simplify_if(hd, args, argc, shad):
    if al_equal(argc, 2):
        tst = head(args)
        thn = nth(1, args)
        if al_truthy(xa_o2_is_true_lit_p(tst, shad)):
            return thn
        elif al_truthy(xa_o2_is_false_lit_p(tst)):
            return None
        else:
            na = xa_o2_not_call_arg(tst, shad)
            if (na is None):
                return cons(hd, args)
            else:
                x = head(na)
                if al_truthy(xa_o2_is_true_lit_p(x, shad)):
                    return None
                elif al_truthy(xa_o2_is_false_lit_p(x)):
                    return thn
                else:
                    return [sym("if"), x, None, thn]
    elif al_equal(argc, 3):
        tst = head(args)
        thn = nth(1, args)
        els = nth(2, args)
        if al_truthy(xa_o2_is_true_lit_p(tst, shad)):
            return thn
        elif al_truthy(xa_o2_is_false_lit_p(tst)):
            return els
        else:
            na = xa_o2_not_call_arg(tst, shad)
            if (na is None):
                return cons(hd, args)
            else:
                x = head(na)
                if al_truthy(xa_o2_is_true_lit_p(x, shad)):
                    return els
                elif al_truthy(xa_o2_is_false_lit_p(x)):
                    return thn
                else:
                    return [sym("if"), x, els, thn]
    else:
        return cons(hd, args)

# Bottom-up `-O2` constant folder for 2-arg `fx*` arithmetic, comparisons, bitwise ops, and overflow-checked shifts.
def xa_o2_simplify_fx2(hd, hn, a, b, shad):
    if (al_equal(hn, "fx+") or al_equal(hn, "fx-") or al_equal(hn, "fx*")):
        if (al_truthy(xa_o2_fixnum_lit_p(a)) and al_truthy(xa_o2_fixnum_lit_p(b))):
            r = ((a + b) if al_equal(hn, "fx+") else ((a - b) if al_equal(hn, "fx-") else (a * b)))
            if al_truthy(xa_fixnum_fits(r)):
                return r
            else:
                return [hd, a, b]
        else:
            return [hd, a, b]
    elif (al_equal(hn, "fx<") or
        al_equal(hn, "fx>") or
        al_equal(hn, "fx<=") or
        al_equal(hn, "fx>=") or
        al_equal(hn, "fx=")):
        if (al_truthy(xa_o2_fixnum_lit_p(a)) and al_truthy(xa_o2_fixnum_lit_p(b))):
            if al_equal(hn, "fx<"):
                if (a < b):
                    return [sym("quote"), True]
                else:
                    return None
            elif al_equal(hn, "fx>"):
                if (a > b):
                    return [sym("quote"), True]
                else:
                    return None
            elif al_equal(hn, "fx<="):
                if (a <= b):
                    return [sym("quote"), True]
                else:
                    return None
            elif al_equal(hn, "fx>="):
                if (a >= b):
                    return [sym("quote"), True]
                else:
                    return None
            elif al_num_eq(a, b):
                return [sym("quote"), True]
            else:
                return None
        else:
            return [hd, a, b]
    elif (al_equal(hn, "fxand") or al_equal(hn, "fxor") or al_equal(hn, "fxxor")):
        if (al_truthy(xa_o2_fixnum_lit_p(a)) and al_truthy(xa_o2_fixnum_lit_p(b))):
            r = ((a & b) if al_equal(hn, "fxand") else ((a | b) if al_equal(hn, "fxor") else (a ^ b)))
            if al_truthy(xa_fixnum_fits(r)):
                return r
            else:
                return [hd, a, b]
        else:
            return [hd, a, b]
    elif (al_equal(hn, "fxshl") or al_equal(hn, "fxshr")):
        if (al_truthy(xa_o2_fixnum_lit_p(a)) and
            al_truthy(xa_o2_fixnum_lit_p(b)) and
            (b >= 0) and
            (b <= 60)):
            if al_equal(hn, "fxshl"):
                r = al_wrap((a << (b & 63)))
                if (al_truthy(xa_fixnum_fits(r)) and al_equal((r >> (b & 63)), a)):
                    return r
                else:
                    return [hd, a, b]
            else:
                r = (a >> (b & 63))
                if al_truthy(xa_fixnum_fits(r)):
                    return r
                else:
                    return [hd, a, b]
        else:
            return [hd, a, b]
    else:
        return [hd, a, b]

# Bottom-up `-O2` scalar replacement (SRA): folds `car`/`cdr` of `cons`, `vec-ref`/`at`/raw-ref of
# constructors, and `vec-len`/`len` when discarded args are pure.
def xa_o2_simplify_sra(hd, hn, args, argc, shad):
    if (al_equal(argc, 1) and (al_equal(hn, "car") or al_equal(hn, "cdr"))):
        inner = head(args)
        if (pairp(inner) and
            symbolp(head(inner)) and
            (xa_o2_shadowed_p(str(head(inner)), shad) is None) and
            al_equal(str(head(inner)), "cons") and
            al_equal(xa_list_len(tail(inner)), 2)):
            a = nth(1, inner)
            b = nth(2, inner)
            if al_equal(hn, "car"):
                if al_truthy(xa_o2_pure_atom_lex_p(b, shad)):
                    return a
                else:
                    return cons(hd, args)
            elif al_truthy(xa_o2_pure_atom_lex_p(a, shad)):
                return b
            else:
                return cons(hd, args)
        else:
            return cons(hd, args)
    elif (al_equal(argc, 2) and
        (al_equal(hn, "vec-ref") or
            al_equal(hn, "at") or
            al_equal(hn, "__xa_raw_f64_ref") or
            al_equal(hn, "__xa_raw_i64_ref"))):
        varg = head(args)
        idx = nth(1, args)
        if (pairp(varg) and
            symbolp(head(varg)) and
            (xa_o2_shadowed_p(str(head(varg)), shad) is None) and
            al_truthy((al_equal(str(head(varg)), "__xa_raw_f64_struct") if al_equal(hn, "__xa_raw_f64_ref") else (al_equal(str(head(varg)), "__xa_raw_i64_struct") if al_equal(hn, "__xa_raw_i64_ref") else al_equal(str(head(varg)), "vec"))))):
            vargs = tail(varg)
            minidx = (1 if (al_equal(hn, "__xa_raw_f64_ref") or al_equal(hn, "__xa_raw_i64_ref")) else 0)
            if (numberp(idx) and
                (idx >= minidx) and
                (idx < xa_list_len(vargs)) and
                al_truthy(xa_o2_all_pure_lex_p(vargs, shad))):
                return nth(idx, vargs)
            else:
                return cons(hd, args)
        else:
            return cons(hd, args)
    elif (al_equal(argc, 1) and (al_equal(hn, "vec-len") or al_equal(hn, "len"))):
        varg = head(args)
        if (pairp(varg) and
            symbolp(head(varg)) and
            (xa_o2_shadowed_p(str(head(varg)), shad) is None) and
            (al_equal(str(head(varg)), "vec") or
                al_equal(str(head(varg)), "__xa_raw_f64_struct") or
                al_equal(str(head(varg)), "__xa_raw_i64_struct"))):
            vargs = tail(varg)
            if al_truthy(xa_o2_all_pure_lex_p(vargs, shad)):
                return xa_list_len(vargs)
            else:
                return cons(hd, args)
        else:
            return cons(hd, args)
    else:
        return cons(hd, args)

# Recognizes compile-time constant atomic expressions (nil, numbers, strings, `quote`, `__xa_vec_lit`).
def xa_o2_const_atom_p(e):
    return (
        al_bool((e is None)) or
        (
            numberp(e) or
            (
                stringp(e) or
                (
                    pairp(e) and
                    (
                        symbolp(head(e)) and
                        (al_equal(str(head(e)), "quote") or al_equal(str(head(e)), "__xa_vec_lit"))
                    )
                )
            )
        )
    )

# Checks whether a builtin/special name is shadowed either lexically (`hn`) or flow-insensitively (`" b:<hn>"`).
def xa_o2_shadowed_p(hn, shad):
    return (
        al_bool((not (xa_sb_has_p(hn, shad) is None))) or
        al_bool((not (xa_sb_has_p((" b:" + hn), shad) is None)))
    )

# Builtin-name shadowing, flow-insensitive per function: every parameter / let / let* / mv-let / lambda binder
# named like a builtin and every user function named like a builtin is recorded under " b:<name>", so no
# -O2 rewrite or analysis keyed on a builtin name fires where a local or user definition wins (Lisp-1).
# Marks a builtin name under `" b:<name>"` in the flow-insensitive shadow set if it matches an entry in
# `xa-builtin-info`.
def xa_o2_bshad_put(nm, acc):
    if (xa_builtin_info(nm) is None):
        return acc
    else:
        return xa_avl_put((" b:" + nm), True, acc)

# Records any parameter or binder names that shadow builtins into the `" b:"` shadow set.
def xa_o2_bshad_names(nms, acc):
    if (nms is None):
        return acc
    else:
        p = head(nms)
        return xa_o2_bshad_names(tail(nms), xa_o2_bshad_put(str((head(p) if pairp(p) else p)), acc))

# Records any `let`/`let*` binding variable names that shadow builtins into the `" b:"` shadow set.
def xa_o2_bshad_bnds(bnds, acc):
    if (bnds is None):
        return acc
    else:
        return xa_o2_bshad_bnds(tail(bnds), xa_o2_bshad_put(str(xa_mac_bnd_var(head(bnds))), acc))

# Records all top-level user function names that shadow builtins into the `" b:"` shadow set.
def xa_o2_bshad_fns(fnames, acc):
    if (fnames is None):
        return acc
    else:
        return xa_o2_bshad_fns(tail(fnames), xa_o2_bshad_put(str(head(fnames)), acc))

# Explicit-stack scan collecting every local binder in a function body that shadows a builtin name (Lisp-1 hygiene).
def xa_o2_bshad_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        expr = head(stk)
        rem = tail(stk)
        if (pairp(expr) is None):
            return xa_o2_bshad_loop(rem, acc)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_bshad_loop(xa_rev_prepend(expr, rem), acc)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_bshad_loop(rem, acc)
                elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                    return xa_o2_bshad_loop(xa_rev_prepend(tail(args), xa_push_mc_rhss(head(args), rem)), xa_o2_bshad_bnds(head(args), acc))
                elif al_equal(hn, "mv-let"):
                    return xa_o2_bshad_loop(cons(nth(1, args), xa_rev_prepend(tail(tail(args)), rem)), xa_o2_bshad_names(head(args), acc))
                elif al_equal(hn, "lambda"):
                    return xa_o2_bshad_loop(xa_rev_prepend(tail(args), rem), xa_o2_bshad_names(head(args), acc))
                elif al_equal(hn, "cond"):
                    return xa_o2_bshad_loop(xa_leaf_cond_push(args, rem), acc)
                elif al_equal(hn, "case"):
                    return xa_o2_bshad_loop(cons(head(args), xa_euv_push_case(tail(args), rem)), acc)
                else:
                    return xa_o2_bshad_loop(xa_rev_prepend(args, rem), acc)

# Matches a 3-arg `(slice s i j)` subexpression only when neither the consumer op nor `slice` is shadowed.
def xa_o2_slice_call_sh(expr, hn, shad):
    if (al_truthy(xa_o2_shadowed_p(hn, shad)) or al_truthy(xa_o2_shadowed_p("slice", shad))):
        return None
    else:
        return xa_o2_slice_call_p(expr)

# Fuses immediate `(consumer (slice s i j))` calls directly into zero-allocation `__xa_str_range_*` /
# `__xa_map_get_str_range` ops.
def xa_o2_simplify_slice_call(hd, hn, args, argc, shad):
    if (al_equal(argc, 1) and (al_equal(hn, "slice-to-symbol") or al_equal(hn, "sym"))):
        sl = xa_o2_slice_call_sh(head(args), hn, shad)
        if (sl is None):
            return cons(hd, args)
        else:
            return cons(sym("__xa_str_range_to_sym"), sl)
    elif (al_equal(argc, 1) and (al_equal(hn, "slice-to-string") or al_equal(hn, "str"))):
        sl = xa_o2_slice_call_sh(head(args), hn, shad)
        if (sl is None):
            return cons(hd, args)
        else:
            return cons(sym("__xa_str_range_to_str"), sl)
    elif (al_equal(argc, 2) and (al_equal(hn, "map-get") or al_equal(hn, "get"))):
        sl = xa_o2_slice_call_sh(nth(1, args), hn, shad)
        if (sl is None):
            return cons(hd, args)
        else:
            return cons(sym("__xa_map_get_str_range"), cons(head(args), sl))
    elif (al_equal(argc, 2) and al_equal(hn, "slice-eq")):
        sl1 = xa_o2_slice_call_sh(head(args), hn, shad)
        if ((al_bool((sl1 is None)) is None) and al_truthy(xa_o2_trapfree_pure_p(nth(1, args), shad))):
            return xa_append_fast(cons(sym("__xa_str_range_eq"), sl1), [nth(1, args)])
        else:
            sl2 = xa_o2_slice_call_sh(nth(1, args), hn, shad)
            if ((al_bool((sl2 is None)) is None) and al_truthy(xa_o2_const_atom_p(head(args)))):
                return xa_append_fast(cons(sym("__xa_str_range_eq"), sl2), [head(args)])
            else:
                return cons(hd, args)
    else:
        return cons(hd, args)

# Extracts the quoted symbol from a 1-arg `(quote sym)` expression, or nil otherwise.
def xa_o2_eq_sym_q(e):
    if (pairp(e) and
        symbolp(head(e)) and
        al_equal(str(head(e)), "quote") and
        pairp(tail(e)) and
        (tail(tail(e)) is None) and
        symbolp(nth(1, e))):
        return nth(1, e)
    else:
        return None

# Normalizes an `eq`-comparable constant (`nil`, unshadowed `t`, fixnum, or quoted nil/symbol/fixnum) into
# a tagged key.
def xa_o2_const_eq_key(e, shad):
    if (e is None):
        return cons(None, 0)
    elif (al_eq(e, True) and (xa_sb_has_p("t", shad) is None)):
        return cons(sym("sym"), "t")
    elif (numberp(e) and al_truthy(xa_fixnum_fits(e))):
        return cons(sym("fix"), e)
    elif (pairp(e) and
        symbolp(head(e)) and
        al_equal(str(head(e)), "quote") and
        pairp(tail(e)) and
        (tail(tail(e)) is None)):
        qv = nth(1, e)
        if (qv is None):
            return cons(None, 0)
        elif symbolp(qv):
            return cons(sym("sym"), string_downcase(str(qv)))
        elif (numberp(qv) and al_truthy(xa_fixnum_fits(qv))):
            return cons(sym("fix"), qv)
        else:
            return None
    else:
        return None

# Constant-folds `(eq k1 k2)` when both operands normalize to constant `eq` keys.
def xa_o2_simplify_eq(hd, args, argc, shad):
    if (not al_equal(argc, 2)):
        return cons(hd, args)
    else:
        k1 = xa_o2_const_eq_key(head(args), shad)
        if (k1 is None):
            return cons(hd, args)
        else:
            k2 = xa_o2_const_eq_key(nth(1, args), shad)
            if (k2 is None):
                return cons(hd, args)
            elif al_equal(k1, k2):
                return [sym("quote"), True]
            else:
                return None

# Simplifies `and` operands by dropping constant truthy prefixes and truncating at the first constant `nil`.
def xa_o2_simplify_and_loop(xs, acc, shad):
    if (xs is None):
        return [sym("quote"), True]
    else:
        x = head(xs)
        if (tail(xs) is None):
            if (acc is None):
                return x
            else:
                return cons(sym("and"), reverse(cons(x, acc)))
        elif al_truthy(xa_o2_is_true_lit_p(x, shad)):
            return xa_o2_simplify_and_loop(tail(xs), acc, shad)
        elif al_truthy(xa_o2_is_false_lit_p(x)):
            if (acc is None):
                return None
            else:
                return cons(sym("and"), reverse(cons(None, acc)))
        else:
            return xa_o2_simplify_and_loop(tail(xs), cons(x, acc), shad)

# Bottom-up `-O2` short-circuit simplifier for `(and ...)`.
def xa_o2_simplify_and(args, shad):
    return xa_o2_simplify_and_loop(args, None, shad)

# Simplifies `or` operands by dropping constant `nil` prefixes and truncating at the first constant truthy literal.
def xa_o2_simplify_or_loop(xs, acc, shad):
    if (xs is None):
        return None
    else:
        x = head(xs)
        if (tail(xs) is None):
            if (acc is None):
                return x
            else:
                return cons(sym("or"), reverse(cons(x, acc)))
        elif al_truthy(xa_o2_is_false_lit_p(x)):
            return xa_o2_simplify_or_loop(tail(xs), acc, shad)
        elif al_truthy(xa_o2_is_true_lit_p(x, shad)):
            if (acc is None):
                return x
            else:
                return cons(sym("or"), reverse(cons(x, acc)))
        else:
            return xa_o2_simplify_or_loop(tail(xs), cons(x, acc), shad)

# Bottom-up `-O2` short-circuit simplifier for `(or ...)`.
def xa_o2_simplify_or(args, shad):
    return xa_o2_simplify_or_loop(args, None, shad)

# Encodes a `case` clause key datum (nil, fixnum, symbol) into the same tagged key space as `xa-o2-const-eq-key`.
def xa_o2_case_datum_key(d):
    if (d is None):
        return cons(None, 0)
    elif (numberp(d) and al_truthy(xa_fixnum_fits(d))):
        return cons(sym("fix"), d)
    elif symbolp(d):
        return cons(sym("sym"), string_downcase(str(d)))
    else:
        return None

# Checks whether a constant scrutinee key matches any datum in a `case` arm's key list (bailing on unanalyzable keys).
def xa_o2_case_datums_match(k, ds):
    if (ds is None):
        return cons(True, None)
    else:
        dk = xa_o2_case_datum_key(head(ds))
        if (dk is None):
            return None
        elif al_equal(k, dk):
            return cons(True, True)
        else:
            return xa_o2_case_datums_match(k, tail(ds))

# Resolves a constant `case` scrutinee against clauses in order to select the matching arm or `else`/`t` default.
def xa_o2_case_find_loop(k, cls):
    if (cls is None):
        return cons(True, [None])
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
            return None
        else:
            hd = head(cl)
            body = tail(cl)
            if (symbolp(hd) and (al_equal(str(hd), "else") or al_equal(str(hd), "t"))):
                return cons(True, body)
            else:
                ds = (None if (hd is None) else (hd if pairp(hd) else [hd]))
                mr = xa_o2_case_datums_match(k, ds)
                if (mr is None):
                    return None
                elif al_truthy(tail(mr)):
                    return cons(True, body)
                else:
                    return xa_o2_case_find_loop(k, tail(cls))

# Constant-folds `(case const-key ...)` into the selected clause body when `case` is unshadowed and keys
# are analyzable.
def xa_o2_simplify_case(hd, keye, cls, shad):
    if ((cls is None) or (not (xa_o2_shadowed_p("case", shad) is None))):
        return cons(hd, cons(keye, cls))
    else:
        k = xa_o2_const_eq_key(keye, shad)
        if (k is None):
            return cons(hd, cons(keye, cls))
        else:
            hit = xa_o2_case_find_loop(k, cls)
            if (hit is None):
                return cons(hd, cons(keye, cls))
            else:
                return xa_o2_wrap_body_exprs(tail(hit))

# Entry point for `-O2` bottom-up call simplification, bypassing non-special calls when the head is shadowed.
def xa_o2_simplify_call(hd, args, shad):
    hn = str(hd)
    if ((al_equal(hn, "if") is None) and
        (al_equal(hn, "and") is None) and
        (al_equal(hn, "or") is None) and
        al_truthy(xa_o2_shadowed_p(hn, shad))):
        return cons(hd, args)
    else:
        return xa_o2_simplify_call_core(hd, args, shad)

# Dispatches bottom-up `-O2` simplifications across `if`, `and`, `or`, `eq`, `fx*` folding, SRA, and slice fusion.
def xa_o2_simplify_call_core(hd, args, shad):
    hn = str(hd)
    argc = xa_list_len(args)
    if al_equal(hn, "if"):
        return xa_o2_simplify_if(hd, args, argc, shad)
    elif al_equal(hn, "and"):
        return xa_o2_simplify_and(args, shad)
    elif al_equal(hn, "or"):
        return xa_o2_simplify_or(args, shad)
    elif al_truthy(xa_avl_get(hn, shad)):
        return cons(hd, args)
    elif al_equal(hn, "eq"):
        return xa_o2_simplify_eq(hd, args, argc, shad)
    elif (al_equal(argc, 2) and
        (al_equal(hn, "fx+") or
            al_equal(hn, "fx-") or
            al_equal(hn, "fx*") or
            al_equal(hn, "fx<") or
            al_equal(hn, "fx>") or
            al_equal(hn, "fx<=") or
            al_equal(hn, "fx>=") or
            al_equal(hn, "fx=") or
            al_equal(hn, "fxand") or
            al_equal(hn, "fxor") or
            al_equal(hn, "fxxor") or
            al_equal(hn, "fxshl") or
            al_equal(hn, "fxshr"))):
        return xa_o2_simplify_fx2(hd, hn, head(args), nth(1, args), shad)
    elif (al_equal(hn, "car") or
        al_equal(hn, "cdr") or
        al_equal(hn, "vec-ref") or
        al_equal(hn, "at") or
        al_equal(hn, "vec-len") or
        al_equal(hn, "len") or
        al_equal(hn, "__xa_raw_f64_ref") or
        al_equal(hn, "__xa_raw_i64_ref")):
        return xa_o2_simplify_sra(hd, hn, args, argc, shad)
    else:
        return xa_o2_simplify_slice_call(hd, hn, args, argc, shad)

# Zips variable names and value expressions into `let` binding pairs for `(mv-let vars (values ...) ...)` lowering.
def xa_o2_zip_bnds(vars, exprs, acc):
    if (vars is None):
        return reverse(acc)
    else:
        return xa_o2_zip_bnds(tail(vars), tail(exprs), cons([head(vars), head(exprs)], acc))

# Lowers `(mv-let (v1 ... vn) (values e1 ... en) body...)` with matching arity directly into a plain `let`.
def xa_o2_simplify_mvlet(vars, prod, body):
    if (pairp(prod) and symbolp(head(prod)) and al_equal(str(head(prod)), "values")):
        if al_equal(xa_list_len(vars), xa_list_len(tail(prod))):
            return cons(sym("let"), cons(xa_o2_zip_bnds(vars, tail(prod), None), body))
        else:
            return cons(sym("mv-let"), cons(vars, cons(prod, body)))
    else:
        return cons(sym("mv-let"), cons(vars, cons(prod, body)))

# Wraps a list of body forms into `nil`, the lone expression, or `(progn ...)`.
def xa_o2_wrap_body_exprs(xs):
    if (xs is None):
        return None
    elif (tail(xs) is None):
        return head(xs)
    else:
        return cons(sym("progn"), xs)

# Checks whether any sibling `let` binding other than index `idx` binds `nm` (guarding against
# duplicate-binder hazards).
def xa_o2_let_other_binds_p(bnds, idx, cur, nm):
    if (nm is None):
        return None
    elif (bnds is None):
        return None
    elif al_equal(cur, idx):
        return xa_o2_let_other_binds_p(tail(bnds), idx, (cur + 1), nm)
    elif al_equal(str(xa_mac_bnd_var(head(bnds))), nm):
        return True
    else:
        return xa_o2_let_other_binds_p(tail(bnds), idx, (cur + 1), nm)

# Builtins (`list`, `vec`, `cons`, `eq`, type predicates) guaranteed never to raise a runtime error
# regardless of operand values.
def xa_o2_trapfree_op_p(hn, argc):
    if al_truthy(xa_str_in(hn, "list", "vec")):
        return True
    elif al_equal(argc, 1):
        return xa_str_in(
            hn,
            "null",
            "not",
            "pairp",
            "symbolp",
            "stringp",
            "numberp",
            "vecp",
            "__xa_plain_vec_p",
            "mapp",
            "f64p",
            "slicep",
            "pidp",
            "futurep"
        )
    elif al_equal(argc, 3):
        return xa_str_in(hn, "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p")
    else:
        return (xa_str_in(hn, "cons", "eq") if al_equal(argc, 2) else None)

# Checks whether an expression is a trap-free pure atom or single-level trap-free builtin call over pure lexical atoms.
def xa_o2_trapfree_pure_p(expr, lex):
    if al_truthy(xa_o2_pure_atom_lex_p(expr, lex)):
        return True
    elif (pairp(expr) and symbolp(head(expr))):
        hn = str(head(expr))
        args = tail(expr)
        return (
            (
                xa_o2_all_pure_lex_p(args, lex)
                if al_truthy(xa_o2_trapfree_op_p(hn, xa_list_len(args)))
                else None
            )
            if (xa_o2_shadowed_p(hn, lex) is None)
            else None
        )
    else:
        return None

# Shared user-function purity check (fid > 0, non-nil body, untraced, cmask = 0, no fncaps, not !dyn).
def xa_o2_funs_pure_raw_p(fname, funs, fncaps, globs, tfn):
    if ((fname is None) or al_equal(al_len(fname), 0)):
        return None
    elif al_truthy(xa_trace_matches_p(tfn, fname)):
        return None
    else:
        frec = xa_sb_get_val(fname, funs)
        if (frec is None):
            return None
        elif ((head(frec) <= 0) or (nth(3, frec) is None)):
            return None
        else:
            chit = xa_sb_get(fname, fncaps)
            cspec = (None if ((chit is None) or (tail(chit) is None)) else tail(chit))
            dcaps = (None if (cspec is None) else head(cspec))
            if (not (dcaps is None)):
                return None
            else:
                xhit = (None if (globs is None) else xa_sb_get((" ?xf " + string_downcase(fname)), globs))
                if (xhit is None):
                    return True
                else:
                    return (numberp(tail(xhit)) and al_equal(tail(xhit), 0))

# Verifies an inferred argument type satisfies a callee parameter type without risking a runtime type trap.
def xa_o2_tf_typ_match_p(arg, atyp, pt, stypes):
    if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
        return True
    elif al_equal(atyp, pt):
        return True
    elif (al_equal(pt, "vec") and
        al_truthy(xa_typ_is_struct_p(atyp)) and
        (not (xa_typ_stypes_rec(atyp, stypes) is None))):
        return True
    else:
        return (al_equal(pt, "list") and (al_equal(atyp, "pair") or al_bool((arg is None))))

# Checks whether a type denotes a non-generic 1–6 field all-`i64` raw struct (whose fields can hold full
# 64-bit ints, not just 61-bit fixnums).
def xa_o2_raw_i64_struct_p(tp, stypes):
    if ((stringp(tp) is None) or (stypes is None) or al_truthy(xa_typ_stypes_generic_p(tp, stypes))):
        return None
    else:
        rec = xa_typ_stypes_rec(tp, stypes)
        if ((rec is None) or (head(rec) < 0)):
            return None
        else:
            nf = head(rec)
            return ((xa_typ_all_i64_fields_p(tail(rec)) if (nf <= 6) else None) if (nf >= 1) else None)

# Detects pre-`-O2` generated constructors/updaters of raw-i64 structs whose `i64` parameters may legitimately
# receive full 64-bit bigints.
def xa_o2_raw_i64_ctor_body_p(fname, body, typtbl):
    if ((typtbl is None) or al_equal(al_len(fname), 0)):
        return None
    else:
        ftypes = head(typtbl)
        stypes = head(tail(typtbl))
        fhit = xa_sb_get_val(fname, ftypes)
        rt = (0 if (fhit is None) else tail(fhit))
        return (
            xa_typ_stypes_has_ri64_ctor_p(fname, body, stypes)
            if (not (xa_o2_raw_i64_struct_p(rt, stypes) is None))
            else None
        )

# Seeds the strict-61-bit-fixnum environment (`sfenv`) from unmutated `i64` parameters (disabled for
# raw-i64 struct ctors).
def xa_o2_sfenv_init_params(params, ptypes, allowbig, mset, acc):
    if (params is None):
        return acc
    else:
        pn = str(head(params))
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        ok = (al_bool((allowbig is None)) and (al_bool((xa_sb_has_p(pn, mset) is None)) and al_equal(pt, 1)))
        return xa_o2_sfenv_init_params(tail(params), rpt, allowbig, mset, xa_avl_put(pn, (True if al_truthy(ok) else None), acc))

# Clears strict-fixnum knowledge for newly bound local variables (`mv-let`) in `sfenv`.
def xa_o2_sfenv_shadow(syms, sfenv):
    if ((syms is None) or (pairp(syms) is None)):
        return sfenv
    else:
        s = head(syms)
        nsf = (xa_avl_put(str(s), None, sfenv) if symbolp(s) else (xa_avl_put(s, None, sfenv) if stringp(s) else sfenv))
        return xa_o2_sfenv_shadow(tail(syms), nsf)

# Length builtins guaranteed to return a non-negative 61-bit fixnum whenever their argument has the
# matching container type.
def xa_o2_sf_len_op_p(hn):
    return xa_str_in(
        hn,
        "len",
        "string-length",
        "vec-len",
        "map-len",
        "slice-len",
        "i64-vec-len",
        "f64-vec-len",
        "f32-vec-len",
        "i32-vec-len",
        "u8-vec-len"
    )

# Fixnum arithmetic/bitwise ops whose outputs remain strict 61-bit fixnums when all operands are strict fixnums.
def xa_o2_sf_fx_op_p(hn, argc):
    if al_equal(hn, "fx-"):
        return (al_equal(argc, 1) or al_equal(argc, 2))
    else:
        return (
            xa_str_in(hn, "fx+", "fx*", "fxand", "fxor", "fxxor", "fxshl", "fxshr")
            if al_equal(argc, 2)
            else None
        )

# Small-integer element/char-code builtins whose results always fit in a 61-bit tagged fixnum.
def xa_o2_sf_small_int_bi_p(hn, argc):
    return (
        True
        if (al_equal(argc, 1) and al_equal(hn, "char-code"))
        else (
            xa_str_in(hn, "i32-vec-ref", "u8-vec-ref", "char-code-at", "byte")
            if al_equal(argc, 2)
            else None
        )
    )

# Collects `cond` branch tails up to an unconditional default (`t`/`else`/`otherwise`) for strict-fixnum proof.
def xa_o2_sf_cond_exprs(cls, lex, funs, globs, acc):
    if (cls is None):
        return None
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (xa_proper_list_p(cl) is None) or (pairp(tail(cl)) is None)):
            return None
        else:
            tst = head(cl)
            nacc = cons(xa_typ_last_expr(tail(cl)), acc)
            if (al_truthy(xa_cond_is_default_p(tst, xa_avl_get("t", lex))) or
                al_truthy(xa_o2_tf_cond_kw_p(tst, lex, funs, globs))):
                return reverse(nacc)
            else:
                return xa_o2_sf_cond_exprs(tail(cls), lex, funs, globs, nacc)

# Explicit-stack analyzer proving an expression is strictly a 61-bit fixnum (never a heap bigint), ensuring
# `fx*` ops cannot trap.
def xa_o2_sf_eval(expr, sfenv, lex, tenv, kstk, sfctx):
    if numberp(expr):
        return xa_o2_sf_cont(xa_fixnum_fits(expr), kstk, sfctx)
    elif ((expr is None) or stringp(expr) or al_eq(expr, True)):
        return xa_o2_sf_cont(None, kstk, sfctx)
    elif symbolp(expr):
        nm = str(expr)
        mset = nth(3, nth(1, sfctx))
        return xa_o2_sf_cont((xa_o2_bce_avl_true(nm, sfenv) if (xa_sb_has_p(nm, mset) is None) else None), kstk, sfctx)
    elif ((pairp(expr) is None) or (xa_proper_list_p(expr) is None) or (symbolp(head(expr)) is None)):
        return xa_o2_sf_cont(None, kstk, sfctx)
    else:
        hn = str(head(expr))
        args = tail(expr)
        argc = xa_list_len(args)
        if al_equal(hn, "quote"):
            return xa_o2_sf_cont(((xa_fixnum_fits(head(args)) if numberp(head(args)) else None) if al_equal(argc, 1) else None), kstk, sfctx)
        elif (al_equal(hn, "progn") or al_equal(hn, "with-arena")):
            if (args is None):
                return xa_o2_sf_cont(None, kstk, sfctx)
            else:
                return xa_o2_sf_eval(xa_typ_last_expr(args), sfenv, lex, tenv, kstk, sfctx)
        elif al_equal(hn, "__xa_uniq"):
            if pairp(tail(args)):
                return xa_o2_sf_eval(nth(1, args), sfenv, lex, tenv, kstk, sfctx)
            else:
                return xa_o2_sf_cont(None, kstk, sfctx)
        elif al_equal(hn, "if"):
            if al_equal(argc, 3):
                return xa_o2_sf_eval(nth(1, args), sfenv, lex, tenv, cons([0, [nth(2, args)], sfenv, lex, tenv], kstk), sfctx)
            else:
                return xa_o2_sf_cont(None, kstk, sfctx)
        elif al_equal(hn, "cond"):
            tstate = nth(1, sfctx)
            es = xa_o2_sf_cond_exprs(args, lex, nth(5, tstate), nth(2, sfctx), None)
            if (es is None):
                return xa_o2_sf_cont(None, kstk, sfctx)
            else:
                return xa_o2_sf_eval(head(es), sfenv, lex, tenv, cons([0, tail(es), sfenv, lex, tenv], kstk), sfctx)
        elif al_equal(hn, "case"):
            if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                return xa_o2_sf_cont(None, kstk, sfctx)
            else:
                es = xa_typ_case_exprs(tail(args), None, None)
                if (es is None):
                    return xa_o2_sf_cont(None, kstk, sfctx)
                else:
                    return xa_o2_sf_eval(head(es), sfenv, lex, tenv, cons([0, tail(es), sfenv, lex, tenv], kstk), sfctx)
        elif al_equal(hn, "let"):
            if ((pairp(args) is None) or
                (pairp(tail(args)) is None) or
                (xa_o2_sc_let_bnds_ok_p(head(args)) is None)):
                return xa_o2_sf_cont(None, kstk, sfctx)
            else:
                bnds = head(args)
                lastb = xa_typ_last_expr(tail(args))
                if (bnds is None):
                    return xa_o2_sf_eval(lastb, sfenv, lex, tenv, kstk, sfctx)
                else:
                    b0 = head(bnds)
                    v0 = str(xa_mac_bnd_var(b0))
                    rhs0 = nth(1, b0)
                    return xa_o2_sf_eval(rhs0, sfenv, lex, tenv, cons([1, v0, rhs0, tail(bnds), bnds, lastb, sfenv, lex, tenv, sfenv, lex, tenv], kstk), sfctx)
        elif al_equal(hn, "let*"):
            if ((pairp(args) is None) or
                (pairp(tail(args)) is None) or
                (xa_o2_sc_let_bnds_ok_p(head(args)) is None)):
                return xa_o2_sf_cont(None, kstk, sfctx)
            else:
                bnds = head(args)
                lastb = xa_typ_last_expr(tail(args))
                if (bnds is None):
                    return xa_o2_sf_eval(lastb, sfenv, lex, tenv, kstk, sfctx)
                else:
                    b0 = head(bnds)
                    v0 = str(xa_mac_bnd_var(b0))
                    rhs0 = nth(1, b0)
                    return xa_o2_sf_eval(rhs0, sfenv, lex, tenv, cons([2, v0, rhs0, tail(bnds), lastb, sfenv, lex, tenv], kstk), sfctx)
        elif al_equal(hn, "mv-let"):
            if ((pairp(args) is None) or
                (pairp(tail(args)) is None) or
                (pairp(tail(tail(args))) is None) or
                (xa_proper_list_p(head(args)) is None) or
                (xa_o2_sc_all_syms_p(head(args)) is None)):
                return xa_o2_sf_cont(None, kstk, sfctx)
            else:
                vars = head(args)
                nsf = xa_o2_sfenv_shadow(vars, sfenv)
                nlex = xa_sym_set_add_list(vars, lex)
                ntenv = xa_typ_env_shadow(vars, tenv)
                return xa_o2_sf_eval(xa_typ_last_expr(tail(tail(args))), nsf, nlex, ntenv, kstk, sfctx)
        elif (al_equal(hn, "or") or
            (al_truthy(xa_o2_sf_fx_op_p(hn, argc)) and
                (xa_sb_has_p(hn, lex) is None) and
                (xa_sb_has_p(hn, nth(5, nth(1, sfctx))) is None))):
            if (args is None):
                return xa_o2_sf_cont(None, kstk, sfctx)
            else:
                return xa_o2_sf_eval(head(args), sfenv, lex, tenv, cons([0, tail(args), sfenv, lex, tenv], kstk), sfctx)
        elif (al_truthy(xa_o2_special_head_p(hn)) or (not (xa_sb_has_p(hn, lex) is None))):
            return xa_o2_sf_cont(None, kstk, sfctx)
        else:
            totalset = nth(0, sfctx)
            tstate = nth(1, sfctx)
            funs = nth(5, tstate)
            frec = xa_sb_get_val(hn, funs)
            if (not (frec is None)):
                ftypes = nth(1, tstate)
                fthit = xa_sb_get_val(hn, ftypes)
                okfn = (
                    (
                        (
                            (al_equal(argc, nth(1, frec)) and (al_bool((not (fthit is None))) and al_equal(tail(fthit), 1)))
                            if al_truthy(xa_sb_has_p(hn, totalset))
                            else None
                        )
                        if (not al_equal(hn, head(tstate)))
                        else None
                    )
                    if (not (totalset is None))
                    else None
                )
                return xa_o2_sf_cont(okfn, kstk, sfctx)
            elif al_truthy(xa_o2_shadowed_p(hn, lex)):
                return xa_o2_sf_cont(None, kstk, sfctx)
            elif (al_equal(argc, 1) and al_truthy(xa_o2_sf_len_op_p(hn))):
                return xa_o2_sf_cont(xa_o2_tf_len_typ_p(hn, xa_typ_infer_val(head(args), tenv, tstate)), kstk, sfctx)
            else:
                return xa_o2_sf_cont(xa_o2_sf_small_int_bi_p(hn, argc), kstk, sfctx)

# Continuation handler for `xa-o2-sf-eval` conjoining branch fixnum proofs and tracking `let`/`let*` bindings.
def xa_o2_sf_cont(val, kstk, sfctx):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            if (val is None):
                return xa_o2_sf_cont(None, rem, sfctx)
            else:
                todo = nth(1, fr)
                if (todo is None):
                    return xa_o2_sf_cont(True, rem, sfctx)
                else:
                    return xa_o2_sf_eval(head(todo), nth(2, fr), nth(3, fr), nth(4, fr), cons([0, tail(todo), nth(2, fr), nth(3, fr), nth(4, fr)], rem), sfctx)
        else:
            tstate = nth(1, sfctx)
            mset = nth(3, tstate)
            if al_equal(kind, 1):
                vn = nth(1, fr)
                rhs = nth(2, fr)
                btodo = nth(3, fr)
                allb = nth(4, fr)
                lastb = nth(5, fr)
                osf = nth(6, fr)
                olex = nth(7, fr)
                otenv = nth(8, fr)
                dupp = al_bool((xa_o2_bce_count_bnd(allb, vn, 0) > 1))
                ismut = al_bool((not (xa_sb_has_p(vn, mset) is None)))
                nsf = xa_avl_put(
                    vn,
                    (True if ((dupp is None) and (ismut is None) and al_truthy(val)) else None),
                    nth(9, fr)
                )
                nlex = xa_avl_put(vn, True, nth(10, fr))
                ntenv = xa_avl_put(vn, (0 if al_truthy(ismut) else xa_typ_infer_val(rhs, otenv, tstate)), nth(11, fr))
                if (btodo is None):
                    return xa_o2_sf_eval(lastb, nsf, nlex, ntenv, rem, sfctx)
                else:
                    bn = head(btodo)
                    nvn = str(xa_mac_bnd_var(bn))
                    nrhs = nth(1, bn)
                    return xa_o2_sf_eval(nrhs, osf, olex, otenv, cons([1, nvn, nrhs, tail(btodo), allb, lastb, osf, olex, otenv, nsf, nlex, ntenv], rem), sfctx)
            else:
                vn = nth(1, fr)
                rhs = nth(2, fr)
                btodo = nth(3, fr)
                lastb = nth(4, fr)
                ismut = al_bool((not (xa_sb_has_p(vn, mset) is None)))
                nsf = xa_avl_put(vn, (True if ((ismut is None) and al_truthy(val)) else None), nth(5, fr))
                nlex = xa_avl_put(vn, True, nth(6, fr))
                ntenv = xa_avl_put(vn, (0 if al_truthy(ismut) else xa_typ_infer_val(rhs, nth(7, fr), tstate)), nth(7, fr))
                if (btodo is None):
                    return xa_o2_sf_eval(lastb, nsf, nlex, ntenv, rem, sfctx)
                else:
                    bn = head(btodo)
                    nvn = str(xa_mac_bnd_var(bn))
                    nrhs = nth(1, bn)
                    return xa_o2_sf_eval(nrhs, nsf, nlex, ntenv, cons([2, nvn, nrhs, tail(btodo), lastb, nsf, nlex, ntenv], rem), sfctx)

# Entry point proving an expression evaluates to a strict 61-bit tagged fixnum under `sfenv`/`tenv`/`totalset`.
def xa_o2_strict_fixnum_p(expr, sfenv, lex, tenv, tstate, totalset, globs):
    return xa_o2_sf_eval(expr, sfenv, lex, tenv, None, [totalset, tstate, globs])

# Verifies every call argument satisfies a total callee's parameter types (requiring strict 61-bit fixnum
# for `i64` params).
def xa_o2_tf_args_match_p(args, ptypes, sfenv, lex, tenv, tstate, totalset, globs):
    if (args is None):
        return True
    else:
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        a0 = head(args)
        ok = (True if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")) else (xa_o2_strict_fixnum_p(a0, sfenv, lex, tenv, tstate, totalset, globs) if al_equal(pt, 1) else xa_o2_tf_typ_match_p(a0, xa_typ_infer_val(a0, tenv, tstate), pt, nth(2, tstate))))
        if al_truthy(ok):
            return xa_o2_tf_args_match_p(tail(args), rpt, sfenv, lex, tenv, tstate, totalset, globs)
        else:
            return None

# Fixnum arithmetic, comparison, and bitwise ops that are trap-free when every operand is proven a strict
# 61-bit fixnum.
def xa_o2_tf_fx_op_p(hn, argc):
    if al_equal(hn, "fx-"):
        return (al_equal(argc, 1) or al_equal(argc, 2))
    else:
        return (
            xa_str_in(
                hn,
                "fx+",
                "fx*",
                "fx<",
                "fx>",
                "fx<=",
                "fx>=",
                "fx=",
                "fxand",
                "fxor",
                "fxxor",
                "fxshl",
                "fxshr"
            )
            if al_equal(argc, 2)
            else None
        )

# Matches each `*-len`/`len` builtin to the container types for which it is guaranteed never to raise a type error.
def xa_o2_tf_len_typ_p(hn, ty):
    return xa_str_case(
        hn,
        "len"(xa_str_in(ty, "str", "vec", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "map", "slice")),
        "string-length"(al_equal(ty, "str")),
        "vec-len"(al_equal(ty, "vec")),
        "map-len"(al_equal(ty, "map")),
        "slice-len"(al_equal(ty, "slice")),
        "i64-vec-len"(al_equal(ty, "i64-vec")),
        "f64-vec-len"(al_equal(ty, "f64-vec")),
        "f32-vec-len"(al_equal(ty, "f32-vec")),
        "i32-vec-len"(al_equal(ty, "i32-vec")),
        t((al_equal(hn, "u8-vec-len") and al_equal(ty, "u8-vec")))
    )

# Structural equal may raise when it exceeds the comparison depth limit.
# Checks whether a builtin call is statically trap-free given its argument types and strict-fixnum proofs
# (excluding `equal`).
def xa_o2_tf_safe_bi_p(hn, args, argc, sfenv, lex, tenv, tstate, totalset, globs):
    if al_truthy(xa_o2_trapfree_op_p(hn, argc)):
        return True
    elif (al_equal(argc, 1) and
        al_truthy(xa_str_in(hn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp", "functionp"))):
        return True
    elif (al_equal(argc, 1) and
        al_truthy(xa_o2_tf_len_typ_p(hn, xa_typ_infer_val(head(args), tenv, tstate)))):
        return True
    elif al_truthy(xa_o2_tf_fx_op_p(hn, argc)):
        return xa_o2_tf_all_fixnum_p(args, sfenv, lex, tenv, tstate, totalset, globs)
    else:
        return None

# Verifies every argument in a list is proven a strict 61-bit fixnum via `xa-o2-strict-fixnum-p`.
def xa_o2_tf_all_fixnum_p(args, sfenv, lex, tenv, tstate, totalset, globs):
    if (args is None):
        return True
    elif al_truthy(xa_o2_strict_fixnum_p(head(args), sfenv, lex, tenv, tstate, totalset, globs)):
        return xa_o2_tf_all_fixnum_p(tail(args), sfenv, lex, tenv, tstate, totalset, globs)
    else:
        return None

# Recognizes unshadowed `else`/`otherwise` default-clause keywords in `cond` during totality analysis.
def xa_o2_tf_cond_kw_p(tst, lex, funs, globs):
    return (
        (
            lambda nm:
                (
                    (al_equal(nm, "else") or al_equal(nm, "otherwise")) and
                    (
                        al_bool((xa_sb_has_p(nm, lex) is None)) and
                        (
                            al_bool((xa_sb_has_p(nm, funs) is None)) and
                            al_bool((xa_sb_has_p(string_downcase(nm), globs) is None))
                        )
                    )
                )
        )(str(tst))
        if symbolp(tst)
        else None
    )

# Pushes expressions paired with `(lex tenv sfenv)` onto the trap-free/totality analysis stack.
def xa_o2_tf_push_xs(xs, lex, tenv, sfenv, stk):
    if (xs is None):
        return stk
    else:
        return xa_o2_tf_push_xs(tail(xs), lex, tenv, sfenv, cons([head(xs), lex, tenv, sfenv], stk))

# Validates and pushes all `cond` test and body expressions onto the trap-free analysis stack.
def xa_o2_tf_push_cond(cls, lex, tenv, sfenv, funs, globs, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (xa_proper_list_p(cl) is None)):
            return None
        else:
            s1 = (
                xa_o2_tf_push_xs(tail(cl), lex, tenv, sfenv, stk)
                if al_truthy(xa_o2_tf_cond_kw_p(head(cl), lex, funs, globs))
                else xa_o2_tf_push_xs(cl, lex, tenv, sfenv, stk)
            )
            return xa_o2_tf_push_cond(tail(cls), lex, tenv, sfenv, funs, globs, s1)

# Validates and pushes all `case` clause bodies onto the trap-free analysis stack.
def xa_o2_tf_push_case(cls, lex, tenv, sfenv, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (xa_proper_list_p(cl) is None)):
            return None
        else:
            return xa_o2_tf_push_case(tail(cls), lex, tenv, sfenv, xa_o2_tf_push_xs(tail(cl), lex, tenv, sfenv, stk))

# Extends `(lex tenv sfenv)` across `let` bindings and queues initializers for trap-free verification.
def xa_o2_tf_bind_let(bnds, allb, olex, otenv, osf, nlex, ntenv, nsf, tstate, mset, totalset, globs, stk):
    if (bnds is None):
        return [True, nlex, ntenv, nsf, stk]
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or
            (xa_proper_list_p(b0) is None) or
            (pairp(tail(b0)) is None) or
            (not (tail(tail(b0)) is None)) or
            (symbolp(xa_mac_bnd_var(b0)) is None)):
            return None
        else:
            vn = str(xa_mac_bnd_var(b0))
            rhs = nth(1, b0)
            ismut = al_bool((not (xa_sb_has_p(vn, mset) is None)))
            isdup = al_bool((xa_o2_bce_count_bnd(allb, vn, 0) > 1))
            vt = (0 if al_truthy(ismut) else xa_typ_infer_val(rhs, otenv, tstate))
            vsf = (
                None
                if (al_truthy(ismut) or al_truthy(isdup))
                else xa_o2_strict_fixnum_p(rhs, osf, olex, otenv, tstate, totalset, globs)
            )
            return xa_o2_tf_bind_let(tail(bnds), allb, olex, otenv, osf, xa_avl_put(vn, True, nlex), xa_avl_put(vn, vt, ntenv), xa_avl_put(vn, (True if al_truthy(vsf) else None), nsf), tstate, mset, totalset, globs, cons([rhs, olex, otenv, osf], stk))

# Sequentially extends `(lex tenv sfenv)` across `let*` bindings and queues initializers and body for
# trap-free verification.
def xa_o2_tf_push_letstar(bnds, body, lex, tenv, sfenv, tstate, mset, totalset, globs, stk):
    if (bnds is None):
        return cons(True, xa_o2_tf_push_xs(body, lex, tenv, sfenv, stk))
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or
            (xa_proper_list_p(b0) is None) or
            (pairp(tail(b0)) is None) or
            (not (tail(tail(b0)) is None)) or
            (symbolp(xa_mac_bnd_var(b0)) is None)):
            return None
        else:
            vn = str(xa_mac_bnd_var(b0))
            rhs = nth(1, b0)
            ismut = al_bool((not (xa_sb_has_p(vn, mset) is None)))
            vt = (0 if al_truthy(ismut) else xa_typ_infer_val(rhs, tenv, tstate))
            vsf = (
                None
                if al_truthy(ismut)
                else xa_o2_strict_fixnum_p(rhs, sfenv, lex, tenv, tstate, totalset, globs)
            )
            return xa_o2_tf_push_letstar(tail(bnds), body, xa_avl_put(vn, True, lex), xa_avl_put(vn, vt, tenv), xa_avl_put(vn, (True if al_truthy(vsf) else None), sfenv), tstate, mset, totalset, globs, cons([rhs, lex, tenv, sfenv], stk))

# Explicit-stack totality/trap-free verifier proving an expression cannot raise runtime errors or perform side effects.
def xa_o2_tf_loop(stk, totalset, tstate, funs, ftypes, stypes, globs, mset):
    if (stk is None):
        return True
    else:
        top = head(stk)
        rem = tail(stk)
        expr = nth(0, top)
        lex = nth(1, top)
        tenv = nth(2, top)
        sfenv = nth(3, top)
        if ((expr is None) or numberp(expr) or stringp(expr) or al_eq(expr, True)):
            return xa_o2_tf_loop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset)
        elif symbolp(expr):
            nm = str(expr)
            if (al_equal(nm, "t") or al_equal(nm, "nil") or (not (xa_sb_has_p(nm, lex) is None))):
                return xa_o2_tf_loop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset)
            else:
                return None
        elif ((pairp(expr) is None) or (xa_proper_list_p(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hn = str(head(expr))
            args = tail(expr)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                if (al_equal(hn, "quote") and ((pairp(args) is None) or (not (tail(args) is None)))):
                    return None
                else:
                    return xa_o2_tf_loop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset)
            elif (al_equal(hn, "progn") or al_equal(hn, "and") or al_equal(hn, "or") or al_equal(hn, "values")):
                return xa_o2_tf_loop(xa_o2_tf_push_xs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset)
            elif al_equal(hn, "if"):
                argc = xa_list_len(args)
                if ((argc < 2) or (argc > 3)):
                    return None
                else:
                    return xa_o2_tf_loop(xa_o2_tf_push_xs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset)
            elif al_equal(hn, "cond"):
                cr = xa_o2_tf_push_cond(args, lex, tenv, sfenv, funs, globs, rem)
                if (cr is None):
                    return None
                else:
                    return xa_o2_tf_loop(tail(cr), totalset, tstate, funs, ftypes, stypes, globs, mset)
            elif al_equal(hn, "case"):
                if (pairp(args) is None):
                    return None
                else:
                    cr = xa_o2_tf_push_case(tail(args), lex, tenv, sfenv, cons([head(args), lex, tenv, sfenv], rem))
                    if (cr is None):
                        return None
                    else:
                        return xa_o2_tf_loop(tail(cr), totalset, tstate, funs, ftypes, stypes, globs, mset)
            elif al_equal(hn, "let"):
                if ((pairp(args) is None) or (xa_proper_list_p(head(args)) is None)):
                    return None
                else:
                    lr = xa_o2_tf_bind_let(head(args), head(args), lex, tenv, sfenv, lex, tenv, sfenv, tstate, mset, totalset, globs, rem)
                    if (lr is None):
                        return None
                    else:
                        return xa_o2_tf_loop(xa_o2_tf_push_xs(tail(args), nth(1, lr), nth(2, lr), nth(3, lr), nth(4, lr)), totalset, tstate, funs, ftypes, stypes, globs, mset)
            elif al_equal(hn, "let*"):
                if ((pairp(args) is None) or (xa_proper_list_p(head(args)) is None)):
                    return None
                else:
                    lr = xa_o2_tf_push_letstar(head(args), tail(args), lex, tenv, sfenv, tstate, mset, totalset, globs, rem)
                    if (lr is None):
                        return None
                    else:
                        return xa_o2_tf_loop(tail(lr), totalset, tstate, funs, ftypes, stypes, globs, mset)
            elif al_equal(hn, "mv-let"):
                if ((pairp(args) is None) or
                    (pairp(tail(args)) is None) or
                    (xa_proper_list_p(head(args)) is None) or
                    (xa_o2_sc_all_syms_p(head(args)) is None)):
                    return None
                else:
                    vars = head(args)
                    nlex = xa_sym_set_add_list(vars, lex)
                    ntenv = xa_typ_env_shadow(vars, tenv)
                    nsf = xa_o2_sfenv_shadow(vars, sfenv)
                    return xa_o2_tf_loop(cons([nth(1, args), lex, tenv, sfenv], xa_o2_tf_push_xs(tail(tail(args)), nlex, ntenv, nsf, rem)), totalset, tstate, funs, ftypes, stypes, globs, mset)
            elif (al_equal(hn, "lambda") or
                al_equal(hn, "funcall") or
                al_equal(hn, "apply") or
                al_equal(hn, "catch-return") or
                al_equal(hn, "return-val") or
                al_equal(hn, "with-arena") or
                al_equal(hn, "__xa_while") or
                al_equal(hn, "__xa_setq") or
                al_equal(hn, "__xa_uniq") or
                al_truthy(xa_internal_op_name_p(hn))):
                return None
            elif (not (xa_sb_has_p(hn, lex) is None)):
                return None
            else:
                frec = xa_sb_get_val(hn, funs)
                argc = xa_list_len(args)
                if (not (frec is None)):
                    if ((totalset is None) or
                        al_equal(hn, head(tstate)) or
                        (xa_sb_has_p(hn, totalset) is None) or
                        (not al_equal(argc, nth(1, frec)))):
                        return None
                    else:
                        fthit = xa_sb_get_val(hn, ftypes)
                        ptypes = (None if (fthit is None) else head(fthit))
                        if al_truthy(xa_o2_tf_args_match_p(args, ptypes, sfenv, lex, tenv, tstate, totalset, globs)):
                            return xa_o2_tf_loop(xa_o2_tf_push_xs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset)
                        else:
                            return None
                elif ((xa_o2_shadowed_p(hn, lex) is None) and
                    al_truthy(xa_o2_tf_safe_bi_p(hn, args, argc, sfenv, lex, tenv, tstate, totalset, globs))):
                    return xa_o2_tf_loop(xa_o2_tf_push_xs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset)
                else:
                    return None

# Entry point testing whether an expression is provably pure and trap-free (enabling DCE and CSE/LICM hoisting).
def xa_o2_tf_pure_in_p(expr, lex, tenv, sfenv, mset, ctxinfo):
    if (ctxinfo is None):
        return xa_o2_trapfree_pure_p(expr, lex)
    else:
        curfn = nth(0, ctxinfo)
        funs = nth(1, ctxinfo)
        typtbl = nth(3, ctxinfo)
        totalset = xa_nth_safe(4, ctxinfo)
        globs = xa_nth_safe(7, ctxinfo)
        ftypes = (None if (typtbl is None) else head(typtbl))
        stypes = (None if (typtbl is None) else head(tail(typtbl)))
        tstate = [curfn, ftypes, stypes, mset, sym("sound"), funs]
        return xa_o2_tf_loop([[expr, lex, tenv, sfenv]], totalset, tstate, funs, ftypes, stypes, globs, mset)

# Dominating Pure-Call & Pure-Read Common Subexpression Elimination (-O2 CSE)
# Checks whether a type is a non-generic unboxed raw-f64 or raw-i64 struct (which cannot be read via
# generic `vec-ref` CSE).
def xa_o2_cse_raw_struct_p(tp, typtbl):
    if ((stringp(tp) is None) or (typtbl is None)):
        return None
    else:
        stypes = head(tail(typtbl))
        if ((stypes is None) or al_truthy(xa_typ_stypes_generic_p(tp, stypes))):
            return None
        else:
            rec = xa_typ_stypes_rec(tp, stypes)
            if ((rec is None) or (head(rec) < 0)):
                return None
            else:
                return al_or(xa_typ_all_f64_fields_p(tail(rec)), lambda: xa_typ_all_i64_fields_p(tail(rec)))

# Checks whether a type is a boxed struct or ADT whose `vec-ref`/`at` reads are pure and safe for `-O2` CSE.
def xa_o2_cse_boxed_struct_or_adt_p(tp, typtbl):
    if ((stringp(tp) is None) or (typtbl is None)):
        return None
    else:
        stypes = head(tail(typtbl))
        if (stypes is None):
            return None
        else:
            rec = xa_typ_stypes_rec(tp, stypes)
            if (not (rec is None)):
                if (head(rec) < 0):
                    return True
                else:
                    return al_bool((xa_o2_cse_raw_struct_p(tp, typtbl) is None))
            else:
                low = string_downcase(tp)
                dkey = (low if ((al_len(low) >= 5) and al_equal(al_sub(low, 0, 5), "data:")) else (("data:" + al_sub(low, 7, al_len(low))) if ((al_len(low) >= 7) and al_equal(al_sub(low, 0, 7), "struct:")) else ("data:" + low)))
                return xa_sb_has_p(dkey, stypes)

# Queries slot 8 of `ctxinfo` for whether the module defines any raw unboxed structs (conservative `t` if absent).
def xa_o2_ctx_hasraw_p(ctxinfo):
    if (xa_list_len(ctxinfo) < 9):
        return True
    else:
        return al_bool((not (xa_nth_safe(8, ctxinfo) is None)))

# Unary pure builtins (`*-len`, `car`/`cdr`, predicates, `fx-`) eligible for dominating `-O2` CSE.
def xa_o2_cse_bi1_p(hn):
    return xa_str_in(
        hn,
        "len",
        "string-length",
        "vec-len",
        "i64-vec-len",
        "f64-vec-len",
        "f32-vec-len",
        "i32-vec-len",
        "u8-vec-len",
        "slice-len",
        "map-len",
        "car",
        "cdr",
        "cadr",
        "cddr",
        "caar",
        "cdar",
        "null",
        "not",
        "pairp",
        "symbolp",
        "stringp",
        "numberp",
        "vecp",
        "__xa_plain_vec_p",
        "mapp",
        "f64p",
        "slicep",
        "pidp",
        "fx-",
        "i64-vecp",
        "f64-vecp",
        "f32-vecp",
        "i32-vecp",
        "u8-vecp",
        "functionp",
        "futurep"
    )

# Binary pure builtins and container reads (`at`/`vec-ref` on boxed types, `map-get`, `fx*`, comparisons)
# eligible for `-O2` CSE.
def xa_o2_cse_bi2_p(hn, args, rtenv, mset, ctxinfo):
    if al_equal(hn, "at"):
        t0 = xa_o2_rw_infer_typ(head(args), rtenv, mset, ctxinfo)
        hasraw = xa_o2_ctx_hasraw_p(ctxinfo)
        return al_or(
            xa_str_in(t0, "str", "slice", "i32-vec", "u8-vec", "map"),
            lambda: (
                True
                if (al_equal(t0, "vec") and (hasraw is None))
                else xa_o2_cse_boxed_struct_or_adt_p(t0, nth(3, ctxinfo))
            )
        )
    elif al_equal(hn, "vec-ref"):
        t0 = xa_o2_rw_infer_typ(head(args), rtenv, mset, ctxinfo)
        hasraw = xa_o2_ctx_hasraw_p(ctxinfo)
        return (
            True
            if (al_equal(t0, "vec") and (hasraw is None))
            else xa_o2_cse_boxed_struct_or_adt_p(t0, nth(3, ctxinfo))
        )
    else:
        return xa_str_in(
            hn,
            "char-code-at",
            "byte",
            "i32-vec-ref",
            "u8-vec-ref",
            "map-get",
            "get",
            "map-has",
            "has",
            "fx+",
            "fx-",
            "fx*",
            "fx/",
            "fxmod",
            "fx<",
            "fx>",
            "fx<=",
            "fx>=",
            "fx=",
            "fxand",
            "fxor",
            "fxxor",
            "fxshl",
            "fxshr",
            "eq",
            "equal",
            "<",
            ">",
            "<=",
            ">=",
            "=",
            "bytes-skip-ws",
            "bytes-scan-atom",
            "bytes-u32-at"
        )

# Limits `-O2` CSE to scalar, pure non-allocating calls so a temporary cannot drop secondary values.
def xa_o2_cse_op_ok_p(opname, args, argc, oshad, rtenv, mset, ctxinfo):
    if ((ctxinfo is None) or
        al_truthy(xa_o2_special_head_p(opname)) or
        al_truthy(xa_o2_noncall_head_p(opname)) or
        (not (xa_sb_has_p(opname, oshad) is None))):
        return None
    else:
        funs = nth(1, ctxinfo)
        frec = xa_sb_get_val(opname, funs)
        if (not (frec is None)):
            if (not al_equal(argc, nth(1, frec))):
                return None
            elif (xa_o2_funs_pure_raw_p(opname, funs, xa_nth_safe(6, ctxinfo), xa_nth_safe(7, ctxinfo), nth(2, ctxinfo)) is None):
                return None
            else:
                noalloc0 = xa_nth_safe(5, ctxinfo)
                return (
                    xa_o2_function_single_ret_p(opname, funs, nth(7, ctxinfo), xa_nth_safe(9, ctxinfo))
                    if al_truthy(xa_sb_has_p(opname, noalloc0))
                    else None
                )
        elif al_truthy(xa_o2_shadowed_p(opname, oshad)):
            return None
        else:
            binfo = xa_builtin_info(opname)
            if (binfo is None):
                return None
            else:
                rng = xa_builtin_arity_range(opname, head(binfo))
                if ((argc < head(rng)) or ((tail(rng) >= 0) and (argc > tail(rng)))):
                    return None
                elif al_equal(argc, 1):
                    return xa_o2_cse_bi1_p(opname)
                elif al_equal(argc, 2):
                    return xa_o2_cse_bi2_p(opname, args, rtenv, mset, ctxinfo)
                else:
                    return (al_equal(argc, 3) and al_equal(opname, "bytes-find-byte"))

# Validates that all arguments to a CSE candidate are unmutated lexical vars or simple literals and
# collects watched names.
def xa_o2_cse_args_info(args, vname, rtenv, oshad, mset, globs, watched):
    if (args is None):
        return cons(True, watched)
    else:
        a = head(args)
        if ((a is None) or stringp(a) or al_truthy(xa_o2_fixnum_lit_p(a))):
            nw = (
                (cons("nil", watched) if (xa_sb_has_p("nil", oshad) is None) else None)
                if (a is None)
                else watched
            )
            if ((a is None) and (not (xa_sb_has_p("nil", oshad) is None))):
                return None
            else:
                return xa_o2_cse_args_info(tail(args), vname, rtenv, oshad, mset, globs, nw)
        elif symbolp(a):
            nm = str(a)
            if al_equal(nm, "t"):
                if (not (xa_sb_has_p("t", oshad) is None)):
                    return None
                else:
                    return xa_o2_cse_args_info(tail(args), vname, rtenv, oshad, mset, globs, cons("t", watched))
            elif al_equal(nm, "nil"):
                if (not (xa_sb_has_p("nil", oshad) is None)):
                    return None
                else:
                    return xa_o2_cse_args_info(tail(args), vname, rtenv, oshad, mset, globs, cons("nil", watched))
            elif (al_equal(nm, vname) or
                al_truthy(xa_o2_special_head_p(nm)) or
                al_truthy(xa_o2_noncall_head_p(nm)) or
                (not (xa_sb_has_p(nm, mset) is None))):
                return None
            elif ((xa_sb_has_p(nm, rtenv) is None) or (not (xa_sb_get(string_downcase(nm), globs) is None))):
                return None
            else:
                return xa_o2_cse_args_info(tail(args), vname, rtenv, oshad, mset, globs, cons(nm, watched))
        elif (pairp(a) and
            symbolp(head(a)) and
            al_equal(str(head(a)), "quote") and
            pairp(tail(a)) and
            (tail(tail(a)) is None)):
            qv = nth(1, a)
            if ((qv is None) or symbolp(qv) or stringp(qv) or al_truthy(xa_o2_fixnum_lit_p(qv))):
                return xa_o2_cse_args_info(tail(args), vname, rtenv, oshad, mset, globs, watched)
            else:
                return None
        else:
            return None

# Checks whether any sibling parallel `let` binding shadows one of a CSE candidate's watched names.
def xa_o2_cse_other_binds_p(watched, allb, idx, cur):
    if (watched is None):
        return None
    elif al_truthy(xa_o2_let_other_binds_p(allb, idx, cur, head(watched))):
        return True
    else:
        return xa_o2_cse_other_binds_p(tail(watched), allb, idx, cur)

# Tests whether any variable or operator name in a CSE candidate's watched list is shadowed in `shad`.
def xa_o2_cse_any_shad_p(watched, shad):
    if (watched is None):
        return None
    elif (not (xa_sb_has_p(head(watched), shad) is None)):
        return True
    else:
        return xa_o2_cse_any_shad_p(tail(watched), shad)

# Queues `let*` RHSs and body for CSE occurrence search, stopping once a sequential binding shadows a watched name.
def xa_o2_cse_push_letstar(bnds, body, shad, stk, watched):
    if (bnds is None):
        return xa_push_exprs_with(shad, stk, body)
    else:
        b0 = head(bnds)
        s1 = cons(cons(nth(1, b0), shad), stk)
        nshad = xa_avl_put(str(xa_mac_bnd_var(b0)), True, shad)
        if al_truthy(xa_o2_cse_any_shad_p(watched, nshad)):
            return s1
        else:
            return xa_o2_cse_push_letstar(tail(bnds), body, nshad, s1, watched)

# Explicit-stack scan checking whether a dominating CSE RHS expression recurs unshadowed in its scope.
def xa_o2_cse_occurs_loop(stk, rhs, watched):
    if (stk is None):
        return None
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        shad = tail(top)
        if ((pairp(expr) is None) or al_truthy(xa_o2_cse_any_shad_p(watched, shad))):
            return xa_o2_cse_occurs_loop(rem, rhs, watched)
        elif al_truthy(xa_ast_equal_p(expr, rhs)):
            return True
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_cse_occurs_loop(xa_push_exprs_with(shad, rem, expr), rhs, watched)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_cse_occurs_loop(rem, rhs, watched)
                elif al_equal(hn, "let"):
                    bnds = head(args)
                    nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad)
                    s1 = xa_push_let_rhss(bnds, shad, rem)
                    s2 = (
                        s1
                        if al_truthy(xa_o2_cse_any_shad_p(watched, nshad))
                        else xa_push_exprs_with(nshad, s1, tail(args))
                    )
                    return xa_o2_cse_occurs_loop(s2, rhs, watched)
                elif al_equal(hn, "let*"):
                    return xa_o2_cse_occurs_loop(xa_o2_cse_push_letstar(head(args), tail(args), shad, rem, watched), rhs, watched)
                elif al_equal(hn, "mv-let"):
                    nshad = xa_sym_set_add_list(head(args), shad)
                    s1 = cons(cons(nth(1, args), shad), rem)
                    s2 = (
                        s1
                        if al_truthy(xa_o2_cse_any_shad_p(watched, nshad))
                        else xa_push_exprs_with(nshad, s1, tail(tail(args)))
                    )
                    return xa_o2_cse_occurs_loop(s2, rhs, watched)
                elif al_equal(hn, "lambda"):
                    nshad = xa_sym_set_add_list(head(args), shad)
                    s1 = (
                        rem
                        if al_truthy(xa_o2_cse_any_shad_p(watched, nshad))
                        else xa_push_exprs_with(nshad, rem, tail(args))
                    )
                    return xa_o2_cse_occurs_loop(s1, rhs, watched)
                elif al_equal(hn, "cond"):
                    return xa_o2_cse_occurs_loop(xa_push_cond_clauses(args, shad, rem), rhs, watched)
                elif al_equal(hn, "case"):
                    return xa_o2_cse_occurs_loop(cons(cons(head(args), shad), xa_push_case_clauses(tail(args), shad, rem)), rhs, watched)
                elif al_equal(hn, "__xa_setq"):
                    return xa_o2_cse_occurs_loop((cons(cons(nth(1, args), shad), rem) if pairp(tail(args)) else rem), rhs, watched)
                else:
                    return xa_o2_cse_occurs_loop(xa_push_exprs_with(shad, rem, args), rhs, watched)

# Explicit-stack CSE list rewriter replacing repeated pure expressions with their dominating binding variable.
def xa_o2_cse_rw_list(xs, shad, kstk, rhs, repl, watched):
    if (xs is None):
        return xa_o2_cse_rw_cont(None, kstk, rhs, repl, watched)
    else:
        return xa_o2_cse_rw_eval(head(xs), shad, cons([0, None, tail(xs), shad], kstk), rhs, repl, watched)

# Explicit-stack CSE rewriter processing `case` clause bodies while skipping datum keys.
def xa_o2_cse_rw_clauses(cls, shad, kstk, rhs, repl, watched):
    if (cls is None):
        return xa_o2_cse_rw_cont(None, kstk, rhs, repl, watched)
    else:
        cl0 = head(cls)
        return xa_o2_cse_rw_list(tail(cl0), shad, cons([4, None, tail(cls), head(cl0), shad], kstk), rhs, repl, watched)

# Explicit-stack CSE rewriter for `let*` stopping substitution once any watched name is shadowed.
def xa_o2_cse_rw_letstar(bnds, body, shad, kstk, rhs, repl, watched):
    if (bnds is None):
        if al_truthy(xa_o2_cse_any_shad_p(watched, shad)):
            return xa_o2_cse_rw_cont(cons(sym("let*"), cons(None, body)), kstk, rhs, repl, watched)
        else:
            return xa_o2_cse_rw_list(body, shad, cons([1, [sym("let*"), None]], kstk), rhs, repl, watched)
    else:
        b0 = head(bnds)
        return xa_o2_cse_rw_eval(nth(1, b0), shad, cons([2, sym("let*"), None, tail(bnds), body, head(b0), shad, True], kstk), rhs, repl, watched)

# Explicit-stack `-O2` CSE rewriter substituting matching unshadowed subexpressions with the dominating
# variable `repl`.
def xa_o2_cse_rw_eval(expr, shad, kstk, rhs, repl, watched):
    if ((pairp(expr) is None) or al_truthy(xa_o2_cse_any_shad_p(watched, shad))):
        return xa_o2_cse_rw_cont(expr, kstk, rhs, repl, watched)
    elif al_truthy(xa_ast_equal_p(expr, rhs)):
        return xa_o2_cse_rw_cont(repl, kstk, rhs, repl, watched)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_o2_cse_rw_list(expr, shad, kstk, rhs, repl, watched)
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_o2_cse_rw_cont(expr, kstk, rhs, repl, watched)
            else:
                return xa_o2_cse_rw_form(hd, hn, args, shad, kstk, rhs, repl, watched)

# Special-form dispatcher for `-O2` CSE rewriting maintaining shadow sets across `let*`, `mv-let`,
# `lambda`, and `case`.
def xa_o2_cse_rw_form(hd, hn, args, shad, kstk, rhs, repl, watched):
    if al_equal(hn, "let"):
        bnds = head(args)
        if (bnds is None):
            return xa_o2_cse_rw_list(tail(args), shad, cons([1, [hd, None]], kstk), rhs, repl, watched)
        else:
            b0 = head(bnds)
            return xa_o2_cse_rw_eval(nth(1, b0), shad, cons([2, hd, None, tail(bnds), tail(args), head(b0), shad, None], kstk), rhs, repl, watched)
    elif al_equal(hn, "let*"):
        return xa_o2_cse_rw_letstar(head(args), tail(args), shad, kstk, rhs, repl, watched)
    elif al_equal(hn, "cond"):
        if (args is None):
            return xa_o2_cse_rw_cont([hd], kstk, rhs, repl, watched)
        else:
            return xa_o2_cse_rw_list(head(args), shad, cons([3, None, tail(args), shad], cons([1, [hd]], kstk)), rhs, repl, watched)
    elif al_equal(hn, "case"):
        return xa_o2_cse_rw_eval(head(args), shad, cons([5, hd, tail(args), shad], kstk), rhs, repl, watched)
    elif al_equal(hn, "mv-let"):
        vars = head(args)
        nshad = xa_sym_set_add_list(vars, shad)
        return xa_o2_cse_rw_eval(nth(1, args), shad, cons([8, vars, tail(tail(args)), nshad], kstk), rhs, repl, watched)
    elif al_equal(hn, "lambda"):
        nshad = xa_sym_set_add_list(head(args), shad)
        if al_truthy(xa_o2_cse_any_shad_p(watched, nshad)):
            return xa_o2_cse_rw_cont(cons(hd, args), kstk, rhs, repl, watched)
        else:
            return xa_o2_cse_rw_list(tail(args), nshad, cons([1, [hd, head(args)]], kstk), rhs, repl, watched)
    elif al_equal(hn, "__xa_setq"):
        return xa_o2_cse_rw_list(tail(args), shad, cons([1, [hd, head(args)]], kstk), rhs, repl, watched)
    else:
        return xa_o2_cse_rw_list(args, shad, cons([1, [hd]], kstk), rhs, repl, watched)

# Continuation machine for `xa-o2-cse-rw-eval` rebuilding rewritten ASTs after CSE substitution.
def xa_o2_cse_rw_cont(val, kstk, rhs, repl, watched):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_cse_rw_cont(reverse(ndone), rem, rhs, repl, watched)
            else:
                return xa_o2_cse_rw_eval(head(todo), nth(3, fr), cons([0, ndone, tail(todo), nth(3, fr)], rem), rhs, repl, watched)
        elif al_equal(kind, 1):
            return xa_o2_cse_rw_cont(xa_append_fast(nth(1, fr), val), rem, rhs, repl, watched)
        elif al_equal(kind, 2):
            hd = nth(1, fr)
            vsym = nth(5, fr)
            ndone = cons([vsym, val], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            cshad = nth(6, fr)
            isstar = nth(7, fr)
            nshad = (xa_avl_put(str(xa_mac_bnd_var([vsym, None])), True, cshad) if al_truthy(isstar) else cshad)
            if (btodo is None):
                rbnds = reverse(ndone)
                fshad = (nshad if al_truthy(isstar) else xa_sym_set_add_list(xa_o2_let_bnd_names(rbnds, None), cshad))
                if al_truthy(xa_o2_cse_any_shad_p(watched, fshad)):
                    return xa_o2_cse_rw_cont(cons(hd, cons(rbnds, body)), rem, rhs, repl, watched)
                else:
                    return xa_o2_cse_rw_list(body, fshad, cons([1, [hd, rbnds]], rem), rhs, repl, watched)
            else:
                bn = head(btodo)
                return xa_o2_cse_rw_eval(nth(1, bn), nshad, cons([2, hd, ndone, tail(btodo), body, head(bn), nshad, isstar], rem), rhs, repl, watched)
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_cse_rw_cont(reverse(ndone), rem, rhs, repl, watched)
            else:
                return xa_o2_cse_rw_list(head(todo), nth(3, fr), cons([3, ndone, tail(todo), nth(3, fr)], rem), rhs, repl, watched)
        elif al_equal(kind, 4):
            ncl = cons(nth(3, fr), val)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_cse_rw_cont(reverse(ndone), rem, rhs, repl, watched)
            else:
                nxt = head(todo)
                return xa_o2_cse_rw_list(tail(nxt), nth(4, fr), cons([4, ndone, tail(todo), head(nxt), nth(4, fr)], rem), rhs, repl, watched)
        elif al_equal(kind, 5):
            return xa_o2_cse_rw_clauses(nth(2, fr), nth(3, fr), cons([1, [nth(1, fr), val]], rem), rhs, repl, watched)
        else:
            vars = nth(1, fr)
            body = nth(2, fr)
            nshad = nth(3, fr)
            if al_truthy(xa_o2_cse_any_shad_p(watched, nshad)):
                return xa_o2_cse_rw_cont(cons(sym("mv-let"), cons(vars, cons(val, body))), rem, rhs, repl, watched)
            else:
                return xa_o2_cse_rw_list(body, nshad, cons([1, [sym("mv-let"), vars, val]], rem), rhs, repl, watched)

# Attempts dominating CSE for one `let`/`let*` binding: checks eligibility, verifies recurrence, and
# rewrites the scope.
def xa_o2_try_cse_in(vname, rhs, scope, allb, idx, isstar, oshad, rtenv, mset, globs, ctxinfo):
    if (al_equal(vname, "nil") or
        al_equal(vname, "t") or
        (not (xa_sb_has_p(vname, mset) is None)) or
        (not (xa_sb_get(string_downcase(vname), globs) is None))):
        return None
    elif ((pairp(rhs) is None) or (symbolp(head(rhs)) is None)):
        return None
    else:
        opname = str(head(rhs))
        args = tail(rhs)
        argc = xa_list_len(args)
        if (al_equal(opname, vname) or
            (xa_o2_cse_op_ok_p(opname, args, argc, oshad, rtenv, mset, ctxinfo) is None)):
            return None
        else:
            ai = xa_o2_cse_args_info(args, vname, rtenv, oshad, mset, globs, [vname, opname])
            if (ai is None):
                return None
            else:
                watched = tail(ai)
                if ((isstar is None) and al_truthy(xa_o2_cse_other_binds_p(watched, allb, idx, 0))):
                    return None
                elif al_truthy(xa_o2_cse_occurs_loop(xa_push_exprs_with(None, None, scope), rhs, watched)):
                    return xa_o2_cse_rw_list(scope, None, None, rhs, string_to_symbol(vname), watched)
                else:
                    return None

# Tests whether a binding RHS is a cheap constant (nil, fixnum, quoted sym) or unmutated lexical var safe
# for copy propagation.
def xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, tshad, lex):
    if (rhs is None):
        return True
    elif al_truthy(xa_o2_fixnum_lit_p(rhs)):
        return True
    elif (pairp(rhs) and
        symbolp(head(rhs)) and
        al_equal(str(head(rhs)), "quote") and
        pairp(tail(rhs)) and
        (tail(tail(rhs)) is None) and
        symbolp(nth(1, rhs))):
        return True
    elif symbolp(rhs):
        yn = str(rhs)
        if (al_equal(yn, "nil") or (al_equal(yn, "t") and (tshad is None))):
            return True
        elif (al_equal(yn, vname) or al_truthy(xa_o2_special_head_p(yn))):
            return None
        else:
            return (
                al_bool((xa_sb_has_p(yn, mset) is None)) and
                (
                    al_bool((xa_sb_get(string_downcase(yn), globs) is None)) and
                    al_bool((not (xa_sb_has_p(yn, lex) is None)))
                )
            )
    else:
        return None

# Recognizes core special-form heads that cannot be treated as ordinary variables or call targets in `-O2` rewrites.
def xa_o2_special_head_p(hn):
    return xa_str_in(
        hn,
        "if",
        "and",
        "or",
        "progn",
        "__xa_while",
        "catch-return",
        "return-val",
        "values",
        "with-arena",
        "let",
        "let*",
        "cond",
        "case",
        "mv-let",
        "lambda",
        "__xa_setq",
        "quote",
        "__xa_vec_lit",
        "__xa_uniq"
    )

# Extracts the variable name of a symbol copy-prop RHS (returning nil for `nil` or non-symbols) for capture checking.
def xa_o2_copy_prop_sym_name(rhs):
    if symbolp(rhs):
        yn = str(rhs)
        if al_equal(yn, "nil"):
            return None
        else:
            return yn
    else:
        return None

# Names the `-O2` rewriter must never copy-propagate (ctxinfo slot 10): the function's `!T` parameters (from `utbl`)
# and every `let`/`let*` binder initialized by a `(__xa_uniq base ...)` cast anywhere in its body (by name).
def xa_o2_fn_uniq_names(fn, params, body, utbl):
    uhit = (None if (utbl is None) else xa_uq_utbl_get(fn, utbl))
    pu = (None if ((uhit is None) or (tail(uhit) is None)) else head(tail(uhit)))
    return xa_o2_uniq_binders_loop([body], xa_o2_uniq_param_names(params, pu, None))

# Adds every parameter whose `utbl` uniqueness slot is non-nil to the unique-name set.
def xa_o2_uniq_param_names(params, pu, acc):
    if ((params is None) or (pu is None)):
        return acc
    else:
        return xa_o2_uniq_param_names(tail(params), tail(pu), (acc if (head(pu) is None) else xa_avl_put(str(head(params)), True, acc)))

# Recognize a compiler-internal `(__xa_uniq ...)` wrapper marking a uniquely owned FBIP value.
def xa_uq_wrap_p(expr):
    return (
        pairp(expr) and
        (
            symbolp(head(expr)) and
            (al_equal(str(head(expr)), "__xa_uniq") and (pairp(tail(expr)) and pairp(tail(tail(expr)))))
        )
    )

# Adds the binders of a `let`/`let*` binding list whose initializer is a `(__xa_uniq <base> ...)` cast.
def xa_o2_uniq_bnds_add(bnds, acc):
    if (pairp(bnds) is None):
        return acc
    else:
        b = head(bnds)
        return xa_o2_uniq_bnds_add(tail(bnds), (
            xa_avl_put(str(xa_mac_bnd_var(b)), True, acc)
            if (pairp(b) and
                pairp(tail(b)) and
                al_truthy(xa_uq_wrap_p(nth(1, b))) and
                (not (nth(1, nth(1, b)) is None)))
            else acc
        ))

# Explicit-stack walk collecting every unique (`__xa_uniq`-initialized) `let`/`let*` binder in a function body.
def xa_o2_uniq_binders_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if (pairp(x) is None):
            return xa_o2_uniq_binders_loop(rem, acc)
        elif (symbolp(head(x)) and
            (al_equal(str(head(x)), "quote") or al_equal(str(head(x)), "__xa_vec_lit"))):
            return xa_o2_uniq_binders_loop(rem, acc)
        elif (symbolp(head(x)) and
            (al_equal(str(head(x)), "let") or al_equal(str(head(x)), "let*")) and
            pairp(tail(x))):
            return xa_o2_uniq_binders_loop(cons(head(tail(x)), cons(tail(tail(x)), rem)), xa_o2_uniq_bnds_add(head(tail(x)), acc))
        else:
            return xa_o2_uniq_binders_loop(cons(head(x), cons(tail(x), rem)), acc)

# Copy-propagating a unique variable would let every later use of its shared alias reach the consumed `!T`
# value, which codegen still updates in place (`rt_fbip_*`), so such bindings are kept as real copies.
def xa_o2_uniq_sym_p(rhs, ctxinfo):
    return (
        (
            lambda uset:
                (al_bool((not (uset is None))) and al_bool((not (xa_sb_has_p(str(rhs), uset) is None))))
        )(xa_nth_safe(10, ctxinfo))
        if symbolp(rhs)
        else None
    )

# Explicit-stack check ensuring a copy-propagated symbol `yn` is never shadowed or mutated inside the target scope.
def xa_o2_var_not_bound_loop(stk, yn):
    if (stk is None):
        return True
    else:
        expr = head(stk)
        rem = tail(stk)
        if (pairp(expr) is None):
            return xa_o2_var_not_bound_loop(rem, yn)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_var_not_bound_loop(xa_rev_prepend(expr, rem), yn)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_var_not_bound_loop(rem, yn)
                elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                    if al_truthy(xa_euv_bnds_has_p(head(args), yn)):
                        return None
                    else:
                        return xa_o2_var_not_bound_loop(xa_rev_prepend(tail(args), xa_push_mc_rhss(head(args), rem)), yn)
                elif al_equal(hn, "mv-let"):
                    if al_truthy(xa_euv_sym_in_list_p(head(args), yn)):
                        return None
                    else:
                        return xa_o2_var_not_bound_loop(cons(nth(1, args), xa_rev_prepend(tail(tail(args)), rem)), yn)
                elif al_equal(hn, "lambda"):
                    if al_truthy(xa_euv_sym_in_list_p(head(args), yn)):
                        return None
                    else:
                        return xa_o2_var_not_bound_loop(xa_rev_prepend(tail(args), rem), yn)
                elif al_equal(hn, "cond"):
                    return xa_o2_var_not_bound_loop(xa_leaf_cond_push(args, rem), yn)
                elif al_equal(hn, "case"):
                    return xa_o2_var_not_bound_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)), yn)
                elif al_equal(hn, "__xa_setq"):
                    if (pairp(args) and symbolp(head(args)) and al_equal(str(head(args)), yn)):
                        return None
                    else:
                        return xa_o2_var_not_bound_loop((cons(nth(1, args), rem) if pairp(tail(args)) else rem), yn)
                else:
                    return xa_o2_var_not_bound_loop(xa_rev_prepend(args, rem), yn)

# Capture-avoidance guard verifying `yn` is neither rebound nor assigned anywhere in `exprs`.
def xa_o2_var_not_bound_in_p(exprs, yn):
    return xa_o2_var_not_bound_loop(exprs, yn)

# Explicit-stack list substitution helper for `-O2` copy propagation.
def xa_o2_subst_list(xs, shad, kstk, vname, repl):
    if (xs is None):
        return xa_o2_subst_cont(None, kstk, vname, repl)
    else:
        return xa_o2_subst_eval(head(xs), shad, cons([0, None, tail(xs), shad], kstk), vname, repl)

# Explicit-stack substitution helper rewriting `case` clause bodies during `-O2` copy propagation.
def xa_o2_subst_clauses(cls, shad, kstk, vname, repl):
    if (cls is None):
        return xa_o2_subst_cont(None, kstk, vname, repl)
    else:
        cl0 = head(cls)
        return xa_o2_subst_list(tail(cl0), shad, cons([4, None, tail(cls), head(cl0), shad], kstk), vname, repl)

# Explicit-stack `let*` substitution helper tracking sequential shadowing during `-O2` copy propagation.
def xa_o2_subst_letstar(bnds, body, shad, kstk, vname, repl):
    if (bnds is None):
        return xa_o2_subst_list(body, shad, cons([1, [sym("let*"), None]], kstk), vname, repl)
    else:
        b0 = head(bnds)
        return xa_o2_subst_eval(nth(1, b0), shad, cons([2, sym("let*"), None, tail(bnds), body, head(b0), shad, True], kstk), vname, repl)

# Explicit-stack capture-avoiding variable substitution engine replacing unshadowed `vname` with `repl`.
def xa_o2_subst_eval(expr, shad, kstk, vname, repl):
    if symbolp(expr):
        if (al_equal(str(expr), vname) and (xa_sb_has_p(vname, shad) is None)):
            return xa_o2_subst_cont(repl, kstk, vname, repl)
        else:
            return xa_o2_subst_cont(expr, kstk, vname, repl)
    elif (pairp(expr) is None):
        return xa_o2_subst_cont(expr, kstk, vname, repl)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_o2_subst_list(expr, shad, kstk, vname, repl)
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_o2_subst_cont(expr, kstk, vname, repl)
            else:
                return xa_o2_subst_form(hd, hn, args, shad, kstk, vname, repl)

# Identifies control/internal heads (`if`, `progn`, `and`, `or`, `__xa_*`) that are never substituted as
# call-position variables.
def xa_o2_noncall_head_p(hn):
    return al_or(
        xa_str_in(
            hn,
            "if",
            "progn",
            "and",
            "or",
            "__xa_while",
            "values",
            "with-arena",
            "catch-return",
            "return-val"
        ),
        lambda: xa_internal_op_name_p(hn)
    )

# Special-form dispatcher for `-O2` substitution; wraps call-head variable replacements in `(progn repl)`
# to preserve call syntax.
def xa_o2_subst_form(hd, hn, args, shad, kstk, vname, repl):
    if al_equal(hn, "let"):
        bnds = head(args)
        if (bnds is None):
            return xa_o2_subst_list(tail(args), shad, cons([1, [hd, None]], kstk), vname, repl)
        else:
            b0 = head(bnds)
            return xa_o2_subst_eval(nth(1, b0), shad, cons([2, hd, None, tail(bnds), tail(args), head(b0), shad, None], kstk), vname, repl)
    elif al_equal(hn, "let*"):
        return xa_o2_subst_letstar(head(args), tail(args), shad, kstk, vname, repl)
    elif al_equal(hn, "cond"):
        if (args is None):
            return xa_o2_subst_cont([hd], kstk, vname, repl)
        else:
            return xa_o2_subst_list(head(args), shad, cons([3, None, tail(args), shad], cons([1, [hd]], kstk)), vname, repl)
    elif al_equal(hn, "case"):
        return xa_o2_subst_eval(head(args), shad, cons([5, hd, tail(args), shad], kstk), vname, repl)
    elif al_equal(hn, "mv-let"):
        vars = head(args)
        nshad = xa_sym_set_add_list(vars, shad)
        return xa_o2_subst_eval(nth(1, args), shad, cons([8, vars, tail(tail(args)), nshad], kstk), vname, repl)
    elif al_equal(hn, "lambda"):
        nshad = xa_sym_set_add_list(head(args), shad)
        return xa_o2_subst_list(tail(args), nshad, cons([1, [hd, head(args)]], kstk), vname, repl)
    elif al_equal(hn, "__xa_setq"):
        return xa_o2_subst_list(tail(args), shad, cons([1, [hd, head(args)]], kstk), vname, repl)
    else:
        operator = (
            [sym("progn"), repl]
            if (al_equal(hn, vname) and
                (xa_sb_has_p(hn, shad) is None) and
                (xa_o2_special_head_p(hn) is None) and
                (xa_o2_noncall_head_p(hn) is None))
            else hd
        )
        return xa_o2_subst_list(args, shad, cons([1, [operator]], kstk), vname, repl)

# Continuation handler for `xa-o2-subst-eval` rebuilding substituted lists, bindings, and clauses.
def xa_o2_subst_cont(val, kstk, vname, repl):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_subst_cont(reverse(ndone), rem, vname, repl)
            else:
                return xa_o2_subst_eval(head(todo), nth(3, fr), cons([0, ndone, tail(todo), nth(3, fr)], rem), vname, repl)
        elif al_equal(kind, 1):
            return xa_o2_subst_cont(xa_append_fast(nth(1, fr), val), rem, vname, repl)
        elif al_equal(kind, 2):
            hd = nth(1, fr)
            vsym = nth(5, fr)
            ndone = cons([vsym, val], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            cshad = nth(6, fr)
            isstar = nth(7, fr)
            nshad = (xa_avl_put(str(vsym), True, cshad) if al_truthy(isstar) else cshad)
            if (btodo is None):
                rbnds = reverse(ndone)
                fshad = (nshad if al_truthy(isstar) else xa_sym_set_add_list(xa_let_bind_names(rbnds, None), cshad))
                return xa_o2_subst_list(body, fshad, cons([1, [hd, rbnds]], rem), vname, repl)
            else:
                bn = head(btodo)
                return xa_o2_subst_eval(nth(1, bn), nshad, cons([2, hd, ndone, tail(btodo), body, head(bn), nshad, isstar], rem), vname, repl)
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_subst_cont(reverse(ndone), rem, vname, repl)
            else:
                return xa_o2_subst_list(head(todo), nth(3, fr), cons([3, ndone, tail(todo), nth(3, fr)], rem), vname, repl)
        elif al_equal(kind, 4):
            ncl = cons(nth(3, fr), val)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_o2_subst_cont(reverse(ndone), rem, vname, repl)
            else:
                nxt = head(todo)
                return xa_o2_subst_list(tail(nxt), nth(4, fr), cons([4, ndone, tail(todo), head(nxt), nth(4, fr)], rem), vname, repl)
        elif al_equal(kind, 5):
            return xa_o2_subst_clauses(nth(2, fr), nth(3, fr), cons([1, [nth(1, fr), val]], rem), vname, repl)
        else:
            return xa_o2_subst_list(nth(2, fr), nth(3, fr), cons([1, [sym("mv-let"), nth(1, fr), val]], rem), vname, repl)

# Top-level entry point substituting `vname -> repl` across a list of expressions.
def xa_o2_subst_exprs(exprs, vname, repl):
    return xa_o2_subst_list(exprs, None, None, vname, repl)

# Tests whether a binding list introduces a binding for `nm`.
def xa_o2_bnd_names_has_p(bnds, nm):
    if (bnds is None):
        return None
    elif al_equal(str(xa_mac_bnd_var(head(bnds))), nm):
        return True
    else:
        return xa_o2_bnd_names_has_p(tail(bnds), nm)

# Extracts bound variable symbols from a `let`/`let*` binding list (handling typed binders via `xa-mac-bnd-var`).
def xa_o2_let_bnd_names(bnds, acc):
    if (bnds is None):
        return reverse(acc)
    else:
        return xa_o2_let_bnd_names(tail(bnds), cons(xa_mac_bnd_var(head(bnds)), acc))

# Attempts `-O2` copy/constant propagation for a single parallel `let` binding, respecting shadowing and mutation.
def xa_o2_try_copy_prop_let(vname, rhs, allb, idx, body, mset, globs, tshad, lex):
    if ((not (xa_sb_has_p(vname, mset) is None)) or
        al_truthy(xa_o2_let_other_binds_p(allb, idx, 0, vname))):
        return None
    elif (xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, tshad, lex) is None):
        return None
    else:
        yn = xa_o2_copy_prop_sym_name(rhs)
        if ((yn is None) or
            ((xa_o2_let_other_binds_p(allb, idx, 0, yn) is None) and
                al_truthy(xa_o2_var_not_bound_in_p(body, yn)))):
            return cons(True, xa_o2_subst_exprs(body, vname, rhs))
        else:
            return None

# Attempts `-O2` copy/constant propagation for a `let*` binding into its remaining bindings and body.
def xa_o2_try_copy_prop_letstar(vname, rhs, scope, mset, globs, tshad, lex):
    if (not (xa_sb_has_p(vname, mset) is None)):
        return None
    elif (xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, tshad, lex) is None):
        return None
    else:
        yn = xa_o2_copy_prop_sym_name(rhs)
        if ((yn is None) or al_truthy(xa_o2_var_not_bound_in_p(scope, yn))):
            return cons(True, xa_o2_subst_exprs(scope, vname, rhs))
        else:
            return None

# Verifies every binding RHS in a list satisfies `xa-o2-trapfree-pure-p`.
def xa_o2_all_trapfree_pure_rhss_p(bnds, shad):
    if (bnds is None):
        return True
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b)) and al_truthy(xa_o2_trapfree_pure_p(nth(1, b), shad))):
            return xa_o2_all_trapfree_pure_rhss_p(tail(bnds), shad)
        else:
            return None

# Attempts `-O2` slice deforestation/sinking for `(v (slice s i j))`, prepending `__xa_slice_chk` unless
# all paths check bounds.
def xa_o2_try_sink_slice(vname, rhs, scope, mset, globs, rhs_shad, body_shad):
    if (not (xa_o2_shadowed_p("slice", rhs_shad) is None)):
        return None
    else:
        sl = xa_o2_slice_call_p(rhs)
        if (sl is None):
            return None
        else:
            s = nth(0, sl)
            i = nth(1, sl)
            j = nth(2, sl)
            if (al_truthy(xa_o2_simple_imm_p(s, vname, mset, globs, rhs_shad)) and
                al_truthy(xa_o2_simple_imm_p(i, vname, mset, globs, rhs_shad)) and
                al_truthy(xa_o2_simple_imm_p(j, vname, mset, globs, rhs_shad))):
                sn = xa_o2_imm_name(s)
                in_ = xa_o2_imm_name(i)
                jn = xa_o2_imm_name(j)
                shads = cons(None, xa_avl_put(vname, True, body_shad))
                sc = xa_o2_sc_seq(scope, cons(0, 1), shads, None, None, None, None, vname, sn, in_, jn)
                if ((not (sc is None)) and (head(sc) <= 1)):
                    rw = xa_o2_srw_list(scope, shads, None, vname, s, i, j)
                    if al_equal(tail(sc), 2):
                        return rw
                    else:
                        return cons([sym("__xa_slice_chk"), s, i, j], rw)
                else:
                    return None
            else:
                return None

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
        nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad)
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
                    nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad)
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

# Verifies an external argument expression allocates a fresh, unaliased vector (`vec`,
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
                    "i64-vec-make",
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
                    "u8-vec-set"
                )
            else:
                return None

# Pushes a sequence onto the FBIP flat-vector linear-ownership stack, forwarding `tail` only to the last form.
def xa_o2_vlin_push_seq(xs, tail_2, active, shad, stk):
    if (xs is None):
        return stk
    elif (tail(xs) is None):
        return cons([head(xs), tail_2, active, shad], stk)
    else:
        return xa_o2_vlin_push_seq(tail(xs), tail_2, active, shad, cons([head(xs), None, active, shad], stk))

# Pushes non-tail expressions onto the FBIP flat-vector linear-ownership stack.
def xa_o2_vlin_push_nontail(xs, active, shad, stk):
    if (xs is None):
        return stk
    else:
        return xa_o2_vlin_push_nontail(tail(xs), active, shad, cons([head(xs), None, active, shad], stk))

# Pushes all self-TCO arguments except flat-vector parameter `k` as non-tail non-escape checks.
def xa_o2_vlin_push_other_args(args, idx, k, active, shad, stk):
    if (args is None):
        return stk
    elif al_equal(idx, k):
        return xa_o2_vlin_push_other_args(tail(args), (idx + 1), k, active, shad, stk)
    else:
        return xa_o2_vlin_push_other_args(tail(args), (idx + 1), k, active, shad, cons([head(args), None, active, shad], stk))

# Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP flat-vector linearity stack.
def xa_o2_vlin_push_cond(cls, tail_2, active, shad, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            s1 = (xa_o2_vlin_push_seq(tail(cl), tail_2, active, shad, stk) if pairp(tail(cl)) else stk)
            return xa_o2_vlin_push_cond(tail(cls), tail_2, active, shad, cons([head(cl), None, active, shad], s1))

# Validates and pushes `case` clause bodies onto the FBIP flat-vector linearity stack.
def xa_o2_vlin_push_case(cls, tail_2, active, shad, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            return xa_o2_vlin_push_case(tail(cls), tail_2, active, shad, xa_o2_vlin_push_seq(tail(cl), tail_2, active, shad, stk))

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
        return cons(True, xa_o2_vlin_push_seq(lbody, tail_2, active, shad, rem))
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
            al_equal(op, "u8-vec-set")):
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
                return xa_o2_vlin_loop(xa_o2_vlin_push_nontail(expr, active, shad, rem), fname, arity, k, funs, has_reuse)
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
                        return xa_o2_vlin_loop(xa_o2_vlin_push_nontail(args, None, shad, rem), fname, arity, k, funs, has_reuse)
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
                        return xa_o2_vlin_loop(xa_o2_vlin_push_nontail(args, active, shad, rem), fname, arity, k, funs, has_reuse)
                elif (al_equal(hn, "and") or al_equal(hn, "or") or al_equal(hn, "progn")):
                    return xa_o2_vlin_loop(xa_o2_vlin_push_seq(args, tail_2, active, shad, rem), fname, arity, k, funs, has_reuse)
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
                        cr = xa_o2_vlin_push_case(tail(args), tail_2, active, shad, cons([head(args), None, active, shad], rem))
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
                        s1 = xa_o2_vlin_push_seq(tail(args), tail_2, nact, nshad, rem)
                        return xa_o2_vlin_loop(xa_o2_vlin_push_nontail(xa_o2_collect_rhss(bnds, None), active, shad, s1), fname, arity, k, funs, has_reuse)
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
                        s1 = xa_o2_vlin_push_seq(tail(tail(args)), tail_2, nact, nshad, rem)
                        return xa_o2_vlin_loop(cons([nth(1, args), None, active, shad], s1), fname, arity, k, funs, has_reuse)
                elif al_equal(hn, "lambda"):
                    if ((pairp(args) is None) or
                        (al_truthy(active) and
                            (not al_truthy(xa_euv_sym_in_list_p(head(args), active))) and
                            al_truthy(xa_exprs_use_var_p(tail(args), active)))):
                        return None
                    else:
                        nshad = xa_sym_set_add_list(head(args), shad)
                        return xa_o2_vlin_loop(xa_o2_vlin_push_nontail(tail(args), None, nshad, rem), fname, arity, k, funs, has_reuse)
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
                                s1 = xa_o2_vlin_push_other_args(args, 0, k, active, shad, rem)
                                s2 = (s1 if al_equal(kind, 0) else xa_o2_vlin_push_nontail(tail(akres), active, shad, s1))
                                return xa_o2_vlin_loop(s2, fname, arity, k, funs, nreuse)
                    else:
                        return xa_o2_vlin_loop(xa_o2_vlin_push_nontail(args, active, shad, rem), fname, arity, k, funs, has_reuse)

# Verifies whether parameter `k` of a function satisfies FBIP flat-vector linear ownership across its body.
def xa_o2_check_vlin_body(fname, arity, k, pname, params, body, funs):
    shad0 = xa_sym_set_add_list(params, None)
    return xa_o2_vlin_loop(xa_o2_vlin_push_seq(body, True, pname, shad0, None), fname, arity, k, funs, None)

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
                return xa_o2_vlin_scan_loop(xa_o2_rlin_push3(expr, shad, lshad, rem), curfn, mod, tbl)
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    return xa_o2_vlin_scan_loop(rem, curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("case")):
                    return xa_o2_vlin_scan_loop(cons([head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("let")):
                    bnds = head(args)
                    s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem)
                    bnames = xa_o2_let_bnd_names(bnds, None)
                    nshad = xa_sym_set_add_list(bnames, shad)
                    nlshad = xa_sym_set_add_list(bnames, lshad)
                    return xa_o2_vlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("let*")):
                    res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem)
                    return xa_o2_vlin_scan_loop(xa_o2_rlin_push3(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("mv-let")):
                    s1 = cons([nth(1, args), shad, lshad], rem)
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_vlin_scan_loop(xa_o2_rlin_push3(tail(tail(args)), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(__xar_case_k, sym("lambda")):
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_vlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, rem), curfn, mod, tbl)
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
                            return xa_o2_vlin_scan_loop(xa_o2_rlin_push3(args, shad, lshad, rem), curfn, mod, tbl2)
                    else:
                        tbl2 = (
                            xa_o2_vlin_record_call(hn, args, curfn, shad, lshad, mod, tbl)
                            if (xa_sb_has_p(hn, shad) is None)
                            else tbl
                        )
                        return xa_o2_vlin_scan_loop(xa_o2_rlin_push3(args, shad, lshad, rem), curfn, mod, tbl2)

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
            stk0 = xa_o2_rlin_push3(body, shad0, None, None)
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

# Extracts proven linear-ownership parameter name lists for called, non-escaped functions (shared by `vlin`
# and `rlin`).
def xa_o2_vlin_finalize(names, funs, rawtbl, out):
    if (names is None):
        return out
    else:
        fn = head(names)
        hit = xa_sb_get(fn, rawtbl)
        if (hit is None):
            return xa_o2_vlin_finalize(tail(names), funs, rawtbl, out)
        else:
            ent = tail(hit)
            if (al_equal(nth(0, ent), 1) and al_equal(nth(1, ent), 0)):
                params = nth(2, tail(xa_sb_get(fn, funs)))
                pnames = xa_o2_lin_collect_names(params, nth(2, ent), None)
                if (pnames is None):
                    return xa_o2_vlin_finalize(tail(names), funs, rawtbl, out)
                else:
                    return xa_o2_vlin_finalize(tail(names), funs, rawtbl, xa_sb_put(fn, pnames, out))
            else:
                return xa_o2_vlin_finalize(tail(names), funs, rawtbl, out)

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

# Recognizes pass-through (`0`) or in-place updatable (`1`: `map-put`/`put`) self-TCO arguments for HAMT map FBIP.
def xa_o2_mlin_self_arg_k(ak, active, shad, funs):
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
        elif ((al_equal(op, "map-put") or al_equal(op, "put")) and
            al_truthy(xa_o2_is_var_p(head(args), active))):
            return cons(1, [nth(1, args), nth(2, args)])
        else:
            return None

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
                                s2 = (s1 if al_equal(kind, 0) else xa_o2_mlin_push_nontail(tail(akres), active, shad, None, s1))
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
                return xa_o2_mlin_scan_loop(xa_o2_rlin_push3(expr, shad, lshad, rem), curfn, mod, tbl)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_mlin_scan_loop(rem, curfn, mod, tbl)
                elif al_equal(hn, "case"):
                    return xa_o2_mlin_scan_loop(cons([head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod, tbl)
                elif al_equal(hn, "let"):
                    bnds = head(args)
                    s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem)
                    bnames = xa_o2_let_bnd_names(bnds, None)
                    nshad = xa_sym_set_add_list(bnames, shad)
                    nlshad = xa_sym_set_add_list(bnames, lshad)
                    return xa_o2_mlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(hn, "let*"):
                    res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem)
                    return xa_o2_mlin_scan_loop(xa_o2_rlin_push3(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod, tbl)
                elif al_equal(hn, "mv-let"):
                    s1 = cons([nth(1, args), shad, lshad], rem)
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_mlin_scan_loop(xa_o2_rlin_push3(tail(tail(args)), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(hn, "lambda"):
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_mlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, rem), curfn, mod, tbl)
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
                    return xa_o2_mlin_scan_loop(xa_o2_rlin_push3(args, shad, lshad, rem), curfn, mod, tbl2)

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
            stk0 = xa_o2_rlin_push3(body, shad0, None, None)
            tbl2 = xa_o2_mlin_scan_loop(stk0, fn, mod, tbl)
            return xa_o2_mlin_scan_defuns(tail(names), mod, tbl2)

# Extracts proven HAMT map linear-ownership parameter lists for called, non-escaped functions.
def xa_o2_mlin_finalize(names, funs, rawtbl, out):
    if (names is None):
        return out
    else:
        fn = head(names)
        hit = xa_sb_get(fn, rawtbl)
        if (hit is None):
            return xa_o2_mlin_finalize(tail(names), funs, rawtbl, out)
        else:
            ent = tail(hit)
            if (al_equal(nth(0, ent), 1) and al_equal(nth(1, ent), 0)):
                params = nth(2, tail(xa_sb_get(fn, funs)))
                pnames = xa_o2_lin_collect_names(params, nth(2, ent), None)
                if (pnames is None):
                    return xa_o2_mlin_finalize(tail(names), funs, rawtbl, out)
                else:
                    return xa_o2_mlin_finalize(tail(names), funs, rawtbl, xa_sb_put(fn, pnames, out))
            else:
                return xa_o2_mlin_finalize(tail(names), funs, rawtbl, out)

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

# Pushes a sequence onto the FBIP `rlin` stack, passing `tail` only to the last expression.
def xa_o2_rlin_push_seq(xs, tail_2, active, shad, stk):
    if (xs is None):
        return stk
    elif (tail(xs) is None):
        return cons([head(xs), tail_2, active, shad], stk)
    else:
        return xa_o2_rlin_push_seq(tail(xs), tail_2, active, shad, cons([head(xs), None, active, shad], stk))

# Pushes non-tail expressions onto the FBIP `rlin` stack.
def xa_o2_rlin_push_nontail(xs, active, shad, stk):
    if (xs is None):
        return stk
    else:
        return xa_o2_rlin_push_nontail(tail(xs), active, shad, cons([head(xs), None, active, shad], stk))

# Collects all arguments of a self-TCO call except the accumulator at parameter index `k`.
def xa_o2_rlin_other_args(args, idx, k, acc):
    if (args is None):
        return reverse(acc)
    elif al_equal(idx, k):
        return xa_o2_rlin_other_args(tail(args), (idx + 1), k, acc)
    else:
        return xa_o2_rlin_other_args(tail(args), (idx + 1), k, cons(head(args), acc))

# Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP `rlin` stack.
def xa_o2_rlin_push_cond(cls, tail_2, active, shad, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            s1 = (xa_o2_rlin_push_seq(tail(cl), tail_2, active, shad, stk) if pairp(tail(cl)) else stk)
            return xa_o2_rlin_push_cond(tail(cls), tail_2, active, shad, cons([head(cl), None, active, shad], s1))

# Validates and pushes `case` clause bodies onto the FBIP `rlin` stack.
def xa_o2_rlin_push_case(cls, tail_2, active, shad, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            return xa_o2_rlin_push_case(tail(cls), tail_2, active, shad, xa_o2_rlin_push_seq(tail(cl), tail_2, active, shad, stk))

# Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP `rlin` accumulator.
def xa_o2_rlin_letstar_step(bnds, lbody, tail_2, active, shad, rem):
    if (bnds is None):
        return cons(True, xa_o2_rlin_push_seq(lbody, tail_2, active, shad, rem))
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (symbolp(head(b0)) is None) or (pairp(tail(b0)) is None)):
            return None
        else:
            v0 = str(head(b0))
            nact = (None if (al_truthy(active) and al_equal(v0, active)) else active)
            nshad = xa_avl_put(v0, True, shad)
            return xa_o2_rlin_letstar_step(tail(bnds), lbody, tail_2, nact, nshad, cons([nth(1, b0), None, active, shad], rem))

# Recognizes `(cons elem active)` accumulator extension in a self-TCO call.
def xa_o2_rlin_cons_of_p(expr, active, shad):
    return (
        (
            (
                (
                    (xa_o2_is_var_p(nth(2, expr), active) if al_equal(xa_list_len(tail(expr)), 2) else None)
                    if (xa_sb_has_p("cons", shad) is None)
                    else None
                )
                if al_equal(str(head(expr)), "cons")
                else None
            )
            if symbolp(head(expr))
            else None
        )
        if pairp(expr)
        else None
    )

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
                return xa_o2_rlin_loop(xa_o2_rlin_push_nontail(expr, active, shad, rem), fname, arity, k, has_rev)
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
                    return xa_o2_rlin_loop(xa_o2_rlin_push_seq(args, tail_2, active, shad, rem), fname, arity, k, has_rev)
                elif al_equal(hn, "cond"):
                    cr = xa_o2_rlin_push_cond(args, tail_2, active, shad, rem)
                    if (cr is None):
                        return None
                    else:
                        return xa_o2_rlin_loop(tail(cr), fname, arity, k, has_rev)
                elif al_equal(hn, "case"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        cr = xa_o2_rlin_push_case(tail(args), tail_2, active, shad, cons([head(args), None, active, shad], rem))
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
                        bnames = xa_o2_let_bnd_names(bnds, None)
                        nact = (None if al_truthy(xa_euv_sym_in_list_p(bnames, active)) else active)
                        nshad = xa_sym_set_add_list(bnames, shad)
                        s1 = xa_o2_rlin_push_seq(tail(args), tail_2, nact, nshad, rem)
                        return xa_o2_rlin_loop(xa_o2_rlin_push_nontail(xa_o2_collect_rhss(bnds, None), active, shad, s1), fname, arity, k, has_rev)
                elif al_equal(hn, "let*"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        lr = xa_o2_rlin_letstar_step(head(args), tail(args), tail_2, active, shad, rem)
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
                        s1 = xa_o2_rlin_push_seq(tail(tail(args)), tail_2, nact, nshad, rem)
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
                            return xa_o2_rlin_loop(xa_o2_rlin_push_nontail(tail(vr), active, shad, rem), fname, arity, k, True)
                    else:
                        return xa_o2_rlin_loop(xa_o2_rlin_push_nontail(args, active, shad, rem), fname, arity, k, has_rev)
                elif (al_equal(hn, fname) and (xa_sb_has_p(hn, shad) is None)):
                    if ((tail_2 is None) or (not al_equal(xa_list_len(args), arity))):
                        return None
                    else:
                        ak = nth(k, args)
                        others = xa_o2_rlin_other_args(args, 0, k, None)
                        if al_truthy(xa_o2_is_var_p(ak, active)):
                            if al_truthy(xa_exprs_use_var_p(others, active)):
                                return None
                            else:
                                return xa_o2_rlin_loop(xa_o2_rlin_push_nontail(others, active, shad, rem), fname, arity, k, has_rev)
                        elif al_truthy(xa_o2_rlin_cons_of_p(ak, active, shad)):
                            e = nth(1, ak)
                            if (al_truthy(xa_exprs_use_var_p([e], active)) or al_truthy(xa_exprs_use_var_p(others, active))):
                                return None
                            else:
                                return xa_o2_rlin_loop(xa_o2_rlin_push_nontail(cons(e, others), active, shad, rem), fname, arity, k, has_rev)
                        else:
                            return None
                else:
                    return xa_o2_rlin_loop(xa_o2_rlin_push_nontail(args, active, shad, rem), fname, arity, k, has_rev)

# Verifies whether parameter `k` qualifies for FBIP in-place `reverse` across its function body.
def xa_o2_check_rlin_body(fname, arity, k, pname, params, body):
    shad0 = xa_sym_set_add_list(params, None)
    return xa_o2_rlin_loop(xa_o2_rlin_push_seq(body, True, pname, shad0, None), fname, arity, k, None)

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

# Pushes expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
def xa_o2_rlin_push3(xs, shad, lshad, stk):
    if (xs is None):
        return stk
    else:
        return xa_o2_rlin_push3(tail(xs), shad, lshad, cons([head(xs), shad, lshad], stk))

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
            return xa_o2_rlin_push_cond3(tail(cls), shad, lshad, xa_o2_rlin_push3(cl, shad, lshad, stk))
        else:
            return xa_o2_rlin_push_cond3(tail(cls), shad, lshad, stk)

# Pushes all `case` clause bodies paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
def xa_o2_rlin_push_case3(cls, shad, lshad, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_o2_rlin_push_case3(tail(cls), shad, lshad, xa_o2_rlin_push3(tail(cl), shad, lshad, stk))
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

# Tests whether a self-call passes accumulator `pn` directly or via `(cons _ pn)`.
def xa_o2_rlin_self_pass_p(arg, pn, shad):
    return al_or(xa_o2_is_var_p(arg, pn), lambda: xa_o2_rlin_cons_of_p(arg, pn, shad))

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
                return xa_o2_rlin_scan_loop(xa_o2_rlin_push3(expr, shad, lshad, rem), curfn, mod, tbl)
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_rlin_scan_loop(rem, curfn, mod, tbl)
                elif al_equal(hn, "case"):
                    return xa_o2_rlin_scan_loop(cons([head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod, tbl)
                elif al_equal(hn, "let"):
                    bnds = head(args)
                    s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem)
                    bnames = xa_o2_let_bnd_names(bnds, None)
                    nshad = xa_sym_set_add_list(bnames, shad)
                    nlshad = xa_sym_set_add_list(bnames, lshad)
                    return xa_o2_rlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(hn, "let*"):
                    res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem)
                    return xa_o2_rlin_scan_loop(xa_o2_rlin_push3(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod, tbl)
                elif al_equal(hn, "mv-let"):
                    s1 = cons([nth(1, args), shad, lshad], rem)
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_rlin_scan_loop(xa_o2_rlin_push3(tail(tail(args)), nshad, nlshad, s1), curfn, mod, tbl)
                elif al_equal(hn, "lambda"):
                    nshad = xa_sym_set_add_list(head(args), shad)
                    nlshad = xa_sym_set_add_list(head(args), lshad)
                    return xa_o2_rlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, rem), curfn, mod, tbl)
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
                    return xa_o2_rlin_scan_loop(xa_o2_rlin_push3(args, shad, lshad, rem), curfn, mod, tbl2)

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
            stk0 = xa_o2_rlin_push3(body, shad0, None, None)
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

# Scans all module functions to detect whether any raw unboxed struct is constructed.
def xa_o2_has_raw_struct_defuns(names, funs):
    if (names is None):
        return None
    else:
        frec = tail(xa_sb_get(head(names), funs))
        if al_truthy(xa_o2_has_raw_struct_loop(nth(3, frec))):
            return True
        else:
            return xa_o2_has_raw_struct_defuns(tail(names), funs)

# Reports whether the module (or separate `.xao` build) may hold raw unboxed structs, guarding generic
# `vec-ref` assumptions.
def xa_o2_mod_has_raw_struct_p(mod):
    return (
        True
        if (al_len(xa_cmod_xcmobjpfx(mod)) > 0)
        else al_or(
            xa_o2_has_raw_struct_defuns(xa_cmod_xcmfunord(mod), xa_cmod_xcmfuns(mod)),
            lambda: xa_o2_has_raw_struct_loop(xa_cmod_xcmtops(mod))
        )
    )

# Unary builtins guaranteed never to allocate heap memory or trigger GC.
def xa_o2_noalloc_builtin1_p(hn):
    return xa_str_in(
        hn,
        "car",
        "cdr",
        "cadr",
        "cddr",
        "caar",
        "cdar",
        "null",
        "not",
        "pairp",
        "symbolp",
        "stringp",
        "numberp",
        "vecp",
        "__xa_plain_vec_p",
        "mapp",
        "slicep",
        "pidp",
        "f64p",
        "i64-vecp",
        "f64-vecp",
        "f32-vecp",
        "i32-vecp",
        "u8-vecp",
        "functionp",
        "futurep",
        "fx-",
        "string-length",
        "vec-len",
        "map-len",
        "slice-len",
        "i64-vec-len",
        "f64-vec-len",
        "f32-vec-len",
        "i32-vec-len",
        "u8-vec-len",
        "u8-vec-sum",
        "len",
        "length",
        "char-code"
    )

# Binary builtins guaranteed never to allocate heap memory (limiting `vec-ref` to slot 0 tag reads where
# boxing cannot occur).
def xa_o2_noalloc_builtin2_p(hn, args, hasraw):
    if al_equal(hn, "vec-ref"):
        return al_equal(nth(1, args), 0)
    else:
        return xa_str_in(
            hn,
            "eq",
            "fx+",
            "fx-",
            "fx*",
            "fx/",
            "fxmod",
            "fx<",
            "fx>",
            "fx<=",
            "fx>=",
            "fx=",
            "fxand",
            "fxor",
            "fxxor",
            "fxshl",
            "fxshr",
            "char-code-at",
            "byte",
            "bytes-skip-ws",
            "bytes-scan-atom",
            "i32-vec-ref",
            "u8-vec-ref"
        )

# Dispatches non-allocating builtin checks by arity (1-arg, 2-arg, and 3-arg byte/u8-vec find).
def xa_o2_noalloc_builtin_p(hn, args, hasraw):
    argc = xa_list_len(args)
    if al_equal(argc, 1):
        return xa_o2_noalloc_builtin1_p(hn)
    elif al_equal(argc, 2):
        return xa_o2_noalloc_builtin2_p(hn, args, hasraw)
    else:
        return (
            xa_str_in(hn, "bytes-find-byte", "u8-vec-find", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p")
            if al_equal(argc, 3)
            else None
        )

# Validates and pushes all `cond` test and body expressions onto the `-O2` non-allocating checker stack.
def xa_o2_noalloc_push_cond(cls, shad, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            return xa_o2_noalloc_push_cond(tail(cls), shad, xa_push_exprs_with(shad, stk, cl))

# Validates and pushes all `case` clause bodies onto the `-O2` non-allocating checker stack.
def xa_o2_noalloc_push_case(cls, shad, stk):
    if (cls is None):
        return cons(True, stk)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return None
        else:
            return xa_o2_noalloc_push_case(tail(cls), shad, xa_push_exprs_with(shad, stk, tail(cl)))

# Sequentially pushes `let*` RHSs and extends `shad` for `-O2` non-allocating body analysis.
def xa_o2_noalloc_letstar_step(bnds, lbody, shad, rem):
    if (bnds is None):
        return cons(True, xa_push_exprs_with(shad, rem, lbody))
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (symbolp(head(b0)) is None) or (pairp(tail(b0)) is None)):
            return None
        else:
            nshad = xa_avl_put(str(head(b0)), True, shad)
            return xa_o2_noalloc_letstar_step(tail(bnds), lbody, nshad, cons(cons(nth(1, b0), shad), rem))

# Explicit-stack verifier checking that every call in a function body is a non-allocating builtin or in `curset`.
def xa_o2_noalloc_body_loop(stk, funs, curset, hasraw):
    if (stk is None):
        return True
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        shad = tail(top)
        if (pairp(expr) is None):
            return xa_o2_noalloc_body_loop(rem, funs, curset, hasraw)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return None
            else:
                hn = str(hd)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_o2_noalloc_body_loop(rem, funs, curset, hasraw)
                elif (al_equal(hn, "if") or
                    al_equal(hn, "progn") or
                    al_equal(hn, "and") or
                    al_equal(hn, "or") or
                    al_equal(hn, "values") or
                    al_equal(hn, "__xa_while")):
                    return xa_o2_noalloc_body_loop(xa_push_exprs_with(shad, rem, args), funs, curset, hasraw)
                elif al_equal(hn, "cond"):
                    cr = xa_o2_noalloc_push_cond(args, shad, rem)
                    if (cr is None):
                        return None
                    else:
                        return xa_o2_noalloc_body_loop(tail(cr), funs, curset, hasraw)
                elif al_equal(hn, "case"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        cr = xa_o2_noalloc_push_case(tail(args), shad, cons(cons(head(args), shad), rem))
                        if (cr is None):
                            return None
                        else:
                            return xa_o2_noalloc_body_loop(tail(cr), funs, curset, hasraw)
                elif al_equal(hn, "let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (xa_o2_vlin_let_bnds_ok_p(head(args)) is None)):
                        return None
                    else:
                        bnds = head(args)
                        s1 = xa_push_let_rhss(bnds, shad, rem)
                        nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad)
                        return xa_o2_noalloc_body_loop(xa_push_exprs_with(nshad, s1, tail(args)), funs, curset, hasraw)
                elif al_equal(hn, "let*"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        lr = xa_o2_noalloc_letstar_step(head(args), tail(args), shad, rem)
                        if (lr is None):
                            return None
                        else:
                            return xa_o2_noalloc_body_loop(tail(lr), funs, curset, hasraw)
                elif al_equal(hn, "mv-let"):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (pairp(tail(tail(args))) is None) or
                        (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return None
                    else:
                        nshad = xa_sym_set_add_list(head(args), shad)
                        s1 = xa_push_exprs_with(nshad, cons(cons(nth(1, args), shad), rem), tail(tail(args)))
                        return xa_o2_noalloc_body_loop(s1, funs, curset, hasraw)
                elif al_equal(hn, "__xa_setq"):
                    if ((pairp(args) is None) or
                        (symbolp(head(args)) is None) or
                        (pairp(tail(args)) is None) or
                        (not (tail(tail(args)) is None))):
                        return None
                    else:
                        return xa_o2_noalloc_body_loop(cons(cons(nth(1, args), shad), rem), funs, curset, hasraw)
                elif (al_equal(hn, "lambda") or
                    al_equal(hn, "catch-return") or
                    al_equal(hn, "return-val") or
                    al_equal(hn, "funcall") or
                    al_equal(hn, "apply")):
                    return None
                elif (not (xa_sb_has_p(hn, shad) is None)):
                    return None
                else:
                    frec = xa_sb_get_val(hn, funs)
                    if (not (frec is None)):
                        if (not al_equal(xa_list_len(args), nth(1, frec))):
                            return None
                        elif (curset is None):
                            if ((not al_equal(head(frec), 0)) and (not (nth(3, frec) is None))):
                                return xa_o2_noalloc_body_loop(xa_push_exprs_with(shad, rem, args), funs, curset, hasraw)
                            else:
                                return None
                        elif al_truthy(xa_sb_has_p(hn, curset)):
                            return xa_o2_noalloc_body_loop(xa_push_exprs_with(shad, rem, args), funs, curset, hasraw)
                        else:
                            return None
                    elif al_truthy(xa_o2_noalloc_builtin_p(hn, args, hasraw)):
                        return xa_o2_noalloc_body_loop(xa_push_exprs_with(shad, rem, args), funs, curset, hasraw)
                    else:
                        return None

# Checks whether a function body performs zero heap allocations under the current candidate `noalloc` set.
def xa_o2_noalloc_body_ok_p(params, body, funs, curset, hasraw):
    shad0 = xa_sym_set_add_list(params, None)
    return xa_o2_noalloc_body_loop(xa_push_exprs_with(shad0, None, body), funs, curset, hasraw)

# Builds a per-function `(boxed cset mset)` cache table once for all non-empty function bodies in the module.
def xa_o2_mres_build(names, funs, acc):
    if (names is None):
        return acc
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        body = (None if (frec is None) else nth(3, frec))
        if (body is None):
            return xa_o2_mres_build(tail(names), funs, acc)
        else:
            return xa_o2_mres_build(tail(names), funs, xa_sb_put(fn, xa_analyze_fn_body_with(nth(2, frec), body), acc))

# Optimistically seeds unmutated, uncaptured functions whose bodies use only non-allocating builtins and
# direct user calls, reusing precomputed `mres-tbl` entries when available.
def xa_o2_noalloc_seed_with(names, funs, hasraw, mres_tbl, cands, candlist):
    if (names is None):
        return cons(cands, candlist)
    else:
        fn = head(names)
        if al_equal(al_len(fn), 0):
            return xa_o2_noalloc_seed_with(tail(names), funs, hasraw, mres_tbl, cands, candlist)
        else:
            frec = xa_sb_get_val(fn, funs)
            if (al_equal(head(frec), 0) or (nth(3, frec) is None)):
                return xa_o2_noalloc_seed_with(tail(names), funs, hasraw, mres_tbl, cands, candlist)
            else:
                params = nth(2, frec)
                body = nth(3, frec)
                mhit = xa_sb_get_val(fn, mres_tbl)
                mres = (mhit if (not (mhit is None)) else xa_analyze_fn_body_with(params, body))
                if ((head(mres) is None) and
                    (nth(1, mres) is None) and
                    al_truthy(xa_o2_noalloc_body_ok_p(params, body, funs, None, hasraw))):
                    return xa_o2_noalloc_seed_with(tail(names), funs, hasraw, mres_tbl, xa_sb_put(fn, True, cands), cons(fn, candlist))
                else:
                    return xa_o2_noalloc_seed_with(tail(names), funs, hasraw, mres_tbl, cands, candlist)

# Prunes any candidate function that calls a callee no longer in the `noalloc` set, tracking whether the set shrank.
def xa_o2_noalloc_fixpt_step(todo, funs, curset, hasraw, nextset, nextlist, changed):
    if (todo is None):
        if al_truthy(changed):
            return xa_o2_noalloc_fixpt(nextlist, funs, nextset, hasraw)
        else:
            return curset
    else:
        fn = head(todo)
        frec = xa_sb_get_val(fn, funs)
        if al_truthy(xa_o2_noalloc_body_ok_p(nth(2, frec), nth(3, frec), funs, curset, hasraw)):
            return xa_o2_noalloc_fixpt_step(tail(todo), funs, curset, hasraw, xa_sb_put(fn, True, nextset), cons(fn, nextlist), changed)
        else:
            return xa_o2_noalloc_fixpt_step(tail(todo), funs, curset, hasraw, nextset, nextlist, True)

# Greatest-fixpoint loop converging on the exact set of inter-procedurally non-allocating functions.
def xa_o2_noalloc_fixpt(candlist, funs, curset, hasraw):
    if (candlist is None):
        return None
    else:
        return xa_o2_noalloc_fixpt_step(candlist, funs, curset, hasraw, None, None, None)

# Top-level `-O2` non-allocating function analysis (`noalloc`) reusing precomputed `mres-tbl` entries.
def xa_o2_compute_noalloc_with(mod, hasraw, mres_tbl):
    sr = xa_o2_noalloc_seed_with(xa_cmod_xcmfunord(mod), xa_cmod_xcmfuns(mod), hasraw, mres_tbl, None, None)
    return xa_o2_noalloc_fixpt(tail(sr), xa_cmod_xcmfuns(mod), head(sr), hasraw)

# Seeds pure, unmutated, uncaptured functions whose return types match their bodies into the totality worklist,
# reusing precomputed `mres-tbl` entries when available.
def xa_o2_total_seed_cands_with(names, funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, acc):
    if (names is None):
        return reverse(acc)
    else:
        fn = head(names)
        if (xa_o2_funs_pure_raw_p(fn, funs, fncaps, globs, tfn) is None):
            return xa_o2_total_seed_cands_with(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, acc)
        else:
            frec = xa_sb_get_val(fn, funs)
            params = nth(2, frec)
            body = nth(3, frec)
            if (xa_proper_list_p(body) is None):
                return xa_o2_total_seed_cands_with(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, acc)
            else:
                mhit = xa_sb_get_val(fn, mres_tbl)
                mres = (mhit if (not (mhit is None)) else xa_analyze_fn_body_with(params, body))
                if ((not (head(mres) is None)) or (not (nth(1, mres) is None)) or (not (nth(2, mres) is None))):
                    return xa_o2_total_seed_cands_with(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, acc)
                else:
                    fhit = xa_sb_get_val(fn, ftypes)
                    ptypes = (None if (fhit is None) else head(fhit))
                    rtype = (0 if (fhit is None) else tail(fhit))
                    tenv0 = xa_typ_env_bind_params(params, ptypes, None)
                    retok = (
                        True
                        if ((rtype is None) or al_equal(rtype, 0) or al_equal(rtype, "bool"))
                        else al_equal(xa_typ_infer_val(
                            xa_typ_last_expr(body),
                            tenv0,
                            [fn, ftypes, stypes, nth(2, mres), sym("sound"), funs]
                        ), rtype)
                    )
                    if (retok is None):
                        return xa_o2_total_seed_cands_with(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, acc)
                    else:
                        lex0 = xa_sym_set_add_list(params, None)
                        allowbig = xa_o2_raw_i64_ctor_body_p(fn, body, [ftypes, stypes])
                        sfenv0 = xa_o2_sfenv_init_params(params, ptypes, allowbig, None, None)
                        return xa_o2_total_seed_cands_with(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, cons([fn, body, lex0, tenv0, sfenv0, rtype], acc))

# Build a lookup set of all candidate function names for monotonic upper-bound filtering before least-fixpoint iteration.
def xa_o2_total_candset_loop(cands, acc):
    if (cands is None):
        return acc
    else:
        return xa_o2_total_candset_loop(tail(cands), xa_sb_put(nth(0, head(cands)), True, acc))

# Test whether one totality candidate is trap-free (and strict-fixnum if returning `i64`) under `tset`.
def xa_o2_total_cand_ok_p(it, tset, funs, ftypes, stypes, globs):
    fn = nth(0, it)
    body = nth(1, it)
    lex0 = nth(2, it)
    tenv0 = nth(3, it)
    sfenv0 = nth(4, it)
    rtype = nth(5, it)
    tstate = [fn, ftypes, stypes, None, sym("sound"), funs]
    return (
        (
            True
            if (not al_equal(rtype, 1))
            else xa_o2_strict_fixnum_p(xa_typ_last_expr(body), sfenv0, lex0, tenv0, tstate, tset, globs)
        )
        if al_truthy(xa_o2_tf_loop(xa_o2_tf_push_xs(body, lex0, tenv0, sfenv0, None), tset, tstate, funs, ftypes, stypes, globs, None))
        else None
    )

# Single-pass monotonic upper-bound pre-filter: excludes self-calls (via `tstate` `curfn`) and drops every
# permanently-trapping or self-recursive candidate in one walk instead of up to 8 fixpoint rounds.
def xa_o2_total_prefilter(cands, candset, funs, ftypes, stypes, globs, acc):
    if (cands is None):
        return reverse(acc)
    else:
        it = head(cands)
        if al_truthy(xa_o2_total_cand_ok_p(it, candset, funs, ftypes, stypes, globs)):
            return xa_o2_total_prefilter(tail(cands), candset, funs, ftypes, stypes, globs, cons(it, acc))
        else:
            return xa_o2_total_prefilter(tail(cands), candset, funs, ftypes, stypes, globs, acc)

# Promotes candidate functions whose bodies are provably trap-free (and strict-fixnum if returning `i64`)
# into `totaltbl`.
def xa_o2_total_round_step(todo, curset, funs, ftypes, stypes, globs, nextset, remcands, changed):
    if (todo is None):
        return [changed, nextset, reverse(remcands)]
    else:
        it = head(todo)
        fn = nth(0, it)
        if al_truthy(xa_o2_total_cand_ok_p(it, curset, funs, ftypes, stypes, globs)):
            return xa_o2_total_round_step(tail(todo), curset, funs, ftypes, stypes, globs, xa_sb_put(fn, True, nextset), remcands, True)
        else:
            return xa_o2_total_round_step(tail(todo), curset, funs, ftypes, stypes, globs, nextset, cons(it, remcands), changed)

# Least-fixpoint loop (up to 8 rounds) growing the set of inter-procedurally total, trap-free pure functions.
def xa_o2_total_rounds(todo, curset, round, funs, ftypes, stypes, globs):
    if ((todo is None) or (round >= 8)):
        return curset
    else:
        sr = xa_o2_total_round_step(todo, curset, funs, ftypes, stypes, globs, curset, None, None)
        if (nth(0, sr) is None):
            return nth(1, sr)
        else:
            return xa_o2_total_rounds(nth(2, sr), nth(1, sr), (round + 1), funs, ftypes, stypes, globs)

# Top-level `-O2` totality analysis (`totaltbl`) using two-pass self-excluding monotonic upper-bound pre-filtering
# before least-fixpoint rounds.
def xa_o2_compute_totaltbl_with(mod, mres_tbl):
    names = xa_cmod_xcmfunord(mod)
    funs = xa_cmod_xcmfuns(mod)
    globs = xa_cmod_xcmglobs(mod)
    tt = xa_cmod_typtbl(mod)
    ftypes = (None if (tt is None) else head(tt))
    stypes = (None if (tt is None) else head(tail(tt)))
    cands = xa_o2_total_seed_cands_with(names, funs, xa_cmod_fncaps(mod), globs, xa_cmod_trace_fn(mod), ftypes, stypes, mres_tbl, None)
    if (cands is None):
        return None
    else:
        candset = xa_o2_total_candset_loop(cands, None)
        viable1 = xa_o2_total_prefilter(cands, candset, funs, ftypes, stypes, globs, None)
        if (viable1 is None):
            return None
        else:
            candset2 = xa_o2_total_candset_loop(viable1, None)
            viable2 = xa_o2_total_prefilter(viable1, candset2, funs, ftypes, stypes, globs, None)
            if (viable2 is None):
                return None
            else:
                return xa_o2_total_rounds(viable2, None, 0, funs, ftypes, stypes, globs)

# True iff no declared parameter type in `ptypes` carries a runtime guard: absent or `0` is `any`, and `bool`
# accepts every value, so the compiled entry checks nothing.
def xa_o2_ptypes_guard_free_p(ptypes):
    if (ptypes is None):
        return True
    elif ((head(ptypes) is None) or al_equal(head(ptypes), 0) or al_equal(head(ptypes), "bool")):
        return xa_o2_ptypes_guard_free_p(tail(ptypes))
    else:
        return None

# Restricts `totaltbl` to callees whose declared parameters carry no runtime guard. A `--no-typecheck` rewriter
# runs without a type table, so it cannot match call arguments against parameter guards that every compiled
# build still emits; a call to a guarded total function stays (its guard may trap) instead of being dropped.
def xa_o2_total_guard_free(names, totaltbl, ftypes, acc):
    if (names is None):
        return acc
    else:
        fn = head(names)
        fhit = xa_sb_get_val(fn, ftypes)
        keep = (
            xa_o2_ptypes_guard_free_p((None if (fhit is None) else head(fhit)))
            if al_truthy(xa_sb_has_p(fn, totaltbl))
            else None
        )
        return xa_o2_total_guard_free(tail(names), totaltbl, ftypes, (xa_sb_put(fn, True, acc) if al_truthy(keep) else acc))

# Recognizes indexed container types (`str`, `vec`, typed numeric vecs, `slice`) tracked by `-O2`
# bounds-check elimination.
def xa_o2_bce_ctr_typ_p(tp):
    return (
        al_equal(tp, "str") or
        (
            al_equal(tp, "vec") or
            (
                al_equal(tp, "i64-vec") or
                (
                    al_equal(tp, "f64-vec") or
                    (
                        al_equal(tp, "f32-vec") or
                        (al_equal(tp, "i32-vec") or (al_equal(tp, "u8-vec") or al_equal(tp, "slice")))
                    )
                )
            )
        )
    )

# Maps each length builtin to the container type whose length it returns (`"any"` for polymorphic `len`).
def xa_o2_bce_len_op_typ(hn):
    if al_equal(hn, "len"):
        return "any"
    elif al_equal(hn, "string-length"):
        return "str"
    elif al_equal(hn, "vec-len"):
        return "vec"
    elif al_equal(hn, "i64-vec-len"):
        return "i64-vec"
    elif al_equal(hn, "f64-vec-len"):
        return "f64-vec"
    elif al_equal(hn, "f32-vec-len"):
        return "f32-vec"
    elif al_equal(hn, "i32-vec-len"):
        return "i32-vec"
    elif al_equal(hn, "u8-vec-len"):
        return "u8-vec"
    elif al_equal(hn, "slice-len"):
        return "slice"
    else:
        return None

# Identifies length builtins (`*-len`, `string-length`, `map-len`) whose result is guaranteed `>= 0`.
def xa_o2_bce_ge0_len_op_p(hn):
    return (al_bool((not (xa_o2_bce_len_op_typ(hn) is None))) or al_equal(hn, "map-len"))

# Verifies a builtin name is shadowed by neither local binders nor user function definitions during BCE.
def xa_o2_bce_unshad_bi_p(hn, shad, funs):
    return (al_bool((xa_sb_has_p(hn, shad) is None)) and al_bool((xa_sb_has_p(hn, funs) is None)))

# Tests whether an AVL map entry exists and stores a non-nil boolean fact.
def xa_o2_bce_avl_true(nm, set_2):
    return al_bool((not (xa_sb_get_val(nm, set_2) is None)))

# Removes a key from a BCE fact map if present and collapses an empty result back to `nil` to keep empty tables canonical.
def xa_o2_bce_del_key(m, nm):
    if (m is None):
        return None
    elif (nm in m):
        m2 = map_del(m, nm)
        if al_num_eq(al_len(m2), 0):
            return None
        else:
            return m2
    else:
        return m

# Extracts the shadowed-names AVL set from slot 0 of a BCE refinement environment (`benv`).
def xa_o2_bce_env_shad(benv):
    return nth(0, benv)

# Extracts the local gradual type environment from slot 1 of a BCE environment (`benv`).
def xa_o2_bce_env_tenv(benv):
    return nth(1, benv)

# Extracts the proven non-negative (`>= 0`) variable set from slot 2 of a BCE environment (`benv`).
def xa_o2_bce_env_ge0(benv):
    return nth(2, benv)

# Extracts the `var <= (len ctr)` relation map from slot 3 of a BCE environment (`benv`).
def xa_o2_bce_env_lelen(benv):
    return nth(3, benv)

# Extracts the strict upper-bound (`var < bnd`) map from slot 4 of a BCE environment (`benv`).
def xa_o2_bce_env_ltbnd(benv):
    return nth(4, benv)

# Extracts the proven constant upper-bound (`var <= k`) map from slot 5 of a BCE environment (`benv`).
def xa_o2_bce_env_maxk(benv):
    return nth(5, benv)

# Constructs a 6-slot BCE path-refinement environment `(shad tenv ge0 lelen ltbnd maxk)`.
def xa_o2_bce_env_mk(shad, tenv, ge0, lelen, ltbnd, maxk):
    return [shad, tenv, ge0, lelen, ltbnd, maxk]

# Maps container type predicates (`stringp`, `vecp`, `*-vecp`, `slicep`) to the container type they refine
# on true paths.
def xa_o2_bce_pred_typ(hn):
    if al_equal(hn, "stringp"):
        return "str"
    elif al_equal(hn, "vecp"):
        return "vec"
    elif al_equal(hn, "i64-vecp"):
        return "i64-vec"
    elif al_equal(hn, "f64p"):
        return "f64"
    elif al_equal(hn, "f64-vecp"):
        return "f64-vec"
    elif al_equal(hn, "f32-vecp"):
        return "f32-vec"
    elif al_equal(hn, "i32-vecp"):
        return "i32-vec"
    elif al_equal(hn, "u8-vecp"):
        return "u8-vec"
    elif al_equal(hn, "slicep"):
        return "slice"
    else:
        return None

# Records a strict upper-bound relation `nm < bnd` (`('var . v)` or `('len . ctr)`) in `ltbnd`.
def xa_o2_bce_add_ltbnd(nm, bnd, ltbnd):
    cur = xa_sb_get_val(nm, ltbnd)
    return xa_avl_put(nm, cons(bnd, cur), ltbnd)

# Records that integer variable `nm <= (len vk)` in `lelen`, deduplicating container names.
def xa_o2_bce_add_lelen(nm, vk, lelen):
    cur = xa_sb_get_val(nm, lelen)
    if al_truthy(xa_str_in_list_p(vk, cur)):
        return lelen
    else:
        return xa_avl_put(nm, cons(vk, cur), lelen)

# Tightens a variable's proven constant upper bound `nm <= k` in `maxk` when `k` is within safe fixnum limits.
def xa_o2_bce_add_maxk(nm, k, maxk):
    if ((numberp(k) is None) or (k < -1048576) or (k > 1000000000)):
        return maxk
    else:
        v = xa_sb_get_val(nm, maxk)
        if ((not (v is None)) and numberp(v) and (v <= k)):
            return maxk
        else:
            return xa_avl_put(nm, k, maxk)

# Normalizes comparison ops (`<`, `<=`, `>`, `>=`, `=`, and `fx*` variants) under branch truth polarity `wt`.
def xa_o2_bce_cmp_op(hn, wt):
    if (al_equal(hn, "fx<") or al_equal(hn, "<")):
        if al_truthy(wt):
            return sym("lt")
        else:
            return sym("ge")
    elif (al_equal(hn, "fx<=") or al_equal(hn, "<=")):
        if al_truthy(wt):
            return sym("le")
        else:
            return sym("gt")
    elif (al_equal(hn, "fx>") or al_equal(hn, ">")):
        if al_truthy(wt):
            return sym("gt")
        else:
            return sym("le")
    elif (al_equal(hn, "fx>=") or al_equal(hn, ">=")):
        if al_truthy(wt):
            return sym("ge")
        else:
            return sym("lt")
    elif (al_truthy(wt) and (al_equal(hn, "fx=") or al_equal(hn, "="))):
        return sym("eq")
    else:
        return None

# Tests whether a comparison builtin is a fixnum-only `fx*` comparison (which also refines operands to `i64`).
def xa_o2_bce_fx_cmp_op_p(hn):
    return (
        al_equal(hn, "fx<") or
        (al_equal(hn, "fx<=") or (al_equal(hn, "fx>") or (al_equal(hn, "fx>=") or al_equal(hn, "fx="))))
    )

# Checks whether a variable is already proven to be a fixnum (via `tenv=1` or membership in `ge0`).
def xa_o2_bce_known_fix_p(nm, benv):
    return (
        True
        if al_equal(xa_typ_env_get(nm, xa_o2_bce_env_tenv(benv)), 1)
        else xa_o2_bce_avl_true(nm, xa_o2_bce_env_ge0(benv))
    )

# Recognizes an unshadowed `(<len-op> ctr)` call on an unmutated variable and returns `(ctr-type . var-name)`.
def xa_o2_bce_len_call_var(expr, shad, funs, mset):
    if (pairp(expr) and symbolp(head(expr)) and pairp(tail(expr)) and (tail(tail(expr)) is None)):
        hn = str(head(expr))
        a0 = nth(1, expr)
        ltp = xa_o2_bce_len_op_typ(hn)
        if ((not (ltp is None)) and
            al_truthy(xa_o2_bce_unshad_bi_p(hn, shad, funs)) and
            symbolp(a0) and
            (not al_equal(str(a0), "t")) and
            (not al_equal(str(a0), "nil")) and
            (xa_sb_has_p(str(a0), mset) is None)):
            return cons(ltp, str(a0))
        else:
            return None
    else:
        return None

# Path-refines `benv` from an `e1 < e2` or `e1 <= e2` fact (deriving `ge0`, `maxk`, `lelen`, and `ltbnd`
# including `len - k`).
def xa_o2_bce_narrow_cmp_lt(cop, isfx, e1, e2, benv, funs, mset):
    shad = xa_o2_bce_env_shad(benv)
    tenv = xa_o2_bce_env_tenv(benv)
    ge0 = xa_o2_bce_env_ge0(benv)
    lelen = xa_o2_bce_env_lelen(benv)
    ltbnd = xa_o2_bce_env_ltbnd(benv)
    maxk = xa_o2_bce_env_maxk(benv)
    if (numberp(e1) and al_truthy(xa_fixnum_fits(e1))):
        if (symbolp(e2) and (xa_sb_has_p(str(e2), mset) is None)):
            nm2 = str(e2)
            ntenv2 = (xa_avl_put(nm2, 1, tenv) if al_truthy(isfx) else tenv)
            nge2 = (
                xa_avl_put(nm2, True, ge0)
                if ((al_truthy(isfx) or al_truthy(xa_o2_bce_known_fix_p(nm2, benv))) and
                    ((al_eq(cop, sym("lt")) and (e1 >= -1)) or (al_eq(cop, sym("le")) and (e1 >= 0))))
                else ge0
            )
            return xa_o2_bce_env_mk(shad, ntenv2, nge2, lelen, ltbnd, maxk)
        else:
            return benv
    elif ((symbolp(e1) is None) or (not (xa_sb_has_p(str(e1), mset) is None))):
        return benv
    else:
        nm = str(e1)
        ntenv = (xa_avl_put(nm, 1, tenv) if al_truthy(isfx) else tenv)
        isfix = (isfx if al_truthy(isfx) else xa_o2_bce_known_fix_p(nm, benv))
        if (numberp(e2) and al_truthy(xa_fixnum_fits(e2))):
            ub = ((e2 - 1) if al_eq(cop, sym("lt")) else e2)
            return xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, ltbnd, (xa_o2_bce_add_maxk(nm, ub, maxk) if al_truthy(isfix) else maxk))
        elif symbolp(e2):
            nltb = (
                xa_o2_bce_add_ltbnd(nm, cons(sym("var"), str(e2)), ltbnd)
                if (xa_sb_has_p(str(e2), mset) is None)
                else ltbnd
            )
            return xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, nltb, maxk)
        else:
            lc = xa_o2_bce_len_call_var(e2, shad, funs, mset)
            if (not (lc is None)):
                nlel = (xa_o2_bce_add_lelen(nm, tail(lc), lelen) if al_truthy(isfix) else lelen)
                return xa_o2_bce_env_mk(shad, ntenv, ge0, nlel, xa_o2_bce_add_ltbnd(nm, cons(sym("len"), tail(lc)), ltbnd), maxk)
            elif (pairp(e2) and symbolp(head(e2)) and al_equal(xa_list_len(tail(e2)), 2)):
                rhn = str(head(e2))
                if ((al_equal(rhn, "fx-") or al_equal(rhn, "-")) and
                    al_truthy(xa_o2_bce_unshad_bi_p(rhn, shad, funs))):
                    ra0 = nth(1, e2)
                    rk = nth(2, e2)
                    if (numberp(rk) and (rk >= 0) and al_truthy(xa_fixnum_fits(rk))):
                        rlc = xa_o2_bce_len_call_var(ra0, shad, funs, mset)
                        if (not (rlc is None)):
                            nlel = (xa_o2_bce_add_lelen(nm, tail(rlc), lelen) if al_truthy(isfix) else lelen)
                            return xa_o2_bce_env_mk(shad, ntenv, ge0, nlel, xa_o2_bce_add_ltbnd(nm, cons(sym("len"), tail(rlc)), ltbnd), maxk)
                        elif (symbolp(ra0) and
                            (xa_sb_has_p(str(ra0), mset) is None) and
                            al_truthy(xa_o2_bce_avl_true(str(ra0), ge0))):
                            return xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, xa_o2_bce_add_ltbnd(nm, cons(sym("var"), str(ra0)), ltbnd), maxk)
                        else:
                            return xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, ltbnd, maxk)
                    else:
                        return xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, ltbnd, maxk)
                else:
                    return xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, ltbnd, maxk)
            else:
                return xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, ltbnd, maxk)

# Path-refines `benv` from an `e1 = e2` equality against a non-negative constant or container `(len ctr)`.
def xa_o2_bce_narrow_cmp_eq(isfx, e1, e2, benv, funs, mset):
    shad = xa_o2_bce_env_shad(benv)
    tenv = xa_o2_bce_env_tenv(benv)
    ge0 = xa_o2_bce_env_ge0(benv)
    lelen = xa_o2_bce_env_lelen(benv)
    maxk = xa_o2_bce_env_maxk(benv)
    if (symbolp(e1) and
        (xa_sb_has_p(str(e1), mset) is None) and
        numberp(e2) and
        (e2 >= 0) and
        al_truthy(xa_fixnum_fits(e2))):
        nm = str(e1)
        ntenv = (xa_avl_put(nm, 1, tenv) if al_truthy(isfx) else tenv)
        if (al_truthy(isfx) or al_truthy(xa_o2_bce_known_fix_p(nm, benv))):
            return xa_o2_bce_env_mk(shad, ntenv, xa_avl_put(nm, True, ge0), lelen, xa_o2_bce_env_ltbnd(benv), xa_o2_bce_add_maxk(nm, e2, maxk))
        else:
            return benv
    elif (symbolp(e2) and
        (xa_sb_has_p(str(e2), mset) is None) and
        numberp(e1) and
        (e1 >= 0) and
        al_truthy(xa_fixnum_fits(e1))):
        nm = str(e2)
        ntenv = (xa_avl_put(nm, 1, tenv) if al_truthy(isfx) else tenv)
        if (al_truthy(isfx) or al_truthy(xa_o2_bce_known_fix_p(nm, benv))):
            return xa_o2_bce_env_mk(shad, ntenv, xa_avl_put(nm, True, ge0), lelen, xa_o2_bce_env_ltbnd(benv), xa_o2_bce_add_maxk(nm, e1, maxk))
        else:
            return benv
    else:
        lc2 = (
            xa_o2_bce_len_call_var(e2, shad, funs, mset)
            if (symbolp(e1) and (xa_sb_has_p(str(e1), mset) is None))
            else None
        )
        if (not (lc2 is None)):
            nm = str(e1)
            ntenv = (xa_avl_put(nm, 1, tenv) if al_truthy(isfx) else tenv)
            if (al_truthy(isfx) or al_truthy(xa_o2_bce_known_fix_p(nm, benv))):
                return xa_o2_bce_env_mk(shad, ntenv, xa_avl_put(nm, True, ge0), xa_o2_bce_add_lelen(nm, tail(lc2), lelen), xa_o2_bce_env_ltbnd(benv), maxk)
            else:
                return benv
        else:
            lc1 = (
                xa_o2_bce_len_call_var(e1, shad, funs, mset)
                if (symbolp(e2) and (xa_sb_has_p(str(e2), mset) is None))
                else None
            )
            if (not (lc1 is None)):
                nm = str(e2)
                ntenv = (xa_avl_put(nm, 1, tenv) if al_truthy(isfx) else tenv)
                if (al_truthy(isfx) or al_truthy(xa_o2_bce_known_fix_p(nm, benv))):
                    return xa_o2_bce_env_mk(shad, ntenv, xa_avl_put(nm, True, ge0), xa_o2_bce_add_lelen(nm, tail(lc1), lelen), xa_o2_bce_env_ltbnd(benv), maxk)
                else:
                    return benv
            else:
                return benv

# Pushes sub-conditions tagged with truth polarity `wt` onto the BCE branch-refinement worklist.
def xa_o2_bce_narrow_push(xs, wt, wl):
    if (xs is None):
        return wl
    else:
        return xa_o2_bce_narrow_push(tail(xs), wt, cons(cons(head(xs), wt), wl))

# Explicit-stack path-refiner propagating `and`/`or`/`not`, container predicates, and integer comparisons into `benv`.
def xa_o2_bce_narrow_loop(wl, benv, funs, mset):
    if (wl is None):
        return benv
    else:
        it = head(wl)
        rem = tail(wl)
        e = head(it)
        wt = tail(it)
        if ((pairp(e) is None) or (symbolp(head(e)) is None)):
            return xa_o2_bce_narrow_loop(rem, benv, funs, mset)
        else:
            hn = str(head(e))
            args = tail(e)
            shad = xa_o2_bce_env_shad(benv)
            if (al_truthy(wt) and al_equal(hn, "and")):
                return xa_o2_bce_narrow_loop(xa_o2_bce_narrow_push(reverse(args), True, rem), benv, funs, mset)
            elif ((wt is None) and al_equal(hn, "or")):
                return xa_o2_bce_narrow_loop(xa_o2_bce_narrow_push(reverse(args), None, rem), benv, funs, mset)
            elif ((al_equal(hn, "not") or al_equal(hn, "null")) and
                pairp(args) and
                (tail(args) is None) and
                al_truthy(xa_o2_bce_unshad_bi_p(hn, shad, funs))):
                return xa_o2_bce_narrow_loop(cons(cons(head(args), al_bool((wt is None))), rem), benv, funs, mset)
            elif (xa_o2_bce_unshad_bi_p(hn, shad, funs) is None):
                return xa_o2_bce_narrow_loop(rem, benv, funs, mset)
            else:
                pt = (xa_o2_bce_pred_typ(hn) if (al_truthy(wt) and pairp(args) and (tail(args) is None)) else None)
                if ((not (pt is None)) and symbolp(head(args)) and (xa_sb_has_p(str(head(args)), mset) is None)):
                    nbenv = xa_o2_bce_env_mk(shad, xa_avl_put(str(head(args)), pt, xa_o2_bce_env_tenv(benv)), xa_o2_bce_env_ge0(benv), xa_o2_bce_env_lelen(benv), xa_o2_bce_env_ltbnd(benv), xa_o2_bce_env_maxk(benv))
                    return xa_o2_bce_narrow_loop(rem, nbenv, funs, mset)
                elif al_equal(xa_list_len(args), 2):
                    cop = xa_o2_bce_cmp_op(hn, wt)
                    if (cop is None):
                        return xa_o2_bce_narrow_loop(rem, benv, funs, mset)
                    else:
                        isfx = xa_o2_bce_fx_cmp_op_p(hn)
                        nbenv = (xa_o2_bce_narrow_cmp_lt(cop, isfx, head(args), nth(1, args), benv, funs, mset) if (al_eq(cop, sym("lt")) or al_eq(cop, sym("le"))) else (xa_o2_bce_narrow_cmp_lt(sym("lt"), isfx, nth(1, args), head(args), benv, funs, mset) if al_eq(cop, sym("gt")) else (xa_o2_bce_narrow_cmp_lt(sym("le"), isfx, nth(1, args), head(args), benv, funs, mset) if al_eq(cop, sym("ge")) else xa_o2_bce_narrow_cmp_eq(isfx, head(args), nth(1, args), benv, funs, mset))))
                        return xa_o2_bce_narrow_loop(rem, nbenv, funs, mset)
                else:
                    return xa_o2_bce_narrow_loop(rem, benv, funs, mset)

# Refines `benv` along the true (`wt=t`) or false (`wt=nil`) branch of a condition expression `tst`.
def xa_o2_bce_narrow(tst, wt, benv, funs, mset):
    return xa_o2_bce_narrow_loop([cons(tst, wt)], benv, funs, mset)

# Checks whether a variable has an upper bound (`lelen`, `maxk`, or `ltbnd`) preventing `i + k` fixnum overflow.
def xa_o2_bce_var_bounded_p(nm, benv):
    if (al_truthy(xa_o2_bce_avl_true(nm, xa_o2_bce_env_lelen(benv))) or
        al_truthy(xa_o2_bce_avl_true(nm, xa_o2_bce_env_maxk(benv)))):
        return True
    else:
        hit = xa_avl_get(nm, xa_o2_bce_env_ltbnd(benv))
        if ((hit is None) or (tail(hit) is None)):
            return None
        else:
            return xa_o2_bce_ltbnd_bounded_p(tail(hit), benv)

# Checks whether any `ltbnd` target of a variable is a container length or itself upper-bounded in `lelen`/`maxk`.
def xa_o2_bce_ltbnd_bounded_p(bnds, benv):
    if (bnds is None):
        return None
    else:
        b = head(bnds)
        if al_eq(head(b), sym("len")):
            return True
        else:
            bnm = tail(b)
            if (al_truthy(xa_o2_bce_avl_true(bnm, xa_o2_bce_env_lelen(benv))) or
                al_truthy(xa_o2_bce_avl_true(bnm, xa_o2_bce_env_maxk(benv)))):
                return True
            else:
                return xa_o2_bce_ltbnd_bounded_p(tail(bnds), benv)

# Checks whether an operand is bounded above (safe fixnum constant, bounded variable, or length call) so `+
# k` cannot overflow.
def xa_o2_bce_expr_bounded_p(expr, benv, funs, mset):
    if numberp(expr):
        return (al_bool((expr <= 1000000000000)) if al_truthy(xa_fixnum_fits(expr)) else None)
    elif symbolp(expr):
        return xa_o2_bce_var_bounded_p(str(expr), benv)
    elif (pairp(expr) and symbolp(head(expr)) and pairp(tail(expr)) and (tail(tail(expr)) is None)):
        hn = str(head(expr))
        return (
            xa_o2_bce_unshad_bi_p(hn, xa_o2_bce_env_shad(benv), funs)
            if al_truthy(xa_o2_bce_ge0_len_op_p(hn))
            else None
        )
    else:
        return None

# Proves `(+ a k) >= 0` without fixnum overflow when `a` is non-negative/bounded and `0 <= k <= 1024`.
def xa_o2_bce_add_ge0_pair_p(a, k, benv, funs, mset):
    if ((numberp(k) is None) or (k < 0) or (xa_fixnum_fits(k) is None)):
        return None
    elif numberp(a):
        return (
            (
                (lambda s: (xa_fixnum_fits(s) if (s >= 0) else None))((a + k))
                if al_truthy(xa_fixnum_fits(a))
                else None
            )
            if (a >= 0)
            else None
        )
    else:
        return (
            (
                (xa_o2_bce_avl_true(str(a), xa_o2_bce_env_ge0(benv)) if symbolp(a) else pairp(a))
                if al_truthy(xa_o2_bce_expr_bounded_p(a, benv, funs, mset))
                else None
            )
            if (k <= 1024)
            else None
        )

# Proves an argument expression is statically `>= 0` (non-negative constant, `ge0` var, length call, or
# bounded `a + k`).
def xa_o2_bce_arg_ge0_p(expr, benv, funs, mset):
    if numberp(expr):
        return (xa_fixnum_fits(expr) if (expr >= 0) else None)
    elif symbolp(expr):
        return xa_o2_bce_avl_true(str(expr), xa_o2_bce_env_ge0(benv))
    elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
        return None
    else:
        hn = str(head(expr))
        args = tail(expr)
        argc = xa_list_len(args)
        if (xa_o2_bce_unshad_bi_p(hn, xa_o2_bce_env_shad(benv), funs) is None):
            return None
        elif al_equal(argc, 1):
            return xa_o2_bce_ge0_len_op_p(hn)
        elif (al_equal(argc, 2) and (al_equal(hn, "fx+") or al_equal(hn, "+"))):
            return al_or(
                xa_o2_bce_add_ge0_pair_p(head(args), nth(1, args), benv, funs, mset),
                lambda: xa_o2_bce_add_ge0_pair_p(nth(1, args), head(args), benv, funs, mset)
            )
        else:
            return None

# Collects `(ctr-type . ctr-var)` pairs proving `expr <= (len ctr)` (handling `(len v)`, `lelen` vars, and `x - c`).
def xa_o2_bce_expr_lelen_pairs(expr, benv, funs, mset):
    lc = xa_o2_bce_len_call_var(expr, xa_o2_bce_env_shad(benv), funs, mset)
    if (not (lc is None)):
        return [lc]
    elif symbolp(expr):
        hit = xa_avl_get(str(expr), xa_o2_bce_env_lelen(benv))
        if (hit is None):
            return None
        else:
            return xa_o2_bce_wrap_any_vars(tail(hit), None)
    elif (pairp(expr) and symbolp(head(expr)) and al_equal(xa_list_len(tail(expr)), 2)):
        hn = str(head(expr))
        if ((al_equal(hn, "fx-") or al_equal(hn, "-")) and
            al_truthy(xa_o2_bce_unshad_bi_p(hn, xa_o2_bce_env_shad(benv), funs))):
            c = nth(2, expr)
            if (numberp(c) and (c >= 0) and (c <= 1024)):
                a0 = nth(1, expr)
                lc0 = xa_o2_bce_len_call_var(a0, xa_o2_bce_env_shad(benv), funs, mset)
                if (not (lc0 is None)):
                    return [lc0]
                elif symbolp(a0):
                    hit = xa_avl_get(str(a0), xa_o2_bce_env_lelen(benv))
                    if ((not (hit is None)) and al_truthy(xa_o2_bce_avl_true(str(a0), xa_o2_bce_env_ge0(benv)))):
                        return xa_o2_bce_wrap_any_vars(tail(hit), None)
                    else:
                        return None
                else:
                    return None
            else:
                return None
        else:
            return None
    else:
        return None

# Wraps bare container variable names as `("any" . var)` pairs for uniform `lelen` matching.
def xa_o2_bce_wrap_any_vars(vs, acc):
    if (vs is None):
        return acc
    else:
        return xa_o2_bce_wrap_any_vars(tail(vs), cons(cons("any", head(vs)), acc))

# Verifies an argument's `lelen` proof matches container argument `vnm` and confirms `vnm` has a valid
# indexed container type.
def xa_o2_bce_lelen_match_vk_p(pairs, vnm, pt_k, tenv):
    if (pairs is None):
        return None
    else:
        p = head(pairs)
        ltp = head(p)
        lvn = tail(p)
        if al_equal(lvn, vnm):
            if al_truthy(xa_o2_bce_ctr_typ_p(pt_k)):
                return True
            elif ((not al_equal(ltp, "any")) and al_truthy(xa_o2_bce_ctr_typ_p(ltp))):
                return True
            else:
                thit = xa_avl_get(vnm, tenv)
                return (xa_o2_bce_ctr_typ_p(tail(thit)) if (not (thit is None)) else None)
        else:
            return xa_o2_bce_lelen_match_vk_p(tail(pairs), vnm, pt_k, tenv)

# Builds an AVL set of shadowed variable names to purge stale relational BCE facts.
def xa_o2_bce_names_to_set(names, acc):
    if ((names is None) or (pairp(names) is None)):
        return acc
    else:
        x = head(names)
        nacc = (xa_avl_put(str(x), True, acc) if symbolp(x) else (xa_avl_put(x, True, acc) if stringp(x) else acc))
        return xa_o2_bce_names_to_set(tail(names), nacc)

# Removes shadowed container variable names from one variable's `lelen` target list.
def xa_o2_bce_filter_lelen_vals(vs, badset, acc):
    if (vs is None):
        return reverse(acc)
    else:
        v = head(vs)
        return xa_o2_bce_filter_lelen_vals(tail(vs), badset, (cons(v, acc) if (xa_sb_has_p(v, badset) is None) else acc))

# Removes bounds referencing shadowed variables from one variable's `ltbnd` target list.
def xa_o2_bce_filter_ltbnd_vals(bs, badset, acc):
    if (bs is None):
        return reverse(acc)
    else:
        b = head(bs)
        return xa_o2_bce_filter_ltbnd_vals(tail(bs), badset, (cons(b, acc) if (xa_sb_has_p(tail(b), badset) is None) else acc))

# Prunes invalidated variables from each key's `ltbnd` or `lelen` fact list in a BCE map, dropping keys whose entries empty out.
def xa_o2_bce_purge_keys(ks, tr, islt, badset, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        val = tr.get(k)
        if (val is None):
            return xa_o2_bce_purge_keys(tail(ks), tr, islt, badset, acc)
        else:
            fval = (
                xa_o2_bce_filter_ltbnd_vals(val, badset, None)
                if al_truthy(islt)
                else xa_o2_bce_filter_lelen_vals(val, badset, None)
            )
            nacc = (acc if al_equal(fval, val) else (xa_o2_bce_del_key(acc, k) if (fval is None) else xa_avl_put(k, fval, acc)))
            return xa_o2_bce_purge_keys(tail(ks), tr, islt, badset, nacc)

# Purges all relational `lelen`/`ltbnd` facts targeting any variable in `names` when those names are rebound.
def xa_o2_bce_purge_targets_benv(names, benv):
    olel = xa_o2_bce_env_lelen(benv)
    oltb = xa_o2_bce_env_ltbnd(benv)
    if ((olel is None) and (oltb is None)):
        return benv
    else:
        badset = xa_o2_bce_names_to_set(names, None)
        if (badset is None):
            return benv
        else:
            nlel = (None if (olel is None) else xa_o2_bce_purge_keys(map_keys(olel), olel, None, badset, olel))
            nltb = (None if (oltb is None) else xa_o2_bce_purge_keys(map_keys(oltb), oltb, True, badset, oltb))
            if (al_eq(nlel, olel) and al_eq(nltb, oltb)):
                return benv
            else:
                return xa_o2_bce_env_mk(xa_o2_bce_env_shad(benv), xa_o2_bce_env_tenv(benv), xa_o2_bce_env_ge0(benv), nlel, nltb, xa_o2_bce_env_maxk(benv))

# Clears all direct `tenv`/`ge0`/`lelen`/`ltbnd`/`maxk` facts for newly bound/shadowed variable names in `benv`.
def xa_o2_bce_clear_names_benv(names, benv):
    if ((names is None) or (pairp(names) is None)):
        return benv
    else:
        x = head(names)
        nm = (str(x) if symbolp(x) else (x if stringp(x) else None))
        if (nm is None):
            return xa_o2_bce_clear_names_benv(tail(names), benv)
        else:
            nshad = xa_avl_put(nm, True, xa_o2_bce_env_shad(benv))
            ntenv = xa_avl_put(nm, 0, xa_o2_bce_env_tenv(benv))
            nge0 = xa_o2_bce_del_key(xa_o2_bce_env_ge0(benv), nm)
            nlel = xa_o2_bce_del_key(xa_o2_bce_env_lelen(benv), nm)
            nltb = xa_o2_bce_del_key(xa_o2_bce_env_ltbnd(benv), nm)
            nmx = xa_o2_bce_del_key(xa_o2_bce_env_maxk(benv), nm)
            return xa_o2_bce_clear_names_benv(tail(names), xa_o2_bce_env_mk(nshad, ntenv, nge0, nlel, nltb, nmx))

# Soundly updates `benv` on lexical rebinding by clearing direct facts and purging relational bounds on shadowed names.
def xa_o2_bce_shadow_names_benv(names, mset, benv):
    return xa_o2_bce_purge_targets_benv(names, xa_o2_bce_clear_names_benv(names, benv))

# Propagates gradual type, `ge0`, `lelen`, `ltbnd`, and `maxk` facts from an unmutated `let`/`let*` RHS
# into `cur-benv`.
def xa_o2_bce_bind_one_fact(vn, rhs, outer_benv, cur_benv, tstate, funs, mset):
    if (not (xa_sb_has_p(vn, mset) is None)):
        return cur_benv
    else:
        rt = xa_typ_infer_val(rhs, xa_o2_bce_env_tenv(outer_benv), tstate)
        ntenv = xa_avl_put(vn, rt, xa_o2_bce_env_tenv(cur_benv))
        nge0 = (
            xa_avl_put(vn, True, xa_o2_bce_env_ge0(cur_benv))
            if al_truthy(xa_o2_bce_arg_ge0_p(rhs, outer_benv, funs, mset))
            else xa_o2_bce_env_ge0(cur_benv)
        )
        ps = xa_o2_bce_expr_lelen_pairs(rhs, outer_benv, funs, mset)
        nlel = xa_o2_bce_add_lelen_list(vn, ps, xa_o2_bce_env_lelen(cur_benv))
        nltb = (
            (
                lambda rhit:
                    (
                        xa_o2_bce_env_ltbnd(cur_benv)
                        if ((rhit is None) or (tail(rhit) is None))
                        else xa_avl_put(vn, tail(rhit), xa_o2_bce_env_ltbnd(cur_benv))
                    )
            )(xa_avl_get(str(rhs), xa_o2_bce_env_ltbnd(outer_benv)))
            if (symbolp(rhs) and (xa_sb_has_p(str(rhs), mset) is None))
            else xa_o2_bce_env_ltbnd(cur_benv)
        )
        nmx = (xa_o2_bce_add_maxk(vn, rhs, xa_o2_bce_env_maxk(cur_benv)) if (numberp(rhs) and al_truthy(xa_fixnum_fits(rhs))) else ((
            lambda mhit:
                (
                    xa_o2_bce_add_maxk(vn, tail(mhit), xa_o2_bce_env_maxk(cur_benv))
                    if ((not (mhit is None)) and numberp(tail(mhit)))
                    else xa_o2_bce_env_maxk(cur_benv)
                )
        )(xa_avl_get(str(rhs), xa_o2_bce_env_maxk(outer_benv))) if (symbolp(rhs) and (xa_sb_has_p(str(rhs), mset) is None)) else xa_o2_bce_env_maxk(cur_benv)))
        return xa_o2_bce_env_mk(xa_o2_bce_env_shad(cur_benv), ntenv, nge0, nlel, nltb, nmx)

# Inserts every container variable from a list of `lelen` pairs into `vn`'s `lelen` entry.
def xa_o2_bce_add_lelen_list(vn, ps, lelen):
    if (ps is None):
        return lelen
    else:
        return xa_o2_bce_add_lelen_list(vn, tail(ps), xa_o2_bce_add_lelen(vn, tail(head(ps)), lelen))

# Counts occurrences of variable `nm` in a `let` binding list to guard against duplicate-binder unsoundness.
def xa_o2_bce_count_bnd(bnds, nm, cnt):
    if (bnds is None):
        return cnt
    elif al_equal(str(xa_mac_bnd_var(head(bnds))), nm):
        return xa_o2_bce_count_bnd(tail(bnds), nm, (cnt + 1))
    else:
        return xa_o2_bce_count_bnd(tail(bnds), nm, cnt)

# Propagates BCE facts across all non-duplicate parallel `let` bindings.
def xa_o2_bce_bind_let_facts(bnds, allb, outer_benv, cur_benv, tstate, funs, mset):
    if (bnds is None):
        return cur_benv
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (pairp(tail(b0)) is None)):
            return xa_o2_bce_bind_let_facts(tail(bnds), allb, outer_benv, cur_benv, tstate, funs, mset)
        else:
            vn = str(xa_mac_bnd_var(b0))
            nb = (
                cur_benv
                if (xa_o2_bce_count_bnd(allb, vn, 0) > 1)
                else xa_o2_bce_bind_one_fact(vn, nth(1, b0), outer_benv, cur_benv, tstate, funs, mset)
            )
            return xa_o2_bce_bind_let_facts(tail(bnds), allb, outer_benv, nb, tstate, funs, mset)

# Checks that a self-recursive call passes both bound parameter `j` and container parameter `k` unchanged
# and unshadowed.
def xa_o2_bce_self_pair_ok_p(args, pnames, j, k, pshad):
    pnj = nth(j, pnames)
    pnk = nth(k, pnames)
    aj = nth(j, args)
    ak = nth(k, args)
    return (
        symbolp(aj) and
        (
            al_equal(str(aj), pnj) and
            (
                al_bool((xa_sb_has_p(pnj, pshad) is None)) and
                (symbolp(ak) and (al_equal(str(ak), pnk) and al_bool((xa_sb_has_p(pnk, pshad) is None))))
            )
        )
    )

# Retains only `(j . k)` `lelen` candidate pairs that a self-recursive call preserves unchanged.
def xa_o2_bce_self_filter_lelen(pairs, args, pnames, pshad, acc):
    if (pairs is None):
        return reverse(acc)
    else:
        pr = head(pairs)
        if al_truthy(xa_o2_bce_self_pair_ok_p(args, pnames, head(pr), tail(pr), pshad)):
            return xa_o2_bce_self_filter_lelen(tail(pairs), args, pnames, pshad, cons(pr, acc))
        else:
            return xa_o2_bce_self_filter_lelen(tail(pairs), args, pnames, pshad, acc)

# Filters `(j . k)` `lelen` candidate pairs against an external call site's proven `arg_j <= (len arg_k)` facts.
def xa_o2_bce_filter_ext_lelen(pairs, args, ptypes, benv, funs, mset, acc):
    if (pairs is None):
        return reverse(acc)
    else:
        pr = head(pairs)
        j = head(pr)
        k = tail(pr)
        ak = nth(k, args)
        ok = (
            (
                lambda vnm:
                    (
                        (
                            (
                                (
                                    lambda ps:
                                        (
                                            lambda pt_k:
                                                xa_o2_bce_lelen_match_vk_p(ps, vnm, pt_k, xa_o2_bce_env_tenv(benv))
                                        )((0 if (ptypes is None) else nth(k, ptypes)))
                                )(xa_o2_bce_expr_lelen_pairs(nth(j, args), benv, funs, mset))
                                if (xa_sb_has_p(vnm, mset) is None)
                                else None
                            )
                            if (not al_equal(vnm, "nil"))
                            else None
                        )
                        if (not al_equal(vnm, "t"))
                        else None
                    )
            )(str(ak))
            if symbolp(ak)
            else None
        )
        if al_truthy(ok):
            return xa_o2_bce_filter_ext_lelen(tail(pairs), args, ptypes, benv, funs, mset, cons(pr, acc))
        else:
            return xa_o2_bce_filter_ext_lelen(tail(pairs), args, ptypes, benv, funs, mset, acc)

# Verifies an incremented loop index `i + k` is guarded by `i < (len ctr)` or `i < bound_j` for a proven `lelen` pair.
def xa_o2_bce_self_lelen_ub_p(ltb, pshad, ge0, lepairs, pnames):
    if (ltb is None):
        return None
    else:
        b = head(ltb)
        if al_eq(head(b), sym("len")):
            if (al_truthy(xa_str_in_list_p(tail(b), pnames)) and (xa_sb_has_p(tail(b), pshad) is None)):
                return True
            else:
                return xa_o2_bce_self_lelen_ub_p(tail(ltb), pshad, ge0, lepairs, pnames)
        else:
            bj = tail(b)
            if ((xa_sb_has_p(bj, pshad) is None) and
                al_truthy(xa_o2_bce_avl_true(bj, ge0)) and
                al_truthy(xa_o2_bce_has_pj_in_pairs_p(bj, pnames, lepairs))):
                return True
            else:
                return xa_o2_bce_self_lelen_ub_p(tail(ltb), pshad, ge0, lepairs, pnames)

# Checks whether parameter name `pj` is the upper-bound variable of any active `(j . k)` `lelen` pair.
def xa_o2_bce_has_pj_in_pairs_p(pj, pnames, lepairs):
    if (lepairs is None):
        return None
    else:
        pr = head(lepairs)
        if al_equal(nth(head(pr), pnames), pj):
            return True
        else:
            return xa_o2_bce_has_pj_in_pairs_p(pj, pnames, tail(lepairs))

# Proves a self-recursive step `(fx+ i k)` (`1 <= k <= 1024`) stays `>= 0` without overflow because `i` is
# `ge0` and upper-bounded.
def xa_o2_bce_self_step_ge0_p(arg, pn, pshad, benv, lepairs, funs, pnames):
    if ((pairp(arg) is None) or (symbolp(head(arg)) is None)):
        return None
    else:
        hn = str(head(arg))
        args = tail(arg)
        if ((not al_equal(xa_list_len(args), 2)) or
            (xa_o2_bce_unshad_bi_p(hn, xa_o2_bce_env_shad(benv), funs) is None)):
            return None
        elif (al_equal(hn, "fx+") or al_equal(hn, "+")):
            a0 = head(args)
            a1 = nth(1, args)
            k = (a1 if (symbolp(a0) and al_equal(str(a0), pn) and (xa_sb_has_p(pn, pshad) is None)) else (a0 if (symbolp(a1) and al_equal(str(a1), pn) and (xa_sb_has_p(pn, pshad) is None)) else None))
            if (numberp(k) and (k >= 1) and (k <= 1024)):
                lhit = xa_avl_get(pn, xa_o2_bce_env_ltbnd(benv))
                ge0 = xa_o2_bce_env_ge0(benv)
                return (
                    (
                        xa_o2_bce_self_lelen_ub_p(tail(lhit), pshad, ge0, lepairs, pnames)
                        if al_truthy(xa_o2_bce_avl_true(pn, ge0))
                        else None
                    )
                    if (not (lhit is None))
                    else None
                )
            else:
                return None
        else:
            return None

# Intersects `ge0` parameter flags on a self-recursive call, allowing unchanged pass-through, `>= 0` const,
# or guarded `i + k` steps.
def xa_o2_bce_merge_self_ge0(flags, args, pnames, pshad, benv, lepairs, funs, acc):
    if (flags is None):
        return reverse(acc)
    else:
        flg = head(flags)
        if al_equal(flg, 0):
            return xa_o2_bce_merge_self_ge0(tail(flags), tail(args), pnames, pshad, benv, lepairs, funs, cons(0, acc))
        else:
            a0 = head(args)
            pn = head(pnames)
            ok = (
                True
                if (symbolp(a0) and al_equal(str(a0), pn) and (xa_sb_has_p(pn, pshad) is None))
                else al_or(
                    ((xa_fixnum_fits(a0) if (a0 >= 0) else None) if numberp(a0) else None),
                    lambda: xa_o2_bce_self_step_ge0_p(a0, pn, pshad, benv, lepairs, funs, pnames)
                )
            )
            return xa_o2_bce_merge_self_ge0(tail(flags), tail(args), tail(pnames), pshad, benv, lepairs, funs, cons((1 if al_truthy(ok) else 0), acc))

# Intersects `ge0` parameter flags on an external call site using `xa-o2-bce-arg-ge0-p`.
def xa_o2_bce_merge_ext_ge0(flags, args, benv, funs, mset, acc):
    if (flags is None):
        return reverse(acc)
    else:
        flg = head(flags)
        if al_equal(flg, 0):
            return xa_o2_bce_merge_ext_ge0(tail(flags), tail(args), benv, funs, mset, cons(0, acc))
        else:
            ok = xa_o2_bce_arg_ge0_p(head(args), benv, funs, mset)
            return xa_o2_bce_merge_ext_ge0(tail(flags), tail(args), benv, funs, mset, cons((1 if al_truthy(ok) else 0), acc))

# Marks a function as escaped (first-class value or arity mismatch) in the BCE table, clearing all its
# range invariants.
def xa_o2_bce_mark_esc(nm, tbl):
    ent = xa_sb_get_val(nm, tbl)
    if (ent is None):
        return tbl
    elif al_truthy(nth(0, ent)):
        return tbl
    else:
        return xa_sb_put(nm, [True, nth(1, ent), None, None], tbl)

# Return true if every flag in a BCE `ge0` flag list is already `0`.
def xa_o2_bce_flags_all_zero_p(fs):
    if (fs is None):
        return True
    elif al_equal(head(fs), 1):
        return None
    else:
        return xa_o2_bce_flags_all_zero_p(tail(fs))

# Records a direct call site against the BCE table in `lelen`, `ge0`, or `both` mode for fixpoint convergence.
def xa_o2_bce_record_call(hn, args, curfn, mode, benv, pshad, mset, funs, finfo, tbl):
    ent = xa_sb_get_val(hn, tbl)
    if (ent is None):
        return tbl
    elif al_truthy(nth(0, ent)):
        return tbl
    else:
        frec = xa_sb_get_val(hn, funs)
        if (not al_equal(xa_list_len(args), nth(1, frec))):
            return xa_o2_bce_mark_esc(hn, tbl)
        else:
            olel = nth(2, ent)
            oge0 = nth(3, ent)
            oseen = nth(1, ent)
            if (al_truthy(oseen) and (olel is None) and al_truthy(xa_o2_bce_flags_all_zero_p(oge0))):
                return tbl
            else:
                fi = xa_sb_get_val(hn, finfo)
                pnames = nth(0, fi)
                ptypes = nth(1, fi)
                if al_eq(mode, sym("both")):
                    nlel = (None if (olel is None) else (xa_o2_bce_self_filter_lelen(olel, args, pnames, pshad, None) if al_equal(hn, curfn) else xa_o2_bce_filter_ext_lelen(olel, args, ptypes, benv, funs, mset, None)))
                    nge0 = (
                        xa_o2_bce_merge_self_ge0(oge0, args, pnames, pshad, benv, nlel, funs, None)
                        if al_equal(hn, curfn)
                        else xa_o2_bce_merge_ext_ge0(oge0, args, benv, funs, mset, None)
                    )
                    nseen = (oseen if al_truthy(oseen) else al_bool((not al_equal(hn, curfn))))
                    return xa_sb_put(hn, [None, nseen, nlel, nge0], tbl)
                elif al_eq(mode, sym("lelen")):
                    nlel = (None if (olel is None) else (xa_o2_bce_self_filter_lelen(olel, args, pnames, pshad, None) if al_equal(hn, curfn) else xa_o2_bce_filter_ext_lelen(olel, args, ptypes, benv, funs, mset, None)))
                    nseen = (oseen if al_truthy(oseen) else al_bool((not al_equal(hn, curfn))))
                    return xa_sb_put(hn, [None, nseen, nlel, oge0], tbl)
                else:
                    nge0 = (
                        xa_o2_bce_merge_self_ge0(oge0, args, pnames, pshad, benv, olel, funs, None)
                        if al_equal(hn, curfn)
                        else xa_o2_bce_merge_ext_ge0(oge0, args, benv, funs, mset, None)
                    )
                    nseen = (oseen if al_truthy(oseen) else al_bool((not al_equal(hn, curfn))))
                    return xa_sb_put(hn, [None, nseen, olel, nge0], tbl)

# Pushes expressions paired with `(benv pshad)` onto the BCE call-site scanner stack.
def xa_o2_bce_push_list(xs, benv, pshad, stk):
    if (xs is None):
        return stk
    else:
        return xa_o2_bce_push_list(tail(xs), benv, pshad, cons([head(xs), benv, pshad], stk))

# Pushes `and`/`or` operands onto the BCE stack, refining `benv` across short-circuiting left-to-right conditions.
def xa_o2_bce_push_andor(args, isand, benv, pshad, funs, mset, stk):
    if (args is None):
        return stk
    elif (tail(args) is None):
        return cons([head(args), benv, pshad], stk)
    else:
        a0 = head(args)
        nb = xa_o2_bce_narrow(a0, isand, benv, funs, mset)
        return xa_o2_bce_push_andor(tail(args), isand, nb, pshad, funs, mset, cons([a0, benv, pshad], stk))

# Pushes `cond` clauses onto the BCE stack, refining each body with its test true and later clauses with
# earlier tests false.
def xa_o2_bce_push_cond(cls, benv, pshad, funs, globs, mset, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_o2_bce_push_cond(tail(cls), benv, pshad, funs, globs, mset, stk)
        else:
            tst = head(cl)
            cbody = tail(cl)
            isdef = xa_o2_tf_cond_kw_p(tst, xa_o2_bce_env_shad(benv), funs, globs)
            tbenv = (benv if al_truthy(isdef) else xa_o2_bce_narrow(tst, True, benv, funs, mset))
            nbenv = (
                benv
                if (al_truthy(isdef) or
                    al_truthy(xa_cond_is_default_p(tst, xa_avl_get("t", xa_o2_bce_env_shad(benv)))))
                else xa_o2_bce_narrow(tst, None, benv, funs, mset)
            )
            s1 = xa_o2_bce_push_list(cbody, tbenv, pshad, stk)
            s2 = (s1 if al_truthy(isdef) else cons([tst, benv, pshad], s1))
            return xa_o2_bce_push_cond(tail(cls), nbenv, pshad, funs, globs, mset, s2)

# Pushes `case` clause bodies onto the BCE call-site scanner stack.
def xa_o2_bce_push_case(cls, benv, pshad, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        s1 = (xa_o2_bce_push_list(tail(cl), benv, pshad, stk) if pairp(cl) else stk)
        return xa_o2_bce_push_case(tail(cls), benv, pshad, s1)

# Sequentially pushes `let*` RHSs, shadowing and propagating BCE facts into each subsequent binding and body.
def xa_o2_bce_push_letstar(bnds, lbody, benv, pshad, tstate, funs, mset, stk):
    if (bnds is None):
        return xa_o2_bce_push_list(lbody, benv, pshad, stk)
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (pairp(tail(b0)) is None) or (symbolp(xa_mac_bnd_var(b0)) is None)):
            return xa_o2_bce_push_letstar(tail(bnds), lbody, benv, pshad, tstate, funs, mset, stk)
        else:
            vsym = xa_mac_bnd_var(b0)
            vn = str(vsym)
            rhs = nth(1, b0)
            s1 = cons([rhs, benv, pshad], stk)
            b1 = xa_o2_bce_shadow_names_benv([vsym], mset, benv)
            nb0 = xa_o2_bce_bind_one_fact(vn, rhs, benv, b1, tstate, funs, mset)
            nb = xa_o2_bce_purge_targets_benv([vn], nb0)
            return xa_o2_bce_push_letstar(tail(bnds), lbody, nb, xa_avl_put(vn, True, pshad), tstate, funs, mset, s1)

# Pushes only compound expressions and symbols present in `tbl` onto the BCE call-site scanner stack.
def xa_o2_bce_push_list_tbl(xs, benv, pshad, tbl, stk):
    if (xs is None):
        return stk
    else:
        x = head(xs)
        return xa_o2_bce_push_list_tbl(tail(xs), benv, pshad, tbl, (
            cons([x, benv, pshad], stk)
            if (pairp(x) or (symbolp(x) and al_truthy(xa_sb_has_p(str(x), tbl))))
            else stk
        ))

# Explicit-stack BCE call-site scanner tracking flow-sensitive `>= 0` and `< (len c)` facts across `if`, `cond`,
# `and`/`or`, `let`/`let*`, and `while`.
def xa_o2_bce_scan_loop(stk, curfn, mode, tstate, funs, globs, mset, finfo, tbl):
    if (stk is None):
        return tbl
    else:
        top = head(stk)
        rem = tail(stk)
        expr = nth(0, top)
        benv = nth(1, top)
        pshad = nth(2, top)
        shad = xa_o2_bce_env_shad(benv)
        if symbolp(expr):
            nm = str(expr)
            if (al_truthy(xa_sb_has_p(nm, tbl)) and (xa_sb_has_p(nm, shad) is None)):
                return xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, xa_o2_bce_mark_esc(nm, tbl))
            else:
                return xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
        elif (pairp(expr) is None):
            return xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(expr, benv, pshad, tbl, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    return xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                elif al_equal(__xar_case_k, sym("if")):
                    argc = xa_list_len(args)
                    if ((argc < 2) or (argc > 3)):
                        return xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(args, benv, pshad, tbl, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    else:
                        tst = head(args)
                        s1 = (
                            (
                                lambda e2:
                                    (
                                        cons([e2, xa_o2_bce_narrow(tst, None, benv, funs, mset), pshad], rem)
                                        if (pairp(e2) or (symbolp(e2) and al_truthy(xa_sb_has_p(str(e2), tbl))))
                                        else rem
                                    )
                            )(nth(2, args))
                            if al_num_eq(argc, 3)
                            else rem
                        )
                        e1 = nth(1, args)
                        s2 = (
                            cons([e1, xa_o2_bce_narrow(tst, True, benv, funs, mset), pshad], s1)
                            if (pairp(e1) or (symbolp(e1) and al_truthy(xa_sb_has_p(str(e1), tbl))))
                            else s1
                        )
                        return xa_o2_bce_scan_loop((
                            cons([tst, benv, pshad], s2)
                            if (pairp(tst) or (symbolp(tst) and al_truthy(xa_sb_has_p(str(tst), tbl))))
                            else s2
                        ), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                elif al_equal(__xar_case_k, sym("and")):
                    return xa_o2_bce_scan_loop(xa_o2_bce_push_andor(args, True, benv, pshad, funs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                elif al_equal(__xar_case_k, sym("or")):
                    return xa_o2_bce_scan_loop(xa_o2_bce_push_andor(args, None, benv, pshad, funs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                elif al_equal(__xar_case_k, sym("cond")):
                    return xa_o2_bce_scan_loop(xa_o2_bce_push_cond(args, benv, pshad, funs, globs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                elif al_equal(__xar_case_k, sym("case")):
                    s1 = (
                        cons([head(args), benv, pshad], xa_o2_bce_push_case(tail(args), benv, pshad, rem))
                        if pairp(args)
                        else rem
                    )
                    return xa_o2_bce_scan_loop(s1, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                elif al_equal(__xar_case_k, sym("let")):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (xa_o2_sc_let_bnds_ok_p(head(args)) is None)):
                        return xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    else:
                        bnds = head(args)
                        bnames = xa_o2_let_bnd_names(bnds, None)
                        b1 = xa_o2_bce_shadow_names_benv(bnames, mset, benv)
                        nb0 = xa_o2_bce_bind_let_facts(bnds, bnds, benv, b1, tstate, funs, mset)
                        nb = xa_o2_bce_purge_targets_benv(bnames, nb0)
                        s1 = xa_o2_bce_push_list_tbl(tail(args), nb, xa_sym_set_add_list(bnames, pshad), tbl, rem)
                        return xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(xa_o2_collect_rhss(bnds, None), benv, pshad, tbl, s1), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                elif al_equal(__xar_case_k, sym("let*")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    else:
                        return xa_o2_bce_scan_loop(xa_o2_bce_push_letstar(head(args), tail(args), benv, pshad, tstate, funs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                elif al_equal(__xar_case_k, sym("mv-let")):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (xa_proper_list_p(head(args)) is None) or
                        (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    else:
                        vars = head(args)
                        nb = xa_o2_bce_shadow_names_benv(vars, mset, benv)
                        s1 = cons(
                            [nth(1, args), benv, pshad],
                            xa_o2_bce_push_list_tbl(tail(tail(args)), nb, xa_sym_set_add_list(vars, pshad), tbl, rem)
                        )
                        return xa_o2_bce_scan_loop(s1, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                elif al_equal(__xar_case_k, sym("lambda")):
                    if ((pairp(args) is None) or
                        (xa_proper_list_p(head(args)) is None) or
                        (xa_o2_sc_all_syms_p(head(args)) is None)):
                        return xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    else:
                        ps = head(args)
                        nb = xa_o2_bce_shadow_names_benv(ps, mset, benv)
                        return xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(tail(args), nb, xa_sym_set_add_list(ps, pshad), tbl, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                else:
                    hn = str(hd)
                    if ((al_len(hn) > 0) and al_num_eq(al_at(hn, 0), 95)):
                        if al_equal(hn, "__xa_vec_lit"):
                            return xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                        elif al_equal(hn, "__xa_while"):
                            if (pairp(args) is None):
                                return xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                            else:
                                s1 = xa_o2_bce_push_list_tbl(tail(args), xa_o2_bce_narrow(head(args), True, benv, funs, mset), pshad, tbl, rem)
                                return xa_o2_bce_scan_loop(cons([head(args), benv, pshad], s1), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                        elif (al_equal(hn, "__xa_setq") or al_equal(hn, "__xa_uniq")):
                            return xa_o2_bce_scan_loop((cons([nth(1, args), benv, pshad], rem) if pairp(tail(args)) else rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                        else:
                            tbl2 = (
                                xa_o2_bce_record_call(hn, args, curfn, mode, benv, pshad, mset, funs, finfo, tbl)
                                if (al_truthy(xa_sb_has_p(hn, tbl)) and (xa_sb_has_p(hn, shad) is None))
                                else tbl
                            )
                            return xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(args, benv, pshad, tbl2, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl2)
                    else:
                        tbl2 = (
                            xa_o2_bce_record_call(hn, args, curfn, mode, benv, pshad, mset, funs, finfo, tbl)
                            if (al_truthy(xa_sb_has_p(hn, tbl)) and (xa_sb_has_p(hn, shad) is None))
                            else tbl
                        )
                        return xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(args, benv, pshad, tbl2, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl2)

# Generates all candidate `(bound-param-idx . ctr-param-idx)` `lelen` pairs for unmutated parameters of a
# `def-` function.
def xa_o2_bce_seed_lelen(pnames, ptypes, idx, allnames, alltypes, mset, seen, acc):
    if (pnames is None):
        return reverse(acc)
    else:
        pn = head(pnames)
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        okj = (
            al_bool((not al_equal(pn, "nil"))) and
            (
                al_bool((not al_equal(pn, "t"))) and
                (
                    al_bool((xa_sb_has_p(pn, seen) is None)) and
                    (al_bool((xa_sb_has_p(pn, mset) is None)) and (al_equal(pt, 0) or al_equal(pt, 1)))
                )
            )
        )
        nacc = (xa_o2_bce_seed_lelen_k(idx, pn, allnames, alltypes, 0, mset, acc) if al_truthy(okj) else acc)
        return xa_o2_bce_seed_lelen(tail(pnames), rpt, (idx + 1), allnames, alltypes, mset, xa_avl_put(pn, True, seen), nacc)

# Pairs candidate bound parameter `j` with every distinct unmutated container-compatible parameter `k`.
def xa_o2_bce_seed_lelen_k(j, pnj, klist, ktypes, k, mset, acc):
    if (klist is None):
        return acc
    else:
        pnk = head(klist)
        ptk = (0 if (ktypes is None) else head(ktypes))
        rptk = (None if (ktypes is None) else tail(ktypes))
        okk = (
            (
                (
                    (
                        (True if al_equal(ptk, 0) else xa_o2_bce_ctr_typ_p(ptk))
                        if (xa_sb_has_p(pnk, mset) is None)
                        else None
                    )
                    if (not al_equal(pnk, "t"))
                    else None
                )
                if (not al_equal(pnk, "nil"))
                else None
            )
            if (not al_equal(j, k))
            else None
        )
        return xa_o2_bce_seed_lelen_k(j, pnj, tail(klist), rptk, (k + 1), mset, (cons(cons(j, k), acc) if al_truthy(okk) else acc))

# Initializes per-parameter `ge0` candidate flags (`1` for unique unmutated `any`/`i64` params, `0` otherwise).
def xa_o2_bce_seed_ge0(pnames, ptypes, mset, seen, acc):
    if (pnames is None):
        return reverse(acc)
    else:
        pn = head(pnames)
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        ok = (
            al_bool((not al_equal(pn, "nil"))) and
            (
                al_bool((not al_equal(pn, "t"))) and
                (
                    al_bool((xa_sb_has_p(pn, seen) is None)) and
                    (al_bool((xa_sb_has_p(pn, mset) is None)) and (al_equal(pt, 0) or al_equal(pt, 1)))
                )
            )
        )
        return xa_o2_bce_seed_ge0(tail(pnames), rpt, mset, xa_avl_put(pn, True, seen), cons((1 if al_truthy(ok) else 0), acc))

# Returns `t` if any entry in a BCE `ge0` flag list is `1` (candidate non-negative parameter).
def xa_o2_bce_any_ge0_p(flags):
    if (flags is None):
        return None
    elif al_equal(head(flags), 1):
        return True
    else:
        return xa_o2_bce_any_ge0_p(tail(flags))

# Seeds untraced, non-exported `defun-local` functions with initial `lelen` and `ge0` candidate invariants for BCE,
# skipping functions with no candidate facts and reusing precomputed `mres-tbl` entries when available.
def xa_o2_bce_init_cands_with(names, mod, hasexps, expset, tfn, funs, ftypes, mres_tbl, finfo, tbl):
    if (names is None):
        return cons(finfo, tbl)
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        if (frec is None):
            return xa_o2_bce_init_cands_with(tail(names), mod, hasexps, expset, tfn, funs, ftypes, mres_tbl, finfo, tbl)
        else:
            fid = head(frec)
            arity = nth(1, frec)
            params = nth(2, frec)
            body = nth(3, frec)
            lhit = xa_sb_get(fn, xa_cmod_xcmlocals(mod))
            isloc = (tail(lhit) if (not (lhit is None)) else None)
            isexp = al_bool((not (xa_sb_has_p(fn, expset) is None)))
            if ((isloc is None) or
                al_truthy(isexp) or
                (fid <= 0) or
                (arity <= 0) or
                (body is None) or
                al_truthy(xa_trace_matches_p(tfn, fn)) or
                al_equal(fn, "xa-std-lparen") or
                al_equal(fn, "xa-std-rparen")):
                return xa_o2_bce_init_cands_with(tail(names), mod, hasexps, expset, tfn, funs, ftypes, mres_tbl, finfo, tbl)
            else:
                mhit = xa_sb_get_val(fn, mres_tbl)
                mres = (mhit if (not (mhit is None)) else xa_analyze_fn_body_with(params, body))
                mset = nth(2, mres)
                pnames = xa_param_names_list(params, None)
                fthit = xa_sb_get_val(fn, ftypes)
                ptypes = (None if (fthit is None) else head(fthit))
                le0 = xa_o2_bce_seed_lelen(pnames, ptypes, 0, pnames, ptypes, mset, None, None)
                ge0 = xa_o2_bce_seed_ge0(pnames, ptypes, mset, None, None)
                if ((le0 is None) and (xa_o2_bce_any_ge0_p(ge0) is None)):
                    return xa_o2_bce_init_cands_with(tail(names), mod, hasexps, expset, tfn, funs, ftypes, mres_tbl, finfo, tbl)
                else:
                    shad0 = xa_sym_set_add_list(params, None)
                    tenv0 = xa_typ_env_bind_params(params, ptypes, None)
                    nfinfo = xa_sb_put(fn, [pnames, ptypes, mset, shad0, tenv0], finfo)
                    ntbl = xa_sb_put(fn, [None, None, le0, ge0], tbl)
                    return xa_o2_bce_init_cands_with(tail(names), mod, hasexps, expset, tfn, funs, ftypes, mres_tbl, nfinfo, ntbl)

# Populates a function's entry `benv` `lelen` map from its currently proven `(j . k)` parameter pairs.
def xa_o2_bce_seed_fn_lelen(pairs, pnames, lelen):
    if (pairs is None):
        return lelen
    else:
        pr = head(pairs)
        return xa_o2_bce_seed_fn_lelen(tail(pairs), pnames, xa_o2_bce_add_lelen(nth(head(pr), pnames), nth(tail(pr), pnames), lelen))

# Populates a function's entry `benv` `ge0` set from its currently proven `ge0` parameter flags.
def xa_o2_bce_seed_fn_ge0(pnames, flags, ge0):
    if ((pnames is None) or (flags is None)):
        return ge0
    elif al_equal(head(flags), 1):
        return xa_o2_bce_seed_fn_ge0(tail(pnames), tail(flags), xa_avl_put(head(pnames), True, ge0))
    else:
        return xa_o2_bce_seed_fn_ge0(tail(pnames), tail(flags), ge0)

# Constructs a function's entry BCE environment (`benv`) combining parameter types with current
# inter-procedural `ge0`/`lelen` proofs.
def xa_o2_bce_fn_benv0(fn, funs, ftypes, tbl, finfo):
    fi = xa_sb_get_val(fn, finfo)
    if (not (fi is None)):
        pnames = nth(0, fi)
        shad0 = nth(3, fi)
        tenv0 = nth(4, fi)
        ent = xa_sb_get_val(fn, tbl)
        if ((ent is None) or al_truthy(nth(0, ent))):
            return xa_o2_bce_env_mk(shad0, tenv0, None, None, None, None)
        else:
            ge0 = xa_o2_bce_seed_fn_ge0(pnames, nth(3, ent), None)
            lelen = xa_o2_bce_seed_fn_lelen(nth(2, ent), pnames, None)
            return xa_o2_bce_env_mk(shad0, tenv0, ge0, lelen, None, None)
    else:
        frec = xa_sb_get_val(fn, funs)
        params = nth(2, frec)
        fthit = xa_sb_get_val(fn, ftypes)
        ptypes = (None if (fthit is None) else head(fthit))
        shad0 = xa_sym_set_add_list(params, None)
        tenv0 = xa_typ_env_bind_params(params, ptypes, None)
        return xa_o2_bce_env_mk(shad0, tenv0, None, None, None, None)

# Runs one BCE call-site/escape scan sweep across function bodies mentioning any BCE candidate, reusing `mres-tbl`.
def xa_o2_bce_scan_defuns_with(names, mode, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl):
    if (names is None):
        return tbl
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        body = nth(3, frec)
        if ((body is None) or (xa_o2_body_mentions_tbl_loop(body, tbl) is None)):
            return xa_o2_bce_scan_defuns_with(tail(names), mode, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl)
        else:
            params = nth(2, frec)
            fi = xa_sb_get_val(fn, finfo)
            mset = (nth(2, fi) if (not (fi is None)) else (nth(2, xa_sb_get_val(fn, mres_tbl)) if (not (xa_sb_get_val(fn, mres_tbl) is None)) else nth(2, xa_analyze_fn_body_with(params, body))))
            benv0 = xa_o2_bce_fn_benv0(fn, funs, ftypes, tbl, finfo)
            tstate = [fn, ftypes, stypes, mset, sym("sound"), funs]
            ntbl = xa_o2_bce_scan_loop(xa_o2_bce_push_list(body, benv0, None, None), fn, mode, tstate, funs, globs, mset, finfo, tbl)
            return xa_o2_bce_scan_defuns_with(tail(names), mode, funs, globs, ftypes, stypes, finfo, mres_tbl, ntbl)

# Executes one full BCE analysis sweep across all module functions and top-level forms with optional `mres-tbl`.
def xa_o2_bce_run_pass_with(names, tops, mode, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl):
    t1 = xa_o2_bce_scan_defuns_with(names, mode, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl)
    if ((tops is None) or (xa_o2_body_mentions_tbl_loop(tops, t1) is None)):
        return t1
    else:
        tmset = xa_typ_scan_mset_loop(tops, None)
        benv0 = xa_o2_bce_env_mk(None, None, None, None, None, None)
        tstate = ["", ftypes, stypes, tmset, sym("sound"), funs]
        return xa_o2_bce_scan_loop(xa_o2_bce_push_list(tops, benv0, None, None), "", mode, tstate, funs, globs, tmset, finfo, t1)

# Diffs two BCE summary tables over the function list and returns names whose entry-env facts (`esc`, `lelen`, `ge0`)
# actually changed (ignoring the `called` bit, which does not affect `xa-o2-bce-fn-benv0`).
def xa_o2_bce_changed_names(names, t1, t2, acc):
    if (names is None):
        return reverse(acc)
    else:
        fn = head(names)
        h1 = xa_sb_get_val(fn, t1)
        h2 = xa_sb_get_val(fn, t2)
        if (al_equal(h1, h2) or
            ((not (h1 is None)) and
                (not (h2 is None)) and
                al_equal(nth(0, h1), nth(0, h2)) and
                al_equal(nth(2, h1), nth(2, h2)) and
                al_equal(nth(3, h1), nth(3, h2)))):
            return xa_o2_bce_changed_names(tail(names), t1, t2, acc)
        else:
            return xa_o2_bce_changed_names(tail(names), t1, t2, cons(fn, acc))

# Iterates BCE inter-procedural analysis over only the dirty function subset (up to 64 rounds), reusing `mres-tbl`.
def xa_o2_bce_fixpt_dirty_with(allnames, dirty, mode, round, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl):
    if (round >= 64):
        return None
    else:
        ntbl = xa_o2_bce_scan_defuns_with(dirty, mode, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl)
        ndirty = xa_o2_bce_changed_names(allnames, tbl, ntbl, None)
        if (ndirty is None):
            return ntbl
        else:
            return xa_o2_bce_fixpt_dirty_with(allnames, ndirty, mode, (round + 1), funs, globs, ftypes, stypes, finfo, mres_tbl, ntbl)

# Iterates `xa-o2-bce-run-pass-with` up to 64 rounds until inter-procedural `ge0`/`lelen` invariants stabilize.
def xa_o2_bce_fixpt_with(names, tops, mode, round, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl):
    if (round >= 64):
        return None
    else:
        ntbl = xa_o2_bce_run_pass_with(names, tops, mode, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl)
        dirty = xa_o2_bce_changed_names(names, tbl, ntbl, None)
        if (dirty is None):
            return ntbl
        else:
            return xa_o2_bce_fixpt_dirty_with(names, dirty, mode, (round + 1), funs, globs, ftypes, stypes, finfo, mres_tbl, ntbl)

# Extracts parameter names whose finalized BCE `ge0` flag remained `1`.
def xa_o2_bce_collect_ge0(pnames, flags, acc):
    if ((pnames is None) or (flags is None)):
        return reverse(acc)
    else:
        return xa_o2_bce_collect_ge0(tail(pnames), tail(flags), (cons(head(pnames), acc) if al_equal(head(flags), 1) else acc))

# Maps finalized `(bound-idx . ctr-idx)` BCE `lelen` pairs into `(bound-name . ctr-name)` pairs.
def xa_o2_bce_collect_lelen(pnames, pairs, acc):
    if (pairs is None):
        return reverse(acc)
    else:
        pr = head(pairs)
        return xa_o2_bce_collect_lelen(pnames, tail(pairs), cons(cons(nth(head(pr), pnames), nth(tail(pr), pnames)), acc))

# Builds the final `bcetbl` mapping called, non-escaped local functions to `(ge0-params . lelen-pairs)`.
def xa_o2_bce_finalize(names, tbl, finfo, out):
    if (names is None):
        return out
    else:
        fn = head(names)
        ent = xa_sb_get_val(fn, tbl)
        if (ent is None):
            return xa_o2_bce_finalize(tail(names), tbl, finfo, out)
        elif (al_truthy(nth(0, ent)) or (nth(1, ent) is None)):
            return xa_o2_bce_finalize(tail(names), tbl, finfo, out)
        else:
            pnames = nth(0, xa_sb_get_val(fn, finfo))
            ge0s = xa_o2_bce_collect_ge0(pnames, nth(3, ent), None)
            lelens = xa_o2_bce_collect_lelen(pnames, nth(2, ent), None)
            if ((ge0s is None) and (lelens is None)):
                return xa_o2_bce_finalize(tail(names), tbl, finfo, out)
            else:
                return xa_o2_bce_finalize(tail(names), tbl, finfo, xa_sb_put(fn, cons(ge0s, lelens), out))

# Top-level `-O2` inter-procedural BCE analysis reusing precomputed `expset` and `mres-tbl`.
def xa_o2_compute_bcetbl_with(mod, hasexps, expset, mres_tbl):
    names = xa_cmod_xcmfunord(mod)
    funs = xa_cmod_xcmfuns(mod)
    globs = xa_cmod_xcmglobs(mod)
    tt = xa_cmod_typtbl(mod)
    ftypes = (None if (tt is None) else head(tt))
    stypes = (None if (tt is None) else head(tail(tt)))
    sr = xa_o2_bce_init_cands_with(names, mod, hasexps, expset, xa_cmod_trace_fn(mod), funs, ftypes, mres_tbl, None, None)
    finfo = head(sr)
    tbl0 = tail(sr)
    if (tbl0 is None):
        return None
    else:
        tops = xa_cmod_xcmtops(mod)
        tbl1 = xa_o2_bce_fixpt_with(names, tops, sym("both"), 0, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl0)
        if (tbl1 is None):
            return None
        else:
            return xa_o2_bce_finalize(names, tbl1, finfo, None)

# Single-pass bitmask-filtered FBIP candidate seeder populating `cons`, `vec`, `map`, and `rev` candidate tables
# simultaneously while reusing `fseed` and cached `mres-tbl`.
def xa_o2_fbip_seed_all(names, mod, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, c0, v0, m0, r0):
    if (names is None):
        return [c0, v0, m0, r0]
    else:
        fn = head(names)
        if (xa_fp_can_seed_p(fn, mod, hasexps, expset) is None):
            return xa_o2_fbip_seed_all(tail(names), mod, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, c0, v0, m0, r0)
        else:
            frec = xa_sb_get_val(fn, funs)
            arity = nth(1, frec)
            if al_equal(arity, 0):
                return xa_o2_fbip_seed_all(tail(names), mod, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, c0, v0, m0, r0)
            else:
                params = nth(2, frec)
                body = nth(3, frec)
                mask = xa_o2_fbip_body_mask_loop(body, fn, 0)
                need_c = (al_bool(al_num_eq((mask & 3), 3)) if al_truthy(do_c) else None)
                need_v = al_bool(al_num_eq((mask & 5), 5))
                need_m = al_bool(al_num_eq((mask & 9), 9))
                need_r = (al_bool((not al_num_eq((mask & 16), 0))) if al_truthy(do_r) else None)
                if ((
                    need_c
                    if al_truthy(need_c)
                    else (need_v if al_truthy(need_v) else (need_m if al_truthy(need_m) else need_r))
                ) is None):
                    return xa_o2_fbip_seed_all(tail(names), mod, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, c0, v0, m0, r0)
                else:
                    mhit = xa_sb_get_val(fn, mres_tbl)
                    mres = (mhit if (not (mhit is None)) else xa_analyze_fn_body_with(params, body))
                    cset = nth(1, mres)
                    mset = nth(2, mres)
                    nc = (
                        (
                            lambda bs:
                                (
                                    lambda fres:
                                        (c0 if (fres is None) else xa_sb_put(fn, [0, 0, tail(fres)], c0))
                                )(xa_o2_lin_init_flags(fn, arity, params, 0, params, body, mset, cset, None, None, bs))
                        )(xa_o2_bshad_loop(body, xa_o2_bshad_names(params, fseed)))
                        if al_truthy(need_c)
                        else c0
                    )
                    nv = (
                        (
                            lambda fres:
                                (v0 if (fres is None) else xa_sb_put(fn, [0, 0, tail(fres)], v0))
                        )(xa_o2_vlin_init_flags(fn, arity, params, 0, params, body, mset, cset, None, funs, None))
                        if al_truthy(need_v)
                        else v0
                    )
                    nm = (
                        (
                            lambda fres:
                                (m0 if (fres is None) else xa_sb_put(fn, [0, 0, tail(fres)], m0))
                        )(xa_o2_mlin_init_flags(fn, arity, params, 0, params, body, mset, cset, None, funs, None))
                        if al_truthy(need_m)
                        else m0
                    )
                    nr = (
                        (
                            lambda fres:
                                (r0 if (fres is None) else xa_sb_put(fn, [0, 0, tail(fres)], r0))
                        )(xa_o2_rlin_init_flags(fn, arity, params, 0, params, body, mset, cset, None, None))
                        if al_truthy(need_r)
                        else r0
                    )
                    return xa_o2_fbip_seed_all(tail(names), mod, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, nc, nv, nm, nr)

# Build union lookup table of all seeded FBIP candidates (`ccand`, `vcand`, `mcand`, `rcand`) for single-pass caller filtering.
def xa_o2_fbip_union_cands(names, ccand, vcand, mcand, rcand, acc):
    if (names is None):
        return acc
    else:
        fn = head(names)
        if ((al_truthy(ccand) and al_truthy(xa_sb_has_p(fn, ccand))) or
            (al_truthy(vcand) and al_truthy(xa_sb_has_p(fn, vcand))) or
            (al_truthy(mcand) and al_truthy(xa_sb_has_p(fn, mcand))) or
            (al_truthy(rcand) and al_truthy(xa_sb_has_p(fn, rcand)))):
            return xa_o2_fbip_union_cands(tail(names), ccand, vcand, mcand, rcand, xa_sb_put(fn, True, acc))
        else:
            return xa_o2_fbip_union_cands(tail(names), ccand, vcand, mcand, rcand, acc)

# Pre-filter module functions once to those whose body mentions any FBIP candidate, avoiding up to 4 full-module AST scans.
def xa_o2_fbip_filter_callers(names, funs, union_tbl, acc):
    if (names is None):
        return reverse(acc)
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        body = (None if (frec is None) else nth(3, frec))
        if ((not (body is None)) and al_truthy(xa_o2_body_mentions_tbl_loop(body, union_tbl))):
            return xa_o2_fbip_filter_callers(tail(names), funs, union_tbl, cons(fn, acc))
        else:
            return xa_o2_fbip_filter_callers(tail(names), funs, union_tbl, acc)

# FBIP linearity tables `(ctbl vtbl mtbl rtbl)` from unified single-pass seeding and caller pre-filtering, reusing the
# precomputed `fseed`/`mres-tbl`.
def xa_o2_lintbl_fbip(mod, names, funs, tops, hasexps, expset, fseed, mres_tbl):
    do_c = al_bool((xa_o2_lin_ops_shadowed_p(funs) is None))
    do_r = al_bool((xa_o2_rlin_ops_shadowed_p(funs) is None))
    seeds = xa_o2_fbip_seed_all(names, mod, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, None, None, None, None)
    ccand = nth(0, seeds)
    vcand = nth(1, seeds)
    mcand = nth(2, seeds)
    rcand = nth(3, seeds)
    n_active = al_wrap(((0 if (ccand is None) else 1) + al_wrap(((0 if (vcand is None) else 1) + al_wrap(((0 if (mcand is None) else 1) + (0 if (rcand is None) else 1)))))))
    scan_names = (
        xa_o2_fbip_filter_callers(names, funs, xa_o2_fbip_union_cands(names, ccand, vcand, mcand, rcand, None), None)
        if (n_active >= 2)
        else names
    )
    ctbl = (
        None
        if (ccand is None)
        else (
            lambda t1:
                (
                    lambda t2:
                        xa_o2_lin_finalize(names, funs, t2, None)
                )((
                        t1
                        if ((tops is None) or (xa_o2_body_mentions_tbl_loop(tops, t1) is None))
                        else xa_o2_lin_scan_loop(xa_push_exprs_with(None, None, tops), "", mod, t1)
                    ))
        )(xa_o2_lin_scan_defuns(scan_names, mod, ccand))
    )
    vtbl = (
        None
        if (vcand is None)
        else (
            lambda t1:
                (
                    lambda t2:
                        xa_o2_vlin_finalize(names, funs, t2, None)
                )((
                        t1
                        if ((tops is None) or (xa_o2_body_mentions_tbl_loop(tops, t1) is None))
                        else xa_o2_vlin_scan_loop(xa_o2_rlin_push3(tops, None, None, None), "", mod, t1)
                    ))
        )(xa_o2_vlin_scan_defuns(scan_names, mod, vcand))
    )
    mtbl = (
        None
        if (mcand is None)
        else (
            lambda t1:
                (
                    lambda t2:
                        xa_o2_mlin_finalize(names, funs, t2, None)
                )((
                        t1
                        if ((tops is None) or (xa_o2_body_mentions_tbl_loop(tops, t1) is None))
                        else xa_o2_mlin_scan_loop(xa_o2_rlin_push3(tops, None, None, None), "", mod, t1)
                    ))
        )(xa_o2_mlin_scan_defuns(scan_names, mod, mcand))
    )
    rtbl = (
        None
        if (rcand is None)
        else (
            lambda t1:
                (
                    lambda t2:
                        xa_o2_vlin_finalize(names, funs, t2, None)
                )((
                        t1
                        if ((tops is None) or (xa_o2_body_mentions_tbl_loop(tops, t1) is None))
                        else xa_o2_rlin_scan_loop(xa_o2_rlin_push3(tops, None, None, None), "", mod, t1)
                    ))
        )(xa_o2_rlin_scan_defuns(scan_names, mod, rcand))
    )
    return [ctbl, vtbl, mtbl, rtbl]

# `pmap-vec` worker running one independent `-O2` lintbl analysis: the FBIP tables, `noalloc`, `totaltbl`, the
# bounds-check table, or a no-op filler (`nil`) that keeps the wave at the pool's 4-task minimum.
def xa_o2_lintbl_task(task):
    tag = head(task)
    a = tail(task)
    if al_eq(tag, sym("fbip")):
        return xa_o2_lintbl_fbip(nth(0, a), nth(1, a), nth(2, a), nth(3, a), nth(4, a), nth(5, a), nth(6, a), nth(7, a))
    elif al_eq(tag, sym("na")):
        return xa_o2_compute_noalloc_with(nth(0, a), nth(1, a), nth(2, a))
    elif al_eq(tag, sym("tt")):
        return xa_o2_compute_totaltbl_with(nth(0, a), nth(1, a))
    elif al_eq(tag, sym("bce")):
        return xa_o2_compute_bcetbl_with(nth(0, a), nth(1, a), nth(2, a), nth(3, a))
    else:
        return None

# Builds the 7-table `-O2` inter-procedural analysis bundle (FBIP linearity, `noalloc`, `totaltbl`, `bcetbl`),
# using unified single-pass FBIP seeding and caller pre-filtering, precomputed `fseed`/`hasraw`/`mres-tbl`, and reusing
# `noalloc`/`totaltbl` when AST rewriting made no changes. The analyses are mutually independent, so non-sandbox
# modules with >=32 defs run them as one 4-task `pmap-vec` wave (in sequential order, so traps keep their precedence).
def xa_o2_compute_lintbl_mres(mod, reuse, noalloc0, totaltbl0, fseed, hasraw, mres_tbl):
    names = xa_cmod_xcmfunord(mod)
    funs = xa_cmod_xcmfuns(mod)
    tops = xa_cmod_xcmtops(mod)
    exps = xa_cmod_xcmexports(mod)
    hasexps = al_bool((al_bool((exps is None)) is None))
    expset = xa_fp_build_exp_set(exps, None)
    par_p = (al_bool((xa_cmod_sandbox_p(mod) is None)) and al_bool((xa_list_len(names) >= 32)))
    rv = (
        pmap_vec(
            xa_o2_lintbl_task,
            [
                [sym("fbip"), mod, names, funs, tops, hasexps, expset, fseed, mres_tbl],
                ([sym("nop")] if al_truthy(reuse) else [sym("na"), mod, hasraw, mres_tbl]),
                ([sym("nop")] if al_truthy(reuse) else [sym("tt"), mod, mres_tbl]),
                [sym("bce"), mod, hasexps, expset, mres_tbl]
            ]
        )
        if al_truthy(par_p)
        else None
    )
    fb = (
        al_at(rv, 0)
        if al_truthy(par_p)
        else xa_o2_lintbl_fbip(mod, names, funs, tops, hasexps, expset, fseed, mres_tbl)
    )
    ctbl = nth(0, fb)
    vtbl = nth(1, fb)
    mtbl = nth(2, fb)
    rtbl = nth(3, fb)
    noalloc = (noalloc0 if al_truthy(reuse) else (al_at(rv, 1) if al_truthy(par_p) else xa_o2_compute_noalloc_with(mod, hasraw, mres_tbl)))
    totaltbl = (totaltbl0 if al_truthy(reuse) else (al_at(rv, 2) if al_truthy(par_p) else xa_o2_compute_totaltbl_with(mod, mres_tbl)))
    bcetbl = (
        al_at(rv, 3)
        if al_truthy(par_p)
        else xa_o2_compute_bcetbl_with(mod, hasexps, expset, mres_tbl)
    )
    if ((ctbl is None) and
        (vtbl is None) and
        (mtbl is None) and
        (rtbl is None) and
        (noalloc is None) and
        (totaltbl is None) and
        (bcetbl is None)):
        return None
    else:
        return [ctbl, vtbl, mtbl, rtbl, noalloc, totaltbl, bcetbl]

# Push all elements of a vector onto the depth-check worklist at depth `d`.
def xa_ast_depth_push_vec(v, i, d, stk):
    if (i < 0):
        return stk
    else:
        return xa_ast_depth_push_vec(v, al_wrap((i - 1)), d, cons(cons(al_at(v, i), d), stk))

# Walk a list spine iteratively at depth `d` (matching `rt_msg_encode`/`rt_w2p_enc_val` spine encoding),
# pushing nested pair/vector elements at depth `d + 1` onto `stk`.
def xa_ast_depth_scan_list(xs, d, lim, stk):
    if pairp(xs):
        hd = head(xs)
        if (pairp(hd) or vecp(hd)):
            if (d >= lim):
                return True
            else:
                return xa_ast_depth_scan_list(tail(xs), d, lim, cons(cons(hd, al_wrap((d + 1))), stk))
        else:
            return xa_ast_depth_scan_list(tail(xs), d, lim, stk)
    elif vecp(xs):
        if (d >= lim):
            return True
        else:
            return xa_ast_depth_loop(cons(cons(xs, al_wrap((d + 1))), stk), lim)
    else:
        return xa_ast_depth_loop(stk, lim)

# Explicit-stack traversal checking whether an S-expression / vector tree exceeds `lim` IPC nesting depth.
def xa_ast_depth_loop(stk, lim):
    if (stk is None):
        return None
    else:
        it = head(stk)
        rem = tail(stk)
        x = head(it)
        d = tail(it)
        if (d > lim):
            return True
        elif pairp(x):
            return xa_ast_depth_scan_list(x, d, lim, rem)
        elif vecp(x):
            if (d >= lim):
                return True
            else:
                return xa_ast_depth_loop(xa_ast_depth_push_vec(x, al_wrap((al_len(x) - 1)), al_wrap((d + 1)), rem), lim)
        else:
            return xa_ast_depth_loop(rem, lim)

# Return true if `x` exceeds `lim` nesting depth (matching `pmap-vec` IPC's spine-iterative encoding).
def xa_ast_exceeds_depth_p(x, lim):
    if (pairp(x) or vecp(x)):
        return xa_ast_depth_loop([cons(x, 0)], lim)
    else:
        return None

# Pushes element pairs of two equal-length vectors onto the AST equality worklist.
def xa_ast_equal_push_vec(a, b, i, stk):
    if (i < 0):
        return stk
    else:
        return xa_ast_equal_push_vec(a, b, al_wrap((i - 1)), cons(cons(al_vec_ref(a, i), al_vec_ref(b, i)), stk))

# Explicit-stack structural equality step for arbitrarily deep ASTs, avoiding runtime `equal`'s 512-level cap.
def xa_ast_equal_step(a, b, stk):
    if al_eq(a, b):
        if f64p(a):
            if al_equal(a, b):
                if (stk is None):
                    return True
                else:
                    return xa_ast_equal_step(head(head(stk)), tail(head(stk)), tail(stk))
            else:
                return None
        elif (stk is None):
            return True
        else:
            return xa_ast_equal_step(head(head(stk)), tail(head(stk)), tail(stk))
    elif (pairp(a) and pairp(b)):
        ha = head(a)
        hb = head(b)
        ta = tail(a)
        tb = tail(b)
        if al_eq(ha, hb):
            if f64p(ha):
                if al_equal(ha, hb):
                    return xa_ast_equal_step(ta, tb, stk)
                else:
                    return None
            else:
                return xa_ast_equal_step(ta, tb, stk)
        elif ((pairp(ha) and pairp(hb)) or (vecp(ha) and vecp(hb))):
            if ((ta is None) and (tb is None)):
                return xa_ast_equal_step(ha, hb, stk)
            else:
                return xa_ast_equal_step(ha, hb, cons(cons(ta, tb), stk))
        elif (pairp(ha) or pairp(hb) or vecp(ha) or vecp(hb)):
            return None
        elif al_equal(ha, hb):
            return xa_ast_equal_step(ta, tb, stk)
        else:
            return None
    elif (vecp(a) and vecp(b)):
        na = al_len(a)
        if (not al_num_eq(na, al_len(b))):
            return None
        else:
            nstk = xa_ast_equal_push_vec(a, b, al_wrap((na - 1)), stk)
            if (nstk is None):
                return True
            else:
                return xa_ast_equal_step(head(head(nstk)), tail(head(nstk)), tail(nstk))
    elif (pairp(a) or pairp(b) or vecp(a) or vecp(b)):
        return None
    elif al_equal(a, b):
        if (stk is None):
            return True
        else:
            return xa_ast_equal_step(head(head(stk)), tail(head(stk)), tail(stk))
    else:
        return None

# Structural equality for AST expressions and bodies of arbitrary depth without hitting `equal`'s 512-level cap.
def xa_ast_equal_p(a, b):
    return xa_ast_equal_step(a, b, None)

# Decide whether a function's 1-expression body may be inlined by `xa-o2-try-inline-ctor-acc` or `xa-typ-fn-returns-raw-i64-p`
# so `stub-funs` retains it verbatim for parallel `-O2` workers while stripping all other function bodies.
def xa_o2_rw_keep_frec_p(frec):
    body = nth(3, frec)
    if ((body is None) or (not (tail(body) is None))):
        return None
    else:
        b0 = head(body)
        if ((pairp(b0) is None) or (symbolp(head(b0)) is None)):
            return None
        else:
            bh = str(head(b0))
            arity = nth(1, frec)
            params = nth(2, frec)
            if (al_equal(bh, "vec") or
                al_equal(bh, "__xa_raw_f64_struct") or
                al_equal(bh, "__xa_raw_i64_struct") or
                al_equal(bh, "vec-ref") or
                al_equal(bh, "__xa_raw_f64_ref") or
                al_equal(bh, "__xa_raw_i64_ref")):
                return al_bool((xa_ast_exceeds_depth_p(body, 200) is None))
            elif (al_equal(arity, 1) and
                pairp(params) and
                symbolp(head(params)) and
                (al_truthy(xa_o2_adt_acc_body_p(b0, str(head(params)), None)) or
                    al_truthy(xa_o2_pred_body_p(b0, str(head(params)), None)))):
                return al_bool((xa_ast_exceeds_depth_p(body, 200) is None))
            else:
                return None

# Build a compact stub function table for parallel `-O2` rewrite workers (keeping inlineable ctor/acc/pred bodies,
# stripping all other AST bodies to `(list 0)` so IPC never ships the full module AST to every worker).
def xa_o2_rw_build_stubs(names, funs, acc):
    if (names is None):
        return acc
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        if (frec is None):
            return xa_o2_rw_build_stubs(tail(names), funs, acc)
        else:
            stub = (
                frec
                if al_truthy(xa_o2_rw_keep_frec_p(frec))
                else [head(frec), nth(1, frec), None, (None if (nth(3, frec) is None) else [0])]
            )
            return xa_o2_rw_build_stubs(tail(names), funs, xa_sb_put(fn, stub, acc))

# Precompute single-return status (`1` vs `2`) for every `noalloc0` function so parallel CSE never needs callee AST bodies.
def xa_o2_precompute_noalloc_retcnts(names, noalloc0, funs, globs, retcnts):
    if (names is None):
        return retcnts
    else:
        fn = head(names)
        if (al_truthy(xa_sb_has_p(fn, noalloc0)) and (xa_sb_get_val(fn, retcnts) is None)):
            v = (1 if al_truthy(xa_o2_function_single_ret_p(fn, funs, globs, retcnts)) else 2)
            return xa_o2_precompute_noalloc_retcnts(tail(names), noalloc0, funs, globs, xa_sb_put(fn, v, retcnts))
        else:
            return xa_o2_precompute_noalloc_retcnts(tail(names), noalloc0, funs, globs, retcnts)

# Partition functions into depth-safe `(fn frec mres)` items (<=200) for parallel `-O2` rewriting and `deep` names for sequential fallback.
def xa_o2_rw_collect_items(names, funs, mres_tbl, safe, deep):
    if (names is None):
        return cons(reverse(safe), reverse(deep))
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        body = (None if (frec is None) else nth(3, frec))
        if ((frec is None) or (body is None)):
            return xa_o2_rw_collect_items(tail(names), funs, mres_tbl, safe, deep)
        elif al_truthy(xa_ast_exceeds_depth_p(body, 200)):
            return xa_o2_rw_collect_items(tail(names), funs, mres_tbl, safe, cons(fn, deep))
        else:
            return xa_o2_rw_collect_items(tail(names), funs, mres_tbl, cons([fn, frec, xa_sb_get_val(fn, mres_tbl)], safe), deep)

# Worker running `-O2` AST rewrites over one chunk of `(fn frec mres)` items using compact `stub-funs` and computing
# updated `mres` in parallel; returns `(fn nfrec nmres)` or `(deep . fn)` for >200-deep rewritten bodies.
def xa_o2_rw_chunk_loop(items, stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl, acc):
    if (items is None):
        return reverse(acc)
    else:
        it = head(items)
        fn = nth(0, it)
        frec = nth(1, it)
        mhit = nth(2, it)
        params = nth(2, frec)
        body = nth(3, frec)
        ft0 = (None if (typtbl is None) else head(typtbl))
        fhit = xa_sb_get_val(fn, ft0)
        ptypes = (None if (fhit is None) else head(fhit))
        mset = nth(2, (mhit if (not (mhit is None)) else xa_analyze_fn_body_with(params, body)))
        allowbig = xa_o2_raw_i64_ctor_body_p(fn, body, typtbl)
        tenv0 = xa_typ_env_bind_params(params, ptypes, None)
        sfenv0 = xa_o2_sfenv_init_params(params, ptypes, allowbig, mset, None)
        ctxinfo = [
            fn,
            stubs,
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
        rw = xa_o2_rw_fixpt_pseed(body, pseed, stubs, mset, globs, ctxinfo, tenv0, sfenv0, 0, None)
        nbody = head(rw)
        fchg = tail(rw)
        nacc = (
            (
                cons(cons(sym("deep"), fn), acc)
                if al_truthy(xa_ast_exceeds_depth_p(nbody, 200))
                else (
                    lambda nfrec, nmres:
                        cons([fn, nfrec, nmres], acc)
                )([nth(0, frec), nth(1, frec), params, nbody], xa_analyze_fn_body_with(params, nbody))
            )
            if al_truthy(fchg)
            else acc
        )
        return xa_o2_rw_chunk_loop(tail(items), stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl, nacc)

# `pmap-vec` worker entry rewriting one slice of functions under `-O2`.
def xa_o2_rw_chunk_worker(task):
    return xa_o2_rw_chunk_loop(nth(0, task), nth(1, task), nth(2, task), nth(3, task), nth(4, task), nth(5, task), nth(6, task), nth(7, task), nth(8, task), nth(9, task), nth(10, task), nth(11, task), None)

# Split a name list into `k` contiguous slices for parallel `-O2` AST rewriting.
def xa_o2_split_names_loop(names, remk, q, r, acc):
    if (remk <= 0):
        return reverse(acc)
    else:
        sz = al_wrap((q + (1 if (r > 0) else 0)))
        sp = xa_take_drop(names, sz, None)
        return xa_o2_split_names_loop(tail(sp), al_wrap((remk - 1)), q, (al_wrap((r - 1)) if (r > 0) else 0), cons(head(sp), acc))

# Build a vector of parallel worker tasks from split `(fn frec mres)` chunks and compact `stub-funs`.
def xa_o2_mk_rw_tasks_loop(chunks, stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl, acc):
    if (chunks is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_o2_mk_rw_tasks_loop(tail(chunks), stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl, cons(
            [head(chunks), stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl],
            acc
        ))

# Apply one worker's `(fn nfrec nmres)` updates onto `funs` and `mres`, collecting `(deep . fn)` names for sequential fallback.
def xa_o2_apply_rw_updates_mres(upds, funs, mres, chg, deep):
    if (upds is None):
        return [funs, chg, deep, mres]
    else:
        u = head(upds)
        if al_eq(head(u), sym("deep")):
            return xa_o2_apply_rw_updates_mres(tail(upds), funs, mres, True, cons(tail(u), deep))
        else:
            fn = nth(0, u)
            nfrec = nth(1, u)
            wmr = nth(2, u)
            nmres = (None if (mres is None) else xa_sb_put(fn, wmr, mres))
            return xa_o2_apply_rw_updates_mres(tail(upds), xa_sb_put(fn, nfrec, funs), nmres, True, deep)

# Merge all parallel `-O2` worker update lists into `funs` and `mres` in deterministic chunk order.
def xa_o2_merge_rw_vec_mres(res_vec, idx, n, funs, mres, chg, deep):
    if (idx >= n):
        return [funs, chg, reverse(deep), mres]
    else:
        pr = xa_o2_apply_rw_updates_mres(al_at(res_vec, idx), funs, mres, chg, deep)
        return xa_o2_merge_rw_vec_mres(res_vec, al_wrap((idx + 1)), n, nth(0, pr), nth(3, pr), nth(1, pr), nth(2, pr))

# Run `-O2` AST rewrites across all functions (parallelizing via `pmap-vec` with compact `stub-funs` and 4/8/16 workers
# for non-sandbox modules with >=160 defs), reusing and updating `mres-tbl` and returning `(list funs chg mres1)`.
# The two paths are not interchangeable: the sequential loop lets later functions see earlier rewritten bodies (e.g.
# generated constructors/accessors), while workers see the original stubs, so moving this threshold changes `-O2` code.
def xa_o2_rw_defuns_par_mres(names, funs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, mres_tbl, sb, utbl):
    n = xa_list_len(names)
    if ((sb is None) and (n >= 160)):
        pr = xa_o2_rw_collect_items(names, funs, mres_tbl, None, None)
        safe = head(pr)
        deep0 = tail(pr)
        ns = xa_list_len(safe)
        if (ns < 80):
            return xa_o2_rw_defuns_loop_mres(names, funs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, mres_tbl, None, utbl)
        else:
            stubs = xa_o2_rw_build_stubs(names, funs, None)
            retcnts1 = (
                retcnts
                if (noalloc0 is None)
                else xa_o2_precompute_noalloc_retcnts(names, noalloc0, funs, globs, retcnts)
            )
            nw = (16 if (ns >= 640) else (8 if (ns >= 320) else 4))
            chunks = xa_o2_split_names_loop(safe, nw, al_wrap((ns // nw)), (ns % nw), None)
            tasks = xa_o2_mk_rw_tasks_loop(chunks, stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts1, utbl, None)
            res_vec = pmap_vec(xa_o2_rw_chunk_worker, tasks)
            mr = xa_o2_merge_rw_vec_mres(res_vec, 0, al_len(res_vec), funs, mres_tbl, None, None)
            funs1 = nth(0, mr)
            chg1 = nth(1, mr)
            deep = xa_append_fast(deep0, nth(2, mr))
            mres1 = nth(3, mr)
            if (deep is None):
                return [funs1, chg1, mres1]
            else:
                return xa_o2_rw_defuns_loop_mres(deep, funs1, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts1, mres1, chg1, utbl)
    else:
        return xa_o2_rw_defuns_loop_mres(names, funs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, mres_tbl, None, utbl)

# Top-level `-O2` AST optimization driver reusing precomputed `mres0` (also after a stripping pass that left the function
# table and order untouched), optionally skipping redundant generic pre-check when callers already ran
# `xa-o2-precheck-types-with`, and returning `(list mod2 rwchg mres1)`.
def xa_o2_transform_mod_mres_opts(mod0, mres0, skip_gchk):
    tt0 = xa_cmod_typtbl(mod0)
    st0 = (None if (tt0 is None) else head(tail(tt0)))
    notc = al_bool((not (xa_nth_safe(6, xa_cmod_cflags(mod0)) is None)))
    hasgen0 = al_or(
        xa_cmod_strict_types_p(mod0),
        lambda: (
            al_or(
                xa_sb_has_p(" ?has_gen", st0),
                lambda: al_or(
                    (
                        (
                            al_bool((not al_truthy(xa_typ_table_empty_p(tt0)))) or
                            al_bool((xa_cmod_sandbox_p(mod0) is None))
                        )
                        if al_truthy(xa_sb_has_p(" ?has_ho_strong", st0))
                        else None
                    ),
                    lambda: (
                        al_bool((not al_truthy(xa_typ_table_empty_p(tt0))))
                        if al_truthy(xa_sb_has_p(" ?has_ho", st0))
                        else None
                    )
                )
            )
            if (not (st0 is None))
            else None
        )
    )
    _gchk = (
        xa_infer_types_mod_opts(xa_infer_fixparams_with(mod0, mres0), True, None)
        if ((skip_gchk is None) and
            (notc is None) and
            al_truthy(hasgen0) and
            (xa_sb_has_p(" ?o2_transformed", st0) is None))
        else None
    )
    mod = xa_strip_let_ann_mod(mod0)
    names = xa_cmod_xcmfunord(mod)
    funs0 = xa_cmod_xcmfuns(mod)
    sb = xa_cmod_sandbox_p(mod)
    mr0 = (
        mres0
        if ((not (mres0 is None)) and
            (al_eq(mod, mod0) or
                (al_eq(funs0, xa_cmod_xcmfuns(mod0)) and al_eq(names, xa_cmod_xcmfunord(mod0)))))
        else xa_o2_mres_build(names, funs0, None)
    )
    fseed = xa_o2_bshad_fns(names, None)
    totaltbl0 = xa_o2_compute_totaltbl_with(mod, mr0)
    rw_total = (
        (
            lambda tt:
                xa_o2_total_guard_free(names, totaltbl0, (None if (tt is None) else head(tt)), None)
        )(xa_cmod_typtbl(mod))
        if al_truthy(notc)
        else totaltbl0
    )
    hasraw = xa_o2_mod_has_raw_struct_p(mod)
    sr0 = xa_o2_noalloc_seed_with(names, funs0, hasraw, mr0, None, None)
    noalloc0 = xa_o2_noalloc_fixpt(tail(sr0), funs0, head(sr0), hasraw)
    rwr = xa_o2_rw_defuns_par_mres(names, funs0, xa_cmod_xcmglobs(mod), fseed, xa_cmod_trace_fn(mod), (None if al_truthy(notc) else xa_cmod_typtbl(mod)), rw_total, noalloc0, xa_cmod_fncaps(mod), hasraw, xa_nth_safe(5, xa_cmod_cflags(mod)), mr0, sb, xa_cmod_utbl(mod))
    nfuns = nth(0, rwr)
    rwchg = nth(1, rwr)
    mres1 = nth(2, rwr)
    v = tail(tail(tail(mod)))
    mod1a = (xa_cmod_with_v(mod, map_put(v, 0, nfuns)) if al_truthy(rwchg) else mod)
    tt1 = xa_cmod_typtbl(mod1a)
    st1 = (None if (tt1 is None) else head(tail(tt1)))
    mod1 = (
        xa_cmod_set_typtbl(mod1a, [head(tt1), xa_sb_put(" ?o2_transformed", True, st1)])
        if ((not (st1 is None)) and al_truthy(hasgen0))
        else mod1a
    )
    lintbl = xa_o2_compute_lintbl_mres(mod1, al_bool((rwchg is None)), noalloc0, totaltbl0, fseed, hasraw, mres1)
    mod2 = xa_cmod_set_lintbl(
        xa_cmod_set_o2(
            mod1,
            [
                True,
                None,
                xa_cmod_typtbl(mod1),
                xa_cmod_cflags(mod1),
                xa_cmod_retguard(mod1),
                xa_cmod_extra(mod1)
            ]
        ),
        lintbl
    )
    return [mod2, rwchg, mres1]

# Linear string membership test used when querying FBIP linear-ownership parameter lists.
def xa_o2_str_in_list_p(s: str, xs: XaCompAnaStrList) -> bool:
    if (xs is None):
        return None
    elif al_equal(s, head(xs)):
        return True
    else:
        return xa_o2_str_in_list_p(s, tail(xs))

# Queries whether a function parameter is certified for FBIP in-place HAMT map updates in `lintbl`.
def xa_o2_param_mlin_p(fname, pname, mod):
    mtbl = xa_lintbl_map(xa_cmod_lintbl(mod))
    if (mtbl is None):
        return None
    else:
        hit = xa_sb_get_val(fname, mtbl)
        if (hit is None):
            return None
        else:
            return xa_o2_str_in_list_p(pname, hit)

# Queries whether a function parameter is certified for FBIP in-place destructive `reverse` in `lintbl`.
def xa_o2_param_rlin_p(fname, pname, mod):
    rtbl = xa_lintbl_rev(xa_cmod_lintbl(mod))
    if (rtbl is None):
        return None
    else:
        hit = xa_sb_get_val(fname, rtbl)
        if (hit is None):
            return None
        else:
            return xa_o2_str_in_list_p(pname, hit)

# Enforces static `--caps` permission for a builtin during `-O2` precheck to match `-O1` codegen rejections.
def xa_o2_pre_cap_guard(hname, cspec):
    if (cspec is None):
        return True
    else:
        rc = xa_op_required_cap(hname)
        if ((not (rc is None)) and (xa_cap_allowed_p(rc, tail(cspec)) is None)):
            raise RuntimeError(("Capability error in codegen: " + (hname + (" requires capability " + rc))))
        else:
            return True

# `xa-o2-pre-cap-guard` for a direct builtin call, using its call-site capability (`xa-op-call-required-cap`).
def xa_o2_pre_call_cap_guard(hname, args, cspec):
    if (cspec is None):
        return True
    else:
        rc = xa_op_call_required_cap(hname, args)
        if ((not (rc is None)) and (xa_cap_allowed_p(rc, tail(cspec)) is None)):
            raise RuntimeError(("Capability error in codegen: " + (hname + (" requires capability " + rc))))
        else:
            return True

# Validates `let`/`let*` binding lists are proper lists of 2-element `(sym expr)` pairs during `-O2` precheck.
def xa_o2_pre_let_bnds_ok_p(bnds):
    if (bnds is None):
        return True
    elif (pairp(bnds) is None):
        return None
    else:
        b = head(bnds)
        if (pairp(b) and
            al_truthy(xa_proper_list_p(b)) and
            symbolp(head(b)) and
            pairp(tail(b)) and
            (tail(tail(b)) is None)):
            return xa_o2_pre_let_bnds_ok_p(tail(bnds))
        else:
            return None

# Queues `let*` RHSs and body with sequentially extended lexical scope for `-O2` precheck.
def xa_o2_pre_push_letstar(bnds, body, lex, stk):
    if (bnds is None):
        return xa_push_exprs_with(lex, stk, body)
    else:
        b = head(bnds)
        s1 = cons(cons(nth(1, b), lex), stk)
        return xa_o2_pre_push_letstar(tail(bnds), body, xa_avl_put(str(head(b)), True, lex), s1)

# Validates `cond` clauses and queues expressions up to the first unconditional catch-all (`t`/`else`/`otherwise`).
def xa_o2_pre_push_cond(cls, lex, funs, globs, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (xa_proper_list_p(cl) is None)):
            raise RuntimeError("Malformed cond clause")
        else:
            tst = head(cl)
            iscatch = (
                True
                if (al_equal(tst, True) and (xa_sb_has_p("t", lex) is None))
                else (
                    xa_o2_tf_cond_kw_p(tst, lex, funs, globs)
                    if (al_equal(tst, sym("else")) or al_equal(tst, sym("otherwise")))
                    else None
                )
            )
            if al_truthy(iscatch):
                return xa_push_exprs_with(lex, stk, tail(cl))
            else:
                return xa_o2_pre_push_cond(tail(cls), lex, funs, globs, xa_push_exprs_with(lex, stk, cl))

# Validates `case` clauses and queues bodies up to the first default arm (`else`/`t`) during `-O2` precheck.
def xa_o2_pre_push_case(cls, lex, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (xa_proper_list_p(cl) is None)):
            raise RuntimeError("Malformed case clause")
        else:
            s1 = xa_push_exprs_with(lex, stk, tail(cl))
            if al_truthy(xa_case_is_def_head_p(head(cl))):
                return s1
            else:
                return xa_o2_pre_push_case(tail(cls), lex, s1)

# Whitelist of compiler-synthesized internal range/paren/subtag helpers accepted by `-O2` precheck at fixed arities.
def xa_o2_pre_special_call_p(hn, argc):
    return (
        (al_equal(hn, "xa-std-lparen") and al_equal(argc, 0)) or
        (
            (al_equal(hn, "xa-std-rparen") and al_equal(argc, 0)) or
            (
                (al_equal(hn, "__xa_plain_vec_p") and al_equal(argc, 1)) or
                (
                    (al_equal(hn, "__xa_raw_f64_struct_p") and al_equal(argc, 3)) or
                    (
                        (al_equal(hn, "__xa_raw_i64_struct_p") and al_equal(argc, 3)) or
                        (
                            (al_equal(hn, "__xa_str_range_to_sym") and al_equal(argc, 3)) or
                            (
                                (al_equal(hn, "__xa_str_range_to_str") and al_equal(argc, 3)) or
                                (
                                    (al_equal(hn, "__xa_slice_chk") and al_equal(argc, 3)) or
                                    (
                                        (al_equal(hn, "__xa_map_get_str_range") and al_equal(argc, 4)) or
                                        (al_equal(hn, "__xa_str_range_eq") and al_equal(argc, 4))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Validates call arity (<=1030 args), capability permission, and binding existence for `-O2` == `-O1` error parity.
def xa_o2_pre_check_call(hn, args, argc, lex, rem, funs, globs, cspec, intop):
    if (al_equal(hn, "__xa_par_vec") or
        al_equal(hn, "__xa_par_ref") or
        al_equal(hn, "__xa_par_run") or
        al_equal(hn, "__xa_future") or
        al_equal(hn, "__xa_ffi_cb")):
        _ac = (True if al_equal(hn, "__xa_par_vec") else (xa_arity_check(hn, cons(2, 2), argc) if al_equal(hn, "__xa_par_ref") else ((xa_o2_pre_cap_guard(hn, cspec), xa_arity_check(hn, cons(3, 3), argc))[-1] if al_equal(hn, "__xa_ffi_cb") else xa_arity_check(hn, cons(1, 1), argc))))
        return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
    elif (not (xa_sb_has_p(hn, lex) is None)):
        return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
    elif al_truthy(xa_o2_pre_special_call_p(hn, argc)):
        return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
    else:
        fhit = xa_sb_get(hn, funs)
        if (al_bool((fhit is None)) is None):
            frec = tail(fhit)
            ar = nth(1, frec)
            _ac = (True if (ar < 0) else xa_arity_check(hn, cons(ar, ar), argc))
            if (argc > 1030):
                raise RuntimeError("Too many call arguments (max 1030)")
            else:
                return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
        else:
            bn = xa_bi_name(hn)
            binfo = xa_builtin_info(bn)
            if (al_bool((binfo is None)) is None):
                _cg = xa_o2_pre_call_cap_guard(bn, args, cspec)
                _ac = xa_arity_check(bn, xa_builtin_arity_range(bn, head(binfo)), argc)
                return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
            elif (al_equal(hn, "t") or al_equal(hn, "nil")):
                return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
            else:
                raise RuntimeError(("Unbound variable: " + hn))

# Single-pass explicit-stack validator matching every `-O1` compile-time rejection before `-O2` DCE/folding
# can erase dead errors.
def xa_o2_pre_loop(stk, funs, globs, cspec, intop):
    if (stk is None):
        return True
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        lex = tail(top)
        if ((expr is None) or numberp(expr) or stringp(expr) or al_eq(expr, True)):
            return xa_o2_pre_loop(rem, funs, globs, cspec, intop)
        elif symbolp(expr):
            nm = str(expr)
            if (al_truthy(xa_sb_has_p(nm, lex)) or
                al_equal(nm, "t") or
                al_equal(nm, "nil") or
                al_truthy(xa_sb_has_p(nm, funs))):
                return xa_o2_pre_loop(rem, funs, globs, cspec, intop)
            else:
                bn = xa_bi_name(nm)
                if (not (xa_builtin_info(bn) is None)):
                    _cg = xa_o2_pre_cap_guard(bn, cspec)
                    return xa_o2_pre_loop(rem, funs, globs, cspec, intop)
                else:
                    raise RuntimeError(("Unbound variable: " + nm))
        elif (pairp(expr) is None):
            return xa_o2_pre_loop(rem, funs, globs, cspec, intop)
        else:
            hd = head(expr)
            args = tail(expr)
            argc = xa_chk_plen(args, 0)
            if (argc < 0):
                raise RuntimeError("Malformed form: improper list")
            elif (symbolp(hd) is None):
                return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, expr), funs, globs, cspec, intop)
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    if (not al_num_eq(argc, 1)):
                        raise RuntimeError("Malformed quote form")
                    else:
                        return xa_o2_pre_loop(rem, funs, globs, cspec, intop)
                elif al_equal(__xar_case_k, sym("if")):
                    if ((argc < 2) or (argc > 3)):
                        raise RuntimeError("Malformed if form")
                    else:
                        return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                elif al_equal(__xar_case_k, sym("let")):
                    if ((argc < 1) or (xa_o2_pre_let_bnds_ok_p(head(args)) is None)):
                        raise RuntimeError("Malformed let form")
                    else:
                        bnds = head(args)
                        s1 = xa_push_let_rhss(bnds, lex, rem)
                        nlex = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), lex)
                        return xa_o2_pre_loop(xa_push_exprs_with(nlex, s1, tail(args)), funs, globs, cspec, intop)
                elif al_equal(__xar_case_k, sym("let*")):
                    if ((argc < 1) or (xa_o2_pre_let_bnds_ok_p(head(args)) is None)):
                        raise RuntimeError("Malformed let* form")
                    else:
                        return xa_o2_pre_loop(xa_o2_pre_push_letstar(head(args), tail(args), lex, rem), funs, globs, cspec, intop)
                elif al_equal(__xar_case_k, sym("mv-let")):
                    if ((argc < 2) or (xa_proper_list_p(head(args)) is None)):
                        raise RuntimeError("Malformed mv-let form")
                    else:
                        _idok = xa_pure_id_chk(head(args))
                        pns = xa_pure_param_names(head(args), None)
                        nlex = xa_sym_set_add_list(pns, lex)
                        return xa_o2_pre_loop(cons(cons(nth(1, args), lex), xa_push_exprs_with(nlex, rem, tail(tail(args)))), funs, globs, cspec, intop)
                elif al_equal(__xar_case_k, sym("lambda")):
                    if ((argc < 1) or (xa_proper_list_p(head(args)) is None)):
                        raise RuntimeError("Malformed lambda form")
                    elif (xa_list_len(head(args)) > 1030):
                        raise RuntimeError("Too many function parameters (max 1030)")
                    else:
                        _idok = xa_pure_id_chk(head(args))
                        lh = xa_parse_lambda_hdr(args)
                        pns = nth(1, lh)
                        lbody = nth(4, lh)
                        _lmc = (
                            xa_analyze_fn_body_with(xa_append_fast(pns, xa_avl_keys_stk([lex], None)), lbody)
                            if al_truthy(intop)
                            else None
                        )
                        if (al_truthy(intop) and (al_bool((head(_lmc) is None)) is None)):
                            raise RuntimeError("Pure error: TAG_CELL mutable closure box is not supported")
                        else:
                            nlex = xa_sym_set_add_list(pns, lex)
                            return xa_o2_pre_loop(xa_push_exprs_with(nlex, rem, lbody), funs, globs, cspec, intop)
                elif al_equal(__xar_case_k, sym("case")):
                    if (argc < 1):
                        raise RuntimeError("Malformed case form")
                    else:
                        return xa_o2_pre_loop(xa_o2_pre_push_case(tail(args), lex, cons(cons(head(args), lex), rem)), funs, globs, cspec, intop)
                elif al_equal(__xar_case_k, sym("cond")):
                    return xa_o2_pre_loop(xa_o2_pre_push_cond(args, lex, funs, globs, rem), funs, globs, cspec, intop)
                elif al_equal(__xar_case_k, sym("setq")):
                    raise RuntimeError("Pure error: Alien is strictly pure; setq is not supported")
                elif al_equal(__xar_case_k, sym("while")):
                    raise RuntimeError("Pure error: Alien is strictly pure; while is not supported")
                elif al_equal(__xar_case_k, sym("defvar")):
                    raise RuntimeError("Pure error: Alien is strictly pure; defvar is not supported")
                elif al_equal(__xar_case_k, sym("return-val")):
                    return xa_o2_pre_loop((cons(cons(head(args), lex), rem) if pairp(args) else rem), funs, globs, cspec, intop)
                elif al_equal(__xar_case_k, sym("progn")) or al_equal(__xar_case_k, sym("and")) or al_equal(__xar_case_k, sym("or")) or al_equal(__xar_case_k, sym("values")) or al_equal(__xar_case_k, sym("with-arena")) or al_equal(__xar_case_k, sym("catch-return")):
                    return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                else:
                    hn = str(hd)
                    if ((al_len(hn) > 0) and al_num_eq(al_at(hn, 0), 95)):
                        if al_equal(hn, "__xa_vec_lit"):
                            return xa_o2_pre_loop(rem, funs, globs, cspec, intop)
                        elif al_equal(hn, "__xa_contract_fail"):
                            return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                        elif al_equal(hn, "__xa_contract_nonnegative"):
                            _ac = xa_arity_check(">=", cons(2, 2), argc)
                            return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                        elif (al_equal(hn, "__xa_raw_f64_struct") or al_equal(hn, "__xa_raw_i64_struct")):
                            if (argc < 1):
                                raise RuntimeError(("Malformed " + hn))
                            else:
                                return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, tail(args)), funs, globs, cspec, intop)
                        elif (al_equal(hn, "__xa_raw_f64_ref") or al_equal(hn, "__xa_raw_i64_ref")):
                            if (not al_num_eq(argc, 2)):
                                raise RuntimeError(("Malformed " + hn))
                            else:
                                return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                        elif al_equal(hn, "__xa_plain_vec_p"):
                            if (not al_num_eq(argc, 1)):
                                raise RuntimeError("Malformed __xa_plain_vec_p")
                            else:
                                return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                        elif (al_equal(hn, "__xa_raw_f64_struct_p") or al_equal(hn, "__xa_raw_i64_struct_p")):
                            if (not al_num_eq(argc, 3)):
                                raise RuntimeError(("Malformed " + hn))
                            else:
                                return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                        elif al_equal(hn, "__xa_lam_ret"):
                            if ((not al_num_eq(argc, 1)) or (stringp(head(args)) is None)):
                                raise RuntimeError("Malformed __xa_lam_ret")
                            else:
                                return xa_o2_pre_loop(rem, funs, globs, cspec, intop)
                        elif al_equal(hn, "__xa_setq"):
                            if ((not al_num_eq(argc, 2)) or (symbolp(head(args)) is None)):
                                raise RuntimeError("Malformed __xa_setq form")
                            else:
                                vnm = str(head(args))
                                if (xa_sb_has_p(vnm, lex) is None):
                                    raise RuntimeError(("Pure error: __xa_setq requires unboxed local slot: " + vnm))
                                else:
                                    return xa_o2_pre_loop(cons(cons(nth(1, args), lex), rem), funs, globs, cspec, intop)
                        elif al_equal(hn, "__xa_uniq"):
                            if ((argc < 2) or (argc > 3)):
                                raise RuntimeError("Malformed __xa_uniq form")
                            else:
                                return xa_o2_pre_loop(cons(cons(nth(1, args), lex), rem), funs, globs, cspec, intop)
                        elif al_equal(hn, "__xa_while"):
                            if (argc < 1):
                                raise RuntimeError("Malformed __xa_while form")
                            else:
                                return xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                        else:
                            return xa_o2_pre_check_call(hn, args, argc, lex, rem, funs, globs, cspec, intop)
                    else:
                        return xa_o2_pre_check_call(hn, args, argc, lex, rem, funs, globs, cspec, intop)

# Validates parameter counts (<=1030), form shapes, `TAG_CELL` bans, and bodies for all module functions in
# `-O2` precheck, reusing precomputed `mres-tbl` entries when available.
def xa_o2_pre_check_defuns_with(names, funs, globs, cspec, mres_tbl):
    if (names is None):
        return True
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        if (frec is None):
            return xa_o2_pre_check_defuns_with(tail(names), funs, globs, cspec, mres_tbl)
        else:
            params = nth(2, frec)
            body = nth(3, frec)
            if (body is None):
                return xa_o2_pre_check_defuns_with(tail(names), funs, globs, cspec, mres_tbl)
            elif (xa_list_len(params) > 1030):
                raise RuntimeError("Too many function parameters (max 1030)")
            elif ((xa_proper_list_p(params) is None) or
                (xa_o2_sc_all_syms_p(params) is None) or
                (xa_proper_list_p(body) is None)):
                raise RuntimeError(("Malformed defun form: " + fn))
            else:
                mhit = xa_sb_get_val(fn, mres_tbl)
                mc = (mhit if (not (mhit is None)) else xa_analyze_fn_body_with(params, body))
                if (al_bool((head(mc) is None)) is None):
                    raise RuntimeError("Pure error: TAG_CELL mutable closure box is not supported")
                else:
                    lex0 = xa_sym_set_add_list(params, None)
                    _ok = xa_o2_pre_loop(xa_push_exprs_with(lex0, None, body), funs, globs, cspec, None)
                    return xa_o2_pre_check_defuns_with(tail(names), funs, globs, cspec, mres_tbl)

# Seed -O2 pre-check function table with (extern-c ...) declarations so FFI calls validate arity cleanly.
def xa_o2_pre_seed_ffi_externs(exts, funs):
    if (exts is None):
        return funs
    else:
        d = head(exts)
        anm = xa_ffi_ext_alien_name(d)
        ar = xa_ffi_list_len(xa_ffi_ext_params(d))
        return xa_o2_pre_seed_ffi_externs(tail(exts), xa_sb_put(anm, [None, ar], funs))

# Entry point running `-O1`-equivalent compile-time validation reusing precomputed `mres-tbl`.
def xa_o2_precheck_mod_with(mod, mres_tbl):
    gord = xa_cmod_xcmglobord(mod)
    if (not (gord is None)):
        raise RuntimeError(("Pure error: mutable globals are not supported: " + tail(head(gord))))
    else:
        ffi = xa_cmod_ffi(mod)
        exts = (head(ffi) if pairp(ffi) else None)
        funs = xa_o2_pre_seed_ffi_externs(exts, xa_cmod_xcmfuns(mod))
        globs = xa_cmod_xcmglobs(mod)
        cspec = xa_cmod_caps(mod)
        _ok1 = xa_o2_pre_check_defuns_with(xa_cmod_xcmfunord(mod), funs, globs, cspec, mres_tbl)
        _ok2 = xa_o2_pre_loop(xa_push_exprs_with(None, None, xa_cmod_xcmtops(mod)), funs, globs, cspec, True)
        return mod

# Verifies a function has unique non-reserved parameter names and 1–4 `f64`-typed parameters for `$f64` ABI
# eligibility.
def xa_o2_f64abi_count_f64(params, ptypes, seen, nf64):
    if (params is None):
        return (al_bool((nf64 >= 1)) and al_bool((nf64 <= 4)))
    else:
        p = str(head(params))
        if (al_equal(p, "nil") or al_equal(p, "t") or (not (xa_sb_has_p(p, seen) is None))):
            return None
        else:
            pt = (0 if (ptypes is None) else head(ptypes))
            rpt = (None if (ptypes is None) else tail(ptypes))
            if al_equal(pt, "f64"):
                if (nf64 >= 4):
                    return None
                else:
                    return xa_o2_f64abi_count_f64(tail(params), rpt, xa_avl_put(p, True, seen), (nf64 + 1))
            else:
                return xa_o2_f64abi_count_f64(tail(params), rpt, xa_avl_put(p, True, seen), nf64)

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
                        al_equal(xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn), "f64-vec"))):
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
                    if (al_equal(argc, 1) and al_equal(hn, "f64sqrt")):
                        return xa_o2_f64abi_body_loop(cons([head(args), sym("f64"), None, kenv, tenv], rem), fn, arity, ftypes, stypes, funs, curset, hasraw)
                    elif (al_equal(argc, 1) and al_equal(hn, "f64")):
                        if al_truthy(xa_o2_f64abi_is_f64_expr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn, curset)):
                            return xa_o2_f64abi_body_loop(cons([head(args), sym("f64"), None, kenv, tenv], rem), fn, arity, ftypes, stypes, funs, curset, hasraw)
                        elif al_truthy(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn)):
                            return xa_o2_f64abi_body_loop(cons([head(args), sym("gpr"), None, kenv, tenv], rem), fn, arity, ftypes, stypes, funs, curset, hasraw)
                        else:
                            return None
                    elif (al_equal(argc, 2) and
                        (al_equal(hn, "f64+") or al_equal(hn, "f64-") or al_equal(hn, "f64*") or al_equal(hn, "f64/"))):
                        return xa_o2_f64abi_body_loop(cons(
                            [head(args), sym("f64"), None, kenv, tenv],
                            cons([nth(1, args), sym("f64"), None, kenv, tenv], rem)
                        ), fn, arity, ftypes, stypes, funs, curset, hasraw)
                    elif ((argc >= 2) and
                        (al_equal(hn, "+") or al_equal(hn, "-") or al_equal(hn, "*") or al_equal(hn, "/"))):
                        if (al_equal(argc, 2) or al_equal(hn, "+") or al_equal(hn, "*")):
                            return xa_o2_f64abi_body_loop(xa_o2_f64abi_push_all(args, sym("f64"), None, kenv, tenv, rem), fn, arity, ftypes, stypes, funs, curset, hasraw)
                        else:
                            return None
                    elif (al_equal(argc, 2) and al_equal(hn, "__xa_raw_f64_ref")):
                        ci = nth(1, args)
                        if (numberp(ci) and (ci >= 1) and (ci <= 6)):
                            at = xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn)
                            if (stringp(at) and (xa_o2_f64abi_st_raw_f64_nf(at, stypes) >= ci)):
                                return xa_o2_f64abi_body_loop(cons([head(args), sym("gpr"), None, kenv, tenv], rem), fn, arity, ftypes, stypes, funs, curset, hasraw)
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
                        return xa_o2_f64abi_body_loop(cons(
                            [head(args), sym("gpr"), None, kenv, tenv],
                            cons([nth(1, args), sym("gpr"), None, kenv, tenv], rem)
                        ), fn, arity, ftypes, stypes, funs, curset, hasraw)
                    else:
                        return None
                elif (al_equal(argc, 2) and (al_equal(hn, "f64<") or al_equal(hn, "f64>") or al_equal(hn, "f64="))):
                    return xa_o2_f64abi_body_loop(cons(
                        [head(args), sym("f64"), None, kenv, tenv],
                        cons([nth(1, args), sym("f64"), None, kenv, tenv], rem)
                    ), fn, arity, ftypes, stypes, funs, curset, hasraw)
                elif (al_equal(argc, 2) and (al_equal(hn, "<") or al_equal(hn, ">") or al_equal(hn, "="))):
                    if (al_truthy(xa_o2_f64abi_is_f64_expr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn, curset)) and
                        al_truthy(xa_o2_f64abi_is_f64_expr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn, curset))):
                        return xa_o2_f64abi_body_loop(cons(
                            [head(args), sym("f64"), None, kenv, tenv],
                            cons([nth(1, args), sym("f64"), None, kenv, tenv], rem)
                        ), fn, arity, ftypes, stypes, funs, curset, hasraw)
                    elif (al_truthy(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn)) and
                        al_truthy(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn))):
                        return xa_o2_f64abi_body_loop(cons(
                            [head(args), sym("gpr"), None, kenv, tenv],
                            cons([nth(1, args), sym("gpr"), None, kenv, tenv], rem)
                        ), fn, arity, ftypes, stypes, funs, curset, hasraw)
                    else:
                        return None
                elif (al_equal(argc, 2) and (al_equal(hn, "<=") or al_equal(hn, ">="))):
                    if (al_truthy(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn)) and
                        al_truthy(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn))):
                        return xa_o2_f64abi_body_loop(cons(
                            [head(args), sym("gpr"), None, kenv, tenv],
                            cons([nth(1, args), sym("gpr"), None, kenv, tenv], rem)
                        ), fn, arity, ftypes, stypes, funs, curset, hasraw)
                    else:
                        return None
                elif al_truthy(xa_o2_f64abi_gpr_bi_p(hn, args, argc, kenv, tenv, ftypes, stypes, funs, fn, hasraw)):
                    return xa_o2_f64abi_body_loop(xa_o2_f64abi_push_all(args, sym("gpr"), None, kenv, tenv, rem), fn, arity, ftypes, stypes, funs, curset, hasraw)
                else:
                    return None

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

