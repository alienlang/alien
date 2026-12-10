# [Alien pure view (python) | 57 fns, 0 structs | 2 effectful]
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

# Pack a file index and a 1-based line into a source position.
def xa_dws_src(file, line):
    return al_wrap((al_wrap((file * 16777216)) + line))

# File index of a source position.
def xa_dws_src_file(src):
    return (src >> 24)

# Line of a source position.
def xa_dws_src_line(src):
    return (src & 16777215)

# Number of elements of the proper part of a list.
def xa_dws_plen(xs, n):
    if pairp(xs):
        return xa_dws_plen(tail(xs), al_wrap((n + 1)))
    else:
        return n

# Bucket key of a list form: `(head-name length signature)`, head-name "" for a non-symbol head, the signature
# summarizing its first four arguments (symbols by name, numbers, a marker for anything else), so the structurally
# equal forms the lookup needs share a key while unrelated forms of one shape (a deep `(fx+ (fx+ ...) v)` chain)
# mostly do not.
def xa_dws_key(form):
    return [
        (symbol_to_string(head(form)) if symbolp(head(form)) else ""),
        xa_dws_plen(form, 0),
        xa_dws_sig(tail(form), 4, None)
    ]

# Signature string of up to `k` elements of `xs`.
def xa_dws_sig(xs, k, acc):
    if ((k <= 0) or (not pairp(xs))):
        return xa_dw_join(reverse(acc))
    else:
        x = head(xs)
        return xa_dws_sig(tail(xs), al_wrap((k - 1)), cons(
            ((symbol_to_string(x) + " ") if symbolp(x) else ((str(x) + " ") if numberp(x) else ("( " if pairp(x) else ("n " if (x is None) else "? ")))),
            acc
        ))

# True when forms `a` and `b` are structurally equal, compared level by level (the atoms of a list before its
# sublists, so unrelated deep chains differ at once) with an explicit worklist and at most 4096 compared nodes
# (nil beyond that: such a form keeps the enclosing position). Never recurses on the depth of the forms.
def xa_dws_same_p(a, b):
    return xa_dws_same_loop([cons(a, b)], 4096)

# Compare the pairs of the worklist `wl` within `budget` nodes.
def xa_dws_same_loop(wl, budget):
    if (wl is None):
        return True
    elif (budget <= 0):
        return None
    else:
        x = head(head(wl))
        y = tail(head(wl))
        if al_eq(x, y):
            return xa_dws_same_loop(tail(wl), al_wrap((budget - 1)))
        elif (pairp(x) and pairp(y)):
            r = xa_dws_same_level(x, y, tail(wl), al_wrap((budget - 1)))
            if (r is None):
                return None
            else:
                return xa_dws_same_loop(head(r), tail(r))
        elif (pairp(x) or pairp(y) or vecp(x) or vecp(y)):
            return None
        elif al_equal(x, y):
            return xa_dws_same_loop(tail(wl), al_wrap((budget - 1)))
        else:
            return None

# Match the elements of lists `x` and `y` one level deep: atoms now, sublist pairs queued onto `wl`. Returns
# `(worklist . budget)`, or nil on a mismatch (different lengths, an atom against a list, unequal atoms).
def xa_dws_same_level(x, y, wl, budget):
    if (budget < 0):
        return None
    elif (pairp(x) and pairp(y)):
        a = head(x)
        b = head(y)
        if (pairp(a) and pairp(b)):
            return xa_dws_same_level(tail(x), tail(y), cons(cons(a, b), wl), al_wrap((budget - 1)))
        elif (pairp(a) or pairp(b) or vecp(a) or vecp(b)):
            if (vecp(a) and vecp(b) and al_equal(a, b)):
                return xa_dws_same_level(tail(x), tail(y), wl, al_wrap((budget - 1)))
            else:
                return None
        elif (al_eq(a, b) or al_equal(a, b)):
            return xa_dws_same_level(tail(x), tail(y), wl, al_wrap((budget - 1)))
        else:
            return None
    elif (pairp(x) or pairp(y)):
        return None
    elif (al_eq(x, y) or al_equal(x, y)):
        return cons(wl, budget)
    else:
        return None

# Line of offset `to` given that offset `from` is on line `line` (counts the newlines in between).
def xa_dws_line_at(s, from_, to, line):
    nl = string_find(s, "\n", from_)
    if ((nl < 0) or (nl >= to)):
        return line
    else:
        return xa_dws_line_at(s, al_wrap((nl + 1)), to, al_wrap((line + 1)))

