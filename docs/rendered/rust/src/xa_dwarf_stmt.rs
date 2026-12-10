// [Alien pure view (rust) | 57 fns, 0 structs | 2 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Pack a file index and a 1-based line into a source position.
pub fn xa_dws_src(file: Val, line: Val) -> Val {
    al_wrap((al_wrap((file * 16777216)) + line))
}

/// File index of a source position.
pub fn xa_dws_src_file(src: Val) -> Val {
    (src >> 24)
}

/// Line of a source position.
pub fn xa_dws_src_line(src: Val) -> Val {
    (src & 16777215)
}

/// Number of elements of the proper part of a list.
pub fn xa_dws_plen(xs: Val, n: Val) -> Val {
    if pairp(xs) {
        xa_dws_plen(tail(xs), al_wrap((n + 1)))
    } else {
        n
    }
}

/// Bucket key of a list form: `(head-name length signature)`, head-name "" for a non-symbol head, the signature
/// summarizing its first four arguments (symbols by name, numbers, a marker for anything else), so the structurally
/// equal forms the lookup needs share a key while unrelated forms of one shape (a deep `(fx+ (fx+ ...) v)` chain)
/// mostly do not.
pub fn xa_dws_key(form: Val) -> Val {
    vec![
        (if symbolp(head(form)) { symbol_to_string(head(form)) } else { "" }),
        xa_dws_plen(form, 0),
        xa_dws_sig(tail(form), 4, None)
    ]
}

/// Signature string of up to `k` elements of `xs`.
pub fn xa_dws_sig(xs: Val, k: Val, acc: Val) -> Val {
    if ((k <= 0) || (!pairp(xs))) {
        xa_dw_join(reverse(acc))
    } else {
        let x = head(xs);
        xa_dws_sig(tail(xs), al_wrap((k - 1)), cons(
            (if symbolp(x) { concat(symbol_to_string(x), " ") } else { (if numberp(x) { concat(x.to_string(), " ") } else { (if pairp(x) { "( " } else { (if x.is_none() { "n " } else { "? " }) }) }) }),
            acc
        ))
    }
}

/// True when forms `a` and `b` are structurally equal, compared level by level (the atoms of a list before its
/// sublists, so unrelated deep chains differ at once) with an explicit worklist and at most 4096 compared nodes
/// (nil beyond that: such a form keeps the enclosing position). Never recurses on the depth of the forms.
pub fn xa_dws_same_p(a: Val, b: Val) -> Val {
    xa_dws_same_loop(vec![cons(a, b)], 4096)
}

/// Compare the pairs of the worklist `wl` within `budget` nodes.
pub fn xa_dws_same_loop(wl: Val, budget: Val) -> Val {
    if wl.is_none() {
        true
    } else if (budget <= 0) {
        None
    } else {
        let x = head(head(wl));
        let y = tail(head(wl));
        if al_eq(x, y) {
            xa_dws_same_loop(tail(wl), al_wrap((budget - 1)))
        } else if (pairp(x) && pairp(y)) {
            let r = xa_dws_same_level(x, y, tail(wl), al_wrap((budget - 1)));
            if r.is_none() {
                None
            } else {
                xa_dws_same_loop(head(r), tail(r))
            }
        } else if (pairp(x) || pairp(y) || vecp(x) || vecp(y)) {
            None
        } else if (x == y) {
            xa_dws_same_loop(tail(wl), al_wrap((budget - 1)))
        } else {
            None
        }
    }
}

/// Match the elements of lists `x` and `y` one level deep: atoms now, sublist pairs queued onto `wl`. Returns
/// `(worklist . budget)`, or nil on a mismatch (different lengths, an atom against a list, unequal atoms).
pub fn xa_dws_same_level(x: Val, y: Val, wl: Val, budget: Val) -> Val {
    if (budget < 0) {
        None
    } else if (pairp(x) && pairp(y)) {
        let a = head(x);
        let b = head(y);
        if (pairp(a) && pairp(b)) {
            xa_dws_same_level(tail(x), tail(y), cons(cons(a, b), wl), al_wrap((budget - 1)))
        } else if (pairp(a) || pairp(b) || vecp(a) || vecp(b)) {
            if (vecp(a) && vecp(b) && (a == b)) {
                xa_dws_same_level(tail(x), tail(y), wl, al_wrap((budget - 1)))
            } else {
                None
            }
        } else if (al_eq(a, b) || (a == b)) {
            xa_dws_same_level(tail(x), tail(y), wl, al_wrap((budget - 1)))
        } else {
            None
        }
    } else if (pairp(x) || pairp(y)) {
        None
    } else if (al_eq(x, y) || (x == y)) {
        cons(wl, budget)
    } else {
        None
    }
}

