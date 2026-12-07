// [Alien pure view (rust) | 126 fns, 0 structs | 0 effectful]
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
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }

/// Tests whether a quasiquote-lowered expression is a compile-time constant eligible for `quote` folding.
pub fn xa_qq_const_p(e: Val) -> Val {
    (
        e.is_none() ||
        (
            al_eq(e, true) ||
            (
                numberp(e) ||
                (
                    stringp(e) ||
                    (pairp(e) && (al_eq(head(e), sym("quote")) && (pairp(tail(e)) && tail(tail(e)).is_none())))
                )
            )
        )
    )
}

/// Extracts the runtime datum from a `quote` form or self-evaluating literal during quasiquote folding.
pub fn xa_qq_const_val(e: Val) -> Val {
    if (pairp(e) && al_eq(head(e), sym("quote"))) {
        nth(1, e)
    } else {
        e
    }
}

/// Smart quasiquote list constructor folding constant pairs into `quote` and coalescing into `list` (<=64
/// args) or `append`.
pub fn xa_qq_mk_cons(a: Val, b: Val) -> Val {
    if (al_truthy(&(xa_qq_const_p(a))) && al_truthy(&(xa_qq_const_p(b)))) {
        vec![sym("quote"), cons(xa_qq_const_val(a), xa_qq_const_val(b))]
    } else if b.is_none() {
        vec![sym("list"), a]
    } else if (pairp(b) && al_eq(head(b), sym("list")) && (xa_list_len(tail(b)) < 64)) {
        cons(sym("list"), cons(a, tail(b)))
    } else if (pairp(b) && al_eq(head(b), sym("list"))) {
        vec![sym("append"), vec![sym("list"), a], b]
    } else if (pairp(b) &&
        al_eq(head(b), sym("append")) &&
        pairp(tail(b)) &&
        pairp(tail(tail(b))) &&
        tail(tail(tail(b))).is_none() &&
        pairp(nth(1, b)) &&
        al_eq(head(nth(1, b)), sym("list"))) {
        if (xa_list_len(tail(nth(1, b))) < 64) {
            vec![sym("append"), cons(sym("list"), cons(a, tail(nth(1, b)))), nth(2, b)]
        } else {
            vec![sym("append"), vec![sym("list"), a], b]
        }
    } else if (pairp(b) && al_eq(head(b), sym("append"))) {
        vec![sym("append"), vec![sym("list"), a], b]
    } else if (pairp(b) &&
        al_eq(head(b), sym("quote")) &&
        pairp(tail(b)) &&
        tail(tail(b)).is_none() &&
        al_truthy(&(xa_proper_list_p(nth(1, b))))) {
        vec![sym("append"), vec![sym("list"), a], b]
    } else {
        vec![sym("cons"), a, b]
    }
}

/// Checks that `quasiquote`, `unquote`, or `unquote-splicing` carries exactly one operand.
pub fn xa_qq_one_arg_p(tl: Val) -> Val {
    (pairp(tl) && tail(tl).is_none())
}

/// Converts a raw vector into a list of its elements for quasiquote lowering.
pub fn xa_qq_vec_to_list(v: Val, i: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        xa_qq_vec_to_list(v, (i - 1), cons(al_vec_ref(v, i), acc))
    }
}

/// Explicit-stack quasiquote element walker for `__xa_vec_lit` templates; handles depth-0 `,@` splicing
/// element-by-element without misinterpreting tail sublists as dotted unquote/quasiquote forms.
pub fn xa_qq_vec_eval(elems: Val, depth: Val, kstk: Val) -> Val {
    if elems.is_none() {
        xa_qq_cont(None, kstk)
    } else {
        let el = head(elems);
        let rest = tail(elems);
        if ((depth == 0) &&
            pairp(el) &&
            symbolp(head(el)) &&
            (string_downcase(head(el).to_string()) == "unquote-splicing")) {
            if xa_qq_one_arg_p(tail(el)).is_none() {
                panic!("{}", "Malformed unquote-splicing: expects 1 argument");
            } else {
                xa_qq_vec_eval(rest, 0, cons(vec![2, nth(1, el)], kstk))
            }
        } else {
            xa_qq_eval(el, depth, cons(vec![5, rest, depth], kstk))
        }
    }
}

/// Explicit-stack quasiquote compiler tracking nesting depth and lowering `,`, `,@`, and `__xa_vec_lit` templates.
pub fn xa_qq_eval(form: Val, depth: Val, kstk: Val) -> Val {
    if vecp(form) {
        xa_qq_vec_eval(xa_qq_vec_to_list(form, (form.len() - 1), None), depth, cons(vec![4, None], kstk))
    } else if pairp(form).is_none() {
        let lit = if (form.is_none() || al_eq(form, true) || numberp(form) || stringp(form)) {
            form
        } else {
            vec![sym("quote"), form]
        };
        xa_qq_cont(lit, kstk)
    } else {
        let hd = head(form);
        let tl = tail(form);
        if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
            if xa_proper_list_p(tl).is_none() {
                panic!("{}", "Malformed vector literal");
            } else {
                xa_qq_vec_eval(tl, depth, cons(vec![4, None], kstk))
            }
        } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "unquote")) {
            if xa_qq_one_arg_p(tl).is_none() {
                panic!("{}", "Malformed unquote: expects 1 argument");
            } else if (depth == 0) {
                xa_qq_cont(head(tl), kstk)
            } else {
                xa_qq_eval(head(tl), (depth - 1), cons(vec![3, sym("unquote")], kstk))
            }
        } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "unquote-splicing")) {
            if xa_qq_one_arg_p(tl).is_none() {
                panic!("{}", "Malformed unquote-splicing: expects 1 argument");
            } else if (depth == 0) {
                panic!("{}", "unquote-splicing (,@) only valid inside list quasiquote");
            } else {
                xa_qq_eval(head(tl), (depth - 1), cons(vec![3, sym("unquote-splicing")], kstk))
            }
        } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "quasiquote")) {
            if xa_qq_one_arg_p(tl).is_none() {
                panic!("{}", "Malformed quasiquote: expects 1 argument");
            } else {
                xa_qq_eval(head(tl), (depth + 1), cons(vec![3, sym("quasiquote")], kstk))
            }
        } else if ((depth == 0) &&
            pairp(hd) &&
            symbolp(head(hd)) &&
            (string_downcase(head(hd).to_string()) == "unquote-splicing")) {
            if xa_qq_one_arg_p(tail(hd)).is_none() {
                panic!("{}", "Malformed unquote-splicing: expects 1 argument");
            } else {
                xa_qq_eval(tl, 0, cons(vec![2, nth(1, hd)], kstk))
            }
        } else {
            xa_qq_eval(hd, depth, cons(vec![0, tl, depth], kstk))
        }
    }
}

/// Continuation handler for `xa-qq-eval` assembling folded cons/list/append trees, splice checks, and vector builds.
pub fn xa_qq_cont(val: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            xa_qq_eval(nth(1, fr), nth(2, fr), cons(vec![1, val], rem))
        } else if (kind == 1) {
            xa_qq_cont(xa_qq_mk_cons(nth(1, fr), val), rem)
        } else if (kind == 2) {
            let spl = xa_qq_splice_chk(nth(1, fr));
            xa_qq_cont((if val.is_none() { spl } else { vec![sym("append"), spl, val] }), rem)
        } else if (kind == 4) {
            let vres = if al_truthy(&(xa_qq_const_p(val))) {
                cons(sym("__xa_vec_lit"), xa_qq_const_val(val))
            } else {
                vec![sym("apply"), sym("vec"), val]
            };
            xa_qq_cont(vres, rem)
        } else if (kind == 5) {
            xa_qq_vec_eval(nth(1, fr), nth(2, fr), cons(vec![1, val], rem))
        } else {
            xa_qq_cont(xa_qq_mk_cons(vec![sym("quote"), nth(1, fr)], xa_qq_mk_cons(val, None)), rem)
        }
    }
}

/// run-time check of a ,@ operand: one non-allocating pass over the list (xa-std-proper-list-p), same error text as alien-eval
pub fn xa_qq_splice_chk(x: Val) -> Val {
    vec![
        sym("let"),
        vec![vec![sym("__xa_qs"), x]],
        vec![
            sym("if"),
            vec![sym("xa-std-proper-list-p"), sym("__xa_qs")],
            sym("__xa_qs"),
            vec![
                sym("error"),
                vec![
                    sym("cat"),
                    "unquote-splicing: expected proper list, got ",
                    vec![sym("format-sexp"), sym("__xa_qs")]
                ]
            ]
        ]
    ]
}

/// Entry point validating 1-arg `quasiquote` and lowering its template via `xa-qq-eval`.
pub fn xa_qq_expand_args(args: Val) -> Val {
    if xa_qq_one_arg_p(args).is_none() {
        panic!("{}", "Malformed quasiquote: expects 1 argument");
    } else {
        xa_qq_eval(head(args), 0, None)
    }
}

/// Expands a `quasiquote` form, checks sandbox size limits, and recursively macro-expands the lowered AST.
pub fn xa_mac_rw_qq(args: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    let form = xa_qq_expand_args(args);
    let _sbx = xa_mac_sbx_chk(form, stbl);
    xa_mac_rw_eval(form, kstk, stbl, gid)
}

/// Main explicit-stack macro-expansion evaluator dispatching special forms, `match`, `recv-match`,
/// `par-let`, `->>`, and `map`.
pub fn xa_mac_rw_eval(expr: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if pairp(expr).is_none() {
        xa_mac_rw_cont(expr, kstk, stbl, gid)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_mac_rw_list(expr, kstk, stbl, gid)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_mac_rw_cont(expr, kstk, stbl, gid)
            } else if ((hn == "let") || (hn == "let*")) {
                xa_mac_rw_let(hd, args, kstk, stbl, gid)
            } else if (hn == "par-let") {
                xa_mac_rw_par_let(args, kstk, stbl, gid)
            } else if (hn == "future") {
                xa_mac_rw_future(args, kstk, stbl, gid)
            } else if (hn == "->>") {
                xa_mac_rw_thread(args, kstk, stbl, gid)
            } else if (hn == "quasiquote") {
                xa_mac_rw_qq(args, kstk, stbl, gid)
            } else if (hn == "unquote") {
                panic!("{}", "Syntax error: unquote outside quasiquote");
            } else if (hn == "unquote-splicing") {
                panic!("{}", "Syntax error: unquote-splicing outside quasiquote");
            } else if (hn == "cond") {
                xa_mac_rw_cond(hd, args, kstk, stbl, gid)
            } else if (hn == "lambda") {
                let lh = xa_parse_lambda_hdr(args);
                let pfx = if al_truthy(&(nth(2, lh))) {
                    vec![hd, nth(0, lh), sym("->"), nth(3, lh)]
                } else {
                    vec![hd, nth(0, lh)]
                };
                xa_mac_rw_list(nth(4, lh), cons(vec![1, pfx], kstk), stbl, gid)
            } else if ((hn == "mv-let") || (hn == "bind")) {
                let nhd = (if (hn == "bind") { sym("mv-let") } else { hd });
                xa_mac_rw_list(tail(args), cons(vec![1, vec![nhd, head(args)]], kstk), stbl, gid)
            } else if (hn == "__xa_setq") {
                xa_mac_rw_list(tail(args), cons(vec![1, vec![hd, head(args)]], kstk), stbl, gid)
            } else if (hn == "case") {
                xa_mac_rw_eval(head(args), cons(vec![5, hd, tail(args)], kstk), stbl, gid)
            } else if (hn == "match") {
                xa_mac_rw_eval(head(args), cons(vec![6, tail(args)], kstk), stbl, gid)
            } else if al_truthy(&(xa_str_in(hn, "if-some", "when-some", "if-match", "when-match"))) {
                let bf = xa_mpat_binding_form(hn, args, gid);
                xa_mac_rw_eval(head(bf), kstk, stbl, tail(bf))
            } else if (hn == "recv-match") {
                let parsed = xa_mac_parse_recv_raw(args, None, None, None);
                xa_mac_rw_clauses(xa_mac_recv_to_clauses(parsed), cons(vec![9], kstk), stbl, gid)
            } else if ((hn == "map") && al_truthy(&(xa_mac_even_len_p(args)))) {
                if args.is_none() {
                    xa_mac_rw_cont(vec![sym("make-map")], kstk, stbl, gid)
                } else {
                    xa_mac_rw_list(args, cons(vec![8], kstk), stbl, gid)
                }
            } else {
                xa_mac_rw_list(args, cons(vec![1, vec![hd]], kstk), stbl, gid)
            }
        }
    }
}

/// Continuation machine for `xa-mac-rw-eval` rebuilding rewritten forms, `__xa_uniq` tags, match trees, and
/// parallel thunks.
pub fn xa_mac_rw_cont(val: Val, kstk: Val, stbl: Val, gid: Val) -> Val {
    if kstk.is_none() {
        cons(val, gid)
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            } else {
                xa_mac_rw_eval(head(todo), cons(vec![0, ndone, tail(todo)], rem), stbl, gid)
            }
        } else if (kind == 1) {
            xa_mac_rw_cont(xa_append_fast(nth(1, fr), val), rem, stbl, gid)
        } else if (kind == 2) {
            let hd = nth(1, fr);
            let tinfo = nth(6, fr);
            let bval = if tinfo.is_none() {
                val
            } else {
                vec![sym("__xa_uniq"), head(tinfo), val, vec![sym("quote"), tail(tinfo)]]
            };
            let ndone = cons(vec![nth(5, fr), bval], nth(2, fr));
            let btodo = nth(3, fr);
            let body = nth(4, fr);
            if btodo.is_none() {
                xa_mac_rw_list(body, cons(vec![1, vec![hd, reverse(ndone)]], rem), stbl, gid)
            } else {
                let bn = head(btodo);
                xa_mac_rw_eval(nth(1, bn), cons(
                    vec![2, hd, ndone, tail(btodo), body, xa_mac_bnd_var(bn), xa_mac_rw_bnd_type_in(bn, stbl)],
                    rem
                ), stbl, gid)
            }
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            } else {
                xa_mac_rw_list(head(todo), cons(vec![3, ndone, tail(todo)], rem), stbl, gid)
            }
        } else if (kind == 4) {
            let ncl = cons(nth(3, fr), val);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            } else {
                let nxt = head(todo);
                xa_mac_rw_list(tail(nxt), cons(vec![4, ndone, tail(todo), head(nxt)], rem), stbl, gid)
            }
        } else if (kind == 5) {
            xa_mac_rw_clauses(nth(2, fr), cons(vec![1, vec![nth(1, fr), val]], rem), stbl, gid)
        } else if (kind == 6) {
            xa_mac_rw_clauses(nth(1, fr), cons(vec![7, val], rem), stbl, gid)
        } else if (kind == 7) {
            let mr = xa_mac_expand_match(nth(1, fr), val, stbl, gid);
            xa_mac_rw_cont(head(mr), rem, stbl, tail(mr))
        } else if (kind == 8) {
            xa_mac_rw_cont(xa_mac_build_map_put(val, vec![sym("make-map")]), rem, stbl, gid)
        } else if (kind == 9) {
            let mr = xa_mac_expand_recv_match(val, stbl, gid);
            xa_mac_rw_cont(head(mr), rem, stbl, tail(mr))
        } else if (kind == 10) {
            let form = vec![sym("__xa_future"), vec![sym("lambda"), None, val]];
            let _chk = xa_mac_sbx_chk(form, stbl);
            xa_mac_rw_cont(form, rem, stbl, gid)
        } else if (kind == 11) {
            let ndone = cons(val, nth(1, fr));
            let btodo = nth(2, fr);
            let lhss = nth(3, fr);
            let body = nth(4, fr);
            if btodo.is_none() {
                xa_mac_rw_list(body, cons(vec![12, reverse(lhss), reverse(ndone)], rem), stbl, gid)
            } else {
                let bn = head(btodo);
                xa_mac_rw_eval(nth(1, bn), cons(vec![11, ndone, tail(btodo), cons(head(bn), lhss), body], rem), stbl, gid)
            }
        } else {
            let lhss = nth(1, fr);
            let vals = nth(2, fr);
            if lhss.is_none() {
                let form = cons(sym("let"), cons(None, val));
                let _chk = xa_mac_sbx_chk(form, stbl);
                xa_mac_rw_cont(form, rem, stbl, gid)
            } else {
                let gs = xa_mac_gensym_pfx("__pl_", gid);
                let gsym = head(gs);
                let gid1 = tail(gs);
                let thunks = xa_mac_par_build_thunks(lhss, vals, stbl, None);
                let extbnds = xa_mac_par_build_extracts(lhss, gsym, 0, stbl, None);
                let inner = cons(sym("let"), cons(extbnds, val));
                let form = vec![
                    sym("let"),
                    vec![vec![gsym, vec![sym("__xa_par_run"), cons(sym("__xa_par_vec"), thunks)]]],
                    inner
                ];
                let _chk = xa_mac_sbx_chk(form, stbl);
                xa_mac_rw_cont(form, rem, stbl, gid1)
            }
        }
    }
}