# Lowercased name of a symbol, or nil.
def xa_dws_sym_name(x):
    if symbolp(x):
        return string_downcase(symbol_to_string(x))
    else:
        return None

# The defined name of a `def`-like form: its plain symbol, or the first symbol of a generic header list.
def xa_dws_def_name(form):
    h = (head(tail(form)) if pairp(tail(form)) else None)
    if symbolp(h):
        return xa_dws_sym_name(h)
    elif pairp(h):
        return xa_dws_sym_name(head(h))
    else:
        return None

# Context for the elements of list form `form` met in context `ctx`: inside a function (a name string) everything
# stays in it; at top level, or in a module or impl body (`#(mod pfx)` / `#(impl tr ty)`), a definition opens its
# function, `module` and `impl` forms open their bodies, and anything else records nothing.
def xa_dws_child_ctx(form, ctx):
    hd = xa_dws_sym_name(head(form))
    if stringp(ctx):
        return ctx
    elif (hd is None):
        return None
    elif al_truthy(xa_dw_def_head_p(hd)):
        nm = xa_dws_def_name(form)
        if (nm is None):
            return None
        elif (ctx is None):
            return nm
        elif al_eq(al_at(ctx, 0), sym("mod")):
            return (al_at(ctx, 1) + nm)
        else:
            return xa_tr_impl_name(al_at(ctx, 1), al_at(ctx, 2), nm)
    elif (al_equal(hd, "module") and (ctx is None)):
        m = xa_dws_def_name(form)
        if (m is None):
            return None
        else:
            return [sym("mod"), (m + "/")]
    elif (al_equal(hd, "impl") and
        pairp(tail(form)) and
        pairp(head(tail(form))) and
        pairp(tail(head(tail(form))))):
        tr = xa_dws_sym_name(head(head(tail(form))))
        ty = xa_dws_sym_name(head(tail(head(tail(form)))))
        if (al_truthy(tr) and al_truthy(ty)):
            return [sym("impl"), tr, ty]
        else:
            return None
    else:
        return None

# True when `form` is the reader's expansion of the quote prefix at `q` (`'x`, backquote, `,x`, `,@x`).
def xa_dws_quote_p(form, c):
    hd = xa_dws_sym_name(head(form))
    return (
        pairp(tail(form)) and
        (
            al_bool((tail(tail(form)) is None)) and
            (
                (al_bool(al_num_eq(c, 39)) and al_equal(hd, "quote")) or
                (
                    (al_bool(al_num_eq(c, 96)) and al_equal(hd, "quasiquote")) or
                    (al_bool(al_num_eq(c, 44)) and (al_equal(hd, "unquote") or al_equal(hd, "unquote-splicing")))
                )
            )
        )
    )

# Visit datum `form` of context `ctx` whose text starts at or after `p` (`stk` the open frames, `lp`/`ln` the last
# offset whose line is known, `acc` the reversed records `(owner form src)`, a def's own record having form nil).
# Returns `#(end lp ln acc)` once the frames close, or nil when the text and the forms disagree.
def xa_dws_visit(form, ctx, s, n, fi, p, stk, lp, ln, acc):
    q = xa_dw_skip_ws(s, p, n)
    if (q >= n):
        return None
    else:
        c = al_at(s, q)
        if (not pairp(form)):
            return xa_dws_step(s, n, fi, xa_dw_skip_datum(s, q, n, 0), stk, lp, ln, acc)
        elif al_num_eq(c, 40):
            ln2 = xa_dws_line_at(s, lp, q, ln)
            src = xa_dws_src(fi, ln2)
            cctx = xa_dws_child_ctx(form, ctx)
            acc1 = (cons([ctx, form, src], acc) if stringp(ctx) else acc)
            acc2 = (cons([cctx, None, src], acc1) if (stringp(cctx) and (not stringp(ctx))) else acc1)
            return xa_dws_step(s, n, fi, al_wrap((q + 1)), cons([0, form, cctx], stk), q, ln2, acc2)
        elif al_truthy(xa_dws_quote_p(form, c)):
            ln2 = xa_dws_line_at(s, lp, q, ln)
            acc1 = (cons([ctx, form, xa_dws_src(fi, ln2)], acc) if stringp(ctx) else acc)
            w = (
                2
                if (al_num_eq(c, 44) and (al_wrap((q + 1)) < n) and al_num_eq(al_at(s, al_wrap((q + 1))), 64))
                else 1
            )
            return xa_dws_visit(head(tail(form)), ctx, s, n, fi, al_wrap((q + w)), cons([1, None, ctx], stk), q, ln2, acc1)
        else:
            return None