/// Line of offset `to` given that offset `from` is on line `line` (counts the newlines in between).
pub fn xa_dws_line_at(s: Val, from: Val, to: Val, line: Val) -> Val {
    let nl = string_find(s, "\n", from);
    if ((nl < 0) || (nl >= to)) {
        line
    } else {
        xa_dws_line_at(s, al_wrap((nl + 1)), to, al_wrap((line + 1)))
    }
}

/// Lowercased name of a symbol, or nil.
pub fn xa_dws_sym_name(x: Val) -> Val {
    if symbolp(x) {
        string_downcase(symbol_to_string(x))
    } else {
        None
    }
}

/// The defined name of a `def`-like form: its plain symbol, or the first symbol of a generic header list.
pub fn xa_dws_def_name(form: Val) -> Val {
    let h = (if pairp(tail(form)) { head(tail(form)) } else { None });
    if symbolp(h) {
        xa_dws_sym_name(h)
    } else if pairp(h) {
        xa_dws_sym_name(head(h))
    } else {
        None
    }
}

/// Context for the elements of list form `form` met in context `ctx`: inside a function (a name string) everything
/// stays in it; at top level, or in a module or impl body (`#(mod pfx)` / `#(impl tr ty)`), a definition opens its
/// function, `module` and `impl` forms open their bodies, and anything else records nothing.
pub fn xa_dws_child_ctx(form: Val, ctx: Val) -> Val {
    let hd = xa_dws_sym_name(head(form));
    if stringp(ctx) {
        ctx
    } else if hd.is_none() {
        None
    } else if al_truthy(&(xa_dw_def_head_p(hd))) {
        let nm = xa_dws_def_name(form);
        if nm.is_none() {
            None
        } else if ctx.is_none() {
            nm
        } else if al_eq(al_at(ctx, 0), sym("mod")) {
            concat(al_at(ctx, 1), nm)
        } else {
            xa_tr_impl_name(al_at(ctx, 1), al_at(ctx, 2), nm)
        }
    } else if ((hd == "module") && ctx.is_none()) {
        let m = xa_dws_def_name(form);
        if m.is_none() {
            None
        } else {
            vec![sym("mod"), concat(m, "/")]
        }
    } else if ((hd == "impl") &&
        pairp(tail(form)) &&
        pairp(head(tail(form))) &&
        pairp(tail(head(tail(form))))) {
        let tr = xa_dws_sym_name(head(head(tail(form))));
        let ty = xa_dws_sym_name(head(tail(head(tail(form)))));
        if (al_truthy(&(tr)) && al_truthy(&(ty))) {
            vec![sym("impl"), tr, ty]
        } else {
            None
        }
    } else {
        None
    }
}

/// True when `form` is the reader's expansion of the quote prefix at `q` (`'x`, backquote, `,x`, `,@x`).
pub fn xa_dws_quote_p(form: Val, c: Val) -> Val {
    let hd = xa_dws_sym_name(head(form));
    (
        pairp(tail(form)) &&
        (
            tail(tail(form)).is_none() &&
            (
                ((c == 39) && (hd == "quote")) ||
                (
                    ((c == 96) && (hd == "quasiquote")) ||
                    ((c == 44) && ((hd == "unquote") || (hd == "unquote-splicing")))
                )
            )
        )
    )
}

/// Visit datum `form` of context `ctx` whose text starts at or after `p` (`stk` the open frames, `lp`/`ln` the last
/// offset whose line is known, `acc` the reversed records `(owner form src)`, a def's own record having form nil).
/// Returns `#(end lp ln acc)` once the frames close, or nil when the text and the forms disagree.
pub fn xa_dws_visit(form: Val, ctx: Val, s: Val, n: Val, fi: Val, p: Val, stk: Val, lp: Val, ln: Val, acc: Val) -> Val {
    let q = xa_dw_skip_ws(s, p, n);
    if (q >= n) {
        None
    } else {
        let c = al_at(s, q);
        if (!pairp(form)) {
            xa_dws_step(s, n, fi, xa_dw_skip_datum(s, q, n, 0), stk, lp, ln, acc)
        } else if (c == 40) {
            let ln2 = xa_dws_line_at(s, lp, q, ln);
            let src = xa_dws_src(fi, ln2);
            let cctx = xa_dws_child_ctx(form, ctx);
            let acc1 = (if stringp(ctx) { cons(vec![ctx, form, src], acc) } else { acc });
            let acc2 = (if (stringp(cctx) && (!stringp(ctx))) { cons(vec![cctx, None, src], acc1) } else { acc1 });
            xa_dws_step(s, n, fi, al_wrap((q + 1)), cons(vec![0, form, cctx], stk), q, ln2, acc2)
        } else if al_truthy(&(xa_dws_quote_p(form, c))) {
            let ln2 = xa_dws_line_at(s, lp, q, ln);
            let acc1 = (if stringp(ctx) { cons(vec![ctx, form, xa_dws_src(fi, ln2)], acc) } else { acc });
            let w = if ((c == 44) && (al_wrap((q + 1)) < n) && (al_at(s, al_wrap((q + 1))) == 64)) {
                2
            } else {
                1
            };
            xa_dws_visit(head(tail(form)), ctx, s, n, fi, al_wrap((q + w)), cons(vec![1, None, ctx], stk), q, ln2, acc1)
        } else {
            None
        }
    }
}