/// Macro-expands any refinement predicate expressions attached to typed `defun` parameters.
pub fn xa_mac_rw_param_preds(ps: Val, stbl: Val, gid: Val, acc: Val) -> Val {
    if ps.is_none() {
        cons(reverse(acc), gid)
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            let pred = nth(2, p);
            if al_truthy(&(xa_mac_has_match_loop(vec![pred]))) {
                let rw = xa_mac_rw_eval(pred, None, stbl, gid);
                xa_mac_rw_param_preds(tail(ps), stbl, tail(rw), cons(vec![nth(0, p), nth(1, p), head(rw)], acc))
            } else {
                xa_mac_rw_param_preds(tail(ps), stbl, gid, cons(p, acc))
            }
        } else {
            xa_mac_rw_param_preds(tail(ps), stbl, gid, cons(p, acc))
        }
    }
}

/// Macro-expands the parameter and return refinement predicates of the helpers a `struct` / `data` expansion just
/// emitted, the forms of `nacc` ahead of `prev`, as the definition arm does for a written `def`. A field invariant
/// holding a typed `let`, `bind`, `match` or other sugar reached the generated constructor, accessor and updater
/// contracts raw, and `-O2` rejected them ("Malformed let form"). Returns `(forms . gid)`.
pub fn xa_mac_rw_gen_preds(nacc: Val, prev: Val, stbl: Val, gid: Val, racc: Val) -> Val {
    if (al_eq(nacc, prev) || pairp(nacc).is_none()) {
        cons(xa_rev_prepend(racc, nacc), gid)
    } else {
        let r = xa_mac_rw_gen_defun(head(nacc), stbl, gid);
        xa_mac_rw_gen_preds(tail(nacc), prev, stbl, tail(r), cons(head(r), racc))
    }
}

/// One generated helper `(defun hdr params -> ret body)` with its parameter and return predicates macro-expanded under
/// the helper's own type parameters, or the form itself when none needs it. Returns `(form . gid)`.
pub fn xa_mac_rw_gen_defun(f: Val, stbl: Val, gid: Val) -> Val {
    if (
        pairp(f) &&
        (
            symbolp(head(f)) &&
            ((head(f).to_string() == "defun") && (pairp(tail(f)) && pairp(tail(tail(f)))))
        )
    ).is_none() {
        cons(f, gid)
    } else {
        let sig = xa_split_defun_sig(tail(tail(tail(f))));
        let hasret = nth(0, sig);
        if ((xa_mac_params_need_p(nth(2, f))).is_none() &&
            (xa_mac_ret_needs_p(hasret, nth(1, sig))).is_none()) {
            cons(f, gid)
        } else {
            let hdr = nth(1, f);
            let tps = (if pairp(hdr) { nth(2, xa_parse_fn_hdr(hdr, "Function error")) } else { None });
            let fnstbl = if pairp(hdr) {
                xa_avl_put("__fn_tparams", xa_str_list_to_avl(tps, None), stbl)
            } else {
                stbl
            };
            let rwp = xa_mac_rw_param_preds(nth(2, f), fnstbl, gid, None);
            let rwr = xa_mac_rw_ret_pred(hasret, nth(1, sig), fnstbl, tail(rwp));
            let withcap = (if al_truthy(&(nth(2, sig))) { cons(nth(3, sig), nth(4, sig)) } else { nth(4, sig) });
            let nrest = (if al_truthy(&(hasret)) { cons(sym("->"), cons(head(rwr), withcap)) } else { withcap });
            cons(cons(head(f), cons(hdr, cons(head(rwp), nrest))), tail(rwr))
        }
    }
}

/// Macro-expands an optional return-type refinement predicate while leaving plain/generic return types untouched.
pub fn xa_mac_rw_ret_pred(hasret: Val, rawret: Val, stbl: Val, gid: Val) -> Val {
    if hasret.is_none() {
        cons(rawret, gid)
    } else {
        let fntp = if stbl.is_none() {
            None
        } else {
            {
                let h = xa_avl_get("__fn_tparams", stbl);
                if h.is_none() {
                    None
                } else {
                    tail(h)
                }
            }
        };
        let sp = xa_split_ret_refinement_tp(rawret, stbl, None, fntp);
        if tail(sp).is_none() {
            cons(rawret, gid)
        } else if al_truthy(&(xa_mac_has_match_loop(vec![tail(sp)]))) {
            let rw = xa_mac_rw_eval(tail(sp), None, stbl, gid);
            cons(vec![head(sp), head(rw)], tail(rw))
        } else {
            cons(rawret, gid)
        }
    }
}

/// Adds the names bound by a parameter list (bare symbols and `(name T ...)` entries) to an AVL set.
pub fn xa_mac_param_names_avl(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        if (symbolp(ps) && (!ps.is_none())) {
            xa_avl_put(string_downcase(ps.to_string()), true, acc)
        } else {
            acc
        }
    } else {
        let p = head(ps);
        xa_mac_param_names_avl(tail(ps), (if (symbolp(p) && (!p.is_none())) { xa_avl_put(string_downcase(p.to_string()), true, acc) } else { (if (pairp(p) && symbolp(head(p)) && (!head(p).is_none())) { xa_avl_put(string_downcase(head(p).to_string()), true, acc) } else { acc }) }))
    }
}

/// Adds the binder names of a `let`/`let*`/`par-let` binding list (plain or typed binders) to an AVL set.
pub fn xa_mac_bnd_names_avl(bnds: Val, acc: Val) -> Val {
    if pairp(bnds).is_none() {
        acc
    } else {
        let b = head(bnds);
        let v = (if symbolp(b) { b } else { (if pairp(b) { xa_mac_bnd_var(b) } else { None }) });
        xa_mac_bnd_names_avl(tail(bnds), if (symbolp(v) && (!v.is_none())) {
            xa_avl_put(string_downcase(v.to_string()), true, acc)
        } else {
            acc
        })
    }
}

/// Adds every symbol of a pattern (any of them may be a pattern variable, including `:kw` puns) to an AVL set.
pub fn xa_mac_pat_syms_avl(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let p = head(stk);
        if pairp(p) {
            xa_mac_pat_syms_avl(cons(head(p), cons(tail(p), tail(stk))), acc)
        } else if (symbolp(p) && (!p.is_none())) {
            let s = string_downcase(p.to_string());
            let acc1 = xa_avl_put(s, true, acc);
            let acc2 = if ((s.len() >= 2) && (al_at(s, 0) == 58)) {
                xa_avl_put(
                    (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    true,
                    acc1
                )
            } else {
                acc1
            };
            xa_mac_pat_syms_avl(tail(stk), acc2)
        } else {
            xa_mac_pat_syms_avl(tail(stk), acc)
        }
    }
}

/// Adds the pattern symbols of every `match`/`recv-match` clause to an AVL set.
pub fn xa_mac_cls_pat_syms_avl(cls: Val, acc: Val) -> Val {
    if pairp(cls).is_none() {
        acc
    } else if pairp(head(cls)) {
        xa_mac_cls_pat_syms_avl(tail(cls), xa_mac_pat_syms_avl(vec![head(head(cls))], acc))
    } else {
        xa_mac_cls_pat_syms_avl(tail(cls), acc)
    }
}

/// Explicit-stack scan collecting every name a definition body may rebind or assign: let/lambda/bind binders,
/// nested definition names and parameters, match/recv-match pattern symbols, and setq/defvar targets.
pub fn xa_mac_body_binders(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if pairp(e).is_none() {
            xa_mac_body_binders(rem, acc)
        } else {
            let hd = head(e);
            let args = tail(e);
            let hn = (if (symbolp(hd) && (!hd.is_none())) { string_downcase(hd.to_string()) } else { "" });
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_mac_body_binders(rem, acc)
            } else {
                let nacc = (if pairp(args).is_none() { acc } else { (if ((hn == "let") || (hn == "let*") || (hn == "par-let")) { xa_mac_bnd_names_avl(head(args), acc) } else { (if ((hn == "lambda") || (hn == "mv-let") || (hn == "bind")) { xa_mac_param_names_avl(head(args), acc) } else { (if ((hn == "def") ||
                    (hn == "defun") ||
                    (hn == "def-") ||
                    (hn == "defun-local") ||
                    (hn == "defmacro")) { xa_mac_param_names_avl((if pairp(tail(args)) { nth(1, args) } else { None }), xa_mac_param_names_avl(vec![head(args)], acc)) } else { (if ((hn == "setq") || (hn == "__xa_setq") || (hn == "defvar")) { xa_mac_param_names_avl(vec![head(args)], acc) } else { (if ((hn == "if-some") ||
                    (hn == "when-some") ||
                    (hn == "if-match") ||
                    (hn == "when-match") ||
                    (hn == "for") ||
                    (hn == "dotimes") ||
                    (hn == "dolist")) { xa_mac_pat_syms_avl(vec![head(args)], acc) } else { (if (hn == "match") { xa_mac_cls_pat_syms_avl(tail(args), acc) } else { (if (hn == "recv-match") { xa_mac_cls_pat_syms_avl(args, acc) } else { acc }) }) }) }) }) }) }) });
                xa_mac_body_binders(xa_mod_push_any(e, rem), nacc)
            }
        }
    }
}

/// Collects `name -> raw type` for the typed parameters `(name T ...)` that the body never rebinds.
pub fn xa_mac_typed_params(params: Val, rebound: Val, acc: Val) -> Val {
    if pairp(params).is_none() {
        acc
    } else {
        let p = head(params);
        let nacc = if (pairp(p) &&
                symbolp(head(p)) &&
                (!head(p).is_none()) &&
                pairp(tail(p)) &&
                (xa_sb_has_p(string_downcase(head(p).to_string()), rebound)).is_none()) {
            xa_avl_put(string_downcase(head(p).to_string()), nth(1, p), acc)
        } else {
            acc
        };
        xa_mac_typed_params(tail(params), rebound, nacc)
    }
}

/// Scopes a definition body's macro table with typed parameters that are never rebound. Untyped definitions
/// cannot contribute an ADT type argument, so they do not need a whole-body binder scan.
pub fn xa_mac_def_scope_stbl(params: Val, body: Val, stbl: Val) -> Val {
    let typed = xa_mac_typed_params(params, None, None);
    let scoped = if typed.is_none() {
        None
    } else {
        {
            let rebound = xa_mac_body_binders(body, None);
            if rebound.is_none() {
                typed
            } else {
                xa_mac_typed_params(params, rebound, None)
            }
        }
    };
    xa_avl_put(" ?mtparams", scoped, stbl)
}

/// Count only the new output spine cells and their forms. Its unchanged suffix is already counted.
pub fn xa_mac_top_count_new(acc: Val, prev: Val, cnt: Val, lim: Val) -> Val {
    if (cnt > lim) {
        panic!("{}", "Sandbox error: expanded expression too large");
    } else if al_eq(acc, prev) {
        cnt
    } else {
        xa_mac_top_count_new(tail(acc), prev, xa_mac_count_nodes_spine(head(acc), None, (cnt + 1), lim), lim)
    }
}

/// Scopes `stbl` with `__fn_tparams` when a `__xa_mod_top` form wraps a generic `def`/`defun`, so `let` binder
/// validation inside module-scoped generics sees the function's type parameters.
pub fn xa_mac_mod_top_stbl(inner: Val, stbl: Val) -> Val {
    if (pairp(inner) &&
        symbolp(head(inner)) &&
        pairp(tail(inner)) &&
        pairp(nth(1, inner)) &&
        al_truthy(&(xa_str_in(string_downcase(head(inner).to_string()), "def", "def-", "defun", "defun-local")))) {
        let hi = xa_parse_fn_hdr(nth(1, inner), "Function error");
        xa_avl_put("__fn_tparams", xa_str_list_to_avl(nth(2, hi), None), stbl)
    } else {
        stbl
    }
}

/// Check the size of newly emitted forms before expanding the next top-level form.
pub fn xa_mac_top_next(forms: Val, stbl: Val, gid: Val, acc: Val, prev: Val, lim: Val, cnt: Val) -> Val {
    let n = (if lim.is_none() { cnt } else { xa_mac_top_count_new(acc, prev, cnt, lim) });
    xa_mac_expand_top_counted(forms, stbl, gid, acc, lim, n)
}