# Continue the walk after a datum ends at `p`: the next element of the innermost open list, its closing
# parenthesis, the dotted tail before it, or the end of a quote wrapper. A bare `.` is checked first: the reader
# folds `(a . nil)` into `(a)`, `(a . (b c))` into `(a b c)` and `(a . ,x)` into `(a unquote x)`, so the datum after
# the dot is the whole remaining list (or atom), whatever shape it now has.
def xa_dws_step(s, n, fi, p, stk, lp, ln, acc):
    if (stk is None):
        return [p, lp, ln, acc]
    else:
        fr = head(stk)
        if al_num_eq(al_at(fr, 0), 1):
            return xa_dws_step(s, n, fi, p, tail(stk), lp, ln, acc)
        else:
            rest = al_at(fr, 1)
            q = xa_dw_skip_ws(s, p, n)
            if (q >= n):
                return None
            elif al_truthy(xa_dws_bare_dot_p(s, q, n)):
                return xa_dws_visit(rest, al_at(fr, 2), s, n, fi, al_wrap((q + 1)), cons([0, None, al_at(fr, 2)], tail(stk)), lp, ln, acc)
            elif pairp(rest):
                return xa_dws_visit(head(rest), al_at(fr, 2), s, n, fi, p, cons([0, tail(rest), al_at(fr, 2)], tail(stk)), lp, ln, acc)
            elif (rest is None):
                if al_num_eq(al_at(s, q), 41):
                    return xa_dws_step(s, n, fi, al_wrap((q + 1)), tail(stk), lp, ln, acc)
                else:
                    return None
            else:
                return None

# True when the token at `q` is a bare `.` (the dotted-pair marker): a dot followed by a delimiter or the end.
def xa_dws_bare_dot_p(s, q, n):
    return (
        (
            True
            if (al_wrap((q + 1)) >= n)
            else (
                lambda c:
                    (
                        al_bool((c <= 32)) or
                        (
                            al_bool(al_num_eq(c, 40)) or
                            (
                                al_bool(al_num_eq(c, 41)) or
                                (
                                    al_bool(al_num_eq(c, 34)) or
                                    (
                                        al_bool(al_num_eq(c, 59)) or
                                        (al_bool(al_num_eq(c, 39)) or (al_bool(al_num_eq(c, 96)) or al_bool(al_num_eq(c, 44))))
                                    )
                                )
                            )
                        )
                    )
            )(al_at(s, al_wrap((q + 1))))
        )
        if al_num_eq(al_at(s, q), 46)
        else None
    )