/// Continue the walk after a datum ends at `p`: the next element of the innermost open list, its closing
/// parenthesis, the dotted tail before it, or the end of a quote wrapper. A bare `.` is checked first: the reader
/// folds `(a . nil)` into `(a)`, `(a . (b c))` into `(a b c)` and `(a . ,x)` into `(a unquote x)`, so the datum after
/// the dot is the whole remaining list (or atom), whatever shape it now has.
pub fn xa_dws_step(s: Val, n: Val, fi: Val, p: Val, stk: Val, lp: Val, ln: Val, acc: Val) -> Val {
    if stk.is_none() {
        vec![p, lp, ln, acc]
    } else {
        let fr = head(stk);
        if (al_at(fr, 0) == 1) {
            xa_dws_step(s, n, fi, p, tail(stk), lp, ln, acc)
        } else {
            let rest = al_at(fr, 1);
            let q = xa_dw_skip_ws(s, p, n);
            if (q >= n) {
                None
            } else if al_truthy(&(xa_dws_bare_dot_p(s, q, n))) {
                xa_dws_visit(rest, al_at(fr, 2), s, n, fi, al_wrap((q + 1)), cons(vec![0, None, al_at(fr, 2)], tail(stk)), lp, ln, acc)
            } else if pairp(rest) {
                xa_dws_visit(head(rest), al_at(fr, 2), s, n, fi, p, cons(vec![0, tail(rest), al_at(fr, 2)], tail(stk)), lp, ln, acc)
            } else if rest.is_none() {
                if (al_at(s, q) == 41) {
                    xa_dws_step(s, n, fi, al_wrap((q + 1)), tail(stk), lp, ln, acc)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// True when the token at `q` is a bare `.` (the dotted-pair marker): a dot followed by a delimiter or the end.
pub fn xa_dws_bare_dot_p(s: Val, q: Val, n: Val) -> Val {
    if (al_at(s, q) == 46) {
        if (al_wrap((q + 1)) >= n) {
            true
        } else {
            {
                let c = al_at(s, al_wrap((q + 1)));
                (
                    (c <= 32) ||
                    (
                        (c == 40) ||
                        ((c == 41) || ((c == 34) || ((c == 59) || ((c == 39) || ((c == 96) || (c == 44))))))
                    )
                )
            }
        }
    } else {
        None
    }
}

/// Walk the top-level forms of one source text from offset `p`; the reversed records. A top-level form the walk
/// cannot follow keeps no records of its own and the text is skipped one datum ahead, so the other forms keep theirs.
pub fn xa_dws_walk_top(forms: Val, s: Val, n: Val, fi: Val, p: Val, lp: Val, ln: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let r = xa_dws_visit(head(forms), None, s, n, fi, p, None, lp, ln, acc);
        if r.is_none() {
            let q = xa_dw_skip_ws(s, p, n);
            if (q >= n) {
                acc
            } else {
                xa_dws_walk_top(tail(forms), s, n, fi, xa_dw_skip_datum(s, q, n, 0), lp, ln, acc)
            }
        } else {
            xa_dws_walk_top(tail(forms), s, n, fi, al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
        }
    }
}

/// Position records of source text `s` (file index `fi`): reversed `(owner form src)`, nil when unreadable.
pub fn xa_dws_source_recs(s: Val, fi: Val) -> Val {
    let n = s.len();
    let start = if ((n >= 2) && al_truthy(&(string_eq_at(s, 0, "#!")))) {
        xa_std_tok_comment(s, 2, n)
    } else {
        0
    };
    let pr = xa_std_parse_lisp_try(s);
    if (!(al_eq(pr[0], sym("ok")))) {
        None
    } else {
        xa_dws_walk_top(pr[1], s, n, fi, start, 0, 1, None)
    }
}

/// Add the records `recs` (latest first) to the tables `tb`: a def record sets the function's def position (the
/// earliest record wins, i.e. the later definition, as the compiler keeps it), a form record joins its bucket.
pub fn xa_dws_add_recs(recs: Val, tb: Val) -> Val {
    if recs.is_none() {
        tb
    } else {
        let r = head(recs);
        let owner = head(r);
        let form = head(tail(r));
        let src = nth(2, r);
        let cur = tb.get(owner);
        let dsrc = (if cur.is_none() { None } else { al_at(cur, 0) });
        let km = (if cur.is_none() { HashMap::new() } else { al_at(cur, 1) });
        xa_dws_add_recs(tail(recs), map_put(tb, owner, if form.is_none() {
            vec![(if dsrc.is_none() { src } else { dsrc }), km]
        } else {
            {
                let k = xa_dws_key(form);
                vec![dsrc, map_put(km, k, cons(cons(form, src), km.get(k)))]
            }
        }))
    }
}

/// Read every program source of `paths` (file indices from 1) into the function -> `#(def-src keymap)` tables.
// !caps: (!fs-ro !try)
pub fn xa_dws_tables(paths: Val, fi: Val, tb: Val) -> Val {
    if paths.is_none() {
        tb
    } else {
        let r = xa_try(
            (|| {
                read_file(head(paths))
            })
        );
        let txt = (if (al_eq(al_at(r, 0), sym("ok")) && stringp(al_at(r, 1))) { al_at(r, 1) } else { None });
        xa_dws_tables(tail(paths), al_wrap((fi + 1)), (if txt.is_none() { tb } else { xa_dws_add_recs(xa_dws_source_recs(txt, fi), tb) }))
    }
}

/// The `-g` debug context stored on the compiler module: `#(xa-dwarf tables checkpoints)` for program sources `paths`.
// !caps: (!fs-ro !try)
pub fn xa_dws_ctx(paths: Val) -> Val {
    vec![sym("xa-dwarf"), xa_dws_tables(paths, 1, HashMap::new()), None]
}

/// Debug info of definition `fname` under `-g`: its own table, else that of its source owner (lambda owner or generic
/// function of a trait specialization); nil without `-g` or when the function has no table.
pub fn xa_dws_def_info(fname: Val, cmod: Val) -> Val {
    let d = xa_cmod_xcmdbg(cmod);
    if (!vecp(d)) {
        None
    } else {
        let hit = (al_at(d, 1)).get(fname);
        if hit.is_none() {
            (al_at(d, 1)).get(xa_dw_line_key(fname))
        } else {
            hit
        }
    }
}

/// Definition record `def` with field 13 set to the `-g` debug info of `fname` (unchanged when there is none).
pub fn xa_dws_def_with_info(def: Val, fname: Val, cmod: Val) -> Val {
    let info = xa_dws_def_info(fname, cmod);
    if (info.is_none() || (al_at(info, 0)).is_none()) {
        def
    } else {
        append(def, vec![info])
    }
}

/// Rebuilt definition record `nd` with the debug field 13 of the original record `d` carried over (fields up to 12
/// padded with nil), for the passes that keep only the first fields.
pub fn xa_dws_def_keep(d: Val, nd: Val) -> Val {
    if (xa_list_len(d) > 13) {
        xa_dws_pad13(nd, 0, nth(13, d), None)
    } else {
        nd
    }
}

/// The first 13 fields of `xs` (nil-padded) followed by `info`.
pub fn xa_dws_pad13(xs: Val, i: Val, info: Val, acc: Val) -> Val {
    if (i >= 13) {
        reverse(cons(info, acc))
    } else {
        xa_dws_pad13((if pairp(xs) { tail(xs) } else { None }), al_wrap((i + 1)), info, cons((if pairp(xs) { head(xs) } else { None }), acc))
    }
}

/// Best candidate position of `form` among `cs`: the nearest at or after the current position `cur`, else the
/// nearest before it; nil when no candidate is structurally equal.
pub fn xa_dws_pick(cs: Val, form: Val, cur: Val, after: Val, before: Val) -> Val {
    if cs.is_none() {
        if after.is_none() {
            before
        } else {
            after
        }
    } else {
        let c = head(cs);
        if (!(al_truthy(&(xa_dws_same_p(head(c), form))))) {
            xa_dws_pick(tail(cs), form, cur, after, before)
        } else {
            let s = tail(c);
            if (s >= cur) {
                xa_dws_pick(tail(cs), form, cur, (if (after.is_none() || (s < after)) { s } else { after }), before)
            } else {
                xa_dws_pick(tail(cs), form, cur, after, (if (before.is_none() || (s > before)) { s } else { before }))
            }
        }
    }
}

/// Source position of list form `form` for the debug slot `d`, or nil when it has no different known line.
pub fn xa_dws_l_src(form: Val, d: Val) -> Val {
    let cs = (al_at(d, 1)).get(xa_dws_key(form));
    let s = (if cs.is_none() { None } else { xa_dws_pick(cs, form, al_at(d, 0), None, None) });
    if (s.is_none() || (s == al_at(d, 0))) {
        None
    } else {
        s
    }
}

/// `-g` twin of the list arm of `xa-air-l-eval`: lower `expr` at its own line when it has one.
pub fn xa_dws_l_eval_call(expr: Val, env: Val, in_tail: Val, want_mv: Val, kstk: Val, st: Val) -> Val {
    let d = xa_air_l_st_dbg(st);
    let s = xa_dws_l_src(expr, d);
    if s.is_none() {
        xa_air_l_eval_call(expr, env, in_tail, want_mv, kstk, st)
    } else {
        xa_air_l_eval_call(
            expr,
            env,
            in_tail,
            want_mv,
            cons(vec![sym("dbg-src"), al_at(d, 0)], kstk),
            xa_air_l_st_set_dbg(st, vec![s, al_at(d, 1)])
        )
    }
}

/// `-g` twin of `xa-air-l-eval-cond`: lower a branch condition at its own line when it has one.
pub fn xa_dws_l_eval_cond(test: Val, env: Val, true_blk: Val, false_blk: Val, allow_t: Val, allow_f: Val, kstk: Val, st: Val) -> Val {
    let d = xa_air_l_st_dbg(st);
    let s = (if pairp(test) { xa_dws_l_src(test, d) } else { None });
    if s.is_none() {
        xa_air_l_eval_cond_at(test, env, true_blk, false_blk, allow_t, allow_f, kstk, st)
    } else {
        xa_air_l_eval_cond_at(
            test,
            env,
            true_blk,
            false_blk,
            allow_t,
            allow_f,
            cons(vec![sym("dbg-src"), al_at(d, 0)], kstk),
            xa_air_l_st_set_dbg(st, vec![s, al_at(d, 1)])
        )
    }
}

/// Restore the current source position `src` saved by a `dbg-src` frame.
pub fn xa_dws_l_restore(st: Val, src: Val) -> Val {
    let d = xa_air_l_st_dbg(st);
    if d.is_none() {
        st
    } else {
        xa_air_l_st_set_dbg(st, vec![src, al_at(d, 1)])
    }
}

/// Instruction `ins` stamped with the current position of debug slot `d` when it has no `src` yet.
pub fn xa_dws_l_stamp(ins: Val, d: Val) -> Val {
    let is_inst = if vecp(ins) {
        al_eq(ins[0], sym("air-inst"))
    } else {
        (pairp(ins) && al_eq(head(ins), sym("air-inst")))
    };
    if ((!al_truthy(&(is_inst))) || (al_at(d, 0)).is_none() || (!xa_air_inst_src(ins).is_none())) {
        ins
    } else {
        xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            xa_air_inst_op(ins),
            xa_air_inst_args(ins),
            xa_air_inst_facts(ins),
            al_at(d, 0),
            xa_air_inst_attrs(ins)
        )
    }
}

/// Terminator `term` stamped with the current position of debug slot `d` when it has no `src` yet.
pub fn xa_dws_l_stamp_term(term: Val, d: Val) -> Val {
    let is_term = if vecp(term) {
        al_eq(term[0], sym("air-term"))
    } else {
        (pairp(term) && al_eq(head(term), sym("air-term")))
    };
    if ((!al_truthy(&(is_term))) || (al_at(d, 0)).is_none() || (!xa_air_term_src(term).is_none())) {
        term
    } else {
        xa_air_mk_term(xa_air_term_op(term), xa_air_term_args(term), al_at(d, 0), xa_air_term_attrs(term))
    }
}

/// Compiler module `cmod` with an empty checkpoint list (unchanged when `-g` is off or the list is empty).
pub fn xa_dws_x64_reset(cmod: Val) -> Val {
    let d = xa_cmod_xcmdbg(cmod);
    if ((!vecp(d)) || (al_at(d, 2)).is_none()) {
        cmod
    } else {
        xa_cmod_upd(cmod, _dbg, vec![al_at(d, 0), al_at(d, 1), None])
    }
}

/// Codegen state `st` with a checkpoint for AIR-L instruction `i` of `insts` (unchanged without `-g` or position).
pub fn xa_dws_x64_ckpt_at(insts: Val, i: Val, st: Val) -> Val {
    let d = xa_cmod_xcmdbg(nth(2, st));
    if (!vecp(d)) {
        st
    } else {
        let src = xa_air_inst_src(xa_air_v_inst_at(insts, i));
        if src.is_none() {
            st
        } else {
            vec![
                nth(0, st),
                nth(1, st),
                xa_cmod_upd(
                    nth(2, st),
                    _dbg,
                    vec![al_at(d, 0), al_at(d, 1), cons(vec![nth(0, st), nth(1, st), src], al_at(d, 2))]
                )
            ]
        }
    }
}

/// Checkpoint at the end of a block's separately lowered instructions: the first instruction fused into the
/// terminator, when there is one.
pub fn xa_dws_x64_ckpt_end(insts: Val, n: Val, st: Val) -> Val {
    if ((!(vecp(xa_cmod_xcmdbg(nth(2, st))))) || (n >= xa_air_v_ninsts(insts))) {
        st
    } else {
        xa_dws_x64_ckpt_at(insts, n, st)
    }
}

/// `(instruction . src)` pairs of the reversed IR list `pos`, split by the checkpoints `ks` (latest first) whose
/// list `w` (0 hot, 1 cold) marks where each one began; prepended to `acc` in program order.
pub fn xa_dws_x64_assign(pos: Val, ks: Val, w: Val, acc: Val) -> Val {
    if (ks.is_none() || (!pairp(pos))) {
        acc
    } else if al_eq(pos, nth(w, head(ks))) {
        xa_dws_x64_assign(pos, tail(ks), w, acc)
    } else {
        xa_dws_x64_assign(tail(pos), ks, w, cons(cons(head(pos), nth(2, head(ks))), acc))
    }
}

/// Bucket the `(instruction . src)` pairs `rev` (reverse program order) by instruction content.
pub fn xa_dws_x64_bucket(rev: Val, m: Val) -> Val {
    if rev.is_none() {
        m
    } else {
        let ins = head(head(rev));
        xa_dws_x64_bucket(tail(rev), map_put(m, ins, cons(head(rev), m.get(ins))))
    }
}

/// The content -> `(object . src)` map of one function's freshly lowered IR `st3`, or nil without `-g`.
pub fn xa_dws_x64_map(st3: Val) -> Val {
    let d = xa_cmod_xcmdbg(nth(2, st3));
    if ((!vecp(d)) || (al_at(d, 2)).is_none()) {
        None
    } else {
        let hot = xa_dws_x64_assign(nth(0, st3), al_at(d, 2), 0, None);
        let cold = xa_dws_x64_assign(nth(1, st3), al_at(d, 2), 1, None);
        xa_dws_x64_bucket(reverse(append(hot, cold)), HashMap::new())
    }
}

/// Remove the entry for object `ins` from bucket `es`: `(src . remaining)`, or nil when absent.
pub fn xa_dws_take_eq(es: Val, ins: Val, pre: Val) -> Val {
    if es.is_none() {
        None
    } else if al_eq(head(head(es)), ins) {
        cons(tail(head(es)), xa_rev_prepend(pre, tail(es)))
    } else {
        xa_dws_take_eq(tail(es), ins, cons(head(es), pre))
    }
}

/// Final IR `ir` of function `fn-lbl` with its `xdbg_*` labels and, right after the entry label, the marker label
/// `xdbg_<fn>_m` that tells the production peephole to look past them (`ir` unchanged when `dm` is nil).
pub fn xa_dws_x64_label(ir: Val, dm: Val, fn_lbl: Val) -> Val {
    if (dm.is_none() || (!pairp(ir))) {
        ir
    } else {
        let fl = (if stringp(fn_lbl) { fn_lbl } else { format_sexp(fn_lbl) });
        let out = xa_dws_x64_label_loop(tail(ir), dm, fl, None, 0, None);
        cons(head(ir), cons(vec![0, xa_dw_join(vec!["xdbg_", fl, "_m"])], out))
    }
}

/// Walk the final IR, inserting a label wherever the instruction's position differs from `cur`. Never before a
/// tail-call store (op 150): the encoder fuses it with the instruction before it unless a label intervenes.
pub fn xa_dws_x64_label_loop(xs: Val, dm: Val, fl: Val, cur: Val, k: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        if ((!pairp(ins)) || al_eq(head(ins), 0) || al_eq(head(ins), 150)) {
            xa_dws_x64_label_loop(tail(xs), dm, fl, cur, k, cons(ins, acc))
        } else {
            let hit = xa_dws_take_eq(dm.get(ins), ins, None);
            let src = (if hit.is_none() { None } else { head(hit) });
            let dm1 = (if hit.is_none() { dm } else { map_put(dm, ins, tail(hit)) });
            if (src.is_none() || al_eq(src, cur)) {
                xa_dws_x64_label_loop(tail(xs), dm1, fl, cur, k, cons(ins, acc))
            } else {
                xa_dws_x64_label_loop(tail(xs), dm1, fl, src, al_wrap((k + 1)), cons(
                    ins,
                    cons(
                        vec![0, xa_dw_join(vec!["xdbg_", fl, "_", number_to_string(k), "_", number_to_string(src)])],
                        acc
                    )
                ))
            }
        }
    }
}

/// True for a `-g` statement or marker label instruction.
pub fn xa_dws_dbg_label_p(ins: Val) -> Val {
    if pairp(ins) {
        if al_eq(head(ins), 0) {
            if pairp(tail(ins)) {
                (if stringp(head(tail(ins))) { xa_dw_prefix_p(head(tail(ins)), "xdbg_") } else { None })
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// True when function IR `insts` carries `-g` statement labels (the marker label right after its entry label, which
/// may follow an entry align16/align32).
pub fn xa_dws_ir_marked_p(insts: Val) -> Val {
    if (pairp(insts) &&
        pairp(head(insts)) &&
        ((head(insts) == vec![51]) || (head(insts) == vec![191]))) {
        xa_dws_ir_marked_p(tail(insts))
    } else {
        if pairp(insts) {
            (if pairp(tail(insts)) { xa_dws_dbg_label_p(head(tail(insts))) } else { None })
        } else {
            None
        }
    }
}

/// Remove the statement labels of `xs`: `(stripped . anchors)`, anchors mapping instruction content to the
/// `(object . labels)` entries (program order) of the instructions they preceded.
pub fn xa_dws_split(xs: Val, pend: Val, acc: Val, m: Val) -> Val {
    if xs.is_none() {
        cons(reverse(acc), m)
    } else if al_truthy(&(xa_dws_dbg_label_p(head(xs)))) {
        xa_dws_split(tail(xs), cons(head(xs), pend), acc, m)
    } else if (pend.is_none() || (!pairp(head(xs))) || al_eq(head(head(xs)), 0)) {
        xa_dws_split(tail(xs), pend, cons(head(xs), acc), m)
    } else {
        let ins = head(xs);
        xa_dws_split(tail(xs), None, cons(ins, acc), map_put(m, ins, append(m.get(ins), vec![cons(ins, reverse(pend))])))
    }
}

/// Put the anchored labels of `m` back before their instruction objects in the peephole output `xs`.
pub fn xa_dws_merge(xs: Val, m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        if ((!pairp(ins)) || al_eq(head(ins), 0)) {
            xa_dws_merge(tail(xs), m, cons(ins, acc))
        } else {
            let hit = xa_dws_take_eq(m.get(ins), ins, None);
            if hit.is_none() {
                xa_dws_merge(tail(xs), m, cons(ins, acc))
            } else {
                xa_dws_merge(tail(xs), map_put(m, ins, tail(hit)), cons(ins, xa_rev_prepend(head(hit), acc)))
            }
        }
    }
}

/// The `-O2` (`o2` true) or `-O1` production peephole of marked IR `insts`, statement labels kept in place.
pub fn xa_dws_peep(insts: Val, o2: Val) -> Val {
    let sp = xa_dws_split(tail(tail(insts)), None, None, HashMap::new());
    let plain = cons(head(insts), head(sp));
    let res = (if al_truthy(&(o2)) { xa_peephole_o2(plain) } else { xa_peephole(plain) });
    if pairp(res) {
        cons(head(res), cons(head(tail(insts)), xa_dws_merge(tail(res), tail(sp), None)))
    } else {
        res
    }
}

/// Checkpoint at the end of an AArch64 block's separately lowered instructions: the first instruction fused into the
/// terminator when present, else the terminator's own position.
pub fn xa_dws_a64_ckpt_end(insts: Val, n: Val, term: Val, st: Val) -> Val {
    let d = xa_cmod_xcmdbg(nth(2, st));
    if (!vecp(d)) {
        st
    } else {
        let src = (if ((n < xa_air_v_ninsts(insts)) && (!(xa_air_inst_src(xa_air_v_inst_at(insts, n))).is_none())) { xa_air_inst_src(xa_air_v_inst_at(insts, n)) } else { (if ((!term.is_none()) && (!xa_air_term_src(term).is_none())) { xa_air_term_src(term) } else { None }) });
        if src.is_none() {
            st
        } else {
            vec![
                nth(0, st),
                nth(1, st),
                xa_cmod_upd(
                    nth(2, st),
                    _dbg,
                    vec![al_at(d, 0), al_at(d, 1), cons(vec![nth(0, st), nth(1, st), src], al_at(d, 2))]
                )
            ]
        }
    }
}

/// Store the freshly lowered AArch64 instruction -> position map `dm` in slot 2 of `cmod`'s `:dbg` vector so the
/// post-peephole pass can attach `xdbg_*` labels without changing `xa-be-a64-emit-fn-body-ex`'s return shape.
pub fn xa_dws_a64_save_map(cmod: Val, dm: Val) -> Val {
    let d = xa_cmod_xcmdbg(cmod);
    if (!vecp(d)) {
        cmod
    } else {
        xa_cmod_upd(cmod, _dbg, vec![al_at(d, 0), al_at(d, 1), dm])
    }
}

/// True for an AArch64 IR entry that is a label, alignment directive or inline data word rather than an instruction.
pub fn xa_dws_a64_non_ins_p(ins: Val) -> Val {
    if (!pairp(ins)) {
        true
    } else {
        {
            let op = head(ins);
            (
                al_eq(op, sym("lbl")) ||
                (
                    al_eq(op, sym("align8")) ||
                    (
                        al_eq(op, sym("align16")) ||
                        (
                            al_eq(op, sym("align32")) ||
                            (
                                al_eq(op, sym("zeros")) ||
                                (
                                    al_eq(op, sym("u64")) ||
                                    (al_eq(op, sym("u64-lbl")) || (al_eq(op, sym("bytes")) || al_eq(op, sym("air-mark"))))
                                )
                            )
                        )
                    )
                )
            )
        }
    }
}

/// Final AArch64 IR `ir` of function `fn-lbl` with its zero-size `(lbl "xdbg_<fn>_<k>_<src>")` statement labels
/// (`ir` unchanged when `-g` is off or `cmod` holds no instruction position map).
pub fn xa_dws_a64_label(ir: Val, cmod: Val, fn_lbl: Val) -> Val {
    let d = xa_cmod_xcmdbg(cmod);
    if ((!vecp(d)) || (!(mapp(al_at(d, 2)))) || (!pairp(ir))) {
        ir
    } else {
        let fl = (if stringp(fn_lbl) { fn_lbl } else { format_sexp(fn_lbl) });
        cons(head(ir), xa_dws_a64_label_loop(tail(ir), al_at(d, 2), fl, None, 0, None))
    }
}

/// Walk final AArch64 IR, inserting `(lbl "xdbg_<fn>_<k>_<src>")` wherever the instruction's position changes.
pub fn xa_dws_a64_label_loop(xs: Val, dm: Val, fl: Val, cur: Val, k: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        if al_truthy(&(xa_dws_a64_non_ins_p(ins))) {
            xa_dws_a64_label_loop(tail(xs), dm, fl, cur, k, cons(ins, acc))
        } else {
            let hit = xa_dws_take_eq(dm.get(ins), ins, None);
            let src = (if hit.is_none() { None } else { head(hit) });
            let dm1 = (if hit.is_none() { dm } else { map_put(dm, ins, tail(hit)) });
            if (src.is_none() || al_eq(src, cur)) {
                xa_dws_a64_label_loop(tail(xs), dm1, fl, cur, k, cons(ins, acc))
            } else {
                xa_dws_a64_label_loop(tail(xs), dm1, fl, src, al_wrap((k + 1)), cons(
                    ins,
                    cons(
                        vec![
                            sym("lbl"),
                            xa_dw_join(vec!["xdbg_", fl, "_", number_to_string(k), "_", number_to_string(src)])
                        ],
                        acc
                    )
                ))
            }
        }
    }
}

/// Parse `xdbg_<fn>_<k>_<src>`: `(k . src)`, or nil for any other label.
pub fn xa_dws_parse_label(l: Val) -> Val {
    if (!(stringp(l) && al_truthy(&(xa_dw_prefix_p(l, "xdbg_"))))) {
        None
    } else {
        let u2 = xa_dws_last_us(l, al_wrap((l.len() - 1)));
        let u1 = (if (u2 > 0) { xa_dws_last_us(l, al_wrap((u2 - 1))) } else { -1 });
        if (u1 < 5) {
            None
        } else {
            let k = xa_dw_digits(
                (&l[al_wrap((u1 + 1))..u2] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                0
            );
            let src = xa_dw_digits(l, al_wrap((u2 + 1)));
            if (k.is_none() || src.is_none()) {
                None
            } else {
                cons(k, src)
            }
        }
    }
}

/// Index of the last `_` at or before `i`, or -1.
pub fn xa_dws_last_us(s: Val, i: Val) -> Val {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == 95) {
        i
    } else {
        xa_dws_last_us(s, al_wrap((i - 1)))
    }
}

/// Address -> `(k . src)` map of the `xdbg_*` labels of `lbls` in `[lo, hi)`; at one address the label with the
/// larger k (the later one, which the following bytes belong to) wins.
pub fn xa_dws_label_map(lbls: Val, tbl: Val, lo: Val, hi: Val, m: Val) -> Val {
    if lbls.is_none() {
        m
    } else {
        let l = head(lbls);
        let ks = xa_dws_parse_label(l);
        let a = (if ks.is_none() { None } else { xa_dw_lbl_addr(tbl.get(l)) });
        let old = (if numberp(a) { m.get(a) } else { None });
        xa_dws_label_map(tail(lbls), tbl, lo, hi, if (numberp(a) && (a >= lo) && (a < hi) && (old.is_none() || (head(ks) > head(old)))) {
            map_put(m, a, ks)
        } else {
            m
        })
    }
}

/// Ascending `(addr . src)` statement rows from the final label table `tbl`, code range `[lo, hi)`.
pub fn xa_dws_label_rows(tbl: Val, lo: Val, hi: Val) -> Val {
    let m = xa_dws_label_map(map_keys(tbl), tbl, lo, hi, HashMap::new());
    xa_dws_rows_of(xa_dwc_isort(map_keys(m)), m, None)
}

/// `(addr . src)` of the ascending addresses `as` from the address -> `(k . src)` map `m`.
pub fn xa_dws_rows_of(as_: Val, m: Val, acc: Val) -> Val {
    if as_.is_none() {
        reverse(acc)
    } else {
        xa_dws_rows_of(tail(as_), m, cons(cons(head(as_), tail(m.get(head(as_)))), acc))
    }
}