/// Iterate the top-level expansion, retaining the sandbox node count across steps.
pub fn xa_mac_expand_top_counted(forms: Val, stbl: Val, gid: Val, acc: Val, lim: Val, cnt: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = head(f).to_string();
            if al_truthy(&(xa_nt_carrier_p(f))) {
                let r = xa_mac_rw_gen_preds(xa_nt_expand_decl(f, stbl, acc), acc, stbl, gid, None);
                xa_mac_top_next(rem, stbl, tail(r), head(r), acc, lim, cnt)
            } else if ((hn == "defstruct") || (hn == "struct")) {
                let r = xa_mac_rw_gen_preds(xa_mac_expand_defstruct(f, stbl, acc), acc, stbl, gid, None);
                xa_mac_top_next(rem, stbl, tail(r), head(r), acc, lim, cnt)
            } else if (hn == "data") {
                let r = xa_mac_rw_gen_preds(xa_mac_expand_data(f, stbl, acc), acc, stbl, gid, None);
                xa_mac_top_next(rem, stbl, tail(r), head(r), acc, lim, cnt)
            } else if ((hn == "export") ||
                (hn == "extern-c") ||
                (hn == "export-c") ||
                (hn == "__xa_mod_priv_meta") ||
                (hn == "__xa_struct_meta") ||
                (hn == "__xa_data_meta") ||
                (hn == "__xa_type_meta") ||
                (hn == "__xa_newtype_meta")) {
                xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
            } else if (hn == "__xa_mod_top") {
                let inner = nth(2, f);
                if xa_mac_has_match_loop(vec![inner]).is_none() {
                    xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
                } else {
                    let rw = xa_mac_rw_eval(inner, None, xa_mac_mod_top_stbl(inner, stbl), gid);
                    xa_mac_top_next(rem, stbl, tail(rw), cons(vec![sym("__xa_mod_top"), nth(1, f), head(rw)], acc), acc, lim, cnt)
                }
            } else if ((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) {
                let normhd = (if ((hn == "def") || (hn == "defun")) { sym("defun") } else { sym("defun-local") });
                let hdr = nth(1, f);
                let fnstbl = if pairp(hdr) {
                    {
                        let hi = xa_parse_fn_hdr(hdr, "Function error");
                        xa_avl_put("__fn_tparams", xa_str_list_to_avl(nth(2, hi), None), stbl)
                    }
                } else {
                    stbl
                };
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                let hasret = nth(0, sig);
                let rawret = nth(1, sig);
                let hascap = nth(2, sig);
                let rawcap = nth(3, sig);
                let body = nth(4, sig);
                let body_needs = xa_mac_has_match_loop(body);
                if (body_needs.is_none() &&
                    (xa_mac_params_need_p(nth(2, f))).is_none() &&
                    (xa_mac_ret_needs_p(hasret, rawret)).is_none()) {
                    let nf = (if ((hn == "def") || (hn == "def-")) { cons(normhd, tail(f)) } else { f });
                    xa_mac_top_next(rem, stbl, gid, cons(nf, acc), acc, lim, cnt)
                } else {
                    let rwp = xa_mac_rw_param_preds(nth(2, f), fnstbl, gid, None);
                    let rwr = xa_mac_rw_ret_pred(hasret, rawret, fnstbl, tail(rwp));
                    let rw = if al_truthy(&(body_needs)) {
                        xa_mac_rw_list(body, None, xa_mac_def_scope_stbl(nth(2, f), body, fnstbl), tail(rwr))
                    } else {
                        cons(body, tail(rwr))
                    };
                    let withcap = (if al_truthy(&(hascap)) { cons(rawcap, head(rw)) } else { head(rw) });
                    let nrest = (if al_truthy(&(hasret)) { cons(sym("->"), cons(head(rwr), withcap)) } else { withcap });
                    let nf = cons(normhd, cons(hdr, cons(head(rwp), nrest)));
                    xa_mac_top_next(rem, stbl, tail(rw), cons(nf, acc), acc, lim, cnt)
                }
            } else if xa_mac_has_match_loop(vec![f]).is_none() {
                xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
            } else {
                let rw = xa_mac_rw_eval(f, None, stbl, gid);
                xa_mac_top_next(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt)
            }
        } else if xa_mac_has_match_loop(vec![f]).is_none() {
            xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
        } else {
            let rw = xa_mac_rw_eval(f, None, stbl, gid);
            xa_mac_top_next(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt)
        }
    }
}

/// Lower top-level sugar and enforce the same size bound after each step, without rescanning prior output.
pub fn xa_mac_expand_top_loop(forms: Val, stbl: Val, gid: Val, acc: Val) -> Val {
    let hit = xa_avl_get("__sbx_nodelim", stbl);
    let lim = tail(hit);
    let cnt = (if hit.is_none() { 0 } else { xa_mac_count_nodes_spine(acc, None, 0, lim) });
    if (al_truthy(&(hit)) && (cnt > lim)) {
        panic!("{}", "Sandbox error: expanded expression too large");
    } else {
        xa_mac_expand_top_counted(forms, stbl, gid, acc, lim, cnt)
    }
}

/// Whitelist of compiler-synthesized `__xa_*` internal ops forbidden in raw user source code.
pub fn xa_internal_op_name_p(hn: Val) -> Val {
    xa_str_in(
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
}

/// Tests whether an identifier uses the `__xa_licm_` prefix exempted for compiler-hoisted LICM bindings.
pub fn xa_chk_licm_pfx_p(s: Val) -> Val {
    (
        (s.len() >= 10) &&
        (
            (al_at(s, 0) == 95) &&
            (
                (al_at(s, 1) == 95) &&
                ((&string_downcase(s)[0..10] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_licm_")
            )
        )
    )
}

/// Rejects binding `quote`, `__xa_vec_lit`, internal compiler ops, or reserved `__xa_` names (optionally
/// allowing `__xa_licm_`).
pub fn xa_chk_bad_bind_p(s: Val, allow_licm: Val) -> Val {
    let n = s.len();
    if (n < 5) {
        None
    } else {
        let c0 = al_at(s, 0);
        if (c0 == 95) {
            if (al_at(s, 1) == 95) {
                let low = string_downcase(s);
                if (low == "__xa_vec_lit") {
                    true
                } else if al_truthy(&(xa_internal_op_name_p(low))) {
                    true
                } else if ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_") {
                    if al_truthy(&(allow_licm)) {
                        xa_chk_licm_pfx_p(low).is_none()
                    } else {
                        true
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if ((n == 5) && ((c0 == 113) || (c0 == 81))) {
            (string_downcase(s) == "quote")
        } else {
            None
        }
    }
}

/// Rejects value-position references to internal compiler ops or reserved `__xa_` symbols outside LICM temps.
pub fn xa_chk_bad_val_sym_p(s: Val) -> Val {
    if ((s.len() >= 5) && (al_at(s, 0) == 95) && (al_at(s, 1) == 95)) {
        let low = string_downcase(s);
        if ((low == "__xa_vec_lit") || al_truthy(&(xa_internal_op_name_p(low)))) {
            true
        } else {
            (
                ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_") &&
                xa_chk_licm_pfx_p(low).is_none()
            )
        }
    } else {
        None
    }
}

/// Recognizes unshadowable control/effectful builtins that module macro templates shield via `__xa_b_*`
/// aliases (`error` plus every non-internal capability-bearing builtin in `xa-op-required-cap`).
pub fn xa_mtp_shielded_bi_p(nm: Val) -> Val {
    (
        (nm == "error") ||
        (
            (!((nm.len() >= 5) &&
                ((&nm[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_"))) &&
            (!xa_op_required_cap(nm).is_none())
        )
    )
}

/// Rejects call-head uses of internal compiler ops or reserved `__xa_` symbols (allowing reader-generated
/// `__xa_vec_lit`, shielded hygienic macro builtin aliases, and stash hooks only in trusted evaluator builds).
pub fn xa_chk_bad_op_head_opts(s: Val, allow_stash: Val) -> Val {
    if ((s.len() >= 5) && (al_at(s, 0) == 95) && (al_at(s, 1) == 95)) {
        let low = string_downcase(s);
        if (al_truthy(&(allow_stash)) &&
            ((low == "__xa_recv_stash_take") || (low == "__xa_recv_stash_put"))) {
            None
        } else if al_truthy(&(xa_internal_op_name_p(low))) {
            true
        } else if (low == "__xa_vec_lit") {
            None
        } else if ((low.len() > 7) &&
            ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_") &&
            al_truthy(&(xa_mtp_shielded_bi_p((&low[7..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))) {
            None
        } else {
            ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
        }
    } else {
        None
    }
}

/// Pushes all elements (including any improper dotted tail) of a list onto an explicit validation worklist.
pub fn xa_chk_push_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xa_chk_push_list(tail(xs), cons(head(xs), acc))
    } else {
        cons(xs, acc)
    }
}

/// Pushes expressions tagged with top-level flag onto the internal-op preflight validation stack.
pub fn xa_chk_push_exprs(xs: Val, istop: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xa_chk_push_exprs(tail(xs), istop, cons(cons(head(xs), istop), acc))
    } else {
        cons(cons(xs, istop), acc)
    }
}

/// Pushes all elements of a proper expression list onto the validation worklist, rejecting dotted tails.
pub fn xa_chk_push_proper_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xa_chk_push_proper_list(tail(xs), cons(head(xs), acc))
    } else {
        panic!("{}", "Malformed expression: improper argument list");
    }
}

/// Pushes expressions of a proper list tagged with top-level flag onto the validation stack, rejecting dotted tails.
pub fn xa_chk_push_proper_exprs(xs: Val, istop: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xa_chk_push_proper_exprs(tail(xs), istop, cons(cons(head(xs), istop), acc))
    } else {
        panic!("{}", "Malformed expression: improper argument list");
    }
}

/// Explicit-stack check ensuring struct/data/type declarations contain no forbidden internal compiler symbols. A
/// `#(...)` vector literal in a refinement predicate (the `__xa_vec_lit` form, or a vector object from the daemon's
/// reader) has only its elements checked: data, and the holes of a quasiquoted template.
pub fn xa_chk_decl_loop(dstk: Val) -> Val {
    if dstk.is_none() {
        true
    } else {
        let d = head(dstk);
        let rem = tail(dstk);
        if symbolp(d) {
            let dn = d.to_string();
            if al_truthy(&(xa_chk_bad_bind_p(dn, None))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", dn));
            } else {
                xa_chk_decl_loop(rem)
            }
        } else if al_truthy(&(xa_sym_type_quote_p(d))) {
            xa_chk_decl_loop(rem)
        } else if (pairp(d) && symbolp(head(d)) && (head(d).to_string() == "__xa_vec_lit")) {
            xa_chk_decl_loop(xa_chk_push_list(tail(d), rem))
        } else if vecp(d) {
            xa_chk_decl_loop(xa_append_fast(xa_qq_vec_to_list(d, (d.len() - 1), None), rem))
        } else if pairp(d) {
            xa_chk_decl_loop(xa_chk_push_list(d, rem))
        } else {
            xa_chk_decl_loop(rem)
        }
    }
}

/// Validates `let`/`let*`/`par-let` binding names and type specs against reserved internal ops while
/// queueing RHS expressions.
pub fn xa_chk_let_bnds(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        acc
    } else if pairp(bnds).is_none() {
        cons(cons(bnds, None), acc)
    } else {
        let b = head(bnds);
        if pairp(b) {
            let v = head(b);
            let _ok = (if symbolp(v) { if al_truthy(&(xa_chk_bad_bind_p(v.to_string(), true))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", v.to_string()))
            } else {
                true
            } } else { (if pairp(v) { {
                let vn = head(v);
                if symbolp(vn) {
                    let _vok = if al_truthy(&(xa_chk_bad_bind_p(vn.to_string(), true))) {
                        panic!("{}", concat("Forbidden internal compiler op in user code: ", vn.to_string()))
                    } else {
                        true
                    };
                    xa_chk_decl_loop(xa_chk_push_list(tail(v), None))
                } else {
                    xa_chk_decl_loop(vec![v])
                }
            } } else { true }) });
            xa_chk_let_bnds(tail(bnds), xa_chk_push_exprs(tail(b), None, acc))
        } else {
            let _ok = if (symbolp(b) && al_truthy(&(xa_chk_bad_bind_p(b.to_string(), true)))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", b.to_string()))
            } else {
                true
            };
            xa_chk_let_bnds(tail(bnds), acc)
        }
    }
}

/// Queues all test and body subexpressions of `cond` clauses for internal-op and shape validation.
pub fn xa_chk_cond_cls(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if pairp(cls).is_none() {
        cons(cons(cls, None), acc)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_chk_cond_cls(tail(cls), xa_chk_push_exprs(cl, None, acc))
        } else {
            xa_chk_cond_cls(tail(cls), cons(cons(cl, None), acc))
        }
    }
}

/// Queues `case` clause bodies for validation while skipping literal datum key lists.
pub fn xa_chk_case_cls(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if pairp(cls).is_none() {
        cons(cons(cls, None), acc)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_chk_case_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, acc))
        } else {
            xa_chk_case_cls(tail(cls), cons(cons(cl, None), acc))
        }
    }
}

/// Explicit-stack validator rejecting forbidden `__xa_*` binders or op heads inside `match`/`recv-match` patterns.
pub fn xa_chk_pat_loop(pstk: Val) -> Val {
    if pstk.is_none() {
        true
    } else {
        let p = head(pstk);
        let rem = tail(pstk);
        if symbolp(p) {
            let pn = p.to_string();
            if al_truthy(&(xa_chk_bad_bind_p(pn, None))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", pn));
            } else {
                xa_chk_pat_loop(rem)
            }
        } else if pairp(p).is_none() {
            xa_chk_pat_loop(rem)
        } else {
            let hd = head(p);
            if symbolp(hd) {
                let hn = string_downcase(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_chk_pat_loop(rem)
                } else if al_truthy(&(xa_chk_bad_bind_p(hn, None))) {
                    panic!("{}", concat("Forbidden internal compiler op in user code: ", hd.to_string()));
                } else {
                    xa_chk_pat_loop(xa_chk_push_list(tail(p), rem))
                }
            } else {
                xa_chk_pat_loop(xa_chk_push_list(p, rem))
            }
        }
    }
}

/// Validates patterns and queues guard/body expressions for every clause of a `match` form.
pub fn xa_chk_match_cls(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if pairp(cls).is_none() {
        cons(cons(cls, None), acc)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            let _pok = xa_chk_pat_loop(vec![head(cl)]);
            xa_chk_match_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, acc))
        } else {
            xa_chk_match_cls(tail(cls), cons(cons(cl, None), acc))
        }
    }
}

/// Validates `recv-match` patterns, `:when` guards, bodies, and `:after` timeout clauses against internal compiler ops.
pub fn xa_chk_recv_cls(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if pairp(cls).is_none() {
        cons(cons(cls, None), acc)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_chk_recv_cls(tail(cls), cons(cons(cl, None), acc))
        } else {
            let pat = head(cl);
            if (pairp(pat) && symbolp(head(pat)) && (string_downcase(head(pat).to_string()) == ":after")) {
                xa_chk_recv_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, xa_chk_push_exprs(tail(pat), None, acc)))
            } else {
                let _pok = xa_chk_pat_loop(vec![pat]);
                let rest = tail(cl);
                let exprs = if (pairp(rest) && symbolp(head(rest)) && (string_downcase(head(rest).to_string()) == ":when")) {
                    tail(rest)
                } else {
                    rest
                };
                xa_chk_recv_cls(tail(cls), xa_chk_push_exprs(exprs, None, acc))
            }
        }
    }
}

/// Validates symbol elements as non-internal binders and queues any compound elements for expression checking.
pub fn xa_chk_syms_or_exprs(xs: Val, allow_licm: Val, rem: Val) -> Val {
    if xs.is_none() {
        rem
    } else if pairp(xs).is_none() {
        if symbolp(xs) {
            if al_truthy(&(xa_chk_bad_bind_p(xs.to_string(), allow_licm))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", xs.to_string()));
            } else {
                rem
            }
        } else {
            cons(cons(xs, None), rem)
        }
    } else {
        let x = head(xs);
        if symbolp(x) {
            if al_truthy(&(xa_chk_bad_bind_p(x.to_string(), allow_licm))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", x.to_string()));
            } else {
                xa_chk_syms_or_exprs(tail(xs), allow_licm, rem)
            }
        } else {
            xa_chk_syms_or_exprs(tail(xs), allow_licm, cons(cons(x, None), rem))
        }
    }
}