# Walk the top-level forms of one source text from offset `p`; the reversed records. A top-level form the walk
# cannot follow keeps no records of its own and the text is skipped one datum ahead, so the other forms keep theirs.
def xa_dws_walk_top(forms, s, n, fi, p, lp, ln, acc):
    if (forms is None):
        return acc
    else:
        r = xa_dws_visit(head(forms), None, s, n, fi, p, None, lp, ln, acc)
        if (r is None):
            q = xa_dw_skip_ws(s, p, n)
            if (q >= n):
                return acc
            else:
                return xa_dws_walk_top(tail(forms), s, n, fi, xa_dw_skip_datum(s, q, n, 0), lp, ln, acc)
        else:
            return xa_dws_walk_top(tail(forms), s, n, fi, al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Position records of source text `s` (file index `fi`): reversed `(owner form src)`, nil when unreadable.
def xa_dws_source_recs(s, fi):
    n = al_len(s)
    start = (xa_std_tok_comment(s, 2, n) if ((n >= 2) and al_truthy(string_eq_at(s, 0, "#!"))) else 0)
    pr = xa_std_parse_lisp_try(s)
    if (not al_eq(pr[0], sym("ok"))):
        return None
    else:
        return xa_dws_walk_top(pr[1], s, n, fi, start, 0, 1, None)

# Add the records `recs` (latest first) to the tables `tb`: a def record sets the function's def position (the
# earliest record wins, i.e. the later definition, as the compiler keeps it), a form record joins its bucket.
def xa_dws_add_recs(recs, tb):
    if (recs is None):
        return tb
    else:
        r = head(recs)
        owner = head(r)
        form = head(tail(r))
        src = nth(2, r)
        cur = tb.get(owner)
        dsrc = (None if (cur is None) else al_at(cur, 0))
        km = ({} if (cur is None) else al_at(cur, 1))
        return xa_dws_add_recs(tail(recs), map_put(tb, owner, (
            [(src if (dsrc is None) else dsrc), km]
            if (form is None)
            else (lambda k: [dsrc, map_put(km, k, cons(cons(form, src), km.get(k)))])(xa_dws_key(form))
        )))

# Read every program source of `paths` (file indices from 1) into the function -> `#(def-src keymap)` tables.
# !caps: (!fs-ro !try)
def xa_dws_tables(paths, fi, tb):
    if (paths is None):
        return tb
    else:
        r = xa_try((lambda : read_file(head(paths))))
        txt = (al_at(r, 1) if (al_eq(al_at(r, 0), sym("ok")) and stringp(al_at(r, 1))) else None)
        return xa_dws_tables(tail(paths), al_wrap((fi + 1)), (tb if (txt is None) else xa_dws_add_recs(xa_dws_source_recs(txt, fi), tb)))

# The `-g` debug context stored on the compiler module: `#(xa-dwarf tables checkpoints)` for program sources `paths`.
# !caps: (!fs-ro !try)
def xa_dws_ctx(paths):
    return [sym("xa-dwarf"), xa_dws_tables(paths, 1, {}), None]

# Debug info of definition `fname` under `-g`: its own table, else that of its source owner (lambda owner or generic
# function of a trait specialization); nil without `-g` or when the function has no table.
def xa_dws_def_info(fname, cmod):
    d = xa_cmod_xcmdbg(cmod)
    if (not vecp(d)):
        return None
    else:
        hit = (al_at(d, 1)).get(fname)
        if (hit is None):
            return (al_at(d, 1)).get(xa_dw_line_key(fname))
        else:
            return hit

# Definition record `def` with field 13 set to the `-g` debug info of `fname` (unchanged when there is none).
def xa_dws_def_with_info(def_, fname, cmod):
    info = xa_dws_def_info(fname, cmod)
    if ((info is None) or (al_at(info, 0) is None)):
        return def_
    else:
        return append(def_, [info])

# Rebuilt definition record `nd` with the debug field 13 of the original record `d` carried over (fields up to 12
# padded with nil), for the passes that keep only the first fields.
def xa_dws_def_keep(d, nd):
    if (xa_list_len(d) > 13):
        return xa_dws_pad13(nd, 0, nth(13, d), None)
    else:
        return nd

# The first 13 fields of `xs` (nil-padded) followed by `info`.
def xa_dws_pad13(xs, i, info, acc):
    if (i >= 13):
        return reverse(cons(info, acc))
    else:
        return xa_dws_pad13((tail(xs) if pairp(xs) else None), al_wrap((i + 1)), info, cons((head(xs) if pairp(xs) else None), acc))

# Best candidate position of `form` among `cs`: the nearest at or after the current position `cur`, else the
# nearest before it; nil when no candidate is structurally equal.
def xa_dws_pick(cs, form, cur, after, before):
    if (cs is None):
        if (after is None):
            return before
        else:
            return after
    else:
        c = head(cs)
        if (not al_truthy(xa_dws_same_p(head(c), form))):
            return xa_dws_pick(tail(cs), form, cur, after, before)
        else:
            s = tail(c)
            if (s >= cur):
                return xa_dws_pick(tail(cs), form, cur, (s if ((after is None) or (s < after)) else after), before)
            else:
                return xa_dws_pick(tail(cs), form, cur, after, (s if ((before is None) or (s > before)) else before))

# Source position of list form `form` for the debug slot `d`, or nil when it has no different known line.
def xa_dws_l_src(form, d):
    cs = (al_at(d, 1)).get(xa_dws_key(form))
    s = (None if (cs is None) else xa_dws_pick(cs, form, al_at(d, 0), None, None))
    if ((s is None) or al_num_eq(s, al_at(d, 0))):
        return None
    else:
        return s

# `-g` twin of the list arm of `xa-air-l-eval`: lower `expr` at its own line when it has one.
def xa_dws_l_eval_call(expr, env, in_tail, want_mv, kstk, st):
    d = xa_air_l_st_dbg(st)
    s = xa_dws_l_src(expr, d)
    if (s is None):
        return xa_air_l_eval_call(expr, env, in_tail, want_mv, kstk, st)
    else:
        return xa_air_l_eval_call(
            expr,
            env,
            in_tail,
            want_mv,
            cons([sym("dbg-src"), al_at(d, 0)], kstk),
            xa_air_l_st_set_dbg(st, [s, al_at(d, 1)])
        )

# `-g` twin of `xa-air-l-eval-cond`: lower a branch condition at its own line when it has one.
def xa_dws_l_eval_cond(test, env, true_blk, false_blk, allow_t, allow_f, kstk, st):
    d = xa_air_l_st_dbg(st)
    s = (xa_dws_l_src(test, d) if pairp(test) else None)
    if (s is None):
        return xa_air_l_eval_cond_at(test, env, true_blk, false_blk, allow_t, allow_f, kstk, st)
    else:
        return xa_air_l_eval_cond_at(
            test,
            env,
            true_blk,
            false_blk,
            allow_t,
            allow_f,
            cons([sym("dbg-src"), al_at(d, 0)], kstk),
            xa_air_l_st_set_dbg(st, [s, al_at(d, 1)])
        )

# Restore the current source position `src` saved by a `dbg-src` frame.
def xa_dws_l_restore(st, src):
    d = xa_air_l_st_dbg(st)
    if (d is None):
        return st
    else:
        return xa_air_l_st_set_dbg(st, [src, al_at(d, 1)])

# Instruction `ins` stamped with the current position of debug slot `d` when it has no `src` yet.
def xa_dws_l_stamp(ins, d):
    is_inst = (
        al_eq(ins[0], sym("air-inst"))
        if vecp(ins)
        else (pairp(ins) and al_eq(head(ins), sym("air-inst")))
    )
    if ((not al_truthy(is_inst)) or (al_at(d, 0) is None) or (not (xa_air_inst_src(ins) is None))):
        return ins
    else:
        return xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            xa_air_inst_op(ins),
            xa_air_inst_args(ins),
            xa_air_inst_facts(ins),
            al_at(d, 0),
            xa_air_inst_attrs(ins)
        )

