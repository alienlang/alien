# [Alien pure view (python) | 126 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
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

# Tests whether a quasiquote-lowered expression is a compile-time constant eligible for `quote` folding.
def xa_qq_const_p(e):
    return (
        al_bool((e is None)) or
        (
            al_eq(e, True) or
            (
                numberp(e) or
                (
                    stringp(e) or
                    (
                        pairp(e) and
                        (al_eq(head(e), sym("quote")) and (pairp(tail(e)) and al_bool((tail(tail(e)) is None))))
                    )
                )
            )
        )
    )

# Extracts the runtime datum from a `quote` form or self-evaluating literal during quasiquote folding.
def xa_qq_const_val(e):
    if (pairp(e) and al_eq(head(e), sym("quote"))):
        return nth(1, e)
    else:
        return e

# Smart quasiquote list constructor folding constant pairs into `quote` and coalescing into `list` (<=64
# args) or `append`.
def xa_qq_mk_cons(a, b):
    if (al_truthy(xa_qq_const_p(a)) and al_truthy(xa_qq_const_p(b))):
        return [sym("quote"), cons(xa_qq_const_val(a), xa_qq_const_val(b))]
    elif (b is None):
        return [sym("list"), a]
    elif (pairp(b) and al_eq(head(b), sym("list")) and (xa_list_len(tail(b)) < 64)):
        return cons(sym("list"), cons(a, tail(b)))
    elif (pairp(b) and al_eq(head(b), sym("list"))):
        return [sym("append"), [sym("list"), a], b]
    elif (pairp(b) and
        al_eq(head(b), sym("append")) and
        pairp(tail(b)) and
        pairp(tail(tail(b))) and
        (tail(tail(tail(b))) is None) and
        pairp(nth(1, b)) and
        al_eq(head(nth(1, b)), sym("list"))):
        if (xa_list_len(tail(nth(1, b))) < 64):
            return [sym("append"), cons(sym("list"), cons(a, tail(nth(1, b)))), nth(2, b)]
        else:
            return [sym("append"), [sym("list"), a], b]
    elif (pairp(b) and al_eq(head(b), sym("append"))):
        return [sym("append"), [sym("list"), a], b]
    elif (pairp(b) and
        al_eq(head(b), sym("quote")) and
        pairp(tail(b)) and
        (tail(tail(b)) is None) and
        al_truthy(xa_proper_list_p(nth(1, b)))):
        return [sym("append"), [sym("list"), a], b]
    else:
        return [sym("cons"), a, b]

# Checks that `quasiquote`, `unquote`, or `unquote-splicing` carries exactly one operand.
def xa_qq_one_arg_p(tl):
    return (pairp(tl) and al_bool((tail(tl) is None)))

# Converts a raw vector into a list of its elements for quasiquote lowering.
def xa_qq_vec_to_list(v, i, acc):
    if (i < 0):
        return acc
    else:
        return xa_qq_vec_to_list(v, (i - 1), cons(al_vec_ref(v, i), acc))

# Explicit-stack quasiquote element walker for `__xa_vec_lit` templates; handles depth-0 `,@` splicing
# element-by-element without misinterpreting tail sublists as dotted unquote/quasiquote forms.
def xa_qq_vec_eval(elems, depth, kstk):
    if (elems is None):
        return xa_qq_cont(None, kstk)
    else:
        el = head(elems)
        rest = tail(elems)
        if (al_equal(depth, 0) and
            pairp(el) and
            symbolp(head(el)) and
            al_equal(string_downcase(str(head(el))), "unquote-splicing")):
            if (xa_qq_one_arg_p(tail(el)) is None):
                raise RuntimeError("Malformed unquote-splicing: expects 1 argument")
            else:
                return xa_qq_vec_eval(rest, 0, cons([2, nth(1, el)], kstk))
        else:
            return xa_qq_eval(el, depth, cons([5, rest, depth], kstk))

# Explicit-stack quasiquote compiler tracking nesting depth and lowering `,`, `,@`, and `__xa_vec_lit` templates.
def xa_qq_eval(form, depth, kstk):
    if vecp(form):
        return xa_qq_vec_eval(xa_qq_vec_to_list(form, (al_len(form) - 1), None), depth, cons([4, None], kstk))
    elif (pairp(form) is None):
        lit = (
            form
            if ((form is None) or al_eq(form, True) or numberp(form) or stringp(form))
            else [sym("quote"), form]
        )
        return xa_qq_cont(lit, kstk)
    else:
        hd = head(form)
        tl = tail(form)
        if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
            if (xa_proper_list_p(tl) is None):
                raise RuntimeError("Malformed vector literal")
            else:
                return xa_qq_vec_eval(tl, depth, cons([4, None], kstk))
        elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "unquote")):
            if (xa_qq_one_arg_p(tl) is None):
                raise RuntimeError("Malformed unquote: expects 1 argument")
            elif al_equal(depth, 0):
                return xa_qq_cont(head(tl), kstk)
            else:
                return xa_qq_eval(head(tl), (depth - 1), cons([3, sym("unquote")], kstk))
        elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "unquote-splicing")):
            if (xa_qq_one_arg_p(tl) is None):
                raise RuntimeError("Malformed unquote-splicing: expects 1 argument")
            elif al_equal(depth, 0):
                raise RuntimeError("unquote-splicing (,@) only valid inside list quasiquote")
            else:
                return xa_qq_eval(head(tl), (depth - 1), cons([3, sym("unquote-splicing")], kstk))
        elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "quasiquote")):
            if (xa_qq_one_arg_p(tl) is None):
                raise RuntimeError("Malformed quasiquote: expects 1 argument")
            else:
                return xa_qq_eval(head(tl), (depth + 1), cons([3, sym("quasiquote")], kstk))
        elif (al_equal(depth, 0) and
            pairp(hd) and
            symbolp(head(hd)) and
            al_equal(string_downcase(str(head(hd))), "unquote-splicing")):
            if (xa_qq_one_arg_p(tail(hd)) is None):
                raise RuntimeError("Malformed unquote-splicing: expects 1 argument")
            else:
                return xa_qq_eval(tl, 0, cons([2, nth(1, hd)], kstk))
        else:
            return xa_qq_eval(hd, depth, cons([0, tl, depth], kstk))

# Continuation handler for `xa-qq-eval` assembling folded cons/list/append trees, splice checks, and vector builds.
def xa_qq_cont(val, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            return xa_qq_eval(nth(1, fr), nth(2, fr), cons([1, val], rem))
        elif al_equal(kind, 1):
            return xa_qq_cont(xa_qq_mk_cons(nth(1, fr), val), rem)
        elif al_equal(kind, 2):
            spl = xa_qq_splice_chk(nth(1, fr))
            return xa_qq_cont((spl if (val is None) else [sym("append"), spl, val]), rem)
        elif al_equal(kind, 4):
            vres = (
                cons(sym("__xa_vec_lit"), xa_qq_const_val(val))
                if al_truthy(xa_qq_const_p(val))
                else [sym("apply"), sym("vec"), val]
            )
            return xa_qq_cont(vres, rem)
        elif al_equal(kind, 5):
            return xa_qq_vec_eval(nth(1, fr), nth(2, fr), cons([1, val], rem))
        else:
            return xa_qq_cont(xa_qq_mk_cons([sym("quote"), nth(1, fr)], xa_qq_mk_cons(val, None)), rem)

# run-time check of a ,@ operand: one non-allocating pass over the list (xa-std-proper-list-p), same error text as alien-eval
def xa_qq_splice_chk(x):
    return [
        sym("let"),
        [[sym("__xa_qs"), x]],
        [
            sym("if"),
            [sym("xa-std-proper-list-p"), sym("__xa_qs")],
            sym("__xa_qs"),
            [
                sym("error"),
                [sym("cat"), "unquote-splicing: expected proper list, got ", [sym("format-sexp"), sym("__xa_qs")]]
            ]
        ]
    ]

# Entry point validating 1-arg `quasiquote` and lowering its template via `xa-qq-eval`.
def xa_qq_expand_args(args):
    if (xa_qq_one_arg_p(args) is None):
        raise RuntimeError("Malformed quasiquote: expects 1 argument")
    else:
        return xa_qq_eval(head(args), 0, None)

# Expands a `quasiquote` form, checks sandbox size limits, and recursively macro-expands the lowered AST.
def xa_mac_rw_qq(args, kstk, stbl, gid):
    form = xa_qq_expand_args(args)
    _sbx = xa_mac_sbx_chk(form, stbl)
    return xa_mac_rw_eval(form, kstk, stbl, gid)

# Main explicit-stack macro-expansion evaluator dispatching special forms, `match`, `recv-match`,
# `par-let`, `->>`, and `map`.
def xa_mac_rw_eval(expr, kstk, stbl, gid):
    if (pairp(expr) is None):
        return xa_mac_rw_cont(expr, kstk, stbl, gid)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_mac_rw_list(expr, kstk, stbl, gid)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_mac_rw_cont(expr, kstk, stbl, gid)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                return xa_mac_rw_let(hd, args, kstk, stbl, gid)
            elif al_equal(hn, "par-let"):
                return xa_mac_rw_par_let(args, kstk, stbl, gid)
            elif al_equal(hn, "future"):
                return xa_mac_rw_future(args, kstk, stbl, gid)
            elif al_equal(hn, "->>"):
                return xa_mac_rw_thread(args, kstk, stbl, gid)
            elif al_equal(hn, "quasiquote"):
                return xa_mac_rw_qq(args, kstk, stbl, gid)
            elif al_equal(hn, "unquote"):
                raise RuntimeError("Syntax error: unquote outside quasiquote")
            elif al_equal(hn, "unquote-splicing"):
                raise RuntimeError("Syntax error: unquote-splicing outside quasiquote")
            elif al_equal(hn, "cond"):
                return xa_mac_rw_cond(hd, args, kstk, stbl, gid)
            elif al_equal(hn, "lambda"):
                lh = xa_parse_lambda_hdr(args)
                pfx = ([hd, nth(0, lh), sym("->"), nth(3, lh)] if al_truthy(nth(2, lh)) else [hd, nth(0, lh)])
                return xa_mac_rw_list(nth(4, lh), cons([1, pfx], kstk), stbl, gid)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                nhd = (sym("mv-let") if al_equal(hn, "bind") else hd)
                return xa_mac_rw_list(tail(args), cons([1, [nhd, head(args)]], kstk), stbl, gid)
            elif al_equal(hn, "__xa_setq"):
                return xa_mac_rw_list(tail(args), cons([1, [hd, head(args)]], kstk), stbl, gid)
            elif al_equal(hn, "case"):
                return xa_mac_rw_eval(head(args), cons([5, hd, tail(args)], kstk), stbl, gid)
            elif al_equal(hn, "match"):
                return xa_mac_rw_eval(head(args), cons([6, tail(args)], kstk), stbl, gid)
            elif al_truthy(xa_str_in(hn, "if-some", "when-some", "if-match", "when-match")):
                bf = xa_mpat_binding_form(hn, args, gid)
                return xa_mac_rw_eval(head(bf), kstk, stbl, tail(bf))
            elif al_equal(hn, "recv-match"):
                parsed = xa_mac_parse_recv_raw(args, None, None, None)
                return xa_mac_rw_clauses(xa_mac_recv_to_clauses(parsed), cons([9], kstk), stbl, gid)
            elif (al_equal(hn, "map") and al_truthy(xa_mac_even_len_p(args))):
                if (args is None):
                    return xa_mac_rw_cont([sym("make-map")], kstk, stbl, gid)
                else:
                    return xa_mac_rw_list(args, cons([8], kstk), stbl, gid)
            else:
                return xa_mac_rw_list(args, cons([1, [hd]], kstk), stbl, gid)

# Continuation machine for `xa-mac-rw-eval` rebuilding rewritten forms, `__xa_uniq` tags, match trees, and
# parallel thunks.
def xa_mac_rw_cont(val, kstk, stbl, gid):
    if (kstk is None):
        return cons(val, gid)
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            else:
                return xa_mac_rw_eval(head(todo), cons([0, ndone, tail(todo)], rem), stbl, gid)
        elif al_equal(kind, 1):
            return xa_mac_rw_cont(xa_append_fast(nth(1, fr), val), rem, stbl, gid)
        elif al_equal(kind, 2):
            hd = nth(1, fr)
            tinfo = nth(6, fr)
            bval = (val if (tinfo is None) else [sym("__xa_uniq"), head(tinfo), val, [sym("quote"), tail(tinfo)]])
            ndone = cons([nth(5, fr), bval], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            if (btodo is None):
                return xa_mac_rw_list(body, cons([1, [hd, reverse(ndone)]], rem), stbl, gid)
            else:
                bn = head(btodo)
                return xa_mac_rw_eval(nth(1, bn), cons([2, hd, ndone, tail(btodo), body, xa_mac_bnd_var(bn), xa_mac_rw_bnd_type_in(bn, stbl)], rem), stbl, gid)
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            else:
                return xa_mac_rw_list(head(todo), cons([3, ndone, tail(todo)], rem), stbl, gid)
        elif al_equal(kind, 4):
            ncl = cons(nth(3, fr), val)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            else:
                nxt = head(todo)
                return xa_mac_rw_list(tail(nxt), cons([4, ndone, tail(todo), head(nxt)], rem), stbl, gid)
        elif al_equal(kind, 5):
            return xa_mac_rw_clauses(nth(2, fr), cons([1, [nth(1, fr), val]], rem), stbl, gid)
        elif al_equal(kind, 6):
            return xa_mac_rw_clauses(nth(1, fr), cons([7, val], rem), stbl, gid)
        elif al_equal(kind, 7):
            mr = xa_mac_expand_match(nth(1, fr), val, stbl, gid)
            return xa_mac_rw_cont(head(mr), rem, stbl, tail(mr))
        elif al_equal(kind, 8):
            return xa_mac_rw_cont(xa_mac_build_map_put(val, [sym("make-map")]), rem, stbl, gid)
        elif al_equal(kind, 9):
            mr = xa_mac_expand_recv_match(val, stbl, gid)
            return xa_mac_rw_cont(head(mr), rem, stbl, tail(mr))
        elif al_equal(kind, 10):
            form = [sym("__xa_future"), [sym("lambda"), None, val]]
            _chk = xa_mac_sbx_chk(form, stbl)
            return xa_mac_rw_cont(form, rem, stbl, gid)
        elif al_equal(kind, 11):
            ndone = cons(val, nth(1, fr))
            btodo = nth(2, fr)
            lhss = nth(3, fr)
            body = nth(4, fr)
            if (btodo is None):
                return xa_mac_rw_list(body, cons([12, reverse(lhss), reverse(ndone)], rem), stbl, gid)
            else:
                bn = head(btodo)
                return xa_mac_rw_eval(nth(1, bn), cons([11, ndone, tail(btodo), cons(head(bn), lhss), body], rem), stbl, gid)
        else:
            lhss = nth(1, fr)
            vals = nth(2, fr)
            if (lhss is None):
                form = cons(sym("let"), cons(None, val))
                _chk = xa_mac_sbx_chk(form, stbl)
                return xa_mac_rw_cont(form, rem, stbl, gid)
            else:
                gs = xa_mac_gensym_pfx("__pl_", gid)
                gsym = head(gs)
                gid1 = tail(gs)
                thunks = xa_mac_par_build_thunks(lhss, vals, stbl, None)
                extbnds = xa_mac_par_build_extracts(lhss, gsym, 0, stbl, None)
                inner = cons(sym("let"), cons(extbnds, val))
                form = [sym("let"), [[gsym, [sym("__xa_par_run"), cons(sym("__xa_par_vec"), thunks)]]], inner]
                _chk = xa_mac_sbx_chk(form, stbl)
                return xa_mac_rw_cont(form, rem, stbl, gid1)

# Macro-expands any refinement predicate expressions attached to typed `defun` parameters.
def xa_mac_rw_param_preds(ps, stbl, gid, acc):
    if (ps is None):
        return cons(reverse(acc), gid)
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))):
            pred = nth(2, p)
            if al_truthy(xa_mac_has_match_loop([pred])):
                rw = xa_mac_rw_eval(pred, None, stbl, gid)
                return xa_mac_rw_param_preds(tail(ps), stbl, tail(rw), cons([nth(0, p), nth(1, p), head(rw)], acc))
            else:
                return xa_mac_rw_param_preds(tail(ps), stbl, gid, cons(p, acc))
        else:
            return xa_mac_rw_param_preds(tail(ps), stbl, gid, cons(p, acc))