/// Checks whether a `defun` parameter list consists exclusively of symbols or `(name type ...)` specs
/// (an inline refinement spec `(x i64 (> x 0))` included), so parameter and `&rest` validation still runs
/// on a signature whose earlier parameters carry refinements.
pub fn xa_chk_param_list_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        None
    } else {
        let p = head(ps);
        if symbolp(p) {
            xa_chk_param_list_p(tail(ps))
        } else if (pairp(p) && symbolp(head(p)) && al_truthy(&(xa_proper_list_p(p))) && pairp(tail(p))) {
            xa_chk_param_list_p(tail(ps))
        } else {
            None
        }
    }
}

/// Recognizes the `&rest` variadic marker in a `defun`/`lambda` parameter list. Every reader and
/// `string-to-symbol` fold ASCII case on interning, so `&REST` and `|&Rest|` are this very symbol and one
/// identity test replaces the per-symbol string copies the whole-program `&rest` scans used to pay.
pub fn xa_rest_marker_p(p: Val) -> Val {
    al_eq(p, sym("&rest"))
}

/// Returns the 0-based position of the `&rest` marker in a parameter list (names or specs), or `-1`.
pub fn xa_rest_marker_idx(ps: Val, i: Val) -> Val {
    if pairp(ps).is_none() {
        -1
    } else if al_truthy(&(xa_rest_marker_p(head(ps)))) {
        i
    } else {
        xa_rest_marker_idx(tail(ps), (i + 1))
    }
}

/// Tests whether a raw `&rest` annotation denotes a list type (`list` or `(list T)`); a missing annotation
/// stays gradual and is accepted.
pub fn xa_rest_list_type_p(rawt: Val) -> Val {
    if rawt.is_none() {
        true
    } else if symbolp(rawt) {
        (string_downcase(rawt.to_string()) == "list")
    } else if (pairp(rawt) && symbolp(head(rawt))) {
        (string_downcase(head(rawt).to_string()) == "list")
    } else {
        None
    }
}

/// Validates a `&rest` annotation that has already been through type-alias expansion: a list type is
/// required and `!unique` is rejected.
pub fn xa_chk_rest_type(rawt: Val) -> Val {
    if al_truthy(&(xa_type_is_unique_p(rawt))) {
        panic!("{}", "Type error: &rest parameter cannot be unique");
    } else if al_truthy(&(xa_bor_type_p(rawt))) {
        panic!("{}", xa_bor_pos_msg());
    } else if al_truthy(&(xa_rest_list_type_p(rawt))) {
        true
    } else {
        panic!("{}", "Type error: &rest parameter annotation must be a list type");
    }
}

/// Validates the raw annotation of the rest parameter following a `&rest` marker, if any.
pub fn xa_chk_rest_tail_type(rest: Val) -> Val {
    if (pairp(rest) && pairp(head(rest)) && pairp(tail(head(rest)))) {
        xa_chk_rest_type(nth(1, head(rest)))
    } else {
        true
    }
}

/// Validates the shape of a parameter list after `&rest`: exactly one rest parameter, bare or `(name T)`,
/// and never `!unique` (the list-type requirement is enforced after type-alias expansion).
pub fn xa_chk_rest_tail(rest: Val) -> Val {
    if pairp(rest).is_none() {
        panic!("{}", "Type error: &rest must be followed by a rest parameter");
    } else if (!tail(rest).is_none()) {
        panic!("{}", "Type error: no parameters may follow &rest");
    } else if symbolp(head(rest)) {
        if al_truthy(&(xa_chk_bad_bind_p(head(rest).to_string(), None))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", head(rest).to_string()));
        } else {
            true
        }
    } else if (pairp(head(rest)) &&
        al_truthy(&(xa_proper_list_p(head(rest)))) &&
        symbolp(head(head(rest))) &&
        pairp(tail(head(rest))) &&
        tail(tail(head(rest))).is_none()) {
        if al_truthy(&(xa_chk_bad_bind_p(head(head(rest)).to_string(), None))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", head(head(rest)).to_string()));
        } else if al_truthy(&(xa_type_is_unique_p(nth(1, head(rest))))) {
            panic!("{}", "Type error: &rest parameter cannot be unique");
        } else {
            xa_chk_decl_loop(vec![head(rest)])
        }
    } else {
        panic!("{}", "Type error: invalid &rest parameter specification");
    }
}

/// Validates typed `defun`/`lambda` parameter specs, rejecting internal compiler ops and malformed `&rest` tails.
pub fn xa_chk_typed_params(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        if (symbolp(ps) && al_truthy(&(xa_chk_bad_bind_p(ps.to_string(), None)))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", ps.to_string()));
        } else {
            true
        }
    } else {
        let p = head(ps);
        if al_truthy(&(xa_rest_marker_p(p))) {
            xa_chk_rest_tail(tail(ps))
        } else if symbolp(p) {
            if al_truthy(&(xa_chk_bad_bind_p(p.to_string(), None))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", p.to_string()));
            } else {
                xa_chk_typed_params(tail(ps))
            }
        } else if pairp(p) {
            let _ok = xa_chk_decl_loop(vec![p]);
            xa_chk_typed_params(tail(ps))
        } else {
            xa_chk_typed_params(tail(ps))
        }
    }
}

/// Duplicate binder / case-key checks (run on the raw user forms before expansion).
/// Extracts the bound symbol from a bare binder or typed `(name ...)` binder spec for duplicate checking.
pub fn xa_chk_binder_name(b: Val) -> Val {
    if symbolp(b) {
        b
    } else if (pairp(b) && symbolp(head(b))) {
        head(b)
    } else {
        None
    }
}

/// Rejects case-insensitive duplicate parameter or variable names in `defun`, `lambda`, `bind`, and `mv-let`.
pub fn xa_chk_dup_binders(xs: Val, seen: Val, what: Val, ctx: Val) -> Val {
    if pairp(xs).is_none() {
        true
    } else {
        let nm = xa_chk_binder_name(head(xs));
        if nm.is_none() {
            xa_chk_dup_binders(tail(xs), seen, what, ctx)
        } else {
            let key = string_downcase(nm.to_string());
            if (xa_sb_has_p(key, seen)).is_none().is_none() {
                panic!("{}", concat("Duplicate ", concat(what, concat(" ", concat(nm.to_string(), concat(" in ", ctx))))));
            } else {
                xa_chk_dup_binders(tail(xs), xa_avl_put(key, true, seen), what, ctx)
            }
        }
    }
}

/// Rejects duplicate variable bindings within parallel `let` and `par-let` binding lists.
pub fn xa_chk_dup_let_bnds(bnds: Val, seen: Val, hn: Val) -> Val {
    if pairp(bnds).is_none() {
        true
    } else {
        let b = head(bnds);
        let nm = (if pairp(b) { xa_chk_binder_name(head(b)) } else { xa_chk_binder_name(b) });
        if nm.is_none() {
            xa_chk_dup_let_bnds(tail(bnds), seen, hn)
        } else {
            let key = string_downcase(nm.to_string());
            if (xa_sb_has_p(key, seen)).is_none().is_none() {
                panic!("{}", concat("Duplicate binding ", concat(nm.to_string(), concat(" in ", hn))));
            } else {
                xa_chk_dup_let_bnds(tail(bnds), xa_avl_put(key, true, seen), hn)
            }
        }
    }
}

/// Encodes a `case` key datum with a type prefix (`y:`, `n:`, `s:`, `o:`) so distinct types never falsely collide.
pub fn xa_chk_case_key_tag(k: Val) -> Val {
    if k.is_none() {
        "o:nil"
    } else if symbolp(k) {
        concat("y:", string_downcase(k.to_string()))
    } else if numberp(k) {
        concat("n:", k.to_string())
    } else if stringp(k) {
        concat("s:", k)
    } else {
        concat("o:", k.to_string())
    }
}

/// Inserts `case` clause keys into an AVL set and raises on any duplicate key across arms.
pub fn xa_chk_case_keys(ks: Val, seen: Val) -> Val {
    if pairp(ks).is_none() {
        seen
    } else {
        let tag = xa_chk_case_key_tag(head(ks));
        if (xa_sb_has_p(tag, seen)).is_none().is_none() {
            panic!("{}", concat("Duplicate case key ", (if head(ks).is_none() { "nil" } else { head(ks).to_string() })));
        } else {
            xa_chk_case_keys(tail(ks), xa_avl_put(tag, true, seen))
        }
    }
}

/// Walks all non-default `case` arms to enforce uniqueness of every match key before lowering.
pub fn xa_chk_case_dups(cls: Val, seen: Val) -> Val {
    if pairp(cls).is_none() {
        true
    } else {
        let cl = head(cls);
        if (pairp(cl) && xa_case_is_def_head_p(head(cl)).is_none()) {
            let hd = head(cl);
            xa_chk_case_dups(tail(cls), xa_chk_case_keys((if pairp(hd) { hd } else { (if hd.is_none() { None } else { vec![hd] }) }), seen))
        } else {
            xa_chk_case_dups(tail(cls), seen)
        }
    }
}

/// Dispatches pre-expansion duplicate-binder and duplicate-case-key checks by special-form head.
pub fn xa_chk_dup_form(hn: Val, args: Val) -> Val {
    if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
        let fn0 = (if pairp(args) { xa_def_hdr_name(head(args)) } else { None });
        if ((!fn0.is_none()) && pairp(tail(args))) {
            xa_chk_dup_binders(nth(1, args), None, "parameter", fn0.to_string())
        } else {
            true
        }
    } else if (hn == "lambda") {
        if pairp(args) {
            xa_chk_dup_binders(head(args), None, "parameter", "lambda")
        } else {
            true
        }
    } else if ((hn == "bind") || (hn == "mv-let")) {
        if pairp(args) {
            xa_chk_dup_binders(head(args), None, "variable", hn)
        } else {
            true
        }
    } else if ((hn == "let") || (hn == "par-let")) {
        if pairp(args) {
            xa_chk_dup_let_bnds(head(args), None, hn)
        } else {
            true
        }
    } else if ((hn == "case") && pairp(args)) {
        xa_chk_case_dups(tail(args), None)
    } else {
        true
    }
}

/// Special-form shape checks (run on the raw user forms, so every pipeline -- AOT, JIT, sandbox, --eval-fast -- rejects
/// malformed special forms with a clear message instead of silently compiling them to nil / the first argument).
/// The messages mirror the reference evaluator's.
/// Computes the length of a proper list or returns `-1` if the list is improper (dotted).
pub fn xa_chk_plen(xs: Val, n: Val) -> Val {
    if pairp(xs) {
        xa_chk_plen(tail(xs), (n + 1))
    } else if xs.is_none() {
        n
    } else {
        -1
    }
}

/// Identifies special forms whose argument list shape and arity are strictly checked before expansion.
pub fn xa_chk_shape_special_p(hn: Val) -> Val {
    xa_str_in(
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
}

/// Validates that a `let`/`let*`/`par-let` binding list is a proper list of 2-element `(binder init)` pairs.
pub fn xa_chk_shape_let_bnds(bnds: Val, hn: Val) -> Val {
    if bnds.is_none() {
        true
    } else if pairp(bnds).is_none() {
        panic!("{}", concat("Malformed ", concat(hn, " bindings list")));
    } else {
        let b = head(bnds);
        let n = (if pairp(b) { xa_chk_plen(b, 0) } else { -1 });
        if ((n == 2) &&
            head(b).is_none().is_none() &&
            (symbolp(head(b)) || (pairp(head(b)) && symbolp(head(head(b)))))) {
            xa_chk_shape_let_bnds(tail(bnds), hn)
        } else {
            panic!("{}", concat("Invalid ", concat(hn, concat(" binding: ", format_sexp(b)))));
        }
    }
}

/// Validates that a parameter list is a proper list of non-nil symbols or `(symbol ...)` typed specs.
pub fn xa_chk_shape_params(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        panic!("{}", "Malformed argument list");
    } else {
        let p = head(ps);
        if ((symbolp(p) && p.is_none().is_none()) || (pairp(p) && symbolp(head(p)))) {
            xa_chk_shape_params(tail(ps))
        } else {
            panic!("{}", "Malformed argument list");
        }
    }
}

/// Validates that a `lambda`/`bind`/`mv-let` parameter list contains only non-nil symbols or 2-element `(sym Type)` pairs without `!` unique types.
pub fn xa_chk_shape_lam_bind_params(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        panic!("{}", "Malformed argument list");
    } else {
        let p = head(ps);
        if (symbolp(p) && p.is_none().is_none()) {
            xa_chk_shape_lam_bind_params(tail(ps))
        } else if (pairp(p) && (xa_chk_plen(p, 0) == 2) && symbolp(head(p)) && head(p).is_none().is_none()) {
            if al_truthy(&(xa_type_is_unique_p(nth(1, p)))) {
                panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
            } else {
                let _b = xa_bor_chk_lambda_param(nth(1, p));
                xa_chk_shape_lam_bind_params(tail(ps))
            }
        } else {
            panic!("{}", "Malformed argument list");
        }
    }
}

/// Validates `case` clause syntax, rejecting improper datum lists and duplicate `else`/`t` default arms.
pub fn xa_chk_shape_case_cls(cls: Val, seen: Val) -> Val {
    if cls.is_none() {
        true
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            panic!("{}", "Malformed case clauses");
        } else if (xa_chk_plen(cl, 0) < 1) {
            panic!("{}", "Malformed case clauses");
        } else if (pairp(head(cl)) && (xa_chk_plen(head(cl), 0) < 0)) {
            panic!("{}", "Malformed case datum list");
        } else if al_truthy(&(xa_case_is_def_head_p(head(cl)))) {
            if al_truthy(&(seen)) {
                panic!("{}", "Duplicate else clause in case");
            } else {
                xa_chk_shape_case_cls(tail(cls), true)
            }
        } else {
            xa_chk_shape_case_cls(tail(cls), seen)
        }
    }
}

/// Validates that every `cond` clause is a non-empty proper list.
pub fn xa_chk_shape_cond_cls(cls: Val) -> Val {
    if cls.is_none() {
        true
    } else {
        let cl = head(cls);
        if cl.is_none() {
            panic!("{}", "Empty cond clause");
        } else if (xa_chk_plen(cl, 0) < 1) {
            panic!("{}", "Malformed cond clauses");
        } else {
            xa_chk_shape_cond_cls(tail(cls))
        }
    }
}

/// Validates that every `match` clause is a non-empty proper list.
pub fn xa_chk_shape_match_cls(cls: Val) -> Val {
    if cls.is_none() {
        true
    } else {
        let cl = head(cls);
        if (xa_chk_plen(cl, 0) < 1) {
            panic!("{}", "Malformed match clauses");
        } else {
            xa_chk_shape_match_cls(tail(cls))
        }
    }
}