# Terminator `term` stamped with the current position of debug slot `d` when it has no `src` yet.
def xa_dws_l_stamp_term(term, d):
    is_term = (
        al_eq(term[0], sym("air-term"))
        if vecp(term)
        else (pairp(term) and al_eq(head(term), sym("air-term")))
    )
    if ((not al_truthy(is_term)) or (al_at(d, 0) is None) or (not (xa_air_term_src(term) is None))):
        return term
    else:
        return xa_air_mk_term(xa_air_term_op(term), xa_air_term_args(term), al_at(d, 0), xa_air_term_attrs(term))

# Compiler module `cmod` with an empty checkpoint list (unchanged when `-g` is off or the list is empty).
def xa_dws_x64_reset(cmod):
    d = xa_cmod_xcmdbg(cmod)
    if ((not vecp(d)) or (al_at(d, 2) is None)):
        return cmod
    else:
        return xa_cmod_upd(cmod, _dbg, [al_at(d, 0), al_at(d, 1), None])

# Codegen state `st` with a checkpoint for AIR-L instruction `i` of `insts` (unchanged without `-g` or position).
def xa_dws_x64_ckpt_at(insts, i, st):
    d = xa_cmod_xcmdbg(nth(2, st))
    if (not vecp(d)):
        return st
    else:
        src = xa_air_inst_src(xa_air_v_inst_at(insts, i))
        if (src is None):
            return st
        else:
            return [
                nth(0, st),
                nth(1, st),
                xa_cmod_upd(
                    nth(2, st),
                    _dbg,
                    [al_at(d, 0), al_at(d, 1), cons([nth(0, st), nth(1, st), src], al_at(d, 2))]
                )
            ]

# Checkpoint at the end of a block's separately lowered instructions: the first instruction fused into the
# terminator, when there is one.
def xa_dws_x64_ckpt_end(insts, n, st):
    if ((not vecp(xa_cmod_xcmdbg(nth(2, st)))) or (n >= xa_air_v_ninsts(insts))):
        return st
    else:
        return xa_dws_x64_ckpt_at(insts, n, st)