# Macro-expands the parameter and return refinement predicates of the helpers a `struct` / `data` expansion just
# emitted, the forms of `nacc` ahead of `prev`, as the definition arm does for a written `def`. A field invariant
# holding a typed `let`, `bind`, `match` or other sugar reached the generated constructor, accessor and updater
# contracts raw, and `-O2` rejected them ("Malformed let form"). Returns `(forms . gid)`.
def xa_mac_rw_gen_preds(nacc, prev, stbl, gid, racc):
    if (al_eq(nacc, prev) or (pairp(nacc) is None)):
        return cons(xa_rev_prepend(racc, nacc), gid)
    else:
        r = xa_mac_rw_gen_defun(head(nacc), stbl, gid)
        return xa_mac_rw_gen_preds(tail(nacc), prev, stbl, tail(r), cons(head(r), racc))

# One generated helper `(defun hdr params -> ret body)` with its parameter and return predicates macro-expanded under
# the helper's own type parameters, or the form itself when none needs it. Returns `(form . gid)`.
def xa_mac_rw_gen_defun(f, stbl, gid):
    if ((
        pairp(f) and
        (
            symbolp(head(f)) and
            (al_equal(str(head(f)), "defun") and (pairp(tail(f)) and pairp(tail(tail(f)))))
        )
    ) is None):
        return cons(f, gid)
    else:
        sig = xa_split_defun_sig(tail(tail(tail(f))))
        hasret = nth(0, sig)
        if ((xa_mac_params_need_p(nth(2, f)) is None) and
            (xa_mac_ret_needs_p(hasret, nth(1, sig)) is None)):
            return cons(f, gid)
        else:
            hdr = nth(1, f)
            tps = (nth(2, xa_parse_fn_hdr(hdr, "Function error")) if pairp(hdr) else None)
            fnstbl = (xa_avl_put("__fn_tparams", xa_str_list_to_avl(tps, None), stbl) if pairp(hdr) else stbl)
            rwp = xa_mac_rw_param_preds(nth(2, f), fnstbl, gid, None)
            rwr = xa_mac_rw_ret_pred(hasret, nth(1, sig), fnstbl, tail(rwp))
            withcap = (cons(nth(3, sig), nth(4, sig)) if al_truthy(nth(2, sig)) else nth(4, sig))
            nrest = (cons(sym("->"), cons(head(rwr), withcap)) if al_truthy(hasret) else withcap)
            return cons(cons(head(f), cons(hdr, cons(head(rwp), nrest))), tail(rwr))

# Macro-expands an optional return-type refinement predicate while leaving plain/generic return types untouched.
def xa_mac_rw_ret_pred(hasret, rawret, stbl, gid):
    if (hasret is None):
        return cons(rawret, gid)
    else:
        fntp = (
            None
            if (stbl is None)
            else (lambda h: (None if (h is None) else tail(h)))(xa_avl_get("__fn_tparams", stbl))
        )
        sp = xa_split_ret_refinement_tp(rawret, stbl, None, fntp)
        if (tail(sp) is None):
            return cons(rawret, gid)
        elif al_truthy(xa_mac_has_match_loop([tail(sp)])):
            rw = xa_mac_rw_eval(tail(sp), None, stbl, gid)
            return cons([head(sp), head(rw)], tail(rw))
        else:
            return cons(rawret, gid)

# Adds the names bound by a parameter list (bare symbols and `(name T ...)` entries) to an AVL set.
def xa_mac_param_names_avl(ps, acc):
    if (pairp(ps) is None):
        if (symbolp(ps) and (not (ps is None))):
            return xa_avl_put(string_downcase(str(ps)), True, acc)
        else:
            return acc
    else:
        p = head(ps)
        return xa_mac_param_names_avl(tail(ps), (xa_avl_put(string_downcase(str(p)), True, acc) if (symbolp(p) and (not (p is None))) else (xa_avl_put(string_downcase(str(head(p))), True, acc) if (pairp(p) and symbolp(head(p)) and (not (head(p) is None))) else acc)))

# Adds the binder names of a `let`/`let*`/`par-let` binding list (plain or typed binders) to an AVL set.
def xa_mac_bnd_names_avl(bnds, acc):
    if (pairp(bnds) is None):
        return acc
    else:
        b = head(bnds)
        v = (b if symbolp(b) else (xa_mac_bnd_var(b) if pairp(b) else None))
        return xa_mac_bnd_names_avl(tail(bnds), (xa_avl_put(string_downcase(str(v)), True, acc) if (symbolp(v) and (not (v is None))) else acc))

# Adds every symbol of a pattern (any of them may be a pattern variable, including `:kw` puns) to an AVL set.
def xa_mac_pat_syms_avl(stk, acc):
    if (stk is None):
        return acc
    else:
        p = head(stk)
        if pairp(p):
            return xa_mac_pat_syms_avl(cons(head(p), cons(tail(p), tail(stk))), acc)
        elif (symbolp(p) and (not (p is None))):
            s = string_downcase(str(p))
            acc1 = xa_avl_put(s, True, acc)
            acc2 = (
                xa_avl_put(al_sub(s, 1, al_len(s)), True, acc1)
                if ((al_len(s) >= 2) and al_equal(al_at(s, 0), 58))
                else acc1
            )
            return xa_mac_pat_syms_avl(tail(stk), acc2)
        else:
            return xa_mac_pat_syms_avl(tail(stk), acc)

# Adds the pattern symbols of every `match`/`recv-match` clause to an AVL set.
def xa_mac_cls_pat_syms_avl(cls, acc):
    if (pairp(cls) is None):
        return acc
    elif pairp(head(cls)):
        return xa_mac_cls_pat_syms_avl(tail(cls), xa_mac_pat_syms_avl([head(head(cls))], acc))
    else:
        return xa_mac_cls_pat_syms_avl(tail(cls), acc)

# Explicit-stack scan collecting every name a definition body may rebind or assign: let/lambda/bind binders,
# nested definition names and parameters, match/recv-match pattern symbols, and setq/defvar targets.
def xa_mac_body_binders(stk, acc):
    if (stk is None):
        return acc
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_mac_body_binders(rem, acc)
        else:
            hd = head(e)
            args = tail(e)
            hn = (string_downcase(str(hd)) if (symbolp(hd) and (not (hd is None))) else "")
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_mac_body_binders(rem, acc)
            else:
                nacc = (acc if (pairp(args) is None) else (xa_mac_bnd_names_avl(head(args), acc) if (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) else (xa_mac_param_names_avl(head(args), acc) if (al_equal(hn, "lambda") or al_equal(hn, "mv-let") or al_equal(hn, "bind")) else (xa_mac_param_names_avl((nth(1, args) if pairp(tail(args)) else None), xa_mac_param_names_avl([head(args)], acc)) if (al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "defmacro")) else (xa_mac_param_names_avl([head(args)], acc) if (al_equal(hn, "setq") or al_equal(hn, "__xa_setq") or al_equal(hn, "defvar")) else (xa_mac_pat_syms_avl([head(args)], acc) if (al_equal(hn, "if-some") or
                    al_equal(hn, "when-some") or
                    al_equal(hn, "if-match") or
                    al_equal(hn, "when-match") or
                    al_equal(hn, "for") or
                    al_equal(hn, "dotimes") or
                    al_equal(hn, "dolist")) else (xa_mac_cls_pat_syms_avl(tail(args), acc) if al_equal(hn, "match") else (xa_mac_cls_pat_syms_avl(args, acc) if al_equal(hn, "recv-match") else acc))))))))
                return xa_mac_body_binders(xa_mod_push_any(e, rem), nacc)

# Collects `name -> raw type` for the typed parameters `(name T ...)` that the body never rebinds.
def xa_mac_typed_params(params, rebound, acc):
    if (pairp(params) is None):
        return acc
    else:
        p = head(params)
        nacc = (
            xa_avl_put(string_downcase(str(head(p))), nth(1, p), acc)
            if (pairp(p) and
                symbolp(head(p)) and
                (not (head(p) is None)) and
                pairp(tail(p)) and
                (xa_sb_has_p(string_downcase(str(head(p))), rebound) is None))
            else acc
        )
        return xa_mac_typed_params(tail(params), rebound, nacc)

# Scopes a definition body's macro table with typed parameters that are never rebound. Untyped definitions
# cannot contribute an ADT type argument, so they do not need a whole-body binder scan.
def xa_mac_def_scope_stbl(params, body, stbl):
    typed = xa_mac_typed_params(params, None, None)
    scoped = (
        None
        if (typed is None)
        else (
            lambda rebound:
                (typed if (rebound is None) else xa_mac_typed_params(params, rebound, None))
        )(xa_mac_body_binders(body, None))
    )
    return xa_avl_put(" ?mtparams", scoped, stbl)

# Count only the new output spine cells and their forms. Its unchanged suffix is already counted.
def xa_mac_top_count_new(acc, prev, cnt, lim):
    if (cnt > lim):
        raise RuntimeError("Sandbox error: expanded expression too large")
    elif al_eq(acc, prev):
        return cnt
    else:
        return xa_mac_top_count_new(tail(acc), prev, xa_mac_count_nodes_spine(head(acc), None, (cnt + 1), lim), lim)

# Scopes `stbl` with `__fn_tparams` when a `__xa_mod_top` form wraps a generic `def`/`defun`, so `let` binder
# validation inside module-scoped generics sees the function's type parameters.
def xa_mac_mod_top_stbl(inner, stbl):
    if (pairp(inner) and
        symbolp(head(inner)) and
        pairp(tail(inner)) and
        pairp(nth(1, inner)) and
        al_truthy(xa_str_in(string_downcase(str(head(inner))), "def", "def-", "defun", "defun-local"))):
        hi = xa_parse_fn_hdr(nth(1, inner), "Function error")
        return xa_avl_put("__fn_tparams", xa_str_list_to_avl(nth(2, hi), None), stbl)
    else:
        return stbl

# Check the size of newly emitted forms before expanding the next top-level form.
def xa_mac_top_next(forms, stbl, gid, acc, prev, lim, cnt):
    n = (cnt if (lim is None) else xa_mac_top_count_new(acc, prev, cnt, lim))
    return xa_mac_expand_top_counted(forms, stbl, gid, acc, lim, n)

# Iterate the top-level expansion, retaining the sandbox node count across steps.
def xa_mac_expand_top_counted(forms, stbl, gid, acc, lim, cnt):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = str(head(f))
            if al_truthy(xa_nt_carrier_p(f)):
                r = xa_mac_rw_gen_preds(xa_nt_expand_decl(f, stbl, acc), acc, stbl, gid, None)
                return xa_mac_top_next(rem, stbl, tail(r), head(r), acc, lim, cnt)
            elif (al_equal(hn, "defstruct") or al_equal(hn, "struct")):
                r = xa_mac_rw_gen_preds(xa_mac_expand_defstruct(f, stbl, acc), acc, stbl, gid, None)
                return xa_mac_top_next(rem, stbl, tail(r), head(r), acc, lim, cnt)
            elif al_equal(hn, "data"):
                r = xa_mac_rw_gen_preds(xa_mac_expand_data(f, stbl, acc), acc, stbl, gid, None)
                return xa_mac_top_next(rem, stbl, tail(r), head(r), acc, lim, cnt)
            elif (al_equal(hn, "export") or
                al_equal(hn, "extern-c") or
                al_equal(hn, "export-c") or
                al_equal(hn, "__xa_mod_priv_meta") or
                al_equal(hn, "__xa_struct_meta") or
                al_equal(hn, "__xa_data_meta") or
                al_equal(hn, "__xa_type_meta") or
                al_equal(hn, "__xa_newtype_meta")):
                return xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
            elif al_equal(hn, "__xa_mod_top"):
                inner = nth(2, f)
                if (xa_mac_has_match_loop([inner]) is None):
                    return xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
                else:
                    rw = xa_mac_rw_eval(inner, None, xa_mac_mod_top_stbl(inner, stbl), gid)
                    return xa_mac_top_next(rem, stbl, tail(rw), cons([sym("__xa_mod_top"), nth(1, f), head(rw)], acc), acc, lim, cnt)
            elif (al_equal(hn, "defun") or
                al_equal(hn, "defun-local") or
                al_equal(hn, "def") or
                al_equal(hn, "def-")):
                normhd = (sym("defun") if (al_equal(hn, "def") or al_equal(hn, "defun")) else sym("defun-local"))
                hdr = nth(1, f)
                fnstbl = (
                    (
                        lambda hi:
                            xa_avl_put("__fn_tparams", xa_str_list_to_avl(nth(2, hi), None), stbl)
                    )(xa_parse_fn_hdr(hdr, "Function error"))
                    if pairp(hdr)
                    else stbl
                )
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                hasret = nth(0, sig)
                rawret = nth(1, sig)
                hascap = nth(2, sig)
                rawcap = nth(3, sig)
                body = nth(4, sig)
                body_needs = xa_mac_has_match_loop(body)
                if ((body_needs is None) and
                    (xa_mac_params_need_p(nth(2, f)) is None) and
                    (xa_mac_ret_needs_p(hasret, rawret) is None)):
                    nf = (cons(normhd, tail(f)) if (al_equal(hn, "def") or al_equal(hn, "def-")) else f)
                    return xa_mac_top_next(rem, stbl, gid, cons(nf, acc), acc, lim, cnt)
                else:
                    rwp = xa_mac_rw_param_preds(nth(2, f), fnstbl, gid, None)
                    rwr = xa_mac_rw_ret_pred(hasret, rawret, fnstbl, tail(rwp))
                    rw = (
                        xa_mac_rw_list(body, None, xa_mac_def_scope_stbl(nth(2, f), body, fnstbl), tail(rwr))
                        if al_truthy(body_needs)
                        else cons(body, tail(rwr))
                    )
                    withcap = (cons(rawcap, head(rw)) if al_truthy(hascap) else head(rw))
                    nrest = (cons(sym("->"), cons(head(rwr), withcap)) if al_truthy(hasret) else withcap)
                    nf = cons(normhd, cons(hdr, cons(head(rwp), nrest)))
                    return xa_mac_top_next(rem, stbl, tail(rw), cons(nf, acc), acc, lim, cnt)
            elif (xa_mac_has_match_loop([f]) is None):
                return xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
            else:
                rw = xa_mac_rw_eval(f, None, stbl, gid)
                return xa_mac_top_next(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt)
        elif (xa_mac_has_match_loop([f]) is None):
            return xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
        else:
            rw = xa_mac_rw_eval(f, None, stbl, gid)
            return xa_mac_top_next(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt)