/// Second half of special-form shape validation covering `case`, `cond`, `defvar`, `match`, `def*`,
/// `return-val`, `future`, and `->>`.
pub fn xa_chk_shape_form_b(hn: Val, args: Val, n: Val) -> Val {
    if (hn == "case") {
        if (n < 1) {
            panic!("{}", "case requires a key expression");
        } else {
            xa_chk_shape_case_cls(tail(args), None)
        }
    } else if (hn == "cond") {
        xa_chk_shape_cond_cls(args)
    } else if (hn == "defvar") {
        if ((n == 2) && symbolp(head(args)) && head(args).is_none().is_none()) {
            true
        } else {
            panic!("{}", "defvar requires name and value");
        }
    } else if (hn == "match") {
        if (n < 1) {
            panic!("{}", "match requires a scrutinee expression");
        } else {
            xa_chk_shape_match_cls(tail(args))
        }
    } else if (hn == "recv-match") {
        if (n < 1) {
            panic!("{}", "recv-match: expected at least one clause");
        } else {
            xa_chk_shape_match_cls(args)
        }
    } else if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
        if ((n >= 3) && symbolp(head(args)) && head(args).is_none().is_none()) {
            xa_chk_shape_params(nth(1, args))
        } else if ((n >= 3) &&
            pairp(head(args)) &&
            al_truthy(&(xa_proper_list_p(head(args)))) &&
            symbolp(head(head(args))) &&
            head(head(args)).is_none().is_none()) {
            let hi = xa_parse_fn_hdr(head(args), "Function error");
            let _rl = xa_vecn_chk_sig_roles(hi, args);
            xa_chk_shape_params(nth(1, args))
        } else {
            panic!("{}", "defun requires name, params, and body");
        }
    } else if (hn == "return-val") {
        if (n > 1) {
            panic!("{}", "return-val expects at most 1 arg");
        } else {
            true
        }
    } else if (hn == "future") {
        if (n == 1) {
            true
        } else {
            panic!("{}", "future expects 1 arg");
        }
    } else if (hn == "->>") {
        if (n < 1) {
            panic!("{}", "Syntax error: ->> requires at least 1 argument");
        } else {
            xa_chk_shape_thread_steps(tail(args))
        }
    } else {
        true
    }
}

/// Reports whether a lambda return type (or any slot of `(values ...)`) contains an unsupported `!` uniqueness annotation;
/// a dotted `(values i64 . str)` tail is no slot, so it is left to type validation's clean error.
pub fn xa_lam_ret_has_uniq_list_p(xs: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xa_type_is_unique_p(head(xs)))) {
        true
    } else {
        xa_lam_ret_has_uniq_list_p(tail(xs))
    }
}

/// Reports whether a lambda `-> RetType` annotation uses `!` uniqueness (including inside `(values ...)`).
pub fn xa_lam_ret_has_uniq_p(rt: Val) -> Val {
    if al_truthy(&(xa_type_is_unique_p(rt))) {
        true
    } else if (pairp(rt) &&
        symbolp(head(rt)) &&
        (string_downcase(head(rt).to_string()) == "values") &&
        pairp(tail(rt))) {
        xa_lam_ret_has_uniq_list_p(tail(rt))
    } else {
        None
    }
}

/// First half of special-form shape validation covering `if`, `let*`, quote/quasiquote forms, `setq`,
/// `while`, `lambda`, and `mv-let`.
pub fn xa_chk_shape_form_a(hn: Val, args: Val, n: Val) -> Val {
    if (hn == "if") {
        if ((n < 2) || (n > 3)) {
            panic!("{}", "Malformed if");
        } else {
            true
        }
    } else if ((hn == "let") || (hn == "par-let") || (hn == "let*")) {
        if (n < 2) {
            panic!("{}", concat("Malformed ", hn));
        } else {
            xa_chk_shape_let_bnds(head(args), hn)
        }
    } else if (hn == "quote") {
        if (n == 1) {
            true
        } else {
            panic!("{}", "quote expects 1 arg");
        }
    } else if (hn == "quasiquote") {
        if (n == 1) {
            true
        } else {
            panic!("{}", "quasiquote expects 1 arg");
        }
    } else if (hn == "unquote") {
        if (n == 1) {
            true
        } else {
            panic!("{}", "unquote expects 1 arg");
        }
    } else if (hn == "unquote-splicing") {
        if (n == 1) {
            true
        } else {
            panic!("{}", "unquote-splicing expects 1 arg");
        }
    } else if (hn == "setq") {
        if (n == 2).is_none() {
            panic!("{}", "Malformed setq");
        } else if (symbolp(head(args)) && head(args).is_none().is_none()) {
            true
        } else {
            panic!("{}", concat("setq target must be symbol: ", format_sexp(head(args))));
        }
    } else if (hn == "while") {
        if (n < 1) {
            panic!("{}", "Malformed while");
        } else {
            true
        }
    } else if (hn == "lambda") {
        if (n < 2) {
            panic!("{}", "lambda requires params and body");
        } else if (pairp(tail(args)) && symbolp(nth(1, args)) && ((nth(1, args)).to_string() == "->") && (n < 4)) {
            panic!("{}", "Malformed lambda: -> return type requires a body");
        } else if (pairp(tail(args)) &&
            symbolp(nth(1, args)) &&
            ((nth(1, args)).to_string() == "->") &&
            al_truthy(&(xa_lam_ret_has_uniq_p(nth(2, args))))) {
            panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda return type");
        } else {
            xa_chk_shape_lam_bind_params(xa_ref_lam_strip_preds(head(args)))
        }
    } else if ((hn == "bind") || (hn == "mv-let")) {
        if (n < 3) {
            panic!("{}", "mv-let requires vars, producer, and body");
        } else {
            xa_chk_shape_lam_bind_params(head(args))
        }
    } else {
        xa_chk_shape_form_b(hn, args, n)
    }
}

/// Enforces proper argument list and arity/shape invariants for all recognized special forms before expansion.
pub fn xa_chk_shape_form(hn: Val, args: Val) -> Val {
    if al_truthy(&(xa_chk_shape_special_p(hn))) {
        let n = xa_chk_plen(args, 0);
        if (n < 0) {
            panic!("{}", concat("Malformed ", concat(hn, ": improper argument list")));
        } else {
            xa_chk_shape_form_a(hn, args, n)
        }
    } else {
        true
    }
}

/// Runs shape, duplicate-binder, and internal-op checks on a compound user form before macro expansion.
pub fn xa_chk_internal_form(hd: Val, hn: Val, args: Val, istop: Val, rem: Val, allow_stash: Val) -> Val {
    let _shape = xa_chk_shape_form(hn, args);
    if (hn == "quote") {
        xa_check_internal_loop(rem, allow_stash)
    } else if (hn == "__xa_vec_lit") {
        if (xa_chk_plen(args, 0) < 0) {
            panic!("{}", "Malformed vector literal: improper argument list");
        } else {
            xa_check_internal_loop(rem, allow_stash)
        }
    } else {
        let _dup = xa_chk_dup_form(hn, args);
        xa_chk_internal_form_b(hd, hn, args, istop, rem, allow_stash)
    }
}

/// Pushes each element of a quasiquoted vector's element list onto a `(expr . depth)` worklist.
pub fn xa_chk_push_qq_list(xs: Val, d: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xa_chk_push_qq_list(tail(xs), d, cons(cons(head(xs), d), stk))
    } else {
        cons(cons(xs, d), stk)
    }
}

/// Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto the top-level-tagged
/// check stack.
pub fn xa_chk_push_qq_unq(stk: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let d = tail(it);
        if pairp(e).is_none() {
            xa_chk_push_qq_unq(rem, out)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
                xa_chk_push_qq_unq(xa_chk_push_qq_list(tl, d, rem), out)
            } else if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "unquote") ||
                    (string_downcase(hd.to_string()) == "unquote-splicing")) &&
                pairp(tl) &&
                tail(tl).is_none()) {
                if (d == 0) {
                    xa_chk_push_qq_unq(rem, cons(cons(head(tl), None), out))
                } else {
                    xa_chk_push_qq_unq(cons(cons(head(tl), (d - 1)), rem), out)
                }
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tl) &&
                tail(tl).is_none()) {
                xa_chk_push_qq_unq(cons(cons(head(tl), (d + 1)), rem), out)
            } else {
                xa_chk_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), out)
            }
        }
    }
}

/// Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto a flat symbol-check stack.
pub fn xa_chk_push_qq_unq_raw(stk: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let d = tail(it);
        if pairp(e).is_none() {
            xa_chk_push_qq_unq_raw(rem, out)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
                xa_chk_push_qq_unq_raw(xa_chk_push_qq_list(tl, d, rem), out)
            } else if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "unquote") ||
                    (string_downcase(hd.to_string()) == "unquote-splicing")) &&
                pairp(tl) &&
                tail(tl).is_none()) {
                if (d == 0) {
                    xa_chk_push_qq_unq_raw(rem, cons(head(tl), out))
                } else {
                    xa_chk_push_qq_unq_raw(cons(cons(head(tl), (d - 1)), rem), out)
                }
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tl) &&
                tail(tl).is_none()) {
                xa_chk_push_qq_unq_raw(cons(cons(head(tl), (d + 1)), rem), out)
            } else {
                xa_chk_push_qq_unq_raw(cons(cons(hd, d), cons(cons(tl, d), rem)), out)
            }
        }
    }
}

/// Validates `defmacro` parameter lists (including dotted rest params) against forbidden internal compiler names.
pub fn xa_chk_defmacro_params_bad(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if symbolp(ps) {
        if al_truthy(&(xa_chk_bad_bind_p(ps.to_string(), None))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", ps.to_string()));
        } else {
            true
        }
    } else if pairp(ps) {
        let p = head(ps);
        let _ok = if (symbolp(p) && al_truthy(&(xa_chk_bad_bind_p(p.to_string(), None)))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", p.to_string()))
        } else {
            true
        };
        xa_chk_defmacro_params_bad(tail(ps))
    } else {
        true
    }
}