# `(instruction . src)` pairs of the reversed IR list `pos`, split by the checkpoints `ks` (latest first) whose
# list `w` (0 hot, 1 cold) marks where each one began; prepended to `acc` in program order.
def xa_dws_x64_assign(pos, ks, w, acc):
    if ((ks is None) or (not pairp(pos))):
        return acc
    elif al_eq(pos, nth(w, head(ks))):
        return xa_dws_x64_assign(pos, tail(ks), w, acc)
    else:
        return xa_dws_x64_assign(tail(pos), ks, w, cons(cons(head(pos), nth(2, head(ks))), acc))

# Bucket the `(instruction . src)` pairs `rev` (reverse program order) by instruction content.
def xa_dws_x64_bucket(rev, m):
    if (rev is None):
        return m
    else:
        ins = head(head(rev))
        return xa_dws_x64_bucket(tail(rev), map_put(m, ins, cons(head(rev), m.get(ins))))

# The content -> `(object . src)` map of one function's freshly lowered IR `st3`, or nil without `-g`.
def xa_dws_x64_map(st3):
    d = xa_cmod_xcmdbg(nth(2, st3))
    if ((not vecp(d)) or (al_at(d, 2) is None)):
        return None
    else:
        hot = xa_dws_x64_assign(nth(0, st3), al_at(d, 2), 0, None)
        cold = xa_dws_x64_assign(nth(1, st3), al_at(d, 2), 1, None)
        return xa_dws_x64_bucket(reverse(append(hot, cold)), {})

# Remove the entry for object `ins` from bucket `es`: `(src . remaining)`, or nil when absent.
def xa_dws_take_eq(es, ins, pre):
    if (es is None):
        return None
    elif al_eq(head(head(es)), ins):
        return cons(tail(head(es)), xa_rev_prepend(pre, tail(es)))
    else:
        return xa_dws_take_eq(tail(es), ins, cons(head(es), pre))

# Final IR `ir` of function `fn-lbl` with its `xdbg_*` labels and, right after the entry label, the marker label
# `xdbg_<fn>_m` that tells the production peephole to look past them (`ir` unchanged when `dm` is nil).
def xa_dws_x64_label(ir, dm, fn_lbl):
    if ((dm is None) or (not pairp(ir))):
        return ir
    else:
        fl = (fn_lbl if stringp(fn_lbl) else format_sexp(fn_lbl))
        out = xa_dws_x64_label_loop(tail(ir), dm, fl, None, 0, None)
        return cons(head(ir), cons([0, xa_dw_join(["xdbg_", fl, "_m"])], out))