# Lower top-level sugar and enforce the same size bound after each step, without rescanning prior output.
def xa_mac_expand_top_loop(forms, stbl, gid, acc):
    hit = xa_avl_get("__sbx_nodelim", stbl)
    lim = tail(hit)
    cnt = (0 if (hit is None) else xa_mac_count_nodes_spine(acc, None, 0, lim))
    if (al_truthy(hit) and (cnt > lim)):
        raise RuntimeError("Sandbox error: expanded expression too large")
    else:
        return xa_mac_expand_top_counted(forms, stbl, gid, acc, lim, cnt)

# Whitelist of compiler-synthesized `__xa_*` internal ops forbidden in raw user source code.
def xa_internal_op_name_p(hn):
    return xa_str_in(
        hn,
        "__xa_raw_f64_struct",
        "__xa_raw_f64_ref",
        "__xa_raw_i64_struct",
        "__xa_raw_i64_ref",
        "__xa_raw_f64_struct_p",
        "__xa_raw_i64_struct_p",
        "__xa_plain_vec_p",
        "__xa_lam_ret",
        "__xa_recv_stash_take",
        "__xa_recv_stash_put",
        "__xa_recv_deadline",
        "__xa_recv_mbox_raw",
        "__xa_uniq",
        "__xa_while",
        "__xa_setq",
        "__xa_str_range_to_sym",
        "__xa_map_get_str_range",
        "__xa_mod_priv_meta",
        "__xa_mod_meta",
        "__xa_mod_top",
        "__xa_contract_fail",
        "__xa_contract_nonnegative",
        "__xa_contract_assert",
        "__xa_contract_check",
        "__xa_str_range_eq",
        "__xa_str_range_to_str",
        "__xa_slice_chk",
        "__xa_struct_meta",
        "__xa_data_meta",
        "__xa_type_meta",
        "__xa_par_run",
        "__xa_future",
        "__xa_par_vec",
        "__xa_par_ref",
        "__xa_ffi_cb",
        "__xa_ntbase",
        "__xa_ntu",
        "__xa_ntb",
        "__xa_ntwrap",
        "__xa_ntunwrap",
        "__xa_newtype_meta"
    )

# Tests whether an identifier uses the `__xa_licm_` prefix exempted for compiler-hoisted LICM bindings.
def xa_chk_licm_pfx_p(s):
    return (
        al_bool((al_len(s) >= 10)) and
        (
            al_bool(al_num_eq(al_at(s, 0), 95)) and
            (
                al_bool(al_num_eq(al_at(s, 1), 95)) and
                al_equal(al_sub(string_downcase(s), 0, 10), "__xa_licm_")
            )
        )
    )

# Rejects binding `quote`, `__xa_vec_lit`, internal compiler ops, or reserved `__xa_` names (optionally
# allowing `__xa_licm_`).
def xa_chk_bad_bind_p(s, allow_licm):
    n = al_len(s)
    if (n < 5):
        return None
    else:
        c0 = al_at(s, 0)
        if al_num_eq(c0, 95):
            if al_num_eq(al_at(s, 1), 95):
                low = string_downcase(s)
                if al_equal(low, "__xa_vec_lit"):
                    return True
                elif al_truthy(xa_internal_op_name_p(low)):
                    return True
                elif al_equal(al_sub(low, 0, 5), "__xa_"):
                    if al_truthy(allow_licm):
                        return al_bool((xa_chk_licm_pfx_p(low) is None))
                    else:
                        return True
                else:
                    return None
            else:
                return None
        elif (al_num_eq(n, 5) and (al_num_eq(c0, 113) or al_num_eq(c0, 81))):
            return al_equal(string_downcase(s), "quote")
        else:
            return None

# Rejects value-position references to internal compiler ops or reserved `__xa_` symbols outside LICM temps.
def xa_chk_bad_val_sym_p(s):
    if ((al_len(s) >= 5) and al_num_eq(al_at(s, 0), 95) and al_num_eq(al_at(s, 1), 95)):
        low = string_downcase(s)
        if (al_equal(low, "__xa_vec_lit") or al_truthy(xa_internal_op_name_p(low))):
            return True
        else:
            return (al_equal(al_sub(low, 0, 5), "__xa_") and al_bool((xa_chk_licm_pfx_p(low) is None)))
    else:
        return None

# Recognizes unshadowable control/effectful builtins that module macro templates shield via `__xa_b_*`
# aliases (`error` plus every non-internal capability-bearing builtin in `xa-op-required-cap`).
def xa_mtp_shielded_bi_p(nm):
    return (
        al_equal(nm, "error") or
        (
            al_bool((not ((al_len(nm) >= 5) and al_equal(al_sub(nm, 0, 5), "__xa_")))) and
            al_bool((not (xa_op_required_cap(nm) is None)))
        )
    )

# Rejects call-head uses of internal compiler ops or reserved `__xa_` symbols (allowing reader-generated
# `__xa_vec_lit`, shielded hygienic macro builtin aliases, and stash hooks only in trusted evaluator builds).
def xa_chk_bad_op_head_opts(s, allow_stash):
    if ((al_len(s) >= 5) and al_num_eq(al_at(s, 0), 95) and al_num_eq(al_at(s, 1), 95)):
        low = string_downcase(s)
        if (al_truthy(allow_stash) and
            (al_equal(low, "__xa_recv_stash_take") or al_equal(low, "__xa_recv_stash_put"))):
            return None
        elif al_truthy(xa_internal_op_name_p(low)):
            return True
        elif al_equal(low, "__xa_vec_lit"):
            return None
        elif ((al_len(low) > 7) and
            al_equal(al_sub(low, 0, 7), "__xa_b_") and
            al_truthy(xa_mtp_shielded_bi_p(al_sub(low, 7, al_len(low))))):
            return None
        else:
            return al_equal(al_sub(low, 0, 5), "__xa_")
    else:
        return None

# Pushes all elements (including any improper dotted tail) of a list onto an explicit validation worklist.
def xa_chk_push_list(xs, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xa_chk_push_list(tail(xs), cons(head(xs), acc))
    else:
        return cons(xs, acc)

# Pushes expressions tagged with top-level flag onto the internal-op preflight validation stack.
def xa_chk_push_exprs(xs, istop, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xa_chk_push_exprs(tail(xs), istop, cons(cons(head(xs), istop), acc))
    else:
        return cons(cons(xs, istop), acc)

# Pushes all elements of a proper expression list onto the validation worklist, rejecting dotted tails.
def xa_chk_push_proper_list(xs, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xa_chk_push_proper_list(tail(xs), cons(head(xs), acc))
    else:
        raise RuntimeError("Malformed expression: improper argument list")

# Pushes expressions of a proper list tagged with top-level flag onto the validation stack, rejecting dotted tails.
def xa_chk_push_proper_exprs(xs, istop, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xa_chk_push_proper_exprs(tail(xs), istop, cons(cons(head(xs), istop), acc))
    else:
        raise RuntimeError("Malformed expression: improper argument list")

# Explicit-stack check ensuring struct/data/type declarations contain no forbidden internal compiler symbols. A
# `#(...)` vector literal in a refinement predicate (the `__xa_vec_lit` form, or a vector object from the daemon's
# reader) has only its elements checked: data, and the holes of a quasiquoted template.
def xa_chk_decl_loop(dstk):
    if (dstk is None):
        return True
    else:
        d = head(dstk)
        rem = tail(dstk)
        if symbolp(d):
            dn = str(d)
            if al_truthy(xa_chk_bad_bind_p(dn, None)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + dn))
            else:
                return xa_chk_decl_loop(rem)
        elif al_truthy(xa_sym_type_quote_p(d)):
            return xa_chk_decl_loop(rem)
        elif (pairp(d) and symbolp(head(d)) and al_equal(str(head(d)), "__xa_vec_lit")):
            return xa_chk_decl_loop(xa_chk_push_list(tail(d), rem))
        elif vecp(d):
            return xa_chk_decl_loop(xa_append_fast(xa_qq_vec_to_list(d, (al_len(d) - 1), None), rem))
        elif pairp(d):
            return xa_chk_decl_loop(xa_chk_push_list(d, rem))
        else:
            return xa_chk_decl_loop(rem)

# Validates `let`/`let*`/`par-let` binding names and type specs against reserved internal ops while
# queueing RHS expressions.
def xa_chk_let_bnds(bnds, acc):
    if (bnds is None):
        return acc
    elif (pairp(bnds) is None):
        return cons(cons(bnds, None), acc)
    else:
        b = head(bnds)
        if pairp(b):
            v = head(b)
            _ok = ((
                raise_err(("Forbidden internal compiler op in user code: " + str(v)))
                if al_truthy(xa_chk_bad_bind_p(str(v), True))
                else True
            ) if symbolp(v) else ((
                lambda vn:
                    (
                        (
                            lambda _vok:
                                xa_chk_decl_loop(xa_chk_push_list(tail(v), None))
                        )((
                                raise_err(("Forbidden internal compiler op in user code: " + str(vn)))
                                if al_truthy(xa_chk_bad_bind_p(str(vn), True))
                                else True
                            ))
                        if symbolp(vn)
                        else xa_chk_decl_loop([v])
                    )
            )(head(v)) if pairp(v) else True))
            return xa_chk_let_bnds(tail(bnds), xa_chk_push_exprs(tail(b), None, acc))
        else:
            _ok = (
                raise_err(("Forbidden internal compiler op in user code: " + str(b)))
                if (symbolp(b) and al_truthy(xa_chk_bad_bind_p(str(b), True)))
                else True
            )
            return xa_chk_let_bnds(tail(bnds), acc)

# Queues all test and body subexpressions of `cond` clauses for internal-op and shape validation.
def xa_chk_cond_cls(cls, acc):
    if (cls is None):
        return acc
    elif (pairp(cls) is None):
        return cons(cons(cls, None), acc)
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_chk_cond_cls(tail(cls), xa_chk_push_exprs(cl, None, acc))
        else:
            return xa_chk_cond_cls(tail(cls), cons(cons(cl, None), acc))

# Queues `case` clause bodies for validation while skipping literal datum key lists.
def xa_chk_case_cls(cls, acc):
    if (cls is None):
        return acc
    elif (pairp(cls) is None):
        return cons(cons(cls, None), acc)
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_chk_case_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, acc))
        else:
            return xa_chk_case_cls(tail(cls), cons(cons(cl, None), acc))

# Explicit-stack validator rejecting forbidden `__xa_*` binders or op heads inside `match`/`recv-match` patterns.
def xa_chk_pat_loop(pstk):
    if (pstk is None):
        return True
    else:
        p = head(pstk)
        rem = tail(pstk)
        if symbolp(p):
            pn = str(p)
            if al_truthy(xa_chk_bad_bind_p(pn, None)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + pn))
            else:
                return xa_chk_pat_loop(rem)
        elif (pairp(p) is None):
            return xa_chk_pat_loop(rem)
        else:
            hd = head(p)
            if symbolp(hd):
                hn = string_downcase(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_chk_pat_loop(rem)
                elif al_truthy(xa_chk_bad_bind_p(hn, None)):
                    raise RuntimeError(("Forbidden internal compiler op in user code: " + str(hd)))
                else:
                    return xa_chk_pat_loop(xa_chk_push_list(tail(p), rem))
            else:
                return xa_chk_pat_loop(xa_chk_push_list(p, rem))

# Validates patterns and queues guard/body expressions for every clause of a `match` form.
def xa_chk_match_cls(cls, acc):
    if (cls is None):
        return acc
    elif (pairp(cls) is None):
        return cons(cons(cls, None), acc)
    else:
        cl = head(cls)
        if pairp(cl):
            _pok = xa_chk_pat_loop([head(cl)])
            return xa_chk_match_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, acc))
        else:
            return xa_chk_match_cls(tail(cls), cons(cons(cl, None), acc))

# Validates `recv-match` patterns, `:when` guards, bodies, and `:after` timeout clauses against internal compiler ops.
def xa_chk_recv_cls(cls, acc):
    if (cls is None):
        return acc
    elif (pairp(cls) is None):
        return cons(cons(cls, None), acc)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_chk_recv_cls(tail(cls), cons(cons(cl, None), acc))
        else:
            pat = head(cl)
            if (pairp(pat) and symbolp(head(pat)) and al_equal(string_downcase(str(head(pat))), ":after")):
                return xa_chk_recv_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, xa_chk_push_exprs(tail(pat), None, acc)))
            else:
                _pok = xa_chk_pat_loop([pat])
                rest = tail(cl)
                exprs = (
                    tail(rest)
                    if (pairp(rest) and symbolp(head(rest)) and al_equal(string_downcase(str(head(rest))), ":when"))
                    else rest
                )
                return xa_chk_recv_cls(tail(cls), xa_chk_push_exprs(exprs, None, acc))