/// Dispatches per-special-form traversal rules for the pre-expansion internal-op security and hygiene check; a top-level
/// `module` body is walked as top-level forms (as in the frontend scan), so its definitions get definition rules.
pub fn xa_chk_internal_form_b(hd: Val, hn: Val, args: Val, istop: Val, rem: Val, allow_stash: Val) -> Val {
    if ((hn == "quote") || (hn == "__xa_vec_lit")) {
        xa_check_internal_loop(rem, allow_stash)
    } else if (hn == "quasiquote") {
        if (pairp(args) && tail(args).is_none()) {
            xa_check_internal_loop(xa_chk_push_qq_unq(vec![cons(head(args), 0)], rem), allow_stash)
        } else {
            xa_check_internal_loop(rem, allow_stash)
        }
    } else if (al_truthy(&(istop)) && (hn == "defmacro")) {
        if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
            let _mok = if (symbolp(head(args)) && al_truthy(&(xa_chk_bad_bind_p(head(args).to_string(), None)))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", head(args).to_string()))
            } else {
                true
            };
            let _pok = xa_chk_defmacro_params_bad(nth(1, args));
            xa_check_internal_loop(xa_chk_push_exprs(tail(tail(args)), None, rem), allow_stash)
        } else {
            xa_check_internal_loop(rem, allow_stash)
        }
    } else if al_truthy(&(xa_chk_bad_op_head_opts(hn, allow_stash))) {
        panic!("{}", concat("Forbidden internal compiler op in user code: ", hd.to_string()));
    } else if (al_truthy(&(istop)) && (hn == "trait")) {
        xa_check_internal_loop(xa_chk_trait_args(args, rem), allow_stash)
    } else if (al_truthy(&(istop)) && (hn == "impl")) {
        if pairp(args) {
            let _dok = xa_chk_decl_loop(vec![head(args)]);
            xa_check_internal_loop(xa_chk_push_exprs(tail(args), true, rem), allow_stash)
        } else {
            xa_check_internal_loop(rem, allow_stash)
        }
    } else if ((hn == "let") || (hn == "par-let") || (hn == "let*")) {
        if pairp(args) {
            xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, xa_chk_let_bnds(head(args), rem)), allow_stash)
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if (hn == "cond") {
        xa_check_internal_loop(xa_chk_cond_cls(args, rem), allow_stash)
    } else if (hn == "case") {
        if pairp(args) {
            xa_check_internal_loop(cons(cons(head(args), None), xa_chk_case_cls(tail(args), rem)), allow_stash)
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if (hn == "match") {
        if pairp(args) {
            xa_check_internal_loop(cons(cons(head(args), None), xa_chk_match_cls(tail(args), rem)), allow_stash)
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if (hn == "recv-match") {
        xa_check_internal_loop(xa_chk_recv_cls(args, rem), allow_stash)
    } else if (hn == "lambda") {
        if pairp(args) {
            let _pok = xa_chk_typed_params(head(args));
            let lh = xa_parse_lambda_hdr(args);
            let _rok = (if al_truthy(&(nth(2, lh))) { xa_chk_decl_loop(vec![nth(3, lh)]) } else { true });
            xa_check_internal_loop(xa_chk_push_exprs(nth(4, lh), None, rem), allow_stash)
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if ((hn == "mv-let") || (hn == "bind")) {
        if pairp(args) {
            let _pok = xa_chk_typed_params(head(args));
            xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, rem), allow_stash)
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if ((hn == "setq") || (hn == "defvar")) {
        if pairp(args) {
            let vn = head(args);
            if symbolp(vn) {
                if al_truthy(&(xa_chk_bad_bind_p(vn.to_string(), (hn == "setq")))) {
                    panic!("{}", concat("Forbidden internal compiler op in user code: ", vn.to_string()));
                } else {
                    xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, rem), allow_stash)
                }
            } else {
                xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
            }
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if (al_truthy(&(istop)) &&
        ((hn == "defun") || (hn == "def") || (hn == "def-") || (hn == "defun-local"))) {
        let fn_ = (if pairp(args) { xa_def_hdr_name(head(args)) } else { None });
        if ((!fn_.is_none()) && pairp(tail(args)) && al_truthy(&(xa_chk_param_list_p(nth(1, args))))) {
            let _fnok = if al_truthy(&(xa_chk_bad_bind_p(fn_.to_string(), None))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", fn_.to_string()))
            } else {
                true
            };
            let _hdok = (if pairp(head(args)) { xa_chk_decl_loop(vec![head(args)]) } else { true });
            let _pok = xa_chk_typed_params(nth(1, args));
            let rest = tail(tail(args));
            if al_truthy(&(xa_defun_has_ret_p(rest))) {
                let _rok = xa_chk_decl_loop(vec![nth(1, rest)]);
                xa_check_internal_loop(xa_chk_push_exprs(tail(tail(rest)), None, rem), allow_stash)
            } else {
                xa_check_internal_loop(xa_chk_push_exprs(rest, None, rem), allow_stash)
            }
        } else {
            xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        }
    } else if (al_truthy(&(istop)) &&
        ((hn == "defstruct") || (hn == "struct") || (hn == "data") || (hn == "type"))) {
        let _dok = xa_chk_decl_loop(xa_chk_push_list(xa_nt_decl_args(hn, args), None));
        xa_check_internal_loop(rem, allow_stash)
    } else if (al_truthy(&(istop)) && (hn == "export")) {
        xa_check_internal_loop(xa_chk_syms_or_exprs(args, None, rem), allow_stash)
    } else if (al_truthy(&(istop)) && ((hn == "extern-c") || (hn == "export-c"))) {
        let _dok = xa_chk_decl_loop(xa_chk_push_list(args, None));
        xa_check_internal_loop(rem, allow_stash)
    } else if (al_truthy(&(istop)) && (hn == "module") && pairp(args) && al_truthy(&(xa_proper_list_p(args)))) {
        xa_check_internal_loop(cons(cons(head(args), None), xa_chk_push_exprs(tail(args), true, rem)), allow_stash)
    } else {
        xa_check_internal_loop(xa_chk_push_proper_exprs(args, None, rem), allow_stash)
    }
}

/// Explicit-stack driver checking all user forms for malformed special forms, duplicate binders, and
/// forbidden `__xa_*` ops.
pub fn xa_check_internal_loop(stk: Val, allow_stash: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let istop = tail(top);
        if symbolp(expr) {
            let sn = expr.to_string();
            if al_truthy(&(xa_chk_bad_val_sym_p(sn))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", sn));
            } else {
                xa_check_internal_loop(rem, allow_stash)
            }
        } else if pairp(expr).is_none() {
            xa_check_internal_loop(rem, allow_stash)
        } else {
            let hd = head(expr);
            if symbolp(hd) {
                xa_chk_internal_form(hd, string_downcase(hd.to_string()), tail(expr), istop, rem, allow_stash)
            } else {
                xa_check_internal_loop(xa_chk_push_proper_exprs(expr, None, rem), allow_stash)
            }
        }
    }
}

/// Preflight gate ensuring forms contain no malformed special forms, duplicate binders, or internal ops
/// (optionally allowing host stash ops in trusted evaluator builds).
pub fn xa_check_no_internal_ops_opts(forms: Val, allow_stash: Val) -> Val {
    xa_check_internal_loop(xa_chk_push_exprs(forms, true, None), allow_stash)
}

/// Preflight gate ensuring raw user code contains no malformed special forms, duplicate binders, or internal
/// `__xa_*` ops.
pub fn xa_check_no_internal_ops(forms: Val) -> Val {
    xa_check_no_internal_ops_opts(forms, None)
}

/// Lightweight explicit-stack scan rejecting forbidden `__xa_*` symbols without re-running full special-form
/// shape checks.
pub fn xa_chk_int_syms_loop(stk: Val, allow_stash: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            let sn = e.to_string();
            if al_truthy(&(xa_chk_bad_val_sym_p(sn))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", sn));
            } else {
                xa_chk_int_syms_loop(rem, allow_stash)
            }
        } else if pairp(e).is_none() {
            xa_chk_int_syms_loop(rem, allow_stash)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if symbolp(hd) {
                let hn = string_downcase(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_chk_int_syms_loop(rem, allow_stash)
                } else if (hn == "quasiquote") {
                    if (pairp(tl) && tail(tl).is_none()) {
                        xa_chk_int_syms_loop(xa_chk_push_qq_unq_raw(vec![cons(head(tl), 0)], rem), allow_stash)
                    } else {
                        xa_chk_int_syms_loop(rem, allow_stash)
                    }
                } else if al_truthy(&(xa_chk_bad_op_head_opts(hn, allow_stash))) {
                    panic!("{}", concat("Forbidden internal compiler op in user code: ", hd.to_string()));
                } else {
                    xa_chk_int_syms_loop(xa_chk_push_list(xa_nt_decl_args(hn, tl), rem), allow_stash)
                }
            } else {
                xa_chk_int_syms_loop(xa_chk_push_list(e, rem), allow_stash)
            }
        }
    }
}

/// Post-module/macro guard ensuring expanded code introduces no forbidden `__xa_*` references
/// (optionally allowing host stash ops in trusted evaluator builds).
pub fn xa_check_no_internal_syms_only_opts(forms: Val, allow_stash: Val) -> Val {
    xa_chk_int_syms_loop(xa_chk_push_list(forms, None), allow_stash)
}

/// Post-module/macro guard ensuring expanded code introduces no forbidden user-facing `__xa_*` symbol references.
pub fn xa_check_no_internal_syms_only(forms: Val) -> Val {
    xa_check_no_internal_syms_only_opts(forms, None)
}

/// Recognizes reserved `xa-std-*`, `xa-pvec-*`, and `__xa_*` internal names that sandboxed code may not redefine.
pub fn xa_sb_std_or_int_name_p(s: Val) -> Val {
    let low = string_downcase(s);
    (
        (
            (low.len() >= 7) &&
            ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")
        ) ||
        (
            (
                (low.len() >= 8) &&
                ((&low[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-pvec-")
            ) ||
            (
                (low.len() >= 5) &&
                ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
            )
        )
    )
}

/// Sandbox preflight rejecting top-level definitions that attempt to shadow `xa-std-*` or `__xa_*` names.
pub fn xa_sb_check_no_std_redef(forms: Val) -> Val {
    if forms.is_none() {
        true
    } else {
        let f0 = head(forms);
        let f = if (pairp(f0) && (head(f0) == sym("__xa_mod_top")) && pairp(tail(tail(f0)))) {
            nth(2, f0)
        } else {
            f0
        };
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "defun") ||
                (hn == "defun-local") ||
                (hn == "def") ||
                (hn == "def-") ||
                (hn == "defvar")) {
                let nm = (if pairp(tail(f)) { xa_def_hdr_name(nth(1, f)) } else { None });
                if ((!nm.is_none()) && al_truthy(&(xa_sb_std_or_int_name_p(nm.to_string())))) {
                    panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
                } else {
                    xa_sb_check_no_std_redef(tail(forms))
                }
            } else {
                xa_sb_check_no_std_redef(tail(forms))
            }
        } else {
            xa_sb_check_no_std_redef(tail(forms))
        }
    }
}

/// Verifies a list is proper and bounded by `lim` elements under sandbox AST resource limits.
pub fn xa_sb_check_proper_list(xs: Val, lim: Val) -> Val {
    if xs.is_none() {
        true
    } else if (lim <= 0) {
        panic!("{}", "Sandbox quoted literal too large");
    } else if pairp(xs) {
        xa_sb_check_proper_list(tail(xs), (lim - 1))
    } else {
        panic!("{}", "Sandbox improper list in code position");
    }
}

/// Explicit-stack quota checker bounding quoted-datum size (<=4096 conses) and nesting depth (<=128) in sandbox mode.
pub fn xa_sb_check_quoted_loop(qstk: Val, qcnt: Val) -> Val {
    if (qcnt > 4096) {
        panic!("{}", "Sandbox quoted literal too large");
    } else if qstk.is_none() {
        qcnt
    } else {
        let top = head(qstk);
        let rem = tail(qstk);
        let val = head(top);
        let d = tail(top);
        if (d > 128) {
            panic!("{}", "Sandbox AST depth limit exceeded");
        } else if pairp(val) {
            let s1 = cons(cons(tail(val), d), rem);
            xa_sb_check_quoted_loop(cons(cons(head(val), (d + 1)), s1), (qcnt + 1))
        } else {
            xa_sb_check_quoted_loop(rem, qcnt)
        }
    }
}

/// Validates a quoted literal against sandbox depth/size caps and charges its nodes to the 32,768 total AST budget.
pub fn xa_sb_check_quoted(datum: Val, depth: Val, nodes: Val) -> Val {
    let qcnt = xa_sb_check_quoted_loop(vec![cons(datum, depth)], 0);
    let nn = (nodes + (qcnt + 1));
    if (nn > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else {
        nn
    }
}

/// Walks a quasiquoted `__xa_vec_lit` element list under sandbox quotas, queueing depth-0 `,@` splices as code
/// and other elements individually without treating tail sublists as dotted unquote/quasiquote forms.
pub fn xa_sb_check_qq_vec(xs: Val, d: Val, qqd: Val, qstk: Val, astk: Val, nodes: Val, qcnt: Val) -> Val {
    if (qcnt > 4096) {
        panic!("{}", "Sandbox quoted literal too large");
    } else if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if xs.is_none() {
        xa_sb_check_qq_loop(qstk, astk, nodes, qcnt)
    } else if pairp(xs).is_none() {
        panic!("{}", "Malformed vector literal");
    } else {
        let el = head(xs);
        let rest = tail(xs);
        if ((qqd == 0) &&
            pairp(el) &&
            symbolp(head(el)) &&
            (string_downcase(head(el).to_string()) == "unquote-splicing")) {
            if xa_qq_one_arg_p(tail(el)).is_none() {
                panic!("{}", "Sandbox improper list in code position");
            } else {
                xa_sb_check_qq_vec(rest, d, qqd, qstk, cons(cons(nth(1, el), (d + 1)), astk), (nodes + 2), (qcnt + 1))
            }
        } else {
            xa_sb_check_qq_vec(rest, d, qqd, cons(vec![el, (d + 1), qqd], qstk), astk, (nodes + 1), (qcnt + 1))
        }
    }
}

/// Sandbox AST quota validator for `quasiquote` templates that bounds literal nodes while queueing depth-0 unquotes.
pub fn xa_sb_check_qq_loop(qstk: Val, astk: Val, nodes: Val, qcnt: Val) -> Val {
    if (qcnt > 4096) {
        panic!("{}", "Sandbox quoted literal too large");
    } else if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if qstk.is_none() {
        cons(astk, nodes)
    } else {
        let top = head(qstk);
        let rem = tail(qstk);
        let val = nth(0, top);
        let d = nth(1, top);
        let qqd = nth(2, top);
        if (d > 128) {
            panic!("{}", "Sandbox AST depth limit exceeded");
        } else if pairp(val).is_none() {
            xa_sb_check_qq_loop(rem, astk, (nodes + 1), qcnt)
        } else {
            let hd = head(val);
            let tl = tail(val);
            if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
                xa_sb_check_qq_vec(tl, d, qqd, rem, astk, (nodes + 1), (qcnt + 1))
            } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "unquote")) {
                if xa_qq_one_arg_p(tl).is_none() {
                    panic!("{}", "Sandbox improper list in code position");
                } else if (qqd == 0) {
                    xa_sb_check_qq_loop(rem, cons(cons(head(tl), (d + 1)), astk), (nodes + 2), qcnt)
                } else {
                    xa_sb_check_qq_loop(cons(vec![head(tl), (d + 1), (qqd - 1)], rem), astk, (nodes + 1), (qcnt + 1))
                }
            } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "unquote-splicing")) {
                if xa_qq_one_arg_p(tl).is_none() {
                    panic!("{}", "Sandbox improper list in code position");
                } else if (qqd == 0) {
                    panic!("{}", "unquote-splicing (,@) only valid inside list quasiquote");
                } else {
                    xa_sb_check_qq_loop(cons(vec![head(tl), (d + 1), (qqd - 1)], rem), astk, (nodes + 1), (qcnt + 1))
                }
            } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "quasiquote")) {
                if xa_qq_one_arg_p(tl).is_none() {
                    panic!("{}", "Sandbox improper list in code position");
                } else {
                    xa_sb_check_qq_loop(cons(vec![head(tl), (d + 1), (qqd + 1)], rem), astk, (nodes + 1), (qcnt + 1))
                }
            } else if ((qqd == 0) &&
                pairp(hd) &&
                symbolp(head(hd)) &&
                (string_downcase(head(hd).to_string()) == "unquote-splicing")) {
                if xa_qq_one_arg_p(tail(hd)).is_none() {
                    panic!("{}", "Sandbox improper list in code position");
                } else {
                    xa_sb_check_qq_loop(cons(vec![tl, d, 0], rem), cons(cons(nth(1, hd), (d + 1)), astk), (nodes + 2), (qcnt + 1))
                }
            } else {
                let s1 = cons(vec![tl, d, qqd], rem);
                xa_sb_check_qq_loop(cons(vec![hd, (d + 1), qqd], s1), astk, (nodes + 1), (qcnt + 1))
            }
        }
    }
}

/// Pushes a proper list's elements onto the sandbox AST check stack while enforcing the 32,768-node budget.
pub fn xa_sb_push_list_checked(xs: Val, depth: Val, stk: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if xs.is_none() {
        cons(stk, nodes)
    } else if pairp(xs).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        xa_sb_push_list_checked(tail(xs), depth, cons(cons(head(xs), depth), stk), (nodes + 1))
    }
}

/// Validates type/struct declaration subtrees against sandbox proper-list, depth (<=128), and total node limits.
pub fn xa_sb_check_decl_loop(dstk: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if dstk.is_none() {
        nodes
    } else {
        let top = head(dstk);
        let rem = tail(dstk);
        let node = head(top);
        let d = tail(top);
        if (d > 128) {
            panic!("{}", "Sandbox AST depth limit exceeded");
        } else if pairp(node).is_none() {
            xa_sb_check_decl_loop(rem, (nodes + 1))
        } else {
            let pr = xa_sb_push_list_checked(node, (d + 1), rem, (nodes + 1));
            xa_sb_check_decl_loop(head(pr), tail(pr))
        }
    }
}

/// Validates `let`/`let*` bindings and optional type annotations under sandbox AST depth and node caps.
pub fn xa_sb_check_let_bnds(bnds: Val, depth: Val, stk: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if bnds.is_none() {
        cons(stk, nodes)
    } else if pairp(bnds).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || pairp(tail(b)).is_none() || (!tail(tail(b)).is_none())) {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let lhs = head(b);
            let rhs = nth(1, b);
            if symbolp(lhs) {
                xa_sb_check_let_bnds(tail(bnds), depth, cons(cons(rhs, (depth + 2)), stk), (nodes + 2))
            } else if (pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && tail(tail(lhs)).is_none()) {
                let nn = xa_sb_check_decl_loop(vec![cons(nth(1, lhs), (depth + 2))], (nodes + 2));
                xa_sb_check_let_bnds(tail(bnds), depth, cons(cons(rhs, (depth + 2)), stk), nn)
            } else {
                panic!("{}", "Sandbox improper list in code position");
            }
        }
    }
}

/// Validates `cond` clause shapes and charges their subexpressions to the sandbox AST node budget.
pub fn xa_sb_check_cond_cls(cls: Val, depth: Val, stk: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if cls.is_none() {
        cons(stk, nodes)
    } else if pairp(cls).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let pr = xa_sb_push_list_checked(cl, (depth + 2), stk, (nodes + 1));
            xa_sb_check_cond_cls(tail(cls), depth, head(pr), tail(pr))
        }
    }
}

/// Validates `case` key datums as quoted literals and queues clause bodies under sandbox AST caps.
pub fn xa_sb_check_case_cls(cls: Val, depth: Val, stk: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if cls.is_none() {
        cons(stk, nodes)
    } else if pairp(cls).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let nn = xa_sb_check_quoted(head(cl), (depth + 2), (nodes + 1));
            let pr = xa_sb_push_list_checked(tail(cl), (depth + 2), stk, nn);
            xa_sb_check_case_cls(tail(cls), depth, head(pr), tail(pr))
        }
    }
}

/// Pushes pattern constructor arguments onto the sandbox pattern-complexity stack while counting `or` arity.
pub fn xa_sb_push_pat_args(xs: Val, depth: Val, ordepth: Val, pstk: Val, nodes: Val, arms: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if xs.is_none() {
        vec![pstk, nodes, arms]
    } else if pairp(xs).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        xa_sb_push_pat_args(tail(xs), depth, ordepth, cons(vec![head(xs), depth, ordepth], pstk), (nodes + 1), (arms + 1))
    }
}