# Walk the final IR, inserting a label wherever the instruction's position differs from `cur`. Never before a
# tail-call store (op 150): the encoder fuses it with the instruction before it unless a label intervenes.
def xa_dws_x64_label_loop(xs, dm, fl, cur, k, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        if ((not pairp(ins)) or al_eq(head(ins), 0) or al_eq(head(ins), 150)):
            return xa_dws_x64_label_loop(tail(xs), dm, fl, cur, k, cons(ins, acc))
        else:
            hit = xa_dws_take_eq(dm.get(ins), ins, None)
            src = (None if (hit is None) else head(hit))
            dm1 = (dm if (hit is None) else map_put(dm, ins, tail(hit)))
            if ((src is None) or al_eq(src, cur)):
                return xa_dws_x64_label_loop(tail(xs), dm1, fl, cur, k, cons(ins, acc))
            else:
                return xa_dws_x64_label_loop(tail(xs), dm1, fl, src, al_wrap((k + 1)), cons(
                    ins,
                    cons([0, xa_dw_join(["xdbg_", fl, "_", number_to_string(k), "_", number_to_string(src)])], acc)
                ))

# True for a `-g` statement or marker label instruction.
def xa_dws_dbg_label_p(ins):
    return (
        (
            (
                (xa_dw_prefix_p(head(tail(ins)), "xdbg_") if stringp(head(tail(ins))) else None)
                if pairp(tail(ins))
                else None
            )
            if al_eq(head(ins), 0)
            else None
        )
        if pairp(ins)
        else None
    )

# True when function IR `insts` carries `-g` statement labels (the marker label right after its entry label, which
# may follow an entry align16/align32).
def xa_dws_ir_marked_p(insts):
    if (pairp(insts) and
        pairp(head(insts)) and
        (al_equal(head(insts), [51]) or al_equal(head(insts), [191]))):
        return xa_dws_ir_marked_p(tail(insts))
    else:
        return (
            (xa_dws_dbg_label_p(head(tail(insts))) if pairp(tail(insts)) else None)
            if pairp(insts)
            else None
        )

# Remove the statement labels of `xs`: `(stripped . anchors)`, anchors mapping instruction content to the
# `(object . labels)` entries (program order) of the instructions they preceded.
def xa_dws_split(xs, pend, acc, m):
    if (xs is None):
        return cons(reverse(acc), m)
    elif al_truthy(xa_dws_dbg_label_p(head(xs))):
        return xa_dws_split(tail(xs), cons(head(xs), pend), acc, m)
    elif ((pend is None) or (not pairp(head(xs))) or al_eq(head(head(xs)), 0)):
        return xa_dws_split(tail(xs), pend, cons(head(xs), acc), m)
    else:
        ins = head(xs)
        return xa_dws_split(tail(xs), None, cons(ins, acc), map_put(m, ins, append(m.get(ins), [cons(ins, reverse(pend))])))

# Put the anchored labels of `m` back before their instruction objects in the peephole output `xs`.
def xa_dws_merge(xs, m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        if ((not pairp(ins)) or al_eq(head(ins), 0)):
            return xa_dws_merge(tail(xs), m, cons(ins, acc))
        else:
            hit = xa_dws_take_eq(m.get(ins), ins, None)
            if (hit is None):
                return xa_dws_merge(tail(xs), m, cons(ins, acc))
            else:
                return xa_dws_merge(tail(xs), map_put(m, ins, tail(hit)), cons(ins, xa_rev_prepend(head(hit), acc)))

# The `-O2` (`o2` true) or `-O1` production peephole of marked IR `insts`, statement labels kept in place.
def xa_dws_peep(insts, o2):
    sp = xa_dws_split(tail(tail(insts)), None, None, {})
    plain = cons(head(insts), head(sp))
    res = (xa_peephole_o2(plain) if al_truthy(o2) else xa_peephole(plain))
    if pairp(res):
        return cons(head(res), cons(head(tail(insts)), xa_dws_merge(tail(res), tail(sp), None)))
    else:
        return res

# Checkpoint at the end of an AArch64 block's separately lowered instructions: the first instruction fused into the
# terminator when present, else the terminator's own position.
def xa_dws_a64_ckpt_end(insts, n, term, st):
    d = xa_cmod_xcmdbg(nth(2, st))
    if (not vecp(d)):
        return st
    else:
        src = (xa_air_inst_src(xa_air_v_inst_at(insts, n)) if ((n < xa_air_v_ninsts(insts)) and (not (xa_air_inst_src(xa_air_v_inst_at(insts, n)) is None))) else (xa_air_term_src(term) if ((not (term is None)) and (not (xa_air_term_src(term) is None))) else None))
        if (src is None):
            return st
        else:
            return [
                nth(0, st),
                nth(1, st),
                xa_cmod_upd(
                    nth(2, st),
                    _dbg,
                    [al_at(d, 0), al_at(d, 1), cons([nth(0, st), nth(1, st), src], al_at(d, 2))]
                )
            ]

# Store the freshly lowered AArch64 instruction -> position map `dm` in slot 2 of `cmod`'s `:dbg` vector so the
# post-peephole pass can attach `xdbg_*` labels without changing `xa-be-a64-emit-fn-body-ex`'s return shape.
def xa_dws_a64_save_map(cmod, dm):
    d = xa_cmod_xcmdbg(cmod)
    if (not vecp(d)):
        return cmod
    else:
        return xa_cmod_upd(cmod, _dbg, [al_at(d, 0), al_at(d, 1), dm])

# True for an AArch64 IR entry that is a label, alignment directive or inline data word rather than an instruction.
def xa_dws_a64_non_ins_p(ins):
    return (
        True
        if (not pairp(ins))
        else (
            lambda op:
                (
                    al_eq(op, sym("lbl")) or
                    (
                        al_eq(op, sym("align8")) or
                        (
                            al_eq(op, sym("align16")) or
                            (
                                al_eq(op, sym("align32")) or
                                (
                                    al_eq(op, sym("zeros")) or
                                    (
                                        al_eq(op, sym("u64")) or
                                        (al_eq(op, sym("u64-lbl")) or (al_eq(op, sym("bytes")) or al_eq(op, sym("air-mark"))))
                                    )
                                )
                            )
                        )
                    )
                )
        )(head(ins))
    )

# Final AArch64 IR `ir` of function `fn-lbl` with its zero-size `(lbl "xdbg_<fn>_<k>_<src>")` statement labels
# (`ir` unchanged when `-g` is off or `cmod` holds no instruction position map).
def xa_dws_a64_label(ir, cmod, fn_lbl):
    d = xa_cmod_xcmdbg(cmod)
    if ((not vecp(d)) or (not mapp(al_at(d, 2))) or (not pairp(ir))):
        return ir
    else:
        fl = (fn_lbl if stringp(fn_lbl) else format_sexp(fn_lbl))
        return cons(head(ir), xa_dws_a64_label_loop(tail(ir), al_at(d, 2), fl, None, 0, None))

# Walk final AArch64 IR, inserting `(lbl "xdbg_<fn>_<k>_<src>")` wherever the instruction's position changes.
def xa_dws_a64_label_loop(xs, dm, fl, cur, k, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        if al_truthy(xa_dws_a64_non_ins_p(ins)):
            return xa_dws_a64_label_loop(tail(xs), dm, fl, cur, k, cons(ins, acc))
        else:
            hit = xa_dws_take_eq(dm.get(ins), ins, None)
            src = (None if (hit is None) else head(hit))
            dm1 = (dm if (hit is None) else map_put(dm, ins, tail(hit)))
            if ((src is None) or al_eq(src, cur)):
                return xa_dws_a64_label_loop(tail(xs), dm1, fl, cur, k, cons(ins, acc))
            else:
                return xa_dws_a64_label_loop(tail(xs), dm1, fl, src, al_wrap((k + 1)), cons(
                    ins,
                    cons(
                        [sym("lbl"), xa_dw_join(["xdbg_", fl, "_", number_to_string(k), "_", number_to_string(src)])],
                        acc
                    )
                ))

# Parse `xdbg_<fn>_<k>_<src>`: `(k . src)`, or nil for any other label.
def xa_dws_parse_label(l):
    if (not (stringp(l) and al_truthy(xa_dw_prefix_p(l, "xdbg_")))):
        return None
    else:
        u2 = xa_dws_last_us(l, al_wrap((al_len(l) - 1)))
        u1 = (xa_dws_last_us(l, al_wrap((u2 - 1))) if (u2 > 0) else -1)
        if (u1 < 5):
            return None
        else:
            k = xa_dw_digits(al_sub(l, al_wrap((u1 + 1)), u2), 0)
            src = xa_dw_digits(l, al_wrap((u2 + 1)))
            if ((k is None) or (src is None)):
                return None
            else:
                return cons(k, src)

# Index of the last `_` at or before `i`, or -1.
def xa_dws_last_us(s, i):
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 95):
        return i
    else:
        return xa_dws_last_us(s, al_wrap((i - 1)))

# Address -> `(k . src)` map of the `xdbg_*` labels of `lbls` in `[lo, hi)`; at one address the label with the
# larger k (the later one, which the following bytes belong to) wins.
def xa_dws_label_map(lbls, tbl, lo, hi, m):
    if (lbls is None):
        return m
    else:
        l = head(lbls)
        ks = xa_dws_parse_label(l)
        a = (None if (ks is None) else xa_dw_lbl_addr(tbl.get(l)))
        old = (m.get(a) if numberp(a) else None)
        return xa_dws_label_map(tail(lbls), tbl, lo, hi, (
            map_put(m, a, ks)
            if (numberp(a) and (a >= lo) and (a < hi) and ((old is None) or (head(ks) > head(old))))
            else m
        ))

# Ascending `(addr . src)` statement rows from the final label table `tbl`, code range `[lo, hi)`.
def xa_dws_label_rows(tbl, lo, hi):
    m = xa_dws_label_map(map_keys(tbl), tbl, lo, hi, {})
    return xa_dws_rows_of(xa_dwc_isort(map_keys(m)), m, None)

# `(addr . src)` of the ascending addresses `as` from the address -> `(k . src)` map `m`.
def xa_dws_rows_of(as_, m, acc):
    if (as_ is None):
        return reverse(acc)
    else:
        return xa_dws_rows_of(tail(as_), m, cons(cons(head(as_), tail(m.get(head(as_)))), acc))