# Validates symbol elements as non-internal binders and queues any compound elements for expression checking.
def xa_chk_syms_or_exprs(xs, allow_licm, rem):
    if (xs is None):
        return rem
    elif (pairp(xs) is None):
        if symbolp(xs):
            if al_truthy(xa_chk_bad_bind_p(str(xs), allow_licm)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + str(xs)))
            else:
                return rem
        else:
            return cons(cons(xs, None), rem)
    else:
        x = head(xs)
        if symbolp(x):
            if al_truthy(xa_chk_bad_bind_p(str(x), allow_licm)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + str(x)))
            else:
                return xa_chk_syms_or_exprs(tail(xs), allow_licm, rem)
        else:
            return xa_chk_syms_or_exprs(tail(xs), allow_licm, cons(cons(x, None), rem))

# Checks whether a `defun` parameter list consists exclusively of symbols or `(name type ...)` specs
# (an inline refinement spec `(x i64 (> x 0))` included), so parameter and `&rest` validation still runs
# on a signature whose earlier parameters carry refinements.
def xa_chk_param_list_p(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        return None
    else:
        p = head(ps)
        if symbolp(p):
            return xa_chk_param_list_p(tail(ps))
        elif (pairp(p) and symbolp(head(p)) and al_truthy(xa_proper_list_p(p)) and pairp(tail(p))):
            return xa_chk_param_list_p(tail(ps))
        else:
            return None

# Recognizes the `&rest` variadic marker in a `defun`/`lambda` parameter list. Every reader and
# `string-to-symbol` fold ASCII case on interning, so `&REST` and `|&Rest|` are this very symbol and one
# identity test replaces the per-symbol string copies the whole-program `&rest` scans used to pay.
def xa_rest_marker_p(p):
    return al_eq(p, sym("&rest"))

# Returns the 0-based position of the `&rest` marker in a parameter list (names or specs), or `-1`.
def xa_rest_marker_idx(ps, i):
    if (pairp(ps) is None):
        return -1
    elif al_truthy(xa_rest_marker_p(head(ps))):
        return i
    else:
        return xa_rest_marker_idx(tail(ps), (i + 1))

# Tests whether a raw `&rest` annotation denotes a list type (`list` or `(list T)`); a missing annotation
# stays gradual and is accepted.
def xa_rest_list_type_p(rawt):
    if (rawt is None):
        return True
    elif symbolp(rawt):
        return al_equal(string_downcase(str(rawt)), "list")
    elif (pairp(rawt) and symbolp(head(rawt))):
        return al_equal(string_downcase(str(head(rawt))), "list")
    else:
        return None

# Validates a `&rest` annotation that has already been through type-alias expansion: a list type is
# required and `!unique` is rejected.
def xa_chk_rest_type(rawt):
    if al_truthy(xa_type_is_unique_p(rawt)):
        raise RuntimeError("Type error: &rest parameter cannot be unique")
    elif al_truthy(xa_bor_type_p(rawt)):
        raise RuntimeError(xa_bor_pos_msg())
    elif al_truthy(xa_rest_list_type_p(rawt)):
        return True
    else:
        raise RuntimeError("Type error: &rest parameter annotation must be a list type")

# Validates the raw annotation of the rest parameter following a `&rest` marker, if any.
def xa_chk_rest_tail_type(rest):
    if (pairp(rest) and pairp(head(rest)) and pairp(tail(head(rest)))):
        return xa_chk_rest_type(nth(1, head(rest)))
    else:
        return True

# Validates the shape of a parameter list after `&rest`: exactly one rest parameter, bare or `(name T)`,
# and never `!unique` (the list-type requirement is enforced after type-alias expansion).
def xa_chk_rest_tail(rest):
    if (pairp(rest) is None):
        raise RuntimeError("Type error: &rest must be followed by a rest parameter")
    elif (not (tail(rest) is None)):
        raise RuntimeError("Type error: no parameters may follow &rest")
    elif symbolp(head(rest)):
        if al_truthy(xa_chk_bad_bind_p(str(head(rest)), None)):
            raise RuntimeError(("Forbidden internal compiler op in user code: " + str(head(rest))))
        else:
            return True
    elif (pairp(head(rest)) and
        al_truthy(xa_proper_list_p(head(rest))) and
        symbolp(head(head(rest))) and
        pairp(tail(head(rest))) and
        (tail(tail(head(rest))) is None)):
        if al_truthy(xa_chk_bad_bind_p(str(head(head(rest))), None)):
            raise RuntimeError(("Forbidden internal compiler op in user code: " + str(head(head(rest)))))
        elif al_truthy(xa_type_is_unique_p(nth(1, head(rest)))):
            raise RuntimeError("Type error: &rest parameter cannot be unique")
        else:
            return xa_chk_decl_loop([head(rest)])
    else:
        raise RuntimeError("Type error: invalid &rest parameter specification")

# Validates typed `defun`/`lambda` parameter specs, rejecting internal compiler ops and malformed `&rest` tails.
def xa_chk_typed_params(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        if (symbolp(ps) and al_truthy(xa_chk_bad_bind_p(str(ps), None))):
            raise RuntimeError(("Forbidden internal compiler op in user code: " + str(ps)))
        else:
            return True
    else:
        p = head(ps)
        if al_truthy(xa_rest_marker_p(p)):
            return xa_chk_rest_tail(tail(ps))
        elif symbolp(p):
            if al_truthy(xa_chk_bad_bind_p(str(p), None)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + str(p)))
            else:
                return xa_chk_typed_params(tail(ps))
        elif pairp(p):
            _ok = xa_chk_decl_loop([p])
            return xa_chk_typed_params(tail(ps))
        else:
            return xa_chk_typed_params(tail(ps))

# Duplicate binder / case-key checks (run on the raw user forms before expansion).
# Extracts the bound symbol from a bare binder or typed `(name ...)` binder spec for duplicate checking.
def xa_chk_binder_name(b):
    if symbolp(b):
        return b
    elif (pairp(b) and symbolp(head(b))):
        return head(b)
    else:
        return None

# Rejects case-insensitive duplicate parameter or variable names in `defun`, `lambda`, `bind`, and `mv-let`.
def xa_chk_dup_binders(xs, seen, what, ctx):
    if (pairp(xs) is None):
        return True
    else:
        nm = xa_chk_binder_name(head(xs))
        if (nm is None):
            return xa_chk_dup_binders(tail(xs), seen, what, ctx)
        else:
            key = string_downcase(str(nm))
            if (al_bool((xa_sb_has_p(key, seen) is None)) is None):
                raise RuntimeError(("Duplicate " + (what + (" " + (str(nm) + (" in " + ctx))))))
            else:
                return xa_chk_dup_binders(tail(xs), xa_avl_put(key, True, seen), what, ctx)

# Rejects duplicate variable bindings within parallel `let` and `par-let` binding lists.
def xa_chk_dup_let_bnds(bnds, seen, hn):
    if (pairp(bnds) is None):
        return True
    else:
        b = head(bnds)
        nm = (xa_chk_binder_name(head(b)) if pairp(b) else xa_chk_binder_name(b))
        if (nm is None):
            return xa_chk_dup_let_bnds(tail(bnds), seen, hn)
        else:
            key = string_downcase(str(nm))
            if (al_bool((xa_sb_has_p(key, seen) is None)) is None):
                raise RuntimeError(("Duplicate binding " + (str(nm) + (" in " + hn))))
            else:
                return xa_chk_dup_let_bnds(tail(bnds), xa_avl_put(key, True, seen), hn)

# Encodes a `case` key datum with a type prefix (`y:`, `n:`, `s:`, `o:`) so distinct types never falsely collide.
def xa_chk_case_key_tag(k):
    if (k is None):
        return "o:nil"
    elif symbolp(k):
        return ("y:" + string_downcase(str(k)))
    elif numberp(k):
        return ("n:" + str(k))
    elif stringp(k):
        return ("s:" + k)
    else:
        return ("o:" + str(k))

# Inserts `case` clause keys into an AVL set and raises on any duplicate key across arms.
def xa_chk_case_keys(ks, seen):
    if (pairp(ks) is None):
        return seen
    else:
        tag = xa_chk_case_key_tag(head(ks))
        if (al_bool((xa_sb_has_p(tag, seen) is None)) is None):
            raise RuntimeError(("Duplicate case key " + ("nil" if (head(ks) is None) else str(head(ks)))))
        else:
            return xa_chk_case_keys(tail(ks), xa_avl_put(tag, True, seen))

# Walks all non-default `case` arms to enforce uniqueness of every match key before lowering.
def xa_chk_case_dups(cls, seen):
    if (pairp(cls) is None):
        return True
    else:
        cl = head(cls)
        if (pairp(cl) and (xa_case_is_def_head_p(head(cl)) is None)):
            hd = head(cl)
            return xa_chk_case_dups(tail(cls), xa_chk_case_keys((hd if pairp(hd) else (None if (hd is None) else [hd])), seen))
        else:
            return xa_chk_case_dups(tail(cls), seen)

# Dispatches pre-expansion duplicate-binder and duplicate-case-key checks by special-form head.
def xa_chk_dup_form(hn, args):
    if (al_equal(hn, "def") or
        al_equal(hn, "defun") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun-local")):
        fn0 = (xa_def_hdr_name(head(args)) if pairp(args) else None)
        if ((not (fn0 is None)) and pairp(tail(args))):
            return xa_chk_dup_binders(nth(1, args), None, "parameter", str(fn0))
        else:
            return True
    elif al_equal(hn, "lambda"):
        if pairp(args):
            return xa_chk_dup_binders(head(args), None, "parameter", "lambda")
        else:
            return True
    elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
        if pairp(args):
            return xa_chk_dup_binders(head(args), None, "variable", hn)
        else:
            return True
    elif (al_equal(hn, "let") or al_equal(hn, "par-let")):
        if pairp(args):
            return xa_chk_dup_let_bnds(head(args), None, hn)
        else:
            return True
    elif (al_equal(hn, "case") and pairp(args)):
        return xa_chk_case_dups(tail(args), None)
    else:
        return True

# Special-form shape checks (run on the raw user forms, so every pipeline -- AOT, JIT, sandbox, --eval-fast -- rejects
# malformed special forms with a clear message instead of silently compiling them to nil / the first argument).
# The messages mirror the reference evaluator's.
# Computes the length of a proper list or returns `-1` if the list is improper (dotted).
def xa_chk_plen(xs, n):
    if pairp(xs):
        return xa_chk_plen(tail(xs), (n + 1))
    elif (xs is None):
        return n
    else:
        return -1

# Identifies special forms whose argument list shape and arity are strictly checked before expansion.
def xa_chk_shape_special_p(hn):
    return xa_str_in(
        hn,
        "if",
        "let",
        "par-let",
        "let*",
        "quote",
        "setq",
        "while",
        "lambda",
        "bind",
        "mv-let",
        "case",
        "cond",
        "defvar",
        "match",
        "recv-match",
        "def",
        "defun",
        "def-",
        "defun-local",
        "return-val",
        "progn",
        "and",
        "or",
        "with-arena",
        "catch-return",
        "values",
        "future",
        "->>",
        "quasiquote",
        "unquote",
        "unquote-splicing"
    )

# Validates that a `let`/`let*`/`par-let` binding list is a proper list of 2-element `(binder init)` pairs.
def xa_chk_shape_let_bnds(bnds, hn):
    if (bnds is None):
        return True
    elif (pairp(bnds) is None):
        raise RuntimeError(("Malformed " + (hn + " bindings list")))
    else:
        b = head(bnds)
        n = (xa_chk_plen(b, 0) if pairp(b) else -1)
        if (al_equal(n, 2) and
            (al_bool((head(b) is None)) is None) and
            (symbolp(head(b)) or (pairp(head(b)) and symbolp(head(head(b)))))):
            return xa_chk_shape_let_bnds(tail(bnds), hn)
        else:
            raise RuntimeError(("Invalid " + (hn + (" binding: " + format_sexp(b)))))

# Validates that a parameter list is a proper list of non-nil symbols or `(symbol ...)` typed specs.
def xa_chk_shape_params(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        raise RuntimeError("Malformed argument list")
    else:
        p = head(ps)
        if ((symbolp(p) and (al_bool((p is None)) is None)) or (pairp(p) and symbolp(head(p)))):
            return xa_chk_shape_params(tail(ps))
        else:
            raise RuntimeError("Malformed argument list")

# Validates that a `lambda`/`bind`/`mv-let` parameter list contains only non-nil symbols or 2-element `(sym Type)` pairs without `!` unique types.
def xa_chk_shape_lam_bind_params(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        raise RuntimeError("Malformed argument list")
    else:
        p = head(ps)
        if (symbolp(p) and (al_bool((p is None)) is None)):
            return xa_chk_shape_lam_bind_params(tail(ps))
        elif (pairp(p) and
            al_equal(xa_chk_plen(p, 0), 2) and
            symbolp(head(p)) and
            (al_bool((head(p) is None)) is None)):
            if al_truthy(xa_type_is_unique_p(nth(1, p))):
                raise RuntimeError("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
            else:
                _b = xa_bor_chk_lambda_param(nth(1, p))
                return xa_chk_shape_lam_bind_params(tail(ps))
        else:
            raise RuntimeError("Malformed argument list")

# Validates `case` clause syntax, rejecting improper datum lists and duplicate `else`/`t` default arms.
def xa_chk_shape_case_cls(cls, seen):
    if (cls is None):
        return True
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            raise RuntimeError("Malformed case clauses")
        elif (xa_chk_plen(cl, 0) < 1):
            raise RuntimeError("Malformed case clauses")
        elif (pairp(head(cl)) and (xa_chk_plen(head(cl), 0) < 0)):
            raise RuntimeError("Malformed case datum list")
        elif al_truthy(xa_case_is_def_head_p(head(cl))):
            if al_truthy(seen):
                raise RuntimeError("Duplicate else clause in case")
            else:
                return xa_chk_shape_case_cls(tail(cls), True)
        else:
            return xa_chk_shape_case_cls(tail(cls), seen)

# Validates that every `cond` clause is a non-empty proper list.
def xa_chk_shape_cond_cls(cls):
    if (cls is None):
        return True
    else:
        cl = head(cls)
        if (cl is None):
            raise RuntimeError("Empty cond clause")
        elif (xa_chk_plen(cl, 0) < 1):
            raise RuntimeError("Malformed cond clauses")
        else:
            return xa_chk_shape_cond_cls(tail(cls))

# Validates that every `match` clause is a non-empty proper list.
def xa_chk_shape_match_cls(cls):
    if (cls is None):
        return True
    else:
        cl = head(cls)
        if (xa_chk_plen(cl, 0) < 1):
            raise RuntimeError("Malformed match clauses")
        else:
            return xa_chk_shape_match_cls(tail(cls))

# Second half of special-form shape validation covering `case`, `cond`, `defvar`, `match`, `def*`,
# `return-val`, `future`, and `->>`.
def xa_chk_shape_form_b(hn, args, n):
    if al_equal(hn, "case"):
        if (n < 1):
            raise RuntimeError("case requires a key expression")
        else:
            return xa_chk_shape_case_cls(tail(args), None)
    elif al_equal(hn, "cond"):
        return xa_chk_shape_cond_cls(args)
    elif al_equal(hn, "defvar"):
        if (al_equal(n, 2) and symbolp(head(args)) and (al_bool((head(args) is None)) is None)):
            return True
        else:
            raise RuntimeError("defvar requires name and value")
    elif al_equal(hn, "match"):
        if (n < 1):
            raise RuntimeError("match requires a scrutinee expression")
        else:
            return xa_chk_shape_match_cls(tail(args))
    elif al_equal(hn, "recv-match"):
        if (n < 1):
            raise RuntimeError("recv-match: expected at least one clause")
        else:
            return xa_chk_shape_match_cls(args)
    elif (al_equal(hn, "def") or
        al_equal(hn, "defun") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun-local")):
        if ((n >= 3) and symbolp(head(args)) and (al_bool((head(args) is None)) is None)):
            return xa_chk_shape_params(nth(1, args))
        elif ((n >= 3) and
            pairp(head(args)) and
            al_truthy(xa_proper_list_p(head(args))) and
            symbolp(head(head(args))) and
            (al_bool((head(head(args)) is None)) is None)):
            hi = xa_parse_fn_hdr(head(args), "Function error")
            _rl = xa_vecn_chk_sig_roles(hi, args)
            return xa_chk_shape_params(nth(1, args))
        else:
            raise RuntimeError("defun requires name, params, and body")
    elif al_equal(hn, "return-val"):
        if (n > 1):
            raise RuntimeError("return-val expects at most 1 arg")
        else:
            return True
    elif al_equal(hn, "future"):
        if al_equal(n, 1):
            return True
        else:
            raise RuntimeError("future expects 1 arg")
    elif al_equal(hn, "->>"):
        if (n < 1):
            raise RuntimeError("Syntax error: ->> requires at least 1 argument")
        else:
            return xa_chk_shape_thread_steps(tail(args))
    else:
        return True

# Reports whether a lambda return type (or any slot of `(values ...)`) contains an unsupported `!` uniqueness annotation;
# a dotted `(values i64 . str)` tail is no slot, so it is left to type validation's clean error.
def xa_lam_ret_has_uniq_list_p(xs):
    if (not pairp(xs)):
        return None
    elif al_truthy(xa_type_is_unique_p(head(xs))):
        return True
    else:
        return xa_lam_ret_has_uniq_list_p(tail(xs))

# Reports whether a lambda `-> RetType` annotation uses `!` uniqueness (including inside `(values ...)`).
def xa_lam_ret_has_uniq_p(rt):
    if al_truthy(xa_type_is_unique_p(rt)):
        return True
    elif (pairp(rt) and
        symbolp(head(rt)) and
        al_equal(string_downcase(str(head(rt))), "values") and
        pairp(tail(rt))):
        return xa_lam_ret_has_uniq_list_p(tail(rt))
    else:
        return None

# First half of special-form shape validation covering `if`, `let*`, quote/quasiquote forms, `setq`,
# `while`, `lambda`, and `mv-let`.
def xa_chk_shape_form_a(hn, args, n):
    if al_equal(hn, "if"):
        if ((n < 2) or (n > 3)):
            raise RuntimeError("Malformed if")
        else:
            return True
    elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")):
        if (n < 2):
            raise RuntimeError(("Malformed " + hn))
        else:
            return xa_chk_shape_let_bnds(head(args), hn)
    elif al_equal(hn, "quote"):
        if al_equal(n, 1):
            return True
        else:
            raise RuntimeError("quote expects 1 arg")
    elif al_equal(hn, "quasiquote"):
        if al_equal(n, 1):
            return True
        else:
            raise RuntimeError("quasiquote expects 1 arg")
    elif al_equal(hn, "unquote"):
        if al_equal(n, 1):
            return True
        else:
            raise RuntimeError("unquote expects 1 arg")
    elif al_equal(hn, "unquote-splicing"):
        if al_equal(n, 1):
            return True
        else:
            raise RuntimeError("unquote-splicing expects 1 arg")
    elif al_equal(hn, "setq"):
        if (al_equal(n, 2) is None):
            raise RuntimeError("Malformed setq")
        elif (symbolp(head(args)) and (al_bool((head(args) is None)) is None)):
            return True
        else:
            raise RuntimeError(("setq target must be symbol: " + format_sexp(head(args))))
    elif al_equal(hn, "while"):
        if (n < 1):
            raise RuntimeError("Malformed while")
        else:
            return True
    elif al_equal(hn, "lambda"):
        if (n < 2):
            raise RuntimeError("lambda requires params and body")
        elif (pairp(tail(args)) and symbolp(nth(1, args)) and al_equal(str(nth(1, args)), "->") and (n < 4)):
            raise RuntimeError("Malformed lambda: -> return type requires a body")
        elif (pairp(tail(args)) and
            symbolp(nth(1, args)) and
            al_equal(str(nth(1, args)), "->") and
            al_truthy(xa_lam_ret_has_uniq_p(nth(2, args)))):
            raise RuntimeError("Type error: uniqueness annotation ! is not supported in lambda return type")
        else:
            return xa_chk_shape_lam_bind_params(xa_ref_lam_strip_preds(head(args)))
    elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
        if (n < 3):
            raise RuntimeError("mv-let requires vars, producer, and body")
        else:
            return xa_chk_shape_lam_bind_params(head(args))
    else:
        return xa_chk_shape_form_b(hn, args, n)

# Enforces proper argument list and arity/shape invariants for all recognized special forms before expansion.
def xa_chk_shape_form(hn, args):
    if al_truthy(xa_chk_shape_special_p(hn)):
        n = xa_chk_plen(args, 0)
        if (n < 0):
            raise RuntimeError(("Malformed " + (hn + ": improper argument list")))
        else:
            return xa_chk_shape_form_a(hn, args, n)
    else:
        return True

# Runs shape, duplicate-binder, and internal-op checks on a compound user form before macro expansion.
def xa_chk_internal_form(hd, hn, args, istop, rem, allow_stash):
    _shape = xa_chk_shape_form(hn, args)
    if al_equal(hn, "quote"):
        return xa_check_internal_loop(rem, allow_stash)
    elif al_equal(hn, "__xa_vec_lit"):
        if (xa_chk_plen(args, 0) < 0):
            raise RuntimeError("Malformed vector literal: improper argument list")
        else:
            return xa_check_internal_loop(rem, allow_stash)
    else:
        _dup = xa_chk_dup_form(hn, args)
        return xa_chk_internal_form_b(hd, hn, args, istop, rem, allow_stash)

# Pushes each element of a quasiquoted vector's element list onto a `(expr . depth)` worklist.
def xa_chk_push_qq_list(xs, d, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xa_chk_push_qq_list(tail(xs), d, cons(cons(head(xs), d), stk))
    else:
        return cons(cons(xs, d), stk)

# Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto the top-level-tagged
# check stack.
def xa_chk_push_qq_unq(stk, out):
    if (stk is None):
        return out
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        d = tail(it)
        if (pairp(e) is None):
            return xa_chk_push_qq_unq(rem, out)
        else:
            hd = head(e)
            tl = tail(e)
            if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
                return xa_chk_push_qq_unq(xa_chk_push_qq_list(tl, d, rem), out)
            elif (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "unquote") or
                    al_equal(string_downcase(str(hd)), "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_equal(d, 0):
                    return xa_chk_push_qq_unq(rem, cons(cons(head(tl), None), out))
                else:
                    return xa_chk_push_qq_unq(cons(cons(head(tl), (d - 1)), rem), out)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tl) and
                (tail(tl) is None)):
                return xa_chk_push_qq_unq(cons(cons(head(tl), (d + 1)), rem), out)
            else:
                return xa_chk_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), out)

# Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto a flat symbol-check stack.
def xa_chk_push_qq_unq_raw(stk, out):
    if (stk is None):
        return out
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        d = tail(it)
        if (pairp(e) is None):
            return xa_chk_push_qq_unq_raw(rem, out)
        else:
            hd = head(e)
            tl = tail(e)
            if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
                return xa_chk_push_qq_unq_raw(xa_chk_push_qq_list(tl, d, rem), out)
            elif (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "unquote") or
                    al_equal(string_downcase(str(hd)), "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_equal(d, 0):
                    return xa_chk_push_qq_unq_raw(rem, cons(head(tl), out))
                else:
                    return xa_chk_push_qq_unq_raw(cons(cons(head(tl), (d - 1)), rem), out)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tl) and
                (tail(tl) is None)):
                return xa_chk_push_qq_unq_raw(cons(cons(head(tl), (d + 1)), rem), out)
            else:
                return xa_chk_push_qq_unq_raw(cons(cons(hd, d), cons(cons(tl, d), rem)), out)

# Validates `defmacro` parameter lists (including dotted rest params) against forbidden internal compiler names.
def xa_chk_defmacro_params_bad(ps):
    if (ps is None):
        return True
    elif symbolp(ps):
        if al_truthy(xa_chk_bad_bind_p(str(ps), None)):
            raise RuntimeError(("Forbidden internal compiler op in user code: " + str(ps)))
        else:
            return True
    elif pairp(ps):
        p = head(ps)
        _ok = (
            raise_err(("Forbidden internal compiler op in user code: " + str(p)))
            if (symbolp(p) and al_truthy(xa_chk_bad_bind_p(str(p), None)))
            else True
        )
        return xa_chk_defmacro_params_bad(tail(ps))
    else:
        return True

# Dispatches per-special-form traversal rules for the pre-expansion internal-op security and hygiene check; a top-level
# `module` body is walked as top-level forms (as in the frontend scan), so its definitions get definition rules.
def xa_chk_internal_form_b(hd, hn, args, istop, rem, allow_stash):
    if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
        return xa_check_internal_loop(rem, allow_stash)
    elif al_equal(hn, "quasiquote"):
        if (pairp(args) and (tail(args) is None)):
            return xa_check_internal_loop(xa_chk_push_qq_unq([cons(head(args), 0)], rem), allow_stash)
        else:
            return xa_check_internal_loop(rem, allow_stash)
    elif (al_truthy(istop) and al_equal(hn, "defmacro")):
        if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
            _mok = (
                raise_err(("Forbidden internal compiler op in user code: " + str(head(args))))
                if (symbolp(head(args)) and al_truthy(xa_chk_bad_bind_p(str(head(args)), None)))
                else True
            )
            _pok = xa_chk_defmacro_params_bad(nth(1, args))
            return xa_check_internal_loop(xa_chk_push_exprs(tail(tail(args)), None, rem), allow_stash)
        else:
            return xa_check_internal_loop(rem, allow_stash)
    elif al_truthy(xa_chk_bad_op_head_opts(hn, allow_stash)):
        raise RuntimeError(("Forbidden internal compiler op in user code: " + str(hd)))
    elif (al_truthy(istop) and al_equal(hn, "trait")):
        return xa_check_internal_loop(xa_chk_trait_args(args, rem), allow_stash)
    elif (al_truthy(istop) and al_equal(hn, "impl")):
        if pairp(args):
            _dok = xa_chk_decl_loop([head(args)])
            return xa_check_internal_loop(xa_chk_push_exprs(tail(args), True, rem), allow_stash)
        else:
            return xa_check_internal_loop(rem, allow_stash)
    elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")):
        if pairp(args):
            return xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, xa_chk_let_bnds(head(args), rem)), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif al_equal(hn, "cond"):
        return xa_check_internal_loop(xa_chk_cond_cls(args, rem), allow_stash)
    elif al_equal(hn, "case"):
        if pairp(args):
            return xa_check_internal_loop(cons(cons(head(args), None), xa_chk_case_cls(tail(args), rem)), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif al_equal(hn, "match"):
        if pairp(args):
            return xa_check_internal_loop(cons(cons(head(args), None), xa_chk_match_cls(tail(args), rem)), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif al_equal(hn, "recv-match"):
        return xa_check_internal_loop(xa_chk_recv_cls(args, rem), allow_stash)
    elif al_equal(hn, "lambda"):
        if pairp(args):
            _pok = xa_chk_typed_params(head(args))
            lh = xa_parse_lambda_hdr(args)
            _rok = (xa_chk_decl_loop([nth(3, lh)]) if al_truthy(nth(2, lh)) else True)
            return xa_check_internal_loop(xa_chk_push_exprs(nth(4, lh), None, rem), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
        if pairp(args):
            _pok = xa_chk_typed_params(head(args))
            return xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, rem), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif (al_equal(hn, "setq") or al_equal(hn, "defvar")):
        if pairp(args):
            vn = head(args)
            if symbolp(vn):
                if al_truthy(xa_chk_bad_bind_p(str(vn), al_equal(hn, "setq"))):
                    raise RuntimeError(("Forbidden internal compiler op in user code: " + str(vn)))
                else:
                    return xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, rem), allow_stash)
            else:
                return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif (al_truthy(istop) and
        (al_equal(hn, "defun") or
            al_equal(hn, "def") or
            al_equal(hn, "def-") or
            al_equal(hn, "defun-local"))):
        fn = (xa_def_hdr_name(head(args)) if pairp(args) else None)
        if ((not (fn is None)) and pairp(tail(args)) and al_truthy(xa_chk_param_list_p(nth(1, args)))):
            _fnok = (
                raise_err(("Forbidden internal compiler op in user code: " + str(fn)))
                if al_truthy(xa_chk_bad_bind_p(str(fn), None))
                else True
            )
            _hdok = (xa_chk_decl_loop([head(args)]) if pairp(head(args)) else True)
            _pok = xa_chk_typed_params(nth(1, args))
            rest = tail(tail(args))
            if al_truthy(xa_defun_has_ret_p(rest)):
                _rok = xa_chk_decl_loop([nth(1, rest)])
                return xa_check_internal_loop(xa_chk_push_exprs(tail(tail(rest)), None, rem), allow_stash)
            else:
                return xa_check_internal_loop(xa_chk_push_exprs(rest, None, rem), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif (al_truthy(istop) and
        (al_equal(hn, "defstruct") or
            al_equal(hn, "struct") or
            al_equal(hn, "data") or
            al_equal(hn, "type"))):
        _dok = xa_chk_decl_loop(xa_chk_push_list(xa_nt_decl_args(hn, args), None))
        return xa_check_internal_loop(rem, allow_stash)
    elif (al_truthy(istop) and al_equal(hn, "export")):
        return xa_check_internal_loop(xa_chk_syms_or_exprs(args, None, rem), allow_stash)
    elif (al_truthy(istop) and (al_equal(hn, "extern-c") or al_equal(hn, "export-c"))):
        _dok = xa_chk_decl_loop(xa_chk_push_list(args, None))
        return xa_check_internal_loop(rem, allow_stash)
    elif (al_truthy(istop) and
        al_equal(hn, "module") and
        pairp(args) and
        al_truthy(xa_proper_list_p(args))):
        return xa_check_internal_loop(cons(cons(head(args), None), xa_chk_push_exprs(tail(args), True, rem)), allow_stash)
    else:
        return xa_check_internal_loop(xa_chk_push_proper_exprs(args, None, rem), allow_stash)

# Explicit-stack driver checking all user forms for malformed special forms, duplicate binders, and
# forbidden `__xa_*` ops.
def xa_check_internal_loop(stk, allow_stash):
    if (stk is None):
        return True
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        istop = tail(top)
        if symbolp(expr):
            sn = str(expr)
            if al_truthy(xa_chk_bad_val_sym_p(sn)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + sn))
            else:
                return xa_check_internal_loop(rem, allow_stash)
        elif (pairp(expr) is None):
            return xa_check_internal_loop(rem, allow_stash)
        else:
            hd = head(expr)
            if symbolp(hd):
                return xa_chk_internal_form(hd, string_downcase(str(hd)), tail(expr), istop, rem, allow_stash)
            else:
                return xa_check_internal_loop(xa_chk_push_proper_exprs(expr, None, rem), allow_stash)

# Preflight gate ensuring forms contain no malformed special forms, duplicate binders, or internal ops
# (optionally allowing host stash ops in trusted evaluator builds).
def xa_check_no_internal_ops_opts(forms, allow_stash):
    return xa_check_internal_loop(xa_chk_push_exprs(forms, True, None), allow_stash)

# Preflight gate ensuring raw user code contains no malformed special forms, duplicate binders, or internal
# `__xa_*` ops.
def xa_check_no_internal_ops(forms):
    return xa_check_no_internal_ops_opts(forms, None)

# Lightweight explicit-stack scan rejecting forbidden `__xa_*` symbols without re-running full special-form
# shape checks.
def xa_chk_int_syms_loop(stk, allow_stash):
    if (stk is None):
        return True
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            sn = str(e)
            if al_truthy(xa_chk_bad_val_sym_p(sn)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + sn))
            else:
                return xa_chk_int_syms_loop(rem, allow_stash)
        elif (pairp(e) is None):
            return xa_chk_int_syms_loop(rem, allow_stash)
        else:
            hd = head(e)
            tl = tail(e)
            if symbolp(hd):
                hn = string_downcase(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_chk_int_syms_loop(rem, allow_stash)
                elif al_equal(hn, "quasiquote"):
                    if (pairp(tl) and (tail(tl) is None)):
                        return xa_chk_int_syms_loop(xa_chk_push_qq_unq_raw([cons(head(tl), 0)], rem), allow_stash)
                    else:
                        return xa_chk_int_syms_loop(rem, allow_stash)
                elif al_truthy(xa_chk_bad_op_head_opts(hn, allow_stash)):
                    raise RuntimeError(("Forbidden internal compiler op in user code: " + str(hd)))
                else:
                    return xa_chk_int_syms_loop(xa_chk_push_list(xa_nt_decl_args(hn, tl), rem), allow_stash)
            else:
                return xa_chk_int_syms_loop(xa_chk_push_list(e, rem), allow_stash)

# Post-module/macro guard ensuring expanded code introduces no forbidden `__xa_*` references
# (optionally allowing host stash ops in trusted evaluator builds).
def xa_check_no_internal_syms_only_opts(forms, allow_stash):
    return xa_chk_int_syms_loop(xa_chk_push_list(forms, None), allow_stash)

# Post-module/macro guard ensuring expanded code introduces no forbidden user-facing `__xa_*` symbol references.
def xa_check_no_internal_syms_only(forms):
    return xa_check_no_internal_syms_only_opts(forms, None)

# Recognizes reserved `xa-std-*`, `xa-pvec-*`, and `__xa_*` internal names that sandboxed code may not redefine.
def xa_sb_std_or_int_name_p(s):
    low = string_downcase(s)
    return (
        (al_bool((al_len(low) >= 7)) and al_equal(al_sub(low, 0, 7), "xa-std-")) or
        (
            (al_bool((al_len(low) >= 8)) and al_equal(al_sub(low, 0, 8), "xa-pvec-")) or
            (al_bool((al_len(low) >= 5)) and al_equal(al_sub(low, 0, 5), "__xa_"))
        )
    )

# Sandbox preflight rejecting top-level definitions that attempt to shadow `xa-std-*` or `__xa_*` names.
def xa_sb_check_no_std_redef(forms):
    if (forms is None):
        return True
    else:
        f0 = head(forms)
        f = (
            nth(2, f0)
            if (pairp(f0) and al_equal(head(f0), sym("__xa_mod_top")) and pairp(tail(tail(f0))))
            else f0
        )
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "defun") or
                al_equal(hn, "defun-local") or
                al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defvar")):
                nm = (xa_def_hdr_name(nth(1, f)) if pairp(tail(f)) else None)
                if ((not (nm is None)) and al_truthy(xa_sb_std_or_int_name_p(str(nm)))):
                    raise RuntimeError("Sandbox forbids redefining stdlib/internal functions")
                else:
                    return xa_sb_check_no_std_redef(tail(forms))
            else:
                return xa_sb_check_no_std_redef(tail(forms))
        else:
            return xa_sb_check_no_std_redef(tail(forms))

# Verifies a list is proper and bounded by `lim` elements under sandbox AST resource limits.
def xa_sb_check_proper_list(xs, lim):
    if (xs is None):
        return True
    elif (lim <= 0):
        raise RuntimeError("Sandbox quoted literal too large")
    elif pairp(xs):
        return xa_sb_check_proper_list(tail(xs), (lim - 1))
    else:
        raise RuntimeError("Sandbox improper list in code position")

# Explicit-stack quota checker bounding quoted-datum size (<=4096 conses) and nesting depth (<=128) in sandbox mode.
def xa_sb_check_quoted_loop(qstk, qcnt):
    if (qcnt > 4096):
        raise RuntimeError("Sandbox quoted literal too large")
    elif (qstk is None):
        return qcnt
    else:
        top = head(qstk)
        rem = tail(qstk)
        val = head(top)
        d = tail(top)
        if (d > 128):
            raise RuntimeError("Sandbox AST depth limit exceeded")
        elif pairp(val):
            s1 = cons(cons(tail(val), d), rem)
            return xa_sb_check_quoted_loop(cons(cons(head(val), (d + 1)), s1), (qcnt + 1))
        else:
            return xa_sb_check_quoted_loop(rem, qcnt)

# Validates a quoted literal against sandbox depth/size caps and charges its nodes to the 32,768 total AST budget.
def xa_sb_check_quoted(datum, depth, nodes):
    qcnt = xa_sb_check_quoted_loop([cons(datum, depth)], 0)
    nn = (nodes + (qcnt + 1))
    if (nn > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    else:
        return nn

# Walks a quasiquoted `__xa_vec_lit` element list under sandbox quotas, queueing depth-0 `,@` splices as code
# and other elements individually without treating tail sublists as dotted unquote/quasiquote forms.
def xa_sb_check_qq_vec(xs, d, qqd, qstk, astk, nodes, qcnt):
    if (qcnt > 4096):
        raise RuntimeError("Sandbox quoted literal too large")
    elif (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (xs is None):
        return xa_sb_check_qq_loop(qstk, astk, nodes, qcnt)
    elif (pairp(xs) is None):
        raise RuntimeError("Malformed vector literal")
    else:
        el = head(xs)
        rest = tail(xs)
        if (al_equal(qqd, 0) and
            pairp(el) and
            symbolp(head(el)) and
            al_equal(string_downcase(str(head(el))), "unquote-splicing")):
            if (xa_qq_one_arg_p(tail(el)) is None):
                raise RuntimeError("Sandbox improper list in code position")
            else:
                return xa_sb_check_qq_vec(rest, d, qqd, qstk, cons(cons(nth(1, el), (d + 1)), astk), (nodes + 2), (qcnt + 1))
        else:
            return xa_sb_check_qq_vec(rest, d, qqd, cons([el, (d + 1), qqd], qstk), astk, (nodes + 1), (qcnt + 1))

# Sandbox AST quota validator for `quasiquote` templates that bounds literal nodes while queueing depth-0 unquotes.
def xa_sb_check_qq_loop(qstk, astk, nodes, qcnt):
    if (qcnt > 4096):
        raise RuntimeError("Sandbox quoted literal too large")
    elif (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (qstk is None):
        return cons(astk, nodes)
    else:
        top = head(qstk)
        rem = tail(qstk)
        val = nth(0, top)
        d = nth(1, top)
        qqd = nth(2, top)
        if (d > 128):
            raise RuntimeError("Sandbox AST depth limit exceeded")
        elif (pairp(val) is None):
            return xa_sb_check_qq_loop(rem, astk, (nodes + 1), qcnt)
        else:
            hd = head(val)
            tl = tail(val)
            if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
                return xa_sb_check_qq_vec(tl, d, qqd, rem, astk, (nodes + 1), (qcnt + 1))
            elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "unquote")):
                if (xa_qq_one_arg_p(tl) is None):
                    raise RuntimeError("Sandbox improper list in code position")
                elif al_equal(qqd, 0):
                    return xa_sb_check_qq_loop(rem, cons(cons(head(tl), (d + 1)), astk), (nodes + 2), qcnt)
                else:
                    return xa_sb_check_qq_loop(cons([head(tl), (d + 1), (qqd - 1)], rem), astk, (nodes + 1), (qcnt + 1))
            elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "unquote-splicing")):
                if (xa_qq_one_arg_p(tl) is None):
                    raise RuntimeError("Sandbox improper list in code position")
                elif al_equal(qqd, 0):
                    raise RuntimeError("unquote-splicing (,@) only valid inside list quasiquote")
                else:
                    return xa_sb_check_qq_loop(cons([head(tl), (d + 1), (qqd - 1)], rem), astk, (nodes + 1), (qcnt + 1))
            elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "quasiquote")):
                if (xa_qq_one_arg_p(tl) is None):
                    raise RuntimeError("Sandbox improper list in code position")
                else:
                    return xa_sb_check_qq_loop(cons([head(tl), (d + 1), (qqd + 1)], rem), astk, (nodes + 1), (qcnt + 1))
            elif (al_equal(qqd, 0) and
                pairp(hd) and
                symbolp(head(hd)) and
                al_equal(string_downcase(str(head(hd))), "unquote-splicing")):
                if (xa_qq_one_arg_p(tail(hd)) is None):
                    raise RuntimeError("Sandbox improper list in code position")
                else:
                    return xa_sb_check_qq_loop(cons([tl, d, 0], rem), cons(cons(nth(1, hd), (d + 1)), astk), (nodes + 2), (qcnt + 1))
            else:
                s1 = cons([tl, d, qqd], rem)
                return xa_sb_check_qq_loop(cons([hd, (d + 1), qqd], s1), astk, (nodes + 1), (qcnt + 1))