/// Enforces sandbox limits on match patterns: depth <=128, `or` arity <=16, `or` nesting <=4, and Cartesian
/// product <=64.
pub fn xa_sb_check_pat_loop(pstk: Val, nodes: Val, orprod: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if pstk.is_none() {
        cons(nodes, orprod)
    } else {
        let top = head(pstk);
        let rem = tail(pstk);
        let pat = nth(0, top);
        let d = nth(1, top);
        let od = nth(2, top);
        if (d > 128) {
            panic!("{}", "Sandbox AST depth limit exceeded");
        } else if pairp(pat).is_none() {
            xa_sb_check_pat_loop(rem, (nodes + 1), orprod)
        } else {
            let hd = head(pat);
            if symbolp(hd) {
                let hn = string_downcase(hd.to_string());
                if (hn == "quote") {
                    if (pairp(tail(pat)).is_none() || (!tail(tail(pat)).is_none())) {
                        panic!("{}", "Sandbox improper list in code position");
                    } else {
                        let nn = xa_sb_check_quoted(nth(1, pat), (d + 1), (nodes + 1));
                        xa_sb_check_pat_loop(rem, nn, orprod)
                    }
                } else if (hn == "__xa_vec_lit") {
                    let _ok = xa_sb_check_proper_list(tail(pat), 4096);
                    let nn = xa_sb_check_quoted(tail(pat), (d + 1), (nodes + 1));
                    xa_sb_check_pat_loop(rem, nn, orprod)
                } else if (hn == "or") {
                    let nod = (od + 1);
                    let pr = xa_sb_push_pat_args(tail(pat), (d + 1), nod, rem, (nodes + 1), 0);
                    let arms = nth(2, pr);
                    let mult = (if (arms > 1) { arms } else { 1 });
                    let nprod = (orprod * mult);
                    if ((arms > 16) || (nod > 4) || (nprod > 64)) {
                        panic!("{}", "Sandbox match complexity limit exceeded: pattern or-expansion limit exceeded");
                    } else {
                        xa_sb_check_pat_loop(head(pr), nth(1, pr), nprod)
                    }
                } else {
                    let pr = xa_sb_push_pat_args(tail(pat), (d + 1), od, rem, (nodes + 1), 0);
                    xa_sb_check_pat_loop(head(pr), nth(1, pr), orprod)
                }
            } else {
                let pr = xa_sb_push_pat_args(pat, (d + 1), od, rem, (nodes + 1), 0);
                xa_sb_check_pat_loop(head(pr), nth(1, pr), orprod)
            }
        }
    }
}

/// Validates all `match` clauses under sandbox pattern-expansion (total product <=256) and AST node caps.
pub fn xa_sb_check_match_cls(cls: Val, depth: Val, stk: Val, nodes: Val, ormult: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if cls.is_none() {
        vec![stk, nodes, ormult]
    } else if pairp(cls).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let ppr = xa_sb_check_pat_loop(vec![vec![head(cl), (depth + 2), 0]], (nodes + 1), 1);
            let nn = head(ppr);
            let nm = (if (tail(ppr) > 1) { (ormult + tail(ppr)) } else { ormult });
            if (nm > 256) {
                panic!("{}", "Sandbox match complexity limit exceeded");
            } else {
                let pr = xa_sb_push_list_checked(tail(cl), (depth + 2), stk, nn);
                xa_sb_check_match_cls(tail(cls), depth, head(pr), tail(pr), nm)
            }
        }
    }
}

/// Validates `recv-match` patterns, `:when` guards, bodies, and `:after` arms under sandbox complexity limits.
pub fn xa_sb_check_recv_cls(cls: Val, depth: Val, stk: Val, nodes: Val, ormult: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if cls.is_none() {
        vec![stk, nodes, ormult]
    } else if pairp(cls).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let pat = head(cl);
            if (pairp(pat) && symbolp(head(pat)) && (string_downcase(head(pat).to_string()) == ":after")) {
                let pr1 = xa_sb_push_list_checked(tail(pat), (depth + 2), stk, (nodes + 1));
                let pr2 = xa_sb_push_list_checked(tail(cl), (depth + 2), head(pr1), tail(pr1));
                xa_sb_check_recv_cls(tail(cls), depth, head(pr2), tail(pr2), ormult)
            } else {
                let ppr = xa_sb_check_pat_loop(vec![vec![pat, (depth + 2), 0]], (nodes + 1), 1);
                let nn = head(ppr);
                let nm = (if (tail(ppr) > 1) { (ormult + tail(ppr)) } else { ormult });
                if (nm > 256) {
                    panic!("{}", "Sandbox match complexity limit exceeded");
                } else {
                    let rest = tail(cl);
                    let exprs = if (pairp(rest) && symbolp(head(rest)) && (string_downcase(head(rest).to_string()) == ":when")) {
                        tail(rest)
                    } else {
                        rest
                    };
                    let pr = xa_sb_push_list_checked(exprs, (depth + 2), stk, nn);
                    xa_sb_check_recv_cls(tail(cls), depth, head(pr), tail(pr), nm)
                }
            }
        }
    }
}

/// Validates typed `lambda`/`bind`/`mv-let` binders (bare symbols or 2-element `(sym Type)` pairs) under sandbox AST limits.
pub fn xa_sb_check_lam_params(ps: Val, depth: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if ps.is_none() {
        nodes
    } else if pairp(ps).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let p = head(ps);
        if symbolp(p) {
            xa_sb_check_lam_params(tail(ps), depth, (nodes + 1))
        } else if (pairp(p) && symbolp(head(p)) && pairp(tail(p)) && tail(tail(p)).is_none()) {
            let nn = xa_sb_check_decl_loop(vec![cons(nth(1, p), (depth + 2))], (nodes + 1));
            xa_sb_check_lam_params(tail(ps), depth, nn)
        } else {
            panic!("{}", "Sandbox improper list in code position");
        }
    }
}

/// Validates typed `defun` parameters (including optional type expressions and refinement predicates) under
/// sandbox caps.
pub fn xa_sb_check_typed_params(ps: Val, depth: Val, nodes: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if ps.is_none() {
        nodes
    } else if pairp(ps).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let p = head(ps);
        if symbolp(p) {
            xa_sb_check_typed_params(tail(ps), depth, (nodes + 1))
        } else if (pairp(p) && symbolp(head(p)) && pairp(tail(p))) {
            if tail(tail(p)).is_none() {
                let nn = xa_sb_check_decl_loop(vec![cons(nth(1, p), (depth + 2))], (nodes + 1));
                xa_sb_check_typed_params(tail(ps), depth, nn)
            } else if tail(tail(tail(p))).is_none() {
                let nn = xa_sb_check_decl_loop(vec![cons(nth(1, p), (depth + 2))], (nodes + 1));
                let nn2 = xa_sb_ast_loop(vec![cons(nth(2, p), (depth + 2))], nn, 0);
                xa_sb_check_typed_params(tail(ps), depth, nn2)
            } else {
                panic!("{}", "Sandbox improper list in code position");
            }
        } else {
            panic!("{}", "Sandbox improper list in code position");
        }
    }
}

/// Ensures sandboxed `data` declarations do not define ADT variants shadowing `xa-std-*` or `__xa_*` names.
pub fn xa_sb_check_data_vars(vs: Val) -> Val {
    if vs.is_none() {
        true
    } else if pairp(vs).is_none() {
        panic!("{}", "Sandbox improper list in code position");
    } else {
        let v = head(vs);
        let vn = (if symbolp(v) { v.to_string() } else { (if (pairp(v) && symbolp(head(v))) { head(v).to_string() } else { "" }) });
        if ((vn.len() > 0) && al_truthy(&(xa_sb_std_or_int_name_p(vn)))) {
            panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
        } else {
            xa_sb_check_data_vars(tail(vs))
        }
    }
}

/// Per-special-form sandbox AST validator checking proper-list shapes, stdlib redefinition bans, and complexity caps.
pub fn xa_sb_ast_form(hd: Val, hn: Val, args: Val, depth: Val, rem: Val, nodes: Val, ormult: Val) -> Val {
    if (hn == "quote") {
        if (pairp(args).is_none() || (!tail(args).is_none())) {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let nn = xa_sb_check_quoted(head(args), (depth + 1), nodes);
            xa_sb_ast_loop(rem, nn, ormult)
        }
    } else if (hn == "quasiquote") {
        if (pairp(args).is_none() || (!tail(args).is_none())) {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let qpr = xa_sb_check_qq_loop(vec![vec![head(args), (depth + 1), 0]], rem, (nodes + 1), 0);
            xa_sb_ast_loop(head(qpr), tail(qpr), ormult)
        }
    } else if (hn == "__xa_vec_lit") {
        let _ok = xa_sb_check_proper_list(args, 4096);
        let nn = xa_sb_check_quoted(args, (depth + 1), nodes);
        xa_sb_ast_loop(rem, nn, ormult)
    } else if ((hn == "let") || (hn == "let*")) {
        if pairp(args).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let bpr = xa_sb_check_let_bnds(head(args), depth, rem, nodes);
            let pr = xa_sb_push_list_checked(tail(args), (depth + 1), head(bpr), tail(bpr));
            xa_sb_ast_loop(head(pr), tail(pr), ormult)
        }
    } else if (hn == "cond") {
        let pr = xa_sb_check_cond_cls(args, depth, rem, nodes);
        xa_sb_ast_loop(head(pr), tail(pr), ormult)
    } else if (hn == "case") {
        if pairp(args).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let cpr = xa_sb_check_case_cls(tail(args), depth, cons(cons(head(args), (depth + 1)), rem), (nodes + 1));
            xa_sb_ast_loop(head(cpr), tail(cpr), ormult)
        }
    } else if (hn == "match") {
        if pairp(args).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let mpr = xa_sb_check_match_cls(tail(args), depth, cons(cons(head(args), (depth + 1)), rem), (nodes + 1), ormult);
            xa_sb_ast_loop(nth(0, mpr), nth(1, mpr), nth(2, mpr))
        }
    } else if (hn == "recv-match") {
        let rpr = xa_sb_check_recv_cls(args, depth, rem, (nodes + 1), ormult);
        xa_sb_ast_loop(nth(0, rpr), nth(1, rpr), nth(2, rpr))
    } else if (hn == "lambda") {
        if pairp(args).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let nn = xa_sb_check_lam_params(head(args), depth, nodes);
            let lh = xa_parse_lambda_hdr(args);
            let rn = if al_truthy(&(nth(2, lh))) {
                xa_sb_check_decl_loop(vec![cons(nth(3, lh), (depth + 1))], nn)
            } else {
                nn
            };
            let pr = xa_sb_push_list_checked(nth(4, lh), (depth + 1), rem, rn);
            xa_sb_ast_loop(head(pr), tail(pr), ormult)
        }
    } else if ((hn == "mv-let") || (hn == "bind")) {
        if pairp(args).is_none() {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let nn = xa_sb_check_lam_params(head(args), depth, nodes);
            let pr = xa_sb_push_list_checked(tail(args), (depth + 1), rem, nn);
            xa_sb_ast_loop(head(pr), tail(pr), ormult)
        }
    } else if ((hn == "defun") || (hn == "def") || (hn == "def-") || (hn == "defun-local")) {
        let fn0 = (if pairp(args) { xa_def_hdr_name(head(args)) } else { None });
        if (pairp(args).is_none() || fn0.is_none() || pairp(tail(args)).is_none()) {
            panic!("{}", "Sandbox improper list in code position");
        } else if al_truthy(&(xa_sb_std_or_int_name_p(fn0.to_string()))) {
            panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
        } else {
            let hn0 = if pairp(head(args)) {
                xa_sb_check_decl_loop(vec![cons(head(args), (depth + 1))], (nodes + 1))
            } else {
                (nodes + 1)
            };
            let pn = xa_sb_check_typed_params(nth(1, args), depth, hn0);
            let rest = tail(tail(args));
            if al_truthy(&(xa_defun_has_ret_p(rest))) {
                let rn = xa_sb_check_decl_loop(vec![cons(nth(1, rest), (depth + 1))], pn);
                let pr = xa_sb_push_list_checked(tail(tail(rest)), (depth + 1), rem, rn);
                xa_sb_ast_loop(head(pr), tail(pr), ormult)
            } else {
                let pr = xa_sb_push_list_checked(rest, (depth + 1), rem, pn);
                xa_sb_ast_loop(head(pr), tail(pr), ormult)
            }
        }
    } else if (hn == "defvar") {
        if (pairp(args).is_none() || symbolp(head(args)).is_none()) {
            panic!("{}", "Sandbox improper list in code position");
        } else if al_truthy(&(xa_sb_std_or_int_name_p(head(args).to_string()))) {
            panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
        } else {
            let pr = xa_sb_push_list_checked(tail(args), (depth + 1), rem, (nodes + 1));
            xa_sb_ast_loop(head(pr), tail(pr), ormult)
        }
    } else if ((hn == "defstruct") || (hn == "struct") || (hn == "data") || (hn == "type")) {
        if (pairp(args).is_none() ||
            (symbolp(head(args)).is_none() && (!(pairp(head(args)) && symbolp(head(head(args))))))) {
            panic!("{}", "Sandbox improper list in code position");
        } else {
            let tn0 = (if symbolp(head(args)) { head(args) } else { head(head(args)) });
            if al_truthy(&(xa_sb_std_or_int_name_p(tn0.to_string()))) {
                panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
            } else {
                let _dok = (if (hn == "data") { xa_sb_check_data_vars(tail(args)) } else { true });
                let dpr = xa_sb_push_list_checked((if pairp(head(args)) { args } else { tail(args) }), (depth + 1), None, (nodes + 1));
                let nn = xa_sb_check_decl_loop(head(dpr), tail(dpr));
                xa_sb_ast_loop(rem, nn, ormult)
            }
        }
    } else {
        let pr = xa_sb_push_list_checked(args, (depth + 1), rem, nodes);
        xa_sb_ast_loop(head(pr), tail(pr), ormult)
    }
}

/// Explicit-stack sandbox AST validation driver enforcing max depth (128), max nodes (32,768), and match expansion caps.
pub fn xa_sb_ast_loop(stk: Val, nodes: Val, ormult: Val) -> Val {
    if (nodes > 32768) {
        panic!("{}", "Sandbox AST node limit exceeded");
    } else if stk.is_none() {
        nodes
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let node = head(top);
        let depth = tail(top);
        if (depth > 128) {
            panic!("{}", "Sandbox AST depth limit exceeded");
        } else if pairp(node).is_none() {
            xa_sb_ast_loop(rem, nodes, ormult)
        } else {
            let hd = head(node);
            if symbolp(hd) {
                xa_sb_ast_form(hd, string_downcase(hd.to_string()), tail(node), depth, rem, nodes, ormult)
            } else {
                let pr = xa_sb_push_list_checked(node, (depth + 1), rem, nodes);
                xa_sb_ast_loop(head(pr), tail(pr), ormult)
            }
        }
    }
}

/// Entry point validating raw user forms against all sandbox AST resource and redefinition invariants.
pub fn xa_sb_validate_ast(forms: Val) -> Val {
    let init = xa_sb_push_list_checked(forms, 0, None, 0);
    xa_sb_ast_loop(head(init), tail(init), 0)
}

/// Pushes expressions tagged with lexical bound-var set and top-level flag onto the `--pure` syntax check stack.
pub fn xa_pure_push_items(xs: Val, bnd: Val, istop: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_pure_push_items(tail(xs), bnd, istop, cons(vec![head(xs), bnd, istop], stk))
    }
}