# Pushes a proper list's elements onto the sandbox AST check stack while enforcing the 32,768-node budget.
def xa_sb_push_list_checked(xs, depth, stk, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (xs is None):
        return cons(stk, nodes)
    elif (pairp(xs) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        return xa_sb_push_list_checked(tail(xs), depth, cons(cons(head(xs), depth), stk), (nodes + 1))

# Validates type/struct declaration subtrees against sandbox proper-list, depth (<=128), and total node limits.
def xa_sb_check_decl_loop(dstk, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (dstk is None):
        return nodes
    else:
        top = head(dstk)
        rem = tail(dstk)
        node = head(top)
        d = tail(top)
        if (d > 128):
            raise RuntimeError("Sandbox AST depth limit exceeded")
        elif (pairp(node) is None):
            return xa_sb_check_decl_loop(rem, (nodes + 1))
        else:
            pr = xa_sb_push_list_checked(node, (d + 1), rem, (nodes + 1))
            return xa_sb_check_decl_loop(head(pr), tail(pr))

# Validates `let`/`let*` bindings and optional type annotations under sandbox AST depth and node caps.
def xa_sb_check_let_bnds(bnds, depth, stk, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (bnds is None):
        return cons(stk, nodes)
    elif (pairp(bnds) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (pairp(tail(b)) is None) or (not (tail(tail(b)) is None))):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            lhs = head(b)
            rhs = nth(1, b)
            if symbolp(lhs):
                return xa_sb_check_let_bnds(tail(bnds), depth, cons(cons(rhs, (depth + 2)), stk), (nodes + 2))
            elif (pairp(lhs) and symbolp(head(lhs)) and pairp(tail(lhs)) and (tail(tail(lhs)) is None)):
                nn = xa_sb_check_decl_loop([cons(nth(1, lhs), (depth + 2))], (nodes + 2))
                return xa_sb_check_let_bnds(tail(bnds), depth, cons(cons(rhs, (depth + 2)), stk), nn)
            else:
                raise RuntimeError("Sandbox improper list in code position")

# Validates `cond` clause shapes and charges their subexpressions to the sandbox AST node budget.
def xa_sb_check_cond_cls(cls, depth, stk, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (cls is None):
        return cons(stk, nodes)
    elif (pairp(cls) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            pr = xa_sb_push_list_checked(cl, (depth + 2), stk, (nodes + 1))
            return xa_sb_check_cond_cls(tail(cls), depth, head(pr), tail(pr))

# Validates `case` key datums as quoted literals and queues clause bodies under sandbox AST caps.
def xa_sb_check_case_cls(cls, depth, stk, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (cls is None):
        return cons(stk, nodes)
    elif (pairp(cls) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            nn = xa_sb_check_quoted(head(cl), (depth + 2), (nodes + 1))
            pr = xa_sb_push_list_checked(tail(cl), (depth + 2), stk, nn)
            return xa_sb_check_case_cls(tail(cls), depth, head(pr), tail(pr))

# Pushes pattern constructor arguments onto the sandbox pattern-complexity stack while counting `or` arity.
def xa_sb_push_pat_args(xs, depth, ordepth, pstk, nodes, arms):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (xs is None):
        return [pstk, nodes, arms]
    elif (pairp(xs) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        return xa_sb_push_pat_args(tail(xs), depth, ordepth, cons([head(xs), depth, ordepth], pstk), (nodes + 1), (arms + 1))

# Enforces sandbox limits on match patterns: depth <=128, `or` arity <=16, `or` nesting <=4, and Cartesian
# product <=64.
def xa_sb_check_pat_loop(pstk, nodes, orprod):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (pstk is None):
        return cons(nodes, orprod)
    else:
        top = head(pstk)
        rem = tail(pstk)
        pat = nth(0, top)
        d = nth(1, top)
        od = nth(2, top)
        if (d > 128):
            raise RuntimeError("Sandbox AST depth limit exceeded")
        elif (pairp(pat) is None):
            return xa_sb_check_pat_loop(rem, (nodes + 1), orprod)
        else:
            hd = head(pat)
            if symbolp(hd):
                hn = string_downcase(str(hd))
                if al_equal(hn, "quote"):
                    if ((pairp(tail(pat)) is None) or (not (tail(tail(pat)) is None))):
                        raise RuntimeError("Sandbox improper list in code position")
                    else:
                        nn = xa_sb_check_quoted(nth(1, pat), (d + 1), (nodes + 1))
                        return xa_sb_check_pat_loop(rem, nn, orprod)
                elif al_equal(hn, "__xa_vec_lit"):
                    _ok = xa_sb_check_proper_list(tail(pat), 4096)
                    nn = xa_sb_check_quoted(tail(pat), (d + 1), (nodes + 1))
                    return xa_sb_check_pat_loop(rem, nn, orprod)
                elif al_equal(hn, "or"):
                    nod = (od + 1)
                    pr = xa_sb_push_pat_args(tail(pat), (d + 1), nod, rem, (nodes + 1), 0)
                    arms = nth(2, pr)
                    mult = (arms if (arms > 1) else 1)
                    nprod = (orprod * mult)
                    if ((arms > 16) or (nod > 4) or (nprod > 64)):
                        raise RuntimeError("Sandbox match complexity limit exceeded: pattern or-expansion limit exceeded")
                    else:
                        return xa_sb_check_pat_loop(head(pr), nth(1, pr), nprod)
                else:
                    pr = xa_sb_push_pat_args(tail(pat), (d + 1), od, rem, (nodes + 1), 0)
                    return xa_sb_check_pat_loop(head(pr), nth(1, pr), orprod)
            else:
                pr = xa_sb_push_pat_args(pat, (d + 1), od, rem, (nodes + 1), 0)
                return xa_sb_check_pat_loop(head(pr), nth(1, pr), orprod)

# Validates all `match` clauses under sandbox pattern-expansion (total product <=256) and AST node caps.
def xa_sb_check_match_cls(cls, depth, stk, nodes, ormult):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (cls is None):
        return [stk, nodes, ormult]
    elif (pairp(cls) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            ppr = xa_sb_check_pat_loop([[head(cl), (depth + 2), 0]], (nodes + 1), 1)
            nn = head(ppr)
            nm = ((ormult + tail(ppr)) if (tail(ppr) > 1) else ormult)
            if (nm > 256):
                raise RuntimeError("Sandbox match complexity limit exceeded")
            else:
                pr = xa_sb_push_list_checked(tail(cl), (depth + 2), stk, nn)
                return xa_sb_check_match_cls(tail(cls), depth, head(pr), tail(pr), nm)

# Validates `recv-match` patterns, `:when` guards, bodies, and `:after` arms under sandbox complexity limits.
def xa_sb_check_recv_cls(cls, depth, stk, nodes, ormult):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (cls is None):
        return [stk, nodes, ormult]
    elif (pairp(cls) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            pat = head(cl)
            if (pairp(pat) and symbolp(head(pat)) and al_equal(string_downcase(str(head(pat))), ":after")):
                pr1 = xa_sb_push_list_checked(tail(pat), (depth + 2), stk, (nodes + 1))
                pr2 = xa_sb_push_list_checked(tail(cl), (depth + 2), head(pr1), tail(pr1))
                return xa_sb_check_recv_cls(tail(cls), depth, head(pr2), tail(pr2), ormult)
            else:
                ppr = xa_sb_check_pat_loop([[pat, (depth + 2), 0]], (nodes + 1), 1)
                nn = head(ppr)
                nm = ((ormult + tail(ppr)) if (tail(ppr) > 1) else ormult)
                if (nm > 256):
                    raise RuntimeError("Sandbox match complexity limit exceeded")
                else:
                    rest = tail(cl)
                    exprs = (
                        tail(rest)
                        if (pairp(rest) and symbolp(head(rest)) and al_equal(string_downcase(str(head(rest))), ":when"))
                        else rest
                    )
                    pr = xa_sb_push_list_checked(exprs, (depth + 2), stk, nn)
                    return xa_sb_check_recv_cls(tail(cls), depth, head(pr), tail(pr), nm)

# Validates typed `lambda`/`bind`/`mv-let` binders (bare symbols or 2-element `(sym Type)` pairs) under sandbox AST limits.
def xa_sb_check_lam_params(ps, depth, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (ps is None):
        return nodes
    elif (pairp(ps) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        p = head(ps)
        if symbolp(p):
            return xa_sb_check_lam_params(tail(ps), depth, (nodes + 1))
        elif (pairp(p) and symbolp(head(p)) and pairp(tail(p)) and (tail(tail(p)) is None)):
            nn = xa_sb_check_decl_loop([cons(nth(1, p), (depth + 2))], (nodes + 1))
            return xa_sb_check_lam_params(tail(ps), depth, nn)
        else:
            raise RuntimeError("Sandbox improper list in code position")

# Validates typed `defun` parameters (including optional type expressions and refinement predicates) under
# sandbox caps.
def xa_sb_check_typed_params(ps, depth, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (ps is None):
        return nodes
    elif (pairp(ps) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        p = head(ps)
        if symbolp(p):
            return xa_sb_check_typed_params(tail(ps), depth, (nodes + 1))
        elif (pairp(p) and symbolp(head(p)) and pairp(tail(p))):
            if (tail(tail(p)) is None):
                nn = xa_sb_check_decl_loop([cons(nth(1, p), (depth + 2))], (nodes + 1))
                return xa_sb_check_typed_params(tail(ps), depth, nn)
            elif (tail(tail(tail(p))) is None):
                nn = xa_sb_check_decl_loop([cons(nth(1, p), (depth + 2))], (nodes + 1))
                nn2 = xa_sb_ast_loop([cons(nth(2, p), (depth + 2))], nn, 0)
                return xa_sb_check_typed_params(tail(ps), depth, nn2)
            else:
                raise RuntimeError("Sandbox improper list in code position")
        else:
            raise RuntimeError("Sandbox improper list in code position")

# Ensures sandboxed `data` declarations do not define ADT variants shadowing `xa-std-*` or `__xa_*` names.
def xa_sb_check_data_vars(vs):
    if (vs is None):
        return True
    elif (pairp(vs) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        v = head(vs)
        vn = (str(v) if symbolp(v) else (str(head(v)) if (pairp(v) and symbolp(head(v))) else ""))
        if ((al_len(vn) > 0) and al_truthy(xa_sb_std_or_int_name_p(vn))):
            raise RuntimeError("Sandbox forbids redefining stdlib/internal functions")
        else:
            return xa_sb_check_data_vars(tail(vs))

# Per-special-form sandbox AST validator checking proper-list shapes, stdlib redefinition bans, and complexity caps.
def xa_sb_ast_form(hd, hn, args, depth, rem, nodes, ormult):
    if al_equal(hn, "quote"):
        if ((pairp(args) is None) or (not (tail(args) is None))):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            nn = xa_sb_check_quoted(head(args), (depth + 1), nodes)
            return xa_sb_ast_loop(rem, nn, ormult)
    elif al_equal(hn, "quasiquote"):
        if ((pairp(args) is None) or (not (tail(args) is None))):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            qpr = xa_sb_check_qq_loop([[head(args), (depth + 1), 0]], rem, (nodes + 1), 0)
            return xa_sb_ast_loop(head(qpr), tail(qpr), ormult)
    elif al_equal(hn, "__xa_vec_lit"):
        _ok = xa_sb_check_proper_list(args, 4096)
        nn = xa_sb_check_quoted(args, (depth + 1), nodes)
        return xa_sb_ast_loop(rem, nn, ormult)
    elif (al_equal(hn, "let") or al_equal(hn, "let*")):
        if (pairp(args) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            bpr = xa_sb_check_let_bnds(head(args), depth, rem, nodes)
            pr = xa_sb_push_list_checked(tail(args), (depth + 1), head(bpr), tail(bpr))
            return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif al_equal(hn, "cond"):
        pr = xa_sb_check_cond_cls(args, depth, rem, nodes)
        return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif al_equal(hn, "case"):
        if (pairp(args) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            cpr = xa_sb_check_case_cls(tail(args), depth, cons(cons(head(args), (depth + 1)), rem), (nodes + 1))
            return xa_sb_ast_loop(head(cpr), tail(cpr), ormult)
    elif al_equal(hn, "match"):
        if (pairp(args) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            mpr = xa_sb_check_match_cls(tail(args), depth, cons(cons(head(args), (depth + 1)), rem), (nodes + 1), ormult)
            return xa_sb_ast_loop(nth(0, mpr), nth(1, mpr), nth(2, mpr))
    elif al_equal(hn, "recv-match"):
        rpr = xa_sb_check_recv_cls(args, depth, rem, (nodes + 1), ormult)
        return xa_sb_ast_loop(nth(0, rpr), nth(1, rpr), nth(2, rpr))
    elif al_equal(hn, "lambda"):
        if (pairp(args) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            nn = xa_sb_check_lam_params(head(args), depth, nodes)
            lh = xa_parse_lambda_hdr(args)
            rn = (xa_sb_check_decl_loop([cons(nth(3, lh), (depth + 1))], nn) if al_truthy(nth(2, lh)) else nn)
            pr = xa_sb_push_list_checked(nth(4, lh), (depth + 1), rem, rn)
            return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
        if (pairp(args) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            nn = xa_sb_check_lam_params(head(args), depth, nodes)
            pr = xa_sb_push_list_checked(tail(args), (depth + 1), rem, nn)
            return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif (al_equal(hn, "defun") or
        al_equal(hn, "def") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun-local")):
        fn0 = (xa_def_hdr_name(head(args)) if pairp(args) else None)
        if ((pairp(args) is None) or (fn0 is None) or (pairp(tail(args)) is None)):
            raise RuntimeError("Sandbox improper list in code position")
        elif al_truthy(xa_sb_std_or_int_name_p(str(fn0))):
            raise RuntimeError("Sandbox forbids redefining stdlib/internal functions")
        else:
            hn0 = (
                xa_sb_check_decl_loop([cons(head(args), (depth + 1))], (nodes + 1))
                if pairp(head(args))
                else (nodes + 1)
            )
            pn = xa_sb_check_typed_params(nth(1, args), depth, hn0)
            rest = tail(tail(args))
            if al_truthy(xa_defun_has_ret_p(rest)):
                rn = xa_sb_check_decl_loop([cons(nth(1, rest), (depth + 1))], pn)
                pr = xa_sb_push_list_checked(tail(tail(rest)), (depth + 1), rem, rn)
                return xa_sb_ast_loop(head(pr), tail(pr), ormult)
            else:
                pr = xa_sb_push_list_checked(rest, (depth + 1), rem, pn)
                return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif al_equal(hn, "defvar"):
        if ((pairp(args) is None) or (symbolp(head(args)) is None)):
            raise RuntimeError("Sandbox improper list in code position")
        elif al_truthy(xa_sb_std_or_int_name_p(str(head(args)))):
            raise RuntimeError("Sandbox forbids redefining stdlib/internal functions")
        else:
            pr = xa_sb_push_list_checked(tail(args), (depth + 1), rem, (nodes + 1))
            return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif (al_equal(hn, "defstruct") or
        al_equal(hn, "struct") or
        al_equal(hn, "data") or
        al_equal(hn, "type")):
        if ((pairp(args) is None) or
            ((symbolp(head(args)) is None) and (not (pairp(head(args)) and symbolp(head(head(args))))))):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            tn0 = (head(args) if symbolp(head(args)) else head(head(args)))
            if al_truthy(xa_sb_std_or_int_name_p(str(tn0))):
                raise RuntimeError("Sandbox forbids redefining stdlib/internal functions")
            else:
                _dok = (xa_sb_check_data_vars(tail(args)) if al_equal(hn, "data") else True)
                dpr = xa_sb_push_list_checked((args if pairp(head(args)) else tail(args)), (depth + 1), None, (nodes + 1))
                nn = xa_sb_check_decl_loop(head(dpr), tail(dpr))
                return xa_sb_ast_loop(rem, nn, ormult)
    else:
        pr = xa_sb_push_list_checked(args, (depth + 1), rem, nodes)
        return xa_sb_ast_loop(head(pr), tail(pr), ormult)

# Explicit-stack sandbox AST validation driver enforcing max depth (128), max nodes (32,768), and match expansion caps.
def xa_sb_ast_loop(stk, nodes, ormult):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (stk is None):
        return nodes
    else:
        top = head(stk)
        rem = tail(stk)
        node = head(top)
        depth = tail(top)
        if (depth > 128):
            raise RuntimeError("Sandbox AST depth limit exceeded")
        elif (pairp(node) is None):
            return xa_sb_ast_loop(rem, nodes, ormult)
        else:
            hd = head(node)
            if symbolp(hd):
                return xa_sb_ast_form(hd, string_downcase(str(hd)), tail(node), depth, rem, nodes, ormult)
            else:
                pr = xa_sb_push_list_checked(node, (depth + 1), rem, nodes)
                return xa_sb_ast_loop(head(pr), tail(pr), ormult)

# Entry point validating raw user forms against all sandbox AST resource and redefinition invariants.
def xa_sb_validate_ast(forms):
    init = xa_sb_push_list_checked(forms, 0, None, 0)
    return xa_sb_ast_loop(head(init), tail(init), 0)

# Pushes expressions tagged with lexical bound-var set and top-level flag onto the `--pure` syntax check stack.
def xa_pure_push_items(xs, bnd, istop, stk):
    if (xs is None):
        return stk
    else:
        return xa_pure_push_items(tail(xs), bnd, istop, cons([head(xs), bnd, istop], stk))

# Extracts parameter symbol names (from bare or typed specs) to extend lexical scope during `--pure` checking.
def xa_pure_param_names(ps, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        p = head(ps)
        sym0 = (head(p) if pairp(p) else p)
        nacc = (cons(sym0, acc) if symbolp(sym0) else acc)
        return xa_pure_param_names(tail(ps), nacc)

# Queues parameter refinement predicates onto the `--pure` syntax check stack under the function's parameter scope.
def xa_pure_push_param_preds(ps, bnd, stk):
    if (ps is None):
        return stk
    else:
        p = head(ps)
        ns = (
            cons([nth(2, p), bnd, None], stk)
            if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p))))
            else stk
        )
        return xa_pure_push_param_preds(tail(ps), bnd, ns)

# Queues `let`/`par-let` initializer RHSs under outer scope and body forms under the extended lexical scope.
def xa_pure_push_let(bnds, bnd, body, stk, acc):
    if (bnds is None):
        return xa_pure_push_items(body, xa_sym_set_add_list(acc, bnd), None, stk)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            bv = xa_mac_bnd_var(b)
            nacc = (cons(bv, acc) if symbolp(bv) else acc)
            return xa_pure_push_let(tail(bnds), bnd, body, cons([nth(1, b), bnd, None], stk), nacc)
        else:
            return xa_pure_push_let(tail(bnds), bnd, body, stk, acc)

# Queues `let*` initializer RHSs sequentially with incrementally extended lexical scope before checking the body.
def xa_pure_push_letstar(bnds, bnd, body, stk):
    if (bnds is None):
        return xa_pure_push_items(body, bnd, None, stk)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            bv = xa_mac_bnd_var(b)
            nbnd = (xa_avl_put(str(bv), True, bnd) if symbolp(bv) else bnd)
            return xa_pure_push_letstar(tail(bnds), nbnd, body, cons([nth(1, b), bnd, None], stk))
        else:
            return xa_pure_push_letstar(tail(bnds), bnd, body, stk)

# Queues all test and body subforms of `cond` clauses onto the `--pure` syntax check stack.
def xa_pure_push_cond(cls, bnd, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        ns = (xa_pure_push_items(cl, bnd, None, stk) if pairp(cl) else stk)
        return xa_pure_push_cond(tail(cls), bnd, ns)

# Queues `case` clause body expressions for `--pure` syntax checking while skipping datum keys.
def xa_pure_push_case(cls, bnd, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        ns = (xa_pure_push_items(tail(cl), bnd, None, stk) if pairp(cl) else stk)
        return xa_pure_push_case(tail(cls), bnd, ns)

# Queues `match`/`recv-match` clause guards, bodies, and `:after` timeouts with pattern-bound variables in scope.
def xa_pure_push_match(cls, bnd, isrecv, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_pure_push_match(tail(cls), bnd, isrecv, stk)
        else:
            pat = head(cl)
            crest = tail(cl)
            if (al_truthy(isrecv) and
                pairp(pat) and
                symbolp(head(pat)) and
                al_equal(string_downcase(str(head(pat))), ":after")):
                s1 = (cons([nth(1, pat), bnd, None], stk) if pairp(tail(pat)) else stk)
                return xa_pure_push_match(tail(cls), bnd, isrecv, xa_pure_push_items(crest, bnd, None, s1))
            else:
                pvs = xa_mac_avl_vals_stk([xa_mac_pat_flat_vars_loop([pat], None, None, None)], None)
                pbnd = xa_sym_set_add_list(pvs, bnd)
                exprs = (
                    tail(crest)
                    if (pairp(crest) and symbolp(head(crest)) and al_equal(string_downcase(str(head(crest))), ":when"))
                    else crest
                )
                return xa_pure_push_match(tail(cls), bnd, isrecv, xa_pure_push_items(exprs, pbnd, None, stk))

# Recognizes declarative top-level forms (`import`, `export`, `struct`, `data`, internal metas) skipped by
# `--pure` checking.
def xa_pure_top_skip_p(hn):
    return (
        al_equal(hn, "import") or
        (
            al_equal(hn, "export") or
            (
                al_equal(hn, "extern-c") or
                (
                    al_equal(hn, "export-c") or
                    (
                        al_equal(hn, "defstruct") or
                        (
                            al_equal(hn, "struct") or
                            (
                                al_equal(hn, "data") or
                                (
                                    al_equal(hn, "type") or
                                    (
                                        al_equal(hn, "__xa_struct_meta") or
                                        (
                                            al_equal(hn, "__xa_data_meta") or
                                            (
                                                al_equal(hn, "__xa_type_meta") or
                                                (al_equal(hn, "__xa_newtype_meta") or al_equal(hn, "__xa_mod_priv_meta"))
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
    )

# Explicit-stack `--pure` syntax gate rejecting imperative forms (`defvar`, `setq`, `while`) and typed
# `lambda`/`bind` params.
def xa_pure_syntax_loop(stk):
    if (stk is None):
        return True
    else:
        it = head(stk)
        rem = tail(stk)
        expr = nth(0, it)
        bnd = nth(1, it)
        istop = nth(2, it)
        if (pairp(expr) is None):
            return xa_pure_syntax_loop(rem)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_pure_syntax_loop(xa_pure_push_items(expr, bnd, None, rem))
            else:
                raw = str(hd)
                hn = string_downcase(raw)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_pure_syntax_loop(rem)
                elif al_equal(hn, "quasiquote"):
                    if (pairp(args) and (tail(args) is None)):
                        return xa_pure_syntax_loop(cons([xa_qq_expand_args(args), bnd, None], rem))
                    else:
                        return xa_pure_syntax_loop(rem)
                elif (al_truthy(istop) and al_equal(hn, "defmacro")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                        return xa_pure_syntax_loop(rem)
                    else:
                        return xa_pure_syntax_loop(xa_pure_push_items(tail(tail(args)), bnd, None, rem))
                elif (al_truthy(istop) and al_equal(hn, "module")):
                    if (pairp(args) and pairp(tail(args))):
                        return xa_pure_syntax_loop(xa_pure_push_items(tail(args), bnd, True, rem))
                    else:
                        return xa_pure_syntax_loop(rem)
                elif (al_truthy(istop) and al_equal(hn, "__xa_mod_top")):
                    if (pairp(args) and pairp(tail(args))):
                        return xa_pure_syntax_loop(cons([nth(1, args), bnd, True], rem))
                    else:
                        return xa_pure_syntax_loop(rem)
                elif (al_truthy(istop) and al_truthy(xa_pure_top_skip_p(hn))):
                    return xa_pure_syntax_loop(rem)
                elif al_equal(hn, "defvar"):
                    raise RuntimeError("Pure error: Alien is strictly pure; defvar is not supported")
                elif al_equal(hn, "setq"):
                    raise RuntimeError("Pure error: Alien is strictly pure; setq is not supported")
                elif al_equal(hn, "while"):
                    raise RuntimeError("Pure error: Alien is strictly pure; while is not supported")
                elif (al_equal(hn, "defun") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "def") or
                    al_equal(hn, "def-")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                        return xa_pure_syntax_loop(rem)
                    else:
                        ps = nth(1, args)
                        fntps = (
                            xa_str_list_to_avl(nth(2, xa_parse_fn_hdr(head(args), "Function error")), None)
                            if pairp(head(args))
                            else None
                        )
                        nbnd = xa_sym_set_add_list(xa_pure_param_names(ps, None), bnd)
                        sig = xa_split_defun_sig(tail(tail(args)))
                        s1 = xa_pure_push_items(nth(4, sig), nbnd, None, xa_pure_push_param_preds(ps, nbnd, rem))
                        sp = (
                            xa_split_ret_refinement_tp(nth(1, sig), None, None, fntps)
                            if (al_truthy(head(sig)) and pairp(nth(1, sig)))
                            else cons(None, None)
                        )
                        s2 = (s1 if (tail(sp) is None) else cons([tail(sp), xa_avl_put("result", True, nbnd), None], s1))
                        return xa_pure_syntax_loop(s2)
                elif (al_equal(hn, "let") or al_equal(hn, "par-let")):
                    if (pairp(args) is None):
                        return xa_pure_syntax_loop(rem)
                    elif al_truthy(xa_proper_list_p(head(args))):
                        return xa_pure_syntax_loop(xa_pure_push_let(head(args), bnd, tail(args), rem, None))
                    else:
                        return xa_pure_syntax_loop(xa_pure_push_items(args, bnd, None, rem))
                elif al_equal(hn, "let*"):
                    if (pairp(args) is None):
                        return xa_pure_syntax_loop(rem)
                    else:
                        return xa_pure_syntax_loop(xa_pure_push_letstar(head(args), bnd, tail(args), rem))
                elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_pure_syntax_loop(rem)
                    else:
                        nbnd = xa_sym_set_add_list(xa_pure_param_names(xa_pure_id_chk(head(args)), None), bnd)
                        return xa_pure_syntax_loop(cons([nth(1, args), bnd, None], xa_pure_push_items(tail(tail(args)), nbnd, None, rem)))
                elif al_equal(hn, "lambda"):
                    if (pairp(args) is None):
                        return xa_pure_syntax_loop(rem)
                    else:
                        _idok = xa_pure_id_chk(xa_ref_lam_strip_preds(head(args)))
                        lh = xa_parse_lambda_hdr(args)
                        _retok = (
                            raise_err("Type error: uniqueness annotation ! is not supported in lambda return type")
                            if (al_truthy(nth(2, lh)) and al_truthy(xa_lam_ret_has_uniq_p(nth(3, lh))))
                            else True
                        )
                        nbnd = xa_sym_set_add_list(nth(1, lh), bnd)
                        return xa_pure_syntax_loop(xa_pure_push_items(nth(4, lh), nbnd, None, rem))
                elif al_equal(hn, "cond"):
                    return xa_pure_syntax_loop(xa_pure_push_cond(args, bnd, rem))
                elif al_equal(hn, "case"):
                    if (pairp(args) is None):
                        return xa_pure_syntax_loop(rem)
                    else:
                        return xa_pure_syntax_loop(cons([head(args), bnd, None], xa_pure_push_case(tail(args), bnd, rem)))
                elif al_equal(hn, "match"):
                    if (pairp(args) is None):
                        return xa_pure_syntax_loop(rem)
                    else:
                        return xa_pure_syntax_loop(cons([head(args), bnd, None], xa_pure_push_match(tail(args), bnd, None, rem)))
                elif al_equal(hn, "recv-match"):
                    return xa_pure_syntax_loop(xa_pure_push_match(args, bnd, True, rem))
                else:
                    return xa_pure_syntax_loop(xa_pure_push_items(args, bnd, None, rem))

# Reports whether any binder in a `lambda`/`bind`/`mv-let` binder list carries a `(var Type)` annotation.
def xa_pure_typed_binder_p(ps):
    if pairp(ps):
        if pairp(head(ps)):
            return True
        else:
            return xa_pure_typed_binder_p(tail(ps))
    else:
        return None

# Tail-recursive validator for `lambda`/`bind`/`mv-let` binder lists accepting bare non-nil symbols or 2-elem `(sym Type)` without `!` unique types.
def xa_pure_id_chk_loop(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        raise RuntimeError("Malformed lambda/bind parameter specification")
    else:
        p = head(ps)
        if (symbolp(p) and (al_bool((p is None)) is None)):
            return xa_pure_id_chk_loop(tail(ps))
        elif (pairp(p) and
            al_truthy(xa_proper_list_p(p)) and
            symbolp(head(p)) and
            (al_bool((head(p) is None)) is None) and
            pairp(tail(p)) and
            (tail(tail(p)) is None)):
            if al_truthy(xa_type_is_unique_p(nth(1, p))):
                raise RuntimeError("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
            else:
                _b = xa_bor_chk_lambda_param(nth(1, p))
                return xa_pure_id_chk_loop(tail(ps))
        else:
            raise RuntimeError("Malformed lambda/bind parameter specification")

# Validates `lambda`/`bind`/`mv-let` binder lists, allowing optional 2-elem `(var Type)` annotations while rejecting `!` unique types and malformed binders.
def xa_pure_id_chk(ps):
    _ok = xa_pure_id_chk_loop(ps)
    return ps

# Post-alias-expansion twin of the `!` check in `xa-pure-id-chk-loop` for `lambda`/`bind`/`mv-let` binders, so a binder
# typed through `(type UV (!vec i64))` is rejected at every optimization level (and on every target) with the same message.
def xa_chk_binder_uniq_loop(ps):
    if (pairp(ps) is None):
        return True
    elif (pairp(head(ps)) and pairp(tail(head(ps))) and al_truthy(xa_type_is_unique_p(nth(1, head(ps))))):
        raise RuntimeError("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
    elif (pairp(head(ps)) and pairp(tail(head(ps)))):
        _b = xa_bor_chk_lambda_param(nth(1, head(ps)))
        return xa_chk_binder_uniq_loop(tail(ps))
    else:
        return xa_chk_binder_uniq_loop(tail(ps))

# Post-alias-expansion check rejecting `(values ...)` annotations on `lambda`/`bind`/`mv-let` binders even under
# `--no-typecheck`.
def xa_chk_binder_not_values_loop(ps):
    if (pairp(ps) is None):
        return True
    elif (pairp(head(ps)) and pairp(tail(head(ps)))):
        _ok = xa_chk_not_values_type(nth(1, head(ps)))
        return xa_chk_binder_not_values_loop(tail(ps))
    else:
        return xa_chk_binder_not_values_loop(tail(ps))

# Post-alias-expansion validation for `lambda` headers: rejects `!` unique parameter or return annotations and
# `(values ...)` parameter annotations uniformly across optimization levels and `--no-typecheck`.
def xa_chk_lam_hdr_types(lh):
    ps = nth(0, lh)
    _uq = xa_chk_binder_uniq_loop(ps)
    _nv = xa_chk_binder_not_values_loop(ps)
    if (al_truthy(nth(2, lh)) and al_truthy(xa_lam_ret_has_uniq_p(nth(3, lh)))):
        raise RuntimeError("Type error: uniqueness annotation ! is not supported in lambda/bind")
    elif al_truthy(nth(2, lh)):
        return xa_bor_chk_not_here(nth(3, lh))
    else:
        return True

# Entry point verifying that all user forms obey Alien's pure-functional syntax subset (`--pure`).
def xa_check_pure_syntax(forms):
    return xa_pure_syntax_loop(xa_pure_push_items(forms, None, True, None))