/// Extracts parameter symbol names (from bare or typed specs) to extend lexical scope during `--pure` checking.
pub fn xa_pure_param_names(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        let sym0 = (if pairp(p) { head(p) } else { p });
        let nacc = (if symbolp(sym0) { cons(sym0, acc) } else { acc });
        xa_pure_param_names(tail(ps), nacc)
    }
}

/// Queues parameter refinement predicates onto the `--pure` syntax check stack under the function's parameter scope.
pub fn xa_pure_push_param_preds(ps: Val, bnd: Val, stk: Val) -> Val {
    if ps.is_none() {
        stk
    } else {
        let p = head(ps);
        let ns = if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            cons(vec![nth(2, p), bnd, None], stk)
        } else {
            stk
        };
        xa_pure_push_param_preds(tail(ps), bnd, ns)
    }
}

/// Queues `let`/`par-let` initializer RHSs under outer scope and body forms under the extended lexical scope.
pub fn xa_pure_push_let(bnds: Val, bnd: Val, body: Val, stk: Val, acc: Val) -> Val {
    if bnds.is_none() {
        xa_pure_push_items(body, xa_sym_set_add_list(acc, bnd), None, stk)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b))) {
            let bv = xa_mac_bnd_var(b);
            let nacc = (if symbolp(bv) { cons(bv, acc) } else { acc });
            xa_pure_push_let(tail(bnds), bnd, body, cons(vec![nth(1, b), bnd, None], stk), nacc)
        } else {
            xa_pure_push_let(tail(bnds), bnd, body, stk, acc)
        }
    }
}

/// Queues `let*` initializer RHSs sequentially with incrementally extended lexical scope before checking the body.
pub fn xa_pure_push_letstar(bnds: Val, bnd: Val, body: Val, stk: Val) -> Val {
    if bnds.is_none() {
        xa_pure_push_items(body, bnd, None, stk)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b))) {
            let bv = xa_mac_bnd_var(b);
            let nbnd = (if symbolp(bv) { xa_avl_put(bv.to_string(), true, bnd) } else { bnd });
            xa_pure_push_letstar(tail(bnds), nbnd, body, cons(vec![nth(1, b), bnd, None], stk))
        } else {
            xa_pure_push_letstar(tail(bnds), bnd, body, stk)
        }
    }
}

/// Queues all test and body subforms of `cond` clauses onto the `--pure` syntax check stack.
pub fn xa_pure_push_cond(cls: Val, bnd: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        let ns = (if pairp(cl) { xa_pure_push_items(cl, bnd, None, stk) } else { stk });
        xa_pure_push_cond(tail(cls), bnd, ns)
    }
}

/// Queues `case` clause body expressions for `--pure` syntax checking while skipping datum keys.
pub fn xa_pure_push_case(cls: Val, bnd: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        let ns = (if pairp(cl) { xa_pure_push_items(tail(cl), bnd, None, stk) } else { stk });
        xa_pure_push_case(tail(cls), bnd, ns)
    }
}

/// Queues `match`/`recv-match` clause guards, bodies, and `:after` timeouts with pattern-bound variables in scope.
pub fn xa_pure_push_match(cls: Val, bnd: Val, isrecv: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_pure_push_match(tail(cls), bnd, isrecv, stk)
        } else {
            let pat = head(cl);
            let crest = tail(cl);
            if (al_truthy(&(isrecv)) &&
                pairp(pat) &&
                symbolp(head(pat)) &&
                (string_downcase(head(pat).to_string()) == ":after")) {
                let s1 = (if pairp(tail(pat)) { cons(vec![nth(1, pat), bnd, None], stk) } else { stk });
                xa_pure_push_match(tail(cls), bnd, isrecv, xa_pure_push_items(crest, bnd, None, s1))
            } else {
                let pvs = xa_mac_avl_vals_stk(vec![xa_mac_pat_flat_vars_loop(vec![pat], None, None, None)], None);
                let pbnd = xa_sym_set_add_list(pvs, bnd);
                let exprs = if (pairp(crest) && symbolp(head(crest)) && (string_downcase(head(crest).to_string()) == ":when")) {
                    tail(crest)
                } else {
                    crest
                };
                xa_pure_push_match(tail(cls), bnd, isrecv, xa_pure_push_items(exprs, pbnd, None, stk))
            }
        }
    }
}

/// Recognizes declarative top-level forms (`import`, `export`, `struct`, `data`, internal metas) skipped by
/// `--pure` checking.
pub fn xa_pure_top_skip_p(hn: Val) -> Val {
    (
        (hn == "import") ||
        (
            (hn == "export") ||
            (
                (hn == "extern-c") ||
                (
                    (hn == "export-c") ||
                    (
                        (hn == "defstruct") ||
                        (
                            (hn == "struct") ||
                            (
                                (hn == "data") ||
                                (
                                    (hn == "type") ||
                                    (
                                        (hn == "__xa_struct_meta") ||
                                        (
                                            (hn == "__xa_data_meta") ||
                                            ((hn == "__xa_type_meta") || ((hn == "__xa_newtype_meta") || (hn == "__xa_mod_priv_meta")))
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
}

/// Explicit-stack `--pure` syntax gate rejecting imperative forms (`defvar`, `setq`, `while`) and typed
/// `lambda`/`bind` params.
pub fn xa_pure_syntax_loop(stk: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let expr = nth(0, it);
        let bnd = nth(1, it);
        let istop = nth(2, it);
        if pairp(expr).is_none() {
            xa_pure_syntax_loop(rem)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_pure_syntax_loop(xa_pure_push_items(expr, bnd, None, rem))
            } else {
                let raw = hd.to_string();
                let hn = string_downcase(raw);
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_pure_syntax_loop(rem)
                } else if (hn == "quasiquote") {
                    if (pairp(args) && tail(args).is_none()) {
                        xa_pure_syntax_loop(cons(vec![xa_qq_expand_args(args), bnd, None], rem))
                    } else {
                        xa_pure_syntax_loop(rem)
                    }
                } else if (al_truthy(&(istop)) && (hn == "defmacro")) {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none()) {
                        xa_pure_syntax_loop(rem)
                    } else {
                        xa_pure_syntax_loop(xa_pure_push_items(tail(tail(args)), bnd, None, rem))
                    }
                } else if (al_truthy(&(istop)) && (hn == "module")) {
                    if (pairp(args) && pairp(tail(args))) {
                        xa_pure_syntax_loop(xa_pure_push_items(tail(args), bnd, true, rem))
                    } else {
                        xa_pure_syntax_loop(rem)
                    }
                } else if (al_truthy(&(istop)) && (hn == "__xa_mod_top")) {
                    if (pairp(args) && pairp(tail(args))) {
                        xa_pure_syntax_loop(cons(vec![nth(1, args), bnd, true], rem))
                    } else {
                        xa_pure_syntax_loop(rem)
                    }
                } else if (al_truthy(&(istop)) && al_truthy(&(xa_pure_top_skip_p(hn)))) {
                    xa_pure_syntax_loop(rem)
                } else if (hn == "defvar") {
                    panic!("{}", "Pure error: Alien is strictly pure; defvar is not supported");
                } else if (hn == "setq") {
                    panic!("{}", "Pure error: Alien is strictly pure; setq is not supported");
                } else if (hn == "while") {
                    panic!("{}", "Pure error: Alien is strictly pure; while is not supported");
                } else if ((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none()) {
                        xa_pure_syntax_loop(rem)
                    } else {
                        let ps = nth(1, args);
                        let fntps = if pairp(head(args)) {
                            xa_str_list_to_avl(nth(2, xa_parse_fn_hdr(head(args), "Function error")), None)
                        } else {
                            None
                        };
                        let nbnd = xa_sym_set_add_list(xa_pure_param_names(ps, None), bnd);
                        let sig = xa_split_defun_sig(tail(tail(args)));
                        let s1 = xa_pure_push_items(nth(4, sig), nbnd, None, xa_pure_push_param_preds(ps, nbnd, rem));
                        let sp = if (al_truthy(&(head(sig))) && pairp(nth(1, sig))) {
                            xa_split_ret_refinement_tp(nth(1, sig), None, None, fntps)
                        } else {
                            cons(None, None)
                        };
                        let s2 = if tail(sp).is_none() {
                            s1
                        } else {
                            cons(vec![tail(sp), xa_avl_put("result", true, nbnd), None], s1)
                        };
                        xa_pure_syntax_loop(s2)
                    }
                } else if ((hn == "let") || (hn == "par-let")) {
                    if pairp(args).is_none() {
                        xa_pure_syntax_loop(rem)
                    } else if al_truthy(&(xa_proper_list_p(head(args)))) {
                        xa_pure_syntax_loop(xa_pure_push_let(head(args), bnd, tail(args), rem, None))
                    } else {
                        xa_pure_syntax_loop(xa_pure_push_items(args, bnd, None, rem))
                    }
                } else if (hn == "let*") {
                    if pairp(args).is_none() {
                        xa_pure_syntax_loop(rem)
                    } else {
                        xa_pure_syntax_loop(xa_pure_push_letstar(head(args), bnd, tail(args), rem))
                    }
                } else if ((hn == "mv-let") || (hn == "bind")) {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        xa_pure_syntax_loop(rem)
                    } else {
                        let nbnd = xa_sym_set_add_list(xa_pure_param_names(xa_pure_id_chk(head(args)), None), bnd);
                        xa_pure_syntax_loop(cons(vec![nth(1, args), bnd, None], xa_pure_push_items(tail(tail(args)), nbnd, None, rem)))
                    }
                } else if (hn == "lambda") {
                    if pairp(args).is_none() {
                        xa_pure_syntax_loop(rem)
                    } else {
                        let _idok = xa_pure_id_chk(xa_ref_lam_strip_preds(head(args)));
                        let lh = xa_parse_lambda_hdr(args);
                        let _retok = if (al_truthy(&(nth(2, lh))) && al_truthy(&(xa_lam_ret_has_uniq_p(nth(3, lh))))) {
                            panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda return type")
                        } else {
                            true
                        };
                        let nbnd = xa_sym_set_add_list(nth(1, lh), bnd);
                        xa_pure_syntax_loop(xa_pure_push_items(nth(4, lh), nbnd, None, rem))
                    }
                } else if (hn == "cond") {
                    xa_pure_syntax_loop(xa_pure_push_cond(args, bnd, rem))
                } else if (hn == "case") {
                    if pairp(args).is_none() {
                        xa_pure_syntax_loop(rem)
                    } else {
                        xa_pure_syntax_loop(cons(vec![head(args), bnd, None], xa_pure_push_case(tail(args), bnd, rem)))
                    }
                } else if (hn == "match") {
                    if pairp(args).is_none() {
                        xa_pure_syntax_loop(rem)
                    } else {
                        xa_pure_syntax_loop(cons(vec![head(args), bnd, None], xa_pure_push_match(tail(args), bnd, None, rem)))
                    }
                } else if (hn == "recv-match") {
                    xa_pure_syntax_loop(xa_pure_push_match(args, bnd, true, rem))
                } else {
                    xa_pure_syntax_loop(xa_pure_push_items(args, bnd, None, rem))
                }
            }
        }
    }
}

/// Reports whether any binder in a `lambda`/`bind`/`mv-let` binder list carries a `(var Type)` annotation.
pub fn xa_pure_typed_binder_p(ps: Val) -> Val {
    if pairp(ps) {
        if pairp(head(ps)) {
            true
        } else {
            xa_pure_typed_binder_p(tail(ps))
        }
    } else {
        None
    }
}

/// Tail-recursive validator for `lambda`/`bind`/`mv-let` binder lists accepting bare non-nil symbols or 2-elem `(sym Type)` without `!` unique types.
pub fn xa_pure_id_chk_loop(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        panic!("{}", "Malformed lambda/bind parameter specification");
    } else {
        let p = head(ps);
        if (symbolp(p) && p.is_none().is_none()) {
            xa_pure_id_chk_loop(tail(ps))
        } else if (pairp(p) &&
            al_truthy(&(xa_proper_list_p(p))) &&
            symbolp(head(p)) &&
            head(p).is_none().is_none() &&
            pairp(tail(p)) &&
            tail(tail(p)).is_none()) {
            if al_truthy(&(xa_type_is_unique_p(nth(1, p)))) {
                panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
            } else {
                let _b = xa_bor_chk_lambda_param(nth(1, p));
                xa_pure_id_chk_loop(tail(ps))
            }
        } else {
            panic!("{}", "Malformed lambda/bind parameter specification");
        }
    }
}

/// Validates `lambda`/`bind`/`mv-let` binder lists, allowing optional 2-elem `(var Type)` annotations while rejecting `!` unique types and malformed binders.
pub fn xa_pure_id_chk(ps: Val) -> Val {
    let _ok = xa_pure_id_chk_loop(ps);
    ps
}

/// Post-alias-expansion twin of the `!` check in `xa-pure-id-chk-loop` for `lambda`/`bind`/`mv-let` binders, so a binder
/// typed through `(type UV (!vec i64))` is rejected at every optimization level (and on every target) with the same message.
pub fn xa_chk_binder_uniq_loop(ps: Val) -> Val {
    if pairp(ps).is_none() {
        true
    } else if (pairp(head(ps)) &&
        pairp(tail(head(ps))) &&
        al_truthy(&(xa_type_is_unique_p(nth(1, head(ps)))))) {
        panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
    } else if (pairp(head(ps)) && pairp(tail(head(ps)))) {
        let _b = xa_bor_chk_lambda_param(nth(1, head(ps)));
        xa_chk_binder_uniq_loop(tail(ps))
    } else {
        xa_chk_binder_uniq_loop(tail(ps))
    }
}

/// Post-alias-expansion check rejecting `(values ...)` annotations on `lambda`/`bind`/`mv-let` binders even under
/// `--no-typecheck`.
pub fn xa_chk_binder_not_values_loop(ps: Val) -> Val {
    if pairp(ps).is_none() {
        true
    } else if (pairp(head(ps)) && pairp(tail(head(ps)))) {
        let _ok = xa_chk_not_values_type(nth(1, head(ps)));
        xa_chk_binder_not_values_loop(tail(ps))
    } else {
        xa_chk_binder_not_values_loop(tail(ps))
    }
}

/// Post-alias-expansion validation for `lambda` headers: rejects `!` unique parameter or return annotations and
/// `(values ...)` parameter annotations uniformly across optimization levels and `--no-typecheck`.
pub fn xa_chk_lam_hdr_types(lh: Val) -> Val {
    let ps = nth(0, lh);
    let _uq = xa_chk_binder_uniq_loop(ps);
    let _nv = xa_chk_binder_not_values_loop(ps);
    if (al_truthy(&(nth(2, lh))) && al_truthy(&(xa_lam_ret_has_uniq_p(nth(3, lh))))) {
        panic!("{}", "Type error: uniqueness annotation ! is not supported in lambda/bind");
    } else if al_truthy(&(nth(2, lh))) {
        xa_bor_chk_not_here(nth(3, lh))
    } else {
        true
    }
}

/// Entry point verifying that all user forms obey Alien's pure-functional syntax subset (`--pure`).
pub fn xa_check_pure_syntax(forms: Val) -> Val {
    xa_pure_syntax_loop(xa_pure_push_items(forms, None, true, None))
}

